/**
 * Presupuestos: crear con alertas, otros meses, asistente y propuestas (YAL-870). Cada ejemplo de los cuatro tickets, por las rutas de
 * verdad y con las piezas que pinta la página. El reloj está en el 17-dic-2026 a mediodía de Lima.
 */
import { beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import type { DetalleDePresupuesto, ListaDePresupuestos } from "../../src/worker/lecturas/presupuestos";
import { DESPLAZAMIENTOS } from "../../src/worker/lecturas/presupuestos";
import type { GastadoDelPeriodo, PropuestasDePresupuesto } from "../../src/client/app/api";
import { LANGS } from "../../src/client/i18n";
import { TEXTOS as BASICOS } from "../../src/client/i18n/areas/presupuestos";
import { TEXTOS } from "../../src/client/i18n/areas/presupuestos-paridad";
import { BASE, Browser, FakeSupabase, makeEnv, MemoryD1, TURNSTILE_OK } from "../fakes";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));

/* eslint-disable @typescript-eslint/no-explicit-any */
const de = async (f: string) => (await import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href)) as any;
let hoja: any, lista: any, periodo: any, gota: any, alertas: any, asistente: any, paraTi: any, prefs: any;
beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
  [hoja, lista, periodo, gota, alertas, asistente, paraTi, prefs] = await Promise.all(["PresupuestoDetalle.tsx", "Presupuestos.tsx", "presupuestos/Periodo.tsx", "presupuestos/Gota.tsx", "presupuestos/Alertas.tsx", "presupuestos/Asistente.tsx", "presupuestos/ParaTi.tsx", "preferencias.ts"].map(de));
});

const es = TEXTOS.es;
const HOY = "2026-12-17";
const AHORA_MS = Date.parse(`${HOY}T17:00:00Z`);
const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [BCP, BBVA] = [id("a", 1), id("a", 2)];
const [ALIMENTACION, TRANSPORTE] = [id("b", 1), id("b", 2)];
const [SUPER, REST, TAXI] = [id("c", 1), id("c", 2), id("c", 3)];
const [COMIDA, VIAJES, SALIDAS] = [id("d", 1), id("d", 2), id("d", 3)];

let n = 0;
const tx = (dia: string, amount: number, sub: string, o: object = {}) => ({
  sync_id: id("e", ++n), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: null, category_ref: sub === TAXI ? TRANSPORTE : ALIMENTACION, subcategory_ref: sub, account_ref: BCP, tag_refs: [],
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, ...o,
});
const pre = (sync_id: string, name: string, limit: number, subs: string[], o: object = {}) => ({
  sync_id, name, currency_code: "PEN", limit_amount: limit.toFixed(4), period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: subs, account_ids: [], tag_refs: [], is_active: true,
  include_shared_expenses: true, is_favorite: false, favorite_order: 0, limit_rule: null, limit_rule_percent: null, alert_enabled: false, alert_thresholds: null, created_at: "2026-05-01T12:00:00Z", ...o,
});

type Llamada = { fn: string; args: Record<string, any> };
const plano = (l: Llamada) => Object.assign({}, ...Object.values(l.args.p_fields ?? {})) as Record<string, unknown>;

async function montar(presupuestos: object[], txs: object[], o: { sinSql?: boolean; pro?: boolean; prefs?: object[] } = {}) {
  const sb = await FakeSupabase.create();
  const db = new MemoryD1();
  const env = makeEnv({ DRAFTS_DB: db as never });
  sb.now = () => AHORA_MS / 1000;
  sb.accessTtl = 50 * 365 * 86_400;
  const llamadas: Llamada[] = [];
  const ana = sb.addUser({ email: "ana@yala.test", kind: "complete" });
  if (o.pro) db.derecho(ana.id.toLowerCase(), "com.yala.pro.yearly", AHORA_MS + 86_400_000 * 200);
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const fn = /\/rest\/v1\/rpc\/(web_\w+)$/.exec(new URL(input instanceof Request ? input.url : String(input)).pathname)?.[1];
    if (!fn) return sb.fetcher(input, init);
    llamadas.push({ fn, args: JSON.parse(String(init?.body)) });
    if (fn !== "web_set_budget_alerts") return Response.json({ op: "upsert", noop: false });
    return o.sinSql ? Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 }) : Response.json({ applied: true });
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(env, sb.jwks), appVerify: makeAppVerifier(env, sb.jwks), nowSec: () => AHORA_MS / 1000, nowMs: () => AHORA_MS });
  const b = new Browser((r: Request) => app.fetch(r, env));
  sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }, ...(o.prefs ?? [])] as never);
  sb.seed("accounts", ana, [{ sync_id: BCP, name: "BCP", currency_code: "PEN", type: "General", is_archived: false }, { sync_id: BBVA, name: "BBVA", currency_code: "EUR", type: "General", is_archived: false }]);
  sb.seed("categories", ana, [{ sync_id: ALIMENTACION, name: "Alimentación", is_income: false, icon_name: "fork.knife", color_hex: "#F59E0B", is_visible: true }, { sync_id: TRANSPORTE, name: "Transporte", is_income: false, icon_name: "car.fill", color_hex: "#0EA5E9", is_visible: true }]);
  sb.seed("subcategories", ana, [[SUPER, "Supermercado", ALIMENTACION], [REST, "Restaurantes", ALIMENTACION], [TAXI, "Taxi", TRANSPORTE]].map(([sync_id, name, category_ref]) => ({ sync_id, name, category_ref, icon_name: "tag.fill", color_hex: null, is_visible: true })) as never);
  sb.seed("budgets", ana, presupuestos as never);
  sb.seed("tx_items", ana, txs as never);
  const start = await b.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", sb.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await b.request(back.toString());
  return {
    llamadas,
    pedir: (ruta: string) => b.request(ruta),
    leer: async <T>(ruta: string) => (await (await b.request(ruta)).json()) as T,
    mandar: async (ruta: string, cuerpo: object) => {
      const raw = JSON.stringify(cuerpo);
      const r = await b.request(ruta, { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
      return { status: r.status, body: (await r.json()) as Record<string, unknown> };
    },
  };
}
const detalle = async (w: Awaited<ReturnType<typeof montar>>, b: string, q = "") => (await w.leer<{ presupuesto: DetalleDePresupuesto }>(`/api/presupuestos/detalle?id=${b}${q}`)).presupuesto;

describe("las alertas (PRE-07, PRE-08)", () => {
  const nuevo = { nombre: "Comida", limite: 1000, divisa: "PEN", periodo: "monthly", subcategorias: [SUPER] };
  it("«Comida» de S/ 1,000 nace con 75 y 100, y con el interruptor general encendido", async () => {
    const w = await montar([], []);
    const r = await w.mandar("/api/presupuestos/guardar", nuevo);
    expect(r).toMatchObject({ status: 201, body: { creada: true, avisos_encendidos: true } });
    expect(plano(w.llamadas[0]!)).toMatchObject({ alert_enabled: true, alert_thresholds: ["75", "100"] });
    expect(w.llamadas[1]).toMatchObject({ fn: "web_set_budget_alerts", args: { p_on: true } });
  });
  it("sin la migración aplicada se crea igual y dice dónde encenderlas", async () => {
    const r = await (await montar([], [], { sinSql: true })).mandar("/api/presupuestos/guardar", nuevo);
    expect(r).toMatchObject({ status: 201, body: { avisos_encendidos: false } });
    expect(hoja.mensajeAlCrear(r.body)).toBe(`Presupuesto creado. ${es.alertas.enElIphone}.`);
    expect(hoja.mensajeAlCrear({})).toBe("Presupuesto creado");
  });
  it("con ellas ya encendidas, o creado sin alertas, no escribe la preferencia", async () => {
    const con = await montar([], [], { prefs: [{ key: "budgetAlertsEnabled", value: "true" }] });
    expect((await con.mandar("/api/presupuestos/guardar", nuevo)).body.avisos_encendidos).toBe(true);
    const sin = await montar([], []);
    await sin.mandar("/api/presupuestos/guardar", { ...nuevo, alertas: [] });
    expect([con, sin].map((w) => w.llamadas.map((l) => l.fn))).toEqual([["web_upsert_budget"], ["web_upsert_budget"]]);
    expect(plano(sin.llamadas[0]!).alert_enabled).toBe(false);
  });
  it("se cambian después, con porcentajes propios, y el detalle las dice", async () => {
    const w = await montar([pre(COMIDA, "Comida", 1000, [SUPER], { alert_enabled: true, alert_thresholds: ["100", "75"] })], []);
    expect((await detalle(w, COMIDA)).alertas).toEqual([75, 100]);
    await w.mandar("/api/presupuestos/guardar", { id: COMIDA, alertas: [60, 90] });
    expect(plano(w.llamadas[0]!)).toEqual({ alert_thresholds: ["60", "90"] });
    for (const malas of [[0], [101], [7.5], "75"]) expect((await w.mandar("/api/presupuestos/guardar", { id: COMIDA, alertas: malas })).body).toEqual({ error: "entrada", campo: "alertas" });
    expect([alertas.alertasEnTexto([75, 100]), alertas.alertasEnTexto([])]).toEqual(["75 %, 100 %", es.asistente.sinAvisos]);
    expect(["1", "60", "100", "0", "101", "7.5", ""].map(alertas.porcentajePropio)).toEqual([1, 60, 100, null, null, null, null]);
  });
  it("el formulario manda las alertas al crear y, al editar, solo si cambiaron", () => {
    const b = { nombre: "Comida", limite: "1000", divisa: "PEN", periodo: "monthly", desde: "", hasta: "", cuentas: [], subcategorias: [], etiquetas: [], naturalezas: [], regla: "fijo", porcentaje: "20", activo: true, conGrupos: true, alertas: [75, 100] };
    expect(hoja.datosDePresupuesto(b, null).alertas).toEqual([75, 100]);
    expect(hoja.datosDePresupuesto(b, b)).toEqual({});
    expect(hoja.datosDePresupuesto({ ...b, alertas: [] }, b)).toEqual({ alertas: [] });
  });
  it("el interruptor general se cambia desde Notificaciones", async () => {
    const w = await montar([], []);
    expect(await w.mandar("/api/presupuestos/alertas", { encendidas: false })).toEqual({ status: 200, body: { encendidas: false } });
    expect((await w.mandar("/api/presupuestos/alertas", { encendidas: "no" })).status).toBe(400);
  });
});

describe("otros tipos y otros períodos (PRE-12, PRE-32, PRE-35)", () => {
  const todos = [pre(COMIDA, "Comida", 500, [SUPER, REST]), pre(VIAJES, "Taxis", 100, [TAXI]), pre(SALIDAS, "Salidas", 90, [REST], { period_type: "weekly" })];
  it("cómo quedaron todos los de noviembre, en una sola respuesta", async () => {
    const w = await montar(todos, [tx("2026-11-04", -300, SUPER), tx("2026-11-20", -240, REST), tx("2026-11-21", -60, TAXI), tx("2026-12-02", -40, SUPER)]);
    const r = await w.leer<ListaDePresupuestos>("/api/presupuestos?periodo=mensual&desplazamiento=-1");
    expect(r.presupuestos.map((p) => [p.nombre, p.gastado, p.estado])).toEqual([["Comida", 540, "excedido"], ["Taxis", 60, "en_camino"]]);
    expect(r).toMatchObject({ tipo: "mensual", desplazamiento: -1, fechas: { desde: "2026-11-01", hasta: "2026-11-30" }, tipos: { semanal: 1, mensual: 2, anual: 0, unico: 0 } });
    expect(hoja.rotuloDeLaCifra({ ...r.presupuestos[1]!, hoy: r.hoy })).toBe("Te sobró");
  });
  it("un tipo sin presupuestos dice cuál falta y trae sus fechas; se abre en el primero que tenga", async () => {
    const r = await (await montar(todos, [])).leer<ListaDePresupuestos>("/api/presupuestos?periodo=anual");
    expect(r).toMatchObject({ presupuestos: [], fechas: { desde: "2026-01-01", hasta: "2026-12-31" } });
    expect(es.vacio.mensual).toBe("Aún no tienes presupuestos mensuales");
    const cuantos = { semanal: 0, mensual: 0, anual: 0, unico: 0 };
    expect([{ ...cuantos, mensual: 1, semanal: 2 }, { ...cuantos, anual: 1 }, cuantos].map(lista.tipoInicial)).toEqual(["mensual", "anual", "mensual"]);
  });
  it("sin pedir tipo, la lista es la de siempre: la usan el Panel y la IA", async () => {
    const r = await (await montar(todos, [])).leer<ListaDePresupuestos>("/api/presupuestos");
    expect([r.presupuestos.length, r.tipo, r.fechas]).toEqual([3, null, null]);
  });
  it("un semanal llega a hace dos años, y los topes son los mismos en la página y el servidor", async () => {
    const w = await montar(todos, []);
    expect((await detalle(w, SALIDAS, "&desplazamiento=-104")).periodo).toEqual({ desde: "2024-12-16", hasta: "2024-12-22" });
    expect((await w.pedir(`/api/presupuestos/detalle?id=${SALIDAS}&desplazamiento=-521`)).status).toBe(400);
    expect((await w.pedir("/api/presupuestos?periodo=quincenal")).status).toBe(400);
    expect(periodo.TOPES).toEqual({ semanal: DESPLAZAMIENTOS.weekly, mensual: DESPLAZAMIENTOS.monthly, anual: DESPLAZAMIENTOS.yearly, unico: DESPLAZAMIENTOS.unique });
  });
  it("saltar a un mes o a una semana calcula su desplazamiento, se esté donde se esté", () => {
    expect(periodo.desplazamientoDelMes("2025-11-01", 0, { desde: "2026-12-01", hasta: "2026-12-31" })).toBe(-13);
    // «Mi mes» del 25: se elige por el mes en que empieza.
    expect(periodo.desplazamientoDelMes("2026-09-01", -1, { desde: "2026-10-25", hasta: "2026-11-24" })).toBe(-2);
    const semanas = periodo.semanasDelMes("2026-11-01", 0, { desde: "2026-12-14", hasta: "2026-12-20" });
    expect(semanas.map((s: { n: number; desde: string }) => [s.n, s.desde])).toEqual([[-6, "2026-11-02"], [-5, "2026-11-09"], [-4, "2026-11-16"], [-3, "2026-11-23"], [-2, "2026-11-30"]]);
    expect(periodo.semanasDelMes("2026-11-01", -3, { desde: "2026-11-23", hasta: "2026-11-29" })).toEqual(semanas);
    expect(periodo.semanasDelMes("2027-01-01", 0, { desde: "2026-12-14", hasta: "2026-12-20" })[0]).toMatchObject({ n: 3, desde: "2027-01-04" });
  });
});

describe("cómo cierra el mes (PRE-10)", () => {
  const meses = ["2026-07", "2026-08", "2026-09", "2026-10", "2026-11"].flatMap((m) => [tx(`${m}-05`, -300, SUPER), tx(`${m}-25`, -300, SUPER)]);
  it("en la lista y en el detalle, la misma cifra, con lo que pasa de lo planeado y cuánto por día para llegar", async () => {
    const w = await montar([pre(COMIDA, "Comida", 500, [SUPER])], [...meses, tx("2026-12-05", -300, SUPER)]);
    const fila = (await w.leer<ListaDePresupuestos>("/api/presupuestos?periodo=mensual")).presupuestos[0]!;
    const d = await detalle(w, COMIDA);
    expect(fila.cierre).toMatchObject({ cierre: 600, poca_certeza: false });
    expect(d.cierre).toEqual(fila.cierre);
    expect(d.para_llegar).toBe(d.cupo!.por_dia);
  });
  it("no se predice un mes pasado, uno semanal ni «Mi mes»; sin historia, el detalle dice desde cuándo", async () => {
    const w = await montar([pre(COMIDA, "Comida", 500, [SUPER]), pre(SALIDAS, "Salidas", 90, [SUPER], { period_type: "weekly" })], meses, { prefs: [{ key: "cicloDeCobro.dia", value: "25" }] });
    expect((await detalle(w, COMIDA, "&desplazamiento=-1")).cierre).toBeNull();
    expect((await detalle(w, SALIDAS)).cierre).toBeNull();
    expect((await detalle(w, COMIDA, "&mensual=cobro")).cierre).toBeNull();
    const nuevo = await montar([pre(COMIDA, "Comida", 500, [SUPER])], [tx("2026-12-05", -300, SUPER)]);
    expect((await detalle(nuevo, COMIDA)).cierre).toEqual({ desde: "2027-01-01" });
    expect((await nuevo.leer<ListaDePresupuestos>("/api/presupuestos?periodo=mensual")).presupuestos[0]!.cierre).toBeNull();
  });
});

describe("por categoría y el gasto de un día (PRE-19, PRE-36, PRE-24)", () => {
  it("Supermercado 300 + Restaurantes 200 → «Alimentación S/ 500», y se filtra por la categoría o por una de dentro", async () => {
    const w = await montar([pre(COMIDA, "Todo", 900, [])], [tx("2026-12-02", -300, SUPER), tx("2026-12-03", -200, REST), tx("2026-12-04", -40, TAXI)]);
    const d = await detalle(w, COMIDA);
    const grupos = hoja.porCategoria(d.desglose);
    expect(grupos.map((g: any) => [g.nombre, g.importe, g.subs.map((s: any) => [s.nombre, s.importe])])).toEqual([["Alimentación", 500, [["Supermercado", 300], ["Restaurantes", 200]]], ["Transporte", 40, [["Taxi", 40]]]]);
    expect(hoja.registrosDe(d, { categoria: ALIMENTACION })).toHaveLength(2);
    expect(hoja.registrosDe(d, { categoria: ALIMENTACION, sub: REST }).map((r: any) => r.importe)).toEqual([200]);
  });
  it("«Cuenta todos tus gastos» solo sin cuentas, categorías, etiquetas ni necesidades", async () => {
    const w = await montar([pre(COMIDA, "Comida", 900, [SUPER]), pre(VIAJES, "Todo", 900, []), pre(SALIDAS, "Un banco", 900, [], { account_ids: [BCP] })], []);
    const l = (await w.leer<ListaDePresupuestos>("/api/presupuestos")).presupuestos;
    expect(l.map((p) => [p.nombre, hoja.cuentaTodo(p.filtros)])).toEqual([["Comida", false], ["Todo", true], ["Un banco", false]]);
    expect(hoja.cuentaTodo((await detalle(w, VIAJES)).cuenta)).toBe(true);
  });
  it("la gráfica dice el día más cercano, sin pasar de hoy", () => {
    expect([0, 0.5, 1, -1].map((x) => hoja.puntoEn(x, 31, 17))).toEqual([0, 15, 16, 0]);
  });
});

describe("la estrella y el orden (PRE-09)", () => {
  const tres = [pre(COMIDA, "Comida", 500, [SUPER], { is_favorite: true, favorite_order: 0 }), pre(VIAJES, "Viajes", 300, [TAXI], { is_favorite: true, favorite_order: 1 }), pre(SALIDAS, "Salidas", 90, [REST])];
  const escrito = (w: Awaited<ReturnType<typeof montar>>) => w.llamadas.map((l) => [l.args.p_sync_id, plano(l)]);
  it("marcar uno lo pone al final y no toca los demás", async () => {
    const w = await montar(tres, []);
    expect((await w.mandar("/api/presupuestos/favoritos", { id: SALIDAS, favorito: true })).body).toEqual({ ids: [COMIDA, VIAJES, SALIDAS] });
    expect(escrito(w)).toEqual([[SALIDAS, { is_favorite: true, favorite_order: 2 }]]);
  });
  it("quitar el primero corre a los que quedan", async () => {
    const w = await montar(tres, []);
    expect((await w.mandar("/api/presupuestos/favoritos", { id: COMIDA, favorito: false })).body).toEqual({ ids: [VIAJES] });
    expect(new Map(escrito(w) as [string, object][])).toEqual(new Map([[VIAJES, { favorite_order: 0 }], [COMIDA, { is_favorite: false }]]));
  });
  it("ordenarlos escribe solo los que se mueven; uno que no existe o repetido, no escribe", async () => {
    const w = await montar(tres, []);
    await w.mandar("/api/presupuestos/favoritos", { ids: [VIAJES, COMIDA] });
    expect(new Map(escrito(w) as [string, object][])).toEqual(new Map([[VIAJES, { favorite_order: 0 }], [COMIDA, { favorite_order: 1 }]]));
    const otra = await montar(tres, []);
    expect((await otra.mandar("/api/presupuestos/favoritos", { ids: [COMIDA, COMIDA] })).status).toBe(400);
    expect((await otra.mandar("/api/presupuestos/favoritos", { ids: [id("9", 9)] })).status).toBe(404);
    expect((await otra.mandar("/api/presupuestos/favoritos", { id: id("9", 9), favorito: true })).status).toBe(404);
    expect(otra.llamadas).toEqual([]);
  });
});

describe("la mascota (PRE-18)", () => {
  const p = (o: object = {}) => ({ id: id("d", ++n), nombre: "Comida", divisa: "PEN", limite: 1000, porcentaje: 93, restante: 70, activo: true, tipo: "mensual", periodo: { desde: "2026-12-01", hasta: "2026-12-31" }, ...o });
  it("78 % no avisa, 90 % sí, y pasado también; ni un único, ni uno apagado, ni otro período", () => {
    const nivel = (o: object) => gota.nivelDeAviso(p(o), HOY);
    expect([{ porcentaje: 78 }, { porcentaje: 89.99 }, { porcentaje: 90 }, { porcentaje: 104, restante: -40 }, { tipo: "unico" }, { activo: false }, { periodo: { desde: "2026-11-01", hasta: "2026-11-30" } }].map(nivel)).toEqual([null, null, "cerca", "pasado", null, null, null]);
  });
  it("sale una: primero los pasados, el que más se pasó", () => {
    const [a, b, c] = [p({ porcentaje: 99 }), p({ porcentaje: 105, restante: -50 }), p({ porcentaje: 140, restante: -400 })];
    expect(gota.elegirAviso([a, b, c], HOY)).toEqual({ p: c, nivel: "pasado" });
  });
  it("«Dejar así» la calla en ese período; si luego se pasa, o llega otro período, avisa otra vez", () => {
    const uno = p();
    const guardado = new Map<string, string>([["yala-web-presupuesto-asi:" + uno.id, "2026-12-01|cerca"]]);
    vi.stubGlobal("localStorage", { getItem: (k: string) => guardado.get(k) ?? null, setItem: (k: string, v: string) => void guardado.set(k, v) });
    try {
      expect(gota.elegirAviso([uno], HOY)).toBeNull();
      expect(gota.elegirAviso([{ ...uno, porcentaje: 101, restante: -10 }], HOY)?.nivel).toBe("pasado");
      expect(gota.elegirAviso([{ ...uno, periodo: { desde: "2027-01-01", hasta: "2027-01-31" } }], "2027-01-20")?.nivel).toBe("cerca");
    } finally {
      vi.unstubAllGlobals();
    }
  });
  it("la pregunta nombra el período", () => {
    expect(es.mascota.pregunta).toEqual({ semanal: "¿Lo ajustamos o lo dejas así esta semana?", mensual: "¿Lo ajustamos o lo dejas así este mes?", anual: "¿Lo ajustamos o lo dejas así este año?" });
  });
});

describe("«Presupuestos para ti» (PRE-16)", () => {
  const txs = ["2026-09", "2026-10", "2026-11"].flatMap((m) => [tx(`${m}-01`, -1, TAXI), tx(`${m}-05`, -400, SUPER)]);
  it("con Pro llega la propuesta sin pedirla, con su cifra; sin Pro, ninguna", async () => {
    const uno = [pre(COMIDA, "Comida", 900, [SUPER])];
    const r = await (await montar(uno, txs, { pro: true })).leer<PropuestasDePresupuesto>("/api/presupuestos/para-ti");
    expect(r.pro).toBe(true);
    expect(r.propuestas).toContainEqual(expect.objectContaining({ clase: "ajuste", nombre: "Comida", limite_actual: 900, presupuesto: COMIDA }));
    expect(await (await montar(uno, txs)).leer("/api/presupuestos/para-ti")).toEqual({ pro: false, propuestas: [] });
  });
  it("un botón para todo lo marcado, y «Ahora no» hasta el día 1", () => {
    const [nuevo, ajuste] = [{ clase: "nuevo" }, { clase: "ajuste" }];
    expect([[nuevo, nuevo, ajuste], [nuevo], [ajuste, ajuste], []].map(paraTi.textoDelBoton)).toEqual(["Crear 2 y ajustar 1", "Crear 1", "Ajustar 2", "Elige al menos uno"]);
    expect(paraTi.primeroDelSiguiente(HOY)).toBe("1 de enero");
  });
});

describe("el asistente (PRE-11)", () => {
  it("los pasos según lo que se responde", () => {
    expect(asistente.pasosDe({ alcance: "todos", periodo: "monthly" })).toEqual(["alcance", "periodo", "tope", "nombre", "aviso", "resumen"]);
    expect(asistente.pasosDe({ alcance: "algunas", periodo: "unique" })).toEqual(["alcance", "categorias", "periodo", "fechas", "tope", "nombre", "aviso", "resumen"]);
    expect(asistente.respuestasIniciales(HOY, "EUR", "monthly")).toMatchObject({ alcance: "todos", desde: HOY, hasta: "2026-12-31", divisa: "EUR", alertas: [75, 100] });
  });
  it("los tres atajos junto al límite, redondeados hacia arriba y sin repetir", () => {
    const montos = (g: number) => asistente.atajosDelTope(g).map((a: { monto: number }) => a.monto);
    expect([822, 700, 95, 12_300, 0, 5].map(montos)).toEqual([[850, 750, 700], [700, 650, 600], [100, 90, 80], [13_000, 12_000, 9_900], [], [10]]);
  });
  it("lo gastado el período anterior, en total y por subcategoría, en la moneda del presupuesto", async () => {
    const w = await montar([], [tx("2026-11-04", -300, SUPER), tx("2026-11-20", -200, REST), tx("2026-11-21", -60, TAXI), tx("2026-12-02", -40, SUPER)]);
    const g = await w.leer<GastadoDelPeriodo>("/api/presupuestos/gastado?periodo=mensual&desplazamiento=-1&divisa=PEN");
    expect(g).toMatchObject({ periodo: { desde: "2026-11-01", hasta: "2026-11-30" }, total: 560, por_subcategoria: { [SUPER]: 300, [REST]: 200, [TAXI]: 60 } });
    expect(asistente.gastadoEn(g, { alcance: "algunas", subcategorias: [SUPER, REST] })).toBe(500);
    expect(asistente.gastadoEn(g, { alcance: "todos", subcategorias: [] })).toBe(560);
    expect((await w.pedir("/api/presupuestos/gastado?periodo=mensual&divisa=XXX")).status).toBe(400);
  });
  it("el nombre que propone", () => {
    const con = (c: string[], alcance = "algunas") => asistente.nombreSugerido({ alcance, periodo: "monthly" }, c);
    expect([con([], "todos"), con(["Comida"]), con(["Comida", "Ocio"]), con(["Comida", "Ocio", "Hogar"])]).toEqual(["Mis gastos del mes", "Comida", "Comida y Ocio", "Mi presupuesto"]);
  });
});

describe("la moneda de uno nuevo (PRE-22)", () => {
  beforeEach(() => prefs.anotarPreferencia({ divisa: null }));
  it("la principal de la persona; sin ella, la de sus presupuestos", () => {
    expect([hoja.divisaDeUnoNuevo("USD"), hoja.divisaDeUnoNuevo(undefined)]).toEqual(["USD", "PEN"]);
    prefs.anotarPreferencia({ divisa: "EUR" });
    expect([hoja.divisaDeUnoNuevo(undefined), hoja.divisaDeUnoNuevo("PEN")]).toEqual(["EUR", "EUR"]);
  });
});

describe("las palabras de la app (PRE-29, PRE-30, PRE-31)", () => {
  it("«Único», «Eliminar presupuesto» y que los gastos se quedan", () => {
    expect([es.periodos.unico, es.eliminar.boton, es.eliminar.titulo, es.eliminar.mensaje]).toEqual(["Único", "Eliminar presupuesto", "¿Eliminar presupuesto?", "Tus gastos no se borran: solo este límite."]);
  });
  it("en los 16 idiomas: ninguno queda en español sin serlo", () => {
    expect(LANGS).toHaveLength(16);
    for (const { code } of LANGS.filter((l) => !l.code.startsWith("es"))) {
      expect(TEXTOS[code].eliminar.mensaje, code).not.toBe(es.eliminar.mensaje);
      expect(TEXTOS[code].asistente.crear, code).not.toBe(es.asistente.crear);
      expect(BASICOS[code].form.nuevo, code).not.toBe(BASICOS.es.form.nuevo);
    }
  });
});
