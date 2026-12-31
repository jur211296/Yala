/**
 * Cómo dejó la persona la barra del celular y «Más» (PANEL-39 y PANEL-40, YAL-882): qué pestañas van abajo, los dos accesos que
 * van arriba en grande y el orden de las secciones. Se guarda en este navegador, por persona, como la app lo guarda en cada
 * aparato; en un equipo compartido no pasa de la pestaña.
 *
 * Qué va en cada sitio es lo de la app (`VistaMasArmado.swift`), con lo que solo tiene la web en «Más herramientas»: la Bandeja,
 * Yala IA y Buscar. Sin textos ni JSX, para probarlo sin navegador.
 */
import { useSyncExternalStore } from "react";
import { destinoCompartido } from "./filtrosCompartidos";
import { ELEGIBLES, ELEGIBLES_MAX, escribirDireccion, PESTANAS, type Sec } from "./navegacion";
import { almacen, quienEs } from "./yala-ia/permisos";

export type SeccionMas = "estadisticas" | "planificacion" | "reportes" | "herramientas";
export const SECCIONES_MAS: readonly SeccionMas[] = ["estadisticas", "planificacion", "reportes", "herramientas"];

/** Los accesos de «Más», en el orden de la app. El nombre es lo que se guarda: no se renombra. */
const SECCION = {
  panel: "herramientas",
  registros: "herramientas",
  resumen: "estadisticas",
  tendencias: "estadisticas",
  distribucion: "estadisticas",
  presupuestos: "planificacion",
  pagos: "planificacion",
  cuotas: "planificacion",
  metas: "planificacion",
  comparativa: "reportes",
  flujo: "reportes",
  grupos: "herramientas",
  bandeja: "herramientas",
  ia: "herramientas",
  buscar: "herramientas",
  ajustes: "herramientas",
} as const satisfies Record<string, SeccionMas>;
export type Acceso = keyof typeof SECCION;
export const ACCESOS = Object.keys(SECCION) as readonly Acceso[];

export const ARRIBA_MAX = 2;
const ARRIBA: readonly Acceso[] = ["panel", "registros"];

export interface Disposicion {
  pestanas: readonly Sec[];
  arriba: readonly Acceso[];
  secciones: readonly SeccionMas[];
}
export const DE_FABRICA: Disposicion = { pestanas: PESTANAS, arriba: ARRIBA, secciones: SECCIONES_MAS };

/** De lo que venga, lo que existe, sin repetir. */
const conocidos = <T extends string>(v: unknown, de: readonly T[]): T[] => (Array.isArray(v) ? [...new Set(v)].filter((x): x is T => (de as readonly unknown[]).includes(x)) : []);

/** Lo guardado, corregido: hasta tres pestañas, siempre dos accesos arriba y las cuatro secciones. */
export function leerDisposicion(v: unknown): Disposicion {
  const o = (v && typeof v === "object" ? v : {}) as Partial<Record<keyof Disposicion, unknown>>;
  return {
    // Ninguna también vale: Panel y «Más», como en la app.
    pestanas: Array.isArray(o.pestanas) ? conocidos(o.pestanas, ELEGIBLES).slice(0, ELEGIBLES_MAX) : PESTANAS,
    arriba: [...new Set([...conocidos(o.arriba, ACCESOS).slice(0, ARRIBA_MAX), ...ARRIBA])].slice(0, ARRIBA_MAX),
    secciones: [...new Set([...conocidos(o.secciones, SECCIONES_MAS), ...SECCIONES_MAS])],
  };
}

/** Tocar un acceso en «Arriba, en grande»: siempre dos. El nuevo entra y sale el que llevaba más tiempo. */
export function elegirArriba(a: Acceso, actual: readonly Acceso[]): readonly Acceso[] {
  return actual.includes(a) ? actual : [...actual, a].slice(-ARRIBA_MAX);
}

/** Pone o quita una pestaña; con tres puestas no entra otra. */
export function alternarPestana(s: Sec, actual: readonly Sec[]): readonly Sec[] {
  if (actual.includes(s)) return actual.filter((x) => x !== s);
  return actual.length < ELEGIBLES_MAX && ELEGIBLES.includes(s) ? [...actual, s] : actual;
}

/** Los accesos que hay. En «Solo gastos» no hay Flujo de caja, como en Reportes. */
export const accesosDe = (soloGastos: boolean): readonly Acceso[] => ACCESOS.filter((a) => !(soloGastos && a === "flujo"));

/** Lo que pinta «Más»: los dos de arriba y, debajo, cada sección con lo que le queda. Una sin filas no sale. */
export function armarMas(d: Disposicion, soloGastos: boolean): { arriba: readonly Acceso[]; secciones: { id: SeccionMas; accesos: readonly Acceso[] }[] } {
  const hay = accesosDe(soloGastos);
  const arriba = [...new Set([...d.arriba, ...ARRIBA])].filter((a) => hay.includes(a)).slice(0, ARRIBA_MAX);
  return {
    arriba,
    secciones: d.secciones.map((id) => ({ id, accesos: hay.filter((a) => SECCION[a] === id && !arriba.includes(a)) })).filter((s) => s.accesos.length > 0),
  };
}

/** A dónde lleva cada acceso, con el período y los filtros elegidos en las demás pantallas. `null`: Buscar, que se abre encima. */
export function destinoDe(a: Acceso, home: Sec): { sec: Sec; url: string; texto: string } | null {
  const a_ = (sec: Sec, d = destinoCompartido(sec, home)) => ({ sec, ...d });
  switch (a) {
    case "buscar":
      return null;
    case "ajustes":
      return a_("configurar");
    case "resumen":
      return a_("estadisticas");
    case "tendencias":
    case "distribucion":
      return a_("estadisticas", destinoCompartido("estadisticas", home, undefined, a));
    case "comparativa":
      return a_("reportes");
    case "flujo":
      return a_("reportes", { url: escribirDireccion({ sec: "reportes", q: { vista: "flujo" } }, home), texto: "" });
    default:
      return a_(a);
  }
}

// ─── Guardarla ─────────────────────────────────────────────────────────────────────────────────────────────────

const clave = () => `yala.mas.${quienEs().persona}`;
let actual: { de: string; d: Disposicion } | null = null;
const oyentes = new Set<() => void>();

export function disposicion(): Disposicion {
  const de = clave();
  if (actual?.de !== de) {
    let v: unknown = null;
    try {
      v = JSON.parse(almacen()?.getItem(de) ?? "null");
    } catch {
      // Algo que no se entiende o un navegador que no deja leer: la de fábrica.
    }
    actual = { de, d: leerDisposicion(v) };
  }
  return actual.d;
}

export function guardarDisposicion(cambio: Partial<Disposicion>): void {
  const d = leerDisposicion({ ...disposicion(), ...cambio });
  actual = { de: clave(), d };
  try {
    almacen()?.setItem(clave(), JSON.stringify(d));
  } catch {
    // Sin almacenamiento, dura lo que la página.
  }
  oyentes.forEach((f) => f());
}

export function useDisposicion(): Disposicion {
  return useSyncExternalStore((f) => {
    oyentes.add(f);
    return () => void oyentes.delete(f);
  }, disposicion, disposicion);
}
