/**
 * La «X» de la tarjeta de ganancia o pérdida por tipo de cambio (PANEL-29), con la regla de la app (`FXPnLDismissal.swift`): cerrada, no
 * vuelve hasta que el tipo de cambio se mueve un 2 %, en cualquier sentido. Se guarda la tasa de cada divisa al cerrar, no el
 * resultado: la ganancia también cambia al comprar o gastar dólares, y eso no es que el tipo de cambio haya variado.
 *
 * Como en el iPhone, el cierre se queda en este navegador y es de cada persona; en un equipo compartido no pasa de la pestaña.
 */
import type { ResumenCambio } from "../../worker/lecturas/cambio";
import type { Almacen } from "./pagos/respuestas";

/** Lo que tiene que moverse la tasa para que la tarjeta vuelva (`relevantVariation`). */
export const VARIACION_RELEVANTE = 0.02;

export interface CierreDeCambio {
  /** Contra qué moneda están medidas las tasas. Con otra principal no se comparan. */
  divisa: string;
  tasas: Record<string, number>;
}
type Resumen = Pick<ResumenCambio, "divisa" | "dominante"> & { filas: readonly Pick<ResumenCambio["filas"][number], "divisa" | "tasa_hoy">[] };

const protagonista = (r: Resumen) => r.filas.find((f) => f.divisa === r.dominante);

/** Cierra la tarjeta. Las divisas cerradas antes que hoy no salen se conservan: cerrar los euros no devuelve los dólares. */
export function cerrar(r: Resumen, antes: CierreDeCambio | null): CierreDeCambio {
  return { divisa: r.divisa, tasas: { ...(antes?.divisa === r.divisa ? antes.tasas : {}), ...Object.fromEntries(r.filas.map((f) => [f.divisa, f.tasa_hoy])) } };
}

/** ¿Sigue oculta? Mira la divisa de la que habla su frase. */
export function oculta(c: CierreDeCambio | null, r: Resumen): boolean {
  const f = protagonista(r);
  const cerrada = c?.divisa === r.divisa && f ? c.tasas[f.divisa] : undefined;
  if (!f || cerrada === undefined || !(cerrada > 0)) return false;
  // La app compara con decimales exactos: un 2 % justo ya la devuelve.
  return Math.abs(f.tasa_hoy - cerrada) / cerrada < VARIACION_RELEVANTE - 1e-9;
}

/** Lo que queda del cierre cuando la tarjeta vuelve: la divisa que la trajo se olvida, o una tasa que ronda el 2 % la haría entrar y salir. */
export function alVolver(c: CierreDeCambio, r: Resumen): CierreDeCambio | null {
  if (c.divisa !== r.divisa) return null;
  const tasas = Object.fromEntries(Object.entries(c.tasas).filter(([d]) => d !== protagonista(r)?.divisa));
  return Object.keys(tasas).length > 0 ? { ...c, tasas } : null;
}

const claveDe = (persona: string) => `yala.panel.cambio.${persona}`;

export function leerCierre(a: Almacen | null, persona: string): CierreDeCambio | null {
  try {
    const x = JSON.parse(a?.getItem(claveDe(persona)) ?? "null") as Partial<CierreDeCambio> | null;
    if (!x || typeof x.divisa !== "string" || !x.tasas || typeof x.tasas !== "object") return null;
    return { divisa: x.divisa, tasas: Object.fromEntries(Object.entries(x.tasas).filter((e): e is [string, number] => typeof e[1] === "number" && Number.isFinite(e[1]))) };
  } catch {
    return null;
  }
}

export function guardarCierre(a: (Almacen & { removeItem(k: string): void }) | null, persona: string, c: CierreDeCambio | null): void {
  try {
    if (c) a?.setItem(claveDe(persona), JSON.stringify(c));
    else a?.removeItem(claveDe(persona));
  } catch {
    // Sin almacén, el cierre vale mientras la página siga abierta.
  }
}
