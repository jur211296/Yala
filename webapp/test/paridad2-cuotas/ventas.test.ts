/** Vender en cuotas desde la web: crear, editar, cobrar y borrar (PAGO-11 y PAGO-12). Hoy es el 15 de enero de 2027 en Lima. */
import { describe, expect, it } from "vitest";
import { pendiente } from "../../src/worker/lecturas/ventasCuotas";
import { abrir, AHORROS, BCP, CAT, COBRO, lima, PENDIENTE, SUB, VENTA, WISE, ZONA, type Fila, type Nube } from "./nube";

const ventas = async (n: Nube) => (await n.leer("/api/cuotas")).ventas;
const venta = async (n: Nube, id: string) => {
  const v = await ventas(n);
  return [...v.por_cobrar, ...v.cobradas].find((x: Fila) => x.id === id);
};
const cobros = (n: Nube, id: string) => n.vivas("tx_items").filter((t) => t.scheduled_payment_ref === id);
const NUEVA = { titulo: "Laptop", total: 1000, cuotas: 3, primera: "2027-02-10", cuenta: BCP, subcategoria: null, modo: "ingreso", persona: null };
const IPHONE = { id: VENTA.iphone, titulo: "iPhone 13", total: 1800, cuotas: 6, primera: "2026-12-20", cuenta: BCP, subcategoria: SUB.sueldo, modo: "ingreso", persona: ZONA.diego, cobrado: 300 };

describe("la cuota que toca (`VentaCuotasLogic.pendiente`)", () => {
  const v = { total: 1000, cuotas: 3, primera: "2026-12-31" };
  it("sin cobros, a medias, con una entera y cobrada del todo", () => {
    expect(pendiente({ ...v, cobrado: 0 })).toEqual({ proxima: "2026-12-31", monto: 333.33, activa: true, ultima_cobrada: null });
    expect(pendiente({ ...v, cobrado: 100 })).toEqual({ proxima: "2026-12-31", monto: 233.33, activa: true, ultima_cobrada: null });
    expect(pendiente({ ...v, cobrado: 400 })).toEqual({ proxima: "2027-01-31", monto: 266.66, activa: true, ultima_cobrada: "2026-12-31" });
    expect(pendiente({ ...v, cobrado: 1000 })).toEqual({ proxima: "2027-02-28", monto: 333.34, activa: false, ultima_cobrada: "2027-02-28" });
  });
});

describe("cobrar", () => {
  it("Diego paga S/ 150 de una cuota de S/ 300: queda «150 de 300» y el dinero entra en la cuenta", async () => {
    const n = await abrir();
    const [estado, r] = await n.pedir("/api/ventas/cobrar", { id: VENTA.iphone, monto: 150, fecha: "2027-01-14", cobrado: 300 });
    expect([estado, r.terminada]).toEqual([201, false]);
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: 150, currency_code: "PEN", note: "iPhone 13", local_day: "2027-01-14", account_ref: BCP, category_ref: CAT.ingresos, subcategory_ref: SUB.sueldo, scheduled_payment_ref: VENTA.iphone, amount_in_preferred_currency: 150 });
    const v = await venta(n, VENTA.iphone);
    expect(v).toMatchObject({ cobrado: 450, faltan: 1350 });
    expect(v.calendario[1]).toMatchObject({ monto: 300, cobrado: 150, falta: 150 });
    expect(n.fila("scheduled_payments", VENTA.iphone)).toMatchObject({ amount: 150, next_due_date: lima("2027-01-20"), last_paid_date: lima("2026-12-20"), is_active: true });
    // El pendiente de la Bandeja pide solo lo que falta.
    expect(n.fila("inbox_drafts", PENDIENTE)).toMatchObject({ amount: 150, status_raw: "pending" });
  });

  it("la cuota entera pasa a la siguiente y retira su pendiente; lo que sobra sigue con la que viene", async () => {
    const n = await abrir();
    await n.pedir("/api/ventas/cobrar", { id: VENTA.iphone, monto: 400, fecha: "2027-01-15", cobrado: 300 });
    expect(n.fila("scheduled_payments", VENTA.iphone)).toMatchObject({ amount: 200, next_due_date: lima("2027-02-20"), last_paid_date: lima("2027-01-20") });
    expect(n.fila("inbox_drafts", PENDIENTE).deleted).toBe(true);
  });

  it("cobrarlo todo la termina", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/ventas/cobrar", { id: VENTA.iphone, monto: 1500, fecha: "2027-01-15" });
    expect(r.terminada).toBe(true);
    expect(n.fila("scheduled_payments", VENTA.iphone)).toMatchObject({ is_active: false, amount: 300, next_due_date: lima("2027-05-20") });
    expect((await ventas(n)).cobradas.map((v: Fila) => v.id)).toEqual([VENTA.iphone]);
  });

  it("en otra moneda entra en la de su cuenta", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/ventas/cobrar", { id: VENTA.camara, monto: 100, fecha: "2027-01-15" });
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: 100, currency_code: "USD", account_ref: WISE, amount_in_preferred_currency: 400 });
  });

  it("no deja cobrar de más, ni con fecha futura, ni dos veces la misma", async () => {
    const n = await abrir();
    const pedir = (x: Fila) => n.pedir("/api/ventas/cobrar", { id: VENTA.iphone, monto: 300, fecha: "2027-01-15", cobrado: 300, ...x });
    expect(await pedir({ monto: 1500.01 })).toEqual([400, { error: "entrada", campo: "monto" }]);
    expect(await pedir({ monto: 0 })).toEqual([400, { error: "entrada", campo: "monto" }]);
    expect(await pedir({ fecha: "2027-01-16" })).toEqual([400, { error: "entrada", campo: "fecha" }]);
    expect(await pedir({ fecha: "2027-02-31" })).toEqual([400, { error: "entrada", campo: "fecha" }]);
    expect((await pedir({}))[0]).toBe(201);
    expect((await pedir({}))[0]).toBe(409);
    expect(cobros(n, VENTA.iphone)).toHaveLength(2);
    expect((await pedir({ id: COBRO }))[0]).toBe(404);
  });

  it("un pago que no es una venta no se cobra así, y con la cuenta archivada tampoco", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/ventas/cobrar", { id: "99999999-0000-4000-8000-000000000008", monto: 1, fecha: "2027-01-15" }))[0]).toBe(403);
    n.fila("accounts", BCP).is_archived = true;
    expect(await n.pedir("/api/ventas/cobrar", { id: VENTA.iphone, monto: 300, fecha: "2027-01-15" })).toEqual([400, { error: "entrada", campo: "cuenta" }]);
  });
});

describe("crear y editar", () => {
  it("una venta nueva queda como la guarda el iPhone", async () => {
    const n = await abrir();
    const [estado, r] = await n.pedir("/api/ventas/guardar", { ...NUEVA, persona: ZONA.rosa, modo: "devolucion", subcategoria: SUB.sueldo });
    expect([estado, r.creada]).toEqual([201, true]);
    expect(n.fila("scheduled_payments", r.id)).toMatchObject({
      name: "Laptop", amount: 333.33, currency_code: "PEN", transaction_type: "income", account_ref: BCP, subcategory_ref: SUB.sueldo, is_recurring: true, is_active: true, recurrence_type: "monthly",
      recurrence_interval: 1, next_due_date: lima("2027-02-10"), end_date: lima("2027-04-10"), last_paid_date: null, day_of_month: 10, notify_on_due_date: false, sale_total: 1000,
      sale_installment_count: 3, sale_first_due_date: lima("2027-02-10"), sale_counts_as: "repayment", sale_person_zone_id: ZONA.rosa,
    });
    expect((await venta(n, r.id)).calendario.map((c: Fila) => c.monto)).toEqual([333.33, 333.33, 333.34]);
  });

  it("la moneda es la de su cuenta y la categoría es opcional", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/ventas/guardar", { ...NUEVA, cuenta: WISE });
    expect(n.fila("scheduled_payments", r.id)).toMatchObject({ currency_code: "USD", subcategory_ref: null, sale_counts_as: null, sale_person_zone_id: null });
  });

  it("cambiar el precio con una cuota cobrada mueve lo que falta y su pendiente", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/ventas/guardar", IPHONE)).toEqual([200, { id: VENTA.iphone, sin_cambios: true }]);
    expect((await n.pedir("/api/ventas/guardar", { ...IPHONE, total: 2400, persona: null }))[0]).toBe(200);
    expect(n.fila("scheduled_payments", VENTA.iphone)).toMatchObject({ sale_total: 2400, sale_person_zone_id: null, amount: 100, next_due_date: lima("2026-12-20") });
    expect(cobros(n, VENTA.iphone)).toHaveLength(1);
  });

  it("no deja un precio menor que lo cobrado, otra moneda con cobros ni datos que no valen", async () => {
    const n = await abrir();
    const mal = async (x: Fila, campo: string) => expect(await n.pedir("/api/ventas/guardar", x)).toEqual([400, { error: "entrada", campo }]);
    await mal({ ...IPHONE, total: 299 }, "total");
    await mal({ ...IPHONE, cuenta: WISE }, "cuenta");
    await mal({ ...NUEVA, titulo: "  " }, "titulo");
    await mal({ ...NUEVA, total: 0 }, "total");
    await mal({ ...NUEVA, cuotas: 1 }, "cuotas");
    await mal({ ...NUEVA, cuotas: 61 }, "cuotas");
    await mal({ ...NUEVA, primera: "2027-02-31" }, "primera");
    await mal({ ...NUEVA, subcategoria: SUB.servicios }, "subcategoria");
    await mal({ ...NUEVA, modo: "otro" }, "modo");
    await mal({ ...NUEVA, persona: "a b" }, "persona");
    expect((await n.pedir("/api/ventas/guardar", { ...IPHONE, cobrado: 0 }))[0]).toBe(409);
    n.fila("accounts", AHORROS).is_archived = true;
    await mal({ ...NUEVA, cuenta: AHORROS }, "cuenta");
  });
});

describe("borrar", () => {
  it("solo lo que falta: el cobro se queda, sin enlace", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/ventas/borrar", { id: VENTA.iphone, con_cobros: false })).toEqual([200, { id: VENTA.iphone, borrada: true, cobros: 1 }]);
    expect(n.fila("tx_items", COBRO)).toMatchObject({ deleted: false, scheduled_payment_ref: null });
    expect(await venta(n, VENTA.iphone)).toBeUndefined();
  });

  it("todo, también los cobros; y sin decir cuál, no borra", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/ventas/borrar", { id: VENTA.iphone }))[0]).toBe(400);
    await n.pedir("/api/ventas/borrar", { id: VENTA.iphone, con_cobros: true });
    expect(n.fila("tx_items", COBRO).deleted).toBe(true);
  });
});

describe("sin web9_14 aplicado", () => {
  it("las ventas se leen igual y guardar, cobrar o borrar lo dicen sin dejar nada a medias", async () => {
    const n = await abrir({ sin9_14: true });
    const antes = JSON.stringify([n.tabla("tx_items"), n.tabla("scheduled_payments"), n.tabla("inbox_drafts")]);
    expect((await ventas(n)).por_cobrar).toHaveLength(3);
    for (const [ruta, cuerpo] of [["guardar", NUEVA], ["cobrar", { id: VENTA.iphone, monto: 150, fecha: "2027-01-15" }], ["borrar", { id: VENTA.iphone, con_cobros: true }]] as const) {
      expect(await n.pedir(`/api/ventas/${ruta}`, cuerpo)).toEqual([409, { error: "escritura_apagada" }]);
    }
    expect(JSON.stringify([n.tabla("tx_items"), n.tabla("scheduled_payments"), n.tabla("inbox_drafts")])).toBe(antes);
  });
});
