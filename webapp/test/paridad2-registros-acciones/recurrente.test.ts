/**
 * «Hacer recurrente» un registro (REG-13): los casos de `RecurringFromRecordLogicTests` y `RecurringFromRecordServiceTests` de la app.
 * Hoy es el 15 de enero de 2027 en Lima.
 */
import { describe, expect, it } from "vitest";
import { nombreDeComercio, parecido, sePuedeRepetir } from "../../src/worker/recurrente";
import { T } from "../paridad2-registros/datos";
import { abrir, BCP, G, PAGO, pedir, SUB, VIAJE } from "./nube";

const formulario = { nombre: "Netflix", monto: 44.9, divisa: "PEN", tipo: "expense", cuenta: BCP, subcategoria: SUB.otros, nota: "Netflix", recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2026-11-20", hasta: null, dia_del_mes: 20, activo: true };

describe("con qué abre", () => {
  it("el formulario trae lo del registro, con su día como día de cobro", async () => {
    const m = await abrir();
    expect(await pedir(m, "/api/movimientos/recurrente/ver", { registro: G.netflix })).toEqual([
      200,
      { registro: { nombre: "Netflix", monto: 44.9, divisa: "PEN", tipo: "expense", cuenta: BCP, subcategoria: SUB.otros, nota: "Netflix", fecha: "2026-11-20" }, parecido: null },
    ]);
  });

  it("no se ofrece en lo de un grupo, una transferencia, un ajuste ni lo que ya es de un recurrente", async () => {
    const m = await abrir();
    for (const id of [G.super, T.sale, T.ajuste, T.pago]) expect((await pedir(m, "/api/movimientos/recurrente/ver", { registro: id }))[0]).toBe(403);
    m.fila(G.netflix).scheduled_payment_ref = PAGO.luz;
    expect((await pedir(m, "/api/movimientos/recurrente/ver", { registro: G.netflix }))[0]).toBe(403);
    expect((await pedir(m, "/api/movimientos/recurrente/ver", { registro: PAGO.luz }))[0]).toBe(404);
    expect(sePuedeRepetir({ balance_adjustment_type: null, transfer_pair_id: null, scheduled_payment_ref: null, split_expense_id: null, split_settlement_id: null, split_group_zone_id: null, split_lines_raw: null })).toBe(true);
  });
});

describe("crear", () => {
  it("el registro de noviembre es su primer pago y la próxima fecha es la que aún no pasó", async () => {
    const m = await abrir();
    const [estado, r] = await pedir(m, "/api/movimientos/recurrente", { registro: G.netflix, ...formulario });
    expect(estado).toBe(201);
    expect(m.fila(G.netflix)).toMatchObject({ scheduled_payment_ref: r.id, amount: -44.9 });
    // Ni 20-nov (el registro) ni 20-dic (ya pasó): el 20 de enero.
    expect(m.pago(r.id)).toMatchObject({ name: "Netflix", next_due_date: "2027-01-20T05:00:00.000Z", last_paid_date: "2026-11-20T17:00:00.000Z", tag_refs: [VIAJE], need_override: "prioritaria", day_of_month: 20, is_active: true });
    expect(m.tabla("tx_items").filter((t) => t.note === "Netflix")).toHaveLength(1);
  });

  it("un vencimiento de hoy se queda por pagar; el del registro, no", async () => {
    const m = await abrir();
    const semanal = { ...formulario, nombre: "Clases", frecuencia: "daily", dia_del_mes: undefined, fecha: "2027-01-14" };
    const [, r] = await pedir(m, "/api/movimientos/recurrente", { registro: G.semanal, ...semanal });
    expect(m.pago(r.id).next_due_date).toBe("2027-01-15T05:00:00.000Z");
  });

  it("de una sola vez queda terminado: ya se pagó", async () => {
    const m = await abrir();
    const [, r] = await pedir(m, "/api/movimientos/recurrente", { registro: G.netflix, ...formulario, recurrente: false });
    expect(m.pago(r.id).is_active).toBe(false);
  });

  it("si el registro no se puede enlazar, el pago nuevo se retira y se dice", async () => {
    const m = await abrir();
    m.forzar("web_upsert_tx_item", () => Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }));
    expect((await pedir(m, "/api/movimientos/recurrente", { registro: G.netflix, ...formulario }))[0]).toBe(409);
    expect(m.tabla("scheduled_payments").filter((p) => !p.deleted)).toHaveLength(1);
  });

  it("sin registro, un pago nuevo sigue empezando hoy o después", async () => {
    const m = await abrir();
    expect(await pedir(m, "/api/pagos/guardar", formulario)).toEqual([400, { error: "entrada", campo: "fecha" }]);
  });
});

describe("vincular a uno que ya existe", () => {
  it("el pago adelantado un día cubre el vencimiento del 16: pasa al 16 de febrero", async () => {
    const m = await abrir();
    m.fila(G.semanal).note = "Luz del Sur S.A.A.";
    m.fila(G.semanal).amount = -125;
    const [, v] = await pedir(m, "/api/movimientos/recurrente/ver", { registro: G.semanal });
    expect(v.parecido).toEqual({ id: PAGO.luz, nombre: "Luz del Sur", monto: 120, divisa: "PEN", proxima: "2027-01-16" });
    expect(await pedir(m, "/api/movimientos/vincular", { registro: G.semanal, pago: PAGO.luz })).toEqual([200, { id: PAGO.luz, nombre: "Luz del Sur" }]);
    expect(m.fila(G.semanal).scheduled_payment_ref).toBe(PAGO.luz);
    expect(m.pago(PAGO.luz)).toMatchObject({ next_due_date: "2027-02-16T05:00:00.000Z", last_paid_date: "2027-01-14T17:00:00.000Z" });
  });

  it("descarta el pendiente de la Bandeja de ese vencimiento, y solo ese", async () => {
    const borrador = (sync_id: string, date: string) => ({ sync_id, date, status_raw: "pending", created_at: date });
    const [enero, diciembre, unido] = ["1", "2", "3"].map((n) => `77777777-0000-4000-8000-00000000000${n}`) as [string, string, string];
    const m = await abrir({
      sembrarMas: (sb, ana) => {
        sb.seed("inbox_drafts", ana, [borrador(enero, "2027-01-16T05:00:00.000Z"), borrador(diciembre, "2026-12-16T05:00:00.000Z"), borrador(unido, "2027-01-16T05:00:00.000Z")]);
        sb.seed("inbox_draft_links", ana, [enero, diciembre, unido].map((sync_id) => ({ sync_id, status_raw: "pending", source_type_raw: "scheduledPayment", payment_ref: PAGO.luz, approved_ref: null, joined: sync_id === unido, join_info: null, notice_currency: null })));
        sb.readerTables.add("inbox_draft_links");
      },
    });
    expect((await pedir(m, "/api/movimientos/vincular", { registro: G.semanal, pago: PAGO.luz }))[0]).toBe(200);
    expect(m.llamadas.filter((l) => l.fn === "web_discard_linked_draft").map((l) => l.args.p_sync_id)).toEqual([enero]);
  });

  it("un registro viejo no mueve la próxima fecha ni el último pago", async () => {
    const m = await abrir();
    expect((await pedir(m, "/api/movimientos/vincular", { registro: G.netflix, pago: PAGO.luz }))[0]).toBe(200);
    expect(m.pago(PAGO.luz)).toMatchObject({ next_due_date: "2027-01-16T05:00:00.000Z", last_paid_date: "2026-12-16T17:00:00.000Z" });
  });

  it("si el pago no se puede actualizar, el registro queda suelto como estaba", async () => {
    const m = await abrir();
    m.forzar("web_upsert_scheduled_payment", () => Response.json({}, { status: 500 }));
    expect((await pedir(m, "/api/movimientos/vincular", { registro: G.semanal, pago: PAGO.luz }))[0]).toBe(503);
    expect(m.fila(G.semanal).scheduled_payment_ref).toBeNull();
  });
});

describe("cuál se parece", () => {
  const pago = (sync_id: string, name: string, amount: number, over: object = {}) => ({ sync_id, name, amount, currency_code: "PEN", transaction_type: "expense", subcategory_ref: "s", is_variable_amount: false, is_active: true, group_zone_id: null, sale_person_zone_id: null, next_due_date: null, ...over });
  const sonda = { nombre: "NETFLIX 4412", monto: 45, divisa: "PEN", tipo: "expense", subcategoria: "s" };
  it("mismo comercio y monto a ±15 %; gana el más cercano", () => {
    expect(nombreDeComercio("  Café-Tostado 123, S.A. ")).toBe("cafe tostado s a");
    expect(parecido(sonda, [pago("a", "Netflix familiar", 50), pago("b", "Netflix", 44)])?.sync_id).toBe("b");
    expect(parecido(sonda, [pago("a", "Netflix", 60)])).toBeNull();
    expect(parecido(sonda, [pago("a", "Netflix", 60, { is_variable_amount: true })])?.sync_id).toBe("a");
  });
  it("compartir la categoría no basta si los nombres no se parecen", () => {
    expect(parecido(sonda, [pago("a", "Disney", 45)])).toBeNull();
    expect(parecido({ ...sonda, nombre: "" }, [pago("a", "Disney", 45)])?.sync_id).toBe("a");
  });
  it("fuera los pausados, los de grupo, los de otra moneda y los ingresos", () => {
    for (const over of [{ is_active: false }, { group_zone_id: "g" }, { currency_code: "USD" }, { transaction_type: "income" }]) expect(parecido(sonda, [pago("a", "Netflix", 45, over)])).toBeNull();
  });
});
