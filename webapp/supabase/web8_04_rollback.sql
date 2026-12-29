-- Marcha atrás de web8_04_flujo_lectura: quita la política y el SELECT de `yala_mcp_reader` sobre `cashflow_plans`,
-- `cashflow_lines` y `cashflow_overrides`. Deja los permisos como estaban (el rol no leía ninguna de las tres).
-- Idempotente; la tabla que no exista se salta. La pestaña vuelve a «Aquí todavía no puedes ver tu flujo de caja».
-- No toca datos ni las políticas de la app.

begin;

set local lock_timeout = '5s';

do $$
declare
  tabla text;
begin
  foreach tabla in array array['cashflow_plans', 'cashflow_lines', 'cashflow_overrides'] loop
    if to_regclass('public.' || tabla) is null then
      raise notice 'web8_04_rollback: no hay public.%; nada que quitar', tabla;
      continue;
    end if;
    execute format('drop policy if exists mcp_reader_select_own on public.%I', tabla);
    if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
      execute format('revoke select on public.%I from yala_mcp_reader', tabla);
      if has_table_privilege('yala_mcp_reader', 'public.' || tabla, 'SELECT') then
        raise exception 'web8_04_rollback: yala_mcp_reader sigue leyendo %', tabla;
      end if;
    end if;
  end loop;
  raise notice 'web8_04_rollback OK';
end;
$$;

commit;
