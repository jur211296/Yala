/**
 * Paridad de Yala web con iOS, parte 4 de 9: dividir una boleta ítem por ítem (YAL-585).
 *
 * - El reparto (`repartoDeBoleta`, port de `ReceiptSplitLogic.shares`): en céntimos, sin perder ni inventar uno, con el
 *   céntimo que rota, la propina en proporción por el mayor resto, a partes iguales o solo para unas personas, descuentos,
 *   y nada que repartir o alguien en negativo.
 * - El gasto con cuotas exactas (`/api/grupos/gasto-exacto`): la suma tiene que cuadrar al céntimo, y se escribe como UN
 *   gasto con reparto exacto, como en el iPhone (YAL-597). Con un gateway que aún no lo acepta, vuelve al camino viejo: la
 *   entrada de reparto igual en los menos gastos posibles, sin que nadie pague un céntimo de más o de menos.
 * - Las rutas de IA (`/api/ia/boleta/foto|voz`) con el binding `GATEWAY_WEB_AI` falso: tarea, prompt, frase, divisa, la voz
 *   como `receipt.transcribe` → `receipt.voice` en ese orden, y la boleta normalizada. Cero llamadas a proveedores.
 * - Quién es quién en la página (`personasDeLinea`, `lineasDeBoleta`) y el aviso de total impreso (`sumaLeida`).
 */
import { describe, expect, it } from "vitest";
import { equalSplit } from "../../../shared-core/src/logic/groupSplit";
import {
  gastosDeCuotas,
  gruposDeCuotas,
  lineasDeBoleta,
  personasDeLinea,
  sumaLeida,
  type PersonaDeBoleta,
  parseExactExpense,
  partesProporcionales,
  recargo,
  repartoDeBoleta,
  totalDeBoleta,
  type GroupsWriterBinding,
  type LineaDeBoleta,
  type LineaLeida as LineaLeidaW,
  type WebExactExpenseCall,
  type WebExpenseInput,
  type WebInviteResult,
  type WebSettlementInput,
  type WebWriteResult,
} from "../../src/worker/groupsWrite";
import {
  boletaDeRespuesta,
  promptDeBoleta,
  type AIGatewayBinding,
  type LineaLeida as LineaLeidaIA,
  type RespuestaDeBoleta as BoletaWorker,
  type WebAIResult,
  type WebChatInput,
  type WebTranscriptionInput,
} from "../../src/worker/ia";
import type { RespuestaDeBoleta as BoletaPagina } from "../../src/client/app/api";
import type { GroupsReaderBinding, WebGroupRows, WebGroupsResult } from "../../src/worker/groups";
import { BASE, world, type Browser } from "../fakes";

// Los tipos de la página son espejo de los del Worker (comprobado en compilación).
const _a: BoletaPagina = {} as BoletaWorker;
const _b: BoletaWorker = {} as BoletaPagina;
// La línea que lee la IA tiene la misma forma en `ia.ts` y en `groupsWrite.ts` (la página no puede cargar `ia.ts`).
const _c: LineaLeidaW = {} as LineaLeidaIA;
const _d: LineaLeidaIA = {} as LineaLeidaW;
void [_a, _b, _c, _d];

const item = (importe: number, personas: string[] = [], extra: Partial<LineaDeBoleta> = {}): LineaDeBoleta => ({
  descripcion: "x",
  importe,
  tipo: "item",
  personas,
  reparto: "fuera",
  ...extra,
});
const cargo = (tipo: LineaDeBoleta["tipo"], importe: number, reparto: LineaDeBoleta["reparto"], personas: string[] = []): LineaDeBoleta => ({
  descripcion: tipo,
  importe,
  tipo,
  personas,
  reparto,
});
const suma = (r: { centimos: number }[] | null) => (r ?? []).reduce((s, x) => s + x.centimos, 0);
const mapa = (r: { persona: string; centimos: number }[] | null) => Object.fromEntries((r ?? []).map((x) => [x.persona, x.centimos]));

// ─── El reparto ─────────────────────────────────────────────────────────────────────────────────────────────────

describe("repartoDeBoleta: céntimos exactos, como ReceiptSplitLogic", () => {
  const P = ["ana", "beto", "carla"];

  it("10,00 entre tres: 3,34 · 3,33 · 3,33 y suma el total", () => {
    const r = repartoDeBoleta([item(10)], P);
    expect(mapa(r)).toEqual({ ana: 334, beto: 333, carla: 333 });
    expect(suma(r)).toBe(1000);
  });

  it("el céntimo que sobra ROTA a lo largo de la boleta: cuatro líneas «entre todos» no cargan siempre a la primera", () => {
    const r = repartoDeBoleta([item(10), item(10), item(10), item(10)], P);
    expect(suma(r)).toBe(4000);
    const v = Object.values(mapa(r));
    expect(Math.max(...v) - Math.min(...v)).toBeLessThanOrEqual(1);
  });

  it("cada consumo va a sus asignados; sin nadie, entre todos («Dividir una boleta»)", () => {
    const r = repartoDeBoleta([item(40, ["ana", "beto"]), item(35, ["carla"]), item(16)], P);
    // 40 → 20/20; 35 → carla; 16 → 5,34/5,33/5,33 (el sobrante a quien menos lleva: todos en 0, el primero).
    expect(mapa(r)).toEqual({ ana: 2000 + 534, beto: 2000 + 533, carla: 3500 + 533 });
    expect(suma(r)).toBe(9100);
  });

  it("en Grupos, lo sin asignar va a los que comen (no a quien no estuvo); «entre todos» dicho, a todo el grupo", () => {
    const G = ["ana", "beto", "carla", "dani"];
    expect(mapa(repartoDeBoleta([item(30, ["ana"]), item(10)], G, "comensales"))).toEqual({ ana: 4000 });
    expect(mapa(repartoDeBoleta([item(30, ["ana", "beto"]), item(10)], G, "comensales"))).toEqual({ ana: 2000, beto: 2000 });
    const r = repartoDeBoleta([item(30, ["ana"]), item(12, [], { todos: true })], G, "comensales");
    expect(mapa(r)).toEqual({ ana: 3300, beto: 300, carla: 300, dani: 300 });
  });

  it("la propina en proporción a lo consumido, por el mayor resto y sin perder un céntimo", () => {
    const r = repartoDeBoleta([item(40, ["ana"]), item(35, ["beto"]), item(16, ["carla"]), cargo("tip", 9.1, "proporcional")], P);
    expect(suma(r)).toBe(10010);
    // 9,10 × 40/91 = 4,00; × 35/91 = 3,50; × 16/91 = 1,60.
    expect(mapa(r)).toEqual({ ana: 4400, beto: 3850, carla: 1760 });
    expect(partesProporcionales(100, [1, 1, 1])).toEqual([34, 33, 33]);
    expect(partesProporcionales(10, [0, 0])).toEqual([5, 5]);
  });

  it("propina a partes iguales, solo para unas personas, o fuera (por defecto, no suma)", () => {
    const base = [item(30, ["ana"]), item(10, ["beto"]), item(20, ["carla"])];
    expect(mapa(repartoDeBoleta([...base, cargo("tip", 3, "igual")], P))).toEqual({ ana: 3100, beto: 1100, carla: 2100 });
    expect(mapa(repartoDeBoleta([...base, cargo("service", 3, "personas", ["beto"])], P))).toEqual({ ana: 3000, beto: 1300, carla: 2000 });
    expect(mapa(repartoDeBoleta([...base, cargo("tax", 3, "fuera")], P))).toEqual({ ana: 3000, beto: 1000, carla: 2000 });
    expect(totalDeBoleta([...base, cargo("tax", 3, "fuera")])).toBe(6000);
  });

  it("un descuento resta; si deja a alguien en negativo o el total no es positivo, no se reparte", () => {
    const r = repartoDeBoleta([item(30, ["ana"]), item(30, ["beto"]), cargo("discount", 6, "proporcional")], ["ana", "beto"]);
    expect(mapa(r)).toEqual({ ana: 2700, beto: 2700 });
    expect(repartoDeBoleta([item(10, ["ana"]), item(30, ["beto"]), cargo("discount", 24, "igual")], ["ana", "beto"])).toBeNull();
    expect(repartoDeBoleta([item(10), cargo("discount", 10, "igual")], P)).toBeNull();
    expect(repartoDeBoleta([item(10)], [])).toBeNull();
  });

  it("sin coma flotante: 0,1 + 0,2 y miles de líneas siguen cuadrando", () => {
    expect(suma(repartoDeBoleta([item(0.1), item(0.2)], P))).toBe(30);
    const muchas = Array.from({ length: 500 }, (_, i) => item(((i * 37) % 997) / 100 + 0.01, i % 3 ? [P[i % 3]!] : []));
    expect(suma(repartoDeBoleta([...muchas, cargo("tip", 12.34, "proporcional")], P))).toBe(totalDeBoleta(muchas) + 1234);
  });

  it("una propina del 10 % es el 10 % del consumo, al céntimo", () => {
    expect(recargo([item(33.33), item(10), cargo("tax", 5, "igual")], 10)).toBe(4.33);
  });
});

// ─── El gasto con cuotas exactas ────────────────────────────────────────────────────────────────────────────────

describe("cuotas exactas con la entrada de reparto igual", () => {
  const CUERPO = {
    grupo: "g-viaje",
    id: "0f8e2c1a-1111-4222-8333-444455556666",
    descripcion: "La Lucha",
    importe: 100.1,
    divisa: "PEN",
    pagadoPor: "m-ana",
    fecha: "2026-11-14T15:30:00.000Z",
    cuotas: [
      { persona: "m-ana", importe: 44 },
      { persona: "m-beto", importe: 38.5 },
      { persona: "m-carla", importe: 17.6 },
    ],
  };

  it("valida que la suma cuadre al céntimo, sin personas repetidas ni cuotas raras", () => {
    expect(parseExactExpense(CUERPO).ok).toBe(true);
    expect(parseExactExpense({ ...CUERPO, importe: 100.11 })).toEqual({ ok: false, campo: "suma" });
    expect(parseExactExpense({ ...CUERPO, cuotas: [...CUERPO.cuotas, { persona: "m-ana", importe: 0.01 }], importe: 100.11 })).toEqual({
      ok: false,
      campo: "cuotas",
    });
    expect(parseExactExpense({ ...CUERPO, cuotas: [{ persona: "m-ana", importe: 100.105 }] })).toEqual({ ok: false, campo: "cuotas" });
    expect(parseExactExpense({ ...CUERPO, cuotas: [] })).toEqual({ ok: false, campo: "cuotas" });
    expect(parseExactExpense({ ...CUERPO, cuotas: [{ persona: "m-ana", importe: -1 }] })).toEqual({ ok: false, campo: "cuotas" });
  });

  it("todas iguales → UN gasto normal; distintas → uno por cuota, y el reparto del gateway da justo cada cuota", async () => {
    const iguales = parseExactExpense({
      ...CUERPO,
      importe: 30,
      cuotas: [
        { persona: "a", importe: 10 },
        { persona: "b", importe: 10 },
        { persona: "c", importe: 10 },
      ],
    });
    if (!iguales.ok) throw new Error("forma");
    const uno = await gastosDeCuotas(iguales.value, equalSplit);
    expect(uno).toHaveLength(1);
    expect(uno[0]).toMatchObject({ id: CUERPO.id, amount: 30, participants: ["a", "b", "c"], description: "La Lucha" });

    const p = parseExactExpense(CUERPO);
    if (!p.ok) throw new Error("forma");
    const gastos = await gastosDeCuotas(p.value, equalSplit);
    expect(gastos).toHaveLength(3);
    expect(gastos.map((g) => g.description)).toEqual(["La Lucha (1/3)", "La Lucha (2/3)", "La Lucha (3/3)"]);
    expect(new Set(gastos.map((g) => g.id)).size).toBe(3);
    // Lo que hará el gateway con cada uno: la suma por persona es la cuota exacta.
    const porPersona: Record<string, number> = {};
    for (const g of gastos)
      for (const x of equalSplit(g.amount, g.participants ?? [])!) porPersona[x.member] = Math.round((porPersona[x.member] ?? 0) * 100 + x.amount * 100) / 100;
    expect(porPersona).toEqual({ "m-ana": 44, "m-beto": 38.5, "m-carla": 17.6 });
    // Los ids derivados son estables: reenviar no duplica.
    expect((await gastosDeCuotas(p.value, equalSplit)).map((g) => g.id)).toEqual(gastos.map((g) => g.id));
  });

  it("agrupa por cuota cuando el reparto igual lo permite", () => {
    const g = gruposDeCuotas(
      [
        { member: "a", cents: 1050 },
        { member: "b", cents: 1050 },
        { member: "c", cents: 2000 },
      ],
      equalSplit,
    );
    expect(g).toEqual([
      { cents: 2100, members: ["a", "b"] },
      { cents: 2000, members: ["c"] },
    ]);
  });

  // ── La ruta de punta a punta ──

  function grupo(): WebGroupRows {
    return {
      group_id: "g-viaje",
      me: "m-ana",
      group: {
        group_id: "g-viaje",
        name: "Viaje",
        currency_code: "PEN",
        simplify_debts: true,
        show_debts_in_single_currency: false,
        is_archived: false,
        members_can_invite: false,
      },
      members: [
        { member_key: "m-ana", display_name: "Ana", role: "admin", status: "active" },
        { member_key: "m-beto", display_name: "Beto", role: "member", status: "active" },
        { member_key: "m-carla", display_name: "Carla", role: "member", status: "active" },
      ],
      expenses: [],
      shares: [],
      settlements: [],
    };
  }
  class Lector implements GroupsReaderBinding {
    async snapshot(): Promise<WebGroupsResult> {
      return { ok: true, groups: [grupo()], truncated: false };
    }
  }
  /**
   * El gateway falso. `conoceExacto: false` hace de uno anterior a YAL-597: no conoce `parts` y, sin `participants`,
   * responde `invalid`/`participants` sin escribir nada, como el `addWebExpense` de entonces.
   */
  class Escritor implements GroupsWriterBinding {
    readonly gastos: (WebExpenseInput | WebExactExpenseCall)[] = [];
    readonly llamadas: (WebExpenseInput | WebExactExpenseCall)[] = [];
    vistos = new Set<string>();
    fallaEn = -1;
    constructor(readonly conoceExacto = true) {}
    async addExpense(_t: string, input: WebExpenseInput | WebExactExpenseCall): Promise<WebWriteResult> {
      this.llamadas.push(input);
      if (this.gastos.length === this.fallaEn) return { ok: false, error: "rate" };
      if (!this.conoceExacto && !("participants" in input && Array.isArray(input.participants)))
        return { ok: false, error: "invalid", detail: "participants" };
      if (this.vistos.has(input.id)) return { ok: true, status: "already" };
      this.vistos.add(input.id);
      this.gastos.push(input);
      return { ok: true, status: "applied" };
    }
    async addSettlement(_t: string, _i: WebSettlementInput): Promise<WebWriteResult> {
      return { ok: true, status: "applied" };
    }
    async createInvite(): Promise<WebInviteResult> {
      return { ok: false, error: "not_allowed" };
    }
  }
  async function post(b: Browser, path: string, body: unknown) {
    const raw = JSON.stringify(body);
    return b.request(path, {
      method: "POST",
      body: raw,
      headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
    });
  }

  it("POST /api/grupos/gasto-exacto: UN gasto con la parte exacta de cada miembro, como en el iPhone; un reenvío es «ya estaba»", async () => {
    const escritor = new Escritor();
    const w = await world({ GATEWAY_GROUPS: new Lector(), GATEWAY_GROUPS_WRITER: escritor });
    await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test" }));

    let res = await post(w.browser, "/api/grupos/gasto-exacto", CUERPO);
    expect(res.status).toBe(201);
    expect(await res.json()).toEqual({ estado: "hecho" });
    expect(escritor.gastos).toEqual([
      {
        groupId: "g-viaje",
        id: CUERPO.id,
        description: "La Lucha",
        amount: 100.1,
        currency: "PEN",
        paidBy: "m-ana",
        date: CUERPO.fecha,
        parts: [
          { member: "m-ana", amount: 44 },
          { member: "m-beto", amount: 38.5 },
          { member: "m-carla", amount: 17.6 },
        ],
      },
    ]);
    // Sin `participants`: si un gateway viejo lo recibiera, lo rechazaría en vez de repartirlo a partes iguales.
    expect("participants" in escritor.gastos[0]!).toBe(false);

    res = await post(w.browser, "/api/grupos/gasto-exacto", CUERPO);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ estado: "ya_estaba" });
    expect(escritor.gastos).toHaveLength(1);
  });

  it("con un gasto exacto que el gateway rechaza por otra cosa, la web no cae al camino viejo", async () => {
    for (const r of [
      { ok: false, error: "invalid", detail: "parts" },
      { ok: false, error: "rate" },
      { ok: false, error: "not_allowed", detail: "archived" },
    ] as const) {
      const llamadas: unknown[] = [];
      const escritor: GroupsWriterBinding = {
        addExpense: async (_t, i) => (llamadas.push(i), r),
        addSettlement: async () => ({ ok: true, status: "applied" }),
        createInvite: async () => ({ ok: false, error: "not_allowed" }),
      };
      const w = await world({ GATEWAY_GROUPS: new Lector(), GATEWAY_GROUPS_WRITER: escritor });
      await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test" }));
      const res = await post(w.browser, "/api/grupos/gasto-exacto", CUERPO);
      expect(res.status, r.error).toBeGreaterThanOrEqual(400);
      expect(llamadas, r.error).toHaveLength(1);
    }
  });

  it("POST /api/grupos/gasto-exacto con un gateway anterior al reparto exacto: escribe los gastos en orden, un reenvío es «ya estaba» y un fallo a medias se retoma", async () => {
    const escritor = new Escritor(false);
    const w = await world({ GATEWAY_GROUPS: new Lector(), GATEWAY_GROUPS_WRITER: escritor });
    await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test" }));

    escritor.fallaEn = 1;
    let res = await post(w.browser, "/api/grupos/gasto-exacto", CUERPO);
    expect(res.status).toBe(429);
    expect(escritor.gastos).toHaveLength(1);

    escritor.fallaEn = -1;
    res = await post(w.browser, "/api/grupos/gasto-exacto", CUERPO);
    expect(res.status).toBe(201);
    expect(await res.json()).toEqual({ estado: "hecho" });
    expect(escritor.gastos).toHaveLength(3);
    expect(escritor.gastos.reduce((s, g) => s + Math.round(g.amount * 100), 0)).toBe(10010);
    expect(escritor.gastos.every((g) => g.paidBy === "m-ana" && g.currency === "PEN" && "participants" in g && g.participants.length === 1)).toBe(true);
    // Cada envío prueba primero el gasto exacto (que el gateway viejo rechaza sin escribir) y luego los de reparto igual.
    expect(escritor.llamadas.filter((g) => "parts" in g)).toHaveLength(2);

    res = await post(w.browser, "/api/grupos/gasto-exacto", CUERPO);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ estado: "ya_estaba" });
    expect(escritor.gastos).toHaveLength(3);

    res = await post(w.browser, "/api/grupos/gasto-exacto", { ...CUERPO, importe: 99 });
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: "entrada", campo: "suma" });
  });
});

// ─── Las rutas de IA ─────────────────────────────────────────────────────────────────────────────────────────────

type Llamada = { tipo: "chat"; input: WebChatInput } | { tipo: "audio"; input: WebTranscriptionInput };
const chat = (content: string): WebAIResult => ({ ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content } }] } });
const LEIDA = {
  merchant: "La Lucha",
  currency: "PEN",
  printedTotal: 91,
  lines: [
    { description: "Pizza familiar", amount: 40, kind: "item", people: ["Luis", "@me"], chargeSplit: null },
    { description: "Lomo saltado", amount: 35, kind: "item", people: ["Ana"], chargeSplit: null },
    { description: "2 Chicha morada", amount: 16, kind: "item", people: [], chargeSplit: null },
    { description: "PROMO", amount: -5, kind: "item", people: [], chargeSplit: null },
    { description: "Propina", amount: 9.1, kind: "tip", people: ["@all"], chargeSplit: "equal" },
    { description: "Cero", amount: 0, kind: "item", people: [], chargeSplit: null },
    { description: "Raro", amount: 3, kind: "otra cosa", people: [], chargeSplit: "equal" },
  ],
};

async function montarIA(opts: { chat?: (i: WebChatInput) => WebAIResult; transcribir?: () => WebAIResult; kind?: "complete" | "groups_only" } = {}) {
  const llamadas: Llamada[] = [];
  const binding: AIGatewayBinding = {
    runChatTask: async (_t, input) => {
      llamadas.push({ tipo: "chat", input });
      return opts.chat ? opts.chat(input) : chat(JSON.stringify(LEIDA));
    },
    runTranscriptionTask: async (_t, input) => {
      llamadas.push({ tipo: "audio", input });
      return opts.transcribir ? opts.transcribir() : { ok: true, status: 200, body: { text: "pizza 40 Luis y yo, lomo 35 Ana" } };
    },
  };
  const w = await world({ GATEWAY_WEB_AI: binding });
  await w.socialLogin(w.supabase.darPermisoIA(w.supabase.addUser({ email: "ana@yala.test", kind: opts.kind ?? "complete" })));
  return { browser: w.browser, llamadas };
}

const JPEG = `data:image/jpeg;base64,${Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 1, 1, 1, 1, 1, 1, 1]).toString("base64")}`;

async function postJson(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

async function postVoz(b: Browser, campos: Record<string, string> = { idioma: "es-PE", divisa: "USD" }) {
  const form = new FormData();
  form.append("audio", new Blob([new Uint8Array([1, 2, 3, 4])], { type: "audio/webm;codecs=opus" }), "nota.webm");
  for (const [k, v] of Object.entries(campos)) form.append(k, v);
  const r = new Response(form);
  const cuerpo = new Uint8Array(await r.arrayBuffer());
  return b.request("/api/ia/boleta/voz", {
    method: "POST",
    body: cuerpo,
    headers: { "Content-Type": r.headers.get("Content-Type") ?? "", "Content-Length": String(cuerpo.byteLength), Origin: BASE },
  });
}

describe("/api/ia/boleta/foto y /voz (stubs, sin proveedores)", () => {
  it("la foto va a receipt.photo con la frase y la imagen, y vuelve la boleta normalizada", async () => {
    const { browser, llamadas } = await montarIA();
    const res = await postJson(browser, "/api/ia/boleta/foto", {
      imagen: JPEG,
      frase: "  Ana el lomo,   Luis y yo la pizza ",
      divisa: "pen",
      idioma: "es-PE",
      zona: "America/Lima",
    });
    expect(res.status).toBe(200);
    const b = (await res.json()) as BoletaWorker;
    expect(llamadas).toHaveLength(1);
    const c = llamadas[0]!.input as WebChatInput;
    expect(c.task).toBe("receipt.photo");
    const msgs = c.body.messages as { role: string; content: unknown }[];
    expect(msgs[0]!.content).toContain("You split a restaurant or shop receipt");
    expect(msgs[0]!.content).toContain("The user's main currency is PEN");
    const partes = msgs[1]!.content as { type: string; text?: string; image_url?: { url: string } }[];
    expect(partes[0]).toEqual({ type: "text", text: "Split this receipt. How to split it: Ana el lomo, Luis y yo la pizza" });
    expect(partes[1]!.image_url!.url).toBe(JPEG);
    expect(b.comercio).toBe("La Lucha");
    expect(b.totalImpreso).toBe(91);
    // Fuera la línea sin importe; el consumo negativo es descuento; un tipo raro, consumo (sin «reparto»).
    expect(b.lineas.map((l) => [l.descripcion, l.importe, l.tipo, l.reparto])).toEqual([
      ["Pizza familiar", 40, "item", null],
      ["Lomo saltado", 35, "item", null],
      ["2 Chicha morada", 16, "item", null],
      ["PROMO", 5, "discount", null],
      ["Propina", 9.1, "tip", "igual"],
      ["Raro", 3, "item", null],
    ]);
  });

  it("la voz: receipt.transcribe y LUEGO receipt.voice con la nota; sin palabras no se pide la lectura", async () => {
    const { browser, llamadas } = await montarIA();
    const res = await postVoz(browser);
    expect(res.status).toBe(200);
    const b = (await res.json()) as BoletaWorker;
    expect(llamadas.map((l) => (l.tipo === "audio" ? l.input.task : (l.input as WebChatInput).task))).toEqual(["receipt.transcribe", "receipt.voice"]);
    const t = llamadas[0]!.input as WebTranscriptionInput;
    expect([t.mimeType, t.filename, t.language]).toEqual(["audio/webm;codecs=opus", "nota.webm", "es"]);
    const v = llamadas[1]!.input as WebChatInput;
    const msgs = v.body.messages as { role: string; content: string }[];
    expect(msgs[1]!.content).toBe("Dictated note:\npizza 40 Luis y yo, lomo 35 Ana");
    expect(msgs[0]!.content).toContain('"$" alone → "USD"');
    expect(b.transcripcion).toBe("pizza 40 Luis y yo, lomo 35 Ana");
    expect(b.origen).toBe("voz");

    const vacia = await montarIA({ transcribir: () => ({ ok: true, status: 200, body: { text: "  " } }) });
    const r2 = await postVoz(vacia.browser);
    expect(((await r2.json()) as BoletaWorker).lineas).toEqual([]);
    expect(vacia.llamadas).toHaveLength(1);
  });

  it("una cuenta solo Grupos también divide boletas; los errores de plan y cupo salen como siempre", async () => {
    const solo = await montarIA({ kind: "groups_only" });
    expect((await postJson(solo.browser, "/api/ia/boleta/foto", { imagen: JPEG })).status).toBe(200);

    const pro = await montarIA({ chat: () => ({ ok: false, error: "pro_required", detail: "trial" }) });
    const r = await postJson(pro.browser, "/api/ia/boleta/foto", { imagen: JPEG });
    expect(r.status).toBe(403);
    expect(await r.json()).toEqual({ error: "requiere_pro", motivo: "prueba_agotada" });

    const mal = await montarIA();
    expect((await postJson(mal.browser, "/api/ia/boleta/foto", { imagen: "data:text/plain;base64,AAAA" })).status).toBe(400);
    expect((await postJson(mal.browser, "/api/ia/boleta/foto", { imagen: JPEG, frase: "x".repeat(501) })).status).toBe(400);
    expect(mal.llamadas).toHaveLength(0);
  });

  it("sin ningún consumo no hay boleta; el prompt sin divisa no adivina el «$»", () => {
    expect(boletaDeRespuesta({ lines: [{ description: "Propina", amount: 5, kind: "tip", people: [] }] }, "foto").lineas).toEqual([]);
    expect(boletaDeRespuesta(null, "voz")).toEqual({ origen: "voz", comercio: null, divisa: null, totalImpreso: null, lineas: [] });
    expect(promptDeBoleta(null)).toContain(`null (a "$" alone does not say which dollar it is)`);
  });
});

// ─── Quién es quién (la página) ─────────────────────────────────────────────────────────────────────────────────

describe("personasDeLinea y lineasDeBoleta (ReceiptPeopleMatcher y ReceiptSplitDraftLogic)", () => {
  const P: PersonaDeBoleta[] = [
    { clave: "yo", nombre: "Yo", esTu: true },
    { clave: "p0", nombre: "Ana María", esTu: false },
    { clave: "p1", nombre: "Luis", esTu: false },
  ];

  it("@me es quien usa la web, @all todos; casa sin tildes y por la primera palabra; lo demás no casa", () => {
    expect(personasDeLinea(["@me", "luís", "ana"], P)).toEqual({ claves: ["yo", "p1", "p0"], todos: false, sinCasar: [] });
    expect(personasDeLinea(["@all"], P)).toEqual({ claves: [], todos: true, sinCasar: [] });
    expect(personasDeLinea(["Carla", "Luis"], P)).toEqual({ claves: ["p1"], todos: false, sinCasar: ["Carla"] });
  });

  it("una línea con alguien que no está queda entre todos; los extras dichos entran solo en «Dividir una boleta»", () => {
    const leidas = boletaDeRespuesta(
      { ...LEIDA, lines: [...LEIDA.lines, { description: "Vino", amount: 30, kind: "item", people: ["Carla", "Luis"], chargeSplit: null }] },
      "foto",
    ).lineas;
    const { lineas, sinCasar } = lineasDeBoleta(leidas, P, true);
    expect(sinCasar).toEqual(["Carla"]);
    expect(lineas.find((l) => l.descripcion === "Vino")!.personas).toEqual([]);
    expect(lineas.find((l) => l.descripcion === "Pizza familiar")!.personas).toEqual(["p1", "yo"]);
    expect(lineas.find((l) => l.tipo === "tip")!.reparto).toBe("igual");
    expect(lineas.find((l) => l.tipo === "discount")!.reparto).toBe("fuera");
    expect(lineasDeBoleta(leidas, P, false).lineas.find((l) => l.tipo === "tip")!.reparto).toBe("fuera");
  });

  it("el aviso del total impreso no salta por una propina que pidió la frase", () => {
    const ls = [item(100), item(75), cargo("tip", 17.5, "proporcional")];
    expect(sumaLeida(ls, 175)).toBe(17500);
    expect(sumaLeida(ls, 190)).toBe(19250);
    expect(sumaLeida(ls, null)).toBe(19250);
  });
});
