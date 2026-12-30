-- web9_19_paridad_flujo_rollback (2026-12-30) — marcha atrás de web9_19_paridad_flujo.sql.
--
-- Borra sus funciones y saca las tablas del plan de `web_personal_entities()`; `cashflow_lines` se queda si web9_08 la usa. No toca
-- ninguna fila: un plan hecho en la web es como uno del iPhone. La web sigue en pie: el flujo de caja se lee y guardar contesta
-- `escritura_apagada`. Idempotente.

drop function if exists public.web_reset_cashflow(uuid, text);
drop function if exists public.web_write_cashflow(uuid, jsonb, jsonb, jsonb, text);
drop function if exists public.web_cashflow_excluded(text, text);
drop function if exists public.web_cashflow_month(uuid, uuid, jsonb, text);
drop function if exists public.web_cashflow_line(uuid, uuid, jsonb, text);
drop function if exists public.web_cashflow_plan(uuid);
drop function if exists public.web_cashflow_items(jsonb, integer);
drop function if exists public.web_cashflow_units(text, jsonb, text[]);

do $$
declare
  v_list text[];
begin
  if to_regprocedure('public.web_personal_entities()') is null then
    return;
  end if;
  v_list := array_remove(array_remove(public.web_personal_entities(), 'cashflow_plans'), 'cashflow_overrides');
  if not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = 'web_remove_category') then
    v_list := array_remove(v_list, 'cashflow_lines');
  end if;
  execute format(
    'create or replace function public.web_personal_entities() returns text[] language sql immutable '
    'set search_path = public as $body$ select %L::text[] $body$', v_list);
  revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;
end $$;

do $verify$
begin
  if exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
              and (p.proname like 'web\_cashflow\_%' or p.proname in ('web_write_cashflow', 'web_reset_cashflow'))) then
    raise exception 'web9_19_rollback verify: queda algo de web9_19';
  end if;
  raise notice 'web9_19_rollback OK';
end $verify$;
