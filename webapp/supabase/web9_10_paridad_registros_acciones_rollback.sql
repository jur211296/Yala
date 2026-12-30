-- web9_10_paridad_registros_acciones_rollback (2026-12-29) — marcha atrás de web9_10_paridad_registros_acciones.sql.
--
-- Borra las funciones de web9_10. No toca ninguna fila: lo que ya se pasó a un grupo o se partió desde la web queda como si lo
-- hubiera hecho un iPhone. La web sigue en pie: esas dos acciones dicen que todavía no se puede. Va ANTES que la de web9_09,
-- que es de quien depende. Idempotente.

drop function if exists public.web_move_record_to_group(text, uuid, jsonb, jsonb, jsonb, text, text, uuid, uuid);
drop function if exists public.web_set_share_lines(uuid, jsonb, jsonb, text);
drop function if exists public.web_share_lines(uuid);
drop function if exists public.web_share_family(uuid, text);
drop function if exists public.web_share_line_of(text);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and (p.proname like 'web\_share\_%' or p.proname in ('web_move_record_to_group', 'web_set_share_lines'))) then
    raise exception 'web9_10_rollback verify: queda algo de web9_10';
  end if;
  raise notice 'web9_10_rollback OK';
end $verify$;
