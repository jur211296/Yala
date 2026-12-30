-- web9_17_paridad_prestamos_rollback (2026-12-30) — marcha atrás de web9_17_paridad_prestamos.sql.
--
-- Borra sus funciones. No toca ninguna fila: los préstamos hechos en la web son como los del iPhone. La web sigue en pie: se leen y
-- se eliminan, y guardar o terminar contesta `escritura_apagada`. Idempotente.

drop function if exists public.web_save_loan(uuid, jsonb, timestamptz, uuid, jsonb, text);
drop function if exists public.web_finish_loan(uuid, timestamptz, uuid, jsonb, jsonb, jsonb, text);
drop function if exists public.web_loan_check_units(jsonb, text[]);
drop function if exists public.web_loan_row(uuid, timestamptz);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'
              and (p.proname like 'web\_loan\_%' or p.proname in ('web_save_loan', 'web_finish_loan'))) then
    raise exception 'web9_17_rollback verify: queda algo de web9_17';
  end if;
  raise notice 'web9_17_rollback OK';
end $verify$;
