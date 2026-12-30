/**
 * Lo que `flujoPlan.ts` contesta para crear y cambiar el plan del Flujo de caja. Aparte, porque la página también lo usa y no puede
 * arrastrar el código que escribe.
 */
import type { Day } from "../../../../shared-core/src/logic/dates";
import type { Tasa } from "./flujo";
import type { Metodo } from "./flujoCalculo";

/** Los métodos que miran los registros, en el orden en que se ofrecen. */
export const METODOS_DE_HISTORIA = ["average6m", "average3m", "lastMonth"] as const satisfies readonly Metodo[];
export type MetodoDeHistoria = (typeof METODOS_DE_HISTORIA)[number];

export interface Cara {
  nombre: string | null;
  icono: string | null;
  color: string | null;
}

/** Una línea que se propone (`SuggestedLine`). */
export interface LineaPropuesta {
  /** `s:<subcategoría>`, `c:<categoría>` o `p:<pago>`. */
  clave: string;
  nombre: string;
  icono: string | null;
  color: string | null;
  categoria: ({ id: string } & Cara) | null;
  ingreso: boolean;
  monto: number;
  metodo: Metodo;
  aproximado: boolean;
  /** En cuántos de los últimos seis meses hubo algo. */
  meses: number;
  elegida: boolean;
  /** Se repite cada mes con un monto parecido. */
  se_repite: boolean;
  /** Lo que daría cada forma de calcularla. `scheduled`, solo si sale de un pago. */
  opciones: Partial<Record<Metodo, number>>;
}

export interface Propuesta {
  /** Falso si la nube no deja leer el plan. */
  disponible: boolean;
  hay_plan: boolean;
  divisa: string;
  saldo_hoy: number | null;
  /** Cuántas cuentas suma. */
  cuentas: number;
  lineas: LineaPropuesta[];
  /** Dónde entra lo que la persona diga que recibe, si no hay ningún ingreso que proponer. */
  ingreso_en: string | null;
}

export interface OpcionDeLinea extends Cara {
  id: string;
  en_plan: boolean;
  /** El límite con que nacería, con cada forma de calcularlo. */
  opciones: Record<MetodoDeHistoria, number>;
}

export interface CategoriaParaLinea extends OpcionDeLinea {
  ingreso: boolean;
  /** Lo que movió en los últimos seis meses. */
  seis_meses: number;
  /** Con subcategorías, la línea es de una de ellas y no de la categoría. */
  subcategorias: OpcionDeLinea[];
}

export interface PagoParaLinea extends Cara {
  id: string;
  ingreso: boolean;
  activo: boolean;
  monto: number;
  aproximado: boolean;
  /** Lo de cada vez, en su moneda. */
  importe: number;
  divisa: string;
  frecuencia: string;
  cada: number;
  /** En qué línea del plan está ya. */
  linea: { id: string; nombre: string } | null;
}

export interface OpcionesParaLineas {
  divisa: string;
  categorias: CategoriaParaLinea[];
  pagos: PagoParaLinea[];
}

export interface CalculoDeLinea {
  linea: string;
  nombre: string;
  ingreso: boolean;
  mes: Day;
  divisa: string;
  /** Lo de ese mes. Con un monto escrito para ese mes, `manual`. */
  metodo: Metodo;
  monto: number;
  /** Lo que daría cada forma que mira los registros, y qué meses dejó fuera. */
  opciones: { metodo: Metodo; monto: number; aislados: Day[]; usados: Day[] }[];
  /** El monto fijo en otra moneda. */
  fijo: { importe: number; divisa: string } | null;
  pagos: (PagoParaLinea & { convertido: number; suma: boolean; convertido_aproximado: boolean })[];
  /** Los que suma, en su orden. */
  elegidos: string[];
  extra: number | null;
  /** Cuánto vale cada moneda ese mes. */
  tasas: Record<string, Tasa>;
}

/** Qué meses cambia un monto escrito a mano. */
export type Alcance = "mes" | "desde" | "todos";
