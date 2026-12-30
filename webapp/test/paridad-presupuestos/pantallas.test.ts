/**
 * Paridad de presupuestos app y web (YAL-826): cada ejemplo de los tres tickets, por las rutas de verdad y con las piezas que
 * pinta la página. El reloj está en el 29-dic-2026 a mediodía de Lima, el día de la auditoría.
 */
import { beforeAll, describe, expect, it, vi } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import type { DetalleDePresupuesto, ListaDePresupuestos, PresupuestoDeLaLista } from "../../src/worker/lecturas/presupuestos";
import { calcularDetalle, simboloDelPresupuesto } from "../../src/worker/lecturas/presupuestos";
import type { SaludFinanciera } from "../../src/worker/lecturas/saludFinanciera";
import { candidatasNuevas } from "../../src/worker/ia";
import { ajusteDelLimite, mesesConHistoria } from "../../src/worker/lecturas/sugerenciaDeLimite";
import { budgetStatuses, limitFigures } from "../../../shared-core/src/logic/budgets";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import type { BudgetRow, TxRow } from "../../../shared-core/src/logic/types";
import { texts } from "../../src/client/i18n";
import { tLimite } from "../../src/client/i18n/areas/presupuestos-limite";
import type { DatosPresupuesto } from "../../src/client/app/api";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));

type Borrador = Record<string, unknown>;
interface Hoja {
  colorDelEstado(e: string): string;
  rotuloDeLaCifra(d: DetalleDePresupuesto): string;
  palabraDelEstado(e: string): string | null;
  lineaDeLaRegla(p: PresupuestoDeLaLista): string | null;
  avisoDeIngreso(p: PresupuestoDeLaLista): string | null;
  etiquetaDias(p: { desde: string; hasta: string }, hoy: string, dias: number): string;
  datosDePresupuesto(b: Borrador, antes: Borrador | null): DatosPresupuesto | string;
}
let hoja: Hoja;
let presupuestosDelPanel: (l: readonly unknown[]) => { id: string }[];
beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
  hoja = (await import(/* @vite-ignore */ new URL("../../src/client/app/PresupuestoDetalle.tsx", import.meta.url).href)) as Hoja;
  ({ presupuestosDelPanel } = (await import(/* @vite-ignore */ new URL("../../src/client/app/panel/Tarjetas.tsx", import.meta.url).href)) as { presupuestosDelPanel: typeof presupuestosDelPanel });
});

const t = texts();
const HOY = "2026-12-29";
const AHORA_MS = Date.parse(`${HOY}T17:00:00Z`);
const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;
const CUENTA = id("a", 1);
const [INGRESOS, COMIDA] = [id("b", 1), id("b", 2)];
const [SUELDO, REST, CAFE] = [id("c", 1), id("c", 2), id("c", 3)];
const [SALIDAS, JUSTO, CERCA, CAFES] = [id("d", 1), id("d", 2), id("d", 3), id("d", 4)] as const;

let n = 0;
const tx = (dia: string, amount: number, sub: string, o: Partial<TxRow> = {}): TxRow =>
  ({
    sync_id: id("e", ++n), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: null, category_ref: sub === SUELDO ? INGRESOS : COMIDA, subcategory_ref: sub, account_ref: CUENTA, tag_refs: [],
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null,
    transfer_pair_id: null, split_expense_id: null, ...o,
  }) as TxRow;
const presupuesto = (o: Partial<BudgetRow> & Record<string, unknown> = {}) => ({
  sync_id: SALIDAS, name: "Salidas", currency_code: "PEN", limit_amount: "800.0000", period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [REST], account_ids: [], tag_refs: [],
  is_active: true, include_shared_expenses: true, is_favorite: false, favorite_order: 0, limit_rule: null, limit_rule_percent: null, created_at: "2026-10-01T12:00:00Z", ...o,
});
const CATS = [{ sync_id: INGRESOS, name: "Ingresos", is_income: true, icon_name: "banknote.fill", color_hex: "#0F9F6E" }, { sync_id: COMIDA, name: "Comida", is_income: false, icon_name: "fork.knife", color_hex: "#F97316" }];
const SUBS = [
  { sync_id: SUELDO, name: "Sueldo", category_ref: INGRESOS, icon_name: "banknote.fill" },
  { sync_id: REST, name: "Restaurantes", category_ref: COMIDA, icon_name: "fork.knife.circle.fill" },
  { sync_id: CAFE, name: "Café", category_ref: COMIDA, icon_name: "cup.and.saucer.fill" },
];

type Llamada = { fn: string; args: { p_fields: Record<string, Record<string, unknown>> } };
async function montar(presupuestos: object[], txs: TxRow[]) {
  const sb = await FakeSupabase.create();
  const env = makeEnv();
  sb.now = () => AHORA_MS / 1000;
  sb.accessTtl = 50 * 365 * 86_400; // el token se comprueba con el reloj real, que ya pasó del 29-dic-2026
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const fn = /\/rest\/v1\/rpc\/(web_\w+)$/.exec(new URL(input instanceof Request ? input.url : String(input)).pathname)?.[1];
    if (!fn) return sb.fetcher(input, init);
    llamadas.push({ fn, args: JSON.parse(String(init?.body)) as Llamada["args"] });
    return Response.json({ op: "upsert", noop: false });
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(env, sb.jwks), appVerify: makeAppVerifier(env, sb.jwks), nowSec: () => AHORA_MS / 1000, nowMs: () => AHORA_MS });
  const b = new Browser((r: Request) => app.fetch(r, env));
  const ana = sb.addUser({ email: "ana@yala.test", kind: "complete" });
  sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  sb.seed("accounts", ana, [{ sync_id: CUENTA, name: "BCP", currency_code: "PEN", type: "General", is_archived: false }]);
  sb.seed("categories", ana, CATS.map((c) => ({ ...c, is_visible: true })));
  sb.seed("subcategories", ana, SUBS.map((s) => ({ ...s, is_visible: true, color_hex: null })));
  sb.seed("budgets", ana, presupuestos as Record<string, unknown>[]);
  sb.seed("tx_items", ana, txs as unknown as Record<string, unknown>[]);
  const start = await b.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", sb.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await b.request(back.toString());
  return {
    llamadas,
    leer: async <T>(ruta: string) => (await (await b.request(ruta)).json()) as T,
    guardar: async (cuerpo: object) => {
      const raw = JSON.stringify(cuerpo);
      const r = await b.request("/api/presupuestos/guardar", { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
      return { status: r.status, body: (await r.json()) as Record<string, unknown> };
    },
  };
}

const sueldos = ["2026-10-05", "2026-11-05", "2026-12-05"].map((d) => tx(d, 5250, SUELDO));
const conRegla = presupuesto({ limit_rule: "incomePercent", limit_rule_percent: "20.0000" });
const detalle = (w: Awaited<ReturnType<typeof montar>>, b: string, d = 0) => w.leer<{ presupuesto: DetalleDePresupuesto }>(`/api/presupuestos/detalle?id=${b}&desplazamiento=${d}`).then((r) => r.presupuesto);

describe("el límite según lo que ganas (PRE-04)", () => {
  const txs = [...sueldos, tx("2026-12-10", -900, REST), tx("2026-11-10", -500, REST)];
  it("20 % de S/ 5,250 = S/ 1,050 con S/ 900 gastados: «Te quedan S/ 150», en la lista (la del Panel) y en el detalle", async () => {
    const w = await montar([conRegla], txs);
    const p = (await w.leer<ListaDePresupuestos>("/api/presupuestos")).presupuestos[0]!;
    expect(p).toMatchObject({ limite: 1050, limite_escrito: 800, gastado: 900, restante: 150, estado: "en_riesgo", porcentaje: 85.71 });
    expect(hoja.lineaDeLaRegla(p)).toBe(tLimite.etiquetaIngresos("20 %"));
    const d = await detalle(w, SALIDAS);
    expect(d).toMatchObject({ limite: 1050, restante: 150, limite_escrito: 800, propuesta: null });
    expect(d.cupo).toMatchObject({ dias: 3, por_dia: 50 });
  });
  it("los meses anteriores llevan el suyo, y el detalle de uno anterior también", async () => {
    const w = await montar([conRegla], [...sueldos, tx("2026-11-20", 1000, SUELDO), ...txs.slice(3)]);
    const d = await detalle(w, SALIDAS);
    expect(d.historial.slice(-3).map((h) => [h.desde, h.limite, h.gastado])).toEqual([["2026-10-01", 1050, 0], ["2026-11-01", 1250, 500], ["2026-12-01", 1050, 900]]);
    expect((await detalle(w, SALIDAS, -1)).limite).toBe(1250);
  });
  it("la salud financiera usa ese mismo límite: no hay un presupuesto pasado", async () => {
    const con = await (await montar([conRegla], txs)).leer<SaludFinanciera>("/api/salud-financiera?periodo=mes");
    expect(con.hoja.presupuestos).toEqual([{ id: SALIDAS, nombre: "Salidas", gastado: 900, limite: 1050, divisa: "PEN", hasta: "2026-12-31", dias_restantes: 3, aproximado: false }]);
    expect(con.alertas.presupuestosPasados).toHaveLength(0);
    const fijo = await (await montar([presupuesto()], txs)).leer<SaludFinanciera>("/api/salud-financiera?periodo=mes");
    expect(fijo.hoja.presupuestos[0]!.limite).toBe(800);
    expect(fijo.alertas.presupuestosPasados).toHaveLength(1);
  });
  it("lo que dice de la regla sin datos y de un ingreso que no llegó", () => {
    const p = { divisa: "PEN", limite_escrito: 800, regla: { tipo: "segun_ingresos", porcentaje: 20 }, limite_regla: { siguio: false, notas: [{ tipo: "sin_ingresos" }], ingresos: null, aproximado: false } } as unknown as PresupuestoDeLaLista;
    expect(hoja.lineaDeLaRegla(p)).toContain("800");
    const nota = { tipo: "ingreso_no_llego", nombre: "Sueldo", monto: 4800, dia: 28, bajada: 960 } as const;
    expect(hoja.avisoDeIngreso({ ...p, limite_regla: { ...p.limite_regla!, siguio: true, notas: [nota] } })).toMatch(/Sueldo no llegó el día 28.*960/);
  });
});

describe("poner, cambiar y quitar la regla (PRE-05)", () => {
  const plano = (l: Llamada) => Object.assign({}, ...Object.values(l.args.p_fields)) as Record<string, unknown>;
  it("se guarda como la guarda la app: «fijo» viaja NULL y el porcentaje solo con los ingresos", async () => {
    const w = await montar([conRegla, presupuesto({ sync_id: JUSTO })], []);
    expect((await w.guardar({ id: JUSTO, regla: "segun_ingresos", porcentaje: 15 })).status).toBe(200);
    expect(plano(w.llamadas[0]!)).toEqual({ limit_rule: "incomePercent", limit_rule_percent: "15.0000" });
    await w.guardar({ id: SALIDAS, porcentaje: 30 });
    expect(plano(w.llamadas[1]!)).toEqual({ limit_rule_percent: "30.0000" });
    await w.guardar({ id: SALIDAS, regla: "segun_gasto" });
    expect(plano(w.llamadas[2]!)).toEqual({ limit_rule: "typicalSpending", limit_rule_percent: null });
    await w.guardar({ id: SALIDAS, regla: "fijo", limite: 1300 });
    expect(plano(w.llamadas[3]!)).toMatchObject({ limit_rule: null, limit_rule_percent: null, limit_amount: "1300.0000" });
    expect((await w.guardar({ id: SALIDAS, regla: "segun_ingresos", porcentaje: 20 })).body).toEqual({ id: SALIDAS, sin_cambios: true });
  });
  it("cambiar solo el nombre no toca la regla; dejar de ser mensual la quita", async () => {
    const w = await montar([conRegla], []);
    await w.guardar({ id: SALIDAS, nombre: "Comer fuera" });
    expect(plano(w.llamadas[0]!)).toEqual({ name: "Comer fuera" });
    await w.guardar({ id: SALIDAS, periodo: "weekly" });
    expect(plano(w.llamadas[1]!)).toEqual({ period_type: "weekly", limit_rule: null, limit_rule_percent: null });
  });
  it("uno nuevo nace con su regla, y uno semanal no la lleva", async () => {
    const w = await montar([], []);
    const base = { nombre: "Nuevo", limite: 500, divisa: "PEN", regla: "segun_ingresos", porcentaje: 10 };
    expect((await w.guardar({ ...base, periodo: "monthly" })).status).toBe(201);
    expect(plano(w.llamadas[0]!)).toMatchObject({ limit_rule: "incomePercent", limit_rule_percent: "10.0000" });
    await w.guardar({ ...base, periodo: "weekly" });
    expect(plano(w.llamadas.filter((l) => l.fn === "web_upsert_budget")[1]!)).not.toHaveProperty("limit_rule");
  });
  it("rechaza una regla que no existe y un porcentaje fuera de 1 a 100, sin escribir", async () => {
    const w = await montar([presupuesto()], []);
    for (const [cuerpo, campo] of [[{ regla: "otra" }, "regla"], [{ regla: "segun_ingresos" }, "porcentaje"], [{ regla: "segun_ingresos", porcentaje: 0 }, "porcentaje"], [{ regla: "segun_ingresos", porcentaje: 101 }, "porcentaje"]] as const) {
      expect(await w.guardar({ id: SALIDAS, ...cuerpo })).toEqual({ status: 400, body: { error: "entrada", campo } });
    }
    expect(w.llamadas).toEqual([]);
  });
  it("el formulario lee la regla y manda solo lo que cambió", async () => {
    const w = await montar([conRegla], []);
    const { presupuesto: e } = await w.leer<{ presupuesto: Record<string, unknown> }>(`/api/planificacion/editable?tipo=presupuesto&id=${SALIDAS}`);
    expect(e).toMatchObject({ regla: "segun_ingresos", porcentaje: 20, limite: 800 });
    const b: Borrador = { nombre: "Salidas", limite: "800", divisa: "PEN", periodo: "monthly", desde: "", hasta: "", cuentas: [], subcategorias: [], etiquetas: [], naturalezas: [], regla: "segun_ingresos", porcentaje: "20", activo: true, alertas: [] };
    expect(hoja.datosDePresupuesto(b, b)).toEqual({});
    expect(hoja.datosDePresupuesto({ ...b, porcentaje: "25" }, b)).toEqual({ porcentaje: 25 });
    expect(hoja.datosDePresupuesto({ ...b, regla: "fijo" }, b)).toEqual({ regla: "fijo" });
    expect(hoja.datosDePresupuesto(b, { ...b, regla: "fijo" })).toEqual({ regla: "segun_ingresos", porcentaje: 20 });
    expect(hoja.datosDePresupuesto({ ...b, porcentaje: "0" }, b)).toBe("porcentaje");
    expect(hoja.datosDePresupuesto({ ...b, periodo: "weekly" }, b)).toEqual({ periodo: "weekly" });
  });
});

describe("la propuesta de límite (BAN-06, PRE-17)", () => {
  it("S/ 800 con 400, 420 y 1,000 gastados: S/ 650", () => {
    expect(ajusteDelLimite(800, [400, 420, 1000])).toBe(650);
    // Desde el triple de la mediana, ese mes no cuenta.
    expect(ajusteDelLimite(800, [400, 420, 1260])).toBe(450);
  });
  it("uno nuevo con 100, 100, 100, 300, 300 y 300: S/ 200", () => {
    expect(candidatasNuevas([{ id: CAFE, nombre: "Café", totales: [100, 100, 100, 300, 300, 300] }], 0, "PEN")[0]!.monto).toBe(200);
  });
  it("hasta 6 meses completos; el del primer registro, solo si empezó el día 1", () => {
    expect(mesesConHistoria([tx("2026-01-10", -1, REST), tx("2026-06-01", -1, REST)], HOY, "America/Lima")).toEqual(["2026-06-01", "2026-07-01", "2026-08-01", "2026-09-01", "2026-10-01", "2026-11-01"]);
    expect(mesesConHistoria([tx("2026-09-02", -1, REST)], HOY, "America/Lima")).toEqual(["2026-10-01", "2026-11-01"]);
    expect(mesesConHistoria([], HOY, "America/Lima")).toEqual([]);
  });
  it("sale en el detalle, solo en el período de hoy", async () => {
    const w = await montar([presupuesto({ sync_id: CAFES, name: "Cafés", subcategory_ids: [CAFE] })], [tx("2026-09-01", -400, CAFE), tx("2026-10-05", -420, CAFE), tx("2026-11-05", -1000, CAFE)]);
    expect((await detalle(w, CAFES)).propuesta).toEqual({ monto: 650, gasto_al_mes: 606.67, aproximado: false });
    expect((await detalle(w, CAFES, -1)).propuesta).toBeNull();
  });
});

describe("estados y días (PRE-01, PRE-02, PRE-03, PRE-23, PRE-26)", () => {
  it("78 % va normal, 80 % «En el límite», 100 % justo «Llegaste al límite» y por encima «Te pasaste»", () => {
    const estado = (g: number) => limitFigures(1000, g, true).estado;
    expect([780, 799.99, 800, 999.99, 999.996, 1000, 1000.004, 1000.01].map(estado)).toEqual(["en_camino", "en_camino", "en_riesgo", "en_riesgo", "al_limite", "al_limite", "al_limite", "excedido"]);
    expect(["en_camino", "en_riesgo", "al_limite", "excedido"].map((e) => hoja.palabraDelEstado(e))).toEqual([null, t.pre.enElLimite, tLimite.llegaste, t.pre.tePasasteEstado]);
    expect(["en_camino", "en_riesgo", "al_limite", "excedido"].map((e) => hoja.colorDelEstado(e))).toEqual(["var(--fill)", "var(--amb)", "var(--amb)", "var(--pink)"]);
  });
  it("el 29 de diciembre quedan 3 días, en la lista, el detalle y el cupo; el último día, 1", async () => {
    const w = await montar([presupuesto({ sync_id: CERCA, limit_amount: 1000 })], [tx("2026-12-02", -780, REST)]);
    const p = (await w.leer<ListaDePresupuestos>("/api/presupuestos")).presupuestos[0]!;
    const d = await detalle(w, CERCA);
    expect([p.dias_restantes, d.dias_restantes, d.cupo?.dias]).toEqual([3, 3, 3]);
    expect(hoja.etiquetaDias(p.periodo, HOY, 3)).toBe(t.pre.dias(3));
    expect(hoja.etiquetaDias({ desde: "2026-12-01", hasta: "2026-12-31" }, "2026-12-31", 1)).toBe(t.pre.dias(1));
    expect(p.estado).toBe("en_camino");
  });
  it("noviembre, S/ 800 de S/ 1,000: «Te sobró»; diciembre, «Te quedan»; pasado, igual abierto o cerrado", async () => {
    const w = await montar([presupuesto({ sync_id: CERCA, limit_amount: 1000 })], [tx("2026-10-02", -1200, REST), tx("2026-11-02", -800, REST), tx("2026-12-02", -780, REST)]);
    const r = await Promise.all([-2, -1, 0].map((d) => detalle(w, CERCA, d)));
    expect(r.map((d) => [hoja.rotuloDeLaCifra(d), d.restante])).toEqual([[t.pre.tePasastePor, -200], [tLimite.teSobro, 200], [t.pre.teQuedan, 220]]);
  });
});

const LOOKUP = buildLookup({ accounts: [{ sync_id: CUENTA, name: "BCP", currency_code: "PEN" }] as never, categories: CATS as never, subcategories: SUBS as never, tags: [] });

describe("la gráfica, el «≈», el Panel y el ícono (PRE-27, PRE-28, PRE-38, PRE-25)", () => {
  const c = { hoy: "2026-12-10", hoyUtc: "2026-12-10", tz: "America/Lima", fw: 2 as const, tasas: buildRateBook([]) };
  it("la línea acumulada llega hasta hoy aunque haya un gasto fechado el 20", () => {
    const d = calcularDetalle(presupuesto(), [tx("2026-12-05", -100, REST), tx("2026-12-20", -50, REST)], LOOKUP, { favorito: false, orden_favorito: 0, regla: null, alertas: [] }, c, 0);
    expect(d.acumulado.at(-1)).toEqual({ dia: "2026-12-10", importe: 100 });
    // Lo gastado sí cuenta el del 20, como en la app.
    expect(d.gastado).toBe(150);
  });
  it("«≈» solo si lo aproximado pesa el 5 % de lo gastado", () => {
    // Sin filas de tasas, USD → PEN sale de la tabla estática: aproximada.
    const con = (soles: number) => budgetStatuses([presupuesto({ limit_amount: 5000 })], [tx("2026-12-02", -soles, REST), tx("2026-12-03", -3, REST, { currency_code: "USD" })], LOOKUP, { today: c.hoy, todayUtc: c.hoy, tz: c.tz, rates: c.tasas, firstWeekday: 2, soloActivos: false }).presupuestos[0]!;
    expect(con(990).aproximado).toBe(false);
    expect(con(50).aproximado).toBe(true);
  });
  it("con 7 favoritos, el Panel enseña los 5 primeros", () => {
    const l = Array.from({ length: 7 }, (_, i) => ({ id: String(i), activo: true, favorito: true, orden_favorito: 7 - i, porcentaje: 10 }));
    expect(presupuestosDelPanel(l).map((p) => p.id)).toEqual(["6", "5", "4", "3", "2"]);
  });
  it("el ícono y el color son los de lo que cuenta", () => {
    expect(simboloDelPresupuesto([REST], LOOKUP)).toEqual({ icono: "fork.knife.circle.fill", color: "#F97316" });
    expect(simboloDelPresupuesto([REST, CAFE], LOOKUP)).toEqual({ icono: "fork.knife", color: "#F97316" });
    for (const s of [[], null, [REST, SUELDO]]) expect(simboloDelPresupuesto(s, LOOKUP)).toEqual({ icono: "chart.pie.fill", color: null });
  });
});
