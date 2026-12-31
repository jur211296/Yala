/**
 * Primeros pasos en la web (AJU-25, YAL-882): los de la app (`SetupStep.swift`), menos el de la pantalla de inicio, que solo existe en el
 * iPhone. Un paso está hecho cuando lo dicen los datos de la cuenta; solo «Mira a dónde va tu dinero» se marca al abrirlo.
 *
 * Los ve quien abre el Panel sin registros, y le siguen hasta que los termina o los cierra. Quien ya usaba la web no los ve. Cómo va se
 * guarda en este navegador, por persona. Sin JSX, para probarlo sin navegador.
 */
import { almacen, quienEs } from "./yala-ia/permisos";

export const PASOS = ["cuenta", "registro", "presupuesto", "pagos", "grupo", "dinero"] as const;
export type PasoInicial = (typeof PASOS)[number];

export interface EstadoDePasos {
  /** Empezó sin registros: la lista es para esta persona. */
  empezo: boolean;
  cerrada: boolean;
  /** Ya abrió Estadísticas desde la lista. */
  dinero: boolean;
}

const clave = () => `yala.pasos.${quienEs().persona}`;
let memoria: { de: string; e: EstadoDePasos } | null = null;

export function estadoDePasos(): EstadoDePasos {
  const de = clave();
  if (memoria?.de !== de) {
    let v: Partial<Record<keyof EstadoDePasos, unknown>> = {};
    try {
      v = (JSON.parse(almacen()?.getItem(de) ?? "null") as typeof v | null) ?? {};
    } catch {
      // No se entiende o no se puede leer: como quien nunca los vio.
    }
    memoria = { de, e: { empezo: v.empezo === true, cerrada: v.cerrada === true, dinero: v.dinero === true } };
  }
  return memoria.e;
}

export function anotarPasos(cambio: Partial<EstadoDePasos>): EstadoDePasos {
  const e = { ...estadoDePasos(), ...cambio };
  memoria = { de: clave(), e };
  try {
    almacen()?.setItem(clave(), JSON.stringify(e));
  } catch {
    // Sin almacenamiento, dura lo que la página.
  }
  return e;
}

/** ¿Va la lista en el Panel? */
export const vePasos = (e: EstadoDePasos, sinRegistros: boolean): boolean => !e.cerrada && (e.empezo || sinRegistros);

/** Lo hecho, y el primero que falta (`null`: todos). */
export function avance(hechos: Readonly<Record<PasoInicial, boolean>>): { actual: PasoInicial | null; numero: number } {
  const i = PASOS.findIndex((p) => !hechos[p]);
  return i < 0 ? { actual: null, numero: PASOS.length } : { actual: PASOS[i]!, numero: i + 1 };
}
