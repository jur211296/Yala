-- web9_09_paridad_registros_rollback (2026-12-29) — marcha atrás de web9_09_paridad_registros.sql.
--
-- Borra las funciones de web9_09. No toca ninguna fila: lo que ya se cambió o se borró desde la web queda como si lo hubiera
-- hecho un iPhone. La web sigue en pie: editar y borrar de uno en uno va por web6_01. Idempotente.

drop function if exists public.web_records_contents(uuid[]);
drop function if exists public.web_edit_records(jsonb, boolean, text);
drop function if exists public.web_delete_records(uuid[], text);

drop function if exists public.web_records_lock(uuid, uuid[]);
drop function if exists public.web_record_class(public.tx_items);
drop function if exists public.web_record_lines_kind(text);
drop function if exists public.web_record_pair_key(text);
drop function if exists public.web_record_columns();

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and (p.proname like 'web\_record\_%' or p.proname like 'web\_records\_%'
                or p.proname in ('web_edit_records', 'web_delete_records'))) then
    raise exception 'web9_09_rollback verify: queda algo de web9_09';
  end if;
  raise notice 'web9_09_rollback OK';
end $verify$;
