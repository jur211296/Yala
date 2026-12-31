/**
 * Lo que contesta `/api/estadisticas` (`worker/lecturas/estadisticas.ts`) y el estado de la pantalla. Solo tipos y
 * funciones puras: lo usan el Worker, la página y las pruebas.
 *
 * Lo elegido en la pantalla (período, pestaña, filtros…) va en el historial, en el hueco del texto buscado, como los
 * filtros de Registros: Atrás y recargar lo conservan, y en la dirección no aparece nada.
 */
import { escribirPeriodo, leerPeriodo, type Calendario, type Periodo } from "../../../worker/lecturas/periodos";
import type { Contra } from "../../../worker/lecturas/estadisticas";
import { CON_LADOS, poner, valores, type Filtros } from "../api";

/** Qué lado del dinero reparte Distribución. */
export const LADOS = ["gasto", "ingreso", "ambos"] as const;
export type Lado = (typeof LADOS)[number];

/** Cómo se reparte. La necesidad solo existe en los gastos, como en la app. */
export const DIMENSIONES = ["categorias", "subcategorias", "comercios", "cuentas", "etiquetas", "necesidades"] as const;
export type Dimension = (typeof DIMENSIONES)[number];
/** Las que se eligen en la lista de Distribución. Las etiquetas y las necesidades tienen su tarjeta. */
export const DE_LA_LISTA = ["categorias", "subcategorias", "comercios", "cuentas"] as const satisfies readonly Dimension[];
export type DeLaLista = (typeof DE_LA_LISTA)[number];

export interface Trozo {
  /** `null`: lo que no tiene categoría (o subcategoría). En las necesidades, su valor («esencial»…). */
  id: string | null;
  nombre: string | null;
  /** La categoría: ella misma, o la de la subcategoría. `null` en etiquetas, necesidades y «Sin categoría». */
  categoria: string | null;
  categoria_id: string | null;
  /** Negativo si en el período se devolvió más de lo que se movió. La app enseña ese mismo número sin el signo. */
  importe: number;
  /** Su parte de lo que suma, de 0 a 100. Lo devuelto (negativo) no es parte de nada: 0. */
  porcentaje: number;
  movimientos: number;
  aproximado: boolean;
  /** Lo del período anterior: 0 si no hubo nada, y `null` si no se compara. */
  anterior: number | null;
  /** Frente al período anterior, en %. `null`: no hay con qué comparar. */
  variacion: number | null;
  icono: string | null;
  color: string | null;
}

export interface TrozoCategoria extends Trozo {
  ingreso: boolean;
  /** Suman el importe de la categoría; su porcentaje es sobre ella. */
  subcategorias: Trozo[];
}

export interface Reparto {
  total: number;
  variacion: number | null;
  aproximado: boolean;
  categorias: TrozoCategoria[];
  subcategorias: Trozo[];
  /** Por la descripción normalizada (`comercioDe`, de «Tu gasto del mes»). `id` `null`: sin descripción. El ícono, el de su movimiento mayor. */
  comercios: Trozo[];
  /** Una tarjeta con varias divisas es una sola. */
  cuentas: Trozo[];
  /** Un movimiento con dos etiquetas cuenta entero en las dos. */
  etiquetas: Trozo[];
  necesidades: Trozo[];
}

export interface Hormiga {
  total: number;
  compras: number;
  aproximado: boolean;
  /** Hasta cuánto cuenta como compra pequeña: la mediana de los gastos del período. */
  tope: number;
  /** A qué ritmo van: en cuánto cierra el mes que corre, o lo que sale al mes en un período que no es uno. */
  ritmo: { tipo: "cierra" | "al_mes"; importe: number } | null;
  /** `notas`: las de sus compras, tal como se escribieron; `sub`: su subcategoría, si se agrupó por ella. Con las dos, Registros abre justo esas compras. */
  grupos: { nombre: string; veces: number; total: number; aproximado: boolean; notas: string[]; sub: string | null }[];
}

/** Tu parte de los gastos de tus grupos, para las observaciones. */
export interface Compartidos {
  total: number;
  gastos: number;
  /** Lo del período con el que se compara; `null` si no hubo. */
  anterior: number | null;
  /** La categoría en la que más se fue, y su parte de 0 a 100. */
  mayor: { nombre: string; porcentaje: number } | null;
}

interface Dias {
  desde: string;
  hasta: string;
}

export interface Estadisticas {
  periodo: string;
  calendario: Calendario;
  resumen: {
    divisa: string;
    periodo: Dias;
    /** Con qué se compara. `null` en «Todo el tiempo». */
    anterior: Dias | null;
    ingresos: number;
    gastos: number;
    neto: number;
    movimientos: number;
    variacion: { ingresos: number | null; gastos: number | null; neto: number | null; gasto_medio_diario: number | null };
    gasto_medio_diario: number;
    dias: number;
    top_categorias: TrozoCategoria[];
    gasto_mas_alto: { importe: number; nota: string | null; categoria: string | null; dia: string } | null;
    hormiga: Hormiga | null;
    compartido: Compartidos | null;
    aproximado: { ingresos: boolean; gastos: boolean; neto: boolean };
    sin_categoria: number;
  };
  /** Los gastos; los otros dos repartos van al lado con la misma forma. */
  distribucion: Reparto & { divisa: string };
  distribucion_ingreso: Reparto;
  distribucion_ambos: Reparto;
  tendencias: { mes: string; desde: string; hasta: string; ingresos: number; gastos: number; neto: number }[];
  /** Lo gastado en esos mismos seis meses, por necesidad. */
  necesidades_mes: { mes: string; esencial: number; prioritaria: number; opcional: number; sin_clasificacion: number }[];
  /** «≈» de Tendencias: sale de sus seis meses, no del período elegido. */
  tendencias_aproximado: boolean;
  /** Patas de préstamo de Grupos: se ven en Registros y no suman aquí. */
  no_suman: string[];
  /** Los de una divisa que la app no reconoce. */
  sin_convertir: number;
  incompleto: boolean;
}

/** La Distribución del mes en el Panel: las primeras de la misma lista. */
export type DistribucionPanel = TrozoCategoria[];

export function repartoDe(d: Estadisticas, lado: Lado): Reparto {
  return lado === "gasto" ? d.distribucion : lado === "ingreso" ? d.distribucion_ingreso : d.distribucion_ambos;
}

// ─── El estado de la pantalla ──────────────────────────────────────────────────────────────────────────────────

export const TABS = ["resumen", "tendencias", "distribucion"] as const;
export type Tab = (typeof TABS)[number];

/** Los filtros de esta pantalla: los de la hoja de Registros (EST-21). */
export const FILTROS_EST = ["cuenta", "categoria", "etiqueta", "necesidad", "divisa"] as const;
/** Los que no se pueden ocultar, solo mostrar. */
export const FILTROS_EST_SUELTOS = ["tipo", "monto", "nota"] as const;

export interface EstadoEst {
  periodo: Periodo;
  tab: Tab;
  lado: Lado;
  dim: Dimension;
  filtros: Filtros;
  /** Con qué se compara. Sin elegir aquí, lo último que se eligió (`contraElegida`). */
  contra?: Contra;
}

const INICIAL: EstadoEst = { periodo: { tipo: "mes" }, tab: "resumen", lado: "gasto", dim: "categorias", filtros: {} };

export function guardarEstado(e: EstadoEst): string {
  return JSON.stringify({ ...e, periodo: escribirPeriodo(e.periodo) });
}

/** Lo contrario. Lo que no se entienda (un texto de otra sección, una versión vieja) queda como al entrar. */
export function leerEstado(guardado: string): EstadoEst {
  let g: Partial<Record<keyof EstadoEst, unknown>> = {};
  try {
    g = (JSON.parse(guardado) ?? {}) as typeof g;
  } catch {
    // No es un estado.
  }
  const uno = <T extends string>(de: readonly T[], v: unknown, si: T): T => (de.includes(v as T) ? (v as T) : si);
  const f = (typeof g.filtros === "object" && g.filtros !== null ? g.filtros : {}) as Record<string, unknown>;
  let filtros: Filtros = {};
  for (const clave of CON_LADOS.filter((c) => (FILTROS_EST as readonly string[]).includes(c))) {
    for (const k of [clave, `no_${clave}`] as const) if (typeof f[k] === "string") filtros = poner(filtros, k, f[k] as string);
  }
  for (const k of FILTROS_EST_SUELTOS) if (typeof f[k] === "string") filtros = poner(filtros, k, f[k] as string);
  // Una transferencia no cuenta en Estadísticas: ese tipo, traído de Registros, la dejaría vacía.
  filtros = poner(filtros, "tipo", valores(filtros, "tipo").filter((x) => x === "gasto" || x === "ingreso"));
  const lado = uno(LADOS, g.lado, INICIAL.lado);
  const dim = uno(DIMENSIONES, g.dim, INICIAL.dim);
  return {
    periodo: leerPeriodo(typeof g.periodo === "string" ? g.periodo : null) ?? INICIAL.periodo,
    tab: uno(TABS, g.tab, INICIAL.tab),
    lado,
    dim: dimensionDe(lado, dim),
    filtros,
    ...(g.contra === "anterior" || g.contra === "anio" ? { contra: g.contra } : {}),
  };
}

/** Los ingresos no tienen necesidad: se vuelve a las categorías. */
export function dimensionDe(lado: Lado, dim: Dimension): Dimension {
  return lado === "ingreso" && dim === "necesidades" ? "categorias" : dim;
}

/** El único tipo que se ve, si el filtro deja solo uno. */
export function soloTipo(f: Filtros): "gasto" | "ingreso" | null {
  const [uno, otro] = valores(f, "tipo");
  return !otro && (uno === "gasto" || uno === "ingreso") ? uno : null;
}

/** Cuántos valores hay puestos en la hoja. */
export function cuantosFiltros(f: Filtros): number {
  return FILTROS_EST.reduce((n, c) => n + valores(f, c).length + valores(f, `no_${c}`).length, 0) + valores(f, "tipo").length + Number(!!f.monto) + Number(!!f.nota);
}
