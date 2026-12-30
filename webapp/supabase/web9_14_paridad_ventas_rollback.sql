-- web9_14_paridad_ventas_rollback (2026-12-30) — marcha atrás de web9_14_paridad_ventas.sql.
--
-- Borra sus funciones. No toca ninguna fila: las ventas y los cobros hechos en la web son como los del iPhone. La web sigue en pie:
-- las ventas se leen y guardar, cobrar o borrar contesta `escritura_apagada`. Idempotente.

drop function if exists public.web_save_sale(uuid, jsonb, numeric, jsonb, text);
drop function if exists public.web_collect_sale(uuid, uuid, jsonb, jsonb, numeric, jsonb, text);
drop function if exists public.web_delete_sale(uuid, boolean, text);
drop function if exists public.web_sale_move_drafts(uuid, jsonb, text);
drop function if exists public.web_sale_check_units(jsonb, text[]);
drop function if exists public.web_sale_collected(uuid);
drop function if exists public.web_sale_row(uuid);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'
              and (p.proname like 'web\_sale\_%' or p.proname in ('web_save_sale', 'web_collect_sale', 'web_delete_sale'))) then
    raise exception 'web9_14_rollback verify: queda algo de web9_14';
  end if;
  raise notice 'web9_14_rollback OK';
end $verify$;
