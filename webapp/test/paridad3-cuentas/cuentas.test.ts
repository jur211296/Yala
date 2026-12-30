/**
 * Cuentas y tarjetas iguales en la app y en la web (YAL-869): lo que el Worker lee y guarda, con los ejemplos de los tickets y sobre una
 * nube que guarda de verdad (`nube.ts`). Lo de web9_24 en la base, en `sql/correr.sh`.
 */
import { describe, expect, it } from "vitest";
import type { CuentaEditable } from "../../src/client/app/api";
import type { Cuentas, DetalleDeCuenta } from "../../src/worker/lecturas/cuentas";
import { WEB_RPCS_TARJETAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { nubeDeCuentas } from "./nube";

const AHORA = Date.UTC(2027, 0, 15, 17); // En Lima, el 15 de enero a mediodía.
const A = (n: number) => `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [SUELDO, EFECTIVO, AHORROS, VISA, VUSD, GRUPOS, VIEJA, OTRA] = [1, 2, 3, 4, 5, 6, 7, 8].map(A) as [string, string, string, string, string, string, string, string];
const TARJETA = "Tarjeta de crédito";
const COMIDA = "cccccccc-0000-4000-8000-000000000001";
const INGRESOS = "cccccccc-0000-4000-8000-000000000002";

const cuenta = (sync_id: string, name: string, o: Record<string, unknown> = {}) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, color_hex: "#6366F1", icon_name: "building.columns.fill", ...o });
let n = 0;
const tx = (account_ref: string, amount: number, dia: string, o: Record<string, unknown> = {}) => ({
  sync_id: `bbbbbbbb-0000-4000-8000-${String(++n).padStart(12, "0")}`, account_ref, amount, currency_code: "PEN", date: `${dia}T17:00:00.000Z`, local_day: dia, category_ref: amount < 0 ? COMIDA : INGRESOS, ...o,
});

interface Mundo extends Montaje {
  leer: <T>(ruta: string) => Promise<T>;
  cuentas: () => Promise<Cuentas>;
  editable: (id: string) => Promise<CuentaEditable>;
  fila: (id: string) => Record<string, unknown>;
  pref: (k: string) => unknown;
}

async function abrir(o: { prefs?: Record<string, string>; sin9_23?: boolean; mas?: (sb: FakeSupabase, ana: TestUser) => void } = {}): Promise<Mundo> {
  let responde: ReturnType<typeof nubeDeCuentas> | null = null;
  const m = await montar({
    ahoraMs: AHORA,
    sembrar: (sb, ana) => {
      responde = nubeDeCuentas(sb, ana, o.sin9_23);
      sb.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", ...o.prefs }).map(([key, value]) => ({ key, value })));
      sb.seed("accounts", ana, [
        cuenta(AHORROS, "Ahorros", { type: "Cuenta de ahorros" }), cuenta(EFECTIVO, "Efectivo", { type: "Efectivo" }), cuenta(SUELDO, "Sueldo", { type: "Cuenta corriente", icon_name: "star.fill" }),
        cuenta(VISA, "Visa", { type: TARJETA, credit_card_statement_day: 10, credit_card_payment_day: 25, credit_card_payment_reminder: true, credit_card_reminder_days_before: 5, account_number: "4111 1111 1111 1256" }),
        cuenta(VUSD, "Visa · USD", { type: TARJETA, currency_code: "USD", parent_account_id: VISA }),
        cuenta(GRUPOS, "Grupos PEN", { is_system_account: true }),
        cuenta(VIEJA, "Vieja", { is_archived: true }), cuenta(OTRA, "Antigua", { is_archived: true }),
      ]);
      sb.seed("categories", ana, [{ sync_id: COMIDA, name: "Comida", is_income: false }, { sync_id: INGRESOS, name: "Ingresos", is_income: true }]);
      sb.seed("tx_items", ana, [
        tx(SUELDO, 3000, "2027-01-02"), tx(SUELDO, -100, "2027-01-03"), tx(SUELDO, -50, "2027-01-03"), tx(SUELDO, 20, "2027-01-04", { category_ref: COMIDA }),
        // No entran: una transferencia, el saldo inicial y lo fechado mañana.
        tx(SUELDO, -500, "2027-01-05", { balance_adjustment_type: "transfer", transfer_pair_id: "x", category_ref: null }), tx(SUELDO, 1000, "2027-01-01", { balance_adjustment_type: "initial_balance", category_ref: null }), tx(SUELDO, -999, "2027-01-16"),
        // Diciembre hasta el 15, y después.
        tx(SUELDO, 2000, "2026-12-02"), tx(SUELDO, -200, "2026-12-10"), tx(SUELDO, -700, "2026-12-20"),
        tx(EFECTIVO, 500, "2027-01-02"), tx(AHORROS, 5000, "2027-01-02"), tx(VISA, -300, "2027-01-05"),
      ]);
      sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: "2027-01-15T06:00:00Z" }]);
      o.mas?.(sb, ana);
    },
    responder: (l) => responde!(l),
  });
  const tablas = (m.supabase as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables;
  const leer = async <T,>(ruta: string) => (await (await m.browser.request(ruta)).json()) as T;
  return {
    ...m, leer,
    cuentas: () => leer<Cuentas>("/api/cuentas"),
    editable: async (id) => (await leer<{ cuenta: CuentaEditable }>(`/api/cuentas/editable?id=${id}`)).cuenta,
    fila: (id) => tablas.get("accounts")!.find((c) => c.sync_id === id)!,
    pref: (k) => tablas.get("user_preferences")!.find((p) => p.key === k)?.value,
  };
}
const nombres = (c: Cuentas) => c.cuentas.filter((x) => !x.archivada && !x.sistema).map((x) => x.nombre);
const cuerpo = async (r: Response) => [r.status, await r.json()] as [number, Record<string, unknown>];

describe("el orden de tus cuentas (CTA-23)", () => {
  it("Sueldo, Efectivo, Ahorros en la app salen así en la web; sin orden guardado, por nombre", async () => {
    expect(nombres(await (await abrir({ prefs: { accountsSortOrderNames: "Sueldo|Efectivo|Ahorros" } })).cuentas())).toEqual(["Sueldo", "Efectivo", "Ahorros", "Visa"]);
    expect(nombres(await (await abrir()).cuentas())).toEqual(["Ahorros", "Efectivo", "Sueldo", "Visa"]);
  });
  it("ordenar en la web guarda los nombres como la app, con cada línea detrás de su tarjeta, y se lee así", async () => {
    const m = await abrir({ prefs: { accountsSortOrderNames: "Sueldo|Efectivo|Ahorros" } });
    expect((await post(m.browser, "/api/cuentas/orden", { orden: [VISA, AHORROS, SUELDO] })).status).toBe(200);
    // Efectivo no iba en la lista (nació en otro aparato): va al final y no se pierde.
    expect(m.pref("accountsSortOrderNames")).toBe("Visa|Visa · USD|Ahorros|Sueldo|Efectivo");
    expect(nombres(await m.cuentas())).toEqual(["Visa", "Ahorros", "Sueldo", "Efectivo"]);
  });
  it("una repetida, una ajena, la de Grupos o una archivada no se ordenan", async () => {
    const m = await abrir();
    for (const orden of [[], [SUELDO, SUELDO], [A(99)], [GRUPOS], [VIEJA], "x"]) expect((await cuerpo(await post(m.browser, "/api/cuentas/orden", { orden })))[0]).toBe(400);
    expect(m.llamadas).toEqual([]);
  });
});

describe("qué suma en «Tu dinero hoy» (PANEL-32)", () => {
  it("dejar fuera el ahorro baja la cifra y se guarda como lo lee la app; volver a sumarlo lo quita de la preferencia", async () => {
    const m = await abrir();
    const antes = (await m.cuentas()).dinero!.importe;
    expect((await post(m.browser, "/api/cuentas/dinero", { id: AHORROS, suma: false })).status).toBe(200);
    expect(m.pref("panelMoneyAccountOverrides")).toBe(`${AHORROS.toUpperCase()}:0`);
    expect((await m.cuentas()).dinero!.importe).toBe(antes - 5000);
    await post(m.browser, "/api/cuentas/dinero", { id: AHORROS, suma: true });
    expect(m.pref("panelMoneyAccountOverrides")).toBe("");
  });
  it("una tarjeta que suma lleva sus otras divisas, y una línea no se elige aparte", async () => {
    const m = await abrir();
    await post(m.browser, "/api/cuentas/dinero", { id: VISA, suma: true });
    const visa = (await m.cuentas()).cuentas.find((c) => c.id === VISA)!;
    expect([visa.dinero, visa.lineas[0]!.dinero]).toEqual([true, true]);
    expect((await post(m.browser, "/api/cuentas/dinero", { id: VUSD, suma: false })).status).toBe(400);
    // La de tus grupos sí, como en la app.
    expect((await post(m.browser, "/api/cuentas/dinero", { id: GRUPOS, suma: false })).status).toBe(200);
  });
});

describe("las de tus grupos (CTA-25) y la cabecera (CTA-36)", () => {
  it("«Grupos PEN» viene marcada como de sistema, y archivarla o diseñarla lo rechaza la nube", async () => {
    const m = await abrir();
    const c = await m.cuentas();
    expect(c.cuentas.filter((x) => x.sistema).map((x) => x.nombre)).toEqual(["Grupos PEN"]);
    expect((await post(m.browser, "/api/cuentas/archivar", { ids: [GRUPOS], archivada: true })).status).toBe(403);
    expect((await post(m.browser, "/api/cuentas/diseno", { id: GRUPOS, diseno: null })).status).toBe(403);
  });
  it("cuatro activas —la tarjeta con dólares es una— y lo que suman, sin las excluidas ni las de tus grupos", async () => {
    const m = await abrir({ mas: (sb, ana) => sb.seed("tx_items", ana, [tx(GRUPOS, 77, "2027-01-03")]) });
    const c = await m.cuentas();
    // Sueldo 4.470 (con el saldo inicial, la transferencia y diciembre) + 500 + 5.000 − 300.
    expect(c.activas).toMatchObject({ cuantas: 4, importe: 9670 });
    expect(c.saldo.importe).toBe(9747);
    m.fila(AHORROS).exclude_from_statistics = true;
    expect((await m.cuentas()).activas).toMatchObject({ cuantas: 4, importe: 4670 });
  });
});

describe("otras divisas de una tarjeta (CTA-22)", () => {
  it("una tarjeta en soles gana su línea en euros: nombre, tipo y color de la tarjeta, y lo que debes", async () => {
    const m = await abrir();
    const [estado, r] = await cuerpo(await post(m.browser, "/api/cuentas/linea", { tarjeta: VISA, divisa: "EUR", saldo: -80, idioma: "es" }));
    expect([estado, r.saldo]).toEqual([201, "guardado"]);
    expect(m.fila(r.id as string)).toMatchObject({ name: "Visa · EUR", currency_code: "EUR", type: TARJETA, parent_account_id: VISA, color_hex: "#6366F1", is_archived: false });
    const visa = (await m.cuentas()).cuentas.find((c) => c.id === VISA)!;
    expect(visa.lineas.map((l) => [l.divisa, l.saldo])).toEqual([["EUR", -80], ["USD", 0]]);
  });
  it("no se repite una divisa, ni la suya, y ni una línea ni la de Grupos las llevan", async () => {
    const m = await abrir();
    for (const divisa of ["USD", "PEN"]) expect(await cuerpo(await post(m.browser, "/api/cuentas/linea", { tarjeta: VISA, divisa }))).toMatchObject([400, { campo: "divisa_ocupada" }]);
    for (const tarjeta of [VUSD, GRUPOS, VIEJA]) expect((await post(m.browser, "/api/cuentas/linea", { tarjeta, divisa: "EUR" })).status).toBe(403);
  });
  it("no cuenta para el plan gratis: con 4 cuentas se añade; separarla sí se frena", async () => {
    const m = await abrir();
    expect((await post(m.browser, "/api/cuentas/linea", { tarjeta: VISA, divisa: "EUR" })).status).toBe(201);
    expect(await cuerpo(await post(m.browser, "/api/cuentas/separar", { cuenta: VUSD }))).toEqual([403, { error: "requiere_pro", motivo: "limite_cuentas", limite: 4 }]);
    expect(m.fila(VUSD).parent_account_id).toBe(VISA);
  });
  it("vincular solo escribe el enlace; las que no se pueden dicen por qué; separarla la devuelve", async () => {
    const m = await abrir({ mas: (sb, ana) => sb.seed("accounts", ana, [cuenta(A(20), "Amex EUR", { currency_code: "EUR" })]) });
    const antes = await m.editable(VISA);
    expect(antes.divisas.candidatas.map((c) => [c.nombre, c.motivo])).toEqual([["Amex EUR", null], ["Ahorros", "misma_divisa"], ["Efectivo", "misma_divisa"], ["Sueldo", "misma_divisa"]]);
    expect(antes.divisas.lineas.map((l) => l.divisa)).toEqual(["USD"]);
    expect((await post(m.browser, "/api/cuentas/vincular", { tarjeta: VISA, cuenta: A(20) })).status).toBe(200);
    expect(plano(m.llamadas.at(-1)!.args.p_fields)).toEqual({ parent_account_id: VISA });
    expect((await m.editable(A(20))).divisas.linea_de).toEqual({ id: VISA, nombre: "Visa" });
    expect(await cuerpo(await post(m.browser, "/api/cuentas/vincular", { tarjeta: VISA, cuenta: SUELDO }))).toMatchObject([400, { campo: "misma_divisa" }]);
    expect((await cuerpo(await post(m.browser, "/api/cuentas/vincular", { tarjeta: SUELDO, cuenta: VISA })))[1]).toMatchObject({ campo: "tiene_lineas" });
    m.fila(EFECTIVO).is_archived = true; // Caben cuatro: suelta, la de euros es la cuarta.
    expect((await post(m.browser, "/api/cuentas/separar", { cuenta: A(20) })).status).toBe(200);
    expect(m.fila(A(20)).parent_account_id).toBeNull();
  });
});

describe("archivar y renombrar una tarjeta con varias divisas (CTA-26)", () => {
  it("archivada con sus líneas, la de dólares también queda archivada, y la tarjeta es la última", async () => {
    const m = await abrir();
    expect((await post(m.browser, "/api/cuentas/archivar", { ids: [VISA, VUSD], archivada: true })).status).toBe(200);
    expect([m.fila(VISA).is_archived, m.fila(VUSD).is_archived]).toEqual([true, true]);
    expect(m.llamadas.map((l) => l.args.p_sync_id)).toEqual([VUSD, VISA]);
    // Archivada la tarjeta, cada divisa sale suelta en Archivadas, como en la app.
    expect((await m.cuentas()).cuentas.filter((c) => c.archivada).map((c) => c.nombre)).toEqual(["Antigua", "Vieja", "Visa", "Visa · USD"]);
  });
  it("«Visa» → «Visa Oro»: la línea pasa a «Visa Oro · USD»; una con nombre propio se queda", async () => {
    const m = await abrir({ mas: (sb, ana) => sb.seed("accounts", ana, [cuenta(A(21), "Compras en euros", { type: TARJETA, currency_code: "EUR", parent_account_id: VISA })]) });
    expect((await post(m.browser, "/api/cuentas/guardar", { id: VISA, nombre: "Visa Oro" })).status).toBe(200);
    expect([VISA, VUSD, A(21)].map((x) => m.fila(x).name)).toEqual(["Visa Oro", "Visa Oro · USD", "Compras en euros"]);
  });
});

describe("el formulario (CTA-29, CTA-44)", () => {
  it("lee y guarda el número de la cuenta y sus reglas; vacío, lo quita", async () => {
    const m = await abrir();
    expect(await m.editable(VISA)).toMatchObject({ numero: "4111 1111 1111 1256", reglas: [] });
    await post(m.browser, "/api/cuentas/guardar", { id: SUELDO, numero: "  191-2233445 " });
    expect(m.fila(SUELDO).account_number).toBe("191-2233445");
    await post(m.browser, "/api/cuentas/guardar", { id: SUELDO, numero: "" });
    expect(m.fila(SUELDO).account_number).toBeNull();
  });
  it("tarjeta sin corte y aviso 5 días antes: se guarda el mismo día del pago, como en la app", async () => {
    const m = await abrir();
    await post(m.browser, "/api/cuentas/guardar", { id: VISA, tarjeta: { corte: null, aviso: true, dias_antes: 5 } });
    expect(m.fila(VISA)).toMatchObject({ credit_card_statement_day: null, credit_card_payment_reminder: true, credit_card_reminder_days_before: 0 });
  });
});

describe("desarchivar varias y deshacerlo (CTA-37)", () => {
  it("dos a la vez, y de vuelta al archivo", async () => {
    const m = await abrir({ mas: (sb, ana) => { for (const x of ["Efectivo", "Ahorros"]) (sb as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables.get("accounts")!.find((c) => c.name === x)!.deleted = true; void ana; } });
    const ids = [VIEJA, OTRA];
    expect((await post(m.browser, "/api/cuentas/archivar", { ids, archivada: false })).status).toBe(200);
    expect(ids.map((x) => m.fila(x).is_archived)).toEqual([false, false]);
    await post(m.browser, "/api/cuentas/archivar", { ids, archivada: true });
    expect(ids.map((x) => m.fila(x).is_archived)).toEqual([true, true]);
  });
});

describe("entradas y salidas, y el período anterior (CTA-38)", () => {
  it("por día en el mes: sin transferencias, saldo inicial ni lo de mañana; una devolución resta; y contra el 1 al 15 de diciembre", async () => {
    const m = await abrir();
    const d = await m.leer<DetalleDeCuenta>(`/api/cuentas/detalle?id=${SUELDO}&periodo=mes`);
    const { flujo, antes, gastado } = d.miembros[0]!;
    expect(flujo!.agrupacion).toBe("dia");
    expect(flujo!.tramos).toHaveLength(15);
    expect(flujo!.tramos.filter((t) => t.ingresos || t.gastos)).toEqual([
      { desde: "2027-01-02", hasta: "2027-01-02", ingresos: 3000, gastos: 0 }, { desde: "2027-01-03", hasta: "2027-01-03", ingresos: 0, gastos: 150 }, { desde: "2027-01-04", hasta: "2027-01-04", ingresos: 0, gastos: -20 },
    ]);
    expect([flujo!.neto, gastado]).toEqual([2870, 130]);
    // El gasto del 20 de diciembre no entra: hoy es 15.
    expect(antes).toEqual({ neto: 1800, gastado: 200 });
  });
  it("con «Todo el tiempo», por mes desde el primer registro y sin comparar; sin movimientos, no hay gráfica", async () => {
    const m = await abrir();
    const todo = (await m.leer<DetalleDeCuenta>(`/api/cuentas/detalle?id=${SUELDO}&periodo=todo`)).miembros[0]!;
    expect([todo.flujo!.agrupacion, todo.flujo!.tramos.map((t) => t.desde), todo.antes]).toEqual(["mes", ["2026-12-02", "2027-01-01"], null]);
    expect((await m.leer<DetalleDeCuenta>(`/api/cuentas/detalle?id=${VISA}&periodo=pasado`)).miembros[0]!.flujo).toBeNull();
  });
  it("en «Solo gastos» no viaja ningún ingreso", async () => {
    const m = await abrir({ prefs: { expensesOnlyMode: "true" } });
    const { flujo } = (await m.leer<DetalleDeCuenta>(`/api/cuentas/detalle?id=${SUELDO}&periodo=mes`)).miembros[0]!;
    expect(flujo!.tramos.every((t) => t.ingresos === 0)).toBe(true);
    expect(flujo!.neto).toBe(-130);
  });
});

describe("el diseño de la tarjeta (CTA-35)", () => {
  const guardado = JSON.stringify({ [VISA.toUpperCase()]: { t: "aurora", ch: true, d: "1256" } });
  it("el de la app llega a la lista y al detalle; el de otra cuenta se conserva al cambiar uno", async () => {
    const m = await abrir({ prefs: { accountCardDesigns: guardado } });
    const esperado = { plantilla: "aurora", color: null, patron: null, icono: null, chip: true, ultimos4: "1256" };
    expect((await m.cuentas()).cuentas.find((c) => c.id === VISA)!.diseno).toEqual(esperado);
    expect((await m.leer<DetalleDeCuenta>(`/api/cuentas/detalle?id=${VISA}`)).cuenta!.diseno).toEqual(esperado);
    await post(m.browser, "/api/cuentas/diseno", { id: SUELDO, diseno: { plantilla: "gold", color: "#0ea5e9", patron: "dots", icono: "airplane", chip: false, ultimos4: null } });
    expect(JSON.parse(m.pref("accountCardDesigns") as string)).toEqual({ [VISA.toUpperCase()]: { t: "aurora", ch: true, d: "1256" }, [SUELDO.toUpperCase()]: { t: "gold", ch: false, c: "#0EA5E9", p: "dots", i: "airplane" } });
    // El original no se escribe: la cuenta vuelve a seguir a su color.
    await post(m.browser, "/api/cuentas/diseno", { id: SUELDO, diseno: { plantilla: "account", color: null, patron: null, icono: null, chip: true, ultimos4: null } });
    expect(JSON.parse(m.pref("accountCardDesigns") as string)).toEqual(JSON.parse(guardado));
  });
  it("el número entero de una tarjeta nunca se manda a la nube", async () => {
    const m = await abrir();
    for (const ultimos4 of ["4111111111111256", "12a4", "125"]) expect((await post(m.browser, "/api/cuentas/diseno", { id: VISA, diseno: { plantilla: "aurora", chip: true, ultimos4 } })).status).toBe(400);
    expect(m.llamadas).toEqual([]);
  });
});

describe("sin web9_24 aplicada", () => {
  it("se lee todo; ordenar, elegir y diseñar dicen «escritura apagada»; lo demás sigue", async () => {
    const m = await abrir({ sin9_23: true, prefs: { accountsSortOrderNames: "Sueldo|Efectivo|Ahorros" } });
    expect(nombres(await m.cuentas())[0]).toBe("Sueldo");
    for (const [ruta, c] of [["orden", { orden: [SUELDO] }], ["dinero", { id: AHORROS, suma: false }], ["diseno", { id: VISA, diseno: null }]] as const) {
      expect(await cuerpo(await post(m.browser, `/api/cuentas/${ruta}`, c))).toMatchObject([409, { error: "escritura_apagada" }]);
    }
    expect((await post(m.browser, "/api/cuentas/linea", { tarjeta: VISA, divisa: "EUR" })).status).toBe(201);
  });
  it("sus tres funciones están en la lista cerrada de salida", () => {
    for (const fn of WEB_RPCS_TARJETAS) expect(WEB_RPCS_TODAS).toContain(fn);
  });
});
