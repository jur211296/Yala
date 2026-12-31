/** Lo que viaja en `GET /api/salud-financiera/mejoras`, aparte para que la página no arrastre los tipos del Worker. */
import type { Day } from "../../../../shared-core/src/logic/dates";

export interface PropuestaDeLimite {
  veces: number;
  periodos: number;
  promedio: number;
  limite: number;
}
export interface Recorte {
  nombre: string | null;
  importe: number;
  /** Su subcategoría o su categoría, para verla en Registros. `null`: sin categoría. */
  id: string | null;
}
export interface Mejoras {
  presupuesto: { id: string; nombre: string; divisa: string; desde: Day; hasta: Day; propuesta: PropuestaDeLimite | null; recortes: Recorte[] } | null;
  empezar: { nombre: string; al_mes: number; divisa: string } | null;
  repetidos: string[];
}
