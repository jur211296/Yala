/** El segundo paso de «Compartido» (YAL-852): el gasto ya está en el grupo y falta que el pendiente se vaya. */
import { llevarAGrupo, motivoDeEscritura } from "./api";

/** Los gastos ya creados cuyo pendiente no se pudo quitar: al volver a «Compartido» solo se repite eso. */
export const creados = new Map<string, { grupo: string; gasto: string }>();
const esperar = (ms: number) => new Promise((r) => setTimeout(r, ms));

/** El gasto ya está en el grupo: el pendiente se va. Un fallo de red se reintenta; dice si se fue. */
export async function quitarElPendiente(id: string, grupo: string, gasto: string, pausa = esperar): Promise<boolean> {
  creados.set(id, { grupo, gasto });
  for (let i = 0; i < 3; i++) {
    if (i) await pausa(700 * i);
    try {
      await llevarAGrupo(id, grupo, gasto);
      creados.delete(id);
      return true;
    } catch (err) {
      const m = motivoDeEscritura(err);
      // Otro aparato lo resolvió en ese instante: ya no está pendiente.
      if (m === "conflicto") {
        creados.delete(id);
        return true;
      }
      if (m === "no_existe" || m === "no_permitido") break;
    }
  }
  return false;
}
