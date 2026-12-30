/** Pagos: marcar pagado, saltar una fecha y deshacerlo (PAGO-04, 05, 06, 32, 45, 46 y 53). Hoy es el 15 de enero de 2027 en Lima. */
import { describe, expect, it } from "vitest";
import type { PagoDeBandeja } from "../../src/worker/bandejaPagos";
import { alAsociar, ponerAlDia, seRetira } from "../../src/worker/pagosFechas";
import { abrir, AHORROS, BCP, BORRADOR, borrador, FALLO, HOGAR, lima, PAGO, pago, registro, SUB, TX, type Fila, type Nube } from "./nube";

const detalle = async (n: Nube, id: string, mes?: string) => (await n.leer(`/api/pagos/detalle?id=${id}${mes ? `&mes=${mes}` : ""}`)).pago;
const total = async (n: Nube) => (await n.leer("/api/pagos/mes")).totales.todos;
const pendientes = (n: Nube, id: string) => n.vivas("inbox_drafts").filter((d) => d.source_scheduled_payment_ref === id && d.status_raw === "pending");
const enlazados = (n: Nube, id: string) => n.vivas("tx_items").filter((t) => t.scheduled_payment_ref === id);
const deshacer = (n: Nube, r: Fila) => n.pedir("/api/pagos/pagar/deshacer", { id: r.id, registro: r.registro, ...r.deshacer });

describe("apuntarlo ahora", () => {
  it("la luz vencida: queda pagada con su registro y el pendiente sale de la Bandeja", async () => {
    const n = await abrir();
    expect(await total(n)).toMatchObject({ vencido: 120, pagado: 44.9 });
    const [estado, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.luz, dia: "2027-01-12", monto: 131.5 });
    expect(estado).toBe(200);
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: -131.5, currency_code: "PEN", note: "Luz del Sur", account_ref: BCP, subcategory_ref: SUB.servicios, scheduled_payment_ref: PAGO.luz, local_day: "2027-01-12", tag_refs: [HOGAR] });
    expect(n.fila("scheduled_payments", PAGO.luz)).toMatchObject({ next_due_date: lima("2027-02-12"), last_paid_date: lima("2027-01-12") });
    expect(n.fila("inbox_drafts", BORRADOR.luz)).toMatchObject({ status_raw: "approved", approved_transaction_ref: r.registro });
    expect(await total(n)).toMatchObject({ vencido: 0, pagado: 176.4 });
    expect((await detalle(n, PAGO.luz)).arriba).toEqual({ estado: "proximo", dia: "2027-02-12", en_dias: 28, mes_hecho: "pagado", nombrar: "mes" });
  });

  it("pagar por adelantado se apunta hoy y pasa a la fecha siguiente", async () => {
    const n = await abrir();
    const [estado, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-01-18", monto: 99 });
    expect(estado).toBe(200);
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: -99, local_day: "2027-01-15", scheduled_payment_ref: PAGO.gimnasio });
    expect(n.fila("scheduled_payments", PAGO.gimnasio).next_due_date).toBe(lima("2027-02-18"));
    expect((await detalle(n, PAGO.gimnasio)).proximas[0]).toMatchObject({ dia: "2027-01-18", estado: "pagado" });
  });

  it("un ingreso entra en positivo y uno de una vez queda terminado", async () => {
    const n = await abrir();
    const [, s] = await n.pedir("/api/pagos/pagar", { id: PAGO.sueldo, dia: "2027-01-30", monto: 3000 });
    expect(n.fila("tx_items", s.registro).amount).toBe(3000);
    await n.pedir("/api/pagos/pagar", { id: PAGO.seguro, dia: "2027-01-20", monto: 850 });
    expect(n.fila("scheduled_payments", PAGO.seguro).is_active).toBe(false);
    expect((await detalle(n, PAGO.seguro)).arriba).toMatchObject({ estado: "pagado", dia: "2027-01-15" });
  });

  it("sin categoría la pide; de un grupo, no se puede; un monto o un día que no valen, tampoco", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/pagos/pagar", { id: PAGO.incompleto, dia: "2027-01-25", monto: 60 })).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
    expect((await n.pedir("/api/pagos/pagar", { id: PAGO.incompleto, dia: "2027-01-25", monto: 60, subcategoria: SUB.servicios }))[0]).toBe(200);
    // Su cuenta se archivó: la que se elija.
    n.fila("accounts", BCP).is_archived = true;
    expect(await detalle(n, PAGO.gimnasio)).toMatchObject({ sin_cuenta: true });
    expect(await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-01-18", monto: 99 })).toEqual([400, { error: "entrada", campo: "cuenta" }]);
    const [, g] = await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-01-18", monto: 99, cuenta: AHORROS });
    expect(n.fila("tx_items", g.registro)).toMatchObject({ account_ref: AHORROS, scheduled_payment_ref: PAGO.gimnasio });
    n.fila("accounts", BCP).is_archived = false;
    expect((await n.pedir("/api/pagos/pagar", { id: PAGO.grupo, dia: "2027-01-28", monto: 100 }))[0]).toBe(403);
    expect(await n.pedir("/api/pagos/pagar", { id: PAGO.luz, dia: "2027-01-12", monto: 0 })).toEqual([400, { error: "entrada", campo: "monto" }]);
    expect(await n.pedir("/api/pagos/pagar", { id: PAGO.luz, dia: "2027-02-31", monto: 1 })).toEqual([400, { error: "entrada", campo: "dia" }]);
    expect((await n.pedir("/api/pagos/pagar", { id: TX.sueldo, dia: "2027-01-12", monto: 1 }))[0]).toBe(404);
  });

  it("si el pago no se puede mover, el registro se retira", async () => {
    const n = await abrir();
    n.forzar("web_upsert_scheduled_payment", FALLO);
    expect((await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-01-18", monto: 99 }))[0]).toBe(409);
    expect(enlazados(n, PAGO.gimnasio)).toHaveLength(0);
  });

  it("en otra moneda que su cuenta, el registro va en la del pago y el pendiente se descarta", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => {
      sb.seed("scheduled_payments", ana, [pago(PAGO.clases, "Clases", 10, "2027-01-14", { currency_code: "USD" })]);
      sb.seed("inbox_drafts", ana, [borrador("77777777-0000-4000-8000-000000000009", PAGO.clases, "2027-01-14", "Clases", -10)]);
    } });
    const [, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.clases, dia: "2027-01-14", monto: 10 });
    expect(n.fila("tx_items", r.registro)).toMatchObject({ amount: -10, currency_code: "USD", amount_in_preferred_currency: -40 });
    expect(pendientes(n, PAGO.clases)).toHaveLength(0);
  });
});

describe("deshacer lo apuntado", () => {
  it("el registro se va, el pago vuelve a su fecha y su pendiente a la Bandeja", async () => {
    const n = await abrir();
    const antes = { ...n.fila("scheduled_payments", PAGO.luz) };
    const [, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.luz, dia: "2027-01-12", monto: 120 });
    expect((await deshacer(n, r))[0]).toBe(200);
    expect(enlazados(n, PAGO.luz)).toHaveLength(0);
    expect(n.fila("scheduled_payments", PAGO.luz)).toMatchObject({ next_due_date: antes.next_due_date, last_paid_date: antes.last_paid_date, is_active: true });
    expect(pendientes(n, PAGO.luz)).toHaveLength(1);
  });

  it("uno de una vez vuelve a estar por pagar", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.seguro, dia: "2027-01-20", monto: 850 });
    await deshacer(n, r);
    expect(n.fila("scheduled_payments", PAGO.seguro)).toMatchObject({ is_active: true, last_paid_date: null });
  });

  it("si el pago se movió después, sus fechas se quedan", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-01-18", monto: 99 });
    n.fila("scheduled_payments", PAGO.gimnasio).next_due_date = lima("2027-03-18");
    await deshacer(n, r);
    expect(enlazados(n, PAGO.gimnasio)).toHaveLength(0);
    expect(n.fila("scheduled_payments", PAGO.gimnasio).next_due_date).toBe(lima("2027-03-18"));
  });

  it("si el registro no se puede borrar, el pago sigue pagado; y un registro que no es suyo no se toca", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-01-18", monto: 99 });
    n.forzar("web_delete_tx_item", FALLO);
    expect((await deshacer(n, r))[0]).toBe(409);
    expect(n.fila("scheduled_payments", PAGO.gimnasio).next_due_date).toBe(lima("2027-02-18"));
    n.forzar("web_delete_tx_item", null);
    expect((await deshacer(n, { ...r, registro: TX.sueldo }))[0]).toBe(404);
    expect(n.fila("tx_items", TX.sueldo).deleted).toBe(false);
  });
});

describe("ya lo apunté", () => {
  it("ofrece los gastos de esas fechas, el más parecido primero, sin transferencias ni lo de un grupo", async () => {
    const n = await abrir();
    const { registros } = await n.leer(`/api/pagos/candidatos?id=${PAGO.luz}&dia=2027-01-12`);
    expect(registros).toEqual([{ id: TX.luzSuelta, dia: "2027-01-13", importe: 118.5, divisa: "PEN", nota: "luz del sur s.a.a.", categoria: "Servicios", cuenta: "BCP" }]);
    // Un ingreso ofrece ingresos: el 2 de enero está a 13 días del 15.
    expect((await n.leer(`/api/pagos/candidatos?id=${PAGO.sueldo}&dia=2027-01-15`)).registros.map((r: Fila) => r.id)).toEqual([TX.sueldo]);
  });

  it("enlaza el registro elegido, avanza la fecha y descarta el pendiente", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/pagos/asociar", { id: PAGO.luz, dia: "2027-01-12", registro: TX.luzSuelta }))[0]).toBe(200);
    expect(n.fila("tx_items", TX.luzSuelta)).toMatchObject({ scheduled_payment_ref: PAGO.luz, amount: -118.5 });
    expect(n.fila("scheduled_payments", PAGO.luz)).toMatchObject({ next_due_date: lima("2027-02-12"), last_paid_date: "2027-01-13T17:00:00.000Z" });
    expect(n.fila("inbox_drafts", BORRADOR.luz).status_raw).toBe("rejected");
    expect(await total(n)).toMatchObject({ vencido: 0, pagado: 163.4 });
  });

  it("no enlaza una transferencia, uno de grupo ni uno que ya es de un pago; si el pago falla, lo suelta", async () => {
    const n = await abrir();
    for (const x of [TX.traspasoSale, TX.deGrupo, TX.netflix]) expect((await n.pedir("/api/pagos/asociar", { id: PAGO.luz, dia: "2027-01-12", registro: x }))[0]).toBe(403);
    n.forzar("web_upsert_scheduled_payment", FALLO);
    expect((await n.pedir("/api/pagos/asociar", { id: PAGO.luz, dia: "2027-01-12", registro: TX.luzSuelta }))[0]).toBe(409);
    expect(n.fila("tx_items", TX.luzSuelta).scheduled_payment_ref).toBeNull();
    expect(pendientes(n, PAGO.luz)).toHaveLength(1);
  });
});

describe("saltar y volver", () => {
  it("el gimnasio de este mes: deja de sumar, y al deshacer vuelve", async () => {
    const n = await abrir();
    const antes = await total(n);
    expect((await n.pedir("/api/pagos/saltar", { id: PAGO.gimnasio, dia: "2027-01-18", saltar: true }))[0]).toBe(200);
    expect((await total(n)).por_pagar).toBe(antes.por_pagar - 99);
    const d = await detalle(n, PAGO.gimnasio);
    expect(d.proximas[0]).toMatchObject({ dia: "2027-01-18", estado: "saltado" });
    expect(d.arriba).toEqual({ estado: "proximo", dia: "2027-02-18", en_dias: 34, mes_hecho: "saltado", nombrar: "mes" });
    expect((await n.pedir("/api/pagos/saltar", { id: PAGO.gimnasio, dia: "2027-01-18", saltar: false }))[0]).toBe(200);
    expect(await total(n)).toEqual(antes);
  });

  it("una fecha que ya llegó: su pendiente se descarta y, al volver, hay uno nuevo", async () => {
    const n = await abrir();
    await n.pedir("/api/pagos/saltar", { id: PAGO.luz, dia: "2027-01-12", saltar: true });
    expect(n.fila("inbox_drafts", BORRADOR.luz).status_raw).toBe("rejected");
    await n.pedir("/api/pagos/saltar", { id: PAGO.luz, dia: "2027-01-12", saltar: false });
    expect(pendientes(n, PAGO.luz)).toMatchObject([{ note: "Luz del Sur", amount: -120, date: lima("2027-01-12"), tag_refs: [HOGAR], needs_user_input: [] }]);
  });

  it("tras saltar enero, pagar febrero deja la próxima fecha en marzo", async () => {
    const n = await abrir();
    await n.pedir("/api/pagos/saltar", { id: PAGO.gimnasio, dia: "2027-01-18", saltar: true });
    await n.pedir("/api/pagos/pagar", { id: PAGO.gimnasio, dia: "2027-02-18", monto: 99 });
    expect(n.fila("scheduled_payments", PAGO.gimnasio).next_due_date).toBe(lima("2027-03-18"));
  });

  it("uno de una sola vez o de un grupo no se salta", async () => {
    const n = await abrir();
    for (const [id, dia] of [[PAGO.seguro, "2027-01-20"], [PAGO.grupo, "2027-01-28"]]) expect((await n.pedir("/api/pagos/saltar", { id: id!, dia, saltar: true }))[0]).toBe(403);
  });
});

describe("ya no está pagado", () => {
  it("dejarlo suelto: el registro se queda y la fecha vuelve a estar sin pagar", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/pagos/soltar", { id: PAGO.netflix, registro: TX.netflix, borrar: false }))[0]).toBe(200);
    expect(n.fila("tx_items", TX.netflix)).toMatchObject({ scheduled_payment_ref: null, deleted: false });
    expect((await detalle(n, PAGO.netflix)).historial[0]).toMatchObject({ dia: "2027-01-05", estado: "vencido", pagado_con: null });
  });
  it("borrarlo se lleva el registro; uno que no es de este pago, no", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/pagos/soltar", { id: PAGO.netflix, registro: TX.sueldo, borrar: true }))[0]).toBe(404);
    await n.pedir("/api/pagos/soltar", { id: PAGO.netflix, registro: TX.netflix, borrar: true });
    expect(n.fila("tx_items", TX.netflix).deleted).toBe(true);
  });
});

describe("un pago que vence hoy llega a la Bandeja al guardarlo (PAGO-53)", () => {
  const nuevo = { nombre: "Internet", monto: 80, divisa: "PEN", tipo: "expense", cuenta: BCP, subcategoria: SUB.servicios, nota: "Claro", recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2027-01-15", dia_del_mes: 15, activo: true };
  it("con fecha de hoy, su pendiente está al momento; con fecha de mañana, no", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/pagos/guardar", nuevo);
    expect(pendientes(n, r.id)).toMatchObject([{ note: "Internet", amount: -80, date: lima("2027-01-15"), account_ref: BCP, subcategory_ref: SUB.servicios, evidence: "Claro", source_type_raw: "scheduledPayment", confidence_amount: "1.0" }]);
    // Guardarlo otra vez no deja otro.
    await n.pedir("/api/pagos/guardar", { id: r.id, nombre: "Internet fibra" });
    expect(pendientes(n, r.id)).toHaveLength(1);
    const [, m] = await n.pedir("/api/pagos/guardar", { ...nuevo, fecha: "2027-01-16", dia_del_mes: 16 });
    expect(pendientes(n, m.id)).toHaveLength(0);
  });
  it("sin el SQL de web9_12 el pago se guarda igual", async () => {
    const n = await abrir({ sin9_12: true });
    const [estado, r] = await n.pedir("/api/pagos/guardar", nuevo);
    expect(estado).toBe(201);
    expect(pendientes(n, r.id)).toHaveLength(0);
  });
  it("reanudar uno pausado que toca hoy también lo deja; pausar, no (PAGO-32)", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => sb.seed("scheduled_payments", ana, [pago(PAGO.clases, "Clases", 30, "2026-11-15", { is_active: false })]) });
    await n.pedir("/api/pagos/guardar", { id: PAGO.clases, activo: true });
    expect(n.fila("scheduled_payments", PAGO.clases)).toMatchObject({ is_active: true, next_due_date: lima("2027-01-15") });
    expect(pendientes(n, PAGO.clases)).toHaveLength(1);
    await n.pedir("/api/pagos/guardar", { id: PAGO.gimnasio, activo: false });
    expect((await detalle(n, PAGO.gimnasio)).arriba).toMatchObject({ estado: "pausado" });
  });
});

describe("el detalle", () => {
  it("la etiqueta de arriba: vencido, en 3 días, y diciembre ya está pagado (PAGO-46)", async () => {
    const n = await abrir();
    expect((await detalle(n, PAGO.luz)).arriba).toEqual({ estado: "vencido", dia: "2027-01-12", en_dias: -3, mes_hecho: null, nombrar: null });
    expect((await detalle(n, PAGO.gimnasio)).arriba).toMatchObject({ estado: "proximo", en_dias: 3, mes_hecho: null });
    expect((await detalle(n, PAGO.netflix)).arriba).toEqual({ estado: "proximo", dia: "2027-02-05", en_dias: 21, mes_hecho: "pagado", nombrar: "mes" });
    expect(await detalle(n, PAGO.grupo)).toMatchObject({ de_grupo: true });
    expect(await detalle(n, PAGO.incompleto)).toMatchObject({ sin_subcategoria: true, sin_cuenta: false });
  });

  it("mirando octubre, el historial va de julio a octubre, con lo que lo pagó (PAGO-45)", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => {
      sb.tables.get("scheduled_payments")!.find((p) => p.sync_id === PAGO.netflix)!.created_at = "2026-05-01T17:00:00.000Z";
      sb.seed("tx_items", ana, [registro(TX.nov, "2026-08-06", -39.9, "Netflix", { scheduled_payment_ref: PAGO.netflix })]);
    } });
    const d = await detalle(n, PAGO.netflix, "2026-10");
    expect(d.historial.map((h: Fila) => h.dia)).toEqual(["2026-10-05", "2026-09-05", "2026-08-05", "2026-07-05"]);
    expect(d.historial[2]).toMatchObject({ estado: "pagado", pagado_con: { id: TX.nov, importe: 39.9 } });
    // Los registros de abajo siguen siendo los de los últimos 4 meses, y un mes futuro cuenta como el de hoy.
    expect(d.registros.map((r: Fila) => r.id)).toEqual([TX.netflix]);
    expect((await detalle(n, PAGO.netflix, "2027-06")).historial[0].dia).toBe("2027-01-05");
  });
});

describe("las reglas de las fechas", () => {
  const cal = { tz: "America/Lima", primerDia: 2 as const };
  const p = (over: object = {}) => pago("x", "Clases", 30, "2027-01-11", { recurrence_type: "weekly", day_of_month: null, selected_weekdays: "2,5", last_paid_date: null, ...over }) as unknown as PagoDeBandeja;
  it("resolver una fecha atrasada no se come la próxima", () => {
    // Lunes y jueves; la próxima es el lunes 11 y se apunta el jueves 7.
    expect(alAsociar(p(), "2027-01-07", { id: "r", fecha: "2027-01-12T17:00:00.000Z" }, [], cal)).toEqual({ last_paid_date: lima("2027-01-07") });
    expect(alAsociar(p(), "2027-01-11", { id: "r", fecha: "2027-01-12T17:00:00.000Z" }, [], cal)).toEqual({ next_due_date: lima("2027-01-14"), last_paid_date: "2027-01-12T17:00:00.000Z" });
    // El registro del viernes para el lunes no deja pagado el jueves.
    expect(alAsociar(p(), "2027-01-11", { id: "r", fecha: "2027-01-15T17:00:00.000Z" }, [], cal)).toEqual({ next_due_date: lima("2027-01-14"), last_paid_date: lima("2027-01-11") });
  });
  it("solo sobra el pendiente de esa fecha", () => {
    expect(seRetira(p(), lima("2027-01-11"), "2027-01-11", cal)).toBe(true);
    expect(seRetira(p(), lima("2027-01-07"), "2027-01-11", cal)).toBe(false);
    // Fechado un día cualquiera, sostiene la próxima.
    expect(seRetira(p(), lima("2027-01-09"), "2027-01-11", cal)).toBe(true);
  });
  it("lo ya resuelto se pasa de largo hasta la primera sin resolver", () => {
    expect(ponerAlDia(p({ skipped_dates_raw: ["2027-01-11"] }), [], "2027-01-15", cal)).toEqual({ next_due_date: lima("2027-01-14") });
    expect(ponerAlDia(p(), [], "2027-01-15", cal)).toEqual({});
  });
});
