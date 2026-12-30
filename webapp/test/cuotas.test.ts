/**
 * Cuotas (lote 5 de la auditoría del 16-dic-2026): los casos de `CuotasCalculoTests`, `CompraEnCuotasLogicTests`,
 * `PrestamoBancoLogicTests`, `PrestamoTerminarLogicTests` y `VentaCuotasLogicTests`, con sus mismos números, y la lectura
 * `/api/cuotas` contra el PostgREST falso.
 *
 * Adelantar cuotas (YAL-606): los casos de `AdelantoParcialLogicTests` (YAL-598), al céntimo.
 *
 * Sin pasar, porque la web no lo hace: la primera cuota según el corte y lo que se guarda al crear o editar, lo que factura
 * la tarjeta, los avisos, el Flujo de caja y la ficha de una persona.
 */
import { beforeAll, describe, expect, it } from "vitest";
import { cicloDe, estadoDeCuenta } from "../src/worker/lecturas/tarjeta";
import {
  adelantadasDe,
  adelanto,
  avanceDePrestamo,
  capitalFacturado,
  cuotaEnPago,
  esAdelantada,
  montoAdelantado,
  pendientes,
  ultimaCuota,
  calendarioDePrestamo,
  centimos,
  cuotasFacturadas,
  cuotasPagadas,
  datosDePrestamo,
  estadoDeCompra,
  faltaDespues,
  fechaDeCuota,
  meses,
  numeroDeCuota,
  otrosCargos,
  pagoAbierto,
  plan,
  resumenDeCompras,
  tcea,
  terminos,
  ventana,
  type CompraLeida,
} from "../src/worker/lecturas/cuotasCalculo";
import { calendarioDeVenta, faltan, modoDe, montos, pendientesDelMes, resumenDeVentas, type VentaLeida } from "../src/worker/lecturas/ventasCuotas";
import type { Cuotas } from "../src/worker/lecturas/cuotas";
import { world, type TestUser, type World } from "./fakes";

// ─── CuotasCalculoTests ────────────────────────────────────────────────────────────────────────────────────────

describe("el cálculo (`CuotasCalculo`)", () => {
  const diezMil = plan(10_000, 0.185, 24)!;

  it("S/ 10,000 a TEA 18.5 % en 24: cuota de 494.88 e interés de 1,877.09", () => {
    expect([diezMil.cuota, diezMil.interes, diezMil.filas.length]).toEqual([494.88, 1877.09, 24]);
  });

  it("la última absorbe el residuo y el saldo queda en cero", () => {
    expect(diezMil.filas.at(-1)).toMatchObject({ cuota: 494.85, saldo: 0 });
    expect(diezMil.filas.reduce((s, f) => s + centimos(f.capital), 0)).toBe(1_000_000);
    expect(diezMil.total).toBe(11_877.09);
  });

  it("en cada fila, la cuota es interés más capital", () => {
    for (const f of plan(3499.9, 0.42, 12)!.filas) expect(centimos(f.cuota)).toBe(centimos(f.interes) + centimos(f.capital));
  });

  it("sin intereses, partes iguales y la última cuadra los céntimos", () => {
    const p = plan(1199.9, 0, 6)!;
    expect(p.filas.map((f) => f.cuota)).toEqual([199.98, 199.98, 199.98, 199.98, 199.98, 200]);
    expect([p.interes, p.total]).toEqual([0, 1199.9]);
  });

  it("con datos que no sirven no hay calendario", () => {
    for (const [m, n] of [[0, 12], [-50, 12], [100, 0], [100, 361], [NaN, 12]] as const) expect(plan(m, 0.1, n)).toBeNull();
  });

  it("la TCEA: la del banco es mayor que la TEA, la calculada vuelve a ella y sin intereses es 0", () => {
    expect(tcea(10_000, 503.2, 24)).toBeCloseTo(0.20528, 3);
    expect(tcea(10_000, 494.88, 24)).toBeCloseTo(0.185, 3);
    expect(tcea(1200, 200, 6)).toBe(0);
  });

  it("los meses son de calendario, no de días, y la fecha conserva el día y cruza el año", () => {
    expect([meses("2026-01-31", "2026-02-01"), meses("2026-12-05", "2027-03-28"), meses("2026-05-05", "2026-04-05")]).toEqual([1, 3, -1]);
    expect([fechaDeCuota(1, "2026-11-05"), fechaDeCuota(3, "2026-11-05")]).toEqual(["2026-11-05", "2027-01-05"]);
  });

  it("un día 31 cae el último de un mes corto y vuelve al 31", () => {
    expect([2, 3, 4].map((n) => fechaDeCuota(n, "2028-01-31"))).toEqual(["2028-02-29", "2028-03-31", "2028-04-30"]);
  });
});

// ─── CompraEnCuotasLogicTests ──────────────────────────────────────────────────────────────────────────────────

describe("una compra con tarjeta (`CompraEnCuotasLogic`)", () => {
  /** Celular de S/ 1,199.90 en 6 sin intereses; la primera se paga el 5 de noviembre. */
  const celular = terminos(-1199.9, 6, null, "2026-11-05")!;

  it("solo un gasto tiene cuotas", () => {
    expect(terminos(500, 3, null, "2026-11-05")).toBeNull();
    expect(terminos(-500, null, null, "2026-11-05")).toBeNull();
    expect(terminos(-500, 3, null, null)).toBeNull();
    expect(terminos(-500, 3, -0.2, "2026-11-05")?.tea).toBe(0);
  });

  it("cuota k de n, por el mes del pago", () => {
    expect(["2026-10-05", "2026-11-05", "2027-02-05", "2027-04-05", "2027-05-05"].map((d) => numeroDeCuota(celular, d))).toEqual([null, 1, 4, 6, null]);
  });

  it("una cuota del día 1 no cuenta en dos meses", () => {
    const t = terminos(-600, 3, null, "2026-12-01")!;
    expect(["2026-11-30", "2026-12-01", "2027-01-31", "2027-02-01", "2027-02-28", "2027-03-01"].map((d) => numeroDeCuota(t, d))).toEqual([null, 1, 2, 3, 3, null]);
    expect(cuotasFacturadas(t, "2026-11-30")).toBe(0);
  });

  it("en curso: por cuál va y cuánto queda", () => {
    expect(estadoDeCompra(celular, "2027-02-01")).toEqual({ tipo: "en_curso", numero: 4, fecha: "2027-02-05", cuota: 199.98, quedan: 399.98 });
  });

  it("por empezar y terminada; el mes de la última sigue en curso aunque ya pasara su día", () => {
    expect(estadoDeCompra(celular, "2026-10-20")).toEqual({ tipo: "por_empezar", fecha: "2026-11-05" });
    expect(estadoDeCompra(celular, "2027-04-06").tipo).toBe("en_curso");
    expect(estadoDeCompra(celular, "2027-05-01").tipo).toBe("terminada");
  });

  const leida = (titulo: string, monto: number, cuotas: number, primerPago: string, fecha: string, extra: Partial<CompraLeida> = {}): CompraLeida => ({
    id: titulo, titulo, tarjetaId: "visa", tarjeta: "Visa", divisa: "PEN", fecha, orden: fecha, terminos: terminos(-monto, cuotas, null, primerPago)!, pagoAbierto: null, ...extra,
  });
  const tres = [leida("Celular", 1000, 10, "2026-11-05", "2026-10-10"), leida("Laptop", 600, 6, "2027-01-05", "2026-12-10"), leida("Zapatillas", 300, 3, "2026-06-05", "2026-05-10")];

  it("suma las cuotas del mes por tarjeta y separa las terminadas", () => {
    const r = resumenDeCompras(tres, "2027-02-01");
    expect(r.terminadas.map((c) => c.titulo)).toEqual(["Zapatillas"]);
    expect(r.este_mes).toEqual([{ divisa: "PEN", importe: 200 }]);
    expect(r.grupos).toMatchObject([{ tarjeta: "Visa", este_mes: 200, por_venir: 1000, compras: [{ titulo: "Laptop" }, { titulo: "Celular" }] }]);
    expect(r.cuantas).toBe(2);
  });

  it("con corte el 20 y pago el 5, el 22 de diciembre ya cuenta la cuota de enero", () => {
    expect(pagoAbierto(20, 5, "2026-12-22")).toBe("2027-01-05");
    expect(pagoAbierto(20, 5, "2026-12-19")).toBe("2026-12-05");
    expect(pagoAbierto(5, 20, "2026-12-05")).toBe("2026-12-20");
    for (const [c, p] of [[null, 5], [20, null], [29, 5], [0, 5]] as const) expect(pagoAbierto(c, p, "2026-12-22")).toBeNull();
    const r = resumenDeCompras([{ ...tres[0]!, pagoAbierto: "2027-01-05" }], "2026-12-22");
    expect(r.grupos[0]).toMatchObject({ este_mes: 100, por_venir: 700, compras: [{ estado: { numero: 3, quedan: 700 } }] });
    // Y el calendario del detalle sigue marcando la de diciembre, como la app.
    expect(r.grupos[0]!.compras[0]!.calendario.slice(0, 3).map((c) => c.estado)).toEqual(["pagada", "este_mes", "por_venir"]);
  });

  it("lo que falta más lo que se paga es el total, en cada mes", () => {
    const t = terminos(-3499.9, 12, 0.42, "2026-11-05")!;
    const p = plan(t.monto, t.tea, t.cuotas)!;
    for (let k = 1; k <= 12; k++) {
      const pagado = p.filas.slice(0, k).reduce((s, f) => s + centimos(f.cuota), 0);
      expect(pagado + centimos(faltaDespues(t, fechaDeCuota(k, t.primerPago)))).toBe(centimos(p.total));
    }
  });
});

// ─── PrestamoBancoLogicTests y PrestamoTerminarLogicTests ──────────────────────────────────────────────────────

describe("un préstamo del banco (`PrestamoBancoLogic`)", () => {
  const prestamo = (cuota = 494.88) => datosDePrestamo(10_000, 0.185, 24, "2027-01-15", cuota)!;

  it("exige monto, cuotas y primer vencimiento", () => {
    expect(datosDePrestamo(null, 0.1, 12, "2027-01-01", 100)).toBeNull();
    expect(datosDePrestamo(1000, 0.1, null, "2027-01-01", 100)).toBeNull();
    expect(datosDePrestamo(1000, 0.1, 12, null, 100)).toBeNull();
    expect(datosDePrestamo(0, 0.1, 12, "2027-01-01", 100)).toBeNull();
  });

  it("las pagadas se leen de la próxima fecha: en pausa no es terminado, y una atrasada sigue pendiente", () => {
    expect(["2027-01-15", "2027-02-15", "2027-08-15", "2029-01-15"].map((d) => cuotasPagadas(prestamo(), d))).toEqual([0, 1, 7, 24]);
  });

  it("lo que debes y el interés que falta", () => {
    expect(avanceDePrestamo(prestamo(), "2027-01-15")).toMatchObject({ debes: 10_000, interes_que_falta: 1877.09, interes_total: 1877.09, actual: 1 });
    const siete = avanceDePrestamo(prestamo(), "2027-08-15")!;
    expect([siete.pagadas, siete.actual]).toEqual([7, 8]);
    expect(siete.debes).toBe(plan(10_000, 0.185, 24)!.filas[6]!.saldo);
    expect(siete.interes_que_falta).toBeLessThan(1877.09);
    expect(avanceDePrestamo(prestamo(), "2029-01-15")).toMatchObject({ debes: 0, interes_que_falta: 0, actual: null });
  });

  it("la cuota del banco: los otros cargos y su calendario", () => {
    expect(otrosCargos(prestamo())).toBe(0);
    expect(otrosCargos(prestamo(503.2))).toBe(8.32);
    const filas = calendarioDePrestamo(prestamo(503.2));
    expect([filas.length, filas[0]!.pago, filas.at(-1)!.pago, filas.at(-1)!.fecha]).toEqual([24, 503.2, 503.17, "2028-12-15"]);
  });

  it("sin intereses, cuotas iguales", () => {
    const d = datosDePrestamo(1200, null, 12, "2027-01-15", 100)!;
    expect([d.tea, plan(d.monto, d.tea, d.cuotas)!.cuota, otrosCargos(d)]).toEqual([0, 100, 0]);
  });

  it("las filas que se ven: dos pagadas, la que toca y la siguiente", () => {
    expect([ventana(24, 0), ventana(24, 8), ventana(24, 24), ventana(3, 1)]).toEqual([[0, 4], [6, 10], [20, 24], [0, 3]]);
  });
});

// ─── VentaCuotasLogicTests ─────────────────────────────────────────────────────────────────────────────────────

describe("las ventas (`VentaCuotasLogic`)", () => {
  const hoy = "2026-12-10";
  const venta = (v: Partial<VentaLeida> = {}): VentaLeida => ({
    id: v.titulo ?? "iphone", titulo: "iPhone 13 de 128 GB", divisa: "PEN", total: 1800, cuotas: 6, primera: "2026-10-15", cobrado: 0, modo: "ingreso", persona: null, cuenta: null, cuenta_id: null, subcategoria: null, vendida: null, ...v,
  });
  const iphone = venta({ cobrado: 600 });
  const bicicleta = venta({ titulo: "Bicicleta", total: 1200, cuotas: 4, primera: "2026-11-05", cobrado: 300 });
  const celular = venta({ titulo: "Celular", total: 900, cuotas: 5, primera: "2026-09-20", cobrado: 460 });
  const una = (v: VentaLeida) => resumenDeVentas([v], hoy);

  it("1 · seis cuotas de 300, del 15 de octubre al 15 de marzo", () => {
    const c = calendarioDeVenta(venta(), hoy);
    expect(c.map((x) => x.monto)).toEqual(Array(6).fill(300));
    expect(c.map((x) => x.fecha)).toEqual(["2026-10-15", "2026-11-15", "2026-12-15", "2027-01-15", "2027-02-15", "2027-03-15"]);
  });

  it("2 · con dos cobradas va por la 3, el 15 de diciembre, y faltan 1,200", () => {
    expect(una(iphone).por_cobrar[0]).toMatchObject({ faltan: 1200, actual: { numero: 3, fecha: "2026-12-15", estado: "por_cobrar" } });
  });

  it("4 · una parte de 150 se queda en la cuota 3", () => {
    const v = venta({ cobrado: 750 });
    expect(calendarioDeVenta(v, hoy)[2]).toMatchObject({ estado: "por_cobrar", cobrado: 150, falta: 150 });
    expect(faltan(v)).toBe(1050);
  });

  it("5 · 1,000 en 3 son 333.33, 333.33 y 333.34", () => {
    expect(montos(1000, 3)).toEqual([333.33, 333.33, 333.34]);
    expect(faltan(venta({ total: 1000, cuotas: 3, cobrado: 666.66 }))).toBe(333.34);
  });

  it("7 · la cuota 2 de la bicicleta lleva 5 días de atraso y sigue en el mes de hoy", () => {
    expect(calendarioDeVenta(bicicleta, hoy).slice(0, 2)).toMatchObject([{ estado: "cobrada" }, { estado: "atrasada", dias: 5, cobrado: 0 }]);
    expect(pendientesDelMes(bicicleta, hoy, hoy).map((c) => c.numero)).toEqual([2]);
    expect(pendientesDelMes(bicicleta, "2026-11-20", hoy)).toEqual([]);
  });

  it("7 · lo que falta de una de un mes anterior también", () => {
    expect(pendientesDelMes(celular, hoy, hoy)).toMatchObject([{ numero: 3, falta: 80, estado: "atrasada" }, { numero: 4, estado: "por_cobrar" }]);
  });

  it("8 y 10 · en diciembre te pagan 860, con 380 atrasados, y te deben 2,540", () => {
    expect(resumenDeVentas([iphone, bicicleta, celular], hoy).resumen).toEqual([{ divisa: "PEN", este_mes: 860, atrasado: 380, falta: 2540 }]);
  });

  it("11 · una sin persona cuenta igual", () => {
    expect(una(bicicleta).resumen).toEqual([{ divisa: "PEN", este_mes: 300, atrasado: 300, falta: 900 }]);
  });

  it("13 · cobrada entera, está terminada y no suma", () => {
    expect(una(venta({ cobrado: 1800 }))).toMatchObject({ resumen: [], por_cobrar: [], cobradas: [{ actual: null, faltan: 0, este_mes: 0 }] });
  });

  it("15 · la del 1 de enero no es de diciembre", () => {
    const v = venta({ total: 600, cuotas: 2, primera: "2027-01-01" });
    expect(una(v).resumen[0]!.este_mes).toBe(0);
    expect(pendientesDelMes(v, "2027-01-15", hoy).map((c) => c.numero)).toEqual([1]);
  });

  it("un valor que no conoce de «cuenta como» es un ingreso", () => {
    expect([null, "loquesea", "repayment"].map(modoDe)).toEqual(["ingreso", "ingreso", "devolucion"]);
  });
});

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/cuotas", () => {
  const ids = new Map<string, string>();
  const id = (n: string) => ids.get(n) ?? ids.set(n, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`).get(n)!;
  let w: World;

  // Hoy es 15 de enero de 2027 en Lima (el reloj de `world`).
  const cuenta = (n: string, o: object = {}) => ({ sync_id: id(n), name: n, currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...o });
  const gasto = (n: string, o: object = {}) => ({
    sync_id: id(n), date: "2026-12-10T15:00:00Z", local_day: "2026-12-10", amount: "-600.0000", note: n, category_ref: id("Compras"), subcategory_ref: null, account_ref: id("Visa"),
    scheduled_payment_ref: null, installment_count: 6, installment_annual_rate: null, installment_first_due_date: "2027-01-05T05:00:00Z", ...o,
  });
  const pago = (n: string, o: object) => ({
    sync_id: id(n), name: n, amount: "100", currency_code: "PEN", transaction_type: "expense", is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1, is_active: true, account_ref: id("BCP"),
    created_at: "2026-10-01T15:00:00Z", next_due_date: null, end_date: null, last_paid_date: null, loan_principal: null, sale_total: null, ...o,
  });
  const prestamoDe = (n: string, proxima: string, o: object = {}) =>
    pago(n, { amount: "503.2000", loan_principal: "10000.0000", loan_annual_rate: "0.18500000", loan_installment_count: 24, loan_first_due_date: "2026-10-20T05:00:00Z", next_due_date: `${proxima}T05:00:00Z`, end_date: "2028-09-20T05:00:00Z", day_of_month: 20, ...o });
  const enlace = (n: string, a: string, importe: number, dia: string) => gasto(n, { amount: importe, installment_count: null, account_ref: id("BCP"), scheduled_payment_ref: id(a), date: `${dia}T15:00:00Z`, local_day: dia });

  const sembrar = (s: World["supabase"], u: TestUser) => {
    s.seed("user_preferences", u, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
    s.seed("categories", u, [{ sync_id: id("Compras"), name: "Compras", is_income: false, is_visible: true, sort_order: 0 }]);
    s.seed("accounts", u, [
      cuenta("Visa", { credit_card_statement_day: 10, credit_card_payment_day: 5 }),
      cuenta("Visa dólares", { currency_code: "USD", parent_account_id: id("Visa") }),
      cuenta("Oh!"),
      cuenta("BCP", { type: "Cuenta corriente" }),
    ]);
    s.seed("tx_items", u, [
      gasto("Laptop"),
      gasto("Viaje", { account_ref: id("Visa dólares") }),
      gasto("Cama", { account_ref: id("Oh!"), note: "  " }),
      gasto("Vieja", { installment_first_due_date: "2026-03-05T05:00:00Z" }),
      gasto("Borrada", { deleted: true }),
      gasto("De una cuenta corriente", { account_ref: id("BCP") }),
      gasto("Sin cuotas", { installment_count: null }),
      enlace("cobro 1", "Bicicleta", 300, "2026-12-05"),
      enlace("cobro 2", "Bicicleta", 100, "2027-01-06"),
      enlace("cuota de enero", "Adelantado", -503.2, "2027-01-10"),
    ]);
    s.seed("scheduled_payments", u, [
      prestamoDe("En marcha", "2027-01-20"),
      prestamoDe("Adelantado", "2027-01-20"),
      prestamoDe("Saltado", "2027-01-20", { skipped_dates_raw: "2027-01-20" }),
      prestamoDe("Pausado", "2026-12-20", { is_active: false }),
      prestamoDe("Terminado", "2028-10-20", { is_active: false, last_paid_date: "2026-12-30T05:00:00Z" }),
      pago("Netflix", {}),
      pago("Bicicleta", { sale_total: "1200.0000", sale_installment_count: 4, sale_first_due_date: "2026-12-05T05:00:00Z", sale_counts_as: "repayment", sale_person_zone_id: "SplitGroup-diego", created_at: "2026-12-01T15:00:00Z" }),
    ]);
  };
  const entrar = async () => {
    const m = await world();
    const ana = m.supabase.addUser({ email: "ana@yala.test" });
    sembrar(m.supabase, ana);
    await m.socialLogin(ana);
    return m;
  };
  const pedir = async (m: World) => (await (await m.browser.request("/api/cuotas")).json()) as Cuotas;
  beforeAll(async () => {
    w = await entrar();
  });

  it("solo los gastos con cuotas de una tarjeta, por tarjeta, cada una con su pago abierto", async () => {
    const { compras, hoy } = await pedir(w);
    expect(hoy).toBe("2027-01-15");
    // Visa cerró el 10 de enero y se paga el 5 de febrero: va por la 2. Su línea en dólares usa los mismos días. Oh! no los
    // tiene y cuenta enero.
    expect(compras!.grupos.map((g) => [g.tarjeta, g.divisa, g.este_mes, g.compras.map((c) => [c.titulo, c.estado.tipo === "en_curso" && c.estado.numero])])).toEqual([
      ["Oh!", "PEN", 100, [["Compras", 1]]],
      ["Visa", "PEN", 100, [["Laptop", 2]]],
      ["Visa dólares", "USD", 100, [["Viaje", 2]]],
    ]);
    expect(compras!.este_mes).toEqual([{ divisa: "PEN", importe: 200 }, { divisa: "USD", importe: 100 }]);
    expect(compras!.terminadas.map((c) => c.titulo)).toEqual(["Vieja"]);
  });

  it("los préstamos: la próxima se salta lo pagado y lo saltado, y los terminados van al final", async () => {
    const { prestamos } = await pedir(w);
    expect(prestamos!.map((p) => [p.nombre, p.estado, p.pagadas, p.proxima])).toEqual([
      ["Pausado", "pausado", 2, { numero: 3, fecha: "2026-12-20" }],
      ["En marcha", "activo", 3, { numero: 4, fecha: "2027-01-20" }],
      ["Adelantado", "activo", 3, { numero: 5, fecha: "2027-02-20" }],
      ["Saltado", "activo", 3, { numero: 5, fecha: "2027-02-20" }],
      ["Terminado", "terminado", 24, null],
    ]);
    expect(prestamos![1]).toMatchObject({ cuota: 503.2, otros_cargos: 8.32, pagado: 1509.6, cuenta: "BCP", termina: "2028-09-20" });
    expect(prestamos![1]!.calendario).toHaveLength(24);
    expect(prestamos![4]!.terminado).toBe("2026-12-30");
  });

  it("las ventas: lo cobrado son los registros enlazados", async () => {
    const { ventas } = await pedir(w);
    expect(ventas!.resumen).toEqual([{ divisa: "PEN", este_mes: 200, atrasado: 200, falta: 800 }]);
    expect(ventas!.por_cobrar).toMatchObject([{ titulo: "Bicicleta", cobrado: 400, modo: "devolucion", persona: "SplitGroup-diego", vendida: "2026-12-01", cuenta: "BCP", actual: { numero: 2, dias: 10, cobrado: 100 } }]);
  });

  /** Las lecturas que piden una de estas columnas fallan, como cuando la nube no la tiene. */
  const sinColumnas = (m: World, ...faltan: string[]) => {
    const { tables, calls } = m.supabase;
    const get = tables.get.bind(tables);
    tables.get = (tabla) => {
      if (faltan.some((f) => calls.at(-1)!.search.includes(f))) throw new Error("400");
      return get(tabla);
    };
  };

  it("si a la nube le falta una columna, lo demás sale", async () => {
    const m = await entrar();
    sinColumnas(m, "loan_principal");
    const r = await pedir(m);
    expect(r.prestamos).toBeNull();
    expect([r.compras!.cuantas, r.ventas!.por_cobrar.length]).toEqual([3, 1]);
  });

  it("sin el día de corte, las compras cuentan con el mes de hoy", async () => {
    const m = await entrar();
    sinColumnas(m, "credit_card_statement_day");
    const visa = (await pedir(m)).compras!.grupos.find((g) => g.tarjeta === "Visa")!;
    expect(visa.compras[0]!.estado).toMatchObject({ numero: 1 });
  });

  it("si no se puede leer nada, contesta un error", async () => {
    const m = await entrar();
    sinColumnas(m, "installment_count", "loan_principal", "sale_total");
    expect((await m.browser.request("/api/cuotas")).status).toBe(503);
  });

  it("una cuenta sin nada: tres partes vacías; y «solo Grupos», un 409", async () => {
    const m = await world();
    await m.socialLogin(m.supabase.addUser({ email: "nadie@yala.test" }));
    expect(await pedir(m)).toMatchObject({ compras: { cuantas: 0, grupos: [], terminadas: [] }, prestamos: [], ventas: { resumen: [], por_cobrar: [], cobradas: [] } });
    const g = await world();
    await g.socialLogin(g.supabase.addUser({ email: "grupos@yala.test", kind: "groups_only" }));
    expect((await g.browser.request("/api/cuotas")).status).toBe(409);
  });
});

// ─── Adelantar cuotas (`AdelantoParcialLogicTests`, YAL-598) ─────────────────────────────────────────────────────

describe("adelantar cuotas (`CompraEnCuotasLogic`, YAL-606)", () => {
  /** La laptop de 6,000 en 12 cuotas a TEA 45 %: primera cuota el 5 de noviembre. */
  const laptop = (adelantadas = 0, tea = 0.45) => terminos(-6000, 12, tea, "2026-11-05", adelantadas)!;
  /** El 23 de diciembre, con corte el 20 y pago el 5, el pago abierto es el del 5 de enero: ahí se cobra la cuota 3. */
  const referencia = "2027-01-05";
  const c = (v: number) => centimos(v);
  const p = plan(6000, 0.45, 12)!;

  it("se pueden adelantar las que vienen después del pago abierto", () => {
    expect(pendientes(laptop(), referencia)).toBe(9);
    expect(pendientes(laptop(2), referencia)).toBe(7);
    expect(pendientes(laptop(9), referencia)).toBe(0);
  });

  it("adelantar una paga el capital de la última y ahorra su interés", () => {
    const a = adelanto(laptop(), 1, referencia)!;
    expect(c(a.pagas_ahora)).toBe(c(p.filas[11]!.capital));
    expect(c(a.interes_ahorrado)).toBe(c(p.filas[11]!.interes));
    expect(a.interes_ahorrado).toBeGreaterThan(0);
    expect(a.quedan).toBe(8);
    // La última pasa a ser la 11, la de septiembre.
    expect(a.nueva_ultima).toBe("2027-09-05");
  });

  it("adelantar varias suma las últimas y acumula sobre lo ya adelantado", () => {
    // Con 2 ya adelantadas (11 y 12), las tres siguientes desde el final son la 8, la 9 y la 10.
    const a = adelanto(laptop(2), 3, referencia)!;
    const filas = p.filas.slice(7, 10);
    expect(c(a.pagas_ahora)).toBe(filas.reduce((s, f) => s + c(f.capital), 0));
    expect(c(a.interes_ahorrado)).toBe(filas.reduce((s, f) => s + c(f.interes), 0));
    expect(a.quedan).toBe(4);
    expect(ultimaCuota(laptop(5))).toBe(7);
    expect(a.nueva_ultima).toBe("2027-05-05");
  });

  it("adelantar todas las pendientes deja la compra terminando en el pago abierto", () => {
    const a = adelanto(laptop(), 9, referencia)!;
    expect(a.quedan).toBe(0);
    expect(a.nueva_ultima).toBe(referencia);
    // Pasado el mes de su última cuota, terminada.
    expect(estadoDeCompra(laptop(9), "2027-02-10")).toEqual({ tipo: "terminada" });
  });

  it("una compra que aún no empieza se adelanta entera: sin cuotas por pagar y el monto exacto", () => {
    const t = terminos(-6399, 12, 0, "2027-02-05")!;
    expect(pendientes(t, referencia)).toBe(12);
    const a = adelanto(t, 12, referencia)!;
    expect(a.quedan).toBe(0);
    expect(a.nueva_ultima).toBeNull();
    expect(c(a.pagas_ahora)).toBe(c(6399));
    const despues = terminos(-6399, 12, 0, "2027-02-05", 12)!;
    expect(montoAdelantado(despues)).toBe(6399);
    expect(capitalFacturado(despues, referencia)).toBe(6399);
    expect(estadoDeCompra(despues, "2026-12-23")).toEqual({ tipo: "terminada" });
  });

  it("al céntimo: lo adelantado más lo cobrado en su mes es el monto", () => {
    // 100 en 3 sin intereses: 33.33, 33.33 y 33.34; la última absorbe el residuo.
    const t0 = terminos(-100, 3, 0, "2027-01-05")!;
    const p3 = plan(100, 0, 3)!;
    const a1 = adelanto(t0, 1, referencia)!;
    expect(c(a1.pagas_ahora)).toBe(c(p3.filas[2]!.capital));
    expect(a1.pagas_ahora).toBe(33.34);
    const a2 = adelanto(terminos(-100, 3, 0, "2027-01-05", 1)!, 1, referencia)!;
    const t2 = terminos(-100, 3, 0, "2027-01-05", 2)!;
    expect(c(montoAdelantado(t2))).toBe(c(a1.pagas_ahora) + c(a2.pagas_ahora));
    expect(c(montoAdelantado(t2)) + c(p3.filas[0]!.capital)).toBe(c(100));
    expect(capitalFacturado(t2, referencia)).toBe(100);
  });

  it("fuera de 1…pendientes no se adelanta", () => {
    expect(adelanto(laptop(), 0, referencia)).toBeNull();
    expect(adelanto(laptop(), -1, referencia)).toBeNull();
    expect(adelanto(laptop(), 1.5, referencia)).toBeNull();
    expect(adelanto(laptop(), 10, referencia)).toBeNull();
    expect(adelanto(laptop(9), 1, referencia)).toBeNull();
    expect(adelanto(laptop(), 9, referencia)).not.toBeNull();
  });

  it("lo guardado se acota; nulo o 0 es sin adelanto, como antes", () => {
    expect(adelantadasDe(laptop(20))).toBe(12);
    expect(adelantadasDe(laptop(-3))).toBe(0);
    expect(adelantadasDe(terminos(-6000, 6, null, "2026-11-05", 9)!)).toBe(6);
    expect(adelantadasDe(terminos(-6000, 6, null, "2026-11-05", null)!)).toBe(0);
    // Sin adelanto, las condiciones son las de siempre, sin la clave.
    expect(terminos(-6000, 6, null, "2026-11-05", 0)).toEqual(terminos(-6000, 6, null, "2026-11-05"));
    expect("adelantadas" in terminos(-6000, 6, null, "2026-11-05", null)!).toBe(false);
    // Sin adelanto, todo da lo mismo que antes.
    expect(faltaDespues(laptop(0), referencia)).toBe(faltaDespues(terminos(-6000, 12, 0.45, "2026-11-05")!, referencia));
  });

  it("en el calendario las adelantadas se marcan y no se cobran en su mes", () => {
    const t = laptop(2);
    expect([10, 11, 12, 13].map((k) => esAdelantada(t, k))).toEqual([false, true, true, false]);
    expect(numeroDeCuota(t, "2027-08-05")).toBe(10);
    expect(numeroDeCuota(t, "2027-09-05")).toBeNull();
    expect(cuotaEnPago(t, "2027-10-05")).toBe(0);
    // El mes de la cuota 11 ya no tiene cuota: la compra terminó en agosto.
    expect(estadoDeCompra(t, "2027-09-10")).toEqual({ tipo: "terminada" });
  });

  it("lo que falta no cuenta las adelantadas", () => {
    const esperado = p.filas.slice(3, 10).reduce((s, f) => s + c(f.cuota), 0);
    expect(c(faltaDespues(laptop(2), referencia))).toBe(esperado);
  });

  it("lo adelantado pasa a lo facturado de la tarjeta: 2 de 533.25 suben el capital facturado en 1,066.50", () => {
    // La laptop de S/ 6,399 en 12 sin intereses, primera el 5 de enero: hasta el pago de enero se factura la cuota 1.
    const sin = terminos(-6399, 12, 0, "2027-01-05")!;
    const con = terminos(-6399, 12, 0, "2027-01-05", 2)!;
    expect(capitalFacturado(sin, "2027-01-05")).toBe(533.25);
    expect(capitalFacturado(con, "2027-01-05")).toBe(1599.75);
    expect(cuotasFacturadas(con, "2027-01-05")).toBe(3);
    // La cuota de febrero no cambia.
    expect(cuotaEnPago(con, "2027-02-05")).toBe(533.25);
    expect(c(faltaDespues(sin, "2027-01-05")) - c(faltaDespues(con, "2027-01-05"))).toBe(c(1066.5));
  });

  it("el estado de cuenta: lo adelantado pasa a «Pagas en el corte» y lo que debes no cambia (`estadoDeCuenta_loAdelantadoPasaALoFacturado`)", () => {
    const hoy = "2026-12-23";
    const ciclo = cicloDe(20, 5, hoy)!;
    const estado = (adelantadas: number) =>
      estadoDeCuenta(
        [
          { dia: "2026-11-25", importe: -6399, ajuste: false, cuotas: terminos(-6399, 12, 0, "2027-01-05", adelantadas) },
          { dia: "2026-12-10", importe: -300, ajuste: false },
          { dia: "2026-12-22", importe: -150, ajuste: false },
        ],
        ciclo,
        hoy,
      );
    const antes = estado(0);
    const despues = estado(2);
    expect(antes.facturado).toBe(833.25);
    expect(despues.facturado).toBe(1899.75);
    expect(despues.deuda).toBe(antes.deuda);
    expect(c(antes.en_cuotas) - c(despues.en_cuotas)).toBe(c(1066.5));
    expect(despues.proximo_corte).toBe(antes.proximo_corte);
    expect(c(despues.facturado) + c(despues.proximo_corte) + c(despues.en_cuotas)).toBe(c(despues.deuda));
  });
});
