/**
 * Importar registros desde un archivo CSV o Excel, directo a la nube personal (paridad web 1/9). Lo importado entra en
 * los saldos al momento y baja al iPhone en su siguiente sincronización, como lo que se crea a mano.
 *
 * El archivo NO viaja: la página lo lee (`client/app/importarArchivo.ts`) y el Worker no acepta cuerpos de más de 4 KB.
 * Dos rutas:
 *
 *  - `POST /api/importar/previsualizar` `{cabeceras, muestra, desde?, hasta?}`: sugiere qué columna es cada dato
 *    (`sugerirColumnas`, la misma de la página) y, con un rango de días, devuelve las huellas de lo que ya hay en él
 *    (`huella`: día, importe, moneda, cuenta y nota, como `ImportDuplicateLogic` de la app). La página marca con ellas
 *    los duplicados, contando. No escribe nada.
 *  - `POST /api/importar/confirmar` `{cuentas, subs, filas}`: un lote de hasta 25 filas (`armarLotes`). Cada fila se
 *    guarda con `web_upsert_tx_item` y el grupo de coherencia `money` entero (`grupoMoney`, la tasa del día UTC), con
 *    la misma fecha, validación y empaquetado que «Nuevo registro» (`escrituraMovimientos.ts`). El id lo pone la página:
 *    si ya existe (un lote reintentado), la fila sale como `ya_estaba` y no se toca.
 *
 * Una fila que no vale (cuenta archivada o ajena, subcategoría del otro lado, fecha fuera de rango) sale con su campo y
 * el resto sigue. Lo que afecta a toda la cuenta para: la cuenta volviendo a iCloud (409 `cuenta_en_reversa`), la
 * escritura apagada, sin permiso, el límite o la nube caída. Si ya se guardó algo del lote, 200 con `detenido` y lo
 * hecho, para que la página lo cuente; si no, el error tal cual.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { txDay } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { loadPrefs, loadRates, loadTxInRange, resolvePreferredCurrency, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { huella, LOTE_MAX_FILAS, NOTA_IMPORTADA_MAX, sugerirColumnas } from "../client/app/importarArchivo";
import { empaquetar, respuestaDeError, type EscrituraError } from "./escrituraPersonal";
import { claveDe, contexto, fechaPermitida, grupoMoney, instanteDe, KNOWN_CURRENCIES, leerDatos } from "./escrituraMovimientos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const entrada = (campo: string) => ({ ok: false as const, error: "invalid" as const, campo });

// ─── Previsualizar ──────────────────────────────────────────────────────────────────────────────────────────────

const textos = (v: unknown, max: number, largo: number): string[] | null =>
  Array.isArray(v) && v.length <= max && v.every((x) => typeof x === "string" && x.length <= largo) ? (v as string[]) : null;

/** Días entre dos «AAAA-MM-DD». */
const diasEntre = (a: string, b: string) => (Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000;

async function previsualizar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = (p.cuerpo ?? {}) as Record<string, unknown>;
  if (typeof b !== "object" || Array.isArray(b)) return entrada("cuerpo");
  const cabeceras = textos(b.cabeceras ?? [], 60, 80);
  if (!cabeceras) return entrada("cabeceras");
  const muestra: string[][] = [];
  if (b.muestra !== undefined) {
    if (!Array.isArray(b.muestra) || b.muestra.length > 10) return entrada("muestra");
    for (const f of b.muestra) {
      const fila = textos(f, 60, 80);
      if (!fila) return entrada("muestra");
      muestra.push(fila);
    }
  }
  const body: Record<string, unknown> = { sugerencia: sugerirColumnas(cabeceras, muestra) };
  if (b.desde !== undefined || b.hasta !== undefined) {
    const { desde, hasta } = b;
    if (typeof desde !== "string" || typeof hasta !== "string" || !DAY_RE.test(desde) || !DAY_RE.test(hasta)) return entrada("rango");
    const span = diasEntre(desde, hasta);
    if (!Number.isFinite(span) || span < 0 || span > 3_700) return entrada("rango");
    const prefs = loadPrefs(p.lector);
    const { tz } = await zoneOf(p.lector, {}, prefs);
    const txs = await loadTxInRange(p.lector, desde, hasta, tz);
    const preferida = resolvePreferredCurrency(await prefs, []).code;
    const huellas: string[] = [];
    for (const t of txs.rows) {
      const d = txDay(t, tz);
      const importe = num(t.amount);
      if (!d || d < desde || d > hasta || importe === null || !t.account_ref) continue;
      huellas.push(huella({ dia: d, importe, divisa: t.currency_code ?? preferida, cuenta: t.account_ref, nota: t.note }));
    }
    Object.assign(body, { huellas, truncado: txs.truncated });
  }
  return { ok: true, status: 200, body };
}

// ─── Confirmar un lote ─────────────────────────────────────────────────────────────────────────────────────────

interface FilaLote {
  id: string;
  fecha: string;
  importe: number;
  cuenta: string;
  subcategoria: string | null;
  nota: string;
  divisa: string | null;
}

/** El lote, validado en su forma. Las reglas de cada fila las pone después `leerDatos`, como en «Nuevo registro». */
function leerLote(cuerpo: unknown): { ok: true; filas: FilaLote[] } | ReturnType<typeof entrada> {
  if (!cuerpo || typeof cuerpo !== "object" || Array.isArray(cuerpo)) return entrada("cuerpo");
  const b = cuerpo as Record<string, unknown>;
  const ids = (v: unknown, campo: string) =>
    Array.isArray(v) && v.length <= LOTE_MAX_FILAS && v.every((x) => typeof x === "string" && UUID_RE.test(x)) ? (v as string[]).map((x) => x.toLowerCase()) : campo;
  const cuentas = ids(b.cuentas, "cuentas");
  if (typeof cuentas === "string") return entrada(cuentas);
  const subs = ids(b.subs ?? [], "subs");
  if (typeof subs === "string") return entrada(subs);
  if (!Array.isArray(b.filas) || b.filas.length === 0 || b.filas.length > LOTE_MAX_FILAS) return entrada("filas");
  const filas: FilaLote[] = [];
  const vistos = new Set<string>();
  for (const f of b.filas) {
    if (!Array.isArray(f) || f.length !== 7) return entrada("filas");
    const [id, fecha, importe, ci, si, nota, divisa] = f as unknown[];
    if (typeof id !== "string" || !UUID_RE.test(id) || vistos.has(id.toLowerCase())) return entrada("filas");
    if (typeof fecha !== "string" || typeof importe !== "number" || typeof nota !== "string" || typeof divisa !== "string") return entrada("filas");
    if (!Number.isInteger(ci) || (ci as number) < 0 || (ci as number) >= cuentas.length) return entrada("filas");
    if (!Number.isInteger(si) || (si as number) < -1 || (si as number) >= subs.length) return entrada("filas");
    if ([...nota].length > NOTA_IMPORTADA_MAX || divisa.length > 3) return entrada("filas");
    vistos.add(id.toLowerCase());
    filas.push({
      id: id.toLowerCase(),
      fecha,
      importe,
      cuenta: cuentas[ci as number]!,
      subcategoria: (si as number) >= 0 ? subs[si as number]! : null,
      nota,
      divisa: divisa || null,
    });
  }
  return { ok: true, filas };
}

interface CuentaFila {
  sync_id: string;
  currency_code: string | null;
  is_archived: boolean | null;
}

/** Las subcategorías del lote con su categoría y si es de ingresos. */
async function leerSubcategorias(ctx: ToolContext, ids: string[]): Promise<Map<string, { categoria: string; esIngreso: boolean }>> {
  const out = new Map<string, { categoria: string; esIngreso: boolean }>();
  if (ids.length === 0) return out;
  const subs = await ctx.reader.one<{ sync_id: string; category_ref: string | null }>(
    "subcategories",
    [["select", "sync_id,category_ref"], NOT_DELETED, ["sync_id", `in.(${ids.join(",")})`]],
    ids.length,
  );
  const catIds = [...new Set(subs.map((s) => s.category_ref?.toLowerCase()).filter((x): x is string => !!x && UUID_RE.test(x)))];
  if (catIds.length === 0) return out;
  const cats = await ctx.reader.one<{ sync_id: string; is_income: boolean | null }>(
    "categories",
    [["select", "sync_id,is_income"], NOT_DELETED, ["sync_id", `in.(${catIds.join(",")})`]],
    catIds.length,
  );
  const ingreso = new Map(cats.map((c) => [c.sync_id.toLowerCase(), c.is_income === true]));
  for (const s of subs) {
    const cat = s.category_ref?.toLowerCase();
    if (cat && ingreso.has(cat)) out.set(s.sync_id.toLowerCase(), { categoria: cat, esIngreso: ingreso.get(cat)! });
  }
  return out;
}

/** Lo que para el lote entero: es de la cuenta o de la nube, no de la fila. */
const PARA_EL_LOTE: ReadonlySet<EscrituraError> = new Set(["reverting", "disabled", "role", "token", "rate", "upstream"]);

type Resultado = { id: string; estado: "creado" | "ya_estaba" | "error"; campo?: string };

async function confirmar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const lote = leerLote(p.cuerpo);
  if (!lote.ok) return lote;
  const ctx = p.lector;
  const ids = lote.filas.map((f) => f.id);
  const cuentaIds = [...new Set(lote.filas.map((f) => f.cuenta))];
  const subIds = [...new Set(lote.filas.map((f) => f.subcategoria).filter((x): x is string => !!x))];
  // Sin `NOT_DELETED`: un id borrado tampoco se reescribe (lo resucitaría).
  const [existentes, cuentasL, subs] = await Promise.all([
    ctx.reader.one<{ sync_id: string }>("tx_items", [["select", "sync_id"], ["sync_id", `in.(${ids.join(",")})`]], ids.length),
    ctx.reader.one<CuentaFila>("accounts", [["select", "sync_id,currency_code,is_archived"], NOT_DELETED, ["sync_id", `in.(${cuentaIds.join(",")})`]], cuentaIds.length),
    leerSubcategorias(ctx, subIds),
  ]);
  const yaEstan = new Set(existentes.map((e) => e.sync_id.toLowerCase()));
  const cuentas = new Map(cuentasL.map((c) => [c.sync_id.toLowerCase(), c]));
  const c = await contexto(ctx, p.nowMs, cuentasL.map((x) => x.currency_code));
  const fechas = lote.filas.map((f) => f.fecha).filter((f) => DAY_RE.test(f) && fechaPermitida(f, c));
  const claves = fechas.map((f) => claveDe(instanteDe(f, c, p.nowMs))).sort();
  const book = claves.length ? await loadRates(ctx, claves[0]!, claves[claves.length - 1]!) : null;
  const creado = new Date(p.nowMs).toISOString();

  const resultados: Resultado[] = [];
  let creados = 0;
  for (const f of lote.filas) {
    if (yaEstan.has(f.id)) {
      resultados.push({ id: f.id, estado: "ya_estaba" });
      continue;
    }
    const fallo = (campo: string) => resultados.push({ id: f.id, estado: "error", campo });
    // Las mismas reglas que «Nuevo registro»: importe, moneda, nota, fecha y ids.
    const leido = leerDatos({
      tipo: f.importe < 0 ? "gasto" : "ingreso",
      importe: Math.abs(f.importe),
      divisa: f.divisa,
      cuenta: f.cuenta,
      subcategoria: f.subcategoria,
      nota: f.nota,
      fecha: f.fecha,
    });
    if (!leido.ok) {
      fallo(leido.campo ?? "fila");
      continue;
    }
    const d = leido.value;
    const cuenta = cuentas.get(d.cuenta);
    if (!cuenta || cuenta.is_archived === true) {
      fallo("cuenta");
      continue;
    }
    if (!fechaPermitida(d.fecha, c) || !book) {
      fallo("fecha");
      continue;
    }
    const divisa = d.divisa ?? (cuenta.currency_code ?? c.preferida).toUpperCase();
    if (!KNOWN_CURRENCIES.has(divisa)) {
      fallo("divisa");
      continue;
    }
    let categoria: string | null = null;
    if (d.subcategoria) {
      const s = subs.get(d.subcategoria);
      if (!s || s.esIngreso !== (d.tipo === "ingreso")) {
        fallo("subcategoria");
        continue;
      }
      categoria = s.categoria;
    }
    const instante = instanteDe(d.fecha, c, p.nowMs);
    const amount = d.tipo === "gasto" ? -d.importe : d.importe;
    const paquete = empaquetar("tx_items", {
      date: instante,
      local_day: d.fecha,
      ...grupoMoney(amount, divisa, c.preferida, instante, book),
      currency_code: divisa,
      note: d.nota || null,
      category_ref: categoria,
      subcategory_ref: d.subcategoria ?? null,
      account_ref: d.cuenta,
      created_at: creado,
    });
    if (!paquete.ok) {
      fallo(paquete.campo);
      continue;
    }
    const r = await p.rpc("web_upsert_tx_item", { p_sync_id: f.id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
    if (r.ok) {
      creados += 1;
      resultados.push({ id: f.id, estado: "creado" });
      continue;
    }
    if (PARA_EL_LOTE.has(r.error)) {
      // Nada guardado aún: el error tal cual (un 409 limpio). Si ya entró algo, se cuenta lo hecho.
      if (creados === 0 && !resultados.some((x) => x.estado === "ya_estaba")) return r;
      return { ok: true, status: 200, body: resumen(resultados, respuestaDeError(r).body.error as string) };
    }
    fallo(r.error === "invalid" ? "fila" : r.error);
  }
  return { ok: true, status: 200, body: resumen(resultados) };
}

function resumen(resultados: Resultado[], detenido?: string): Record<string, unknown> {
  const cuenta = (e: Resultado["estado"]) => resultados.filter((r) => r.estado === e).length;
  return { resultados, creados: cuenta("creado"), ya_estaban: cuenta("ya_estaba"), errores: cuenta("error"), ...(detenido ? { detenido } : {}) };
}

export const PREVISUALIZAR_IMPORTACION: RutaDeEscritura = { escribir: previsualizar };
export const CONFIRMAR_IMPORTACION: RutaDeEscritura = { escribir: confirmar };
