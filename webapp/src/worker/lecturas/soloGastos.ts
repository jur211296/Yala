import type { YalaReader } from "../../../../shared-core/src/data";

/**
 * Si «Solo gastos» está encendido. Va aparte porque `loadPrefs` trae solo las tres preferencias del núcleo. Si no se puede
 * leer, falla la lectura entera: suponer que está apagado enseñaría los saldos e ingresos que la persona pidió ocultar.
 */
export async function soloGastosDe(reader: YalaReader): Promise<boolean> {
  const r = await reader.one<{ value: string | null }>("user_preferences", [["select", "value"], ["key", "eq.expensesOnlyMode"]], 1);
  return r[0]?.value === "true";
}
