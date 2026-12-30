/**
 * Corregir el saldo, eliminar una cuenta y cambiar su moneda (YAL-847): lo que el Worker calcula y manda a web9_07, con los
 * ejemplos de los tickets. La base imita `web_account_contents`; lo que hacen las funciones de verdad, en `sql/correr.sh`.
 */
import { describe, expect, it } from "vitest";
import { anotacionDePartida, bloqueosDeMoneda, fechaDePartida, sePuedeBorrar, sePuedeMover, type Inventario, type RegistroDeCuenta } from "../../src/worker/escrituraCuentas";
import type { CambioDeMoneda, ContenidoDeCuenta, EliminacionDeCuenta } from "../../src/client/app/api";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";

const AHORA = Date.UTC(2027, 11, 29, 17); // En Lima, el 29 a mediodía.
const BCP = "aaaaaaaa-0000-4000-8000-000000000001";
const EFE = "aaaaaaaa-0000-4000-8000-000000000002";
const WISE = "aaaaaaaa-0000-4000-8000-000000000003";
const VISA = "aaaaaaaa-0000-4000-8000-000000000004";
const VUSD = "aaaaaaaa-0000-4000-8000-000000000005";
const VIEJA = "aaaaaaaa-0000-4000-8000-000000000006";
const HUELLA = "0123456789abcdef0123456789abcdef";
const idTx = (n: number) => `bbbbbbbb-0000-4000-8000-${String(n).padStart(12, "0")}`;

const tx = (n: number, amount: number, o: Partial<RegistroDeCuenta> = {}): RegistroDeCuenta => ({
  id: idTx(n), date: "2027-12-10T17:00:00.000Z", local_day: "2027-12-10", amount, currency: "PEN", type: null, blocked: null, group: false, partner: null, partner_account: null,
  partner_amount: null, partner_date: null, split_type: null, split_total: null, split_mine: null, installments: null, created_at: "2027-12-10T17:00:00.000Z", meta_ref: null, ...o,
});
const inv = (id: string, currency: string, o: Partial<Inventario> = {}, type = "General"): Inventario => ({
  account: { id, name: "BCP", type, currency, archived: false, system: false, parent: null }, tx: [], drafts: [], scheduled: [], favorites: [], budgets: [], huella: HUELLA, ...o,
});
const partida = (n: number, amount: number, o: Partial<RegistroDeCuenta> = {}) => tx(n, amount, { type: "initial_balance", date: "2027-12-01T05:00:00.000Z", local_day: "2027-12-01", created_at: "2027-12-01T09:00:00.000Z", ...o });
/** Yala dice S/ 500: 700 de partida y un gasto de 200. Un ingreso de mañana no cuenta hoy. */
const QUINIENTOS = inv(BCP, "PEN", { tx: [partida(1, 700), tx(2, -200), tx(3, 999, { date: "2027-12-30T17:00:00.000Z", local_day: "2027-12-30" })] });

/** Soles por dólar: 3.75 el 10, 4 el 29. */
const TASAS = [
  { sync_id: "r1", date_key: "2027-12-10", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-12-10T06:00:00Z" },
  { sync_id: "r2", date_key: "2027-12-29", base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: "2027-12-29T06:00:00Z" },
];

async function abrir(inventarios: Inventario[], o: { tasas?: typeof TASAS; responder?: (l: Llamada) => Response | undefined } = {}) {
  return montar({
    ahoraMs: AHORA,
    sembrar: (sb: FakeSupabase, ana: TestUser) => {
      sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
      sb.seed("accounts", ana, [
        { sync_id: BCP, name: "BCP", currency_code: "PEN", type: "General", is_archived: false },
        { sync_id: EFE, name: "Efectivo", currency_code: "PEN", type: "Efectivo", is_archived: false },
        { sync_id: WISE, name: "Wise", currency_code: "USD", type: "General", is_archived: false },
        { sync_id: VISA, name: "Visa", currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false, credit_limit: 8000, credit_card_statement_day: 5, credit_card_payment_day: 20, credit_card_payment_reminder: true, credit_card_reminder_days_before: 3 },
        { sync_id: VUSD, name: "Visa USD", currency_code: "USD", type: "Tarjeta de crédito", is_archived: false, parent_account_id: VISA },
        { sync_id: VIEJA, name: "Vieja", currency_code: "PEN", type: "General", is_archived: true },
      ]);
      sb.seed("tx_items", ana, [{ sync_id: idTx(90), account_ref: EFE, amount: 150, currency_code: "PEN", date: "2027-12-05T17:00:00.000Z", local_day: "2027-12-05" }]);
      sb.seed("categories", ana, [{ sync_id: "cccccccc-0000-4000-8000-000000000001", name: "Otros", is_income: false }]);
      sb.seed("subcategories", ana, [{ sync_id: "dddddddd-0000-4000-8000-000000000001", name: "Ajustes de saldo", category_ref: "cccccccc-0000-4000-8000-000000000001" }]);
      sb.seed("exchange_rates", ana, o.tasas ?? TASAS);
    },
    responder: (l) => {
      const propia = o.responder?.(l);
      if (propia) return propia;
      if (l.fn !== "web_account_contents") return undefined;
      const i = inventarios.find((x) => x.account.id === l.args.p_account_id);
      return i ? Response.json(i) : Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 });
    },
  });
}
const ultima = (ls: Llamada[]) => ls[ls.length - 1]!;

describe("corregir el saldo (CTA-20)", () => {
  it("Yala dice S/ 500 y el banco S/ 480: un registro de ajuste de −S/ 20 en la fecha elegida", async () => {
    const m = await abrir([QUINIENTOS]);
    const c = (await (await post(m.browser, "/api/cuentas/contenido", { id: BCP })).json()) as ContenidoDeCuenta;
    expect(c.miembros).toEqual([{ id: BCP, nombre: "BCP", divisa: "PEN", saldo: 500, partida: 700, con_partida: true, vacia: false }]);
    expect(c.hoy).toBe("2027-12-29");
    const r = await post(m.browser, "/api/cuentas/saldo", { id: BCP, modo: "ajuste", objetivo: 480, vi: 500, fecha: "2027-12-20", nota: "Ajuste de saldo - 20 dic 2027", idioma: "es" });
    expect(r.status).toBe(200);
    const l = ultima(m.llamadas);
    expect(l.fn).toBe("web_correct_balance");
    expect(l.args).toMatchObject({ p_account_id: BCP, p_mode: "adjustment", p_huella: HUELLA, p_parts: [] });
    expect(plano(l.args.p_fields)).toMatchObject({ amount: "-20.0000", currency_code: "PEN", local_day: "2027-12-20", account_ref: BCP, note: "Ajuste de saldo - 20 dic 2027", subcategory_ref: "dddddddd-0000-4000-8000-000000000001" });
  });

  it("o cambiando el saldo de partida: de 700 a 680, el día 1 del mes de su primer registro y con la fecha en que se creó", async () => {
    const m = await abrir([QUINIENTOS]);
    expect((await post(m.browser, "/api/cuentas/saldo", { id: BCP, modo: "partida", objetivo: 480, vi: 500, idioma: "es" })).status).toBe(200);
    const f = plano(ultima(m.llamadas).args.p_fields);
    expect(ultima(m.llamadas).args.p_mode).toBe("initial_balance");
    expect(f).toMatchObject({ amount: "680.0000", local_day: "2027-12-01", date: "2027-12-01T05:00:00.000Z", note: "Saldo inicial", created_at: "2027-12-01T09:00:00.000Z" });
    // Una cuenta que no es tarjeta no lleva anotación de cuotas.
    expect(f).not.toHaveProperty("meta_ref");
  });

  it("en una tarjeta, el saldo de partida anota sus cuotas y las mueve con él", async () => {
    const parte = tx(8, -300, { type: "adjustment", installments: 6, meta_ref: `saldoEnCuotas:${VISA.toUpperCase()}:ab12cd34:30000`, date: "2027-12-01T05:00:00.000Z" });
    const visa = inv(VISA, "PEN", { tx: [partida(7, -900, { meta_ref: "saldoInicial:ab12cd34=30000,edicion=5,vzz=1" }), parte, tx(9, -50, { date: "2027-11-15T17:00:00.000Z" })] }, "Tarjeta de crédito");
    const m = await abrir([visa]);
    expect((await post(m.browser, "/api/cuentas/saldo", { id: VISA, modo: "partida", objetivo: -1300, vi: -1250, idioma: "es" })).status).toBe(200);
    const a = ultima(m.llamadas).args;
    expect(plano(a.p_fields)).toMatchObject({ amount: "-950.0000", local_day: "2027-11-01" });
    expect(plano(a.p_fields).meta_ref).toMatch(new RegExp(`^saldoInicial:ab12cd34=30000,desempate=\\d+,edicion=${AHORA},version=${AHORA},vzz=1$`));
    expect(a.p_parts).toHaveLength(1);
    expect(plano((a.p_parts as { fields: unknown }[])[0]!.fields)).toMatchObject({ amount: "-300.0000", local_day: "2027-11-01" });
  });

  it("si ya no es el saldo que se enseñó, no se corrige; y si cuadra, no se escribe nada", async () => {
    const m = await abrir([QUINIENTOS]);
    expect((await post(m.browser, "/api/cuentas/saldo", { id: BCP, modo: "ajuste", objetivo: 480, vi: 490, idioma: "es" })).status).toBe(409);
    expect(await (await post(m.browser, "/api/cuentas/saldo", { id: BCP, modo: "ajuste", objetivo: 500, vi: 500, idioma: "es" })).json()).toMatchObject({ sin_cambios: true });
    // Ni un ajuste de mañana: no contaría hoy.
    expect(await (await post(m.browser, "/api/cuentas/saldo", { id: BCP, modo: "ajuste", objetivo: 480, vi: 500, fecha: "2027-12-30", idioma: "es" })).json()).toMatchObject({ campo: "fecha" });
    expect(await (await post(m.browser, "/api/cuentas/saldo", { id: BCP, modo: "ajuste", objetivo: 480.555, vi: 500, idioma: "es" })).json()).toMatchObject({ campo: "saldo" });
    expect(new Set(m.llamadas.map((l) => l.fn))).toEqual(new Set(["web_account_contents"]));
  });

  it("una tarjeta enseña el saldo de cada moneda, y las que no puede tomar", async () => {
    const m = await abrir([inv(VISA, "PEN", { tx: [tx(1, -300)] }), inv(VUSD, "USD", { tx: [tx(2, -20, { currency: "USD" })] })]);
    const c = (await (await post(m.browser, "/api/cuentas/contenido", { id: VISA })).json()) as ContenidoDeCuenta;
    expect(c.miembros.map((x) => [x.divisa, x.saldo])).toEqual([["PEN", -300], ["USD", -20]]);
    expect(c.moneda).toEqual({ linea: false, bloqueos: [], ocupadas: ["USD"] });
    const l = (await (await post(m.browser, "/api/cuentas/contenido", { id: VUSD })).json()) as ContenidoDeCuenta;
    expect(l.moneda.linea).toBe(true);
  });

  it("sin web9_07 aplicada responde «escritura apagada», y editar la cuenta sigue funcionando", async () => {
    const m = await abrir([], { responder: (l) => (l.fn === "web_account_contents" ? Response.json({ code: "PGRST202" }, { status: 404 }) : undefined) });
    const r = await post(m.browser, "/api/cuentas/contenido", { id: BCP });
    expect(r.status).toBe(409);
    expect(await r.json()).toMatchObject({ error: "escritura_apagada" });
    expect((await post(m.browser, "/api/cuentas/guardar", { id: BCP, nombre: "BCP Soles" })).status).toBe(200);
  });
});

describe("eliminar una cuenta (CTA-19)", () => {
  const conTodo = inv(BCP, "PEN", {
    tx: [partida(1, 700), tx(2, -100), tx(3, -100, { type: "transfer", blocked: "transfer", partner: idTx(4), partner_account: EFE, partner_amount: 100, partner_date: "2027-12-10T17:00:00.000Z" })],
    scheduled: [{ id: idTx(20), name: "Alquiler", amount: 1500, currency: "PEN", group: false }],
    favorites: [{ id: idTx(21), name: "Café", amount: 8, currency: null, own: true }, { id: idTx(22), name: "A BCP", amount: 5, currency: "USD", own: false }],
    drafts: [{ id: idTx(23), amount: -15, date: "2027-12-10T17:00:00.000Z", converts: true }],
    budgets: [{ id: idTx(24), name: "Comida", only: true }],
  });

  it("dice lo que hay y cómo queda cada destino: la transferencia entre las dos se quita, y una en otra moneda no se puede", async () => {
    const m = await abrir([conTodo]);
    const d = (await (await post(m.browser, "/api/cuentas/eliminar/ver", { id: BCP })).json()) as EliminacionDeCuenta;
    expect(d).toMatchObject({ huella: HUELLA, saldo: 500, vacia: false, registros: 3, pagos: 1, favoritos: 1, pendientes: 1, presupuestos: 1, presupuestos_solo_esta: 1, puede_borrar: true, con_transferencias: true });
    // Primero las de su moneda; ni la archivada ni ella misma. 150 − 100 (la pata que se quita) + 700 − 100 = 650.
    expect(d.destinos.map((x) => x.nombre)).toEqual(["Efectivo", "Visa", "Visa USD", "Wise"]);
    expect(d.destinos[0]).toMatchObject({ puede: true, saldo: { antes: 150, despues: 650 }, quitadas: 1, convierte: false });
    expect(d.destinos[3]).toMatchObject({ puede: false, motivo: "moneda" });
  });

  it("mover manda la cuenta destino y la huella; borrar, sin destino", async () => {
    const m = await abrir([conTodo]);
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: EFE, divisa: "PEN", huella: HUELLA })).status).toBe(200);
    expect(ultima(m.llamadas)).toMatchObject({ fn: "web_remove_account", args: { p_account_id: BCP, p_to: EFE, p_huella: HUELLA, p_conv: { tx_items: {}, inbox_drafts: {}, scheduled_payments: {}, favorite_payments: {} } } });
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: null, huella: HUELLA })).status).toBe(200);
    expect(ultima(m.llamadas).args).toMatchObject({ p_to: null, p_conv: null });
    // Lo que cambió desde que se enseñó, un destino imposible y un cuerpo sin huella no llegan a escribir.
    const antes = m.llamadas.filter((l) => l.fn === "web_remove_account").length;
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: EFE, divisa: "PEN", huella: "f".repeat(32) })).status).toBe(409);
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: WISE, divisa: "USD", huella: HUELLA })).status).toBe(403);
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: VIEJA, divisa: "PEN", huella: HUELLA })).status).toBe(403);
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: null })).status).toBe(400);
    // El destino ya no está en la moneda que se enseñó: se convertiría sin que nadie lo confirmara.
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: EFE, divisa: "USD", huella: HUELLA })).status).toBe(409);
    expect(m.llamadas.filter((l) => l.fn === "web_remove_account").length).toBe(antes);
  });

  it("a otra moneda: los registros con la tasa de su día, los pagos y favoritos con la de hoy", async () => {
    const libre = inv(BCP, "PEN", { ...conTodo, tx: [tx(2, -375, { split_type: "exact", split_total: 750, split_mine: 375 })] });
    const m = await abrir([libre]);
    const d = (await (await post(m.browser, "/api/cuentas/eliminar/ver", { id: BCP })).json()) as EliminacionDeCuenta;
    expect(d.destinos.find((x) => x.id === WISE)).toMatchObject({ puede: true, saldo: { antes: 0, despues: -100 }, convierte: true });
    expect((await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: WISE, divisa: "USD", huella: HUELLA })).status).toBe(200);
    const conv = ultima(m.llamadas).args.p_conv as Record<string, Record<string, unknown>>;
    expect(conv.tx_items![idTx(2)]).toEqual({ amount: "-100.0000", amount_in_preferred_currency: "-375.0000", exchange_rate: "3.75000000", preferred_currency_code: "PEN", is_exchange_rate_provisional: false, split_total_amount: "200.0000", split_my_value: "100.0000" });
    expect(conv.inbox_drafts).toEqual({ [idTx(23)]: "-4.0000" });
    expect(conv.scheduled_payments).toEqual({ [idTx(20)]: "375.0000" });
    expect(conv.favorite_payments).toEqual({ [idTx(21)]: "2.0000" });
  });

  it("con más registros de los que se leen, no enseña un saldo a medias", async () => {
    const m = await abrir([inv(BCP, "PEN", { tx: [tx(2, -375)] })]);
    m.supabase.seed("tx_items", m.ana, Array.from({ length: 10_001 }, (_, i) => ({ sync_id: `eeeeeeee-0000-4000-8000-${String(i).padStart(12, "0")}`, account_ref: VISA, amount: 1, currency_code: "PEN", date: "2027-12-05T17:00:00.000Z", local_day: "2027-12-05" })));
    const d = (await (await post(m.browser, "/api/cuentas/eliminar/ver", { id: BCP })).json()) as EliminacionDeCuenta;
    expect(d.destinos.find((x) => x.id === VISA)).toMatchObject({ puede: true, saldo: null });
    expect(d.destinos.find((x) => x.id === EFE)).toMatchObject({ saldo: { antes: 150, despues: -225 } });
  });

  it("si falta el tipo de cambio de un día, no se mueve nada", async () => {
    const m = await abrir([inv(BCP, "PEN", { tx: [tx(2, -375, { date: "2027-12-11T17:00:00.000Z" })] })]);
    const d = (await (await post(m.browser, "/api/cuentas/eliminar/ver", { id: BCP })).json()) as EliminacionDeCuenta;
    expect(d.destinos.find((x) => x.id === WISE)).toMatchObject({ puede: false, motivo: "tasas" });
    expect(await (await post(m.browser, "/api/cuentas/eliminar", { id: BCP, a: WISE, divisa: "USD", huella: HUELLA })).json()).toMatchObject({ campo: "tasas" });
    expect(m.llamadas.some((l) => l.fn === "web_remove_account")).toBe(false);
  });

  it("las reglas de la app: lo de Grupos se mueve en su moneda y no se borra", () => {
    const grupo = inv(BCP, "PEN", { tx: [tx(1, -60, { blocked: "group", group: true })] });
    expect(sePuedeBorrar(grupo)).toBe(false);
    expect(sePuedeMover(grupo, { id: EFE, divisa: "PEN" })).toBe(true);
    expect(sePuedeMover(grupo, { id: WISE, divisa: "USD" })).toBe(false);
    // Una transferencia con la propia destino se quita: no frena, aunque la moneda sea otra.
    expect(sePuedeMover(inv(BCP, "PEN", { tx: [tx(1, -60, { blocked: "transfer", partner_account: WISE })] }), { id: WISE, divisa: "USD" })).toBe(true);
    expect(sePuedeMover(inv(BCP, "PEN", { scheduled: [{ id: "x", name: null, amount: 1, currency: "PEN", group: true }] }), { id: WISE, divisa: "USD" })).toBe(false);
    expect(sePuedeMover(inv(BCP, "PEN", { drafts: [{ id: "x", amount: 1, date: null, converts: false }] }), { id: WISE, divisa: "USD" })).toBe(false);
    expect(sePuedeBorrar(inv(BCP, "PEN", { tx: [tx(1, -60, { blocked: "transfer" })] }))).toBe(true);
  });
});

describe("cambiar la moneda (CTA-21)", () => {
  const libre = inv(BCP, "PEN", { tx: [partida(1, 750, { date: "2027-12-10T05:00:00.000Z" }), tx(2, -375)], scheduled: [{ id: idTx(20), name: "Alquiler", amount: 1500, currency: "PEN", group: false }] });

  it("enseña el saldo antes y después y guarda esas mismas cifras, en una sola operación", async () => {
    const m = await abrir([libre]);
    const v = (await (await post(m.browser, "/api/cuentas/moneda/ver", { id: BCP, divisa: "USD" })).json()) as CambioDeMoneda;
    expect(v).toEqual({ huella: HUELLA, de: "PEN", a: "USD", faltan: 0, registros: 2, pendientes: 0, planes: [{ nombre: "Alquiler", de: 1500, divisa: "PEN", a: 375 }], planes_aproximados: false, saldo: { antes: 375, despues: 100 }, con_partida: true });
    expect((await post(m.browser, "/api/cuentas/moneda", { id: BCP, divisa: "USD", huella: HUELLA })).status).toBe(200);
    const escritas = m.llamadas.filter((l) => l.fn !== "web_account_contents");
    expect(escritas.map((l) => l.fn)).toEqual(["web_change_account_currency"]);
    expect(escritas[0]!.args).toMatchObject({ p_account_id: BCP, p_currency: "USD", p_huella: HUELLA, p_conv: { tx_items: { [idTx(1)]: { amount: "200.0000" }, [idTx(2)]: { amount: "-100.0000" } }, scheduled_payments: { [idTx(20)]: "375.0000" } } });
  });

  it("se bloquea con transferencias o registros de grupos, en una línea y a la moneda de una de sus líneas", async () => {
    const bloqueada = inv(BCP, "PEN", { tx: [tx(1, 5, { blocked: "settlement", group: true }), tx(2, 5, { blocked: "transfer" })] });
    expect(bloqueosDeMoneda(bloqueada)).toEqual(["transfer", "settlement"]);
    const m = await abrir([bloqueada, inv(VISA, "PEN"), inv(VUSD, "USD")]);
    for (const [id, divisa] of [[BCP, "USD"], [VISA, "USD"], [VUSD, "EUR"]]) {
      expect((await post(m.browser, "/api/cuentas/moneda/ver", { id, divisa })).status).toBe(403);
      expect((await post(m.browser, "/api/cuentas/moneda", { id, divisa, huella: HUELLA })).status).toBe(403);
    }
    expect((await post(m.browser, "/api/cuentas/moneda", { id: VISA, divisa: "EUR", huella: HUELLA })).status).toBe(200);
  });

  it("si faltan tipos de cambio, lo dice antes de confirmar y no cambia nada", async () => {
    const m = await abrir([inv(BCP, "PEN", { tx: [tx(1, 5, { date: "2027-12-11T17:00:00.000Z" }), tx(2, 5, { date: "2027-12-12T17:00:00.000Z" })] })]);
    expect(await (await post(m.browser, "/api/cuentas/moneda/ver", { id: BCP, divisa: "USD" })).json()).toMatchObject({ faltan: 2 });
    expect(await (await post(m.browser, "/api/cuentas/moneda", { id: BCP, divisa: "USD", huella: HUELLA })).json()).toMatchObject({ campo: "tasas" });
    expect(m.llamadas.some((l) => l.fn === "web_change_account_currency")).toBe(false);
  });

  it("para los pagos vale el último tipo de cambio de días anteriores, y lo avisa", async () => {
    const m = await abrir([inv(BCP, "PEN", { scheduled: libre.scheduled })], { tasas: TASAS.slice(0, 1) });
    expect(await (await post(m.browser, "/api/cuentas/moneda/ver", { id: BCP, divisa: "USD" })).json()).toMatchObject({ faltan: 0, planes_aproximados: true, planes: [{ a: 400 }], saldo: null });
  });
});

describe("una cuenta que deja de ser tarjeta (CTA-47)", () => {
  it("pierde el límite, el corte y el aviso", async () => {
    const m = await abrir([]);
    expect((await post(m.browser, "/api/cuentas/guardar", { id: VISA, tipo: "Efectivo" })).status).toBe(200);
    expect(plano(ultima(m.llamadas).args.p_fields)).toEqual({ type: "Efectivo", credit_limit: null, credit_card_statement_day: null, credit_card_payment_day: 1, credit_card_payment_reminder: false, credit_card_reminder_days_before: 0 });
  });
  it("una que nunca lo fue no escribe nada de más, y una tarjeta conserva lo suyo", async () => {
    const m = await abrir([]);
    await post(m.browser, "/api/cuentas/guardar", { id: BCP, tipo: "Efectivo" });
    expect(plano(ultima(m.llamadas).args.p_fields)).toEqual({ type: "Efectivo" });
    await post(m.browser, "/api/cuentas/guardar", { id: VISA, nombre: "Visa Oro" });
    expect(plano(ultima(m.llamadas).args.p_fields)).toEqual({ name: "Visa Oro" });
  });
});

describe("el saldo de partida", () => {
  it("nunca cae en un mes futuro, y sin registros es el mes en curso", () => {
    const c = { tz: "America/Lima", preferida: "PEN", hoy: "2027-12-29" as const };
    expect(fechaDePartida(inv(BCP, "PEN"), c).local_day).toBe("2027-12-01");
    expect(fechaDePartida(inv(BCP, "PEN", { tx: [tx(1, 5, { date: "2028-02-10T17:00:00.000Z" })] }), c).local_day).toBe("2027-12-01");
  });
  it("una parte en cuotas de antes, sin marca, se anota por el segundo en que se creó", () => {
    const v = inv(VISA, "PEN", { tx: [tx(1, -300.1, { type: "adjustment", installments: 3, created_at: "2027-12-10T17:00:00.900Z" })] }, "Tarjeta de crédito");
    expect(anotacionDePartida(v, 10, 0)).toBe(`saldoInicial:a${Date.UTC(2027, 11, 10, 17) / 1000}=30010,desempate=1,edicion=10,version=10`);
    expect(anotacionDePartida(inv(VISA, "PEN", {}, "Tarjeta de crédito"), 10, 0)).toBeNull();
  });
});
