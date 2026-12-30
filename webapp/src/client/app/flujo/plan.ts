/** Lo que se decide al crear y cambiar el plan del Flujo de caja, sin pintar nada. */
import { parseAmount } from "../importe";
import type { LineaPropuesta, PagoParaLinea } from "../../../worker/lecturas/flujoPlanTipos";
import type { Metodo } from "../../../worker/lecturas/flujoCalculo";
import { round2 } from "../../../../../shared-core/src/logic/types";

/** Un monto de 0 o más con dos decimales como mucho; `null` si está vacío o no se entiende. */
export function montoEscrito(texto: string): number | null {
  const n = parseAmount(texto);
  return n === null || n < 0 || Math.abs(Math.round(n * 100) - n * 100) > 1e-6 ? null : n;
}
/** Un monto para seguir escribiéndolo: «600», «85.5». */
export const editable = (n: number) => String(round2(n));

/** Una línea de la propuesta como va quedando. */
export interface Eleccion {
  si: boolean;
  metodo: Metodo;
  /** El de un monto fijo. */
  monto: number | null;
}
export const eleccionInicial = (l: LineaPropuesta): Eleccion => ({ si: l.elegida, metodo: l.metodo, monto: null });
export const montoDe = (l: LineaPropuesta, e: Eleccion) => (e.metodo === "manual" ? (e.monto ?? 0) : (l.opciones[e.metodo] ?? l.monto));

export interface GrupoPropuesto {
  id: string;
  categoria: LineaPropuesta["categoria"];
  lineas: LineaPropuesta[];
  /** Alguna de sus líneas se repite cada mes: sale a la vista. */
  se_repite: boolean;
}

/** Por categoría, en el orden en que sale su primera línea (`FlujoCrearPlanLogica.agrupar`). */
export function agruparPropuesta(lineas: readonly LineaPropuesta[]): GrupoPropuesto[] {
  const grupos = new Map<string, GrupoPropuesto>();
  for (const l of lineas) {
    const id = l.categoria?.id ?? "sin";
    const g = grupos.get(id) ?? { id, categoria: l.categoria, lineas: [], se_repite: false };
    g.lineas.push(l);
    g.se_repite ||= l.se_repite;
    grupos.set(id, g);
  }
  return [...grupos.values()];
}

/** El final del resumen (`CashFlowSetupLogic.summaryOutcome`): sin ingresos a la vista y sin decir cuánto se recibe, no se dice que falta dinero. */
export function resumenDelPlan(ingresos: number, gastos: number, pregunta: boolean, escrito: number | null): { como: "queda" | "falta"; importe: number } | { como: "sin_ingreso" } {
  if (pregunta && escrito === null) return { como: "sin_ingreso" };
  const neto = round2(ingresos + (escrito ?? 0) - gastos);
  return { como: neto < 0 ? "falta" : "queda", importe: Math.abs(neto) };
}

/** Lo que suman los pagos elegidos ese mes, con el extra. */
export function sumaDePagos(pagos: readonly (PagoParaLinea & { convertido: number })[], elegidos: readonly string[], extra: number | null): number {
  return round2(elegidos.reduce((a, id) => a + (pagos.find((p) => p.id === id)?.convertido ?? 0), extra ?? 0));
}
