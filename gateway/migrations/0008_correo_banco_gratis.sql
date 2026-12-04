-- 0008_correo_banco_gratis — el correo del banco es gratis y sin cupo para todos (decisión de Jürgen, 2026-11-29).
--
-- Hasta aquí, sin Pro por CUENTA se leían 5 correos (`trial_used`) y el resto se contaba en `skipped_quota` SIN leerse.
-- El «visto» (`mail_seen`) se marcaba ANTES de mirar el cupo, así que un correo que se quedó sin leer no se podía volver
-- a reenviar: salía como duplicado. El correo no se guarda nunca (0003), así que no hay copia que reprocesar; lo que
-- esta migración hace es soltar ese «visto» para que un reenvío se lea, una sola vez.
--
-- Cuáles son los que se quedaron sin leer, sin adivinar: en todas las versiones del flujo (`src/mail/email.ts`) cada fila
-- de `mail_seen` que sobrevive gastó EXACTAMENTE una de dos cosas, un uso del cupo o una suma a `skipped_quota` (el fallo
-- del proveedor devuelve el uso Y borra su visto; el código de Gmail no marca visto; con Pro no se gastaba ninguna). Y el
-- cupo se reserva en orden: los `skipped_quota` vistos más RECIENTES son los que no se leyeron. Se aplica solo donde la
-- cuenta cuadra entera (vistos = cupo usado + sin leer): si no cuadra, hubo lecturas con Pro mezcladas y borrar los
-- últimos podría soltar uno YA LEÍDO, cuyo reenvío duplicaría el movimiento. Ahí no se toca nada.
--
-- No borra columnas: las builds de 2.3 ya repartidas leen `trial_limit`/`trial_used`/`skipped_quota` de `/mail/address`
-- (el Worker los manda fijos, `LEGACY_COMPAT_QUOTA` en `src/mail/routes.ts`). Rollback: en el ticket
-- `tickets/done/2026-11-29-correo-banco-gratis-y-pro-no-reconocido.md`.

DELETE FROM mail_seen
 WHERE rowid IN (
   SELECT s.rowid
     FROM mail_seen s
     JOIN mail_addresses a ON a.user_id = s.user_id
    WHERE a.skipped_quota > 0
      AND (SELECT count(*) FROM mail_seen t WHERE t.user_id = a.user_id) = a.trial_used + a.skipped_quota
      AND (SELECT count(*) FROM mail_seen n
            WHERE n.user_id = s.user_id
              AND (n.seen_at > s.seen_at OR (n.seen_at = s.seen_at AND n.message_hash > s.message_hash))) < a.skipped_quota
 );

-- El contador de «sin leerse» ya no aplica: nada vuelve a quedarse sin leer por cupo.
UPDATE mail_addresses SET skipped_quota = 0 WHERE skipped_quota <> 0;
