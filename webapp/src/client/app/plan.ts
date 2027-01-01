/** Si la cuenta tiene Yala Pro, preguntado una vez por visita. Sin respuesta es que no, y la siguiente vez se vuelve a preguntar. */
import { getJson } from "./api";

let pedido: Promise<boolean> | null = null;

export function esPro(): Promise<boolean> {
  pedido ??= getJson<{ pro: boolean }>("/api/ajustes/plan").then(
    (r) => r.pro === true,
    () => {
      pedido = null;
      return false;
    },
  );
  return pedido;
}
