/** Filtrar y los remates de Estadísticas en la web (YAL-875): los ejemplos de los tickets, por las rutas de verdad y contra la nube falsa. */
import { describe, expect, it } from "vitest";
import type { Trozo } from "../../src/client/app/estadisticas/tipos";
import type { Estadisticas } from "../../src/client/app/estadisticas/tipos";
import type { Comparativa } from "../../src/worker/lecturas/comparativa";
import type { Preferencias } from "../../src/worker/lecturas/preferencias";
import type { SaludFinanciera } from "../../src/worker/lecturas/saludFinanciera";
import type { Tendencias } from "../../src/worker/lecturas/tendencias";
import type { Proyeccion } from "../../src/worker/lecturas/proyeccion";
import { cta, id, leer, montar, mov, pago, type Fila } from "../paridad3-estadisticas-resumen/nube";

const EST = "/api/estadisticas";
const TND = "/api/estadisticas/tendencias";
const CMP = "/api/reportes/comparativa";
const nombres = (l: readonly { nombre: string | null }[]) => l.map((x) => x.nombre);
/** Cien dólares a 3.75. */
const enDolares = (nota: string, dia: string, amount: number, over: Fila = {}) => mov(nota, dia, amount, { currency_code: "USD", amount_in_preferred_currency: amount * 3.75, exchange_rate: 3.75, ...over });

describe("EST-21 · los filtros de Registros en Estadísticas", () => {
  const txs = [
    mov("Café Tostado", "2026-12-10", -40),
    enDolares("Hotel", "2026-12-11", -100),
    mov("Taxi", "2026-12-12", -25, { category_ref: id("Transporte"), subcategory_ref: id("Taxi") }),
    mov("Regalo", "2026-12-13", -60, { category_ref: id("Hogar") }),
    mov("Sueldo", "2026-12-01", 3000),
    mov("Sin categoría que sale", "2026-12-14", -7, { category_ref: null }),
    mov("Entre cuentas", "2026-12-15", -500, { category_ref: null, balance_adjustment_type: "transfer", transfer_pair_id: "P1" }),
  ];
  const extra = { categories: [{ sync_id: id("Hogar"), name: "Hogar", is_income: false, is_visible: true, sort_order: 2, icon_name: null, color_hex: null }] };
  const gastado = async (q: Record<string, string>) => (await leer<Estadisticas>(await montar({ txs, extra }), EST, { periodo: "mes", ...q })).resumen.gastos;

  it("solo lo gastado en dólares, y todo menos los dólares", async () => {
    expect(await gastado({ divisa: "USD" })).toBe(375);
    expect(await gastado({ no_divisa: "USD" })).toBe(132);
  });
  it("Comida y Transporte juntas, en las tres pestañas y en la Comparativa", async () => {
    const w = await montar({ txs, extra });
    const q = { periodo: "mes", categoria: `${id("Comida")},${id("Transporte")}` };
    const e = await leer<Estadisticas>(w, EST, q);
    expect(e.resumen.gastos).toBe(440);
    expect(nombres(e.distribucion.categorias)).toEqual(["Comida", "Transporte"]);
    expect((await leer<Tendencias>(w, TND, q)).total.gastos).toBe(440);
    expect((await leer<Comparativa>(w, CMP, q)).neto.actual).toBe(-440);
  });
  it("el tipo: gastos o ingresos; sin categoría manda el signo y una transferencia nunca suma", async () => {
    const w = await montar({ txs, extra });
    const de = async (tipo: string) => (await leer<Estadisticas>(w, EST, { periodo: "mes", tipo })).resumen;
    expect(await de("gasto")).toMatchObject({ gastos: 507, ingresos: 0 });
    expect(await de("ingreso")).toMatchObject({ gastos: 0, ingresos: 3000 });
    expect(await de("gasto,ingreso")).toMatchObject({ gastos: 507, ingresos: 3000 });
    expect(await de("transferencia")).toMatchObject({ gastos: 0, ingresos: 0, movimientos: 0 });
  });
  it("manda la categoría y no el signo: una devolución es gasto que resta, y sin categoría decide el signo", async () => {
    const w = await montar({ txs: [mov("Cena", "2026-12-10", -100), mov("Devolución", "2026-12-11", 30, { category_ref: id("Comida") }), mov("Descuento", "2026-12-12", -200, { category_ref: id("Ingresos") }), mov("Sueldo", "2026-12-01", 3000), mov("Suelto que entra", "2026-12-13", 9, { category_ref: null }), mov("Suelto que sale", "2026-12-14", -7, { category_ref: null })] });
    for (const [tipo, gastos, ingresos] of [["gasto", 77, 0], ["ingreso", 0, 2809]] as const) {
      expect((await leer<Estadisticas>(w, EST, { periodo: "mes", tipo })).resumen, tipo).toMatchObject({ gastos, ingresos, movimientos: 3 });
      const r = await leer<{ resumen?: object }>(w, "/api/registros/resumen", { periodo: "mes", tipo });
      expect(r.resumen ?? r, tipo).toMatchObject({ gastos, ingresos });
    }
  });
  it("con un solo tipo, un pago ya hecho no vuelve a salir como pendiente en el recorrido", async () => {
    const w = await montar({ txs: [mov("Sueldo", "2026-12-01", 3000), mov("Luz", "2026-12-29", -100, { scheduled_payment_ref: id("pago Luz") })], pagos: [pago("Luz", 100, "2026-12-29")] });
    for (const tipo of ["", "gasto", "ingreso"]) {
      const f = await leer<{ nodos: { tipo: string }[] }>(w, "/api/estadisticas/flujo", { periodo: "mes", ...(tipo ? { tipo } : {}) });
      expect(f.nodos.filter((n) => n.tipo === "recurrentes" || n.tipo === "suscripciones"), tipo).toEqual([]);
    }
  });
  it("el importe es el del movimiento, sin signo y en su moneda; los topes, los de la app", async () => {
    // El hotel son 100 dólares, no 375 soles.
    expect(await gastado({ monto: "mayor:100" })).toBe(0);
    expect(await gastado({ monto: "entre:60:100" })).toBe(435);
    expect(await gastado({ monto: "menor:40" })).toBe(32);
    expect(await gastado({ monto: "mayor:39.99", divisa: "PEN" })).toBe(100);
  });
  it("la nota, sin mayúsculas ni tildes, y un signo se lee literal", async () => {
    expect(await gastado({ nota: "cafe" })).toBe(40);
    expect(await gastado({ nota: "CAFÉ t" })).toBe(40);
    expect(await gastado({ nota: "caf.*" })).toBe(0);
    expect(await gastado({ nota: "  " })).toBe(507);
  });
  it("lo mismo que Registros con ese filtro", async () => {
    const w = await montar({ txs, extra });
    const casos: Record<string, string>[] = [{ nota: "taxi" }, { monto: "entre:25:60", divisa: "PEN" }, { no_divisa: "USD", tipo: "gasto" }];
    for (const q of casos) {
      const [e, r] = [await leer<Estadisticas>(w, EST, { periodo: "mes", ...q }), await leer<{ resumen?: { gastos: number }; gastos?: number }>(w, "/api/registros/resumen", { periodo: "mes", ...q })];
      expect(e.resumen.gastos, JSON.stringify(q)).toBe((r.resumen ?? r).gastos);
    }
  });
  it("mal escrito es un 400", async () => {
    const w = await montar({ txs, extra });
    const malos: Record<string, string>[] = [{ divisa: "soles" }, { tipo: "todo" }, { monto: "mayor:x" }, { monto: "entre:1" }];
    for (const q of malos) await leer(w, EST, { periodo: "mes", ...q }, 400);
  });
  it("con un filtro puesto, la proyección de gastos no usa el plan ni el ritmo de lo que no se ve", async () => {
    const w = await montar({ txs, extra, pagos: [pago("Luz", 100, "2026-12-30")] });
    const p = await leer<Proyeccion>(w, "/api/estadisticas/proyeccion", { periodo: "mes", divisa: "USD" });
    expect(p.saldo.mas.at(-1)).toBe(-100);
    expect(p.gastos).toMatchObject({ mas: [100, 100], fuente: "pagos" });
  });
});

describe("EST-25 · «Por tarjeta · Por línea»", () => {
  const extra = { accounts: [cta("Visa"), cta("Visa · USD", { currency_code: "USD", parent_account_id: id("Visa") })] };
  const txs = [mov("Super", "2026-12-10", -500, { account_ref: id("Visa") }), enDolares("Hotel", "2026-12-11", -100, { account_ref: id("Visa · USD") }), mov("Pan", "2026-12-12", -10)];

  it("Tendencias: entera, S/ 875 con «≈»; por línea, S/ 500 y US$ 100", async () => {
    const t = await leer<Tendencias>(await montar({ txs, extra }), TND, { periodo: "mes" });
    expect(t.por_cuenta.map((s) => [s.nombre, s.gastos, s.divisa, s.aproximado])).toEqual([["BCP", 10, "PEN", false], ["Visa", 875, "PEN", true]]);
    expect(t.por_linea!.map((s) => [s.nombre, s.gastos, s.divisa, s.aproximado])).toEqual([["BCP", 10, "PEN", false], ["Visa", 500, "PEN", false], ["Visa · USD", 100, "USD", false]]);
  });
  it("la Comparativa, igual; y los totales no cambian", async () => {
    const w = await montar({ txs, extra });
    const de = async (q: object) => {
      const c = await leer<Comparativa>(w, CMP, { periodo: "mes", niveles: "tipo,cuenta", ...q });
      expect(c).toMatchObject({ hay_tarjetas: true, neto: { actual: -885 } });
      return c.arbol[0]!.hijos.map((n) => [n.nombre, -n.importe, n.divisa]);
    };
    expect(await de({})).toEqual([["Visa", 875, "PEN"], ["BCP", 10, "PEN"]]);
    expect(await de({ tarjetas: "linea" })).toEqual([["Visa", 500, "PEN"], ["Visa · USD", 100, "USD"], ["BCP", 10, "PEN"]]);
  });
  it("sin tarjetas con líneas no hay qué elegir", async () => {
    const w = await montar({ txs: [mov("Pan", "2026-12-12", -10)] });
    expect((await leer<Tendencias>(w, TND, { periodo: "mes" })).por_linea).toBeNull();
    expect((await leer<Comparativa>(w, CMP, { periodo: "mes" })).hay_tarjetas).toBe(false);
  });
});

describe("EST-31 y EST-29 · lo del período anterior en cada parte", () => {
  it("cada necesidad y cada categoría con lo suyo de antes; «Todo el tiempo», sin nada", async () => {
    const w = await montar({ txs: [mov("Cena", "2026-12-10", -300, { need_override: "opcional" }), mov("Cena", "2026-11-10", -200, { need_override: "opcional" }), mov("Luz", "2026-12-11", -100, { need_override: "esencial" })] });
    const de = (l: readonly Trozo[]) => l.map((x) => [x.id, x.importe, x.anterior]);
    const { distribucion: d } = await leer<Estadisticas>(w, EST, { periodo: "mes" });
    expect(de(d.necesidades)).toEqual([["esencial", 100, 0], ["opcional", 300, 200]]);
    expect(d.categorias[0]).toMatchObject({ importe: 400, anterior: 200, variacion: 100 });
    expect((await leer<Estadisticas>(w, EST, { periodo: "todo" })).distribucion.necesidades.every((x) => x.anterior === null)).toBe(true);
  });
});

describe("EST-34 · lo que se apagó en el iPhone", () => {
  it("sin nada guardado, todo encendido; lo apagado llega apagado", async () => {
    expect((await leer<Preferencias>(await montar({ txs: [] }), "/api/preferencias")).resumen).toEqual({ cifras: true, pagos: true, suscripciones: true, presupuestos: true, necesidad: true, observaciones: true });
    const w = await montar({ txs: [], prefs: { insightsShowBudgetsAtRisk: "false", insightsShowTexts: "false", insightsShowNature: "true" } });
    expect((await leer<Preferencias>(w, "/api/preferencias")).resumen).toEqual({ cifras: true, pagos: true, suscripciones: true, presupuestos: false, necesidad: true, observaciones: false });
  });
  it("lo que falta pagar dice aparte cuánto es de suscripciones", async () => {
    const w = await montar({ txs: [], pagos: [pago("Luz", 100, "2026-12-30"), pago("Netflix", 45, "2026-12-31", { payment_category: "subscription" })] });
    const s = await leer<SaludFinanciera>(w, "/api/salud-financiera", { periodo: "mes" });
    expect(s.hoja.compromisos).toMatchObject({ pendiente: 145, fechas_pendientes: 2, suscripciones: { importe: 45, cuantos: 1 } });
  });
});

describe("EST-37 · el orden de las cuentas y de las monedas", () => {
  const txs = ["BCP", "Ahorros", "Sueldo"].map((c) => mov(c, "2026-12-10", -10, { account_ref: id(c) }));
  const extra = { accounts: [cta("Sueldo")] };
  it("las cuentas, en el orden guardado; sin él, por nombre", async () => {
    const orden = async (prefs: Record<string, string>) => nombres((await leer<Tendencias>(await montar({ txs, extra, prefs }), TND, { periodo: "mes" })).por_cuenta);
    expect(await orden({ accountsSortOrderNames: "Sueldo|BCP|Ahorros" })).toEqual(["Sueldo", "BCP", "Ahorros"]);
    // La que no está en la lista, detrás.
    expect(await orden({ accountsSortOrderNames: "Sueldo" })).toEqual(["Sueldo", "Ahorros", "BCP"]);
    expect(await orden({})).toEqual(["Ahorros", "BCP", "Sueldo"]);
  });
  it("las monedas: la principal y después las que más mueven", async () => {
    const w = await montar({ txs: [mov("Pan", "2026-12-10", -1), enDolares("Hotel", "2026-12-11", -100), mov("Tren", "2026-12-12", -20, { currency_code: "EUR", amount_in_preferred_currency: -80 })] });
    expect((await leer<Tendencias>(w, TND, { periodo: "mes" })).por_divisa.map((s) => s.id)).toEqual(["PEN", "USD", "EUR"]);
  });
});
