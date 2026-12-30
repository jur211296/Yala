/**
 * Hasta dónde llega «Ver proyectado» (`ProjectedFlowCalculator.horizon`). Aparte de `proyeccion.ts` para que la página pueda saber si
 * enseña el botón sin cargar la lectura de la nube.
 */
import { addDays, monthEnd, weekStart, yearEnd, type Day } from "../../../../shared-core/src/logic/dates";
import { cicloEntero, limites, type Calendario, type Periodo } from "./periodos";

/** El último día del período entero si aún queda alguno por delante; si no, `null` y no hay nada que proyectar. */
export function finDeLaProyeccion(p: Periodo, cal: Calendario): Day | null {
  const { hoy, primerDia } = cal;
  const fin = (): Day => {
    switch (p.tipo) {
      case "semana":
        return addDays(weekStart(hoy, primerDia), 6);
      case "mes":
        return monthEnd(hoy);
      case "cobro":
        return cicloEntero(p, cal)!.hasta;
      case "anio":
        return yearEnd(hoy);
      default:
        return limites(p, cal).hasta;
    }
  };
  const hasta = fin();
  return hasta > hoy ? hasta : null;
}
