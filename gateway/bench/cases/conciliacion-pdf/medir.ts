/**
 * Banco de `statement.read` con páginas densas (YAL-708). Va aparte de `npm run bench` porque la tarea lee la página de dos
 * formas (texto digital o imagen) y porque aquí importa el corte de salida.
 *
 *   cd gateway && npx vite-node bench/cases/conciliacion-pdf/medir.ts -- --out <carpeta> [--reps 3] [--max-usd 3] [--only …] [--cases …]
 *   npx vite-node bench/cases/conciliacion-pdf/medir.ts -- --out <carpeta> --report [--raw <carpeta con las respuestas>]
 *
 * La petición es la de la app (prompts leídos del Swift), con los adaptadores del gateway y los parámetros de la fila
 * `statement.read` (tope de salida, detalle); solo cambian modelo y esfuerzo. Siempre en serie y sin reintento, para que la
 * latencia sea la de UNA llamada. Reanudable. Claves: `~/Secrets/yala-ai-bench/`, nunca las del Worker.
 */
import { appendFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { ADAPTERS } from "../../../src/ai/providers";
import { ROUTES, type ManagedRoute, type ReasoningEffort } from "../../../src/ai/routes";
import { CANDIDATES, costUSD } from "../../candidates";
import { photoReadBody, photoSystemPrompt } from "../../lib/appRequests";
import { parseVision } from "../../lib/grading";
import { interpolate, readRepoFile, swiftMultilineAfter } from "../../lib/swift";

const TODAS: [string, ReasoningEffort][] = [
  ["openai:gpt-6-luna", "none"], ["openai:gpt-6-luna", "low"],
  ["openai:gpt-5.4-mini", "none"], ["openai:gpt-5.4-mini", "low"],
  ["gemini:gemini-3.8-flash", "low"],
];
const FORMAS = ["texto", "imagen"] as const;

interface Mov { amount: number; date: string; currency: string; merchant: string }
interface Caso { id: string; kind: string; today: string; rows: number; notMovements: string[]; transactions: Mov[]; currencyContext: { main: string; accounts: string[] } }

const arg = (n: string) => { const i = process.argv.indexOf(`--${n}`); return i >= 0 ? process.argv[i + 1] : undefined; };
/** `--only openai:gpt-6-luna:low,gemini` y `--cases tarjeta`: por prefijo. */
const elige = (n: string, id: string) => !arg(n) || arg(n)!.split(",").some((p) => id.startsWith(p));
const VARIANTES = TODAS.filter(([mod, esf]) => elige("only", `${mod}:${esf}`));
const AQUI = new URL("./", import.meta.url);
const OUT = arg("out");
if (!OUT) throw new Error("falta --out <carpeta>");
mkdirSync(OUT, { recursive: true });
const JSONL = `${OUT}/medidas.jsonl`;
const casos = (JSON.parse(readFileSync(new URL("casos.json", AQUI), "utf8")) as { cases: Caso[] }).cases.filter((c) => elige("cases", c.id));

function cuerpo(c: Caso, forma: string): Record<string, unknown> {
  if (forma === "imagen") return photoReadBody(readFileSync(new URL(`${c.id}.jpg`, AQUI)).toString("base64"), c.today, c.currencyContext);
  const dia = new Intl.DateTimeFormat("en-US", { weekday: "long", timeZone: "UTC" }).format(new Date(`${c.today}T12:00:00Z`));
  // En Swift, «\\» al final de línea une las dos líneas: aquí también.
  const plantilla = swiftMultilineAfter(readRepoFile("Yala/App/Services/ImageVision/ImageVisionService.swift"), "func makeStatementTextQuery(").replace(/\\\n/g, "");
  const cuotas = swiftMultilineAfter(readRepoFile("Yala/App/Services/ImageVision/ImageVisionService.swift"), "static let installmentRules").replace(/\\\n/g, "");
  const user = interpolate(plantilla, {
    "Self.installmentRules": cuotas,
    "currentDayAndDateString()": `${dia}, ${c.today}`,
    text: readFileSync(new URL(`${c.id}.txt`, AQUI), "utf8"),
  });
  return { messages: [{ role: "system", content: photoSystemPrompt(c.today, c.currencyContext) }, { role: "user", content: user }] };
}

const PLANTILLA = new Set(["compra", "pago", "serv", "transf", "cuota", "devolucion", "abono"]);
const palabras = (t: string) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().split(/[^a-z]+/).filter((w) => w.length >= 3);
/** Nombra el comercio si trae al menos la mitad de sus palabras, sin tildes y sin la plantilla del banco. */
const nombra = (leido: string, real: string) => {
  const todas = palabras(real), propias = todas.filter((w) => !PLANTILLA.has(w));
  const ws = propias.length ? propias : todas, tiene = new Set(palabras(leido));
  return ws.filter((w) => tiene.has(w)).length * 2 >= ws.length;
};

/** Empareja cada movimiento real con uno leído: primero idéntico, luego por importe con signo, luego por importe a secas. */
export function puntuar(content: string, c: Caso) {
  const v = parseVision(content);
  if (!v) return { legible: false, esperados: c.rows, filas: 0, signo: 0, fecha: 0, moneda: 0, comercio: 0, perfectas: 0, deMas: 0, saldosColados: 0 };
  const got = v.transactions.filter((t) => t.amount !== null) as { amount: number; date: string | null; currency: string | null; merchant: string | null; note: string | null }[];
  const usados = new Set<number>();
  const pareja = new Map<Mov, (typeof got)[number]>();
  const igual = (a: number, b: number) => Math.abs(a - b) < 0.006;
  const reglas: ((g: (typeof got)[number], e: Mov) => boolean)[] = [
    (g, e) => igual(g.amount, e.amount) && g.date === e.date && g.currency === e.currency,
    (g, e) => igual(g.amount, e.amount) && g.date === e.date,
    (g, e) => igual(Math.abs(g.amount), Math.abs(e.amount)) && g.date === e.date,
    (g, e) => igual(Math.abs(g.amount), Math.abs(e.amount)),
  ];
  for (const r of reglas) for (const e of c.transactions) {
    if (pareja.has(e)) continue;
    const i = got.findIndex((g, k) => !usados.has(k) && r(g, e));
    if (i >= 0) { usados.add(i); pareja.set(e, got[i]); }
  }
  const cuenta = (f: (g: (typeof got)[number], e: Mov) => boolean) => [...pareja].filter(([e, g]) => f(g, e)).length;
  const saldos = c.notMovements.map((s) => Math.abs(Number(s.replace(/,/g, ""))));
  const deMas = got.filter((_, i) => !usados.has(i));
  return {
    legible: true, esperados: c.rows, filas: pareja.size,
    signo: cuenta((g, e) => igual(g.amount, e.amount)),
    fecha: cuenta((g, e) => g.date === e.date),
    moneda: cuenta((g, e) => g.currency === e.currency),
    comercio: cuenta((g, e) => nombra(`${g.merchant ?? ""} ${g.note ?? ""}`, e.merchant)),
    perfectas: cuenta((g, e) => igual(g.amount, e.amount) && g.date === e.date && g.currency === e.currency),
    deMas: deMas.length,
    saldosColados: deMas.filter((g) => saldos.some((s) => igual(s, Math.abs(g.amount)))).length,
    noLeidos: c.transactions.filter((e) => !pareja.has(e)).slice(0, 5).map((e) => `${e.date} ${e.merchant} ${e.amount}`),
    importesDeMas: deMas.slice(0, 5).map((g) => `${g.date} ${g.amount}`),
  };
}

type Fila = ReturnType<typeof puntuar> & {
  caso: string; forma: string; modelo: string; esfuerzo: string; rep: number; status: number; ms: number; corte: boolean;
  entrada: number; enCache: number; salida: number; razonamiento: number; usd: number; error?: string; at: string;
};
const clave = (r: { caso: string; forma: string; modelo: string; esfuerzo: string; rep: number }) => [r.caso, r.forma, r.modelo, r.esfuerzo, r.rep].join("|");
const crudo = (r: Parameters<typeof clave>[0]) => `${arg("raw")}/${clave(r).replace(/[|:]/g, "_")}.json`;
const leer = (): Fila[] => {
  if (!existsSync(JSONL)) return [];
  const ultimas = new Map<string, Fila>();
  for (const l of readFileSync(JSONL, "utf8").split("\n").filter(Boolean)) { const r = JSON.parse(l) as Fila; ultimas.set(clave(r), r); }
  return [...ultimas.values()];
};

async function medir(): Promise<void> {
  const key = (n: string) => { const p = `${homedir()}/Secrets/yala-ai-bench/${n}.key`; return existsSync(p) ? readFileSync(p, "utf8").trim() : undefined; };
  const keys = { openai: key("openai"), gemini: key("gemini") };
  const base = (ROUTES as Record<string, unknown>)["statement.read"] as ManagedRoute | undefined;
  if (!base) throw new Error("el gateway no tiene la fila `statement.read` (YAL-707)");
  const hechas = new Set(leer().filter((r) => r.status === 200).map(clave));
  const tope = Number(arg("max-usd") ?? 3);
  let gasto = 0;
  // La repetición por fuera: si el proveedor va lento un rato, les toca a todos y no a uno.
  for (let rep = 0; rep < Number(arg("reps") ?? 3); rep++) for (const c of casos) for (const forma of FORMAS) for (const [modelo, esfuerzo] of VARIANTES) {
    const id = { caso: c.id, forma, modelo, esfuerzo, rep };
    const cand = CANDIDATES.find((x) => x.id === modelo)!;
    if (hechas.has(clave(id)) || !keys[cand.provider as keyof typeof keys]) continue;
    if (gasto >= tope) return console.log(`tope de ${tope} USD`);
    const route: ManagedRoute = {
      ...base, provider: cand.provider, model: cand.model, retries: 0,
      params: { ...base.params, reasoningEffort: esfuerzo, image: forma === "imagen" ? base.params.image : undefined },
    };
    const t0 = performance.now();
    const res = await ADAPTERS[cand.provider].send(cuerpo(c, forma) as never, route, { keys });
    const ms = Math.round(performance.now() - t0);
    const content = res.status === 200 ? (JSON.parse(res.body).choices?.[0]?.message?.content ?? "") : "";
    const usd = costUSD(cand.price, res.usage) ?? 0;
    gasto += usd;
    const fila: Fila = {
      ...id, status: res.status, ms, corte: res.finishReason === "length", ...puntuar(content, c),
      entrada: res.usage?.inputTokens ?? 0, enCache: res.usage?.cachedInputTokens ?? 0, salida: res.usage?.outputTokens ?? 0,
      razonamiento: res.usage?.reasoningTokens ?? 0, usd, ...(res.error ? { error: res.error.slice(0, 200) } : {}), at: new Date().toISOString(),
    };
    appendFileSync(JSONL, `${JSON.stringify(fila)}\n`);
    if (arg("raw")) writeFileSync(crudo(id), content);
    console.log(`${clave(id)} → ${res.status} ${(ms / 1000).toFixed(1)}s ${fila.perfectas}/${fila.esperados} +${fila.deMas}${fila.corte ? " CORTE" : ""} ${usd.toFixed(4)} (${gasto.toFixed(3)})`);
  }
}

function resumen(): void {
  let filas = leer();
  // Con las respuestas guardadas se vuelve a puntuar todo: corregir el criterio no cuesta otra corrida.
  if (arg("raw")) {
    filas = filas.map((r) => (existsSync(crudo(r)) ? { ...r, ...puntuar(readFileSync(crudo(r), "utf8"), casos.find((c) => c.id === r.caso)!) } : r));
    writeFileSync(JSONL, filas.map((r) => `${JSON.stringify(r)}\n`).join(""));
  }
  const out = [];
  for (const [modelo, esfuerzo] of VARIANTES) for (const forma of FORMAS) for (const tipo of ["todas", "cuenta", "tarjeta"]) {
    const g = filas.filter((r) => r.modelo === modelo && r.esfuerzo === esfuerzo && r.forma === forma && (tipo === "todas" || r.caso.startsWith(tipo)));
    if (!g.length) continue;
    const s = (k: keyof Fila) => g.reduce((a, r) => a + Number(r[k] ?? 0), 0);
    const ok = g.filter((r) => r.status === 200);
    const ms = ok.map((r) => r.ms).sort((a, b) => a - b);
    const pct = (k: keyof Fila) => +((s(k) / s("esperados")) * 100).toFixed(2);
    out.push({
      modelo, esfuerzo, forma, tipo, lecturas: g.length, errores: g.length - ok.length, cortes: g.filter((r) => r.corte).length,
      noLegibles: ok.filter((r) => !r.legible).length,
      paginasExactas: g.filter((r) => r.perfectas === r.esperados && r.deMas === 0).length,
      filasPct: pct("filas"), signoPct: pct("signo"), fechaPct: pct("fecha"), monedaPct: pct("moneda"), comercioPct: pct("comercio"), perfectasPct: pct("perfectas"),
      deMas: s("deMas"), saldosColados: s("saldosColados"),
      segMediana: +((ms[Math.floor((ms.length - 1) / 2)] + ms[Math.ceil((ms.length - 1) / 2)]) / 2000).toFixed(1), segMax: +(ms[ms.length - 1] / 1000).toFixed(1),
      salidaMedia: Math.round(s("salida") / g.length), salidaMax: Math.max(...g.map((r) => r.salida)), usdPorPagina: +(s("usd") / g.length).toFixed(5),
    });
  }
  writeFileSync(`${OUT}/resumen.json`, `${JSON.stringify({ gastoUSD: +filas.reduce((a, r) => a + r.usd, 0).toFixed(3), grupos: out }, null, 1)}\n`);
  console.table(out.filter((o) => o.tipo === "todas").map(({ tipo: _t, ...o }) => o));
}

if (!process.argv.includes("--report")) await medir();
resumen();
