import type { Tier } from "./attest/session";

/** Categorías de uso (cada endpoint de IA mapea a una). `sync` = tráfico de Modo Nube. */
export type Category = "chat" | "vision" | "voice" | "insights" | "suggestions" | "receipt" | "statement" | "inbox" | "rates" | "sync" | "web_groups_write" | "groups_invite_email";

/**
 * Límites de un (tier × categoría). Exactamente uno de `daily` o `trial`:
 * - `daily`: cuota que se repone cada día UTC.
 * - `trial`: cupo de prueba EN TOTAL, sin reinicio. Con cuenta de Yala es de la CUENTA, el mismo en el iPhone y en la web
 *   (decisión de Jürgen del 2026-12-29); sin cuenta, de la instalación (keyId de App Attest), que al reinstalar da otro
 *   (aceptado el 2026-10-07). Quién decide el cubo: `ai/cuotaDeCuenta.ts`.
 */
export interface Limits {
  daily?: number;
  trial?: number;
  burstPerMin: number;
}

/**
 * Política de cuota por (tier × categoría). `null` = no permitido para ese tier → Pro requerido.
 * Editable sin release del cliente (cambia el Worker y se redespliega).
 *
 * - Pro: cuota completa (chat 75/día como el límite histórico del cliente + el resto generoso).
 * - Free: SOLO voz/imagen, como cupo de prueba de 5 notas y 5 fotos en total (la práctica de «Configura tu Yala»);
 *   chat/insights/suggestions → Pro requerido. Tasas: abiertas a cualquier device atestado.
 * - Una nota de voz cuenta UNA vez en `voice` aunque haga dos llamadas (transcribir + leer): ver `notePairing` en
 *   `ai/tasks.ts` y el crédito de `rate_limiter.ts`.
 * - `receipt` (repartir un recibo en un grupo, 2.3): cupo DIARIO propio para los dos planes, aparte de las fotos y notas
 *   de personal. Decisión de Jürgen del 2026-11-14: Grupos es el gancho, así que todo Free tiene 5 recibos al día (foto
 *   o voz, un contador), use o no personal; Pro, 50. Ninguno gasta la prueba de «Configura tu Yala».
 * - `statement` (leer las páginas de un estado de cuenta sin Pro, YAL-860): cupo DIARIO propio, para que un PDF de cuatro
 *   páginas no se coma la prueba de cinco fotos. Cuántas conciliaciones caben lo dice la gratis del mes, no esto; con Pro las
 *   páginas siguen contando en `vision`.
 * - `inbox` (capa de IA liviana de la Bandeja, 2.3.1): ordena lo que llega por Apple Pay, el aviso o el correo del banco
 *   (nombre limpio, categoría, cuenta y con qué planificado se junta). Gratis para todos (criterio de precios del
 *   29-nov-2026): cupo DIARIO en los dos planes, holgado para un día normal de cargos. Ninguno gasta la prueba de
 *   «Configura tu Yala».
 * - `web_groups_write` (Yala web, lote 3): lo que una CUENTA escribe en Grupos desde la web (gasto, pago,
 *   invitación), con su propio cubo `webw:<sub>`, aparte del de la app. Se aplica también en `observe`
 *   (`src/web/groupsWriter.ts`): la web no tiene App Attest y el límite es parte de lo que lo sustituye.
 * - `groups_invite_email` (YAL-40): invitaciones a un grupo que Yala manda por correo, 20 al día por CUENTA y una por
 *   destinatario. Se aplica también en `observe` (`src/groups/invitarPorCorreo/ruta.ts`): evita que se use para spam.
 */
const TABLE: Record<Tier, Partial<Record<Category, Limits>>> = {
  pro: {
    chat: { daily: 75, burstPerMin: 20 },
    vision: { daily: 50, burstPerMin: 15 },
    voice: { daily: 100, burstPerMin: 20 },
    insights: { daily: 60, burstPerMin: 15 },
    suggestions: { daily: 300, burstPerMin: 30 },
    receipt: { daily: 50, burstPerMin: 15 },
    inbox: { daily: 200, burstPerMin: 30 },
    rates: { daily: 2000, burstPerMin: 60 },
    sync: { daily: 20000, burstPerMin: 240 },
    web_groups_write: { daily: 300, burstPerMin: 20 },
    groups_invite_email: { daily: 20, burstPerMin: 60 },
  },
  free: {
    vision: { trial: 5, burstPerMin: 5 },
    voice: { trial: 5, burstPerMin: 5 },
    receipt: { daily: 5, burstPerMin: 5 },
    statement: { daily: 40, burstPerMin: 20 },
    inbox: { daily: 40, burstPerMin: 20 },
    rates: { daily: 2000, burstPerMin: 60 },
    // Modo Nube es GRATIS (decisión 4, §j.1) → sync abierto a cualquier device atestado, incl. free.
    // Generoso: un catch-up masivo tras offline drena por lotes; el burst acota el flood.
    sync: { daily: 20000, burstPerMin: 240 },
    web_groups_write: { daily: 300, burstPerMin: 20 },
    groups_invite_email: { daily: 20, burstPerMin: 60 },
  },
};

export function limitsFor(tier: Tier, category: Category): Limits | null {
  return TABLE[tier][category] ?? null;
}
