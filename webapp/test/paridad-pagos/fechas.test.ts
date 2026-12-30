/**
 * «Editar no cambia el día en que se repite» (`2026-12-29-paridad-pagos-fechas-que-no-cambian`): cada ejemplo del ticket, con
 * las mismas fechas que `YalaTests/ParidadPagos/ParidadPagosFechasTests.swift`.
 */
import { describe, expect, it, vi } from "vitest";
import { addMonths } from "../../../shared-core/src/logic/dates";
import { firstDueDay, paymentDatesInMonth, repeatDaysFor, resumedDueDay, withLinkedDays, type ScheduleRow } from "../../../shared-core/src/logic/schedule";
import { ocurrenciaRetenida } from "../../src/worker/bandejaPagos";
import type { MesDePagos } from "../../src/worker/lecturas/pagos";
import { CTA, lima, montar, P, pago, registro, TZ, SUB } from "./montaje";

const meses = (p: ScheduleRow, desde: string, n: number, fw: 1 | 2 = 2, hoy = "2026-12-29") =>
  Array.from({ length: n }, (_, i) => paymentDatesInMonth(p, addMonths(desde, i), TZ, fw, hoy)).flat();

describe("PAGO-03 · editar conserva los días", () => {
  it("un pago del 31 con próxima fecha 28-feb y una fecha de fin nueva: marzo sale el 31", async () => {
    const p = pago({ sync_id: P.a, day_of_month: 31, next_due_date: lima("2027-02-28") });
    const s = await montar("2027-02-10", [p]);
    expect((await s.guardar({ id: P.a, hasta: "2027-12-31" })).status).toBe(200);
    expect(s.escrito()).toEqual({ end_date: lima("2027-12-31") });
    expect(meses({ ...p, ...s.escrito() } as ScheduleRow, "2027-03-01", 2)).toEqual(["2027-03-31", "2027-04-30"]);
  });

  it("uno de lunes y jueves conserva los dos al cambiar cada cuánto", async () => {
    const s = await montar("2027-01-05", [pago({ sync_id: P.a, recurrence_type: "weekly", selected_weekdays: ["2", "5"], next_due_date: lima("2027-01-07") })]);
    await s.guardar({ id: P.a, cada: 2 });
    expect(s.escrito()).toEqual({ recurrence_interval: 2 });
  });

  it("uno del 29 de febrero sigue siendo del 29", async () => {
    const s = await montar("2027-01-05", [pago({ sync_id: P.a, recurrence_type: "yearly", yearly_month: 2, yearly_day: 29, next_due_date: lima("2027-02-28") })]);
    await s.guardar({ id: P.a, hasta: "2030-12-31" });
    expect(s.escrito()).toEqual({ end_date: lima("2030-12-31") });
  });

  it("si la fecha cambia: el 31 se queda si la fecha nueva cae en su regla, y si no, la sigue", () => {
    expect(repeatDaysFor("monthly", "2027-04-30", { day_of_month: 31 }).day_of_month).toBe(31);
    expect(repeatDaysFor("monthly", "2027-04-10", { day_of_month: 31 }).day_of_month).toBe(10);
    expect(repeatDaysFor("weekly", "2027-01-06", { weekdays: [5, 2] }).weekdays).toEqual([2, 5]);
    expect(repeatDaysFor("weekly", "2027-01-06", { weekdays: [2] }).weekdays).toEqual([4]);
    expect(repeatDaysFor("yearly", "2028-02-28", { yearly_month: 2, yearly_day: 29 })).toMatchObject({ yearly_month: 2, yearly_day: 28 });
  });

  it("de mensual a semanal, el día sale de la fecha", async () => {
    const s = await montar("2027-01-05", [pago({ sync_id: P.a, day_of_month: 7, next_due_date: lima("2027-01-07") })]);
    await s.guardar({ id: P.a, frecuencia: "weekly" });
    expect(s.escrito()).toEqual({ recurrence_type: "weekly", day_of_month: null, selected_weekdays: ["5"] });
  });
});

describe("PAGO-01 · un pago que empieza más adelante no vence hoy", () => {
  const p = pago({ sync_id: P.a, name: "Gimnasio", amount: 500, day_of_month: 29, next_due_date: lima("2027-01-29"), created_at: "2026-12-29T15:00:00.000Z" });

  it("diciembre, sin él; enero, el 29", async () => {
    const s = await montar("2026-12-29", [p]);
    const dic = await s.leer<MesDePagos>("/api/pagos/mes");
    expect(dic.fechas).toEqual([]);
    expect(dic.totales.todos.por_pagar).toBe(0);
    expect((await s.leer<MesDePagos>("/api/pagos/mes?mes=2027-01")).fechas.map((f) => f.dia)).toEqual(["2027-01-29"]);
    // Los próximos usan el reloj de verdad (`paymentDatesInMonth`): sin fijarlo, esta prueba caduca al día siguiente.
    vi.useFakeTimers({ toFake: ["Date"], now: Date.parse("2026-12-29T17:00:00.000Z") });
    try {
      expect((await s.leer<{ proximos: { dia: string }[] }>("/api/pagos")).proximos).toEqual([]);
    } finally {
      vi.useRealTimers();
    }
  });

  it("con un registro enlazado de la víspera a mañana, la fecha de hoy sí sale", () => {
    const con = (dia: string) => withLinkedDays([p], [registro(1, P.a.toUpperCase(), dia) as never], TZ)[0]!;
    expect(["2026-12-27", "2026-12-28", "2026-12-29", "2026-12-30", "2026-12-31"].map((d) => meses(con(d), "2026-12-01", 1))).toEqual([[], ["2026-12-29"], ["2026-12-29"], ["2026-12-29"], []]);
  });

  it("ya pagado hoy, sale como pagado", async () => {
    const s = await montar("2026-12-29", [p], [registro(1, P.a, "2026-12-29", -500)]);
    const dic = await s.leer<MesDePagos>("/api/pagos/mes");
    expect(dic.fechas.map((f) => [f.dia, f.estado])).toEqual([["2026-12-29", "pagado"]]);
  });
});

describe("PAGO-08 · cada dos semanas con domingo", () => {
  const p = pago({ sync_id: P.a, recurrence_type: "weekly", recurrence_interval: 2, selected_weekdays: ["1", "4"], next_due_date: lima("2026-12-30") });
  const enero = async (prefs: Record<string, unknown>[]) => (await (await montar("2026-12-29", [p], [], prefs)).leer<MesDePagos>("/api/pagos/mes?mes=2027-01")).fechas.map((f) => Number(f.dia.slice(8)));

  it("sin tocar el ajuste, la semana empieza el lunes: 3, 13, 17, 27 y 31", async () => {
    expect(await enero([])).toEqual([3, 13, 17, 27, 31]);
  });
  it("con «domingo» en Yala: 10, 13, 24 y 27", async () => {
    expect(await enero([{ key: "firstWeekday", value: "1" }])).toEqual([10, 13, 24, 27]);
  });
});

describe("la Bandeja cuenta las mismas semanas", () => {
  it("con la próxima el 13-ene, el 3 es una fecha atrasada y el 10 es un adelanto", () => {
    const p = pago({ sync_id: P.a, recurrence_type: "weekly", recurrence_interval: 2, selected_weekdays: ["1", "4"], next_due_date: lima("2027-01-13") });
    const retiene = (dia: string) => ocurrenciaRetenida(p as never, dia, { tz: TZ, primerDia: 2 });
    expect([retiene("2027-01-03"), retiene("2027-01-10")]).toEqual(["2027-01-03", "2027-01-13"]);
  });
});

describe("PAGO-17 y PAGO-18 · los días se eligen aparte de la fecha", () => {
  const nuevo = { nombre: "Clases", monto: 30, divisa: "PEN", cuenta: CTA, subcategoria: SUB, fecha: "2027-02-10" };

  it("lunes y jueves en un solo pago: el primero, el jueves 11", async () => {
    const s = await montar("2027-02-10", []);
    expect((await s.guardar({ ...nuevo, frecuencia: "weekly", dias_semana: [5, 2] })).status).toBe(201);
    expect(s.escrito()).toMatchObject({ selected_weekdays: ["2", "5"], next_due_date: lima("2027-02-11") });
  });

  it("el 31 empezando en febrero: primero el 28 y luego el 31", async () => {
    const s = await montar("2027-02-10", []);
    await s.guardar({ ...nuevo, frecuencia: "monthly", dia_del_mes: 31 });
    expect(s.escrito()).toMatchObject({ day_of_month: 31, next_due_date: lima("2027-02-28") });
    expect(meses(pago({ sync_id: P.a, ...s.escrito(), created_at: null }), "2027-02-01", 2)).toEqual(["2027-02-28", "2027-03-31"]);
  });

  it("la fecha anual: 15 de abril aunque empiece en febrero", async () => {
    const s = await montar("2027-02-10", []);
    await s.guardar({ ...nuevo, frecuencia: "yearly", mes_anual: 4, dia_anual: 15 });
    expect(s.escrito()).toMatchObject({ yearly_month: 4, yearly_day: 15, next_due_date: lima("2027-04-15") });
  });

  it("lo que no vale no se escribe", async () => {
    const s = await montar("2027-02-10", []);
    for (const [mal, campo] of [
      [{ dia_del_mes: 32 }, "dia_del_mes"],
      [{ frecuencia: "weekly", dias_semana: [] }, "dias_semana"],
      [{ frecuencia: "weekly", dias_semana: [8] }, "dias_semana"],
      [{ frecuencia: "yearly", mes_anual: 2, dia_anual: 30 }, "dia_anual"],
    ] as const)
      expect(await s.guardar({ ...nuevo, ...mal })).toEqual({ status: 400, body: { error: "entrada", campo } });
    expect(s.llamadas).toEqual([]);
  });

  it("sin ninguna fecha antes del fin, la de inicio, como la app", () => {
    expect(firstDueDay(pago({ sync_id: P.a, day_of_month: 31, end_date: lima("2027-02-20") }), "2027-02-10", TZ, 2)).toBe("2027-02-10");
  });
});

describe("PAGO-31 · activar un pago pausado lo lleva a su próxima fecha", () => {
  const pausado = pago({ sync_id: P.a, is_active: false, day_of_month: 10, next_due_date: lima("2026-09-10") });

  it("de septiembre a la primera desde hoy", async () => {
    const s = await montar("2026-12-29", [pausado]);
    await s.guardar({ id: P.a, activo: true });
    expect(s.escrito()).toEqual({ is_active: true, next_due_date: lima("2027-01-10") });
  });
  it("si toca hoy, hoy; si aún no pasó, se queda; una fecha elegida manda", async () => {
    expect(resumedDueDay(pausado, "2026-12-10", TZ, 2)).toBe("2026-12-10");
    expect(resumedDueDay(pausado, "2026-09-01", TZ, 2)).toBe("2026-09-10");
    const s = await montar("2026-12-29", [pausado]);
    await s.guardar({ id: P.a, activo: true, fecha: "2027-03-10" });
    expect(s.escrito()).toEqual({ is_active: true, next_due_date: lima("2027-03-10") });
  });
  it("cambiar otra cosa de un pausado no lo mueve, y pausar tampoco", async () => {
    const s = await montar("2026-12-29", [pausado, pago({ sync_id: P.b, day_of_month: 10, next_due_date: lima("2026-12-10") })]);
    await s.guardar({ id: P.a, nombre: "Otro" });
    expect(s.escrito()).toEqual({ name: "Otro" });
    await s.guardar({ id: P.b, activo: false });
    expect(s.escrito()).toEqual({ is_active: false });
  });
});

describe("PAGO-29 · un pago nuevo empieza hoy o después", () => {
  it("ayer no, hoy sí; al editar, cualquiera", async () => {
    const s = await montar("2026-12-29", [pago({ sync_id: P.a, day_of_month: 15 })]);
    const nuevo = { nombre: "Agua", monto: 40, divisa: "PEN", cuenta: CTA, subcategoria: SUB };
    expect(await s.guardar({ ...nuevo, fecha: "2026-12-01" })).toEqual({ status: 400, body: { error: "entrada", campo: "fecha" } });
    expect(s.llamadas).toEqual([]);
    expect((await s.guardar({ ...nuevo, fecha: "2026-12-29" })).status).toBe(201);
    expect((await s.guardar({ id: P.a, fecha: "2026-12-01" })).status).toBe(200);
  });
});
