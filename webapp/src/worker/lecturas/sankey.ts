/**
 * El «Flujo de dinero» de Distribución (lote 22 de la auditoría del 16-dic-2026): de dónde viene y a dónde va el dinero del
 * período, en cuatro columnas: ingresos → flujo («Gastos», los pagos planificados que faltan y la «Diferencia») →
 * categorías de gasto → subcategorías.
 *
 * Cuatro piezas de la app, portadas con sus reglas y sus números:
 * - El cálculo: `SankeyFlowCalculator.compute`, con lo que le pasa Estadísticas (`StatisticsViewModel.calculateSankeyData`):
 *   15 por columna, los planificados partidos en recurrentes y suscripciones, y llevados a su categoría.
 * - Lo planificado que falta: `PlannedOccurrenceBuilder.build` sobre `DetailPeriod.plannedInterval`.
 * - El despliegue de subcategorías del iPhone: `SankeySubcategoryExpansion` (8 filas, la cola en «Otros»).
 * - Qué columnas caben y dónde va cada banda: `SankeyColumnLayoutLogic` y `SankeyChartView.buildLayout` (en píxeles).
 *
 * Cada movimiento suma su importe SIN SIGNO en el lado de su categoría, como la app: una devolución en una categoría de gasto
 * suma al gasto del flujo (en Distribución, resta). «Ver solo» de categoría no recorta el flujo; lo oculto, sí.
 *
 * Los nombres de los nodos que no son de la persona («Gastos», «Otros», «Diferencia»…) no viajan: viaja su `tipo` y la página
 * los pone en su idioma.
 */
import { linesByHead } from "../../../../shared-core/src/logic/accountLines";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { addDays, addMonths, InvalidInputError, monthEnd, monthStart, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, convertOn, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { onScreen, type StatsContext } from "../../../../shared-core/src/logic/stats";
import { paymentDatesInMonth, skipKey, skippedKeys, type ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { storedConversionMissing } from "../../../../shared-core/src/logic/summary";
import { num, round2, type CategoryRow, type SubcategoryRow } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import { cicloEntero, leerPeriodo, limites, type Calendario, type Limites, type Periodo } from "./periodos";

// ─── Lo que viaja ────────────────────────────────────────────────────────────────────────────────────────────────

/** 0 ingresos · 1 flujo · 2 categorías de gasto · 3 subcategorías de gasto (`SankeyColumn`). */
export type Columna = 0 | 1 | 2 | 3;

/** Qué es un nodo. Los de la persona traen su nombre; los demás los nombra la página. */
export type TipoNodo = "ingreso" | "categoria" | "subcategoria" | "sin_categoria" | "otros" | "otros_fondos" | "gastos" | "recurrentes" | "suscripciones" | "diferencia";

export interface Nodo {
  id: string;
  columna: Columna;
  tipo: TipoNodo;
  /** El de la categoría o subcategoría; `null` en los que nombra la página. */
  nombre: string | null;
  importe: number;
  /** `null`: el color por defecto de una categoría, como en Distribución. */
  color: string | null;
  /** La categoría (una de gasto) o la madre (una subcategoría). */
  categoria_id: string | null;
  /** Solo en las subcategorías. */
  subcategoria_id: string | null;
  /** «Otros»: lo que no cupo en la columna. */
  otros: boolean;
}

export interface Enlace {
  de: string;
  a: string;
  importe: number;
}

export interface Flujo {
  divisa: string;
  nodos: Nodo[];
  enlaces: Enlace[];
  ingresos: number;
  gastos: number;
  gastos_aproximado: boolean;
  /** El período pasa de este mes y lo planificado se corta en él: la nota de la app bajo la gráfica. */
  aviso_planificados: boolean;
  incompleto: boolean;
}

// ─── El cálculo (`SankeyFlowCalculator`) ─────────────────────────────────────────────────────────────────────────

/** El gris de «Otros» y el de «Sin categoría» de la app. */
export const GRIS_OTROS = "#8E8E93";
export const GRIS_SIN_CATEGORIA = "#9CA3AF";
const COLOR = { gastos: "#FF0080", diferencia: "#6063F1", recurrentes: "#A78BFA", suscripciones: "#C084FC", otros_fondos: "#9CA3AF" } as const;

/** Lo que Estadísticas le pide al calculador (`maxPerColumn: 15`). */
export const POR_COLUMNA = 15;
const EPSILON = 0.005;

export interface Etiqueta {
  id: string;
  nombre: string;
  color: string | null;
}

/** Un movimiento que entra en el flujo: su lado, su importe en la divisa principal y de qué es. */
export interface Entrada {
  ingreso: boolean;
  /** Se toma sin signo. */
  importe: number;
  /** La parte convertida con una tasa dudosa (la marca «≈»). */
  aprox: number;
  categoria: Etiqueta | null;
  subcategoria: Etiqueta | null;
}

/** Una fecha de un pago planificado de gasto que aún falta (`PlannedOccurrence`). */
export interface Planificado {
  importe: number;
  tipo: "recurrente" | "suscripcion";
  categoria_id: string | null;
}

export interface Calculo {
  nodos: Nodo[];
  enlaces: Enlace[];
  ingresos: number;
  gastos: number;
  gastos_aproximado: boolean;
}

export const COLUMNAS: readonly Columna[] = [0, 1, 2, 3];

export const VACIO: Calculo = { nodos: [], enlaces: [], ingresos: 0, gastos: 0, gastos_aproximado: false };

export interface Opciones {
  porColumna?: number;
  /** «Solo gastos»: sin ingresos, sin «Otros fondos» y sin «Diferencia». */
  soloGastos?: boolean;
}

function nodo(n: Partial<Nodo> & Pick<Nodo, "id" | "columna" | "tipo" | "importe">): Nodo {
  return { nombre: null, color: null, categoria_id: null, subcategoria_id: null, otros: false, ...n };
}

/** Del mayor al menor; a igual importe, por nombre y por id, para que el orden no dependa de la lectura. */
function cortar(xs: Nodo[], n: number): { primeros: Nodo[]; resto: number } {
  const clave = (x: Nodo) => `${x.nombre ?? "~"}|${x.id}`;
  const o = [...xs].sort((a, b) => b.importe - a.importe || clave(a).localeCompare(clave(b), "es"));
  return { primeros: o.slice(0, n), resto: o.slice(n).reduce((s, x) => s + x.importe, 0) };
}

const suma = (xs: Iterable<{ importe: number }>) => [...xs].reduce((s, x) => s + x.importe, 0);

function sumar<V extends { importe: number }>(m: Map<string, V>, id: string, nuevo: () => V, importe: number): void {
  const v = m.get(id) ?? nuevo();
  v.importe += importe;
  m.set(id, v);
}

export function calcularFlujo(entradas: readonly Entrada[], planificados: readonly Planificado[] = [], op: Opciones = {}): Calculo {
  const porColumna = op.porColumna ?? POR_COLUMNA;
  const soloGastos = op.soloGastos === true;

  const ingresoPorSub = new Map<string, { sub: Etiqueta; cat: Etiqueta; importe: number }>();
  const ingresoHuerfano = new Map<string, { cat: Etiqueta; importe: number }>();
  const gastoPorCat = new Map<string, { cat: Etiqueta; importe: number }>();
  const gastoPorSub = new Map<string, { sub: Etiqueta; cat: Etiqueta; importe: number }>();
  let ingresoSinCategoria = 0;
  let gastoSinCategoria = 0;
  let gastoAprox = 0;

  for (const e of entradas) {
    const importe = Math.abs(e.importe);
    if (!(importe > 0)) continue;
    if (soloGastos && e.ingreso) continue;
    const cat = e.categoria;
    const sub = e.subcategoria;
    if (!cat) {
      if (e.ingreso) ingresoSinCategoria += importe;
      else {
        gastoSinCategoria += importe;
        gastoAprox += e.aprox;
      }
    } else if (e.ingreso) {
      if (sub) sumar(ingresoPorSub, sub.id, () => ({ sub, cat, importe: 0 }), importe);
      else sumar(ingresoHuerfano, cat.id, () => ({ cat, importe: 0 }), importe);
    } else {
      sumar(gastoPorCat, cat.id, () => ({ cat, importe: 0 }), importe);
      gastoAprox += e.aprox;
      if (sub) sumar(gastoPorSub, sub.id, () => ({ sub, cat, importe: 0 }), importe);
    }
  }

  const totalIngresos = suma(ingresoPorSub.values()) + suma(ingresoHuerfano.values()) + ingresoSinCategoria;
  const totalGastos = suma(gastoPorCat.values()) + gastoSinCategoria;
  if (!(totalIngresos > 0) && !(totalGastos > 0)) return VACIO;

  const planificado = suma(planificados);
  const recurrente = suma(planificados.filter((p) => p.tipo === "recurrente"));
  const salida = totalGastos + planificado;
  // Sin cubrir: «Otros fondos» (ahorro, saldo de antes o deuda) cubre lo que sale de más; lo que sobra es la «Diferencia».
  const sobra = soloGastos ? 0 : Math.max(0, totalIngresos - salida);
  const falta = soloGastos ? 0 : Math.max(0, salida - totalIngresos);

  // Columna 0: subcategorías de ingreso, categorías de ingreso sin subcategoría y «Sin categoría».
  const ingresos = cortar(
    [
      ...[...ingresoPorSub.values()].map((m) => nodo({ id: `c0_${m.sub.id}`, columna: 0, tipo: "ingreso", nombre: m.sub.nombre, importe: m.importe, color: m.sub.color ?? m.cat.color ?? GRIS_OTROS })),
      ...[...ingresoHuerfano.values()].map((m) => nodo({ id: `inc_orphan_${m.cat.id}`, columna: 0, tipo: "ingreso", nombre: m.cat.nombre, importe: m.importe, color: m.cat.color })),
      ...(ingresoSinCategoria > 0 ? [nodo({ id: "inc_uncategorized", columna: 0, tipo: "sin_categoria", importe: ingresoSinCategoria, color: GRIS_SIN_CATEGORIA })] : []),
    ],
    porColumna,
  );
  const col0 = ingresos.primeros;
  if (ingresos.resto > 0) col0.push(nodo({ id: "inc_otros", columna: 0, tipo: "otros", importe: ingresos.resto, color: GRIS_OTROS, otros: true }));
  if (falta > 0) col0.push(nodo({ id: "inc_deficit", columna: 0, tipo: "otros_fondos", importe: falta, color: COLOR.otros_fondos }));

  // Columna 1: «Gastos», los planificados (recurrentes y suscripciones) y la «Diferencia».
  const col1: Nodo[] = [];
  if (totalGastos > 0) col1.push(nodo({ id: "pool_expenses", columna: 1, tipo: "gastos", importe: totalGastos, color: COLOR.gastos }));
  if (recurrente > 0) col1.push(nodo({ id: "pool_planned_recurring", columna: 1, tipo: "recurrentes", importe: recurrente, color: COLOR.recurrentes }));
  if (planificado - recurrente > 0) col1.push(nodo({ id: "pool_planned_subscription", columna: 1, tipo: "suscripciones", importe: planificado - recurrente, color: COLOR.suscripciones }));
  if (sobra > 0) col1.push(nodo({ id: "pool_available", columna: 1, tipo: "diferencia", importe: sobra, color: COLOR.diferencia }));

  // Columna 2: categorías de gasto; «Sin categoría» entra en el orden como una más.
  const cats = cortar(
    [
      ...[...gastoPorCat.values()].map((m) => nodo({ id: `c2_${m.cat.id}`, columna: 2, tipo: "categoria", nombre: m.cat.nombre, importe: m.importe, color: m.cat.color, categoria_id: m.cat.id })),
      ...(gastoSinCategoria > 0 ? [nodo({ id: "exp_uncategorized", columna: 2, tipo: "sin_categoria", importe: gastoSinCategoria, color: GRIS_SIN_CATEGORIA })] : []),
    ],
    porColumna,
  );
  const col2 = cats.primeros;
  if (cats.resto > 0) col2.push(nodo({ id: "exp_otros", columna: 2, tipo: "otros", importe: cats.resto, color: GRIS_OTROS, otros: true }));

  // Columna 3: subcategorías de gasto, con el color de su categoría si no tienen uno propio.
  const subs = cortar(
    [...gastoPorSub.values()].map((m) =>
      nodo({
        id: `c3_${m.sub.id}`,
        columna: 3,
        tipo: "subcategoria",
        nombre: m.sub.nombre,
        importe: m.importe,
        color: m.sub.color ?? m.cat.color ?? GRIS_OTROS,
        categoria_id: m.cat.id,
        subcategoria_id: m.sub.id,
      }),
    ),
    porColumna,
  );
  const col3 = subs.primeros;
  if (subs.resto > 0) col3.push(nodo({ id: "sub_otros", columna: 3, tipo: "otros", importe: subs.resto, color: GRIS_OTROS, otros: true }));

  const enlaces: Enlace[] = [];
  cascada(enlaces, col0, col1);

  // Lo planificado llega a su categoría solo si esa categoría tiene gasto en el período: sin nodos fantasma.
  if (planificado > 0) {
    const porCat = { recurrente: new Map<string, number>(), suscripcion: new Map<string, number>() };
    for (const p of planificados) if (p.categoria_id) porCat[p.tipo].set(p.categoria_id, (porCat[p.tipo].get(p.categoria_id) ?? 0) + p.importe);
    const fuente = { recurrente: col1.find((n) => n.tipo === "recurrentes"), suscripcion: col1.find((n) => n.tipo === "suscripciones") };
    for (const c of col2) {
      if (c.otros || !c.categoria_id) continue;
      for (const tipo of ["recurrente", "suscripcion"] as const) {
        const importe = porCat[tipo].get(c.categoria_id) ?? 0;
        const de = fuente[tipo];
        if (de && importe > 0) enlaces.push({ de: de.id, a: c.id, importe });
      }
    }
  }

  // «Gastos» → cada categoría, con su importe.
  if (totalGastos > 0) for (const c of col2) if (c.importe > 0) enlaces.push({ de: "pool_expenses", a: c.id, importe: c.importe });

  // Categoría → sus subcategorías; la de una categoría que cayó en «Otros», desde «Otros».
  for (const s of col3) {
    if (s.otros || !s.categoria_id) continue;
    const madre = col2.find((c) => c.categoria_id === s.categoria_id) ?? col2.find((c) => c.otros);
    if (madre) enlaces.push({ de: madre.id, a: s.id, importe: s.importe });
  }

  return {
    nodos: [...col0, ...col1, ...col2, ...col3],
    enlaces,
    ingresos: totalIngresos,
    gastos: totalGastos,
    gastos_aproximado: marksApproximate(gastoAprox, totalGastos),
  };
}

/**
 * De la columna 0 a la 1, de arriba abajo: cada ingreso llena el destino en curso hasta que uno de los dos se acaba. Pocas
 * bandas gruesas que no se cruzan, en vez de cada ingreso repartido en todos los destinos (`appendWaterfallLinks`).
 */
function cascada(enlaces: Enlace[], fuentes: readonly Nodo[], destinos: readonly Nodo[]): void {
  if (fuentes.length === 0 || destinos.length === 0) return;
  let i = 0;
  let j = 0;
  let quedaF = fuentes[0]!.importe;
  let quedaD = destinos[0]!.importe;
  while (i < fuentes.length && j < destinos.length) {
    const flujo = Math.min(quedaF, quedaD);
    if (flujo > EPSILON) enlaces.push({ de: fuentes[i]!.id, a: destinos[j]!.id, importe: flujo });
    quedaF -= flujo;
    quedaD -= flujo;
    if (quedaF <= EPSILON && ++i < fuentes.length) quedaF = fuentes[i]!.importe;
    if (quedaD <= EPSILON && ++j < destinos.length) quedaD = destinos[j]!.importe;
  }
}

/**
 * La categoría que abre un nodo al tocarlo: una categoría o una subcategoría de gasto. «Otros», «Sin categoría», los
 * ingresos y el flujo no abren nada (`isTappable`; «Gastos» filtra en la app, aquí no).
 */
export function abre(n: Pick<Nodo, "tipo" | "categoria_id" | "otros">): string | null {
  return !n.otros && (n.tipo === "categoria" || n.tipo === "subcategoria") ? n.categoria_id : null;
}

// ─── «Ver subcategorías» (`SankeySubcategoryExpansion`) ─────────────────────────────────────────────────────────

export const FILAS_DESPLEGADAS = 8;
export const ID_OTROS_SUB = "sub_otros";

export function haySubcategorias(c: Pick<Calculo, "nodos">): boolean {
  return c.nodos.some((n) => n.columna === 3 && n.importe > 0);
}

/** El botón sale donde no caben las cuatro columnas, sin una categoría elegida y con algo que desplegar. */
export function muestraBoton(caben4: boolean, conSeleccion: boolean, conSubcategorias: boolean): boolean {
  return !caben4 && !conSeleccion && conSubcategorias;
}

const porId = (a: Nodo, b: Nodo) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0);

/** La columna de subcategorías ordenada por su categoría madre y, dentro, por importe; la cola, en «Otros». */
export function desplegar<T extends Pick<Calculo, "nodos" | "enlaces">>(c: T, filas = FILAS_DESPLEGADAS): T {
  const cats = c.nodos.filter((n) => n.columna === 2);
  const subs = c.nodos.filter((n) => n.columna === 3);
  if (subs.length === 0) return c;
  const ids = new Set(subs.map((s) => s.id));
  const llega = new Map<string, Enlace>();
  for (const e of c.enlaces) if (ids.has(e.a)) llega.set(e.a, e);
  const posicion = new Map<string, number>();
  cats.forEach((n, i) => posicion.has(n.id) || posicion.set(n.id, i));

  // Reales: con su madre en la columna. Lo demás (el «Otros» del cálculo, una huérfana) va a «Otros».
  const reales = subs.filter((s) => !s.otros && s.importe > 0 && posicion.has(llega.get(s.id)?.de ?? ""));
  const realesIds = new Set(reales.map((s) => s.id));
  const sueltas = subs.filter((s) => !realesIds.has(s.id) && s.importe > 0);
  const cuantas = reales.length <= filas && sueltas.length === 0 ? reales.length : Math.max(filas - 1, 0);
  const porImporte = [...reales].sort((a, b) => b.importe - a.importe || porId(a, b));
  const agrupadas = porImporte.slice(cuantas);
  const madre = (s: Nodo) => posicion.get(llega.get(s.id)?.de ?? "") ?? Number.MAX_SAFE_INTEGER;
  const orden = porImporte.slice(0, cuantas).sort((a, b) => madre(a) - madre(b) || b.importe - a.importe || porId(a, b));

  const nodos: Nodo[] = [...orden];
  const enlaces: Enlace[] = orden.flatMap((s) => {
    const e = llega.get(s.id);
    return e ? [e] : [];
  });
  const resto = suma([...agrupadas, ...sueltas]);
  if (resto > 0) {
    nodos.push(nodo({ id: ID_OTROS_SUB, columna: 3, tipo: "otros", importe: resto, color: GRIS_OTROS, otros: true }));
    // Un enlace a «Otros» por cada categoría que aporta, en el orden de la columna de categorías.
    const porMadre = new Map<string, number>();
    for (const s of [...agrupadas, ...sueltas]) {
      const e = llega.get(s.id);
      if (e && posicion.has(e.de)) porMadre.set(e.de, (porMadre.get(e.de) ?? 0) + e.importe);
    }
    for (const cat of cats) {
      const importe = porMadre.get(cat.id) ?? 0;
      if (importe > 0) enlaces.push({ de: cat.id, a: ID_OTROS_SUB, importe });
    }
  }
  return { ...c, nodos: [...c.nodos.filter((n) => n.columna !== 3), ...nodos], enlaces: [...c.enlaces.filter((e) => !ids.has(e.a)), ...enlaces] };
}

// ─── Qué columnas caben (`SankeyColumnLayoutLogic`) ──────────────────────────────────────────────────────────────

/** Mientras no se ha medido el ancho. */
export const ANCHO_SIN_MEDIR = 220;
/** Por debajo, «Alimentación» y su importe ya no se leen en una línea. */
export const ANCHO_MINIMO = 150;
export const HUECO = 10;
/** En tres columnas, la de categorías lleva más sitio: sus nombres son los largos. */
const PESOS: Partial<Record<Columna, number>> = { 0: 1, 1: 1, 2: 1.4 };

export interface Columnas {
  visibles: Columna[];
  x: Partial<Record<Columna, number>>;
  ancho: Partial<Record<Columna, number>>;
  total: number;
  /** La etiqueta en dos líneas (nombre arriba, cifra abajo): en tres columnas no cabe en una. */
  apila: boolean;
}

function colocar(cols: Columna[], ancho: Partial<Record<Columna, number>>, apila: boolean): Columnas {
  const x: Partial<Record<Columna, number>> = {};
  let pos = 0;
  cols.forEach((c, i) => {
    if (i > 0) pos += HUECO;
    x[c] = pos;
    pos += ancho[c] ?? 0;
  });
  return { visibles: cols, x, ancho, total: pos, apila };
}

const iguales = (cols: Columna[], ancho: number, apila: boolean) => colocar(cols, Object.fromEntries(cols.map((c) => [c, ancho])), apila);

/**
 * Caben las cuatro a un ancho legible: las cuatro, repartidas. Si no: las tres primeras sin desplazar o, con una categoría
 * elegida (o las subcategorías desplegadas), las cuatro con los anchos de esas tres, desplazando a lo ancho.
 * `conIngresos`: `false` en «Solo gastos», donde la columna de ingresos no ocupa sitio.
 */
export function columnas(ancho: number, conSeleccion: boolean, conIngresos = true): Columnas {
  const todas = COLUMNAS.filter((c) => conIngresos || c !== 0);
  if (!(ancho > 0)) return iguales(todas, ANCHO_SIN_MEDIR, false);
  const repartido = Math.max((ancho - Math.max(todas.length - 1, 0) * HUECO) / todas.length, 0);
  if (repartido >= ANCHO_MINIMO) return iguales(todas, repartido, false);

  const tres = ([0, 1, 2] as Columna[]).filter((c) => conIngresos || c !== 0);
  const libre = Math.max(ancho - Math.max(tres.length - 1, 0) * HUECO, 0);
  const peso = tres.reduce<number>((s, c) => s + (PESOS[c] ?? 1), 0);
  const anchos: Partial<Record<Columna, number>> = Object.fromEntries(tres.map((c) => [c, (libre * (PESOS[c] ?? 1)) / peso]));
  if (conSeleccion) return colocar(todas, { ...anchos, 3: anchos[2] ?? ANCHO_SIN_MEDIR }, true);
  return colocar(tres, anchos, true);
}

// ─── Dónde va cada nodo y cada banda (`SankeyChartView.buildLayout`) ───────────────────────────────────────────

export const ANCHO_NODO = 8;
const HUECO_NODO = 6;
const ALTO_MINIMO_NODO = 4;
const MARGEN = 8;

export interface NodoColocado {
  n: Nodo;
  x: number;
  y: number;
  alto: number;
}

export interface BandaColocada {
  e: Enlace;
  x0: number;
  y0: number;
  alto0: number;
  x1: number;
  y1: number;
  alto1: number;
}

export interface Dibujo {
  alto: number;
  nodos: NodoColocado[];
  bandas: BandaColocada[];
}

/** El alto: el suelo legible por nodo de la columna más densa, más 100 para repartir por importe; entre 200 y 480. */
export function altoDe(c: Pick<Calculo, "nodos">, cols: Columnas): number {
  const suelo = cols.apila ? 28 : 20;
  const fila = cols.apila ? 32 : 24;
  const max = Math.max(0, ...cols.visibles.map((col) => c.nodos.filter((n) => n.columna === col).length));
  const estimado = Math.max(max, 3) * fila + MARGEN * 2;
  const minimo = max * suelo + Math.max(max - 1, 0) * HUECO_NODO + MARGEN * 2;
  return Math.min(Math.max(estimado, minimo + 100, 200), 480);
}

/**
 * Cada columna llena su alto: un suelo legible por nodo y el resto repartido por importe (si no cabe el suelo, todo por
 * importe). El grosor de una banda es su parte de lo que sale de su nodo y de lo que entra en el otro.
 */
export function dibujar(c: Pick<Calculo, "nodos" | "enlaces">, cols: Columnas): Dibujo {
  const alto = altoDe(c, cols);
  const suelo = cols.apila ? 28 : 20;
  const nodos: NodoColocado[] = [];
  const pos = new Map<string, NodoColocado>();
  for (const col of cols.visibles) {
    const ns = c.nodos.filter((n) => n.columna === col);
    const total = suma(ns);
    const libre = Math.max(alto - MARGEN * 2 - Math.max(ns.length - 1, 0) * HUECO_NODO, 0);
    const minimo = ns.length * suelo;
    const conSuelo = total > 0 && libre >= minimo;
    let y = MARGEN;
    for (const n of ns) {
      const h = conSuelo ? suelo + (libre - minimo) * (n.importe / total) : total > 0 ? Math.max((n.importe / total) * libre, ALTO_MINIMO_NODO) : ALTO_MINIMO_NODO;
      const colocado = { n, x: cols.x[col] ?? 0, y, alto: h };
      nodos.push(colocado);
      pos.set(n.id, colocado);
      y += h + HUECO_NODO;
    }
  }
  const sale = new Map<string, number>();
  const entra = new Map<string, number>();
  for (const e of c.enlaces) {
    sale.set(e.de, (sale.get(e.de) ?? 0) + e.importe);
    entra.set(e.a, (entra.get(e.a) ?? 0) + e.importe);
  }
  const usadoArriba = new Map<string, number>();
  const usadoAbajo = new Map<string, number>();
  const bandas: BandaColocada[] = [];
  for (const e of c.enlaces) {
    const a = pos.get(e.de);
    const b = pos.get(e.a);
    if (!a || !b) continue;
    const s = sale.get(e.de) ?? 0;
    const t = entra.get(e.a) ?? 0;
    const alto0 = s > 0 ? Math.max(a.alto * (e.importe / s), 0.5) : 0.5;
    const alto1 = t > 0 ? Math.max(b.alto * (e.importe / t), 0.5) : 0.5;
    bandas.push({ e, x0: a.x + ANCHO_NODO, y0: a.y + (usadoArriba.get(e.de) ?? 0), alto0, x1: b.x, y1: b.y + (usadoAbajo.get(e.a) ?? 0), alto1 });
    usadoArriba.set(e.de, (usadoArriba.get(e.de) ?? 0) + alto0);
    usadoAbajo.set(e.a, (usadoAbajo.get(e.a) ?? 0) + alto1);
  }
  return { alto, nodos, bandas };
}

/** El trazo de una banda: dos curvas entre los bordes de sus nodos (`linkPath`). */
export function trazo(b: BandaColocada): string {
  const m = (b.x0 + b.x1) / 2;
  const f = (v: number) => Math.round(v * 100) / 100;
  return [
    `M${f(b.x0)},${f(b.y0)}`,
    `C${f(m)},${f(b.y0)} ${f(m)},${f(b.y1)} ${f(b.x1)},${f(b.y1)}`,
    `L${f(b.x1)},${f(b.y1 + b.alto1)}`,
    `C${f(m)},${f(b.y1 + b.alto1)} ${f(m)},${f(b.y0 + b.alto0)} ${f(b.x0)},${f(b.y0 + b.alto0)}`,
    "Z",
  ].join(" ");
}

// ─── Lo planificado que falta (`PlannedOccurrenceBuilder` + `DetailPeriod.plannedInterval`) ─────────────────────

/** Los días en que cuenta lo planificado: la semana, el mes, el año y un rango en curso, hasta fin de este mes. `null`: ninguno. */
export function diasPlanificados(p: Periodo, cal: Calendario): Limites | null {
  const finMes = monthEnd(cal.hoy);
  const { desde, hasta } = limites(p, cal);
  const hastaFinDeMes = (h: Day): Limites => ({ desde, hasta: h < finMes ? h : finMes });
  switch (p.tipo) {
    case "semana":
      return hastaFinDeMes(addDays(desde, 6));
    case "mes":
      return { desde: monthStart(cal.hoy), hasta: finMes };
    // Hasta el próximo cobro, aunque caiga en el mes siguiente: es el final del período.
    case "cobro":
      return cicloEntero(p, cal);
    case "anio":
      return hastaFinDeMes(finMes);
    case "rango":
      return hasta >= cal.hoy ? hastaFinDeMes(hasta) : null;
    default:
      return null;
  }
}

/** La nota bajo la gráfica: el período pasa de este mes y lo planificado se corta en él (`shouldShowPlannedHint`). */
export function avisoPlanificados(p: Periodo, cal: Calendario): boolean {
  if (p.tipo === "anio") return true;
  if (p.tipo === "rango") return limites(p, cal).hasta > monthEnd(cal.hoy);
  return false;
}

export interface FiltroDePagos {
  /** Las cuentas elegidas (con las líneas de una tarjeta); vacía: todas. */
  cuentas: ReadonlySet<string>;
  sinCuentas: ReadonlySet<string>;
  /** Lo oculto de categoría: ids de categoría o de subcategoría. */
  sinCategorias: ReadonlySet<string>;
}

/**
 * Las fechas de gasto que faltan en esos días: pagos activos y de gasto, fechas no saltadas y sin un movimiento enlazado a
 * ese pago el mismo día entre los del flujo (ese ya está en «Gastos»). Cuentas y lo oculto de categoría filtran pagos;
 * etiquetas, necesidades y divisas, no.
 */
export function pendientes(
  pagos: readonly ScheduleRow[],
  pagados: ReadonlyMap<string, ReadonlySet<Day>>,
  lookup: Pick<Lookup, "subcategories">,
  dias: Limites,
  f: FiltroDePagos,
  convertir: (importe: number, divisa: string) => number | null,
  cal: { tz: string; fw: 1 | 2; hoy: Day },
): Planificado[] {
  const meses: Day[] = [];
  for (let m = monthStart(dias.desde); m <= dias.hasta; m = addMonths(m, 1)) meses.push(m);
  const out: Planificado[] = [];
  for (const p of pagos) {
    if (p.is_active === false || p.transaction_type === "income") continue;
    if (f.cuentas.size > 0 && !(p.account_ref && f.cuentas.has(p.account_ref))) continue;
    if (p.account_ref && f.sinCuentas.has(p.account_ref)) continue;
    const sub = p.subcategory_ref ? lookup.subcategories.get(p.subcategory_ref) : undefined;
    if (p.subcategory_ref && f.sinCategorias.has(p.subcategory_ref)) continue;
    if (sub?.category_ref && f.sinCategorias.has(sub.category_ref)) continue;
    const saltadas = skippedKeys(p);
    const suyos = pagados.get(p.sync_id.toLowerCase());
    for (const mes of meses) {
      for (const d of paymentDatesInMonth(p, mes, cal.tz, cal.fw, cal.hoy)) {
        if (d < dias.desde || d > dias.hasta || saltadas.has(skipKey(d, cal.tz)) || suyos?.has(d)) continue;
        const importe = convertir(Math.abs(num(p.amount) ?? 0), (p.currency_code ?? "USD").toUpperCase());
        if (importe === null || !Number.isFinite(importe) || !(importe > 0)) continue;
        out.push({ importe, tipo: p.payment_category === "subscription" ? "suscripcion" : "recurrente", categoria_id: sub?.category_ref ?? null });
      }
    }
  }
  return out;
}

// ─── La lectura ──────────────────────────────────────────────────────────────────────────────────────────────────

const lista = (q: URLSearchParams, k: string) => new Set((q.get(k) ?? "").split(",").filter(Boolean));

/** Los nombres de período de antes del lote 4 (como `estadisticas.ts`). */
const DE_ANTES: Record<string, string> = { mes_actual: "mes", mes_pasado: "pasado", anio_actual: "anio" };

/** `GET /api/estadisticas/flujo?periodo=…&<filtros de Estadísticas>&solo_gastos=1`. */
export async function flujo(todo: ToolContext, q: URLSearchParams): Promise<Flujo> {
  // Lo de la nube se carga aquí dentro, no arriba: la página importa de este módulo el cálculo y el dibujo, y `toolCore`, que
  // al cargarse trae media lectura, acababa en su paquete (+43 kB medidos al construir).
  const [
    { firstWeekday, hexColor, loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, todayUtcKey },
    { COLUMNS, NOT_DELETED },
    { filasDe, filtroDe },
    { calendarioDe },
    { paraEstadisticas },
  ] = await Promise.all([import("../../../../shared-core/src/toolCore"), import("../../../../shared-core/src/data"), import("./estadisticas"), import("./registros"), import("./compartido")]);
  const ctx = paraEstadisticas(todo);
  const etiqueta = (r: CategoryRow | SubcategoryRow): Etiqueta => ({
    id: r.sync_id,
    nombre: r.name ?? "(sin nombre)",
    color: hexColor((r as { color_hex?: unknown }).color_hex),
  });

  const raw = q.get("periodo") || "mes";
  const periodo = leerPeriodo(DE_ANTES[raw] ?? raw);
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const cal = await calendarioDe(ctx);
  const lim = limites(periodo, cal);
  const dias = diasPlanificados(periodo, cal);
  // Los movimientos del período y, si cuenta lo planificado, los de sus días: un pago adelantado ya no está pendiente.
  const desde = dias && dias.desde < lim.desde ? dias.desde : lim.desde;
  const hasta = dias && dias.hasta > lim.hasta ? dias.hasta : lim.hasta;

  const [lookup, txs, pagos] = await Promise.all([
    loadLookup(ctx),
    loadTxInRange(ctx, desde, hasta, cal.tz),
    dias ? ctx.reader.all<ScheduleRow>("scheduled_payments", [["select", COLUMNS.scheduledCalendar], NOT_DELETED, ["order", "sync_id.asc"]]) : Promise.resolve(null),
  ]);
  const { code } = resolvePreferredCurrency(cal.prefs, txs.rows.map((t) => t.preferred_currency_code));
  // Las tasas de los días que hacen falta (como Estadísticas) y, para lo planificado en otra divisa, la de hoy.
  const diasTasas = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== code)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day ?? cal.hoy)
    .sort();
  const hoyUtc = todayUtcKey(ctx);
  const pagosEnOtra = (pagos?.rows ?? []).some((p) => (p.currency_code ?? "USD").toUpperCase() !== code);
  const [rates, tasasHoy] = await Promise.all([
    diasTasas.length > 0 ? loadRates(ctx, addDays(diasTasas[0]!, -2), addDays(diasTasas[diasTasas.length - 1]!, 2)) : Promise.resolve(buildRateBook([])),
    pagosEnOtra ? loadRates(ctx, hoyUtc) : Promise.resolve<RateBook>(buildRateBook([])),
  ]);
  // Con todos los movimientos, también los que un filtro deja fuera: cada gasto de grupo necesita sus dos patas.
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const sctx: StatsContext = { today: lim.hasta > cal.hoy ? lim.hasta : cal.hoy, tz: cal.tz, preferredCurrency: code, rates, groups };

  // «Ver solo» de categoría no recorta el flujo; lo oculto, sí. El tipo tampoco (`buildSankeyFilterCriteria`): con «Ingresos», un pago
  // ya hecho dejaría de verse y volvería a salir como pendiente.
  const sinSolo = new URLSearchParams(q);
  sinSolo.delete("categoria");
  sinSolo.delete("tipo");
  const filtradas = onScreen(txs.rows, lookup).filter(filtroDe(sinSolo, lookup));
  const entradas: Entrada[] = filasDe(filtradas, lookup, lim, sctx).map((f) => ({
    ingreso: f.ingreso,
    importe: Math.abs(f.valor),
    aprox: f.aprox,
    categoria: f.cat ? etiqueta(f.cat) : null,
    subcategoria: f.cat && f.sub ? etiqueta(f.sub) : null,
  }));

  let planificados: Planificado[] = [];
  if (dias && pagos) {
    const pagados = new Map<string, Set<Day>>();
    for (const t of filtradas) {
      const id = t.scheduled_payment_ref?.toLowerCase();
      const dia = id ? txDay(t, cal.tz) : null;
      if (id && dia) pagados.set(id, (pagados.get(id) ?? new Set()).add(dia));
    }
    const lineas = linesByHead(lookup.accounts.values());
    const conLineas = (ids: Set<string>) => new Set([...ids].flatMap((id) => [id, ...(lineas.get(id) ?? [])]));
    planificados = pendientes(
      pagos.rows,
      pagados,
      lookup,
      dias,
      { cuentas: conLineas(lista(q, "cuenta")), sinCuentas: conLineas(lista(q, "no_cuenta")), sinCategorias: lista(q, "no_categoria") },
      (importe, divisa) => convertOn(importe, divisa, code, hoyUtc, tasasHoy)?.value ?? null,
      { tz: cal.tz, fw: firstWeekday(cal.prefs, {}), hoy: cal.hoy },
    );
  }

  const r = calcularFlujo(entradas, planificados, { soloGastos: q.get("solo_gastos") === "1" });
  return {
    divisa: code,
    nodos: r.nodos.map((n) => ({ ...n, importe: round2(n.importe) })),
    enlaces: r.enlaces.map((e) => ({ ...e, importe: round2(e.importe) })),
    ingresos: round2(r.ingresos),
    gastos: round2(r.gastos),
    gastos_aproximado: r.gastos_aproximado,
    aviso_planificados: avisoPlanificados(periodo, cal) && r.nodos.some((n) => n.tipo === "recurrentes" || n.tipo === "suscripciones"),
    incompleto: txs.truncated || (pagos?.truncated ?? false),
  };
}
