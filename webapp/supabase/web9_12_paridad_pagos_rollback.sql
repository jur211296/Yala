-- web9_12_paridad_pagos_rollback (2026-12-30) — marcha atrás de web9_12_paridad_pagos.sql.
--
-- Borra su función. No toca ninguna fila: los pendientes que creó son como los del iPhone. La web sigue en pie: los pendientes de un
-- pago vuelven a crearse al abrir el iPhone. Idempotente.

drop function if exists public.web_new_payment_draft(uuid, uuid, jsonb, text);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = 'web_new_payment_draft') then
    raise exception 'web9_12_rollback verify: queda algo de web9_12';
  end if;
  raise notice 'web9_12_rollback OK';
end $verify$;
