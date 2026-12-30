/** EST-59, EST-60, EST-65 y EST-66 · crear el plan, cambiar sus líneas, lo no considerado, los meses y reiniciar. */
import { describe, expect, it } from "vitest";
import { conConsiderado, escrituraDelLimite } from "../../src/worker/escrituraFlujo";
import { seRepite } from "../../src/worker/lecturas/flujoPlan";
import type { FlujoDeCaja, MesDelFlujo, PartidaDeOtros } from "../../src/worker/lecturas/flujo";
import type { LineaPropuesta, Propuesta } from "../../src/worker/lecturas/flujoPlanTipos";
import { agruparPropuesta, montoEscrito, resumenDelPlan, sumaDePagos } from "../../src/client/app/flujo/plan";
import { abrir, CAT, CUENTA, filas, LINEA, PAGO, sinPlan, SUB, type Fila, type Filas, type Nube } from "./nube";

const RUTA = "/api/flujo-de-caja";
const leer = async (n: Nube) => (await n.pedir(RUTA))[1] as FlujoDeCaja;
const deMes = (d: FlujoDeCaja, mes: string) => d.meses.find((m) => m.mes === `${mes}-01`)!;
const linea = (m: MesDelFlujo, id: string) => [...m.ingresos, ...m.gastos].flatMap((f) => f.lineas ?? []).find((l) => l.id === `l:${id}`)!;
const planes = async (n: Nube, id: string, ...meses: string[]) => {
  const d = await leer(n);
  return meses.map((m) => linea(deMes(d, m), id).plan);
};

/** Los movimientos de `FlujoCrearPlanArmadoTests.elArmado_…`: seis meses cerrados, vistos desde diciembre de 2026. */
function armado(mas: Fila[] = []): Filas {
  const c = (sync_id: string, name: string, orden: number, is_income = false) => ({ sync_id, name, is_income, is_visible: true, sort_order: orden, is_system: false });
  const s = (sync_id: string, name: string, orden: number) => ({ sync_id, name, category_ref: "comida", is_visible: true, sort_order: orden, is_system: false, is_default_seed: false });
  const tx: Fila[] = [];
  const poner = (mes: number, importe: number, category_ref: string, subcategory_ref: string | null = null) =>
    tx.push({ sync_id: `t${tx.length}`, date: `2026-${String(mes).padStart(2, "0")}-10T17:00:00Z`, amount: importe, currency_code: "PEN", category_ref, subcategory_ref, account_ref: CUENTA, amount_in_preferred_currency: importe, preferred_currency_code: "PEN" });
  for (let mes = 6; mes <= 11; mes++) {
    poner(mes, 4000, "sueldo");
    poner(mes, -300, "comida", "super");
    poner(mes, -50, "comida");
    poner(mes, -80, "gym");
    if (mes >= 8) poner(mes, -100, "comida", "resto");
  }
  return { ...sinPlan(), categories: [c("sueldo", "Sueldo", 1, true), c("comida", "Comida", 2), c("gym", "Gym", 3)], subcategories: [s("super", "Supermercado", 1), s("resto", "Restaurantes", 2)], scheduled_payments: [], tx_items: [...tx, ...mas] };
}

describe("EST-59 · crear el plan", () => {
  const proponer = async (rows: Filas) => (await (await abrir(rows)).pedir(`${RUTA}/propuesta`))[1] as Propuesta;

  it("propone lo mismo que el iPhone: subcategorías, y la categoría solo si no las tiene", async () => {
    const p = await proponer(armado());
    expect(p).toMatchObject({ disponible: true, hay_plan: false, divisa: "PEN", cuentas: 1, ingreso_en: "Sueldo" });
    expect(p.lineas.map((l) => [l.nombre, l.monto, l.meses, l.elegida, l.se_repite])).toEqual([
      ["Sueldo", 4000, 5, true, true],
      ["Supermercado", 300, 5, true, true],
      ["Restaurantes", 100, 4, true, false],
      ["Gym", 80, 5, true, true],
    ]);
    // Lo que tienes hoy en tus cuentas, la misma cifra del plan.
    expect(p.saldo_hoy).toBe(6 * (4000 - 300 - 50 - 80) - 4 * 100);
  });
  it("cada forma de calcular, con meses completos y las devoluciones restando", async () => {
    // Los de `laSemilla_cuentaMesesCompletosConSigno_ySigueElMetodo`, un mes después.
    const rows = armado();
    const con = (mes: string, amount: number, n: number) => ({ ...rows.tx_items![0]!, sync_id: `x${n}`, date: `${mes}-10T17:00:00Z`, amount, amount_in_preferred_currency: amount, category_ref: "comida", subcategory_ref: "super" });
    rows.tx_items = [con("2026-11", -400, 1), con("2026-10", -200, 2), con("2026-10", 50, 3), con("2026-09", -300, 4), con("2026-06", -600, 5), con("2026-12", -999, 6)];
    const { opciones } = (await proponer(rows)).lineas.find((l) => l.nombre === "Supermercado")!;
    expect(opciones).toEqual({ average6m: 362.5, average3m: 283.33, lastMonth: 400 });
  });
  it("un pago planificado se propone si nada de lo suyo salió ya de los registros", async () => {
    const p = await proponer({ ...armado(), scheduled_payments: filas().scheduled_payments!.map((x) => ({ ...x, subcategory_ref: null })) });
    expect(p.lineas.filter((l) => l.clave.startsWith("p:")).map((l) => [l.nombre, l.metodo, l.elegida])).toEqual([["Netflix", "scheduled", true], ["iCloud+", "scheduled", true], ["Spotify", "scheduled", true]]);
    const cubierto = await proponer({ ...armado(), scheduled_payments: [{ ...filas().scheduled_payments![0]!, subcategory_ref: "super" }] });
    expect(cubierto.lineas.some((l) => l.clave.startsWith("p:"))).toBe(false);
  });
  it("lo elegido queda como lo guarda la app, y la página ya enseña el flujo", async () => {
    const n = await abrir(armado());
    const [estado] = await n.pedir(`${RUTA}/crear`, { lineas: [{ clave: "c:sueldo", metodo: "average6m" }, { clave: "s:super", metodo: "manual", monto: 350 }, { clave: "c:gym", metodo: "lastMonth" }] });
    expect(estado).toBe(201);
    const [plan] = n.vivas("cashflow_plans");
    expect(plan).toMatchObject({ name: "", default_months_ahead: 6, default_months_back: 3, show_other_expenses: true, starting_balance: 21020 });
    expect(n.vivas("cashflow_lines").map((l) => [l.name, l.is_income, l.sort_order, l.estimation_method, l.manual_amount, l.category_ref, l.subcategory_ref, l.plan_ref === plan!.sync_id])).toEqual([
      ["Sueldo", true, 0, "average6m", null, "sueldo", null, true],
      ["Supermercado", false, 1, "manual", 350, "comida", "super", true],
      ["Gym", false, 2, "lastMonth", null, "gym", null, true],
    ]);
    const d = await leer(n);
    expect(d.hay_plan).toBe(true);
    expect(d.meses).toHaveLength(10);
    expect(deMes(d, "2027-01").falta_entrar).toBe(4000);
    // Con un plan ya hecho no se crea otro.
    expect(await n.pedir(`${RUTA}/crear`, { lineas: [{ clave: "c:gym", metodo: "average6m" }] })).toEqual([409, { error: "conflicto" }]);
  });
  it("sin ingresos en los registros se guarda lo que dijo que recibe, en su categoría", async () => {
    const rows = armado();
    rows.tx_items = rows.tx_items!.filter((t) => t.category_ref !== "sueldo");
    const n = await abrir(rows);
    await n.pedir(`${RUTA}/crear`, { lineas: [{ clave: "c:gym", metodo: "average6m" }], ingreso: 3000, nombre_ingreso: "Lo que recibes al mes" });
    expect(n.vivas("cashflow_lines").map((l) => [l.name, l.is_income, l.estimation_method, l.manual_amount, l.category_ref, l.sort_order])).toEqual([["Sueldo", true, "manual", 3000, "sueldo", 0], ["Gym", false, "average6m", null, "gym", 1]]);
  });
  it("lo que no estaba en la propuesta, o sin nada elegido, no se crea", async () => {
    const n = await abrir(armado());
    expect((await n.pedir(`${RUTA}/crear`, { lineas: [] }))[0]).toBe(400);
    expect((await n.pedir(`${RUTA}/crear`, { lineas: [{ clave: "s:otra", metodo: "average6m" }] }))[0]).toBe(409);
    expect((await n.pedir(`${RUTA}/crear`, { lineas: [{ clave: "s:super", metodo: "manual" }] }))[0]).toBe(400);
    expect(n.vivas("cashflow_plans")).toEqual([]);
  });
  it("se repite: cinco de seis meses a un 25 % de su media", () => {
    expect(seRepite([100, 110, 90, 100, 105, 0])).toBe(true);
    expect(seRepite([100, 110, 90, 100, 0, 0])).toBe(false);
    expect(seRepite([100, 100, 100, 100, 200, 100])).toBe(false);
  });
  it("el resumen: lo que queda, lo que falta, o que falta el ingreso", () => {
    expect(resumenDelPlan(4000, 480, false, null)).toEqual({ como: "queda", importe: 3520 });
    expect(resumenDelPlan(0, 480, true, 300)).toEqual({ como: "falta", importe: 180 });
    expect(resumenDelPlan(0, 480, true, null)).toEqual({ como: "sin_ingreso" });
  });
  it("lo que no se repite va junto, por categoría", async () => {
    const l = (clave: string, categoria: string | null, se_repite: boolean) => ({ clave, categoria: categoria && { id: categoria }, se_repite }) as unknown as LineaPropuesta;
    expect(agruparPropuesta([l("a", "x", false), l("b", "y", false), l("c", "x", true), l("d", null, false)]).map((g) => [g.id, g.lineas.length, g.se_repite])).toEqual([["x", 2, true], ["y", 1, false], ["sin", 1, false]]);
  });
});

describe("EST-60 · agregar una línea", () => {
  it("desde tus gastos, con la forma de calcular elegida", async () => {
    const n = await abrir();
    const [, o] = await n.pedir(`${RUTA}/opciones`);
    const ocio = o.categorias.find((c: Fila) => c.id === CAT.ocio);
    expect(ocio.subcategorias.map((s: Fila) => [s.nombre, s.en_plan, s.opciones])).toEqual([["Cine", false, { average6m: 90, average3m: 90, lastMonth: 90 }]]);
    expect(o.categorias.find((c: Fila) => c.id === CAT.hogar).subcategorias.every((s: Fila) => s.en_plan)).toBe(true);
    const [estado, { id }] = await n.pedir(`${RUTA}/linea/agregar`, { subcategoria: SUB.cine, metodo: "average3m", nombre: "  Salidas " });
    expect(estado).toBe(201);
    expect(n.vivas("cashflow_lines").at(-1)).toMatchObject({ sync_id: id, name: "Salidas", is_income: false, sort_order: 10, estimation_method: "average3m", category_ref: CAT.ocio, subcategory_ref: SUB.cine });
    expect(await planes(n, id, "2027-01")).toEqual([90]);
    expect((await n.pedir(`${RUTA}/linea/agregar`, { subcategoria: SUB.cine, metodo: "average6m" }))[0]).toBe(409);
  });
  it("una categoría con subcategorías pide elegir una", async () => {
    const n = await abrir();
    expect(await n.pedir(`${RUTA}/linea/agregar`, { categoria: CAT.ocio, metodo: "average6m" })).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
  });
  it("desde un pago planificado que no está en otra línea, y a mano", async () => {
    const rows = filas();
    rows.cashflow_lines = rows.cashflow_lines!.filter((l) => l.sync_id !== LINEA.suscripciones);
    const n = await abrir(rows);
    const [, { id }] = await n.pedir(`${RUTA}/linea/agregar`, { pago: PAGO.netflix });
    expect(n.vivas("cashflow_lines").at(-1)).toMatchObject({ name: "Netflix", estimation_method: "scheduled", scheduled_payment_ref: PAGO.netflix, subcategory_ref: SUB.video });
    expect(await planes(n, id, "2027-01")).toEqual([44.9]);
    expect((await n.pedir(`${RUTA}/linea/agregar`, { pago: PAGO.netflix }))[0]).toBe(409);
    expect((await n.pedir(`${RUTA}/linea/agregar`, { pago: PAGO.revista }))[0]).toBe(400);
    const [, viaje] = await n.pedir(`${RUTA}/linea/agregar`, { ingreso: false, nombre: "Viaje", monto: 250 });
    expect(await planes(n, viaje.id, "2027-01", "2027-06")).toEqual([250, 250]);
  });
});

describe("EST-60 · cambiar cómo se calcula", () => {
  /** Supermercado con un límite fijo de S/ 600. */
  const con600 = (mas: Fila = {}) => {
    const rows = filas();
    Object.assign(rows.cashflow_lines!.find((l) => l.sync_id === LINEA.super)!, { estimation_method: "manual", manual_amount: 600, ...mas });
    return rows;
  };
  const cambiar = (n: Nube, l: string, mes: string, cuerpo: object) => n.pedir(`${RUTA}/linea/calculo`, { linea: l, mes, ...cuerpo });

  it("el ejemplo del ticket: subir el límite de Supermercado de S/ 600 a 700 desde enero", async () => {
    const n = await abrir(con600());
    expect((await cambiar(n, LINEA.super, "2027-01", { metodo: "manual", monto: 700, alcance: "desde" }))[0]).toBe(200);
    expect(await planes(n, LINEA.super, "2026-11", "2026-12", "2027-01", "2027-06")).toEqual([600, 600, 700, 700]);
    expect(n.vivas("cashflow_lines").find((l) => l.sync_id === LINEA.super)).toMatchObject({ estimation_method: "manual", manual_amount: 600, amount_changes_raw: "2027-01=700" });
  });
  it("solo un mes; y otra vez el mismo mes sustituye al de antes", async () => {
    const n = await abrir(con600());
    await cambiar(n, LINEA.super, "2027-02", { metodo: "manual", monto: 0, alcance: "mes" });
    expect(await planes(n, LINEA.super, "2027-01", "2027-02", "2027-03")).toEqual([600, 0, 600]);
    await cambiar(n, LINEA.super, "2027-02", { metodo: "manual", monto: 900, alcance: "mes" });
    expect(await planes(n, LINEA.super, "2027-02")).toEqual([900]);
    expect(n.vivas("cashflow_overrides").filter((o) => o.line_ref === LINEA.super)).toHaveLength(1);
    // Guardar lo mismo no escribe nada.
    const antes = n.llamadas.length;
    expect((await cambiar(n, LINEA.super, "2027-02", { metodo: "manual", monto: 900, alcance: "mes" }))[1]).toMatchObject({ sin_cambios: true });
    expect(n.llamadas).toHaveLength(antes);
  });
  it("todos los meses quita lo escrito encima", async () => {
    const n = await abrir(con600({ amount_changes_raw: "2026-10=500,2027-03=800" }));
    await cambiar(n, LINEA.super, "2027-01", { metodo: "manual", monto: 650, alcance: "todos" });
    expect(await planes(n, LINEA.super, "2026-10", "2026-12", "2027-03")).toEqual([650, 650, 650]);
  });
  it("con tus registros: se retira el monto escrito y vuelve a moverse solo", async () => {
    const n = await abrir(con600({ amount_changes_raw: "2026-12=500" }));
    const [, c] = await n.pedir(`${RUTA}/calculo?linea=${LINEA.super}&mes=2027-01`);
    expect(c).toMatchObject({ metodo: "manual", monto: 500, fijo: null });
    await cambiar(n, LINEA.super, "2027-01", { metodo: "lastMonth" });
    const esperado = c.opciones.find((o: Fila) => o.metodo === "lastMonth").monto;
    expect(await planes(n, LINEA.super, "2027-01")).toEqual([esperado]);
    expect(n.vivas("cashflow_lines").find((l) => l.sync_id === LINEA.super)).toMatchObject({ estimation_method: "lastMonth", manual_amount: null, amount_changes_raw: null });
  });
  it("lo que dice la hoja es lo que ya enseña el plan", async () => {
    const n = await abrir();
    const [, c] = await n.pedir(`${RUTA}/calculo?linea=${LINEA.restaurantes}&mes=2026-12`);
    const [plan] = await planes(n, LINEA.restaurantes, "2026-12");
    expect(c).toMatchObject({ metodo: "average6m", monto: plan });
    expect(c.opciones.find((o: Fila) => o.metodo === "average6m")).toMatchObject({ monto: plan, aislados: ["2026-10-01"] });
    // Un mes con el monto escrito a mano se abre como monto fijo.
    expect((await n.pedir(`${RUTA}/calculo?linea=${LINEA.restaurantes}&mes=2027-02`))[1]).toMatchObject({ metodo: "manual", monto: 400 });
    // Una línea con una forma que ya no se ofrece la conserva a la vista.
    const rows = filas();
    rows.cashflow_lines!.find((l) => l.sync_id === LINEA.luz)!.estimation_method = "trend";
    expect((await (await abrir(rows)).pedir(`${RUTA}/calculo?linea=${LINEA.luz}&mes=2026-12`))[1].opciones.map((o: Fila) => o.metodo)).toEqual(["trend", "average6m", "average3m", "lastMonth"]);
  });
  it("en otra moneda vale para todos los meses y se convierte con cada uno", async () => {
    const n = await abrir(con600({ amount_changes_raw: "2026-10=500" }));
    await cambiar(n, LINEA.super, "2027-01", { metodo: "manual", monto: 100, moneda: "USD" });
    const [, c] = await n.pedir(`${RUTA}/calculo?linea=${LINEA.super}&mes=2027-01`);
    expect(c.fijo).toEqual({ importe: 100, divisa: "USD" });
    const [ene] = await planes(n, LINEA.super, "2027-01");
    expect(ene).toBeCloseTo(100 * c.tasas.USD.factor, 2);
    const fila = n.vivas("cashflow_lines").find((l) => l.sync_id === LINEA.super)!;
    expect(fila).toMatchObject({ limit_currency_code: "USD", limit_foreign_amount: 100, amount_changes_raw: null });
    expect(fila.manual_amount).toBeCloseTo(ene!, 2);
  });
  it("con pagos planificados: suma los elegidos y el extra, y la otra línea los suelta", async () => {
    const n = await abrir(con600());
    const antes = (await planes(n, LINEA.suscripciones, "2026-12"))[0]!;
    await cambiar(n, LINEA.super, "2026-12", { metodo: "scheduled", pagos: [PAGO.netflix], extra: 10 });
    expect(await planes(n, LINEA.super, "2026-12", "2027-01")).toEqual([54.9, 54.9]);
    expect((await planes(n, LINEA.suscripciones, "2026-12"))[0]).toBeCloseTo(antes - 44.9, 2);
    const [una, otra] = [LINEA.super, LINEA.suscripciones].map((x) => n.vivas("cashflow_lines").find((l) => l.sync_id === x)!);
    expect(una).toMatchObject({ estimation_method: "scheduled", scheduled_payment_ids_raw: PAGO.netflix.toUpperCase(), scheduled_payment_ref: PAGO.netflix, limit_extra_amount: 10, manual_amount: 54.9 });
    expect(otra!.scheduled_payment_ids_raw).not.toContain(PAGO.netflix.toUpperCase());
    expect(otra!.scheduled_payment_ref).toBe(PAGO.spotify);
  });
  it("una línea que se queda sin pagos pasa a monto fijo con lo que tenía", async () => {
    const rows = con600();
    Object.assign(rows.cashflow_lines!.find((l) => l.sync_id === LINEA.suscripciones)!, { scheduled_payment_ids_raw: PAGO.netflix.toUpperCase(), limit_extra_amount: null });
    const n = await abrir(rows);
    await cambiar(n, LINEA.super, "2026-12", { metodo: "scheduled", pagos: [PAGO.netflix], extra: null });
    expect(n.vivas("cashflow_lines").find((l) => l.sync_id === LINEA.suscripciones)).toMatchObject({ estimation_method: "manual", manual_amount: 44.9, scheduled_payment_ids_raw: null });
  });
  it("lo que no vale se dice y no se escribe", async () => {
    const n = await abrir(con600());
    const estado = async (cuerpo: object, l: string = LINEA.super) => (await cambiar(n, l, "2027-01", cuerpo))[0];
    expect(await estado({ metodo: "manual", monto: -5, alcance: "desde" })).toBe(400);
    expect(await estado({ metodo: "manual", monto: 5 })).toBe(400);
    expect(await estado({ metodo: "manual", monto: 5, moneda: "ZZZ" })).toBe(400);
    expect(await estado({ metodo: "scheduled", pagos: [], extra: null })).toBe(400);
    expect(await estado({ metodo: "scheduled", pagos: [CUENTA] })).toBe(400);
    expect(await estado({ metodo: "trend" })).toBe(400);
    expect(await estado({ metodo: "average6m" }, CUENTA)).toBe(404);
    expect(n.llamadas).toEqual([]);
  });
  it("cada alcance escribe lo que la app (`FlujoCambiarLimiteLogicaTests`)", () => {
    const previos = [{ mes: "2026-09", monto: 700 }, { mes: "2027-01", monto: 1200 }];
    expect(escrituraDelLimite("mes", "2026-11", 0, previos)).toEqual({ ajuste: "2026-11", retirar: "mes", cambios: previos, fijo: null });
    expect(escrituraDelLimite("desde", "2026-11", 1000, previos)).toEqual({ ajuste: null, retirar: "mes", cambios: [{ mes: "2026-09", monto: 700 }, { mes: "2026-11", monto: 1000 }], fijo: null });
    expect(escrituraDelLimite("todos", "2026-11", 1000, previos)).toEqual({ ajuste: null, retirar: "todos", cambios: [], fijo: 1000 });
    expect(escrituraDelLimite("todos", "2026-11", 50, [{ mes: "2026-12", monto: 9 }], true, "2026-08")).toEqual({ ajuste: null, retirar: "todos", cambios: [{ mes: "2026-08", monto: 50 }], fijo: null });
  });
  it("lo que se escribe a mano: cero vale, vacío no", () => {
    expect(["", "0", "1,234.5", "1.234,5", "-5", "abc", "0.125"].map(montoEscrito)).toEqual([null, 0, 1234.5, 1234.5, null, null, null]);
    expect(sumaDePagos([{ id: "a", convertido: 44.9 }, { id: "b", convertido: 20.9 }] as never, ["b", "x"], 10)).toBe(30.9);
  });
});

describe("EST-60 · eliminar una línea", () => {
  it("deja el plan sin ella, y lo suyo pasa a no considerado", async () => {
    const n = await abrir();
    expect((await n.pedir(`${RUTA}/linea/borrar`, { linea: LINEA.alquiler }))[0]).toBe(200);
    const dic = deMes(await leer(n), "2026-12");
    expect(linea(dic, LINEA.alquiler)).toBeUndefined();
    expect(dic.otros_gastos!.partidas.find((p) => p.ref === SUB.alquiler)).toMatchObject({ tipo: "subcategoria", nombre: "Alquiler", categoria: "Hogar", real: 1500 });
    expect((await n.pedir(`${RUTA}/linea/borrar`, { linea: LINEA.alquiler }))[0]).toBe(404);
  });
});

describe("EST-65 · lo no considerado", () => {
  const otros = async (n: Nube, mes: string) => deMes(await leer(n), mes).otros_gastos!;
  const cine = (ps: readonly PartidaDeOtros[]) => ps.find((p) => p.ref === SUB.cine)!;

  it("se abre en sus subcategorías, que suman la fila", async () => {
    const o = await otros(await abrir(), "2026-12");
    expect(cine(o.partidas)).toMatchObject({ nombre: "Cine", categoria: "Ocio", real: 90, fijos: [] });
    const suma = o.partidas.reduce((a, p) => a + p.real + p.programado + p.proyectado, 0) + o.variable;
    expect(suma).toBeCloseTo(o.real + o.falta, 1);
  });
  it("un gasto fijo se deja de contar a futuro y se vuelve a contar", async () => {
    const n = await abrir();
    const antes = await otros(n, "2027-01");
    expect(antes.falta).toBe(90);
    const [fijo] = cine(antes.partidas).fijos;
    expect(fijo).toMatchObject({ clave: `out|s:${SUB.cine.toUpperCase()}`, monto: 90, dia: 7, vistos: 6, de: 6, considerado: true });
    expect((await n.pedir(`${RUTA}/considerar`, { clave: fijo!.clave, si: false }))[0]).toBe(200);
    expect(n.pref()).toBe(JSON.stringify([fijo!.clave]));
    const sin = await otros(n, "2027-01");
    expect(sin.falta).toBe(0);
    // Sigue en la hoja, con su interruptor apagado.
    expect(cine(sin.partidas).fijos[0]!.considerado).toBe(false);
    expect((await otros(n, "2026-12")).real).toBe(antes.real + (await otros(await abrir(), "2026-12")).real);
    await n.pedir(`${RUTA}/considerar`, { clave: fijo!.clave, si: true });
    expect(n.pref()).toBe("");
    expect((await otros(n, "2027-01")).falta).toBe(90);
  });
  it("encender un grupo enciende también sus comercios (`FlujoFijosAFuturo.considerar`)", () => {
    expect(conConsiderado(new Set(["out|n|gym", "out|n", "in|n"]), "out|n", true)).toEqual(["in|n"]);
    expect(conConsiderado(new Set(["out|n"]), "out|n|gym", true)).toEqual([]);
    expect(conConsiderado(new Set(["out|n"]), "in|n", false)).toEqual(["in|n", "out|n"]);
  });
  it("con «+» pasa al plan con su promedio", async () => {
    const n = await abrir();
    await n.pedir(`${RUTA}/linea/agregar`, { subcategoria: SUB.cine, metodo: "average6m" });
    const ene = deMes(await leer(n), "2027-01");
    expect(ene.gastos.find((f) => f.nombre === "Ocio")!.lineas!.map((l) => [l.nombre, l.plan])).toEqual([["Cine", 90]]);
    expect(ene.otros_gastos!.partidas).toEqual([]);
  });
});

describe("EST-66 · cuántos meses ver y reiniciar", () => {
  it("cambia los meses del plan y nada más", async () => {
    const n = await abrir();
    expect((await n.pedir(`${RUTA}/meses`, { adelante: 12, atras: 1 }))[0]).toBe(200);
    const d = await leer(n);
    expect(d.horizonte).toEqual({ adelante: 12, atras: 1 });
    expect([d.meses[0]!.mes, d.meses.at(-1)!.mes]).toEqual(["2026-11-01", "2027-12-01"]);
    expect(Object.keys(n.llamadas[0]!.args.p_plan as object).sort()).toEqual(["default_months_ahead", "default_months_back"]);
    for (const mal of [{ adelante: 0, atras: 0 }, { adelante: 25, atras: 0 }, { adelante: 1, atras: 13 }, { adelante: 1.5, atras: 0 }]) expect((await n.pedir(`${RUTA}/meses`, mal))[0]).toBe(400);
  });
  it("reiniciar deja la propuesta para empezar de nuevo", async () => {
    const n = await abrir();
    await n.pedir(`${RUTA}/considerar`, { clave: "out|n", si: false });
    expect((await n.pedir(`${RUTA}/reiniciar`, {}))[0]).toBe(200);
    expect((await leer(n)).hay_plan).toBe(false);
    expect(n.pref()).toBe("");
    expect((await n.pedir(`${RUTA}/propuesta`))[1].lineas.length).toBeGreaterThan(0);
    expect((await n.pedir(`${RUTA}/reiniciar`, {}))[0]).toBe(404);
  });
});

describe("sin web9_19 aplicada", () => {
  it("todo se sigue leyendo y guardar dice que aún no se puede", async () => {
    const n = await abrir(filas(), { sin9_19: true });
    expect((await leer(n)).hay_plan).toBe(true);
    expect(await n.pedir(`${RUTA}/meses`, { adelante: 12, atras: 1 })).toEqual([409, { error: "escritura_apagada" }]);
    expect(await n.pedir(`${RUTA}/linea/borrar`, { linea: LINEA.luz })).toEqual([409, { error: "escritura_apagada" }]);
    const nuevo = await abrir(sinPlan(), { sin9_19: true });
    const [, p] = await nuevo.pedir(`${RUTA}/propuesta`);
    expect((await nuevo.pedir(`${RUTA}/crear`, { lineas: [{ clave: p.lineas[0].clave, metodo: p.lineas[0].metodo }] }))[1]).toEqual({ error: "escritura_apagada" });
  });
});
