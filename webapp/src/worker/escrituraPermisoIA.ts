/**
 * Dar o quitar el permiso de Yala IA, y elegir cómo te habla, desde la web (YAL-861).
 *
 *   POST /api/ia/permisos/guardar  {permiso: "chat", dado: true}          un permiso
 *                                  {tono: "sarcastic", enfoque: "saver"}  el tono, el enfoque o los dos
 *
 * Va por `web_set_ai_preferences` (web9_20), en una sola transacción. Sin ella aplicada, 409 `escritura_apagada`: no se guarda nada y la
 * IA sigue sin usarse. Contesta los permisos como quedaron en la cuenta, releídos: si el iPhone cambió algo después, manda eso.
 */
import { permisosDeIA, prefsDelCambio } from "./lecturas/permisosIA";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const prefs = prefsDelCambio(p.cuerpo);
  if (!prefs) return { ok: false, error: "invalid", campo: "permiso" };
  const r = await p.rpc("web_set_ai_preferences", { p_prefs: prefs, p_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, body: await permisosDeIA(p.lector) };
}

export const GUARDAR_PERMISO_IA: RutaDeEscritura = { escribir: guardar };
