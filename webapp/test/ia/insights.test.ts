/**
 * IA de Yala web, parte 9 (YAL-581): insights, tendencias, gastos hormiga y presupuestos sugeridos. Sin red: el binding
 * `GATEWAY_WEB_AI` es un stub que contesta como el gateway y apunta cada llamada. Cero llamadas a proveedores.
 *
 * Lo que fija: cada ruta llama a su tarea con los datos que calcula el Worker (nunca los de la página), no llama si no hay
 * nada que contar, filtra lo que la IA inventa (ids, cifras), pasa el 403 de plan y el 429 de cupo, y la página guarda
 * cada respuesta por período y filtro para no gastar cupo al navegar.
 */
import { afterEach, describe, expect, it } from "vitest";
import {
  candidataDeAjuste,
  candidatasNuevas,
  hormigaDeRespuesta,
  leerPeticionDeInsights,
  leerVistas,
  periodoDelMes,
  puntosDeTendencias,
  tarjetasDeRespuesta,
  type AIGatewayBinding,
  type RespuestaDeHormiga as HormigaWorker,
  type RespuestaDeInsights as InsightsWorker,
  type RespuestaDePresupuestosSugeridos as SugeridosWorker,
  type RespuestaDeTendencias as TendenciasWorker,
  type WebAIResult,
  type WebChatInput,
} from "../../src/worker/ia";
import { redondearLimite, tipicoDelMes } from "../../src/worker/lecturas/sugerenciaDeLimite";
import {
  ApiError,
  claveDeCacheIA,
  claveDeErrorInsights,
  datosDeSugerencia,
  leerCacheIA,
  olvidarCacheIA,
  pedirInsightsIA,
  type RespuestaDeHormiga as HormigaPagina,
  type RespuestaDeInsights as InsightsPagina,
  type RespuestaDePresupuestosSugeridos as SugeridosPagina,
  type RespuestaDeTendencias as TendenciasPagina,
  type SugerenciaDePresupuesto,
} from "../../src/client/app/api";
import { tInsights } from "../../src/client/i18n/areas/ia";
import { BASE, world, type World } from "../fakes";
import { IDS, sembrarInsights } from "./insights-datos";

// Los espejos de la página casan con los del Worker, en los dos sentidos (en compilación).
const _a: InsightsPagina = {} as InsightsWorker;
const _b: InsightsWorker = {} as InsightsPagina;
const _c: TendenciasPagina = {} as TendenciasWorker;
const _d: TendenciasWorker = {} as TendenciasPagina;
const _e: HormigaPagina = {} as HormigaWorker;
const _f: HormigaWorker = {} as HormigaPagina;
const _g: SugeridosPagina = {} as SugeridosWorker;
const _h: SugeridosWorker = {} as SugeridosPagina;
void [_a, _b, _c, _d, _e, _f, _g, _h];

const chat = (o: unknown): WebAIResult => ({ ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content: JSON.stringify(o) } }] } });

const RESPUESTAS: Record<string, unknown> = {
  "insights.cards": {
    hero: "Gastaste **S/ 1,903**.",
    cards: [
      { icon: "cart.fill", text: "Comida va en **S/ 388**.", sentiment: "attention", tip: "Mira el súper." },
      { icon: "<script>", text: "Sin icono válido.", sentiment: "rarísimo" },
      { icon: "x", text: "   " },
    ],
    funFact: null,
  },
  "insights.cashflow": { comment: "Cerrarías enero con **S/ 10,804**." },
  "insights.deviation": { comment: "Café se pasó por **S/ 38**." },
  "trends.summary": { bullets: [
    { chart: "trend", text: "Uno." },
    { chart: "COMPARISON", text: "Dos." },
    { chart: "cashflow", text: "Tres." },
    { chart: "weekday", text: "Cuatro." },
    { chart: "trend", text: "Cinco, de más." },
  ] },
  "insights.ants": { merges: [{ ids: ["g1", "g2", "g3", "g99"] }, { ids: ["g1", "g4"] }], tip: "Starbucks suma **S/ 144**." },
  "budgets.suggest": { suggestions: [
    { id: `a-${IDS.presSuper}`, reason: "Gastas unos S/ 500." },
    { id: "a-inventado", reason: "No existe." },
    { id: `a-${IDS.presSuper}`, reason: "Repetida." },
    { id: `n-${IDS.restaurantes}`, reason: "  " },
    { id: `n-${IDS.cafe}`, reason: "Los cafés suman S/ 176." },
  ], advice: "Bien." },
};

interface Opciones {
  responder?: (l: WebChatInput) => WebAIResult;
  sinDatos?: boolean;
  extra?: (w: World, u: Parameters<World["supabase"]["seed"]>[1]) => void;
}

async function montar(opts: Opciones = {}) {
  const llamadas: WebChatInput[] = [];
  const binding: AIGatewayBinding = {
    runChatTask: async (_token, input) => {
      llamadas.push(input);
      return opts.responder ? opts.responder(input) : chat(RESPUESTAS[input.task] ?? {});
    },
    runTranscriptionTask: async () => ({ ok: false, error: "invalid" }),
  };
  const w = await world({ GATEWAY_WEB_AI: binding });
  const ana = w.supabase.darPermisoIA(w.supabase.addUser({ email: "ana@yala.test", kind: "complete" }));
  if (opts.sinDatos) {
    w.supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  } else {
    sembrarInsights(w, ana);
  }
  opts.extra?.(w, ana);
  await w.socialLogin(ana);
  return { w, llamadas };
}

async function post(w: World, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return w.browser.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const sistema = (l: WebChatInput) => (l.body.messages as { role: string; content: string }[])[0]!.content;
const usuario = (l: WebChatInput) => (l.body.messages as { role: string; content: string }[])[1]!.content;
const datos = (l: WebChatInput) => JSON.parse(usuario(l).slice(usuario(l).indexOf("\n") + 1)) as Record<string, unknown>;

/** Un presupuesto de café que ya se pasó en enero (6 × 12 + 2 × 8 = 88 contra 50): da desviaciones. */
const conCafePasado: Opciones["extra"] = (w, u) =>
  w.supabase.seed("budgets", u, [
    { sync_id: "bbbbbbbb-0000-4000-8000-000000000003", name: "Café", currency_code: "PEN", limit_amount: 50, period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [IDS.cafe], account_ids: [], tag_refs: [], is_active: true, include_shared_expenses: false },
  ]);

describe("/api/ia/insights", () => {
  it("pide tarjetas, flujo y desviaciones con las cifras del Worker, y limpia lo que contesta la IA", async () => {
    const { w, llamadas } = await montar({ extra: conCafePasado });
    const res = await post(w, "/api/ia/insights", { consulta: "periodo=mes", idioma: "es-PE" });
    expect(res.status).toBe(200);
    const body = (await res.json()) as InsightsWorker;
    expect(llamadas.map((l) => l.task).sort()).toEqual(["insights.cards", "insights.cashflow", "insights.deviation"]);

    const cards = llamadas.find((l) => l.task === "insights.cards")!;
    expect(sistema(cards)).toContain("Analizas EXCLUSIVAMENTE los datos agregados proporcionados.");
    expect(sistema(cards)).toContain("Spanish (Peru) (es-PE)");
    expect(sistema(cards)).toContain("S/ NÚMERO");
    const d = datos(cards);
    // Las cifras salen de la lectura del Worker: enero hasta el 14 (cobro de 5 000, gasto de 1 903).
    expect(d.total_income).toBe(5000);
    expect(d.total_expense).toBe(1903);
    expect(d.currency).toBe("PEN");
    expect((d.budgets_at_risk as { name: string }[]).map((b) => b.name)).toContain("Café");
    expect((d.subscriptions as { name: string }[])[0]!.name).toBe("Netflix");

    // Una tarjeta sin texto no sale; un icono raro pasa a «sparkles»; un tono raro, a neutral.
    expect(body.tarjetas!.titular).toBe("Gastaste **S/ 1,903**.");
    expect(body.tarjetas!.tarjetas).toEqual([
      { icono: "cart.fill", texto: "Comida va en **S/ 388**.", tono: "atencion", consejo: "Mira el súper." },
      { icono: "sparkles", texto: "Sin icono válido.", tono: "neutral", consejo: null },
    ]);

    const flujo = datos(llamadas.find((l) => l.task === "insights.cashflow")!);
    expect(flujo.startingBalance).toBe(10849);
    expect(flujo.plannedRestOfMonth).toEqual({ income: 0, expense: 45, count: 1 });
    expect(body.flujo).toEqual({ comentario: "Cerrarías enero con **S/ 10,804**." });

    const dev = datos(llamadas.find((l) => l.task === "insights.deviation")!);
    expect(dev.items).toEqual([{ name: "Café", planned: 50, actual: 88, excess: 38 }]);
    expect(body.desviaciones).toEqual({ comentario: "Café se pasó por **S/ 38**.", items: [{ nombre: "Café", limite: 50, gastado: 88, exceso: 38 }] });
  });

  it("solo las vistas pedidas, y sin desviaciones no se pregunta por ellas", async () => {
    const { w, llamadas } = await montar();
    const res = await post(w, "/api/ia/insights", { consulta: "periodo=mes", idioma: "es", vistas: ["flujo", "desviaciones"] });
    expect(res.status).toBe(200);
    // Ningún presupuesto se pasó en enero: solo el flujo.
    expect(llamadas.map((l) => l.task)).toEqual(["insights.cashflow"]);
    const body = (await res.json()) as InsightsWorker;
    expect(body.tarjetas).toBeNull();
    expect(body.desviaciones).toBeNull();
  });

  it("con filtros, el prompt lo dice y el flujo se lee del mes sin filtros", async () => {
    const { w, llamadas } = await montar();
    const res = await post(w, "/api/ia/insights", { consulta: `periodo=mes&no_cuenta=${IDS.bcp}`, idioma: "es", vistas: ["tarjetas"] });
    expect(res.status).toBe(200);
    // Ocultando la única cuenta no queda nada: no se pregunta.
    expect(llamadas).toHaveLength(0);
    const res2 = await post(w, "/api/ia/insights", { consulta: `periodo=mes&cuenta=${IDS.bcp}`, idioma: "es", vistas: ["tarjetas"] });
    expect(res2.status).toBe(200);
    expect(sistema(llamadas[0]!)).toContain("FILTROS ACTIVOS");
  });

  it("si la IA no contesta nada, la página ve el plan (403) o el cupo (429)", async () => {
    const pro = await montar({ responder: () => ({ ok: false, error: "pro_required" }) });
    const r1 = await post(pro.w, "/api/ia/insights", { consulta: "periodo=mes", idioma: "es" });
    expect(r1.status).toBe(403);
    expect(await r1.json()).toEqual({ error: "requiere_pro", motivo: "plan" });

    const dia = await montar({ responder: () => ({ ok: false, error: "rate", detail: "daily" }) });
    const r2 = await post(dia.w, "/api/ia/insights", { consulta: "periodo=mes", idioma: "es" });
    expect(r2.status).toBe(429);
    expect(await r2.json()).toEqual({ error: "limite", motivo: "dia" });
  });

  it("si contesta algo, sale lo que hay", async () => {
    const { w } = await montar({ responder: (l) => (l.task === "insights.cashflow" ? { ok: false, error: "rate", detail: "burst" } : chat(RESPUESTAS[l.task])) });
    const res = await post(w, "/api/ia/insights", { consulta: "periodo=mes", idioma: "es" });
    expect(res.status).toBe(200);
    const body = (await res.json()) as InsightsWorker;
    expect(body.tarjetas).not.toBeNull();
    expect(body.flujo).toBeNull();
  });

  it("una consulta o unas vistas que no son de la pantalla son entrada rota, sin llamar", async () => {
    const { w, llamadas } = await montar();
    expect((await post(w, "/api/ia/insights", { consulta: "periodo=mes&X-Evil=1" })).status).toBe(400);
    expect((await post(w, "/api/ia/insights", { consulta: "periodo=mes", vistas: ["todo"] })).status).toBe(400);
    expect((await post(w, "/api/ia/insights", { consulta: "periodo=nunca" })).status).toBe(400);
    expect(llamadas).toHaveLength(0);
  });
});

describe("/api/ia/tendencias", () => {
  it("pide trends.summary con las gráficas del período y devuelve hasta cuatro puntos", async () => {
    const { w, llamadas } = await montar();
    const res = await post(w, "/api/ia/tendencias", { consulta: "periodo=mes", idioma: "en" });
    expect(res.status).toBe(200);
    expect(llamadas.map((l) => l.task)).toEqual(["trends.summary"]);
    expect(sistema(llamadas[0]!)).toContain("El usuario está mirando la pestaña Tendencias de su app");
    expect(sistema(llamadas[0]!)).toContain("English (en)");
    const d = datos(llamadas[0]!);
    expect(d.cash_flow).toEqual({ income: 5000, expense: 1903, net: 3097, income_covers_expense_pct: 263 });
    expect((d.comparison as { previous_label: string }).previous_label).toBe("2026-12-01..2026-12-15");
    const body = (await res.json()) as TendenciasWorker;
    expect(body.puntos.map((p) => p.grafica)).toEqual(["tendencia", "comparacion", "flujo", "semana"]);
  });

  it("un período sin movimientos no pregunta", async () => {
    const { w, llamadas } = await montar({ sinDatos: true });
    const res = await post(w, "/api/ia/tendencias", { consulta: "periodo=mes", idioma: "es" });
    expect(await res.json()).toEqual({ puntos: [] });
    expect(llamadas).toHaveLength(0);
  });
});

describe("/api/ia/hormiga", () => {
  it("manda los grupos de diciembre con ids y suma las uniones en el Worker, sin ids inventados ni repetidos", async () => {
    const { w, llamadas } = await montar();
    const res = await post(w, "/api/ia/hormiga", { consulta: "periodo=2026-12-01_2026-12-31", idioma: "es" });
    expect(res.status).toBe(200);
    expect(llamadas.map((l) => l.task)).toEqual(["insights.ants"]);
    const d = datos(llamadas[0]!);
    expect((d.groups as { id: string; name: string }[]).map((g) => g.id)).toEqual(["g1", "g2", "g3", "g4"]);
    expect(d.ant_count).toBe(16);
    const body = (await res.json()) as HormigaWorker;
    // g99 no existe; la segunda unión repite g1 y se queda con uno solo: fuera.
    expect(body.uniones).toHaveLength(1);
    expect(body.uniones[0]!.veces).toBe(12);
    expect(body.uniones[0]!.total).toBe(144);
    expect(body.consejo).toBe("Starbucks suma **S/ 144**.");
  });

  it("sin gastos hormiga no pregunta", async () => {
    const { w, llamadas } = await montar();
    const res = await post(w, "/api/ia/hormiga", { consulta: "periodo=mes", idioma: "es" });
    expect(await res.json()).toEqual({ consejo: null, uniones: [] });
    expect(llamadas).toHaveLength(0);
  });
});

describe("/api/ia/presupuestos-sugeridos", () => {
  it("calcula las candidatas, deja que la IA elija y siempre usa la cifra del Worker", async () => {
    const { w, llamadas } = await montar();
    const res = await post(w, "/api/ia/presupuestos-sugeridos", { idioma: "es" });
    expect(res.status).toBe(200);
    expect(llamadas.map((l) => l.task)).toEqual(["budgets.suggest"]);
    const enviado = JSON.parse(usuario(llamadas[0]!)) as { currency: string; candidates: { id: string; kind: string; amount: number; currentLimit?: number; monthlyTotals: number[] }[] };
    expect(enviado.currency).toBe("PEN");
    // Súper (gasta 500 con un límite de 300), Restaurantes (210 → 250) y Café (176 → 180). Taxi pesa poco; Alquiler está bien.
    expect(enviado.candidates).toEqual([
      { id: `a-${IDS.presSuper}`, kind: "adjust", name: "Supermercado", amount: 500, currentLimit: 300, monthlyTotals: [500, 500, 500] },
      { id: `n-${IDS.restaurantes}`, kind: "new", name: "Restaurantes", amount: 250, monthlyTotals: [210, 210, 210] },
      { id: `n-${IDS.cafe}`, kind: "new", name: "Café", amount: 180, monthlyTotals: [176, 176, 176] },
    ]);
    const body = (await res.json()) as SugeridosWorker;
    // Fuera el id inventado, el repetido y el porqué vacío.
    expect(body.sugerencias.map((s) => [s.id, s.monto, s.porque])).toEqual([
      [`a-${IDS.presSuper}`, 500, "Gastas unos S/ 500."],
      [`n-${IDS.cafe}`, 180, "Los cafés suman S/ 176."],
    ]);
    expect(body.sugerencias[0]!.presupuesto).toBe(IDS.presSuper);
    expect(body.sugerencias[1]!.subcategoria).toBe(IDS.cafe);
    expect(body.consejo).toBe("Bien.");
    expect(body.vacio).toBeNull();
  });

  it("sin un mes completo de registros, no pregunta", async () => {
    const { w, llamadas } = await montar({ sinDatos: true });
    const res = await post(w, "/api/ia/presupuestos-sugeridos", { idioma: "es" });
    expect(await res.json()).toEqual({ sugerencias: [], consejo: null, vacio: "poca_historia" });
    expect(llamadas).toHaveLength(0);
  });

  it("el 403 de plan pasa tal cual", async () => {
    const { w } = await montar({ responder: () => ({ ok: false, error: "pro_required", detail: "trial" }) });
    const res = await post(w, "/api/ia/presupuestos-sugeridos", { idioma: "es" });
    expect(res.status).toBe(403);
    expect(await res.json()).toEqual({ error: "requiere_pro", motivo: "prueba_agotada" });
  });
});

describe("las piezas puras", () => {
  it("el redondeo y lo típico, como el iPhone", () => {
    expect([redondearLimite(176), redondearLimite(210), redondearLimite(1160), redondearLimite(500), redondearLimite(0)]).toEqual([180, 250, 1200, 500, 0]);
    expect(tipicoDelMes([100, 100, 900])).toBe(100);
    expect(tipicoDelMes([100, 300])).toBe(200);
    expect(tipicoDelMes([])).toBeNull();
  });

  it("un ajuste pide dos meses y más del 10 % de diferencia", () => {
    expect(candidataDeAjuste("x", "Súper", 300, "PEN", [500])).toBeNull();
    expect(candidataDeAjuste("x", "Súper", 300, "PEN", [320, 310])).toBeNull();
    expect(candidataDeAjuste("x", "Súper", 300, "PEN", [500, 500])?.monto).toBe(500);
  });

  it("los nuevos se repiten y pesan, y salen los tres que más", () => {
    const g = (id: string, totales: number[]) => ({ id, nombre: id, totales });
    const r = candidatasNuevas([g("a", [100, 0, 0]), g("b", [50, 50, 50]), g("c", [5, 5, 5]), g("d", [300, 300, 300]), g("e", [200, 200, 0]), g("f", [80, 90, 100])], 1000, "PEN");
    expect(r.map((c) => c.id)).toEqual(["n-d", "n-e", "n-f"]);
  });

  it("el mes como período y la lectura de la petición", () => {
    expect(periodoDelMes("2026-11-01")).toBe("2026-11-01_2026-11-30");
    expect(leerPeticionDeInsights({ consulta: "periodo=mes", idioma: "xx-YY-zz-ww" })?.idioma).toBe("es");
    expect(leerPeticionDeInsights({ consulta: "a".repeat(2000) })).toBeNull();
    expect(leerVistas({})).toEqual(["tarjetas", "flujo", "desviaciones"]);
    expect(leerVistas({ vistas: ["flujo", "flujo"] })).toEqual(["flujo"]);
  });

  it("las respuestas de la IA sin forma no rompen nada", () => {
    expect(tarjetasDeRespuesta({ cards: [] })).toBeNull();
    expect(puntosDeTendencias({ bullets: "no" })).toEqual([]);
    expect(hormigaDeRespuesta(null, { total: 0, compras: 0, aproximado: false, tope: 0, al_mes: null, grupos: [] })).toEqual({ consejo: null, uniones: [] });
  });
});

describe("la página", () => {
  const original = globalThis.fetch;
  afterEach(() => {
    globalThis.fetch = original;
    olvidarCacheIA("insights");
  });

  it("guarda cada respuesta por ruta, consulta e idioma, y la olvida al aplicar", async () => {
    let veces = 0;
    globalThis.fetch = (async () => {
      veces += 1;
      return Response.json({ puntos: [{ grafica: null, texto: "Hola" }] });
    }) as typeof fetch;
    const clave = claveDeCacheIA("insights", "periodo=mes", "es");
    expect(leerCacheIA(clave)).toBeNull();
    await pedirInsightsIA("insights", "periodo=mes", "es");
    expect(veces).toBe(1);
    expect(leerCacheIA(clave)).toEqual({ puntos: [{ grafica: null, texto: "Hola" }] });
    // Otro período u otro idioma es otra clave.
    expect(leerCacheIA(claveDeCacheIA("insights", "periodo=pasado", "es"))).toBeNull();
    expect(leerCacheIA(claveDeCacheIA("insights", "periodo=mes", "en"))).toBeNull();
    olvidarCacheIA("insights");
    expect(leerCacheIA(clave)).toBeNull();
  });

  it("un error no se guarda", async () => {
    globalThis.fetch = (async () => Response.json({ error: "requiere_pro", motivo: "plan" }, { status: 403 })) as typeof fetch;
    await expect(pedirInsightsIA("insights", "periodo=mes", "es")).rejects.toBeInstanceOf(ApiError);
    expect(leerCacheIA(claveDeCacheIA("insights", "periodo=mes", "es"))).toBeNull();
  });

  it("los textos de cada error: Pro sin reintentar, cupo del día y de la ráfaga", () => {
    const texto = (e: Parameters<typeof claveDeErrorInsights>[0]) => tInsights[claveDeErrorInsights(e)];
    expect(texto("pro")).toBe(tInsights.proTexto);
    expect(texto("prueba")).toBe(tInsights.proTexto);
    expect(texto("dia")).toBe(tInsights.limiteDia);
    expect(texto("rafaga")).toBe(tInsights.limiteRafaga);
    expect(texto("no_disponible")).toBe(tInsights.noDisponible);
  });

  it("«Crear» y «Ajustar» guardan la cifra calculada con la escritura directa", () => {
    const base: SugerenciaDePresupuesto = { id: "", clase: "nuevo", nombre: "Café", monto: 180, limite_actual: null, divisa: "PEN", totales: [], presupuesto: null, subcategoria: IDS.cafe, porque: "x" };
    expect(datosDeSugerencia(base)).toEqual({ id: null, datos: { nombre: "Café", limite: 180, divisa: "PEN", periodo: "monthly", subcategorias: [IDS.cafe] } });
    expect(datosDeSugerencia({ ...base, clase: "ajuste", presupuesto: IDS.presSuper, subcategoria: null, monto: 500, limite_actual: 300 })).toEqual({ id: IDS.presSuper, datos: { limite: 500 } });
    expect(datosDeSugerencia({ ...base, subcategoria: null })).toBeNull();
  });
});
