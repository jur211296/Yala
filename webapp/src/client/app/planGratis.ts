/**
 * El plan gratis, en un solo sitio para la página y el Worker (YAL-860, decisión 2 de Jürgen del 29-dic: los límites son los
 * mismos en la web y en el iPhone). Las cifras son las de la app (`ProFeature.freeLimit` y `gateway/src/policy.ts`); la prueba
 * `paridad2-plan-gratis/tabla-y-oferta.test.ts` las compara con esos archivos.
 */

export const LIMITE_CUENTAS = 4;
export const LIMITE_PRESUPUESTOS = 3;
/** Dictados y fotos de prueba, una sola vez por cuenta. */
export const PRUEBA_VOZ = 5;
export const PRUEBA_FOTOS = 5;

/** Una cuenta de las que cuentan para el límite. Una tarjeta en dos monedas es una sola. */
export interface CuentaDelPlan {
  id: string;
  nombre: string;
  /** Las monedas de la tarjeta, la principal primero. */
  divisas: string[];
  icono: string | null;
  color: string | null;
}

export interface PresupuestoDelPlan {
  id: string;
  nombre: string;
  limite: number;
  divisa: string;
}

/** `GET /api/plan/limites`. */
export interface LimitesDelPlan {
  pro: boolean;
  /** Tuvo Yala Pro en esta cuenta y ya terminó. */
  termino: boolean;
  /** Las activas, por nombre: en el orden en que la app las deja elegidas. */
  cuentas: CuentaDelPlan[];
  /** Los activos, del más nuevo al más viejo. */
  presupuestos: PresupuestoDelPlan[];
}

/** Lo que falta elegir al terminar Pro. `null`: todo cabe. */
export function porElegir(l: LimitesDelPlan): { cuentas: boolean; presupuestos: boolean } | null {
  if (l.pro || !l.termino) return null;
  const cuentas = l.cuentas.length > LIMITE_CUENTAS;
  const presupuestos = l.presupuestos.length > LIMITE_PRESUPUESTOS;
  return cuentas || presupuestos ? { cuentas, presupuestos } : null;
}

/** Tocar una fila: quita la elegida, elige si cabe y, con el cupo lleno, `lleno` sin cambiar nada (como la hoja de la app). */
export function alternar(elegidos: readonly string[], id: string, limite: number): string[] | "lleno" {
  if (elegidos.includes(id)) return elegidos.filter((x) => x !== id);
  return elegidos.length >= limite ? "lleno" : [...elegidos, id];
}
