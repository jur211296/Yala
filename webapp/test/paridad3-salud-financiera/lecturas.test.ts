/** Los ejemplos del ticket de salud financiera (YAL-893), por las rutas de verdad y contra la nube falsa. */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Panel } from "../../src/client/app/api";
import type { SaludFinanciera } from "../../src/worker/lecturas/saludFinanciera";
import type { Mejoras } from "../../src/worker/lecturas/saludMejorasTipos";
import { cta, id, leer, montar, mov, pago, presupuesto, saldoInicial } from "../paridad3-estadisticas-resumen/nube";

const SALUD = "/api/salud-financiera";
const MEJORAS = `${SALUD}/mejoras`;
afterEach(() => vi.useRealTimers());
const sub = (s: string, c = "Comida") => ({ subcategory_ref: id(s), category_ref: id(c) });
/** Comida se pasa de 500 en 3 de los últimos 4 meses, y este mes va por 700. */
const COMIDA = { ...presupuesto("Comida", 500, "Cenas"), subcategory_ids: [], natures: [], created_at: "2026-06-01T12:00:00Z" };
const cena = (dia: string, n: number, s = "Cenas") => mov(s, dia, -n, sub(s));
const PASADA = [cena("2026-08-10", 640), cena("2026-09-10", 520), cena("2026-10-10", 310), cena("2026-11-10", 610), cena("2026-12-05", 450), cena("2026-12-06", 150, "Café"), mov("Wong", "2026-12-07", -100)];

describe("PANEL-28 · cómo subir la nota", () => {
  it("Comida se pasó en 3 de los últimos 4 períodos: propone 550", async () => {
    const w = await montar({ txs: PASADA, presupuestos: [COMIDA] });
    const { presupuesto: m, empezar, repetidos } = await leer<Mejoras>(w, MEJORAS, { presupuesto: id("pres Comida") });
    expect(m).toMatchObject({ nombre: "Comida", divisa: "PEN", desde: "2026-12-01", hasta: "2026-12-31", propuesta: { veces: 3, periodos: 4, promedio: 520, limite: 550 } });
    // Dónde recortar: por subcategoría y, sin ella, por su categoría.
    expect(m!.recortes).toEqual([{ nombre: "Cenas", importe: 450, id: id("Cenas") }, { nombre: "Café", importe: 150, id: id("Café") }, { nombre: "Comida", importe: 100, id: id("Comida") }]);
    expect([empezar, repetidos]).toEqual([null, []]);
  });
  it("creado hace dos meses no hay base para proponer un límite, pero sí dónde recortar", async () => {
    const w = await montar({ txs: PASADA, presupuestos: [{ ...COMIDA, created_at: "2026-10-15T12:00:00Z" }] });
    const { presupuesto: m } = await leer<Mejoras>(w, MEJORAS, { presupuesto: id("pres Comida") });
    expect([m!.propuesta, m!.recortes.length]).toEqual([null, 3]);
  });
  it("sin presupuestos, por qué categoría empezar: la que más pesa en los 3 meses completos, con las devoluciones restadas y sin lo que no tiene cuenta", async () => {
    const taxi = (dia: string, n: number, over = {}) => mov("Beat", dia, n, { ...sub("Taxi", "Transporte"), ...over });
    const w = await montar({ txs: [cena("2026-09-10", 300), cena("2026-10-10", 300), cena("2026-11-10", 360), taxi("2026-10-02", -1000), taxi("2026-10-03", 400), taxi("2026-11-03", -900, { account_ref: null }), taxi("2026-12-03", -5000)] });
    expect((await leer<Mejoras>(w, MEJORAS, { empezar: "1" })).empezar).toEqual({ nombre: "Comida", al_mes: 320, divisa: "PEN" });
  });
  it("sin pagos, los cobros que se repiten", async () => {
    const w = await montar({ txs: ["2026-10-05", "2026-11-05", "2026-12-05"].map((d) => mov("Netflix", d, -45)) });
    expect((await leer<Mejoras>(w, MEJORAS, { repetidos: "1" })).repetidos).toEqual(["Netflix"]);
  });
  it("solo calcula lo que se pide; uno de otra persona no sale y uno mal escrito es un 400", async () => {
    const w = await montar({ txs: PASADA, presupuestos: [COMIDA] });
    expect(await leer(w, MEJORAS)).toEqual({ presupuesto: null, empezar: null, repetidos: [] });
    expect((await leer<Mejoras>(w, MEJORAS, { presupuesto: id("de otra") })).presupuesto).toBeNull();
    await leer(w, MEJORAS, { presupuesto: "comida" }, 400);
  });
  it("lo que falta pagar, por fecha y con su id; el sueldo que llega, y la cuenta en negativo", async () => {
    const w = await montar({
      hoy: "2026-12-15",
      txs: [saldoInicial("2026-10-01", 1000), mov("Uber", "2026-12-02", -40, { account_ref: id("Ahorros") })],
      pagos: [pago("Gimnasio", 180, "2026-12-20"), pago("Internet", 129, "2026-12-12"), pago("Sueldo", 3000, "2026-12-30", { transaction_type: "income" }), pago("Quincena", 900, "2026-12-14", { transaction_type: "income" })],
    });
    const { compromisos: c } = (await leer<SaludFinanciera>(w, SALUD, { periodo: "mes" })).hoja;
    expect(c.pagos.map((p) => [p.id, p.nombre, p.dia, p.importe])).toEqual([[id("pago Internet"), "Internet", "2026-12-12", 129], [id("pago Gimnasio"), "Gimnasio", "2026-12-20", 180]]);
    expect(c.vencidos.map((p) => p.nombre)).toEqual(["Internet"]);
    expect(c.ingresos.map((p) => p.nombre)).toEqual(["Sueldo"]);
    expect(c.en_negativo).toEqual([{ id: id("Ahorros"), nombre: "Ahorros" }]);
    expect(c.despues).toBeNull();
  });
  it("sin nada pendiente este mes, el primer pago de los siguientes; en «Solo gastos» no se habla del negativo", async () => {
    const w = await montar({ txs: [mov("Uber", "2026-12-02", -40)], pagos: [pago("Seguro", 300, "2027-02-10"), pago("Luz", 90, "2027-01-08")], prefs: { expensesOnlyMode: "true" } });
    const { compromisos: c } = (await leer<SaludFinanciera>(w, SALUD, { periodo: "mes" })).hoja;
    expect([c.pagos, c.despues, c.en_negativo]).toEqual([[], { nombre: "Luz", dia: "2027-01-08" }, []]);
  });
});

describe("PANEL-34 · registros sin cuenta", () => {
  const BORRADA = { ...cta("Borrada"), deleted: true };
  const txs = [
    mov("Sueldo", "2026-12-01", 3000), mov("Cena", "2026-12-02", -100),
    mov("Wong", "2026-12-03", -230, { account_ref: null }), mov("Metro", "2026-12-04", -50, { account_ref: id("Borrada") }), mov("Freelance", "2026-12-04", 700, { account_ref: null }),
    // Ni el de un grupo ni el de una cuenta que aún no llegó.
    mov("Hotel", "2026-12-05", -60, { account_ref: null, split_expense_id: "e1" }), mov("Tarde", "2026-12-05", -7, { account_ref: id("No llegó") }),
  ].map((t) => ({ split_settlement_id: null, split_group_zone_id: null, ...t }));

  it("borras una cuenta con registros y el Panel lo dice; lo que entró y salió este mes no los cuenta, como en el iPhone", async () => {
    const p = await leer<Panel>(await montar({ txs, extra: { accounts: [BORRADA] } }), "/api/panel");
    expect(p.sin_cuenta).toBe(3);
    expect(p.mes).toMatchObject({ ingresos: 3000, gastos: 100 });
  });
  it("«Lo que te queda» de la nota tampoco", async () => {
    const w = await montar({ txs, extra: { accounts: [BORRADA] } });
    expect((await leer<SaludFinanciera>(w, SALUD, { periodo: "mes" })).hoja.te_queda).toEqual({ ingresos: 3000, gastos: 100 });
  });
  it("sin ninguno, sin aviso", async () => {
    expect((await leer<Panel>(await montar({ txs: txs.slice(0, 2) }), "/api/panel")).sin_cuenta).toBe(0);
  });
});
