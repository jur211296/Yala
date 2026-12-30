/**
 * Lote 20 de la auditoría del 16-dic-2026: Estadísticas, presupuesto y resumen para compartir de un grupo.
 *
 * Los casos de `GroupStatsViewModelTests`, `GroupBudgetLogicTests` y `GroupShareableSummaryLogicTests`, con los mismos
 * números. El conversor de prueba es el `MockCurrencyConverter(fixedRate:)` de la app: multiplica por la tasa si las
 * divisas difieren. Y lo propio de la web: el total por categorías es el del grupo, el resumen no dice «Tú», «Yo» ni
 * «Me deben» en ningún idioma, el CSV y lo que manda el servidor.
 */
import { describe, expect, it } from "vitest";
import { world, type World } from "./fakes";
import type { GroupsReaderBinding, WebGroupRows } from "../src/worker/groups";
import type { GrupoDetalle } from "../src/client/app/api";
import { LANGS, loadLang } from "../src/client/i18n";
import { TEXTOS } from "../src/client/i18n/areas/grupo-estadisticas";
import {
  conversorDeTasas,
  csvDeGrupos,
  desdeDelPeriodo,
  estadisticasDeGrupo,
  presupuestoDeGrupo,
  resumenDeGrupo,
  textoDelResumen,
  umbralesNuevos,
  UMBRALES_PRESUPUESTO,
  type EntradaResumen,
  type GastoParaEstadisticas,
  type PeriodoGrupo,
  type SeleccionDivisa,
} from "../src/worker/lecturas/grupoEstadisticas";

/** `MockCurrencyConverter(fixedRate:)`. */
const tasa = (r: number) => (importe: number, de: string, a: string) => (de === a ? importe : importe * r);
const HOY = "2026-12-17";

// ─── Estadísticas (GroupStatsViewModelTests) ───────────────────────────────────────────────────────────────────

let n = 0;
const gasto = (importe: number, pagadoPor: string, o: Partial<GastoParaEstadisticas> = {}): GastoParaEstadisticas => ({
  id: `g${++n}`,
  importe,
  divisa: "PEN",
  dia: HOY,
  pagadoPor,
  categoria: null,
  saldoInicial: false,
  miParte: null,
  ...o,
});
const stats = (
  gastos: GastoParaEstadisticas[],
  o: { yo?: string | null; divisa?: string; periodo?: PeriodoGrupo; seleccion?: SeleccionDivisa; r?: number } = {},
) =>
  estadisticasDeGrupo(
    { gastos, divisaGrupo: o.divisa ?? "PEN", yo: o.yo ?? null },
    { periodo: o.periodo ?? "allTime", seleccion: o.seleccion ?? null, hoy: HOY, convertir: tasa(o.r ?? 1) },
  );
const una = (divisa: string): SeleccionDivisa => ({ todas: false, divisa });
const TODAS: SeleccionDivisa = { todas: true };
const porDivisa = <T extends { divisa: string }>(l: T[], k: keyof T) => Object.fromEntries(l.map((x) => [x.divisa, x[k]]));

describe("estadísticas del grupo (GroupStatsViewModelTests)", () => {
  it("total: suma todos los gastos y filtra por divisa", () => {
    expect(stats([gasto(100, "A"), gasto(200, "B")]).total).toBe(300);
    expect(stats([gasto(100, "A"), gasto(50, "A", { divisa: "USD" })], { seleccion: una("PEN") }).total).toBe(100);
  });

  it("las divisas, la del grupo primero", () => {
    expect(stats([gasto(100, "A", { divisa: "USD" }), gasto(50, "A")]).divisas).toEqual(["PEN", "USD"]);
  });

  it("por defecto, «Todas» con varias divisas y la única con una", () => {
    expect(stats([gasto(100, "A"), gasto(50, "A", { divisa: "USD" })]).seleccion).toEqual(TODAS);
    expect(stats([gasto(100, "A")]).seleccion).toEqual(una("PEN"));
  });

  it("los totales por divisa las traen todas", () => {
    const s = stats([gasto(100, "A"), gasto(50, "A", { divisa: "USD" })]);
    expect(porDivisa(s.totales, "total")).toEqual({ PEN: 100, USD: 50 });
  });

  it("la divisa elegida filtra las gráficas", () => {
    const gs = [gasto(100, "A"), gasto(50, "A", { divisa: "USD" })];
    expect(stats(gs, { seleccion: una("PEN") }).total).toBe(100);
    expect(stats(gs, { seleccion: una("USD") }).total).toBe(50);
  });

  it("mi parte por divisa", () => {
    const s = stats([gasto(100, "A", { miParte: 40 }), gasto(50, "A", { divisa: "USD", miParte: 20 })], { yo: "me" });
    expect(porDivisa(s.misPartes, "importe")).toEqual({ PEN: 40, USD: 20 });
  });

  it("mi parte suma mis partes; sin saber quién soy, 0", () => {
    expect(stats([gasto(300, "A", { miParte: 150 }), gasto(200, "B", { miParte: 100 })], { yo: "A" }).miParte).toBe(250);
    const sinYo = stats([gasto(100, "A", { miParte: 50 })], { yo: null });
    expect(sinYo.miParte).toBe(0);
    expect(sinYo.misPartes).toEqual([]);
  });

  it("«¿Quién puso más?» agrupa por quien pagó, de más a menos", () => {
    const s = stats([gasto(100, "alice"), gasto(300, "bob"), gasto(50, "alice")]);
    expect(s.quienPuso).toEqual([
      { clave: "bob", total: 300 },
      { clave: "alice", total: 150 },
    ]);
  });

  it("categorías por subcategoría, con su porcentaje; sin categoría va aparte", () => {
    const s = stats([gasto(200, "A", { categoria: "Comida" }), gasto(100, "A", { categoria: "Transporte" }), gasto(100, "B", { categoria: "Comida" })]);
    expect(s.categorias.map((c) => [c.nombre, c.importe, c.porcentaje])).toEqual([
      ["Comida", 300, 75],
      ["Transporte", 100, 25],
    ]);
    expect(stats([gasto(100, "A")]).categorias.map((c) => c.nombre)).toEqual([null]);
  });

  it("tendencia mensual por mes, en orden", () => {
    const s = stats([gasto(100, "A", { dia: "2026-01-15" }), gasto(200, "A", { dia: "2026-02-10" }), gasto(50, "B", { dia: "2026-02-20" })]);
    expect(s.porMes).toEqual([
      { mes: "2026-01", total: 100 },
      { mes: "2026-02", total: 250 },
    ]);
  });

  it("sin gastos, todo en cero", () => {
    const s = stats([]);
    expect([s.total, s.miParte, s.quienPuso, s.categorias, s.porMes, s.hayGastos]).toEqual([0, 0, [], [], [], false]);
  });

  it("el período «Este mes» deja fuera el mes pasado", () => {
    expect(stats([gasto(100, "A"), gasto(200, "A", { dia: "2026-11-17" })], { periodo: "thisMonth" }).total).toBe(100);
  });

  it("«Todas»: una página por divisa", () => {
    const s = stats([gasto(100, "A"), gasto(50, "B"), gasto(30, "A", { divisa: "USD" })], { seleccion: TODAS });
    const suma = (d: string) => s.porDivisa.find((p) => p.divisa === d)!.quienPuso.reduce((n, q) => n + q.total, 0);
    expect(s.porDivisa).toHaveLength(2);
    expect([suma("PEN"), suma("USD")]).toEqual([150, 30]);
  });

  it("«Todas»: la dona suma lo convertido y lo marca", () => {
    const s = stats([gasto(100, "A", { categoria: "Comida" }), gasto(50, "A", { divisa: "USD", categoria: "Comida" })], { seleccion: TODAS, r: 2 });
    expect(s.categorias.map((c) => [c.nombre, c.importe, c.porcentaje])).toEqual([["Comida", 200, 100]]);
    expect(s.convertido).toBe(true);
  });

  it("«Todas» sin nada que convertir no lleva la marca", () => {
    const s = stats([gasto(100, "A", { categoria: "Comida" }), gasto(40, "A", { categoria: "Transporte" })], { seleccion: TODAS });
    expect(s.convertido).toBe(false);
  });

  it("«Todas»: lo de una sola divisa queda vacío", () => {
    const s = stats([gasto(100, "A"), gasto(50, "A", { divisa: "USD" })], { seleccion: TODAS });
    expect([s.total, s.miParte, s.quienPuso, s.porMes]).toEqual([0, 0, [], []]);
  });

  it("una sola divisa: sin páginas por divisa ni conversión", () => {
    const s = stats([gasto(100, "A"), gasto(50, "A", { divisa: "USD" })], { seleccion: una("PEN") });
    expect(s.porDivisa).toEqual([]);
    expect(s.convertido).toBe(false);
  });

  it("un id repetido no infla el total ni ningún desglose", () => {
    const a = gasto(400, "A", { categoria: "Comida" });
    const s = stats([a, { ...a }, gasto(1700, "B")]);
    expect(s.total).toBe(2100);
    expect(s.totales.map((t) => t.total)).toEqual([2100]);
    const s2 = stats([a, { ...a }, gasto(400, "B", { categoria: "Transporte" })]);
    expect(s2.quienPuso.find((q) => q.clave === "A")!.total).toBe(400);
    expect(s2.categorias.find((c) => c.nombre === "Comida")).toMatchObject({ importe: 400, porcentaje: 50 });
    expect(s2.porMes.reduce((n, m) => n + m.total, 0)).toBe(800);
  });

  it("un id repetido tampoco infla «Todas»", () => {
    const usd = gasto(30, "A", { divisa: "USD", categoria: "Comida" });
    const s = stats([usd, { ...usd }, gasto(100, "B", { categoria: "Comida" })], { seleccion: TODAS, r: 2 });
    const p = s.porDivisa.find((x) => x.divisa === "USD")!;
    expect(p.quienPuso.reduce((n, q) => n + q.total, 0)).toBe(30);
    expect(p.porMes.reduce((n, m) => n + m.total, 0)).toBe(30);
    expect(s.categorias.map((c) => c.importe)).toEqual([160]);
    expect(porDivisa(s.totales, "total").USD).toBe(30);
  });

  it("las divisas salen de la lista ya deduplicada (gana la primera copia)", () => {
    const s = stats([gasto(400, "A", { id: "x" }), gasto(120, "A", { id: "x", divisa: "USD" })]);
    expect(s.divisas).toEqual(["PEN"]);
    expect(s.totales.map((t) => t.divisa)).toEqual(["PEN"]);
    expect(s.total).toBe(400);
  });

  it("el total coincide con la barra del presupuesto", () => {
    const gs = [
      gasto(400, "A", { id: "igual" }),
      gasto(400, "A", { id: "igual" }),
      gasto(50, "B", { id: "distinto" }),
      gasto(80, "B", { id: "distinto" }),
      gasto(1700, "B"),
      gasto(900, "B", { saldoInicial: true }),
    ];
    const p = presupuestoDeGrupo(3000, "PEN", gs, tasa(1))!;
    expect(p.gastado).toBe(2150);
    expect(stats(gs).total).toBe(p.gastado);
  });

  it("propio de la web: el total por categorías es el total del grupo", () => {
    const gs = [
      gasto(120.5, "A", { categoria: "Comida" }),
      gasto(79.25, "B", { categoria: "Transporte" }),
      gasto(33.33, "A"),
      gasto(16.67, "C", { categoria: "Comida" }),
      gasto(500, "A", { saldoInicial: true, categoria: "Comida" }),
    ];
    const s = stats(gs);
    expect(s.categorias.reduce((n, c) => n + c.importe, 0)).toBeCloseTo(s.total, 9);
    expect(s.categorias.reduce((n, c) => n + c.porcentaje, 0)).toBeCloseTo(100, 9);
  });

  it("propio de la web: el inicio de cada período", () => {
    expect(desdeDelPeriodo("thisMonth", HOY)).toBe("2026-12-01");
    expect(desdeDelPeriodo("last3Months", HOY)).toBe("2026-09-01");
    expect(desdeDelPeriodo("last6Months", "2026-02-10")).toBe("2025-08-01");
    expect(desdeDelPeriodo("thisYear", HOY)).toBe("2026-01-01");
    expect(desdeDelPeriodo("allTime", HOY)).toBeNull();
  });

  it("propio de la web: el conversor de las tasas del servidor", () => {
    const c = conversorDeTasas({ USD: 3.75, EUR: 4 }, "PEN");
    expect(c(10, "USD", "PEN")).toBe(37.5);
    expect(c(37.5, "PEN", "USD")).toBe(10);
    expect(c(8, "EUR", "USD")).toBeCloseTo(8.5333, 4);
    expect(c(5, "JPY", "PEN")).toBe(5);
  });
});

// ─── Presupuesto (GroupBudgetLogicTests) ───────────────────────────────────────────────────────────────────────

const pg = (importe: number, o: { id?: string; divisa?: string; saldoInicial?: boolean } = {}) => ({
  id: o.id ?? `b${++n}`,
  importe,
  divisa: o.divisa ?? "PEN",
  saldoInicial: o.saldoInicial ?? false,
});
const pres = (limite: number | null, gastos: ReturnType<typeof pg>[], r = 1, divisa = "PEN") => presupuestoDeGrupo(limite, divisa, gastos, tasa(r));

describe("presupuesto del grupo (GroupBudgetLogicTests)", () => {
  it("sin tope, o con uno no positivo o no finito, no hay presupuesto", () => {
    expect(pres(null, [pg(100)])).toBeNull();
    expect(pres(0, [pg(100)])).toBeNull();
    expect(pres(-50, [pg(100)])).toBeNull();
    expect(pres(Number.NaN, [pg(100)])).toBeNull();
    expect(pres(Number.POSITIVE_INFINITY, [pg(100)])).toBeNull();
  });

  it("sin gastos, en cero", () => {
    expect(pres(3000, [])).toMatchObject({ gastado: 0, porcentaje: 0, pasado: false, queda: 3000 });
  });

  it("suma el total de cada gasto", () => {
    expect(pres(1000, [pg(300), pg(150), pg(50)])).toMatchObject({ gastado: 500, porcentaje: 50 });
  });

  it("el saldo inicial no es gasto", () => {
    expect(pres(1000, [pg(400, { saldoInicial: true }), pg(100)])!.gastado).toBe(100);
  });

  it("un id repetido no infla el total", () => {
    expect(pres(1000, [pg(300, { id: "x" }), pg(300, { id: "x" }), pg(100)])!.gastado).toBe(400);
  });

  it("un gasto saldado sigue contando (la entrada ni lo mira)", () => {
    expect(pres(1000, [pg(200)])!.gastado).toBe(200);
  });

  it("un importe no finito no contamina, tampoco en otra divisa", () => {
    expect(pres(1000, [pg(Number.NaN), pg(250)])!.gastado).toBe(250);
    expect(pres(1000, [pg(Number.NaN, { divisa: "USD" }), pg(Number.POSITIVE_INFINITY, { divisa: "USD" }), pg(250)], 3)!.gastado).toBe(250);
  });

  it("otras divisas se convierten y el total va marcado como estimado", () => {
    expect(pres(1000, [pg(100), pg(100, { divisa: "USD" })], 3)!.gastado).toBe(400);
    expect(pres(1000, [pg(100, { divisa: "USD" })], 3)!.estimado).toBe(true);
    expect(pres(1000, [pg(100), pg(200)], 3)).toMatchObject({ estimado: false, gastado: 300 });
    expect(pres(1000, [pg(10)], 1, "EUR")!.divisa).toBe("EUR");
  });

  it("pasarse no recorta el porcentaje y lo que queda nunca es negativo", () => {
    expect(pres(1000, [pg(1500)])).toMatchObject({ porcentaje: 150, pasado: true, exceso: 500, queda: 0 });
  });

  it("gastar justo el tope no es pasarse, tampoco sumando varios importes", () => {
    expect(pres(1000, [pg(1000)])).toMatchObject({ porcentaje: 100, pasado: false, exceso: 0, queda: 0 });
    expect(pres(1000, [pg(915.69), pg(53.48), pg(30.83)])).toMatchObject({ gastado: 1000, pasado: false, exceso: 0 });
  });

  it("un céntimo de más sí es pasarse", () => {
    const p = pres(1000, [pg(1000.01)])!;
    expect(p.pasado).toBe(true);
    expect(p.exceso).toBeGreaterThan(0);
  });

  it("los umbrales de aviso", () => {
    expect(umbralesNuevos(80, [50])).toEqual([75]);
    expect(umbralesNuevos(100, [])).toEqual([50, 75, 90, 100]);
    expect(umbralesNuevos(120, [50, 75, 90, 100])).toEqual([]);
    expect(umbralesNuevos(49.9, [])).toEqual([]);
    expect(umbralesNuevos(95, [])).toEqual([50, 75, 90]);
    expect(umbralesNuevos(Number.NaN, [])).toEqual([]);
    expect([...UMBRALES_PRESUPUESTO]).toEqual([50, 75, 90, 100]);
  });
});

// ─── Resumen para compartir (GroupShareableSummaryLogicTests) ─────────────────────────────────────────────────

const ANA = "AAAAAAAA-0000-0000-0000-000000000001";
const BETO = "BBBBBBBB-0000-0000-0000-000000000002";
const CARLA = "CCCCCCCC-0000-0000-0000-000000000003";
const NOMBRES: Record<string, string> = { [ANA]: "Ana", [BETO]: "Beto", [CARLA]: "Carla" };

type Gr = EntradaResumen["gastos"][number];
type Pa = EntradaResumen["partes"][number];
const rg = (importe: number, pagadoPor: string, o: Partial<Gr> = {}): Gr => ({ id: `r${++n}`, importe, divisa: "PEN", pagadoPor, saldoInicial: false, saldado: false, ...o });
const rp = (gasto: Gr | string, miembro: string, importe: number, id?: string): Pa => ({ id: id ?? `s${++n}`, gasto: typeof gasto === "string" ? gasto : gasto.id, miembro, importe });
const resumen = (gastos: Gr[], partes: Pa[], o: Partial<EntradaResumen> = {}, r = 3.75) =>
  resumenDeGrupo({ divisa: "PEN", simplificar: false, unaSolaMoneda: false, gastos, partes, pagos: [], nombre: (k) => NOMBRES[k] ?? null, ...o }, tasa(r));

describe("resumen para compartir (GroupShareableSummaryLogicTests)", () => {
  it("total, quién pagó qué y los pagos para saldar", () => {
    const e = rg(900, ANA);
    const r = resumen([e], [rp(e, ANA, 300), rp(e, BETO, 300), rp(e, CARLA, 300)]);
    expect(r.bloques).toHaveLength(1);
    const b = r.bloques[0]!;
    expect([b.divisa, b.total, b.miembros.length]).toEqual(["PEN", 900, 3]);
    expect(b.miembros[0]).toMatchObject({ nombre: "Ana", pago: 900, leTocaba: 300 });
    expect(b.miembros.every((m) => m.leTocaba === 300)).toBe(true);
    expect(b.pagos).toHaveLength(2);
    expect(b.pagos.every((p) => p.aNombre === "Ana" && p.importe === 300)).toBe(true);
    expect(new Set(b.pagos.map((p) => p.deNombre))).toEqual(new Set(["Beto", "Carla"]));
    expect(r.todoSaldado).toBe(false);
  });

  it("dos divisas dan dos bloques y ningún total las mezcla", () => {
    const pen = rg(200, ANA);
    const usd = rg(50, BETO, { divisa: "USD" });
    const r = resumen([pen, usd], [rp(pen, ANA, 100), rp(pen, BETO, 100), rp(usd, ANA, 25), rp(usd, BETO, 25)]);
    expect(r.bloques.map((b) => [b.divisa, b.total])).toEqual([
      ["PEN", 200],
      ["USD", 50],
    ]);
    expect(r.bloques[0]!.pagos.map((p) => p.importe)).toEqual([100]);
    expect(r.bloques[1]!.pagos.map((p) => p.importe)).toEqual([25]);
  });

  it("el saldo inicial no suma al total, pero sí genera pago", () => {
    const ap = rg(500, ANA, { saldoInicial: true });
    const real = rg(100, ANA);
    const b = resumen([ap, real], [rp(ap, BETO, 500), rp(real, ANA, 50), rp(real, BETO, 50)]).bloques[0]!;
    expect(b.total).toBe(100);
    expect(b.miembros.find((m) => m.nombre === "Ana")!.pago).toBe(100);
    expect(b.pagos.map((p) => p.importe)).toEqual([550]);
  });

  it("una divisa con deuda y sin gasto real igual tiene su bloque", () => {
    const pen = rg(100, ANA);
    const usd = rg(80, ANA, { divisa: "USD", saldoInicial: true });
    const r = resumen([pen, usd], [rp(pen, ANA, 50), rp(pen, BETO, 50), rp(usd, BETO, 80)]);
    expect(r.bloques).toHaveLength(2);
    const b = r.bloques.find((x) => x.divisa === "USD")!;
    expect([b.total, b.miembros, b.conGasto]).toEqual([0, [], false]);
    expect(b.pagos.map((p) => [p.deNombre, p.importe])).toEqual([["Beto", 80]]);
  });

  it("con «Simplificar» apagado, los pagos son los de Saldos", () => {
    const e1 = rg(100, BETO);
    const e2 = rg(100, CARLA);
    const b = resumen([e1, e2], [rp(e1, ANA, 100), rp(e2, BETO, 100)]).bloques[0]!;
    expect(new Set(b.pagos.map((p) => `${p.deNombre}→${p.aNombre}:${p.importe}`))).toEqual(new Set(["Ana→Beto:100", "Beto→Carla:100"]));
  });

  it("con «Simplificar» encendido, un solo pago", () => {
    const e1 = rg(100, BETO);
    const e2 = rg(100, CARLA);
    const b = resumen([e1, e2], [rp(e1, ANA, 100), rp(e2, BETO, 100)], { simplificar: true }).bloques[0]!;
    expect(b.pagos.map((p) => [p.deNombre, p.aNombre, p.importe])).toEqual([["Ana", "Carla", 100]]);
  });

  it("un gasto duplicado no infla el total", () => {
    const e = rg(300, ANA, { id: "x" });
    const b = resumen([e, { ...e }], [rp("x", ANA, 150), rp("x", BETO, 150)]).bloques[0]!;
    expect(b.total).toBe(300);
    expect(b.miembros.find((m) => m.nombre === "Ana")!.pago).toBe(300);
  });

  it("lo pagado por cada miembro suma el total del bloque", () => {
    const e1 = rg(120.5, ANA);
    const e2 = rg(79.5, BETO);
    const b = resumen([e1, e2], [rp(e1, ANA, 60.25), rp(e1, BETO, 60.25), rp(e2, ANA, 39.75), rp(e2, BETO, 39.75)]).bloques[0]!;
    expect(b.miembros.reduce((s, m) => s + m.pago, 0)).toBe(b.total);
  });

  it("si los repartos guardados no suman el gasto, no se cuadran", () => {
    const e = rg(50, ANA);
    const b = resumen([e], [ANA, BETO, CARLA].map((m) => rp(e, m, 16.67))).bloques[0]!;
    expect(b.total).toBe(50);
    expect(b.miembros.every((m) => m.leTocaba === 16.67)).toBe(true);
    expect(Math.abs(b.miembros.reduce((s, m) => s + m.leTocaba, 0) - 50.01)).toBeLessThan(0.001);
  });

  it("los repartos duplicados no inflan «Le tocaba»", () => {
    const e = rg(300, ANA, { id: "x" });
    const b = resumen([e], [rp("x", BETO, 300, "dup"), rp("x", BETO, 300, "dup")]).bloques[0]!;
    expect(b.total).toBe(300);
    expect(b.miembros.find((m) => m.nombre === "Beto")!.leTocaba).toBe(300);
    expect(b.pagos.map((p) => p.importe)).toEqual([300]);
  });

  it("«una sola moneda»: una deuda liquidada en la divisa del grupo queda saldada", () => {
    const usd = rg(100, ANA, { divisa: "USD" });
    const r = resumen([usd], [rp(usd, ANA, 50), rp(usd, BETO, 50)], {
      unaSolaMoneda: true,
      pagos: [{ de: BETO, a: ANA, importe: 50 * 3.75, divisa: "PEN", confirmado: true }],
    });
    expect(r.bloques.every((b) => b.pagos.length === 0)).toBe(true);
    expect(r.todoSaldado).toBe(true);
    const pen = r.bloques.find((b) => b.conPagos)!;
    expect([pen.divisa, pen.saldado, pen.conGasto]).toEqual(["PEN", true, false]);
    const b = r.bloques.find((x) => x.divisa === "USD")!;
    expect([b.conPagos, b.saldado, b.total]).toEqual([false, false, 100]);
  });

  it("«una sola moneda»: los pagos van solo en la del grupo, marcados como convertidos", () => {
    const usd = rg(100, ANA, { divisa: "USD" });
    const r = resumen([usd], [rp(usd, ANA, 50), rp(usd, BETO, 50)], { unaSolaMoneda: true });
    const pen = r.bloques.find((b) => b.divisa === "PEN")!;
    expect([pen.conPagos, pen.convertidos, pen.total]).toEqual([true, true, 0]);
    expect(pen.pagos.map((p) => p.deNombre)).toEqual(["Beto"]);
    const b = r.bloques.find((x) => x.divisa === "USD")!;
    expect([b.pagos, b.conPagos]).toEqual([[], false]);
  });

  it("un pago confirmado cierra la deuda y el resumen lo dice", () => {
    const e = rg(100, ANA);
    const r = resumen([e], [rp(e, ANA, 50), rp(e, BETO, 50)], { pagos: [{ de: BETO, a: ANA, importe: 50, divisa: "PEN", confirmado: true }] });
    const b = r.bloques[0]!;
    expect([b.total, b.pagos, b.saldado, r.todoSaldado]).toEqual([100, [], true, true]);
  });

  it("un gasto saldado cuenta en el total pero no genera pago", () => {
    const e = rg(240, ANA, { saldado: true });
    const b = resumen([e], [rp(e, ANA, 120), rp(e, BETO, 120)]).bloques[0]!;
    expect([b.total, b.pagos]).toEqual([240, []]);
  });

  it("la divisa del grupo abre el resumen aunque vaya última en el alfabeto", () => {
    const usd = rg(100, ANA, { divisa: "USD" });
    const eur = rg(40, BETO, { divisa: "EUR" });
    const r = resumen([eur, usd], [rp(usd, ANA, 100), rp(eur, BETO, 40)], { divisa: "USD" });
    expect(r.bloques.map((b) => b.divisa)).toEqual(["USD", "EUR"]);
  });

  it("los miembros van por lo que pusieron, de más a menos", () => {
    const gs = [rg(10, CARLA), rg(300, ANA), rg(90, BETO)];
    const b = resumen(gs, gs.flatMap((e) => [ANA, BETO, CARLA].map((m) => rp(e, m, e.importe / 3)))).bloques[0]!;
    expect(b.miembros.map((m) => [m.nombre, m.pago])).toEqual([
      ["Ana", 300],
      ["Beto", 90],
      ["Carla", 10],
    ]);
  });

  it("un miembro que ya no está sale sin nombre, nunca con su clave", () => {
    const e = rg(60, "fantasma");
    const r = resumen([e], [rp(e, ANA, 30), rp(e, "fantasma", 30)]);
    expect(r.bloques[0]!.miembros.find((m) => m.clave === "fantasma")!.nombre).toBeNull();
    const t = textoDelResumen("Cusco", "17 dic", r, textos(TEXTOS.es));
    expect(t).toContain("Sin nombre — ");
    expect(t).not.toContain("fantasma");
  });

  it("sin gastos ni deudas, vacío y saldado", () => {
    const r = resumen([], []);
    expect([r.vacio, r.bloques, r.todoSaldado]).toEqual([true, [], true]);
  });

  it("construirlo no toca los datos", () => {
    const e = rg(100, ANA);
    const partes = [rp(e, BETO, 100)];
    const pagos = [{ de: BETO, a: ANA, importe: 20, divisa: "PEN", confirmado: true }];
    const antes = JSON.stringify([e, partes, pagos]);
    resumen([e], partes, { pagos });
    expect(JSON.stringify([e, partes, pagos])).toBe(antes);
  });
});

// ─── El texto, en tercera persona y en los 16 idiomas ──────────────────────────────────────────────────────────

const textos = (x: (typeof TEXTOS)["es"]) => ({
  totalGastado: x.resumenTotal,
  pago: x.pago,
  leTocaba: x.leTocaba,
  paraQuedarAMano: x.paraQuedarAMano,
  todoSaldado: x.todoSaldado,
  sinNombre: x.sinNombre,
  hechoCon: x.hechoCon,
  nombre: (s: string) => s,
  dinero: (v: number, d: string, a: boolean) => `${a ? "≈ " : ""}${d} ${v.toFixed(2)}`,
});

describe("el texto del resumen", () => {
  const e1 = rg(900, ANA);
  const usd = rg(60, BETO, { divisa: "USD" });
  const r = resumen([e1, usd], [rp(e1, ANA, 300), rp(e1, BETO, 300), rp(e1, CARLA, 300), rp(usd, ANA, 30), rp(usd, BETO, 30)]);

  it("en el orden de la imagen", () => {
    expect(textoDelResumen("Viaje a Cusco", "17 de diciembre de 2026", r, textos(TEXTOS.es)).split("\n")).toEqual([
      "Viaje a Cusco",
      "17 de diciembre de 2026",
      "",
      "Total gastado: PEN 900.00",
      "Ana — Pagó PEN 900.00, Le tocaba PEN 300.00",
      "Beto — Pagó PEN 0.00, Le tocaba PEN 300.00",
      "Carla — Pagó PEN 0.00, Le tocaba PEN 300.00",
      "Para quedar a mano:",
      "Beto → Ana: PEN 300.00",
      "Carla → Ana: PEN 300.00",
      "",
      "Total gastado: USD 60.00",
      "Beto — Pagó USD 60.00, Le tocaba USD 30.00",
      "Ana — Pagó USD 0.00, Le tocaba USD 30.00",
      "Para quedar a mano:",
      "Ana → Beto: USD 30.00",
      "",
      "Hecho con Yala",
    ]);
  });

  it("todo saldado lo dice", () => {
    const e = rg(100, ANA);
    const s = resumen([e], [rp(e, ANA, 50), rp(e, BETO, 50)], { pagos: [{ de: BETO, a: ANA, importe: 50, divisa: "PEN", confirmado: true }] });
    expect(textoDelResumen("G", "hoy", s, textos(TEXTOS.es))).toContain("\n¡Todo saldado!\n");
  });

  for (const { code } of LANGS) {
    it(`${code}: ni «Tú», ni «Yo», ni «Me deben» — habla del grupo en tercera persona`, async () => {
      const web = await loadLang(code);
      const t = textoDelResumen("Grupo", "hoy", r, textos(TEXTOS[code]));
      // Las palabras de la web para «tú» y para «te deben» / «debes» en este idioma, sin la cifra.
      const prohibidas = [web.grp.tu, web.grp.teDeben("").trim(), web.grp.debes("").trim(), "Yo", "Me deben"];
      for (const p of prohibidas) expect(t.toLocaleLowerCase(code)).not.toMatch(new RegExp(`(^|[^\\p{L}])${p.toLocaleLowerCase(code)}([^\\p{L}]|$)`, "u"));
      // Ningún texto suelto del resumen trae un nombre: los nombres los pone quien lo arma.
      expect(t).not.toContain(web.grp.tu);
    });
  }
});

// ─── El CSV (GroupsExportBuilder) ──────────────────────────────────────────────────────────────────────────────

describe("el CSV del grupo", () => {
  const t = { cabeceras: ["Grupo", "Tipo", "Fecha", "Descripción", "De", "Para", "Pagó", "Monto", "Mi parte", "Moneda"], gasto: "Gasto", pago: "Pago", miBalance: "Mi balance", nombre: (s: string) => s };

  it("gastos, pagos y mi balance, con el formato de la app", () => {
    const csv = csvDeGrupos(
      [
        {
          grupo: "Viaje, Cusco",
          gastos: [{ dia: "2026-11-10", descripcion: 'Cena "buena"', pagadoPor: "Ana", importe: 99.99, miParte: 33.333, divisa: "PEN" }],
          pagos: [{ dia: "2026-11-20", de: "Luis", a: "Ana", importe: 200, divisa: "PEN" }],
          miBalance: [
            { divisa: "USD", neto: -12.5 },
            { divisa: "PEN", neto: -0.001 },
          ],
          esMiembro: true,
        },
      ],
      t,
    );
    expect(csv.split("\n")).toEqual([
      "Grupo,Tipo,Fecha,Descripción,De,Para,Pagó,Monto,Mi parte,Moneda",
      '"Viaje, Cusco",Gasto,2026-11-10,"Cena ""buena""",,,Ana,99.99,33.33,PEN',
      '"Viaje, Cusco",Pago,2026-11-20,,Luis,Ana,,200.00,,PEN',
      '"Viaje, Cusco",Mi balance,,,,,,0.00,,PEN',
      '"Viaje, Cusco",Mi balance,,,,,,-12.50,,USD',
    ]);
  });

  it("sin ser miembro, sin mi parte ni mi balance", () => {
    const csv = csvDeGrupos([{ grupo: "G", gastos: [{ dia: null, descripcion: "x", pagadoPor: "Ana", importe: 10, miParte: null, divisa: "PEN" }], pagos: [], miBalance: [{ divisa: "PEN", neto: 5 }], esMiembro: false }], t);
    expect(csv.split("\n")).toEqual([t.cabeceras.join(","), "G,Gasto,,x,,,Ana,10.00,,PEN"]);
  });
});

// ─── Lo que manda el servidor ──────────────────────────────────────────────────────────────────────────────────

const YO = "11111111-0000-4000-8000-000000000001";
const LUIS = "22222222-0000-4000-8000-000000000002";
type Fila = Record<string, unknown>;
const miembro = (member_key: string, display_name: string): Fila => ({ member_key, user_id: member_key, display_name, role: "member", status: "active" });
const fila = (sync_id: string, amount: number, paga: string, partes: [string, number][], o: Fila = {}) => ({
  e: { sync_id, amount: amount.toFixed(4), currency_code: "PEN", paid_by_member_key: paga, is_settled: false, expense_description: sync_id, date: "2026-11-10T17:00:00Z", ...o },
  s: partes.map(([member_key, x], i) => ({ sync_id: `${sync_id}-${i}`, expense_id: sync_id, member_key, amount: x.toFixed(4) })),
});

function grupo(meta: Fila = {}): WebGroupRows {
  const gs = [
    fila("Hotel", 600, YO, [[YO, 300], [LUIS, 300]], { subcategory_name: "Alojamiento" }),
    fila("Taxi", 40, LUIS, [[YO, 15], [YO, 5], [LUIS, 20]]),
    fila("Museo", 30, LUIS, [[YO, 15], [LUIS, 15]], { currency_code: "USD" }),
    fila("Deuda vieja", 100, YO, [[LUIS, 100]], { is_opening_balance: true }),
  ];
  return {
    group_id: "SplitGroup-cusco",
    me: YO,
    group: { group_id: "SplitGroup-cusco", name: "Cusco", currency_code: "PEN", ...meta },
    members: [miembro(YO, "Ana"), miembro(LUIS, "Luis")],
    expenses: gs.map((g) => g.e),
    shares: gs.flatMap((g) => g.s),
    settlements: [],
  };
}

async function detalle(filas: WebGroupRows[]): Promise<GrupoDetalle> {
  const gw: GroupsReaderBinding = { snapshot: async (_t, only) => ({ ok: true, truncated: false, groups: filas.filter((g) => !only || g.group_id === only) }) };
  const w: World = await world({ GATEWAY_GROUPS: gw });
  await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test", kind: "complete" }));
  const r = await w.browser.request("/api/grupos/detalle?id=SplitGroup-cusco");
  expect(r.status).toBe(200);
  return (await r.json()) as GrupoDetalle;
}

describe("el servidor: lo que necesitan Estadísticas, el presupuesto y el resumen", () => {
  it("cada gasto trae la clave de quien pagó y la suma de mis partes", async () => {
    const d = await detalle([grupo()]);
    const g = (id: string) => d.gastos.find((x) => x.id === id)!;
    expect(d.yo).toBe(YO);
    expect([g("Hotel").pagadoPorClave, g("Hotel").miParte]).toEqual([YO, 300]);
    expect([g("Taxi").pagadoPorClave, g("Taxi").miParte]).toEqual([LUIS, 20]);
    expect(g("Deuda vieja").miParte).toBeNull();
  });

  it("las tasas van a la divisa del grupo, solo de las otras divisas", async () => {
    const d = await detalle([grupo()]);
    expect(Object.keys(d.tasas)).toEqual(["USD"]);
  });

  it("sin la columna del tope, no hay presupuesto y el resto carga", async () => {
    const d = await detalle([grupo()]);
    expect(d.presupuesto).toBeNull();
    expect(d.gastos).toHaveLength(4);
  });

  it("con tope, el gastado deja fuera el saldo inicial", async () => {
    const d = await detalle([grupo({ budget_limit_amount: "1000.0000" })]);
    expect(d.presupuesto).toMatchObject({ limite: 1000, divisa: "PEN", estimado: true });
    expect(d.presupuesto!.gastado).toBeGreaterThan(640);
    expect(d.presupuesto!.gastado).toBeLessThan(640 + 30 * 10);
  });

  it("el resumen: el total por divisa y los nombres, nunca «Tú»", async () => {
    const d = await detalle([grupo()]);
    const pen = d.resumen.bloques.find((b) => b.divisa === "PEN")!;
    expect(pen.total).toBe(640);
    expect(pen.miembros.map((m) => [m.nombre, m.pago, m.leTocaba])).toEqual([
      ["Ana", 600, 320],
      ["Luis", 40, 320],
    ]);
    // Luis le debe a Ana 300 del hotel + 100 de la deuda vieja − 20 del taxi.
    expect(pen.pagos.map((p) => [p.deNombre, p.aNombre, p.importe])).toEqual([["Luis", "Ana", 380]]);
    expect(JSON.stringify(d.resumen)).not.toContain('"Tú"');
  });

  it("mi balance para el CSV, por divisa y sin consolidar", async () => {
    const d = await detalle([grupo()]);
    const m = Object.fromEntries(d.miBalance.map((b) => [b.divisa, b.neto]));
    expect(m.PEN).toBeCloseTo(380, 6);
    expect(m.USD).toBeCloseTo(-15, 6);
  });
});
