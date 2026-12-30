/**
 * Escritura directa, parte 5: crear, editar y borrar presupuestos, metas de ahorro y pagos planificados desde la web
 * (`escrituraPlanificacion.ts`), de punta a punta por `app.ts` con las rutas de verdad. La nube es el Supabase falso de
 * `fakes.ts`; las funciones de web6_01 se imitan aquí: se anota lo que llega y se contesta como PostgREST.
 *
 * Lo que más pesa: el grupo de coherencia `budget` y el `split` viajan ENTEROS cuando cambia una de sus columnas, y
 * borrar es la función de tombstone.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { completarGrupo, igual, movimientoRaw, movimientosGuardados } from "../../src/worker/escrituraPlanificacion";
import { repeatDaysFor } from "../../../shared-core/src/logic/schedule";
import type { Metas } from "../../src/worker/lecturas/metas";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

type Llamada = { fn: string; args: Record<string, unknown> };

const SOLES = "aaaaaaaa-0000-4000-8000-000000000001";
const DOLARES = "aaaaaaaa-0000-4000-8000-000000000002";
const GRUPOS = "aaaaaaaa-0000-4000-8000-000000000003";
const CAT_COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const SUB_MERCADO = "cccccccc-0000-4000-8000-000000000001";
const ETIQUETA = "ffffffff-0000-4000-8000-000000000001";
const PRESUPUESTO = "dddddddd-0000-4000-8000-000000000001";
const UNICO = "dddddddd-0000-4000-8000-000000000002";
const META = "eeeeeeee-0000-4000-8000-000000000001";
const META_ROTA = "eeeeeeee-0000-4000-8000-000000000002";
const PAGO = "12121212-0000-4000-8000-000000000001";
const PAGO_GRUPO = "12121212-0000-4000-8000-000000000002";
const PRESTAMO = "12121212-0000-4000-8000-000000000003";
const NO_EXISTE = "99999999-0000-4000-8000-000000000009";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

/** El reloj de la sesión: 15-ene-2027 a las 08:00 UTC (3:00 en Lima). */
const AHORA_MS = 1_800_000_000_000;
const HLC = /^2027-01-15T08:00:00\.000Z-[0-9a-f]{4}-0eb[0-9a-f]{13}$/;

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const cta = (o: Record<string, unknown>) => ({ type: "General", is_archived: false, is_system_account: false, exclude_from_statistics: false, parent_account_id: null, ...o });
  sb.seed("accounts", ana, [
    cta({ sync_id: SOLES, name: "BCP Soles", currency_code: "PEN" }),
    cta({ sync_id: DOLARES, name: "BCP Dólares", currency_code: "USD" }),
    cta({ sync_id: GRUPOS, name: "Grupos PEN", currency_code: "PEN", is_system_account: true }),
  ]);
  sb.seed("categories", ana, [{ sync_id: CAT_COMIDA, name: "Comida", is_income: false, is_visible: true, sort_order: 0 }]);
  sb.seed("subcategories", ana, [{ sync_id: SUB_MERCADO, name: "Mercado", category_ref: CAT_COMIDA, is_visible: true, sort_order: 0, nature_raw_value: "esencial" }]);
  sb.seed("tags", ana, [{ sync_id: ETIQUETA, name: "Viaje", is_active: true }]);
  sb.seed("tx_items", ana, [
    {
      sync_id: "13131313-0000-4000-8000-000000000001", date: "2026-12-01T15:00:00Z", local_day: "2026-12-01", amount: 1000, currency_code: "PEN", note: "saldo",
      category_ref: null, subcategory_ref: null, account_ref: SOLES, balance_adjustment_type: "initial_balance", transfer_pair_id: null, created_at: "2026-12-01T15:00:00Z", meta_ref: null,
    },
  ]);
  sb.seed("budgets", ana, [
    {
      sync_id: PRESUPUESTO, name: "Comida", currency_code: "PEN", limit_amount: "800.0000", period_type: "monthly", start_date: null, end_date: null,
      natures: ["esencial"], subcategory_ids: [SUB_MERCADO], account_ids: [SOLES], tag_refs: [], is_active: true, include_shared_expenses: true,
    },
    {
      sync_id: UNICO, name: "Viaje", currency_code: "USD", limit_amount: "1500.0000", period_type: "unique", start_date: "2027-02-01T05:00:00+00:00", end_date: "2027-02-10T05:00:00+00:00",
      natures: [], subcategory_ids: [], account_ids: [], tag_refs: [ETIQUETA], is_active: true, include_shared_expenses: true,
    },
  ]);
  const meta = (o: Record<string, unknown>) => ({
    target_amount: "2000.0000", target_date: null, monthly_amount: "0.0000", currency_code: "PEN", account_ids_raw: SOLES.toUpperCase(), initial_allocations_raw: "",
    movements_raw: "", color_hex: "#0E9F8A", icon_name: "target", sort_order: 0, completed_at: null, is_archived: false, created_at: "2026-12-01T15:00:00Z", ...o,
  });
  sb.seed("savings_goals", ana, [
    meta({ sync_id: META, name: "Viaje", movements_raw: `[{"cuenta":"${SOLES.toUpperCase()}","fecha":1790000000,"monto":5000,"tipo":"agregar"}]` }),
    meta({ sync_id: META_ROTA, name: "Rota", sort_order: 1, movements_raw: "no es json" }),
  ]);
  const pago = (o: Record<string, unknown>) => ({
    note: null, currency_code: "PEN", transaction_type: "expense", account_ref: SOLES, subcategory_ref: SUB_MERCADO, is_recurring: true, recurrence_type: "monthly",
    recurrence_interval: 1, next_due_date: "2027-02-05T05:00:00+00:00", end_date: null, day_of_month: 5, selected_weekdays: null, yearly_month: null, yearly_day: null,
    is_active: true, payment_category: "recurring", group_zone_id: null, split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null,
    loan_principal: null, sale_total: null, sale_person_zone_id: null, ...o,
  });
  sb.seed("scheduled_payments", ana, [
    pago({ sync_id: PAGO, name: "Netflix", amount: "44.9000" }),
    pago({ sync_id: PAGO_GRUPO, name: "Alquiler", amount: "1200.0000", group_zone_id: "zona-1", split_type: "equal", split_total_amount: "2400.0000" }),
    pago({ sync_id: PRESTAMO, name: "Préstamo auto", amount: "900.0000", loan_principal: "20000.0000" }),
  ]);
}

async function montar(opts: { responder?: (l: Llamada) => Response | undefined } = {}) {
  const supabase = await FakeSupabase.create();
  supabase.readerTables.add("savings_goals");
  const env = makeEnv();
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = opts.responder?.(l);
      if (propia) return propia;
      return Response.json({ op: fn.startsWith("web_delete") ? "tombstone" : "upsert", sync_id: l.args.p_sync_id, noop: false });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    nowMs: () => AHORA_MS,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  sembrar(supabase, ana);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const plano = (campos: unknown): Record<string, unknown> => Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>));

async function rechazada(path: string, body: unknown, campo: string) {
  const { browser, llamadas } = await montar();
  const res = await post(browser, path, body);
  expect([res.status, await res.json()]).toEqual([400, { error: "entrada", campo }]);
  expect(llamadas).toEqual([]);
}

const noEncontrada = () => Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 });

// ─── Presupuestos ──────────────────────────────────────────────────────────────────────────────────────────────

describe("presupuestos", () => {
  it("crear: la unidad `budget` entera, lo que la app pone por defecto, un id nuevo y el HLC de la web", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/presupuestos/guardar", {
      nombre: "  Salidas  ", limite: 300.456, divisa: "pen", periodo: "weekly", subcategorias: [SUB_MERCADO], naturalezas: ["opcional", "opcional"],
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as { id: string; creada: boolean };
    expect(body).toMatchObject({ creada: true });
    expect(body.id).toMatch(UUID);
    // Con alertas, enciende además el interruptor general (YAL-870).
    expect(llamadas.map((l) => l.fn)).toEqual(["web_upsert_budget", "web_set_budget_alerts"]);
    const { args } = llamadas[0]!;
    expect(args.p_sync_id).toBe(body.id);
    expect(String(args.p_row_hlc)).toMatch(HLC);
    const campos = args.p_fields as Record<string, Record<string, unknown>>;
    expect(campos.budget).toEqual({
      limit_amount: "300.4600",
      currency_code: "PEN",
      natures: ["opcional"],
      subcategory_ids: [SUB_MERCADO],
      account_ids: [],
      tag_refs: [],
    });
    expect(plano(campos)).toMatchObject({
      name: "Salidas",
      period_type: "weekly",
      start_date: null,
      end_date: null,
      is_active: true,
      is_favorite: false,
      favorite_order: 0,
      alert_enabled: true,
      alert_thresholds: ["75", "100"],
      include_shared_expenses: true,
      created_at: "2027-01-15T08:00:00.000Z",
    });
    expect(plano(campos)).not.toHaveProperty("limit_rule");
  });

  it("editar solo el límite manda la unidad `budget` entera con lo que ya tenía, y nada más", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/presupuestos/guardar", { id: PRESUPUESTO, limite: 950, nombre: "Comida" });
    expect([res.status, await res.json()]).toEqual([200, { id: PRESUPUESTO, creada: false }]);
    expect(llamadas[0]!.args.p_fields).toEqual({
      budget: { limit_amount: "950.0000", currency_code: "PEN", natures: ["esencial"], subcategory_ids: [SUB_MERCADO], account_ids: [SOLES], tag_refs: [] },
    });
  });

  it("cambiar un filtro también manda la unidad entera, con el límite que tenía", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/presupuestos/guardar", { id: PRESUPUESTO, cuentas: [SOLES, DOLARES] });
    expect((llamadas[0]!.args.p_fields as Record<string, unknown>).budget).toEqual({
      limit_amount: "800.0000", currency_code: "PEN", natures: ["esencial"], subcategory_ids: [SUB_MERCADO], account_ids: [SOLES, DOLARES], tag_refs: [],
    });
  });

  it("sin cambios no escribe; el mismo período y los mismos días tampoco", async () => {
    const { browser, llamadas } = await montar();
    const a = await post(browser, "/api/presupuestos/guardar", { id: PRESUPUESTO, nombre: "Comida", limite: 800, cuentas: [SOLES], periodo: "monthly" });
    expect(await a.json()).toEqual({ id: PRESUPUESTO, sin_cambios: true });
    const b = await post(browser, "/api/presupuestos/guardar", { id: UNICO, desde: "2027-02-01", hasta: "2027-02-10" });
    expect(await b.json()).toEqual({ id: UNICO, sin_cambios: true });
    expect(llamadas).toEqual([]);
  });

  it("un presupuesto único guarda sus dos días a medianoche de tu zona; pasar a mensual los quita", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/presupuestos/guardar", { id: PRESUPUESTO, periodo: "unique", desde: "2027-03-01", hasta: "2027-03-31" });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ period_type: "unique", start_date: "2027-03-01T05:00:00.000Z", end_date: "2027-03-31T05:00:00.000Z" });
    await post(browser, "/api/presupuestos/guardar", { id: UNICO, periodo: "monthly" });
    expect(plano(llamadas[1]!.args.p_fields)).toEqual({ period_type: "monthly", start_date: null, end_date: null });
  });

  it("rechaza sin tocar la base lo que la app no deja guardar", async () => {
    await rechazada("/api/presupuestos/guardar", { nombre: "X", divisa: "PEN" }, "limite");
    await rechazada("/api/presupuestos/guardar", { nombre: "X", limite: 10 }, "divisa");
    await rechazada("/api/presupuestos/guardar", { nombre: "X", limite: 0, divisa: "PEN" }, "limite");
    await rechazada("/api/presupuestos/guardar", { nombre: "X", limite: 10, divisa: "XXX" }, "divisa");
    await rechazada("/api/presupuestos/guardar", { nombre: " ", limite: 10, divisa: "PEN" }, "nombre");
    await rechazada("/api/presupuestos/guardar", { id: PRESUPUESTO, naturalezas: ["essential"] }, "naturalezas");
    await rechazada("/api/presupuestos/guardar", { id: PRESUPUESTO, cuentas: ["no-uuid"] }, "cuentas");
    await rechazada("/api/presupuestos/guardar", { id: PRESUPUESTO, periodo: "unique", desde: "2027-03-01" }, "hasta");
    await rechazada("/api/presupuestos/guardar", { id: PRESUPUESTO, periodo: "unique", desde: "2027-03-10", hasta: "2027-03-01" }, "hasta");
  });

  it("editar uno que no existe es 404 sin escribir", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/presupuestos/guardar", { id: NO_EXISTE, limite: 10 });
    expect([res.status, await res.json()]).toEqual([404, { error: "no_existe" }]);
    expect(llamadas).toEqual([]);
  });

  it("borrar es la función de tombstone, con su HLC; si la base no lo encuentra, 404", async () => {
    const { browser, llamadas } = await montar({ responder: (l) => (l.args.p_sync_id === NO_EXISTE ? noEncontrada() : undefined) });
    const res = await post(browser, "/api/presupuestos/borrar", { id: PRESUPUESTO.toUpperCase() });
    expect([res.status, await res.json()]).toEqual([200, { id: PRESUPUESTO, borrada: true }]);
    expect(llamadas[0]!.fn).toBe("web_delete_budget");
    expect(Object.keys(llamadas[0]!.args).sort()).toEqual(["p_row_hlc", "p_sync_id"]);
    expect(String(llamadas[0]!.args.p_row_hlc)).toMatch(HLC);
    const no = await post(browser, "/api/presupuestos/borrar", { id: NO_EXISTE });
    expect([no.status, await no.json()]).toEqual([404, { error: "no_existe" }]);
    const mal = await post(browser, "/api/presupuestos/borrar", { id: "x" });
    expect([mal.status, await mal.json()]).toEqual([400, { error: "entrada", campo: "id" }]);
  });

  it("lo editable trae los ids y los días tal cual", async () => {
    const { browser } = await montar();
    const r = await (await browser.request(`/api/planificacion/editable?tipo=presupuesto&id=${UNICO}`)).json();
    expect(r).toEqual({
      presupuesto: { id: UNICO, nombre: "Viaje", limite: 1500, divisa: "USD", periodo: "unique", desde: "2027-02-01", hasta: "2027-02-10", cuentas: [], subcategorias: [], etiquetas: [ETIQUETA], naturalezas: [], regla: "fijo", porcentaje: null, activo: true, con_grupos: true, alertas: [] },
    });
    expect(await (await browser.request(`/api/planificacion/editable?tipo=presupuesto&id=${NO_EXISTE}`)).json()).toEqual({ presupuesto: null });
    expect((await browser.request(`/api/planificacion/editable?tipo=otro&id=${UNICO}`)).status).toBe(400);
  });
});

// ─── Metas de ahorro ───────────────────────────────────────────────────────────────────────────────────────────

describe("metas de ahorro", () => {
  it("crear: la divisa de la primera cuenta, las cuentas como las escribe la app y al final de la lista", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/metas/guardar", { nombre: "Laptop", objetivo: 4500, fecha: "2027-08-01", cuentas: [DOLARES, SOLES], color: "#ff9500" });
    expect(res.status).toBe(201);
    const { id } = (await res.json()) as { id: string };
    expect(llamadas[0]!.fn).toBe("web_upsert_savings_goal");
    expect(llamadas[0]!.args.p_sync_id).toBe(id);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({
      name: "Laptop",
      target_amount: "4500.0000",
      target_date: "2027-08-01T05:00:00.000Z",
      color_hex: "#FF9500",
      account_ids_raw: `${DOLARES.toUpperCase()},${SOLES.toUpperCase()}`,
      currency_code: "USD",
      monthly_amount: "0.0000",
      icon_name: "target",
      sort_order: 2,
      is_archived: false,
      initial_allocations_raw: "",
      movements_raw: "",
      created_at: "2027-01-15T08:00:00.000Z",
    });
  });

  it("editar objetivo, fecha y color manda solo eso; quitar una fecha que no tenía no escribe", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/metas/guardar", { id: META, objetivo: 2500, fecha: "2027-12-31", color: "#007AFF", cuentas: [SOLES], nombre: "Viaje" });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ target_amount: "2500.0000", target_date: "2027-12-31T05:00:00.000Z", color_hex: "#007AFF" });
    const sin = await post(browser, "/api/metas/guardar", { id: META, fecha: null });
    expect(await sin.json()).toEqual({ id: META, sin_cambios: true });
    expect(llamadas).toHaveLength(1);
  });

  it("rechaza una meta sin cuentas, sin objetivo o con una cuenta del sistema", async () => {
    await rechazada("/api/metas/guardar", { nombre: "X", objetivo: 10 }, "cuentas");
    await rechazada("/api/metas/guardar", { nombre: "X", cuentas: [SOLES] }, "objetivo");
    await rechazada("/api/metas/guardar", { id: META, cuentas: [] }, "cuentas");
    await rechazada("/api/metas/guardar", { nombre: "X", objetivo: 10, cuentas: [GRUPOS] }, "cuentas");
    await rechazada("/api/metas/guardar", { id: META, mensual: -1 }, "mensual");
  });

  it("«Agregar» suma un movimiento como lo codifica la app, con tope en lo sin asignar de la cuenta", async () => {
    const { browser, llamadas } = await montar();
    const foto = (await (await browser.request("/api/metas")).json()) as Metas;
    const libre = foto.cuentas.find((c) => c.id === SOLES)!.sin_asignar;
    expect(libre).toBeGreaterThan(0);
    const demasiado = await post(browser, "/api/metas/guardar", { id: META, mover: { tipo: "agregar", cuenta: SOLES, monto: libre + 0.01 } });
    expect([demasiado.status, await demasiado.json()]).toEqual([400, { error: "entrada", campo: "monto_tope" }]);
    expect(llamadas).toEqual([]);
    const res = await post(browser, "/api/metas/guardar", { id: META, mover: { tipo: "agregar", cuenta: SOLES, monto: 100.5 } });
    expect([res.status, await res.json()]).toEqual([200, { id: META, movida: true }]);
    const raw = String(plano(llamadas[0]!.args.p_fields).movements_raw);
    expect(JSON.parse(raw)).toEqual([
      { cuenta: SOLES.toUpperCase(), fecha: 1790000000, monto: 5000, tipo: "agregar" },
      { cuenta: SOLES.toUpperCase(), fecha: 1800000000, monto: 10050, tipo: "agregar" },
    ]);
    expect(Object.keys(llamadas[0]!.args.p_fields as object)).toEqual(["movements_raw"]);
  });

  it("«Retirar» va en negativo y no saca más de lo que la meta tiene en esa cuenta", async () => {
    const { browser, llamadas } = await montar();
    const foto = (await (await browser.request("/api/metas")).json()) as Metas;
    const tiene = foto.metas.find((m) => m.id === META)!.por_cuenta.find((c) => c.id === SOLES)!.monto;
    const demasiado = await post(browser, "/api/metas/guardar", { id: META, mover: { tipo: "retirar", cuenta: SOLES, monto: tiene + 1 } });
    expect(await demasiado.json()).toEqual({ error: "entrada", campo: "monto_tope" });
    await post(browser, "/api/metas/guardar", { id: META, mover: { tipo: "retirar", cuenta: SOLES, monto: 20 } });
    const lista = JSON.parse(String(plano(llamadas[0]!.args.p_fields).movements_raw)) as { monto: number; tipo: string }[];
    expect(lista.at(-1)).toMatchObject({ monto: -2000, tipo: "retirar" });
  });

  it("mover a una cuenta que no es de la meta, o con un tipo que no es agregar/retirar, se rechaza", async () => {
    await rechazada("/api/metas/guardar", { id: META, mover: { tipo: "agregar", cuenta: DOLARES, monto: 1 } }, "cuenta");
    await rechazada("/api/metas/guardar", { id: META, mover: { tipo: "usar", cuenta: SOLES, monto: 1 } }, "tipo");
    await rechazada("/api/metas/guardar", { id: META, mover: { tipo: "agregar", cuenta: SOLES, monto: 0 } }, "monto");
  });

  it("una historia de movimientos que no se lee no se reescribe", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/metas/guardar", { id: META_ROTA, mover: { tipo: "agregar", cuenta: SOLES, monto: 1 } });
    expect([res.status, await res.json()]).toEqual([403, { error: "no_permitido" }]);
    expect(llamadas).toEqual([]);
  });

  it("borrar es la función de tombstone", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/metas/borrar", { id: META });
    expect([res.status, await res.json()]).toEqual([200, { id: META, borrada: true }]);
    expect([llamadas[0]!.fn, llamadas[0]!.args.p_sync_id]).toEqual(["web_delete_savings_goal", META]);
  });

  it("lo editable dice si la historia no se lee", async () => {
    const { browser } = await montar();
    expect(await (await browser.request(`/api/planificacion/editable?tipo=meta&id=${META}`)).json()).toEqual({
      meta: { id: META, nombre: "Viaje", objetivo: 2000, mensual: 0, fecha: null, color: "#0E9F8A", divisa: "PEN", cuentas: [SOLES], movimientos_ilegibles: false },
    });
    const rota = (await (await browser.request(`/api/planificacion/editable?tipo=meta&id=${META_ROTA}`)).json()) as { meta: { movimientos_ilegibles: boolean } };
    expect(rota.meta.movimientos_ilegibles).toBe(true);
  });
});

// ─── Pagos planificados ────────────────────────────────────────────────────────────────────────────────────────

describe("pagos planificados", () => {
  it("crear uno mensual: la unidad `split` entera sin reparto, el día del mes de la fecha y lo que la app pone por defecto", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/pagos/guardar", { nombre: "Gimnasio", monto: 120, divisa: "PEN", cuenta: SOLES, subcategoria: SUB_MERCADO, recurrente: true, frecuencia: "monthly", fecha: "2027-01-20" });
    expect(res.status).toBe(201);
    const { id } = (await res.json()) as { id: string };
    const { fn, args } = llamadas[0]!;
    expect([fn, args.p_sync_id]).toEqual(["web_upsert_scheduled_payment", id]);
    const campos = args.p_fields as Record<string, Record<string, unknown>>;
    expect(campos.split).toEqual({ amount: "120.0000", split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null });
    expect(plano(campos)).toMatchObject({
      name: "Gimnasio",
      currency_code: "PEN",
      transaction_type: "expense",
      account_ref: SOLES,
      subcategory_ref: SUB_MERCADO,
      is_recurring: true,
      recurrence_type: "monthly",
      recurrence_interval: 1,
      next_due_date: "2027-01-20T05:00:00.000Z",
      day_of_month: 20,
      selected_weekdays: null,
      yearly_month: null,
      yearly_day: null,
      end_date: null,
      is_active: true,
      is_variable_amount: false,
      payment_category: "recurring",
      notify_on_due_date: true,
      notify_days_before: 3,
      skipped_dates_raw: [],
    });
  });

  it("semanal toma el día de la semana de la fecha (1 = domingo); anual, su mes y día; una vez, sin fecha final", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/pagos/guardar", { nombre: "Clase", monto: 30, divisa: "PEN", cuenta: SOLES, subcategoria: SUB_MERCADO, frecuencia: "weekly", cada: 2, fecha: "2027-01-17", hasta: "2027-06-30" });
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ selected_weekdays: ["1"], recurrence_interval: 2, day_of_month: null, end_date: "2027-06-30T05:00:00.000Z" });
    await post(browser, "/api/pagos/guardar", { nombre: "Dominio", monto: 15, divisa: "USD", cuenta: DOLARES, subcategoria: SUB_MERCADO, frecuencia: "yearly", fecha: "2027-03-09" });
    expect(plano(llamadas[1]!.args.p_fields)).toMatchObject({ yearly_month: 3, yearly_day: 9, day_of_month: null, selected_weekdays: null });
    await post(browser, "/api/pagos/guardar", { nombre: "Matrícula", monto: 500, divisa: "PEN", cuenta: SOLES, subcategoria: SUB_MERCADO, tipo: "expense", recurrente: false, fecha: "2027-03-01", hasta: "2027-06-30" });
    expect(plano(llamadas[2]!.args.p_fields)).toMatchObject({ is_recurring: false, end_date: null });
  });

  it("editar el monto manda la unidad `split` entera con el reparto que tenía; cambiar el nombre, solo el nombre", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/pagos/guardar", { id: PAGO, monto: 49.9 });
    expect(llamadas[0]!.args.p_fields).toEqual({ split: { amount: "49.9000", split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null } });
    await post(browser, "/api/pagos/guardar", { id: PAGO, nombre: "Netflix Premium", monto: 44.9, nota: "" });
    expect(llamadas[1]!.args.p_fields).toEqual({ name: { name: "Netflix Premium" } });
  });

  it("cambiar la fecha reescribe el calendario entero; la misma fecha no escribe", async () => {
    const { browser, llamadas } = await montar();
    const igualAntes = await post(browser, "/api/pagos/guardar", { id: PAGO, fecha: "2027-02-05", frecuencia: "monthly" });
    expect(await igualAntes.json()).toEqual({ id: PAGO, sin_cambios: true });
    await post(browser, "/api/pagos/guardar", { id: PAGO, fecha: "2027-02-12" });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ next_due_date: "2027-02-12T05:00:00.000Z", day_of_month: 12 });
  });

  it("un préstamo no se toca aquí; de uno compartido no se cambia el monto sin su reparto", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/pagos/guardar", { id: PRESTAMO, monto: 1 });
    expect([res.status, await res.json()]).toEqual([403, { error: "no_permitido" }]);
    await rechazada("/api/pagos/guardar", { id: PAGO_GRUPO, monto: 1 }, "reparto");
    expect(llamadas).toEqual([]);
    const r = (await (await browser.request(`/api/planificacion/editable?tipo=pago&id=${PRESTAMO}`)).json()) as { pago: { bloqueado: boolean } };
    expect(r.pago.bloqueado).toBe(true);
  });

  it("rechaza sin tocar la base lo que falta o no vale", async () => {
    await rechazada("/api/pagos/guardar", { nombre: "X", divisa: "PEN", cuenta: SOLES, fecha: "2027-01-20" }, "monto");
    await rechazada("/api/pagos/guardar", { nombre: "X", monto: 1, divisa: "PEN", fecha: "2027-01-20" }, "cuenta");
    await rechazada("/api/pagos/guardar", { nombre: "X", monto: 1, divisa: "PEN", cuenta: SOLES }, "fecha");
    await rechazada("/api/pagos/guardar", { nombre: "X", monto: 1, divisa: "PEN", cuenta: GRUPOS, fecha: "2027-01-20" }, "cuenta");
    await rechazada("/api/pagos/guardar", { nombre: "X", monto: 1, divisa: "PEN", cuenta: SOLES, fecha: "2027-01-20", frecuencia: "hourly" }, "frecuencia");
    await rechazada("/api/pagos/guardar", { nombre: "X", monto: 1, divisa: "PEN", cuenta: SOLES, fecha: "2027-01-20" }, "subcategoria");
    await rechazada("/api/pagos/guardar", { id: PAGO, fecha: "2027-03-01", hasta: "2027-02-01" }, "hasta");
    await rechazada("/api/pagos/guardar", { id: PAGO, cada: 0 }, "cada");
    await rechazada("/api/pagos/guardar", { id: PAGO, subcategoria: NO_EXISTE }, "subcategoria");
  });

  it("borrar es la función de tombstone; la base dice si es de Grupos", async () => {
    const { browser, llamadas } = await montar({
      responder: (l) => (l.args.p_sync_id === PAGO_GRUPO ? Response.json({ code: "P0001", message: "yala_not_allowed" }, { status: 400 }) : undefined),
    });
    const res = await post(browser, "/api/pagos/borrar", { id: PAGO });
    expect([res.status, await res.json()]).toEqual([200, { id: PAGO, borrada: true }]);
    expect(llamadas[0]!.fn).toBe("web_delete_scheduled_payment");
    const grupo = await post(browser, "/api/pagos/borrar", { id: PAGO_GRUPO });
    expect([grupo.status, await grupo.json()]).toEqual([403, { error: "no_permitido" }]);
  });

  it("lo editable trae la fecha del próximo cobro en tu zona", async () => {
    const { browser } = await montar();
    expect(await (await browser.request(`/api/planificacion/editable?tipo=pago&id=${PAGO}`)).json()).toEqual({
      pago: {
        id: PAGO, nombre: "Netflix", monto: 44.9, divisa: "PEN", tipo: "expense", cuenta: SOLES, subcategoria: SUB_MERCADO, nota: "", recurrente: true,
        frecuencia: "monthly", cada: 1, fecha: "2027-02-05", hasta: null, dia_del_mes: 5, dias_semana: [], mes_anual: null, dia_anual: null,
        activo: true, bloqueado: false,
        suscripcion: false, variable: false, aviso_el_dia: true, aviso_dias_antes: 0, etiquetas: [], logo: null, foto: null, compartido: null,
      },
    });
  });
});

// ─── Las piezas ────────────────────────────────────────────────────────────────────────────────────────────────

describe("las piezas del empaquetado", () => {
  it("un grupo tocado se completa con lo deseado y, si no, con la fila", () => {
    const plano: Record<string, unknown> = { amount: 5 };
    completarGrupo(plano, ["amount", "split_type", "split_total_amount"], { split_type: "equal", split_total_amount: "10" }, { split_total_amount: 20 });
    expect(plano).toEqual({ amount: 5, split_type: "equal", split_total_amount: 20 });
    const intacto: Record<string, unknown> = { name: "x" };
    completarGrupo(intacto, ["amount"], null, {});
    expect(intacto).toEqual({ name: "x" });
  });

  it("igual: listas como conjuntos, números por valor, instantes por milisegundo", () => {
    expect(igual(["a", "b"], ["b", "a"])).toBe(true);
    expect(igual("800.0000", 800)).toBe(true);
    expect(igual("2027-02-01T05:00:00+00:00", "2027-02-01T05:00:00.000Z")).toBe(true);
    expect(igual(null, undefined)).toBe(true);
    expect(igual("a", "b")).toBe(false);
  });

  it("el movimiento y el día de la semana, como la app", () => {
    expect(movimientoRaw("retirar", SOLES, 150, 1_800_000_000_000)).toEqual({ cuenta: SOLES.toUpperCase(), fecha: 1_800_000_000, monto: -150, tipo: "retirar" });
    expect(["2027-01-17", "2027-01-23"].map((d) => repeatDaysFor("weekly", d).weekdays)).toEqual([[1], [7]]);
    expect([movimientosGuardados(""), movimientosGuardados("{}"), movimientosGuardados("x")]).toEqual([[], null, null]);
  });
});

