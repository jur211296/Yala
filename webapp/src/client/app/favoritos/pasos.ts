/**
 * Las reglas del asistente de «Nuevo favorito» (NUEVO-35): el port de `AsistenteFavoritoLogica` de la app. Sin textos ni JSX, para
 * probarlo sin navegador.
 */
import type { Favorito } from "../api";
import { importeDeLaCuenta } from "../importe";

export type Paso = "tipo" | "categoria" | "nombre" | "monto" | "cuenta" | "destino" | "resumen";

export interface Respuestas {
  tipo: Favorito["tipo"];
  subcategoria: string;
  nombre: string;
  monto: string;
  cuenta: string;
  destino: string;
}

/** Las preguntas que tocan con el tipo elegido. Con «Solo gastos» no se pregunta el tipo. */
export function pasosDe(tipo: Favorito["tipo"], soloGastos: boolean): Paso[] {
  const inicio: Paso[] = soloGastos ? [] : ["tipo"];
  return tipo === "transferencia" ? [...inicio, "nombre", "monto", "cuenta", "destino", "resumen"] : [...inicio, "categoria", "nombre", "monto", "cuenta", "resumen"];
}

/** Vacío vale (se pone al usarlo); escrito, tiene que entenderse. Acepta miles y sumas («1,200», «12+8»). */
export const montoVale = (texto: string): boolean => !texto.trim() || importeDeLaCuenta(texto) !== null;
/** Una transferencia no va de una cuenta a sí misma. Sin una de las dos, vale: se elige al usarlo. */
const cuentasValen = (r: Respuestas): boolean => r.tipo !== "transferencia" || !r.cuenta || r.cuenta !== r.destino;

export function puedeSeguir(paso: Paso, r: Respuestas): boolean {
  if (paso === "nombre") return r.nombre.trim() !== "";
  if (paso === "monto") return montoVale(r.monto);
  if (paso === "destino") return cuentasValen(r);
  if (paso === "resumen") return r.nombre.trim() !== "" && montoVale(r.monto) && cuentasValen(r);
  return true;
}

/** El destino que llega elegido: el que había si sigue valiendo; si no, la primera cuenta distinta de la de origen. */
export function destinoSugerido(actual: string, origen: string, cuentas: readonly string[]): string {
  return actual && actual !== origen && cuentas.includes(actual) ? actual : (cuentas.find((c) => c !== origen) ?? "");
}
