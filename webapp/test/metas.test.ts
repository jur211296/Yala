/**
 * Metas (lote 13 de la auditoría del 16-dic-2026): los casos de `MetasCalculoTests` y `MetasEntradasTests`
 * (YalaTests/Metas24/), con sus mismos céntimos y sus fechas en Lima, la lectura `/api/metas` contra el PostgREST falso
 * —también sin el permiso de la tabla—, y la dirección `/metas`.
 *
 * Sin pasar, porque la web no lo hace: crear, editar, Agregar, Retirar, Usar, responder «¿de qué meta salen?» y registrar
 * el interés (`MetasServicioTests`), la sincronización (`MetasNubeSyncTests`, `MetasSubidaSinTablaTests`) y la línea
 * «Para metas» del Flujo de caja (`MetasEnFlujoTests`), que no está en la web.
 */
import { beforeAll, describe, expect, it } from "vitest";
import {
  baja,
  descuento,
  entradas,
  estado,
  interesDelMes,
  interesHastaVencer,
  llegas,
  metaDeUso,
  esUso,
  necesitasAlMes,
  paraMetas,
  repartoDeInteres,
  ritmo,
  sinAsignar,
  tasaDeAhorro,
  tasaMensual,
  usos,
  INTERES,
  USO,
  type Ajuste,
  type Fila,
  type Meta,
} from "../src/worker/lecturas/metasCalculo";
import { ajustesDe, cuentasDe, inicialDe, type Metas } from "../src/worker/lecturas/metas";
import { escribirDireccion, isPlan, leerDireccion, segmentOf, sideOf, tabOf, FULL_CLOUD } from "../src/client/app/navegacion";
import { world, type TestUser, type World } from "./fakes";

const TZ = "America/Lima";
/** Un instante en Lima (UTC−5, sin horario de verano). */
const date = (y: number, m: number, d: number, h = 12, min = 0, s = 0) => Date.UTC(y, m - 1, d, h + 5, min, s);

// ─── MetasCalculoTests ─────────────────────────────────────────────────────────────────────────────────────────

describe("el cálculo (`MetasCalculoTests`)", () => {
  const ahorros = "00000000-0000-0000-0000-00000000a001";
  const dolares = "00000000-0000-0000-0000-00000000a002";
  const viajeID = "00000000-0000-0000-0000-00000000b001";
  const fondoID = "00000000-0000-0000-0000-00000000b002";

  const meta = (id: string, objetivo: number, mensual: number, o: Partial<Meta> = {}): Meta => ({
    id, objetivo, montoMensual: mensual, cuentas: [ahorros], creada: date(2026, 1, 1, 0), inicial: {}, ajustes: [], ...o,
  });
  const ajuste = (tipo: Ajuste["tipo"], monto: number, fecha: number, cuenta = ahorros): Ajuste => ({ tipo, cuenta, monto, fecha });

  // Criterio 7: lo que entra llena la meta sin otro registro.
  it("un ingreso a la cuenta sube la meta por su monto del mes", () => {
    const e = estado([meta(viajeID, 600_000, 30_000)], [{ cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1) }], TZ);
    expect(e.total(viajeID)).toBe(30_000);
    expect(sinAsignar(200_000, ahorros, e)).toBe(170_000);
  });

  it("un ingreso a otra cuenta no llena la meta", () => {
    const e = estado([meta(viajeID, 600_000, 30_000)], [{ cuenta: dolares, monto: 200_000, fecha: date(2026, 3, 1) }], TZ);
    expect(e.total(viajeID)).toBe(0);
  });

  it("el monto es al mes: el segundo ingreso completa lo que falta y el tercero ya no aparta", () => {
    const e = estado(
      [meta(viajeID, 600_000, 30_000)],
      [
        { cuenta: ahorros, monto: 10_000, fecha: date(2026, 3, 1) },
        { cuenta: ahorros, monto: 50_000, fecha: date(2026, 3, 15) },
        { cuenta: ahorros, monto: 50_000, fecha: date(2026, 3, 30) },
      ],
      TZ,
    );
    expect(e.total(viajeID)).toBe(30_000);
    expect(e.repartido(viajeID, "2026-03")).toBe(30_000);
  });

  it("cada mes vuelve a apartar su monto", () => {
    const e = estado(
      [meta(viajeID, 600_000, 30_000)],
      [
        { cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1) },
        { cuenta: ahorros, monto: 200_000, fecha: date(2026, 4, 1) },
      ],
      TZ,
    );
    expect(e.total(viajeID)).toBe(60_000);
  });

  it("si entra menos que la suma, reparte en el orden de la lista", () => {
    const e = estado([meta(viajeID, 600_000, 30_000), meta(fondoID, 600_000, 30_000)], [{ cuenta: ahorros, monto: 40_000, fecha: date(2026, 3, 1) }], TZ);
    expect([e.total(viajeID), e.total(fondoID), sinAsignar(40_000, ahorros, e)]).toEqual([30_000, 10_000, 0]);
  });

  it("una meta cumplida deja de apartar y no se pasa del objetivo", () => {
    const e = estado([meta(viajeID, 50_000, 30_000, { inicial: { [ahorros]: 40_000 } })], [{ cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1) }], TZ);
    expect(e.total(viajeID)).toBe(50_000);
  });

  it("un ingreso anterior a la meta no la llena: ya está en su apartado inicial", () => {
    const viaje = meta(viajeID, 600_000, 30_000, { creada: date(2026, 3, 10), inicial: { [ahorros]: 100_000 } });
    const e = estado([viaje], [{ cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 5) }], TZ);
    expect(e.total(viajeID)).toBe(100_000);
  });

  it("una meta con dos cuentas se llena con las dos y respeta el monto del mes", () => {
    const e = estado(
      [meta(viajeID, 600_000, 30_000, { cuentas: [ahorros, dolares] })],
      [
        { cuenta: ahorros, monto: 20_000, fecha: date(2026, 3, 1) },
        { cuenta: dolares, monto: 20_000, fecha: date(2026, 3, 2) },
      ],
      TZ,
    );
    expect([e.apartadoEn(viajeID, ahorros), e.apartadoEn(viajeID, dolares)]).toEqual([20_000, 10_000]);
  });

  it("una cuenta en otra divisa aparta en la divisa de la cuenta, hasta el objetivo convertido", () => {
    // Meta en soles, cuenta en dólares a 3.75: le faltan S/ 37.50, que son US$ 10.00.
    const viaje = meta(viajeID, 3_750, 100_000, { cuentas: [dolares], factor: { [dolares]: 3.75 } });
    const e = estado([viaje], [{ cuenta: dolares, monto: 50_000, fecha: date(2026, 3, 1) }], TZ);
    expect(e.apartadoEn(viajeID, dolares)).toBe(1_000);
    expect(e.total(viajeID, { [dolares]: 3.75 })).toBe(3_750);
  });

  // Criterio 12: el día 1 a medianoche cae en un solo mes.
  it("un ingreso del día 1 a medianoche cuenta solo en su mes", () => {
    const e = estado(
      [meta(viajeID, 600_000, 30_000)],
      [
        { cuenta: ahorros, monto: 30_000, fecha: date(2026, 3, 31, 23, 59, 59) },
        { cuenta: ahorros, monto: 30_000, fecha: date(2026, 4, 1, 0, 0, 0) },
      ],
      TZ,
    );
    expect([e.repartido(viajeID, "2026-03"), e.repartido(viajeID, "2026-04"), e.total(viajeID)]).toEqual([30_000, 30_000, 60_000]);
  });

  // Agregar, Retirar y Usar (criterio 9).
  it("usar 380 baja la meta 380", () => {
    const e = estado([meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 100_000 }, ajustes: [ajuste("usar", -38_000, date(2026, 3, 5))] })], [], TZ);
    expect(e.total(viajeID)).toBe(62_000);
  });

  it("retirar libera a lo sin asignar sin mover el saldo", () => {
    const e = estado([meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 100_000 }, ajustes: [ajuste("retirar", -40_000, date(2026, 3, 5))] })], [], TZ);
    expect(sinAsignar(150_000, ahorros, e)).toBe(90_000);
  });

  it("tras usar, el siguiente ingreso vuelve a llenar hasta el objetivo", () => {
    const viaje = meta(viajeID, 100_000, 50_000, { inicial: { [ahorros]: 100_000 }, ajustes: [ajuste("usar", -30_000, date(2026, 3, 5))] });
    const e = estado([viaje], [{ cuenta: ahorros, monto: 80_000, fecha: date(2026, 3, 6) }], TZ);
    expect(e.total(viajeID)).toBe(100_000);
  });

  // La cuenta que baja.
  it("si lo sin asignar alcanza, no pregunta", () => {
    const viaje = meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 100_000 } });
    expect(baja(100_000, ahorros, [viaje], estado([viaje], [], TZ))).toBeNull();
  });

  it("si la cuenta queda por debajo, pregunta cuánto y de qué metas", () => {
    const viaje = meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 100_000 } });
    const fondo = meta(fondoID, 600_000, 0, { inicial: { [ahorros]: 50_000 } });
    const e = estado([viaje, fondo], [], TZ);
    const b = baja(120_000, ahorros, [viaje, fondo], e)!;
    expect([b.faltan, b.metas]).toEqual([30_000, [viajeID, fondoID]]);
    expect(descuento(fondoID, b, e)).toBe(30_000);
  });

  it("el descuento nunca es más de lo que la meta tiene en esa cuenta", () => {
    const viaje = meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 10_000 } });
    const e = estado([viaje], [], TZ);
    expect(descuento(viajeID, baja(0, ahorros, [viaje], e)!, e)).toBe(10_000);
  });

  // Interés (criterio 10: proyectar no cambia ningún saldo).
  it("una TREA del 4.5 % da una TEM de 0.367 %", () => {
    expect(Math.abs(tasaMensual(0.045) - 0.0036748)).toBeLessThan(0.0000005);
    expect([tasaMensual(0), tasaMensual(Number.NaN)]).toEqual([0, 0]);
  });

  it("el interés del mes es solo un número: el saldo y las metas no cambian", () => {
    const viaje = meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 100_000 } });
    const antes = estado([viaje], [], TZ);
    expect(interesDelMes(1_000_000, 0.045)).toBe(3_675);
    expect(estado([viaje], [], TZ)).toEqual(antes);
  });

  it("un depósito a plazo usa el año de 360 días", () => {
    // 10,000 a TREA 6 % por 180 días: 10,000 × (1.06^0.5 − 1) = 295.63.
    expect(interesHastaVencer(1_000_000, 0.06, date(2026, 1, 1), date(2026, 6, 30), TZ)).toBe(29_563);
  });

  it("el interés registrado se reparte por proporción y cuadra al céntimo", () => {
    const viaje = meta(viajeID, 600_000, 0, { inicial: { [ahorros]: 100_000 } });
    const fondo = meta(fondoID, 600_000, 0, { inicial: { [ahorros]: 200_000 } });
    // Saldo 400,000: un 75 % está en metas. 1,001 céntimos × 0,75 = 751; 1/3 y 2/3.
    const r = repartoDeInteres(1_001, 400_000, ahorros, [viajeID, fondoID], estado([viaje, fondo], [], TZ));
    expect([r[viajeID], r[fondoID], r[viajeID]! + r[fondoID]!]).toEqual([250, 501, 751]);
  });

  // Cuándo llegas.
  it("llegas, sin interés, es lo que falta entre el ritmo", () => {
    expect(llegas(100_000, 400_000, 100_000, 0, date(2026, 1, 15), TZ)).toBe("2026-04");
  });

  it("llegas, con interés, llega antes o igual", () => {
    const sin = llegas(100_000, 1_000_000, 50_000, 0, date(2026, 1, 15), TZ)!;
    const con = llegas(100_000, 1_000_000, 50_000, 0.01, date(2026, 1, 15), TZ)!;
    expect(con < sin).toBe(true);
  });

  it("sin ritmo ni interés no llega", () => {
    expect(llegas(0, 100_000, 0, 0, date(2026, 1, 15), TZ)).toBeNull();
  });

  it("necesitas al mes redondea hacia arriba", () => {
    // Faltan 1,000.00 en 3 meses: 333.34 al mes.
    expect(necesitasAlMes(0, 100_000, date(2026, 4, 10), date(2026, 1, 15), TZ)).toBe(33_334);
  });

  it("el ritmo promedia los tres meses completos anteriores", () => {
    const viaje = meta(viajeID, 10_000_000, 30_000, { creada: date(2025, 12, 1) });
    const e = estado(
      [viaje],
      [1, 2, 3, 4].map((m) => ({ cuenta: ahorros, monto: 30_000, fecha: date(2026, m, 5) })),
      TZ,
    );
    // Hoy 20-abr: cuentan ene, feb y mar (abril no está completo).
    expect(ritmo(viaje, e, date(2026, 4, 20), TZ)).toBe(30_000);
  });

  // «Para metas» del Flujo de caja.
  it("para metas, en el mes en curso, es lo que falta repartir", () => {
    const viaje = meta(viajeID, 600_000, 30_000);
    const e = estado([viaje], [{ cuenta: ahorros, monto: 10_000, fecha: date(2026, 3, 1) }], TZ);
    expect(paraMetas("2026-03", [viaje], e, date(2026, 3, 10), TZ)).toBe(20_000);
  });

  it("para metas, en meses futuros, para cuando la meta llega", () => {
    // Lleva 540,000 de 600,000: marzo aparta 30,000, abril los 30,000 que faltan y mayo ya nada.
    const viaje = meta(viajeID, 600_000, 30_000, { inicial: { [ahorros]: 540_000 } });
    const e = estado([viaje], [], TZ);
    const hoy = date(2026, 3, 31);
    expect(["2026-03", "2026-04", "2026-05"].map((m) => paraMetas(m, [viaje], e, hoy, TZ))).toEqual([30_000, 30_000, 0]);
  });

  it("para metas, en un mes pasado, es lo que se repartió", () => {
    const viaje = meta(viajeID, 600_000, 30_000);
    const e = estado([viaje], [{ cuenta: ahorros, monto: 10_000, fecha: date(2026, 2, 1) }], TZ);
    expect(paraMetas("2026-02", [viaje], e, date(2026, 3, 10), TZ)).toBe(10_000);
  });

  it("la tasa de ahorro es lo apartado entre lo que entró", () => {
    const viaje = meta(viajeID, 600_000, 30_000);
    const e = estado([viaje], [{ cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1) }], TZ);
    expect(tasaDeAhorro("2026-03", [viaje], e, 300_000)).toBe(0.1);
    expect(tasaDeAhorro("2026-03", [viaje], e, 0)).toBeNull();
  });
});

// ─── MetasEntradasTests ────────────────────────────────────────────────────────────────────────────────────────

describe("lo que entra y los usos (`MetasEntradasTests`)", () => {
  const ahorros = "00000000-0000-0000-0000-00000000c001";
  const otra = "00000000-0000-0000-0000-00000000c002";
  const viajes = "00000000-0000-0000-0000-00000000c003";
  const metaID = "00000000-0000-0000-0000-00000000d001";
  const dia = 1_790_000_000_000;

  const fila = (cuenta: string | null, monto: number, o: Partial<Fila> = {}): Fila => ({
    cuenta, monto, fecha: dia, creado: dia, esIngreso: true, tipoAjuste: null, parTransferencia: null, metaRef: null, ...o,
  });
  const de = (filas: Fila[]) => entradas(filas, new Set([ahorros, viajes]), dia);

  it("un ingreso en una cuenta de metas entra, en céntimos", () => {
    const r = de([fila(ahorros, 2_000.55)]);
    expect(r.map((x) => [x.monto, x.cuenta])).toEqual([[200_055, ahorros]]);
  });

  it("un ingreso en otra cuenta, un gasto y lo futuro no entran", () => {
    expect(de([fila(otra, 500), fila(ahorros, -80, { esIngreso: false }), fila(ahorros, 300, { fecha: dia + 1000 })])).toEqual([]);
  });

  it("el saldo inicial, el ajuste y el interés registrado no se reparten", () => {
    expect(de([fila(ahorros, 9_000, { tipoAjuste: "initial_balance" }), fila(ahorros, 50, { tipoAjuste: "adjustment" }), fila(ahorros, 25, { metaRef: INTERES })])).toEqual([]);
  });

  it("mudar tu sueldo a la cuenta de ahorros entra", () => {
    const r = de([fila(otra, -1_000, { esIngreso: false, tipoAjuste: "transfer", parTransferencia: "p1" }), fila(ahorros, 1_000, { tipoAjuste: "transfer", parTransferencia: "p1" })]);
    expect(r.map((x) => x.monto)).toEqual([100_000]);
  });

  it("el dinero entre dos cuentas de metas no es dinero nuevo", () => {
    expect(de([fila(viajes, -400, { esIngreso: false, tipoAjuste: "transfer", parTransferencia: "p2" }), fila(ahorros, 400, { tipoAjuste: "transfer", parTransferencia: "p2" })])).toEqual([]);
  });

  it("una transferencia sin par no se reparte", () => {
    expect(de([fila(ahorros, 400, { tipoAjuste: "transfer" })])).toEqual([]);
  });

  const metaDe = (cuentas: string[]): Meta => ({ id: metaID, objetivo: 300_000, montoMensual: 30_000, cuentas, creada: dia });

  it("un uso de 380 es un ajuste negativo en su cuenta", () => {
    const u = usos([fila(ahorros, -380, { esIngreso: false, metaRef: `${USO}${metaID.toUpperCase()}` })], [metaDe([ahorros])], dia);
    expect(u.get(metaID)?.[0]).toEqual({ tipo: "usar", monto: -38_000, cuenta: ahorros, fecha: dia });
  });

  it("un uso en una cuenta que no es de la meta, o futuro, no la baja", () => {
    const ref = `${USO}${metaID}`;
    const u = usos([fila(otra, -380, { esIngreso: false, metaRef: ref }), fila(ahorros, -100, { esIngreso: false, metaRef: ref, fecha: dia + 60_000 })], [metaDe([ahorros])], dia);
    expect(u.get(metaID)).toBeUndefined();
  });

  it("meta_ref distingue uso e interés", () => {
    expect(metaDeUso(`${USO}${metaID.toUpperCase()}`)).toBe(metaID);
    expect([esUso(`${USO}${metaID}`), esUso(INTERES), esUso(null)]).toEqual([true, false, false]);
    expect(metaDeUso("uso:no-es-un-uuid")).toBeNull();
  });
});

// ─── Lo que guarda la meta ─────────────────────────────────────────────────────────────────────────────────────

describe("los campos de texto de la meta (`SavingsGoal`)", () => {
  const a = "0E3C1B2A-0000-4000-8000-000000000001";
  it("las cuentas, en su orden, sin repetir y en minúsculas", () => {
    expect(cuentasDe(`${a}, ${a},nada,0E3C1B2A-0000-4000-8000-000000000002`)).toEqual([a.toLowerCase(), "0e3c1b2a-0000-4000-8000-000000000002"]);
    expect(cuentasDe(null)).toEqual([]);
  });
  it("el apartado inicial y los movimientos; uno ilegible deja la lista vacía", () => {
    expect(inicialDe(`{"${a}":12345}`)).toEqual({ [a.toLowerCase()]: 12_345 });
    expect(inicialDe("roto")).toEqual({});
    expect(ajustesDe(`[{"tipo":"agregar","cuenta":"${a}","monto":5000,"fecha":1790000000}]`)).toEqual([{ tipo: "agregar", cuenta: a.toLowerCase(), monto: 5_000, fecha: 1_790_000_000_000 }]);
    expect(ajustesDe(`[{"tipo":"agregar","cuenta":"${a}","monto":5000,"fecha":1790000000},{"tipo":"otro"}]`)).toEqual([]);
  });
});

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/metas", () => {
  const ids = new Map<string, string>();
  const id = (n: string) => ids.get(n) ?? ids.set(n, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`).get(n)!;

  // Hoy es 15 de enero de 2027 en Lima (el reloj de `world`).
  const cuenta = (n: string, o: object = {}) => ({ sync_id: id(n), name: n, currency_code: "PEN", type: "Ahorros", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...o });
  const registro = (n: string, cuentaDe: string, monto: number, dia: string, o: object = {}) => ({
    sync_id: id(n), date: `${dia}T15:00:00Z`, local_day: dia, amount: monto, currency_code: "PEN", note: n, category_ref: monto > 0 ? id("Sueldo") : id("Compras"), subcategory_ref: null,
    account_ref: id(cuentaDe), balance_adjustment_type: null, transfer_pair_id: null, created_at: `${dia}T15:00:00Z`, meta_ref: null, ...o,
  });
  const meta = (n: string, o: object) => ({
    sync_id: id(n), name: n, target_amount: "6000.0000", target_date: null, monthly_amount: "300.0000", currency_code: "PEN", account_ids_raw: id("Ahorros").toUpperCase(),
    initial_allocations_raw: "", movements_raw: "", color_hex: "#0E9F8A", icon_name: "target", sort_order: 0, completed_at: null, is_archived: false, created_at: "2026-10-01T15:00:00Z", ...o,
  });

  const sembrar = (s: World["supabase"], u: TestUser) => {
    s.seed("user_preferences", u, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
    s.seed("categories", u, [
      { sync_id: id("Sueldo"), name: "Sueldo", is_income: true, is_visible: true, sort_order: 0 },
      { sync_id: id("Compras"), name: "Compras", is_income: false, is_visible: true, sort_order: 1 },
    ]);
    s.seed("accounts", u, [cuenta("Ahorros", { annual_yield_rate: "0.04500000" }), cuenta("Sueldo BCP", { type: "Cuenta corriente" }), cuenta("Vieja", { is_archived: true })]);
    s.seed("tx_items", u, [
      registro("saldo inicial", "Ahorros", 1000, "2026-10-01", { balance_adjustment_type: "initial_balance" }),
      registro("nov", "Ahorros", 500, "2026-11-05"),
      registro("dic", "Ahorros", 500, "2026-12-05"),
      registro("ene", "Ahorros", 500, "2027-01-05"),
      registro("pasajes", "Ahorros", -100, "2027-01-10", { meta_ref: `uso:${id("Viaje").toUpperCase()}` }),
      registro("futuro", "Ahorros", 900, "2027-01-20"),
      registro("de otra cuenta", "Sueldo BCP", 5000, "2027-01-02"),
    ]);
    s.seed("savings_goals", u, [
      meta("Viaje", { initial_allocations_raw: `{"${id("Ahorros").toUpperCase()}":20000}`, target_date: "2027-06-15T05:00:00Z" }),
      meta("Fondo", { sort_order: 1, target_amount: "100.0000", monthly_amount: "50.0000", movements_raw: `[{"tipo":"agregar","cuenta":"${id("Ahorros").toUpperCase()}","monto":5000,"fecha":1790000000}]` }),
      meta("Archivada", { is_archived: true }),
      meta("Borrada", { deleted: true }),
    ]);
  };
  const entrar = async (conPermiso = true) => {
    const m = await world();
    if (conPermiso) m.supabase.readerTables.add("savings_goals");
    const ana = m.supabase.addUser({ email: "ana@yala.test" });
    sembrar(m.supabase, ana);
    await m.socialLogin(ana);
    return m;
  };
  const pedir = async (m: World) => (await (await m.browser.request("/api/metas")).json()) as Metas;
  let w: World;
  beforeAll(async () => {
    w = await entrar();
  });

  it("las metas sin archivar, en su orden, con lo que llevan", async () => {
    const r = await pedir(w);
    expect(r).toMatchObject({ hoy: "2027-01-15", disponible: true, sin: [] });
    // Viaje: 200 de inicio + 300 en nov, dic y ene − 100 de los pasajes = 1,000. Fondo llega a su objetivo de 100 con
    // lo agregado (50) y 50 de noviembre, y ya no aparta.
    expect(r.metas.map((m) => [m.nombre, m.actual, m.objetivo, m.cumplida])).toEqual([
      ["Viaje", 1000, 6000, false],
      ["Fondo", 100, 100, true],
    ]);
  });

  it("la cuenta: saldo de hoy, lo sin asignar y su TREA; lo futuro no cuenta", async () => {
    const r = await pedir(w);
    // 1,000 + 1,500 − 100 = 2,400; en metas, 1,000 + 100.
    expect(r.cuentas).toEqual([{ id: id("Ahorros"), nombre: "Ahorros", divisa: "PEN", saldo: 2400, sin_asignar: 1300, trea: 0.045, vence: null }]);
    expect(r.sin_asignar).toEqual({ cuenta: id("Ahorros"), divisa: "PEN", monto: 1300 });
    expect(r.baja).toBeNull();
  });

  it("el detalle: cuánto necesitas al mes, dónde está y sus movimientos", async () => {
    const viaje = (await pedir(w)).metas[0]!;
    // Faltan 5,000 hasta junio: 5 meses, 1,000 al mes. El ritmo promedia oct, nov y dic: (0 + 300 + 300) / 3.
    expect([viaje.fecha, viaje.necesitas, viaje.mensual, viaje.ritmo]).toEqual(["2027-06-15", 1000, 300, 200]);
    expect(viaje.por_cuenta).toEqual([{ id: id("Ahorros"), nombre: "Ahorros", divisa: "PEN", monto: 1000 }]);
    expect(viaje.movimientos.map((m) => [m.tipo, m.fecha, m.monto])).toEqual([
      ["usar", "2027-01-10", -100],
      ["entro", "2027-01-01", 300],
      ["entro", "2026-12-01", 300],
      ["entro", "2026-11-01", 300],
    ]);
    expect(viaje.barras.map((b) => [b.mes, b.monto, b.proyectada])).toEqual([
      ["2026-10", 0, false],
      ["2026-11", 300, false],
      ["2026-12", 300, false],
      ["2027-01", 203.67, true],
      ["2027-02", 204.42, true],
      ["2027-03", 205.17, true],
      ["2027-04", 205.93, true],
      ["2027-05", 206.69, true],
    ]);
    // Lleva 1,000: 1,000 × TEM de la TREA 4.5 % (0.367 %) = 3.67, más el ritmo de 200.
    // Fondo se cumplió: su barra de este mes no proyecta nada.
    expect((await pedir(w)).metas[1]!.llegas).toBe("2027-01");
  });

  it("sin el permiso de la tabla (42501), no está disponible y Planificación carga igual", async () => {
    const m = await entrar(false);
    const res = await m.browser.request("/api/metas");
    expect(res.status).toBe(200);
    expect(await res.json()).toMatchObject({ disponible: false, metas: [] });
    for (const ruta of ["/api/presupuestos", "/api/pagos", "/api/cuotas"]) expect((await m.browser.request(ruta)).status, ruta).toBe(200);
  });

  /** Las lecturas que piden una de estas columnas fallan con 400, como cuando la nube no la tiene. */
  const sinColumnas = (m: World, ...faltan: string[]) => {
    const { tables, calls } = m.supabase;
    const get = tables.get.bind(tables);
    tables.get = (tabla) => {
      if (faltan.some((f) => calls.at(-1)!.search.includes(f))) throw new Error("400");
      return get(tabla);
    };
  };

  it("sin `meta_ref` ni TREA, se lee sin ellos y lo dice", async () => {
    const m = await entrar();
    sinColumnas(m, "meta_ref", "annual_yield_rate");
    const r = await pedir(m);
    expect(r.sin).toEqual(["trea", "usos"]);
    // Sin «Usar», Viaje no baja los 100 de los pasajes.
    expect(r.metas[0]!.actual).toBe(1100);
    expect(r.cuentas[0]!.trea).toBeNull();
  });

  it("si la tabla falla por otra cosa, contesta un error; una cuenta sin metas, la lista vacía", async () => {
    const m = await entrar();
    sinColumnas(m, "movements_raw");
    expect((await m.browser.request("/api/metas")).status).toBe(503);
    const n = await world();
    n.supabase.readerTables.add("savings_goals");
    await n.socialLogin(n.supabase.addUser({ email: "nadie@yala.test" }));
    expect(await pedir(n)).toMatchObject({ disponible: true, metas: [], cuentas: [] });
  });

  // YAL-557: la pata que SALE vive en una cuenta sin metas y la lectura solo traía las de metas; sin ella no se sabía de
  // dónde venía lo que entra y los 1,000 se quedaban sin asignar.
  describe("pasar dinero a la cuenta de ahorros llena la meta (YAL-557)", () => {
    const transferencia = (par: string, desde: string, hacia: string, monto: number, dia: string) => [
      registro(`${par} sale`, desde, -monto, dia, { balance_adjustment_type: "transfer", transfer_pair_id: par, category_ref: null }),
      registro(`${par} entra`, hacia, monto, dia, { balance_adjustment_type: "transfer", transfer_pair_id: par, category_ref: null }),
    ];
    const conTransferencias = async (txs: Record<string, unknown>[], metas: Record<string, unknown>[] = [meta("Viaje", { monthly_amount: "1000.0000" })]) => {
      const m = await world();
      m.supabase.readerTables.add("savings_goals");
      const ana = m.supabase.addUser({ email: "ana@yala.test" });
      m.supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
      m.supabase.seed("categories", ana, [{ sync_id: id("Sueldo"), name: "Sueldo", is_income: true, is_visible: true, sort_order: 0 }]);
      m.supabase.seed("accounts", ana, [cuenta("Ahorros"), cuenta("Sueldo BCP", { type: "Cuenta corriente" }), cuenta("Plazo"), cuenta("Vieja", { is_archived: true })]);
      m.supabase.seed("tx_items", ana, txs);
      m.supabase.seed("savings_goals", ana, metas);
      await m.socialLogin(ana);
      return pedir(m);
    };

    it("desde una cuenta sin metas: suma los 1,000 a la meta y no quedan sin asignar", async () => {
      const r = await conTransferencias(transferencia("8F2D6C1A-0000-4000-8000-000000000001", "Sueldo BCP", "Ahorros", 1000, "2027-01-05"));
      expect(r.metas[0]!.actual).toBe(1000);
      expect(r.cuentas).toEqual([expect.objectContaining({ id: id("Ahorros"), saldo: 1000, sin_asignar: 0 })]);
    });

    it("desde una cuenta archivada también", async () => {
      const r = await conTransferencias(transferencia("8F2D6C1A-0000-4000-8000-000000000002", "Vieja", "Ahorros", 1000, "2027-01-05"));
      expect(r.metas[0]!.actual).toBe(1000);
    });

    it("entre dos cuentas de metas no se reparte: solo cambia de cuenta", async () => {
      const r = await conTransferencias(
        [registro("inicio", "Ahorros", 3000, "2026-09-01", { balance_adjustment_type: "initial_balance" }), ...transferencia("8F2D6C1A-0000-4000-8000-000000000003", "Ahorros", "Plazo", 1000, "2027-01-05")],
        [meta("Viaje", { monthly_amount: "1000.0000" }), meta("Fondo", { sort_order: 1, monthly_amount: "1000.0000", account_ids_raw: id("Plazo") })],
      );
      expect(r.metas.map((m) => m.actual)).toEqual([0, 0]);
      expect(r.cuentas.find((c) => c.id === id("Plazo"))?.sin_asignar).toBe(1000);
    });
  });
});

// ─── La dirección ──────────────────────────────────────────────────────────────────────────────────────────────

describe("/metas", () => {
  it("es el cuarto chip de Planificación, con su detalle y sin datos en la dirección", () => {
    expect([isPlan("metas"), segmentOf("metas"), sideOf("metas"), tabOf("metas", false)]).toEqual([true, "metas", "planificacion", "planificacion"]);
    expect(FULL_CLOUD).toContain("metas");
    expect(leerDireccion("/metas/m1?monto=300", "panel")).toEqual({ sec: "metas", id: "m1", q: {} });
    expect(escribirDireccion({ sec: "metas", id: "m1" }, "panel")).toBe("/metas/m1");
  });
});
