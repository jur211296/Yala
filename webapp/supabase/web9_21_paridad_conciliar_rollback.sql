-- web9_21_paridad_conciliar_rollback (2026-12-30) — marcha atrás de web9_21_paridad_conciliar.sql.
--
-- Borra sus dos funciones. No toca ninguna fila: los pendientes que creó son como los del iPhone. La web sigue en pie: deja de salir
-- «A la Bandeja» al conciliar. Idempotente.

drop function if exists public.web_statement_draft_ready();
drop function if exists public.web_new_statement_draft(uuid, jsonb, text);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname in ('web_statement_draft_ready', 'web_new_statement_draft')) then
    raise exception 'web9_21_rollback verify: queda algo de web9_21';
  end if;
  raise notice 'web9_21_rollback OK';
end $verify$;
