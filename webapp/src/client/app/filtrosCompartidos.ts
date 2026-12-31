/**
 * El filtro te sigue entre pantallas (REG-23, YAL-864), como en la app (`SessionState`): el período y los filtros que se eligen en
 * el Panel, en Registros, en Estadísticas o en la Comparativa de Reportes valen al entrar en las demás. Viven en la pestaña del
 * navegador y se van al cerrar sesión.
 *
 * - Se comparte lo que la persona ELIGE con el período, la hoja de filtros o los chips. Lo que trae una gráfica, un enlace o la
 *   búsqueda, no: ir a ver los gastos de un día no deja el Panel en ese día.
 * - Se aplica al ENTRAR en una pantalla por el menú (`destinoCompartido`). Dentro manda su dirección y su paso del historial, así
 *   que Atrás devuelve lo que había y un enlace abre lo que dice.
 * - Un filtro que una pantalla no tiene (las transferencias, en el Panel) no se aplica en ella y se guarda para las demás. Quitar todos
 *   los que sí se ven los quita todos: nadie espera uno puesto que no vio.
 */
import { escribirPeriodo, leerPeriodo, type Periodo } from "../../worker/lecturas/periodos";
import { empaquetar, poner, valores, type ClaveFiltro, type Filtros } from "./api";
import { direccionDeEst, FILTROS_EST, FILTROS_EST_SUELTOS, filtrosDeEst, guardarEstado, type EstadoEst } from "./estadisticas/tipos";
import { escribirDireccion, pathOf, type Sec } from "./navegacion";
import { periodoInicial } from "./preferencias";

const CLAVE = "yala.filtros.compartidos";

const conSuSin = (claves: readonly string[]) => claves.flatMap((c) => [c, `no_${c}`]) as ClaveFiltro[];
const DE_EST = [...conSuSin(FILTROS_EST), ...FILTROS_EST_SUELTOS];
/** Qué filtros tiene cada pantalla. «Hormiga» no está: son las compras de una tarjeta, no algo que se elija. */
const SUYOS = {
  // El Panel filtra con la hoja de Estadísticas (PANEL-21), y sus tarjetas salen de las mismas lecturas.
  panel: DE_EST,
  estadisticas: DE_EST,
  registros: [...conSuSin(["cuenta", "categoria", "etiqueta", "necesidad", "divisa"]), "tipo", "monto", "nota"],
  // La Comparativa filtra con la hoja de Estadísticas (EST-49).
  reportes: DE_EST,
} as const satisfies Partial<Record<Sec, readonly ClaveFiltro[]>>;
export type PantallaConFiltros = keyof typeof SUYOS;

export interface Compartido {
  periodo: Periodo;
  filtros: Filtros;
}

const solo = (f: Filtros, claves: readonly ClaveFiltro[]): Filtros => Object.fromEntries(Object.entries(f).filter(([k]) => (claves as readonly string[]).includes(k)));

/** Lo compartido después de elegir `periodo` y `filtros` en una pantalla. Sin `filtros`, solo cambió el período. */
export function combinar(antes: Compartido | null, pantalla: PantallaConFiltros, periodo: Periodo, filtros?: Filtros): Compartido {
  const previos = antes?.filtros ?? {};
  if (!filtros) return { periodo, filtros: previos };
  const claves: readonly ClaveFiltro[] = SUYOS[pantalla];
  const suyos = solo(filtros, claves);
  // «Transferencia» no se ve en el Panel, en Estadísticas ni en la Comparativa: si allí no se tocó el tipo, se guarda para las demás como cualquier otro que no tiene.
  const sinTocar = pantalla !== "registros" && previos.tipo && poner({}, "tipo", valores(previos, "tipo").filter((x) => x !== "transferencia")).tipo === filtros.tipo;
  const tipo = sinTocar ? { tipo: previos.tipo } : {};
  // De lo que sí se veía ahí: una transferencia suelta, no.
  const seVeian = Object.keys(solo(previos, claves)).filter((k) => k !== "tipo" || pantalla === "registros" || valores(previos, "tipo").some((x) => x !== "transferencia"));
  const losQuito = Object.keys(suyos).length === 0 && seVeian.length > 0;
  return { periodo, filtros: losQuito ? {} : { ...solo(previos, (Object.keys(previos) as ClaveFiltro[]).filter((k) => !claves.includes(k))), ...suyos, ...tipo } };
}

let memoria: Compartido | null = null;
/** De quién son: en una pestaña donde entra otra cuenta, los de antes no valen. */
let duenio = 0;

/** Lo guardado en la pestaña, si es de esa cuenta (`huellaDe`). Lo llama el Shell al montarse. */
export function abrirCompartidos(de: number): void {
  duenio = de;
  memoria = null;
  try {
    const g = JSON.parse(sessionStorage.getItem(CLAVE) ?? "null") as { de?: unknown; periodo?: unknown; filtros?: unknown } | null;
    if (!g || g.de !== de) return;
    const periodo = leerPeriodo(typeof g.periodo === "string" ? g.periodo : null);
    let filtros: Filtros = {};
    for (const [k, v] of Object.entries((g.filtros ?? {}) as Record<string, unknown>)) {
      if ((SUYOS.registros as readonly string[]).includes(k) && typeof v === "string") filtros = poner(filtros, k as ClaveFiltro, v);
    }
    if (periodo) memoria = { periodo, filtros };
  } catch {
    // Sin almacenamiento de la pestaña, lo compartido dura lo que la página.
  }
}

export function compartir(pantalla: PantallaConFiltros, periodo: Periodo, filtros?: Filtros): void {
  memoria = combinar(memoria, pantalla, periodo, filtros);
  try {
    sessionStorage.setItem(CLAVE, JSON.stringify({ de: duenio, periodo: escribirPeriodo(memoria.periodo), filtros: memoria.filtros }));
  } catch {
    // Ídem.
  }
}

/** Al cerrar sesión no queda qué se estaba mirando (`Shell.tsx`). */
export function olvidarCompartidos(): void {
  memoria = null;
  try {
    sessionStorage.removeItem(CLAVE);
  } catch {
    // Ídem.
  }
}

/** El estado del Panel como lo guarda el historial (`leerEstadoPanel`). */
export function guardarEstadoPanel(e: Compartido): string {
  return JSON.stringify({ panel: 1, periodo: escribirPeriodo(e.periodo), filtros: e.filtros });
}

/** Estadísticas en ese estado: su dirección, para compartirla, y todo lo elegido para el historial. */
export function haciaEstadisticas(e: EstadoEst, contraDeSiempre?: EstadoEst["contra"]): { url: string; texto: string } {
  return { url: escribirDireccion({ sec: "estadisticas", q: direccionDeEst(e, periodoInicial(), contraDeSiempre) }, "panel"), texto: guardarEstado(e) };
}

/**
 * A dónde lleva el menú: la sección con lo compartido puesto o, si no hay nada elegido, la de siempre. `tab`: qué pestaña de
 * Estadísticas abre («Más» lleva directo a cada una).
 */
export function destinoCompartido(sec: Sec, home: Sec, de: Compartido | null = memoria, tab: EstadoEst["tab"] = "resumen"): { url: string; texto: string } {
  const plana = { url: tab === "resumen" ? pathOf(sec, home) : escribirDireccion({ sec, q: { pestana: tab } }, home), texto: "" };
  if (!de || !(sec in SUYOS)) return plana;
  const pantalla = sec as PantallaConFiltros;
  const filtros = solo(de.filtros, SUYOS[pantalla]);
  const periodo = escribirPeriodo(de.periodo);
  const deSiempre = periodo === escribirPeriodo(periodoInicial());
  if (deSiempre && Object.keys(filtros).length === 0) return plana;
  switch (pantalla) {
    case "panel":
      return { ...plana, texto: guardarEstadoPanel({ periodo: de.periodo, filtros: filtrosDeEst(filtros) }) };
    case "estadisticas":
      return haciaEstadisticas({ tab, lado: "gasto", dim: "categorias", periodo: de.periodo, filtros: filtrosDeEst(filtros) });
    case "registros":
      return { url: escribirDireccion({ sec, q: { periodo: deSiempre ? undefined : periodo, cuenta: filtros.cuenta, categoria: filtros.categoria } }, home), texto: empaquetar({ texto: "", filtros }) };
    case "reportes": {
      const suyos = filtrosDeEst(filtros);
      return { url: escribirDireccion({ sec, q: { periodo: deSiempre ? undefined : periodo, ...suyos } }, home), texto: empaquetar({ texto: "", filtros: suyos }) };
    }
  }
}
