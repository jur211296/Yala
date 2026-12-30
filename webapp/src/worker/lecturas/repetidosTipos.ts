/** Lo que viaja en `GET /api/pagos/repetidos`, aparte para que la página no arrastre los tipos del Worker. */
import type { Day } from "../../../../shared-core/src/logic/dates";

export type Cadencia = { tipo: "mensual"; dia: number; aprox: boolean } | { tipo: "semanal"; /** 1 = domingo, como en la app. */ dia: number };

export interface Repetido {
  clave: string;
  nombre: string;
  /** Es un servicio conocido: se crea como suscripción. */
  suscripcion: boolean;
  divisa: string;
  cadencia: Cadencia;
  veces: number;
  importe: number;
  variable: boolean;
  ultimo: Day;
  /** La próxima fecha, hoy o después. */
  proxima: Day;
}
export interface PropuestaDePago extends Repetido {
  cuenta: string | null;
  cuenta_nombre: string | null;
  subcategoria: string | null;
}

export type Cambio = { pago: string; /** Lo que se contestó: con otro monto u otra fecha, se vuelve a preguntar. */ ficha: string } & ({ tipo: "precio"; nuevo: number } | { tipo: "parado"; desde: Day });
export type CambioDePagoVisto = Cambio & { nombre: string; importe: number; divisa: string; logo?: string; foto?: string };

export interface Repetidos {
  propuestas: PropuestaDePago[];
  cambios: CambioDePagoVisto[];
}
