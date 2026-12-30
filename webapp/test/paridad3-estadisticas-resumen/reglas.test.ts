/** Las reglas de lo que Estadísticas dice con palabras (YAL-874), con los casos de la app. */
import { beforeEach, describe, expect, it } from "vitest";
import { tFrases as tf } from "../../src/client/i18n/areas/estadisticas-frases";
import { contraElegida, deUnVistazo, eligeContra, enPocasPalabras, nombreDelAnterior, opcionesDeContra, recordarContra, tramoEnFrase, unAnioAntes, verElAnterior } from "../../src/client/app/estadisticas/contra";
import { prolongar } from "../../src/client/app/estadisticas/calculos";
import { accionesDeHoy, type ParaDecidir, type PresupuestoParaDecidir } from "../../src/client/app/estadisticas/decidir";
import { comparacionDe, flujoDe, observacionesDe, pocasPalabras, rachaDe, unVistazo, type LoDelResumen, type LoDeTendencias } from "../../src/client/app/estadisticas/hallazgos";
import { guardarEstado, leerEstado, type Trozo, type TrozoCategoria } from "../../src/client/app/estadisticas/tipos";
import { anteriorEntero } from "../../src/client/app/panel/gasto";
import { conQueSeCompara, eligeContra as delServidor } from "../../src/worker/lecturas/estadisticas";
import { ritmoHormiga } from "../../src/worker/lecturas/hormiga";
import { PERIODOS, type Calendario, type Periodo } from "../../src/worker/lecturas/periodos";
import { finDeLaProyeccion } from "../../src/worker/lecturas/proyeccionDias";

const cal: Calendario = { hoy: "2026-12-29", primerDia: 2, diaDeCobro: 25 };
const p = (tipo: Periodo["tipo"]): Periodo => (tipo === "rango" ? { tipo, desde: "2026-12-05", hasta: "2026-12-20" } : { tipo });

describe("«Comparado con» (EST-11)", () => {
  beforeEach(() => recordarContra("anterior"));
  it("la página elige en los mismos períodos que el servidor", () => {
    for (const tipo of PERIODOS) expect(eligeContra(p(tipo)), tipo).toBe(delServidor(p(tipo)));
  });
  it("nombra las opciones y el tramo como la app", () => {
    expect(opcionesDeContra(p("mes"), cal)).toEqual([["anterior", "Con el mes anterior"], ["anio", "Con diciembre de 2025"]]);
    expect(opcionesDeContra(p("semana"), cal)[0]![1]).toBe("Con la semana anterior");
    expect(opcionesDeContra(p("cobro"), cal)[0]![1]).toBe("Con el período anterior");
    expect(tf.comparadoCon(tramoEnFrase(conQueSeCompara(p("mes"), "anterior", cal)!, cal.hoy))).toMatch(/^Comparado con el 1.29 de noviembre$/);
    expect(tramoEnFrase(conQueSeCompara(p("mes"), "anio", cal)!, cal.hoy)).toMatch(/2025/);
    expect(verElAnterior(p("mes"), "anterior", cal)).toBe("Ver el mes anterior");
    expect(verElAnterior(p("mes"), "anio", cal)).toBe("Ver el año anterior");
    expect(nombreDelAnterior(p("mes"), { desde: "2025-12-01", hasta: "2025-12-29" }, cal)).toBe("diciembre de 2025");
    expect([unAnioAntes("2028-02-29"), unAnioAntes("2026-12-29")]).toEqual(["2027-02-28", "2025-12-29"]);
  });
  it("lo elegido viaja en el estado y se recuerda para Reportes; un estado de antes no trae nada", () => {
    const e = leerEstado(guardarEstado({ ...leerEstado(""), contra: "anio" }));
    expect(e.contra).toBe("anio");
    expect(leerEstado('{"tab":"tendencias"}').contra).toBeUndefined();
    expect(leerEstado('{"contra":"siglo"}').contra).toBeUndefined();
    recordarContra("anio");
    expect(contraElegida()).toBe("anio");
  });
  it("con el año pasado, la línea entera es la del mismo mes de hace un año", () => {
    expect(anteriorEntero(p("mes"), cal, "anio")).toEqual({ tipo: "rango", desde: "2025-12-01", hasta: "2025-12-31" });
    expect(anteriorEntero(p("mes"), cal)).toEqual({ tipo: "pasado" });
    expect(anteriorEntero(p("cobro"), cal, "anio")).toBeNull();
  });
});

describe("hasta dónde se proyecta (EST-12)", () => {
  it.each([["semana", "2027-01-03"], ["mes", "2026-12-31"], ["cobro", "2027-01-24"], ["anio", "2026-12-31"], ["7dias", null], ["30dias", null], ["pasado", null], ["todo", null], ["rango", null]] as const)("%s: %s", (tipo, dia) => expect(finDeLaProyeccion(p(tipo), cal)).toBe(dia));
  it("un rango propio, hasta su final; el último día del mes, nada", () => {
    expect(finDeLaProyeccion({ tipo: "rango", desde: "2026-12-20", hasta: "2027-01-10" }, cal)).toBe("2027-01-10");
    expect(finDeLaProyeccion(p("mes"), { ...cal, hoy: "2026-12-31" })).toBeNull();
  });
  it("con la curva por meses, un punto por mes y el de hoy se queda como está", () => {
    const mes = (m: string, hasta: string) => ({ desde: `2026-${m}-01`, hasta: `2026-${m}-${hasta}` });
    const r = prolongar({ agrupacion: "mes", tramos: [mes("09", "30"), mes("10", "15")] }, [100, 80], null, ["2026-10-16", "2026-10-31", "2026-11-01", "2026-11-30"], [-1, -10, -11, -40], "2026-10-15")!;
    expect(r).toMatchObject({ ahora: [100, 80], puntos: [null, 80, 40], cierre: 40 });
    expect(r.tramos.at(-1)).toEqual({ desde: "2026-11-01", hasta: "2026-11-30" });
  });
});

describe("«Tu mes en pocas palabras» (EST-13)", () => {
  const h = (gastos: number[], ingresos: number[] = gastos.map(() => 0)) => gastos.map((g, i) => ({ desde: `2026-${String(i + 1).padStart(2, "0")}-01`, gastos: g, ingresos: ingresos[i]! }));

  it("una racha son tres pasos seguidos de un 5 % o más, desde el último", () => {
    expect(rachaDe("gastos", h([100, 110, 121, 134]), "meses")).toEqual({ de: "racha", sube: true, periodos: 3, unidad: "meses" });
    expect(rachaDe("gastos", h([200, 180, 160, 140]), "meses")).toMatchObject({ sube: false, periodos: 3 });
    expect(rachaDe("gastos", h([100, 110, 121]), "meses")).toBeNull();
    expect(rachaDe("gastos", h([100, 110, 112, 130]), "meses")).toBeNull();
    expect(rachaDe("gastos", h([0, 110, 121, 134]), "meses")).toBeNull();
    expect(rachaDe("gastos", h([100, 110, 121, 134]), null)).toBeNull();
  });
  it("en el saldo cuentan los períodos en que sobró", () => {
    expect(rachaDe("saldo", h([10, 10, 10, 10], [0, 20, 30, 11]), "meses")).toEqual({ de: "racha", sube: true, periodos: 3, unidad: "meses" });
    expect(rachaDe("saldo", h([10, 10, 10], [5, 5, 10]), "meses")).toBeNull();
  });
  it("contra el anterior: estable por debajo del 5 %, y con el anterior en cero no hay con qué comparar", () => {
    expect(comparacionDe(104, 100)).toMatchObject({ tipo: "estable" });
    expect(comparacionDe(2000, 1600)).toMatchObject({ tipo: "sube", porcentaje: 25 });
    expect(comparacionDe(2000, 2500)).toMatchObject({ tipo: "baja", porcentaje: 20 });
    expect(comparacionDe(5, 0)).toMatchObject({ tipo: "sin_anterior" });
    expect(comparacionDe(0, 0)).toMatchObject({ tipo: "estable" });
  });
  it("qué parte del gasto cubrieron los ingresos; en rojo se trunca", () => {
    expect(flujoDe({ ingresos: 996, gastos: 1000 }, false)).toMatchObject({ tipo: "no_cubre", porcentaje: 99 });
    expect(flujoDe({ ingresos: 1500, gastos: 1000 }, true)).toMatchObject({ tipo: "cubre", porcentaje: 150, enCurso: true });
    expect(flujoDe({ ingresos: 0, gastos: 10 }, true)).toEqual({ de: "flujo", tipo: "sin_ingresos" });
    expect(flujoDe({ ingresos: 10, gastos: 0 }, true)).toBeNull();
  });
  it("una frase por gráfica, en orden; con racha se calla «se mantiene estable»; en «Solo gastos», sin ingresos", () => {
    const base: LoDeTendencias = { metrica: "gastos", ahora: 100, antes: 100, seCompara: true, historia: { unidad: "meses", periodos: h([100, 110, 121, 134]) }, total: { ingresos: 200, gastos: 100 }, enCurso: true, soloGastos: false, dia: { dia: 7, tipo: "habitual", importe: 40, veces: 4 } };
    expect(pocasPalabras(base).map((f) => f.de)).toEqual(["racha", "flujo", "dia"]);
    expect(pocasPalabras({ ...base, ahora: 150 }).map((f) => f.de)).toEqual(["racha", "comparacion", "flujo", "dia"]);
    expect(pocasPalabras({ ...base, historia: null, soloGastos: true, dia: null }).map((f) => f.de)).toEqual(["comparacion"]);
    expect(pocasPalabras({ ...base, historia: null, seCompara: false }).map((f) => f.de)).toEqual(["flujo", "dia"]);
  });
  it("el título dice el período", () => {
    expect([enPocasPalabras(p("mes")), enPocasPalabras(p("anio")), enPocasPalabras(p("cobro"))]).toEqual(["Tu mes en pocas palabras", "Tu año en pocas palabras", "Tu período en pocas palabras"]);
    expect(deUnVistazo(p("semana"))).toBe("Tu semana de un vistazo");
  });
});

const trozo = (nombre: string | null, importe: number, porcentaje: number, variacion: number | null, over: Partial<Trozo> = {}): Trozo => ({ id: nombre, nombre, categoria: nombre, categoria_id: nombre, importe, porcentaje, movimientos: 1, aproximado: false, anterior: null, variacion, icono: null, color: null, ...over });
const cat = (nombre: string | null, importe: number, porcentaje: number, variacion: number | null, subcategorias: Trozo[] = []): TrozoCategoria => ({ ...trozo(nombre, importe, porcentaje, variacion), ingreso: false, subcategorias });

describe("«Tu mes de un vistazo» (EST-14)", () => {
  const r = (...categorias: TrozoCategoria[]) => ({ categorias, subcategorias: categorias.flatMap((c) => c.subcategorias) });
  const taxi = trozo("Taxi", 12, 35, 0, { categoria: "Transporte", categoria_id: "Transporte" });

  it("las reglas, por prioridad", () => {
    expect(unVistazo(r(), true)).toEqual({ tipo: "sin_movimientos" });
    expect(unVistazo(r(cat("Comida", 60, 60, 50), cat("Viajes", 40, 40, null)), true)).toEqual({ tipo: "nueva", nombre: "Viajes" });
    expect(unVistazo(r(cat("Comida", 60, 60, 50.4)), true)).toEqual({ tipo: "sube", nombre: "Comida", porcentaje: 50 });
    expect(unVistazo(r(cat("Comida", 60, 60, -21)), true)).toEqual({ tipo: "baja", nombre: "Comida", porcentaje: 21 });
    expect(unVistazo(r(cat("Comida", 60, 60, 19)), true)).toEqual({ tipo: "concentrado", nombre: "Comida", porcentaje: 60 });
    expect(unVistazo(r(cat("Transporte", 35, 35, 0, [taxi])), true)).toEqual({ tipo: "partida", nombre: "Taxi", de: "Transporte", porcentaje: 35 });
    expect(unVistazo(r(cat("Comida", 30, 30, 0)), true)).toEqual({ tipo: "repartido", porcentaje: 30 });
  });
  it("sin período anterior nada es nuevo, y «Sin categoría» no se nombra", () => {
    expect(unVistazo(r(cat("Comida", 60, 60, null)), false)).toEqual({ tipo: "concentrado", nombre: "Comida", porcentaje: 60 });
    expect(unVistazo(r(cat(null, 90, 90, null), cat("Comida", 10, 10, 0)), true)).toEqual({ tipo: "repartido", porcentaje: 10 });
  });
});

describe("las observaciones (EST-15)", () => {
  const base: LoDelResumen = { gastos: { categorias: [cat("Comida", 45, 45.9, 0)], necesidades: [trozo("opcional", 30, 30, 0), trozo("esencial", 70, 70, 0)] }, ingresos: 200, neto: 100, variacionGastos: 5, gastoDiario: 10, presupuestos: [], compartido: null, gastoTotal: 100, enfoque: "balanced" };
  const tipos = (e: Partial<LoDelResumen>) => observacionesDe({ ...base, ...e }).map((o) => o.tipo);

  it("en el orden de la app, y siempre queda lo que gastas al día", () => {
    expect(observacionesDe(base)).toEqual([{ tipo: "categoria", nombre: "Comida", porcentaje: 45 }, { tipo: "al_dia", importe: 10 }, { tipo: "ahorras", porcentaje: 50 }]);
    expect(tipos({ variacionGastos: 16, presupuestos: [{ nombre: "Taxi", gastado: 91, limite: 100 }] })).toEqual(["categoria", "gasto_sube", "presupuesto", "al_dia", "ahorras"]);
    expect(tipos({ variacionGastos: -11, neto: -1 })).toEqual(["categoria", "gasto_baja", "al_dia", "gastas_mas"]);
    expect(tipos({ gastos: { categorias: [], necesidades: [] }, ingresos: 0, gastoDiario: 0 })).toEqual([]);
  });
  it("el enfoque cambia desde cuándo avisa", () => {
    const e = { gastos: { ...base.gastos, categorias: [cat("Comida", 35, 35, 0)] }, variacionGastos: 12, presupuestos: [{ nombre: "Taxi", gastado: 80, limite: 100 }, { nombre: "Cenas", gastado: 78, limite: 100 }], ingresos: 0 };
    expect(tipos(e)).toEqual(["al_dia"]);
    expect(tipos({ ...e, enfoque: "saver" })).toEqual(["categoria", "gasto_sube", "al_dia"]);
    expect(tipos({ ...e, enfoque: "cautious" })).toEqual(["gasto_sube", "presupuesto", "presupuesto", "al_dia"]);
  });
  it("lo sin clasificar cuenta como opcional, y lo compartido va al final", () => {
    expect(tipos({ gastos: { categorias: [], necesidades: [trozo("sin_clasificacion", 50, 50, 0), trozo("esencial", 50, 50, 0)] }, ingresos: 0, compartido: { total: 60, gastos: 12, anterior: 40, mayor: { nombre: "Cenas", porcentaje: 80 } } })).toEqual(["opcional", "al_dia", "compartido", "veces_compartido", "categoria_compartida", "compartido_sube"]);
  });
});

describe("«Para decidir hoy» (EST-16)", () => {
  const pres = (nombre: string, gastado: number, over: Partial<PresupuestoParaDecidir> = {}): PresupuestoParaDecidir => ({ id: nombre, nombre, gastado, limite: 100, divisa: "PEN", hasta: "2026-12-31", dias_restantes: 3, aproximado: false, ...over });
  const e = (x: Partial<ParaDecidir>): ParaDecidir => ({ presupuestos: [], pagar: { importe: 0, cuantos: 0, hasta: "2026-12-31" }, gastoDiario: 20, variacionDiaria: null, ...x });
  const quien = (x: Partial<ParaDecidir>) => accionesDeHoy(e(x)).map((a) => ("p" in a ? a.p.nombre : a.tipo));
  const pagar = { importe: 420, cuantos: 5, hasta: "2026-12-31" };

  it("pasado, al 90 %, pagos, al 80 % y gasto diario; tres como mucho", () => {
    const presupuestos = [pres("ochenta", 80), pres("noventa", 90), pres("pasado", 101), pres("bien", 79)];
    expect(quien({ presupuestos, pagar, variacionDiaria: 20 })).toEqual(["pasado", "noventa", "pagar"]);
    expect(quien({ presupuestos: [pres("ochenta", 80)], pagar, variacionDiaria: 20 })).toEqual(["pagar", "ochenta", "gasto_diario"]);
    expect(quien({ presupuestos: [pres("a", 110), pres("b", 150)], variacionDiaria: 20 })).toEqual(["b", "a", "gasto_diario"]);
  });
  it("dice cuánto queda por día, hoy incluido", () => {
    expect(accionesDeHoy(e({ presupuestos: [pres("x", 85)] }))[0]).toMatchObject({ tipo: "cerca", porcentaje: 85, queda: 15, alDia: 5 });
    expect(accionesDeHoy(e({ presupuestos: [pres("justo", 100)] }))[0]).toMatchObject({ tipo: "cerca", queda: 0, alDia: null });
    expect(accionesDeHoy(e({ presupuestos: [pres("centavo", 100.004)] }))[0]).toMatchObject({ tipo: "cerca", alDia: null });
  });
  it("se calla con lo que no está en curso, sin límite o con una subida menor del 5 %", () => {
    expect(quien({ presupuestos: [pres("cerrado", 200, { dias_restantes: 0 }), pres("sin", 200, { limite: 0 })], variacionDiaria: 4.9 })).toEqual([]);
  });
});

describe("el ritmo de los gastos hormiga (EST-17)", () => {
  it.each([
    ["mes en curso", 140, 15, 30, { tipo: "cierra", importe: 280 }],
    ["los dos primeros días", 10, 2, 30, null],
    ["el último día", 140, 30, 30, null],
    ["un mes cerrado", 140, 31, null, null],
    ["una semana", 70, 7, null, { tipo: "al_mes", importe: 300 }],
    ["un año", 3650, 365, null, { tipo: "al_mes", importe: 300 }],
    ["sin nada", 0, 15, 30, null],
  ] as const)("%s", (_, total, dias, delMes, r) => expect(ritmoHormiga(total, dias, delMes)).toEqual(r));
});
