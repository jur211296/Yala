/**
 * YAL-861 en el Worker: sin el permiso de la cuenta no sale nada hacia la IA, el permiso se da y se quita desde la web, y el chat anota,
 * crea, pregunta y habla con el tono elegido. La IA es un doble que apunta cada llamada; Supabase, el de `fakes.ts`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { accionDeRespuesta, type AIGatewayBinding, type WebAIResult, type WebChatInput } from "../../src/worker/ia";
import { instruccionesDeTono, leerPermisos, prefsDelCambio, SIN_PERMISOS, VERSION_DE_CAPTURA, VERSION_DE_ESTADISTICAS } from "../../src/worker/lecturas/permisosIA";
import { resumenDeFilas, type FilaParaIA } from "../../src/worker/lecturas/resumenParaIA";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

const texto = (content: string): WebAIResult => ({ ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content } }] } });
const TAXI_Y_CAFE = JSON.stringify({
  transactions: [
    { amount: 18, date: "2027-01-15", note: "Taxi", isExpense: true, subcategoryHint: "Taxi" },
    { amount: 9, date: "2027-01-15", note: "Café", isExpense: true, subcategoryHint: null },
  ],
});

interface Opciones {
  prefs?: Record<string, string>;
  kind?: "complete" | "groups_only";
  responder?: (l: WebChatInput) => WebAIResult;
  /** La base todavía no tiene web9_20. */
  sinSql?: boolean;
  /** No se pueden leer las preferencias. */
  sinPrefs?: boolean;
}

async function montar(o: Opciones = {}) {
  const sb = await FakeSupabase.create();
  const llamadas: WebChatInput[] = [];
  let audios = 0;
  const rpcs: { p_prefs: Record<string, string>; p_hlc: string }[] = [];
  const ia: AIGatewayBinding = {
    runChatTask: async (_t, l) => {
      llamadas.push(l);
      if (o.responder) return o.responder(l);
      return l.task === "text.parse" ? texto(TAXI_Y_CAFE) : texto("Gastaste **S/ 645.50**.");
    },
    runTranscriptionTask: async () => {
      audios += 1;
      return { ok: true, status: 200, body: { text: " almuerzo veinticinco " } };
    },
  };
  const env = makeEnv({ GATEWAY_WEB_AI: ia });
  const ahora = Date.parse("2027-01-15T20:00:00Z");
  sb.now = () => ahora / 1000;
  const ana = sb.addUser({ email: "ana@yala.test", kind: o.kind ?? "complete" });
  const poner = (p: Record<string, string>) => {
    const filas = (sb.tables.get("user_preferences") ?? []) as unknown as { key: string }[];
    sb.tables.set("user_preferences", filas.filter((f) => !(f.key in p)) as never);
    sb.seed("user_preferences", ana, Object.entries(p).map(([key, value]) => ({ key, value })));
  };
  poner({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", ...(o.prefs ?? {}) });
  let romper = false;
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    if (url.pathname === "/rest/v1/rpc/web_set_ai_preferences") {
      if (o.sinSql) return Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });
      const a = JSON.parse(String(init?.body)) as (typeof rpcs)[number];
      rpcs.push(a);
      poner(a.p_prefs);
      return Response.json({ applied: Object.keys(a.p_prefs), stale: [] });
    }
    if (romper && url.pathname === "/rest/v1/user_preferences") return new Response("{}", { status: 500 });
    return sb.fetcher(input, init);
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(env, sb.jwks), appVerify: makeAppVerifier(env, sb.jwks), nowSec: () => ahora / 1000, nowMs: () => ahora });
  const b = new Browser((req: Request) => app.fetch(req, env));
  const start = await b.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", sb.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await b.request(back.toString());
  romper = o.sinPrefs === true;
  const pedir = async (ruta: string, cuerpo: unknown) => {
    const raw = JSON.stringify(cuerpo);
    const r = await b.request(ruta, { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
    return [r.status, (await r.json()) as Record<string, unknown>] as const;
  };
  const dictar = async () => {
    const f = new FormData();
    f.append("audio", new File([new Uint8Array(2048)], "nota.webm", { type: "audio/webm" }));
    f.append("idioma", "es-PE");
    const req = new Request(BASE, { method: "POST", body: f });
    const cuerpo = await req.arrayBuffer();
    const r = await b.request("/api/ia/dictado", { method: "POST", body: cuerpo, headers: { "Content-Type": req.headers.get("Content-Type")!, "Content-Length": String(cuerpo.byteLength), Origin: BASE } });
    return [r.status, (await r.json()) as Record<string, unknown>] as const;
  };
  const leer = async (ruta: string) => (await (await b.request(ruta)).json()) as Record<string, unknown>;
  return { pedir, dictar, leer, llamadas, rpcs, audios: () => audios };
}

const CHAT = { aiChatConsentAccepted: "true", aiCloudExploreConsent: "accepted" };
const CAPTURA = { aiDataConsentAccepted: "true" };
const di = (t: string, modo?: string) => ({ mensajes: [{ rol: "usuario", texto: t }], idioma: "es-PE", zona: "America/Lima", ...(modo ? { modo } : {}) });
const sistema = (l: WebChatInput) => (l.body.messages as { content: string }[])[0]!.content;

describe("BAN-07 · sin permiso no sale nada hacia la IA", () => {
  it.each([
    ["/api/ia/chat", di("¿En qué gasté más?"), "chat"],
    ["/api/ia/sugerencias", { idioma: "es" }, "chat"],
    ["/api/ia/captura/texto", { texto: "Almuerzo 25", idioma: "es", zona: "America/Lima" }, "captura"],
    ["/api/ia/captura/foto", { imagen: "x" }, "captura"],
    ["/api/ia/insights", { idioma: "es", periodo: "este_mes" }, "estadisticas"],
    ["/api/ia/tendencias", { idioma: "es" }, "estadisticas"],
    ["/api/ia/hormiga", { idioma: "es" }, "estadisticas"],
    ["/api/ia/presupuestos-sugeridos", { idioma: "es" }, "estadisticas"],
  ])("%s", async (ruta, cuerpo, permiso) => {
    const m = await montar();
    expect(await m.pedir(ruta, cuerpo)).toEqual([403, { error: "permiso", permiso }]);
    expect(m.llamadas).toHaveLength(0);
  });

  it("dictar pide el de voz, aunque el del chat esté dado", async () => {
    const m = await montar({ prefs: CHAT });
    expect(await m.dictar()).toEqual([403, { error: "permiso", permiso: "captura" }]);
    expect(m.audios()).toBe(0);
  });

  it("si el permiso se quitó en el iPhone, la web lo respeta", async () => {
    const m = await montar({ prefs: { ...CHAT, aiChatConsentAccepted: "false" } });
    expect((await m.pedir("/api/ia/chat", di("¿En qué gasté más?")))[0]).toBe(403);
    expect(await m.leer("/api/ia/permisos")).toMatchObject({ chat: false });
    expect(m.llamadas).toHaveLength(0);
  });

  it("si no se puede leer, no se llama", async () => {
    const m = await montar({ prefs: CHAT, sinPrefs: true });
    expect((await m.pedir("/api/ia/chat", di("¿En qué gasté más?")))[0]).toBe(503);
    expect(m.llamadas).toHaveLength(0);
  });
});

describe("BAN-07 y BAN-44 · se dan, se quitan y se eligen desde la web", () => {
  it("aceptar el chat guarda sus dos claves en la cuenta, y entonces responde", async () => {
    const m = await montar();
    expect(await m.pedir("/api/ia/permisos/guardar", { permiso: "chat", dado: true })).toEqual([200, { ...SIN_PERMISOS, chat: true }]);
    expect(m.rpcs[0]!.p_prefs).toEqual(CHAT);
    expect(m.rpcs[0]!.p_hlc).toMatch(/^2027-01-15T/);
    expect((await m.pedir("/api/ia/chat", di("¿En qué gasté más?")))[0]).toBe(200);
    await m.pedir("/api/ia/permisos/guardar", { permiso: "chat", dado: false });
    expect(m.rpcs[1]!.p_prefs).toEqual({ aiChatConsentAccepted: "false" });
    expect((await m.pedir("/api/ia/chat", di("¿En qué gasté más?")))[0]).toBe(403);
  });

  it("sin el SQL aplicado dice que no se guardó y la IA sigue sin usarse", async () => {
    const m = await montar({ sinSql: true });
    const [status, cuerpo] = await m.pedir("/api/ia/permisos/guardar", { permiso: "chat", dado: true });
    expect([status, cuerpo.error]).toEqual([409, "escritura_apagada"]);
    expect((await m.pedir("/api/ia/chat", di("hola")))[0]).toBe(403);
  });

  it.each([{}, { permiso: "todo", dado: true }, { permiso: "chat" }, { tono: "grosero" }, { enfoque: "x" }, null])("no se entiende: %j", (c) => expect(prefsDelCambio(c)).toBeNull());

  it("solo «true» es un sí, y Estadísticas pide su versión", () => {
    expect(leerPermisos([])).toEqual(SIN_PERMISOS);
    expect(leerPermisos([{ key: "aiChatConsentAccepted", value: "true" }]).chat).toBe(false);
    expect(leerPermisos([{ key: "aiInsightsConsentAccepted", value: "true" }]).estadisticas).toBe(false);
    expect(leerPermisos([{ key: "aiDataConsentAccepted", value: "1" }]).captura).toBe(false);
  });

  it("la web acepta los mismos textos que la app: las versiones no se separan", () => {
    const swift = readFileSync(new URL("../../../Yala/App/Services/AppPreferences.swift", import.meta.url), "utf8");
    expect(swift).toMatch(new RegExp(`static let processing = ${VERSION_DE_CAPTURA}\\b`));
    expect(swift).toMatch(new RegExp(`static let insights = ${VERSION_DE_ESTADISTICAS}\\b`));
  });

  it("con tono directo y humor en el iPhone, el chat de la web recibe ese tono", async () => {
    const m = await montar({ prefs: { ...CHAT, insightsTone: "sarcastic", insightsFocus: "saver" } });
    await m.pedir("/api/ia/chat", di("¿En qué gasté más?"));
    expect(sistema(m.llamadas[0]!)).toContain("directo y con humor sutil");
    expect(sistema(m.llamadas[0]!)).toContain("oportunidades de ahorro");
    expect(instruccionesDeTono(SIN_PERMISOS)).toBe("");
  });
});

describe("BAN-08, BAN-41 y BAN-42 · anotar, crear y dictar", () => {
  it("«Taxi 18 y café 9» vuelve en dos propuestas, sin preguntarle al chat", async () => {
    const m = await montar({ prefs: CHAT });
    const [status, r] = await m.pedir("/api/ia/chat", di("Taxi 18 y café 9", "registrar"));
    expect(status).toBe(200);
    expect(r.tipo).toBe("propuestas");
    expect((r.captura as { propuestas: { importe: number }[] }).propuestas.map((p) => p.importe)).toEqual([18, 9]);
    expect(m.llamadas.map((l) => l.task)).toEqual(["text.parse"]);
  });

  it("lo que iba a anotar y no trae monto se contesta como pregunta", async () => {
    const m = await montar({ prefs: CHAT, responder: (l) => (l.task === "text.parse" ? texto('{"transactions":[]}') : texto("Vas bien.")) });
    expect(await m.pedir("/api/ia/chat", di("gasté mucho en taxis", "registrar"))).toEqual([200, { respuesta: "Vas bien." }]);
  });

  it("en duda, la IA dice qué quiso la persona", async () => {
    const con = async (accion: string, modo = "auto") => (await montar({ prefs: CHAT, responder: (l) => (l.task === "text.parse" ? texto(TAXI_Y_CAFE) : texto(accion)) })).pedir("/api/ia/chat", di("x", modo));
    expect(await con('{"yala_accion":"crear","que":"presupuesto"}')).toEqual([200, { tipo: "crear", que: "presupuesto" }]);
    expect(await con('{"yala_accion":"ambiguo"}')).toEqual([200, { tipo: "ambiguo" }]);
    expect((await con('{"yala_accion":"registrar"}'))[1].tipo).toBe("propuestas");
    // «Solo preguntar» nunca termina en un formulario ni enseña el JSON.
    expect((await con('{"yala_accion":"ambiguo"}', "preguntar"))[0]).toBe(503);
  });

  it("una acción mal escrita no se le enseña a la persona", () => {
    expect(accionDeRespuesta("Gastaste 20")).toBeNull();
    expect(accionDeRespuesta('```json\n{"yala_accion":"registrar"}\n```')).toEqual({ accion: "registrar" });
    expect(accionDeRespuesta('{"yala_accion":"crear","que":"nave"}')).toBe("rota");
    expect(accionDeRespuesta('{"yala_accion":')).toBe("rota");
  });

  it("dictar devuelve el texto y no registra nada", async () => {
    const m = await montar({ prefs: CAPTURA });
    expect(await m.dictar()).toEqual([200, { texto: "almuerzo veinticinco" }]);
    expect(m.llamadas).toHaveLength(0);
    expect(m.rpcs).toHaveLength(0);
  });
});

describe("BAN-46 · las cifras de Estadísticas viajan ya calculadas", () => {
  const gasto = (dia: string, valor: number, categoria = "Comida"): FilaParaIA => ({ dia, ingreso: false, valor, categoria, subcategoria: null, nota: null });
  // 2027-01-15 es viernes. Los viernes gasta 100; los lunes, 10.
  const filas = [...["2026-12-18", "2026-12-25", "2027-01-01", "2027-01-08", "2027-01-15"].map((d) => gasto(d, 100)), gasto("2027-01-04", 10), gasto("2027-01-11", 10)];

  it("«¿Qué día de la semana gasto más?»: el viernes, con su promedio", () => {
    const r = resumenDeFilas(filas, "2027-01-15", false) as { weekday_pattern_last_30_days: { most_expensive_weekday: string; weekdays: { weekday: string; average_per_day: number }[] } };
    expect(r.weekday_pattern_last_30_days.most_expensive_weekday).toBe("Friday");
    expect(r.weekday_pattern_last_30_days.weekdays[0]).toMatchObject({ weekday: "Friday", average_per_day: 100 });
  });

  it("el mes va contra el mismo día del anterior, y una devolución resta", () => {
    const r = resumenDeFilas([gasto("2027-01-10", 50), gasto("2027-01-12", -20), gasto("2026-12-10", 40), gasto("2026-12-28", 500)], "2027-01-15", false) as Record<string, Record<string, unknown>>;
    expect(r.this_month).toMatchObject({ month: "2027-01", expense: 30, top_categories: [{ name: "Comida", total: 30 }] });
    expect(r.last_month_to_same_day).toMatchObject({ month: "2026-12", through: "2026-12-15", expense: 40 });
    expect(r.monthly_history_summary).toMatchObject({ highest_expense_month: "2026-12", highest_expense: 540 });
  });

  it("con «Solo gastos» no viajan ingresos ni neto", () => {
    const con = resumenDeFilas([gasto("2027-01-10", 50), { ...gasto("2027-01-02", 900), ingreso: true }], "2027-01-15", true);
    expect(JSON.stringify(con)).not.toMatch(/income|net/);
  });

  it("un gasto de más del doble de lo normal en su categoría sale como raro", () => {
    const r = resumenDeFilas([gasto("2026-11-02", 20), gasto("2026-11-20", 20), gasto("2027-01-10", 90), gasto("2027-01-11", 35)], "2027-01-15", false);
    expect(r.unusual_expenses_last_30_days).toEqual([expect.objectContaining({ date: "2027-01-10", amount: 90, usual_amount_in_category: 20, times_usual: 4.5 })]);
  });
});
