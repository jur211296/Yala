/** Comparar, proyectar y el Resumen completo en la web (YAL-874): los ejemplos de los tickets, contra la nube falsa. */
import { describe, expect, it } from "vitest";
import type { Estadisticas } from "../../src/client/app/estadisticas/tipos";
import { accionesDeHoy } from "../../src/client/app/estadisticas/decidir";
import { prolongar } from "../../src/client/app/estadisticas/calculos";
import { YalaReader } from "../../../shared-core/src/data";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import golden from "../../../mcp/test/golden/flujo-parity.json";
import type { Comparativa } from "../../src/worker/lecturas/comparativa";
import type { HistoriaDeTendencias } from "../../src/worker/lecturas/historiaDeTendencias";
import { proyeccion, type Proyeccion } from "../../src/worker/lecturas/proyeccion";
import type { SaludFinanciera } from "../../src/worker/lecturas/saludFinanciera";
import type { Tendencias } from "../../src/worker/lecturas/tendencias";
import { id, leer, montar, mov, pago, presupuesto, saldoInicial } from "./nube";

const EST = "/api/estadisticas";
const TND = "/api/estadisticas/tendencias";
const PRO = "/api/estadisticas/proyeccion";

describe("EST-11 · comparar con el año pasado", () => {
  // Diciembre 2,000; noviembre 1,600; diciembre del año pasado 2,500.
  const txs = [mov("A", "2026-12-10", -2000), mov("B", "2026-11-10", -1600), mov("C", "2025-12-10", -2500), mov("D", "2025-12-31", -999)];

  it("la app puede decir +25 % o −20 %, y la web también", async () => {
    const w = await montar({ txs });
    const [mes, anio] = [await leer<Estadisticas>(w, EST, { periodo: "mes" }), await leer<Estadisticas>(w, EST, { periodo: "mes", contra: "anio" })];
    expect(mes.resumen).toMatchObject({ gastos: 2000, anterior: { desde: "2026-11-01", hasta: "2026-11-29" } });
    expect(mes.resumen.variacion.gastos).toBeCloseTo(25);
    // En un mes a medias, hasta el mismo día de hace un año: lo del 31 no entra.
    expect(anio.resumen.anterior).toEqual({ desde: "2025-12-01", hasta: "2025-12-29" });
    expect(anio.resumen.variacion.gastos).toBeCloseTo(-20);
    expect(anio.distribucion.variacion).toBeCloseTo(-20);
    expect(anio.distribucion.categorias[0]!.variacion).toBeCloseTo(-20);
  });
  it("Tendencias y la Comparativa comparan con los mismos días y dan la misma cifra", async () => {
    const w = await montar({ txs });
    const t = await leer<Tendencias>(w, TND, { periodo: "mes", contra: "anio" });
    const c = await leer<Comparativa>(w, "/api/reportes/comparativa", { periodo: "mes", contra: "anio" });
    expect(t.total_anterior!.gastos).toBe(2500);
    expect(t.anterior).toEqual(c.anterior);
    expect(c.neto).toMatchObject({ actual: -2000, anterior: -2500 });
  });
  it("«Este año» y «Todo el tiempo» no cambian con la elección, y otra cosa es un 400", async () => {
    const w = await montar({ txs });
    for (const periodo of ["anio", "todo"]) expect((await leer<Estadisticas>(w, EST, { periodo, contra: "anio" })).resumen).toEqual((await leer<Estadisticas>(w, EST, { periodo })).resumen);
    for (const ruta of [EST, TND]) await leer(w, ruta, { periodo: "mes", contra: "siglo" }, 400);
  });
});

describe("EST-12 · «Ver proyectado»", () => {
  const con = { txs: [saldoInicial("2026-12-01", 2000)], pagos: [pago("Alquiler", 500, "2026-12-30")] };

  it("saldo 2,000 y un pago de 500 el 30: al 31 tendrías 1,500", async () => {
    const w = await montar(con);
    const [t, p] = [await leer<Tendencias>(w, TND, { periodo: "mes" }), await leer<Proyeccion>(w, PRO, { periodo: "mes" })];
    expect(p).toMatchObject({ dias: ["2026-12-30", "2026-12-31"], hay_plan: false, saldo: { mas: [-500, -500], fuente: "pagos", aproximado: false }, gastos: { mas: [500, 500] }, ingresos: { mas: [0, 0] } });
    const linea = prolongar(t.curva, t.saldo.valores, t.saldo.final, p.dias, p.saldo.mas, "2026-12-29")!;
    expect(linea.cierre).toBe(1500);
    expect(linea.puntos.slice(27)).toEqual([null, 2000, 1500, 1500]);
    expect(linea.ahora).toHaveLength(29);
    expect(linea.tramos.at(-1)).toEqual({ desde: "2026-12-31", hasta: "2026-12-31" });
  });
  it("un pago vencido sin registrar se espera mañana; uno ya pagado, no", async () => {
    const vencido = await montar({ ...con, pagos: [pago("Luz", 100, "2026-12-20")] });
    expect((await leer<Proyeccion>(vencido, PRO, { periodo: "mes" })).saldo.mas).toEqual([-100, -100]);
    const pagado = await montar({ txs: [...con.txs, mov("Luz", "2026-12-20", -100, { scheduled_payment_ref: id("pago Luz") })], pagos: [pago("Luz", 100, "2026-12-20")] });
    expect((await leer<Proyeccion>(pagado, PRO, { periodo: "mes" })).saldo.mas).toEqual([0, 0]);
  });
  it("lo ya anotado con fecha por delante entra en su día, y un ajuste de saldo no", async () => {
    const w = await montar({ txs: [...con.txs, mov("Cena", "2026-12-31", -80), mov("Ajuste", "2026-12-30", 300, { balance_adjustment_type: "adjustment" })] });
    expect((await leer<Proyeccion>(w, PRO, { periodo: "mes" })).saldo.mas).toEqual([0, -80]);
  });
  it("el saldo atiende al filtro de cuentas y los gastos a todos; una cuenta que no suma no lo baja", async () => {
    const w = await montar({ ...con, pagos: [...con.pagos, pago("Club", 40, "2026-12-31", { account_ref: id("Ahorros") }), pago("Viejo", 7, "2026-12-31", { account_ref: id("Vieja") })] });
    expect((await leer<Proyeccion>(w, PRO, { periodo: "mes" })).saldo.mas).toEqual([-500, -540]);
    expect((await leer<Proyeccion>(w, PRO, { periodo: "mes", cuenta: id("Ahorros") })).saldo.mas).toEqual([0, -40]);
    const comida = await leer<Proyeccion>(w, PRO, { periodo: "mes", categoria: id("Comida") });
    expect(comida.saldo.mas).toEqual([-500, -540]);
    expect(comida.gastos.mas).toEqual([0, 0]);
  });
  it("con historia, sin plan: tu ritmo de gasto y el sueldo que se repite, en su día", async () => {
    const meses = ["2026-07", "2026-08", "2026-09", "2026-10", "2026-11"];
    const w = await montar({
      hoy: "2026-12-10",
      txs: [saldoInicial("2026-07-01", 1000), ...meses.flatMap((m) => [mov("Sueldo", `${m}-25`, 3000, { subcategory_ref: id("Sueldo") }), mov("Wong", `${m}-08`, -300), mov("Wong", `${m}-18`, -330)]), mov("Wong", "2026-12-08", -210)],
    });
    const p = await leer<Proyeccion>(w, PRO, { periodo: "mes" });
    expect(p.saldo.fuente).toBe("ritmo_y_fijos");
    expect(p.ingresos.mas[p.dias.indexOf("2026-12-24")]).toBe(0);
    expect(p.ingresos.mas[p.dias.indexOf("2026-12-25")]).toBe(3000);
    // Lo típico son 630 y ya van 210: faltan 420, repartidos en los 21 días que quedan.
    expect(p.gastos.mas[0]).toBeCloseTo(20);
    expect(p.gastos.mas.at(-1)).toBeCloseTo(420);
    expect(p.saldo.mas.at(-1)).toBeCloseTo(2580);
  });
  it("si la nube no deja leer el plan, se proyecta sin él", async () => {
    const w = await montar(con);
    for (const t of ["cashflow_plans", "cashflow_lines", "cashflow_overrides"]) w.supabase.readerTables.delete(t);
    expect(await leer<Proyeccion>(w, PRO, { periodo: "mes" })).toMatchObject({ hay_plan: false, saldo: { mas: [-500, -500] } });
  });
  it("un período cerrado no tiene nada por delante", async () => {
    const w = await montar(con);
    for (const periodo of ["pasado", "7dias", "todo", "2026-12-01_2026-12-29"]) expect(await leer(w, PRO, { periodo }), periodo).toBeNull();
    await leer(w, PRO, { periodo: "nada" }, 400);
  });
});

describe("EST-12 · «Al 31 tendrías» es el cierre del Flujo de caja del iPhone", () => {
  interface Escenario {
    id: string; now: string; preferredCurrency: string; includeGroups: boolean; excluded: string[]; rows: Record<string, Record<string, unknown>[]>;
    expected: { saldo_hoy: number | null; meses: { mes: string; tipo: string; cierra: number | null }[] };
  }
  const { scenarios } = golden as unknown as { scenarios: Escenario[] };
  const contexto = (s: Escenario): ToolContext => {
    const prefs = { defaultCurrencyCode: s.preferredCurrency, timeZoneIdentifier: "UTC", firstWeekday: "2", includeGroupsInPanelTotal: String(s.includeGroups), cashFlowFutureExcludedFixed: JSON.stringify(s.excluded) };
    const tablas: Escenario["rows"] = { ...s.rows, user_preferences: Object.entries(prefs).map(([key, value]) => ({ key, value })) };
    const fetcher = async (url: string | URL | Request) => {
      const u = new URL(String(url));
      const cols = (u.searchParams.get("select") ?? "").split(",");
      const desde = Number(u.searchParams.get("offset") ?? 0);
      const filas = (tablas[u.pathname.split("/").at(-1)!] ?? []).slice(desde, desde + Number(u.searchParams.get("limit") ?? 1000));
      return Response.json(filas.map((f) => Object.fromEntries(cols.map((c) => [c, f[c] ?? null]))));
    };
    const env = { SUPABASE_URL: "https://ejemplo.supabase.co", SUPABASE_ANON_KEY: "anon" };
    return { reader: new YalaReader(env as never, "token", fetcher as never), env: env as never, now: new Date(s.now) };
  };
  const conSaldo = scenarios.filter((s) => s.expected.saldo_hoy !== null && s.expected.meses.some((m) => m.tipo === "hoy"));

  it("hay escenarios de la app que mirar", () => expect(conSaldo.length).toBeGreaterThan(5));
  it.each(conSaldo.map((s) => [s.id, s] as const))("%s", async (_, s) => {
    const cierra = s.expected.meses.find((m) => m.tipo === "hoy")!.cierra!;
    const p = await proyeccion(contexto(s), new URLSearchParams({ periodo: "mes" }));
    // El último día del mes ya no queda nada por delante.
    const web = s.expected.saldo_hoy! + (p?.saldo.mas.at(-1) ?? 0);
    expect(Math.abs(web - cierra), `web ${web}, app ${cierra}`).toBeLessThanOrEqual(0.02);
  });
});

describe("EST-24 · la curva por día", () => {
  it("diciembre entero como rango da 31 puntos, y las barras siguen por mes", async () => {
    const w = await montar({ hoy: "2027-01-10", txs: [mov("A", "2026-12-01", -10), mov("B", "2026-12-31", -20)] });
    const t = await leer<Tendencias>(w, TND, { periodo: "2026-12-01_2026-12-31" });
    expect(t.curva).toMatchObject({ agrupacion: "dia" });
    expect(t.curva.tramos).toHaveLength(31);
    expect(t.saldo.valores).toHaveLength(31);
    expect(t.saldo.valores[0]).toBe(-10);
    expect(t.saldo.final).toBe(-30);
    expect(t.agrupacion).toBe("mes");
    expect(t.total.tramos).toHaveLength(1);
  });
  it("hasta 92 días de datos, por día; con uno más, por mes", async () => {
    const curva = async (primero: string) => (await leer<Tendencias>(await montar({ txs: [mov("A", primero, -10), mov("B", "2026-12-29", -5)] }), TND, { periodo: "todo" })).curva;
    // Del 28 de septiembre al 29 de diciembre van 92 días.
    expect(await curva("2026-09-28")).toMatchObject({ agrupacion: "dia" });
    expect((await curva("2026-09-28")).tramos).toHaveLength(93);
    expect((await curva("2026-09-27")).agrupacion).toBe("mes");
  });
  it("sin un solo registro, «Todo el tiempo» no dibuja diez años de días", async () => {
    expect((await leer<Tendencias>(await montar({ txs: [] }), TND, { periodo: "todo" })).curva).toMatchObject({ agrupacion: "mes" });
  });
});

describe("EST-36 · cuánto cambió tu saldo dentro del período", () => {
  it("6,000 al empezar diciembre y 7,500 hoy", async () => {
    const w = await montar({ txs: [saldoInicial("2026-11-10", 6000), mov("Sueldo", "2026-12-01", 2000), mov("Cena", "2026-12-05", -500)] });
    const { saldo } = await leer<Tendencias>(w, TND, { periodo: "mes" });
    expect([saldo.inicio, saldo.final]).toEqual([6000, 7500]);
    // El primer punto ya cuenta lo del día 1: por eso el inicio va aparte.
    expect(saldo.valores[0]).toBe(8000);
    // Comparado con el año pasado, se empezó con lo mismo.
    expect((await leer<Tendencias>(w, TND, { periodo: "mes", contra: "anio" })).saldo.inicio).toBe(6000);
  });
  it("sin nada antes no se empezó con cero: no se sabe", async () => {
    const w = await montar({ txs: [mov("Sueldo", "2026-12-03", 2000)] });
    expect((await leer<Tendencias>(w, TND, { periodo: "mes" })).saldo.inicio).toBeNull();
  });
});

describe("EST-13 · los períodos completos de antes", () => {
  it("el que va a medias no entra, y el primero con datos tampoco", async () => {
    const w = await montar({ txs: [["2026-08", 100], ["2026-09", 200], ["2026-10", 300], ["2026-11", 400], ["2026-12", 9]].map(([m, v]) => mov("X", `${m}-05`, -Number(v))) });
    const h = await leer<HistoriaDeTendencias>(w, `${TND}/historia`, { periodo: "mes" });
    expect(h.unidad).toBe("meses");
    expect(h.periodos.map((p) => [p.desde, p.gastos])).toEqual([["2026-09-01", 200], ["2026-10-01", 300], ["2026-11-01", 400]]);
    // «Mes pasado» ya cerró: entra.
    expect((await leer<HistoriaDeTendencias>(w, `${TND}/historia`, { periodo: "pasado" })).periodos.at(-1)).toMatchObject({ desde: "2026-11-01", gastos: 400 });
    expect(await leer(w, `${TND}/historia`, { periodo: "30dias" })).toEqual({ unidad: null, periodos: [] });
  });
});

describe("EST-16 · «Para decidir hoy», con lo que manda el servidor", () => {
  it("dos presupuestos pasados y el gasto diario 20 % arriba: tres avisos", async () => {
    const w = await montar({
      txs: [mov("Cena", "2026-12-10", -360, { subcategory_ref: id("Cenas") }), mov("Uber", "2026-12-11", -240, { category_ref: id("Transporte"), subcategory_ref: id("Taxi") }), mov("Cena", "2026-11-10", -500)],
      presupuestos: [presupuesto("Restaurantes", 300, "Cenas"), presupuesto("Taxi", 150, "Taxi")],
    });
    const [e, s] = [await leer<Estadisticas>(w, EST, { periodo: "mes" }), await leer<SaludFinanciera>(w, "/api/salud-financiera", { periodo: "mes" })];
    expect(e.resumen.variacion.gasto_medio_diario).toBeCloseTo(20);
    expect(s.hoja.presupuestos[0]).toMatchObject({ nombre: "Taxi", hasta: "2026-12-31", dias_restantes: 3 });
    const c = s.hoja.compromisos;
    const acciones = accionesDeHoy({ presupuestos: s.hoja.presupuestos, pagar: { importe: c.pendiente, cuantos: c.fechas_pendientes, hasta: c.fin_de_mes }, gastoDiario: e.resumen.gasto_medio_diario, variacionDiaria: e.resumen.variacion.gasto_medio_diario });
    expect(acciones.map((a) => (a.tipo === "pasado" ? `${a.p.nombre} ${a.exceso}` : a.tipo))).toEqual(["Taxi 90", "Restaurantes 60", "gasto_diario"]);
  });
});

describe("EST-17 · el ritmo de los gastos hormiga", () => {
  it("S/ 140 al día 15 de un mes de 30: cierras en S/ 280", async () => {
    const hormigas = Array.from({ length: 14 }, (_, i) => mov("Café", `2026-11-${String(i + 1).padStart(2, "0")}`, -10));
    const grandes = [-200, -300, -400].map((v, i) => mov(`Grande ${i}`, "2026-11-03", v));
    const w = await montar({ hoy: "2026-11-15", txs: [...hormigas, ...grandes] });
    expect((await leer<Estadisticas>(w, EST, { periodo: "mes" })).resumen.hormiga).toMatchObject({ total: 140, ritmo: { tipo: "cierra", importe: 280 } });
    // «Últimos 7 días» no es un mes: lo que sale en 30.
    expect((await leer<Estadisticas>(w, EST, { periodo: "7dias" })).resumen.hormiga?.ritmo).toEqual({ tipo: "al_mes", importe: 257.14 });
  });
});

describe("EST-15 · lo compartido", () => {
  it("tu parte de los gastos de grupo, sin la pata del préstamo ni la recarga", async () => {
    const e = id("gasto de grupo");
    const w = await montar({
      txs: [mov("Super", "2026-12-04", -300), mov("Hotel", "2026-12-05", -100, { split_expense_id: e, subcategory_ref: id("Cenas") }), mov("Recarga", "2026-12-05", -50, { split_expense_id: e, balance_adjustment_type: "transfer" }), mov("Peaje", "2026-11-05", -40, { split_expense_id: id("otro") })],
    });
    expect((await leer<Estadisticas>(w, EST, { periodo: "mes" })).resumen.compartido).toEqual({ total: 100, gastos: 1, anterior: 40, mayor: { nombre: "Cenas", porcentaje: 100 } });
  });
});
