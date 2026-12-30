/** Crear, editar, terminar y eliminar un préstamo del banco desde la web, y su fila en Planificados (PAGO-13, 14 y 68). Hoy es el 15 de enero de 2027 en Lima. */
import { describe, expect, it } from "vitest";
import {
  alGuardarPrestamo, conDiaDePago, datosDePrestamo, pagadasAGuardar, pagadasPorFecha, planDeTerminar,
} from "../../src/worker/lecturas/cuotasCalculo";
import { abrir, AHORROS, BCP, CAT, CUOTA_PAGADA, lima, PENDIENTE, PRESTAMO, SUB, VENTA, WISE, type Fila, type Nube } from "./nube";

const prestamo = async (n: Nube, id: string): Promise<Fila> => (await n.leer("/api/cuotas")).prestamos.find((p: Fila) => p.id === id);
const pago = (n: Nube, id: string) => n.fila("scheduled_payments", id);
const NUEVO = { nombre: "Crédito", monto: 10000, tea: 0.185, cuotas: 24, dia: 5, primera: "2027-02-05", pagadas: 0, cuota: null, cuenta: BCP, subcategoria: SUB.servicios };
const LAPTOP = { id: PRESTAMO.laptop, visto: "2027-01-10", nombre: "Laptop", monto: 5000, tea: 0.35, cuotas: 12, dia: 10, primera: "2026-11-10", pagadas: 2, cuota: 500, cuenta: BCP, subcategoria: SUB.servicios };

describe("las reglas del formulario (`PrestamoBancoLogic`)", () => {
  it("el día de pago se recorta en un mes corto", () => {
    expect([conDiaDePago(31, "2027-02-10"), conDiaDePago(31, "2027-04-01"), conDiaDePago(5, "2027-02-28")]).toEqual(["2027-02-28", "2027-04-30", "2027-02-05"]);
  });
  it("propone las que vencieron antes de hoy, como mucho n − 1, y no guarda ninguna si la primera no pasó", () => {
    expect(pagadasPorFecha("2026-11-10", 12, "2027-01-10")).toBe(2);
    expect(pagadasPorFecha("2026-11-10", 12, "2027-01-11")).toBe(3);
    expect(pagadasPorFecha("2026-01-10", 3, "2027-01-11")).toBe(2);
    expect(pagadasPorFecha("2027-02-01", 12, "2027-01-11")).toBe(0);
    expect(pagadasPorFecha("2026-01-10", 1, "2027-01-11")).toBe(0);
    expect([pagadasAGuardar(3, "2027-01-15", 12, "2027-01-15"), pagadasAGuardar(20, "2026-01-15", 12, "2027-01-15")]).toEqual([0, 11]);
  });
  it("sin cambiar el calendario se queda como estaba; si cambia, se reactiva salvo que esté en pausa", () => {
    const calendario = { pagadas: 4, cuotas: 5, primera: "2026-08-05" };
    const previo = { calendario, proxima: "2027-01-05", activo: false, pausado: false };
    expect(alGuardarPrestamo(calendario, previo)).toEqual({ proxima: "2027-01-05", activo: false });
    expect(alGuardarPrestamo({ ...calendario, cuotas: 8 }, previo)).toEqual({ proxima: "2026-12-05", activo: true });
    expect(alGuardarPrestamo({ ...calendario, cuotas: 8 }, { ...previo, pausado: true })).toEqual({ proxima: "2026-12-05", activo: false });
    expect(alGuardarPrestamo({ pagadas: 0, cuotas: 24, primera: "2027-01-31" }, null)).toEqual({ proxima: "2027-01-31", activo: true });
  });
  it("el ejemplo de la app (`PrestamoFilaLogicTests`): S/ 10,000 al 18.5 % en 24, con 8 pagadas, debe S/ 7,035.97", () => {
    expect(planDeTerminar(datosDePrestamo(10_000, 0.185, 24, "2027-01-15", 494.88)!, "2027-09-15")).toMatchObject({ capital: 7035.97, proxima: "2029-01-15" });
  });
  it("terminar paga el capital, ahorra el interés que falta y deja la fecha detrás de la última cuota", () => {
    const d = datosDePrestamo(5000, 0.35, 12, "2026-11-10", 500)!;
    expect(planDeTerminar(d, "2027-01-10")).toEqual({ capital: 4267.3, ahorro: 616.63, proxima: "2027-11-10" });
    expect(planDeTerminar(d, "2026-11-10")).toMatchObject({ capital: 5000, ahorro: 860.71 });
    expect(planDeTerminar(d, "2027-11-10")).toBeNull();
    expect(planDeTerminar(datosDePrestamo(9300, null, 24, "2026-05-20", 387.5)!, "2027-01-20")).toEqual({ capital: 6200, ahorro: 0, proxima: "2028-05-20" });
  });
});

describe("crear (PAGO-13)", () => {
  it("queda como lo guarda el iPhone: un gasto mensual con sus cuotas, su última fecha y el aviso tres días antes", async () => {
    const n = await abrir();
    const [estado, r] = await n.pedir("/api/prestamos/guardar", NUEVO);
    expect([estado, r.creado]).toEqual([201, true]);
    expect(pago(n, r.id)).toMatchObject({
      name: "Crédito", amount: 494.88, currency_code: "PEN", transaction_type: "expense", account_ref: BCP, subcategory_ref: SUB.servicios, is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1,
      is_active: true, payment_category: "recurring", day_of_month: 5, next_due_date: lima("2027-02-05"), end_date: lima("2029-01-05"), notify_on_due_date: false, notify_days_before: 3, is_variable_amount: false,
      loan_principal: 10000, loan_annual_rate: 0.185, loan_installment_count: 24, loan_first_due_date: lima("2027-02-05"),
    });
    expect(await prestamo(n, r.id)).toMatchObject({ debes: 10000, pagadas: 0, estado: "activo", proxima: { fecha: "2027-02-05", numero: 1 } });
    // Sin pedirlo, un préstamo no es un ingreso.
    expect(n.vivas("tx_items").filter((t) => t.amount === 10000)).toEqual([]);
  });

  it("empezado: las cuotas que llevas mueven la próxima, y la del banco es la que se paga", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/prestamos/guardar", { ...NUEVO, tea: 0, monto: 9300, dia: 20, primera: "2026-05-20", pagadas: 8, cuota: 400, cuotas: 24 });
    expect(pago(n, r.id)).toMatchObject({ amount: 400, loan_annual_rate: null, next_due_date: lima("2027-01-20") });
    expect(await prestamo(n, r.id)).toMatchObject({ debes: 6200, pagadas: 8, otros_cargos: 12.5 });
  });

  it("el desembolso entra como ingreso en su cuenta y su moneda, sin categoría ni enlace", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/prestamos/guardar", { ...NUEVO, cuenta: WISE, desembolso: { fecha: "2027-01-14", nota: "Desembolso · Crédito" } });
    expect(pago(n, r.id)).toMatchObject({ currency_code: "USD" });
    const [ingreso] = n.vivas("tx_items").filter((t) => t.note === "Desembolso · Crédito");
    expect(ingreso).toMatchObject({ amount: 10000, currency_code: "USD", account_ref: WISE, local_day: "2027-01-14", date: lima("2027-01-14"), amount_in_preferred_currency: 40000 });
    expect([ingreso!.scheduled_payment_ref ?? null, ingreso!.subcategory_ref ?? null]).toEqual([null, null]);
  });

  it("lo que no vale dice qué campo", async () => {
    const n = await abrir();
    const mal = async (x: Fila) => (await n.pedir("/api/prestamos/guardar", { ...NUEVO, ...x }))[1].campo;
    expect(await mal({ nombre: " " })).toBe("nombre");
    expect(await mal({ monto: 0 })).toBe("monto");
    expect(await mal({ tea: 10.5 })).toBe("tea");
    expect(await mal({ tea: null })).toBe("tea");
    expect(await mal({ cuotas: 361 })).toBe("cuotas");
    expect(await mal({ dia: 32 })).toBe("dia");
    expect(await mal({ primera: "2027-02-30" })).toBe("primera");
    expect(await mal({ pagadas: 24 })).toBe("pagadas");
    expect(await mal({ cuota: 0 })).toBe("cuota");
    expect(await mal({ cuenta: PRESTAMO.bcp })).toBe("cuenta");
    expect(await mal({ subcategoria: SUB.sueldo })).toBe("subcategoria");
    expect(await mal({ desembolso: { fecha: "2027-01-16", nota: "x" } })).toBe("desembolso");
    expect(n.llamadas.filter((l) => l.fn === "web_save_loan")).toEqual([]);
  });
});

describe("editar (PAGO-13)", () => {
  it("cambiar el nombre no mueve la fecha, y no cambiar nada no escribe", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/prestamos/guardar", LAPTOP))[1]).toMatchObject({ sin_cambios: true });
    const [estado] = await n.pedir("/api/prestamos/guardar", { ...LAPTOP, nombre: "Laptop del trabajo" });
    expect(estado).toBe(200);
    expect(n.llamadas.filter((l) => l.fn === "web_save_loan").map((l) => Object.keys(l.args.p_fields as object))).toEqual([["name"]]);
    expect(pago(n, PRESTAMO.laptop)).toMatchObject({ name: "Laptop del trabajo", next_due_date: lima("2027-01-10"), last_paid_date: lima("2026-12-10") });
  });

  it("otra TEA y otras cuotas recalculan la cuota y la última fecha", async () => {
    const n = await abrir();
    await n.pedir("/api/prestamos/guardar", { ...LAPTOP, tea: 0, cuotas: 10, cuota: null, cuenta: AHORROS });
    expect(pago(n, PRESTAMO.laptop)).toMatchObject({ amount: 500, loan_annual_rate: null, end_date: lima("2027-08-10"), next_due_date: lima("2027-01-10"), account_ref: AHORROS });
    expect(await prestamo(n, PRESTAMO.laptop)).toMatchObject({ debes: 4000, otros_cargos: 0 });
  });

  it("uno terminado sigue terminado si solo cambia el nombre, y vuelve si cambian sus cuotas", async () => {
    const viejo = { id: PRESTAMO.viejo, visto: "2027-01-05", nombre: "Viejo", monto: 1000, tea: 0, cuotas: 5, dia: 5, primera: "2026-08-05", pagadas: 4, cuota: null, cuenta: BCP, subcategoria: SUB.servicios };
    const n = await abrir();
    await n.pedir("/api/prestamos/guardar", viejo);
    expect(pago(n, PRESTAMO.viejo)).toMatchObject({ name: "Viejo", is_active: false, next_due_date: lima("2027-01-05") });
    await n.pedir("/api/prestamos/guardar", { ...viejo, cuotas: 10, pagadas: 5 });
    expect(pago(n, PRESTAMO.viejo)).toMatchObject({ is_active: true, next_due_date: lima("2027-01-05"), end_date: lima("2027-05-05") });
  });

  it("si se pagó una cuota mientras tanto, conflicto; y lo que no es un préstamo no se toca por aquí", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/prestamos/guardar", { ...LAPTOP, visto: "2026-12-10" }))[0]).toBe(409);
    expect((await n.pedir("/api/prestamos/guardar", { ...LAPTOP, id: VENTA.iphone }))[0]).toBe(403);
    expect((await n.pedir("/api/prestamos/guardar", { ...LAPTOP, id: CUOTA_PAGADA }))[0]).toBe(404);
  });
});

describe("terminar (PAGO-14)", () => {
  const terminar = (n: Nube, id: string, visto: string) => n.pedir("/api/prestamos/terminar", { id, visto, nota: "Pago final" });

  it("apunta hoy un gasto por lo que debes, lo apaga y retira solo los pendientes de las cuotas que ya no vienen", async () => {
    const n = await abrir();
    const [estado, r] = await terminar(n, PRESTAMO.bcp, "2027-01-20");
    expect(estado).toBe(201);
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: -6200, currency_code: "PEN", note: "Pago final", local_day: "2027-01-15", account_ref: BCP, category_ref: CAT.casa, subcategory_ref: SUB.servicios, scheduled_payment_ref: PRESTAMO.bcp });
    expect(pago(n, PRESTAMO.bcp)).toMatchObject({ is_active: false, next_due_date: lima("2028-05-20"), last_paid_date: lima("2027-01-15") });
    expect(await prestamo(n, PRESTAMO.bcp)).toMatchObject({ estado: "terminado", debes: 0, terminado: "2027-01-15" });
    expect([n.fila("inbox_drafts", PENDIENTE.febrero).deleted, n.fila("inbox_drafts", PENDIENTE.enero).deleted]).toEqual([true, false]);
  });

  it("con intereses paga solo el capital: S/ 4,267.30, sin los S/ 616.63 que faltaban", async () => {
    const n = await abrir();
    expect(await prestamo(n, PRESTAMO.laptop)).toMatchObject({ debes: 4267.3, interes_que_falta: 616.63 });
    const [, r] = await terminar(n, PRESTAMO.laptop, "2027-01-10");
    expect(n.fila("tx_items", r.registro).amount).toBe(-4267.3);
  });

  it("en dólares, el registro va en la moneda de su cuenta", async () => {
    const n = await abrir();
    const [, r] = await terminar(n, PRESTAMO.dolares, "2027-02-01");
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: -1200, currency_code: "USD", amount_in_preferred_currency: -4800 });
  });

  it("dos veces, con otra fecha a la vista, ya terminado, sin categoría o sin ser un préstamo, no", async () => {
    const n = await abrir();
    expect((await terminar(n, PRESTAMO.bcp, "2026-12-20"))[0]).toBe(409);
    expect((await terminar(n, PRESTAMO.viejo, "2027-01-05"))[0]).toBe(403);
    expect((await terminar(n, VENTA.iphone, "2027-01-20"))[0]).toBe(403);
    pago(n, PRESTAMO.laptop).subcategory_ref = null;
    expect(await terminar(n, PRESTAMO.laptop, "2027-01-10")).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
    expect((await terminar(n, PRESTAMO.bcp, "2027-01-20"))[0]).toBe(201);
    expect((await terminar(n, PRESTAMO.bcp, "2027-01-20"))[0]).toBe(409);
    expect(n.vivas("tx_items").filter((t) => t.scheduled_payment_ref === PRESTAMO.bcp)).toHaveLength(2);
  });
});

describe("eliminar (PAGO-13)", () => {
  it("se va con sus pendientes y los registros de sus cuotas se quedan", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/prestamos/borrar", { id: PRESTAMO.bcp }))[0]).toBe(200);
    expect(pago(n, PRESTAMO.bcp).deleted).toBe(true);
    expect(n.fila("tx_items", CUOTA_PAGADA)).toMatchObject({ deleted: false, amount: -387.5 });
    expect(n.fila("inbox_drafts", PENDIENTE.febrero).deleted).toBe(true);
    expect((await n.pedir("/api/prestamos/borrar", { id: VENTA.iphone }))[0]).toBe(403);
  });
});

describe("sin web9_17 en la nube", () => {
  it("se leen y se eliminan; guardar y terminar dicen que la escritura está apagada", async () => {
    const n = await abrir({ sin9_17: true });
    expect((await n.leer("/api/cuotas")).prestamos).toHaveLength(4);
    expect(await n.pedir("/api/prestamos/guardar", NUEVO)).toEqual([409, { error: "escritura_apagada" }]);
    expect(await n.pedir("/api/prestamos/terminar", { id: PRESTAMO.bcp, visto: "2027-01-20" })).toEqual([409, { error: "escritura_apagada" }]);
    expect((await n.pedir("/api/prestamos/borrar", { id: PRESTAMO.bcp }))[0]).toBe(200);
  });
});

describe("en Planificados (PAGO-68)", () => {
  it("la fila sabe qué cuota es la de su fecha, cuánto debes hoy y el avance", async () => {
    const n = await abrir();
    const de = async (mes: string) => (await n.leer(`/api/pagos/mes?mes=${mes}`)).fechas.find((f: Fila) => f.id === PRESTAMO.bcp);
    expect((await de("2027-01")).prestamo).toEqual({ cuota: 9, cuotas: 24, debes: 6200, fraccion: 8 / 24, terminado: false });
    // Un mes que viene: su cuota, y lo que debes hoy.
    expect((await de("2027-03")).prestamo).toMatchObject({ cuota: 11, debes: 6200 });
    const mes = await n.leer("/api/pagos/mes");
    // Uno terminado no sale en Planificados, como en la app (PAGO-41): está en Cuotas.
    expect([...mes.fechas, ...mes.pausados].some((f: Fila) => f.id === PRESTAMO.viejo)).toBe(false);
    expect(mes.fechas.find((f: Fila) => f.nombre === "Netflix").prestamo).toBeUndefined();
  });

  it("el detalle sabe que es un préstamo o una venta", async () => {
    const n = await abrir();
    const de = async (id: string) => (await n.leer(`/api/pagos/detalle?id=${id}`)).pago;
    expect(await de(PRESTAMO.bcp)).toMatchObject({ venta: false, prestamo: { cuota: 9, debes: 6200 } });
    expect(await de(VENTA.iphone)).toMatchObject({ venta: true });
    expect((await de(VENTA.iphone)).prestamo).toBeUndefined();
  });

  it("uno en pausa se reanuda; lo demás de un préstamo no se cambia por la vía de los pagos", async () => {
    const n = await abrir();
    pago(n, PRESTAMO.bcp).is_active = false;
    expect((await n.pedir("/api/pagos/guardar", { id: PRESTAMO.bcp, nombre: "x", activo: true }))[0]).toBe(403);
    expect((await n.pedir("/api/pagos/guardar", { id: PRESTAMO.laptop, activo: false }))[0]).toBe(403);
    expect((await n.pedir("/api/pagos/guardar", { id: PRESTAMO.bcp, activo: true }))[0]).toBe(200);
    expect(n.llamadas.filter((l) => l.fn === "web_upsert_scheduled_payment")).toHaveLength(1);
  });
});
