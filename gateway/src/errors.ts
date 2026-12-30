/**
 * Envelopes de error OpenAI-compatibles.
 *
 * CRÍTICO: el SDK MacPaw/OpenAI ignora el status HTTP ante respuestas no-2xx y solo sabe
 * decodificar `{"error":{message,type,param,code}}` (struct APIError). Por eso TODOS los
 * errores propios del gateway (attest/cuota/Pro) se devuelven en ese shape, con un `type`
 * discriminante que el cliente iOS mapea a sus errores tipados.
 * Ref: URLSessionProtocol+MakeDataTask.swift:30-34 y APIError.swift:19-23 del SDK.
 */

export type YalaErrorType =
  | "yala_attest_required"
  | "yala_attest_invalid"
  | "yala_attest_unknown_key"
  | "yala_pro_required"
  | "yala_quota_daily"
  | "yala_quota_burst"
  | "yala_unavailable"
  /// Kill-switch de Grupos: `GROUPS_BACKEND_ROLLOUT_PERCENT = 0` ⇒ 403 en las 4 rutas de `/groups/*`.
  /// Apagado DELIBERADO, jamás transitorio — el cliente NO debe reintentarlo (ver `groups/killSwitch.ts`).
  | "yala_groups_disabled"
  /// Capa de IA liviana de la Bandeja apagada (`BANDEJA_IA` distinto de "on"): 403 sin cuota ni modelo. Apagado
  /// deliberado: el cliente no reintenta, sigue con las reglas.
  | "yala_feature_off"
  /// Invitar por correo: no eres miembro activo del grupo, o el grupo no te deja invitar. 403.
  | "yala_invite_not_allowed"
  | "yala_bad_request"
  | "yala_bad_input"
  | "yala_account_reverting"
  | "yala_rpc_error"
  | "yala_siwa_not_configured"
  /// C-8: el JWS declara (`appAccountToken`) una cuenta de Yala distinta a la del JWT — la
  /// suscripción ya tiene dueño y el bind no la reasigna.
  | "yala_entitlement_owner_mismatch"
  /// IA (tabla tarea → modelo, 2026-10-07): el modelo pedido no está en la tabla ni es deducible.
  | "yala_model_not_allowed"
  /// IA: la cabecera `X-Yala-Task` nombra una tarea de otro cubo de cuota u otra ruta.
  | "yala_task_mismatch"
  /// IA: el proveedor elegido por la tabla falló (lo emiten los adaptadores, src/ai/providers/common.ts).
  | "yala_upstream_error"
  /// Cupo de prueba del plan free agotado (5 notas de voz o 5 fotos en total por instalación, sesión 2). 403: no se
  /// repone esperando; la app ofrece pasarse a Pro.
  | "yala_trial_exhausted"
  /// IA: el cuerpo supera el tope de su tarea (`maxBodyBytes` en src/ai/tasks.ts).
  | "yala_too_large";

interface OpenAIErrorBody {
  error: {
    message: string;
    type: string;
    param: string | null;
    code: string | null;
  };
}

export function errorBody(type: YalaErrorType, message: string, code?: string, param?: string): OpenAIErrorBody {
  return { error: { message, type, param: param ?? null, code: code ?? type } };
}

/** Respuesta de error OpenAI-compatible. `extraHeaders` p.ej. { "X-Yala-Limit": "daily" }. */
export function jsonError(
  type: YalaErrorType,
  message: string,
  status: number,
  extraHeaders?: Record<string, string>,
  param?: string,
): Response {
  // Metadata-only (sin bodies): tipo + status + motivo. Útil para diagnóstico/monitoreo.
  console.log(`[gw-err] ${status} ${type}: ${message}`);
  return new Response(JSON.stringify(errorBody(type, message, undefined, param)), {
    status,
    headers: { "content-type": "application/json", ...(extraHeaders ?? {}) },
  });
}
