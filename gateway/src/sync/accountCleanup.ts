/**
 * Lo que queda de una cuenta en Cloudflare después de eliminarla en Supabase: ni `delete_personal_account` ni
 * `web_delete_account` lo alcanzan. Lo comparten el iPhone (`POST /account/delete`) y Yala web (`src/web/accountDelete.ts`),
 * para que las dos borren lo mismo.
 *
 * Va SIEMPRE después del borrado de la base: si aquél falla, el derecho Pro tiene que seguir intacto. Y ninguna pieza tumba la
 * respuesta: la cuenta ya no existe, y decir que falló invitaría a repetir.
 *
 * Lo del DISPOSITIVO se queda a propósito: la fila de `attest_keys` de D1 (por keyId, sin columna de cuenta) y su contador, que
 * guarda el cupo de prueba de la IA (`forgetAccountQuota`). La política lo dice en «Cuánto tiempo guardamos tus datos», y lo fija
 * `account.delete.test.ts`.
 */
import type { Env } from "../env";
import { deleteConnectorData } from "../connector/store";
import { deleteAccountEntitlement } from "../db";
import { deleteMailData } from "../mail/store";
import { forgetAccountQuota } from "../ratelimit";

export async function cleanUpDeletedAccount(env: Env, sub: string): Promise<void> {
  const pieces: [string, () => Promise<unknown>][] = [
    // C-8: el derecho Pro por cuenta, con el `sub` y su `original_transaction_id`.
    ["entitlement", () => deleteAccountEntitlement(env, sub)],
    // El correo del banco (2.3): la dirección, la cola de movimientos leídos y las huellas de los avisos vistos.
    ["mail", () => deleteMailData(env, sub)],
    // Lo que apuntó la IA de la persona por el conector (2.3).
    ["connector", () => deleteConnectorData(env, sub)],
    // La conciliación gratis del mes en Yala web (migración 0011): sin la tabla falla solo esta pieza.
    ["reconciler", () => env.DB.prepare("DELETE FROM conciliador_web_uso WHERE user_id = ?").bind(sub).run()],
  ];
  // El contador de uso de la CUENTA (Durable Object `sub:<sub>`).
  if (env.RATE_LIMITER) pieces.push(["quota", () => forgetAccountQuota(env, sub)]);
  for (const [name, run] of pieces) {
    try {
      await run();
    } catch (e) {
      console.log(`[account-delete] ${name} cleanup falló: ${e instanceof Error ? e.message : "unknown"}`);
    }
  }
}
