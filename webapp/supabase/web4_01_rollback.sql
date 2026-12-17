-- Marcha atrás de web4_01_metas_lectura: quita la política y el SELECT de `yala_mcp_reader` sobre `savings_goals`.
-- Deja los permisos como estaban antes de web4_01 (metas_2_4 no le daba lectura a este rol). Idempotente; si la tabla
-- no existe, no hace nada. Las metas vuelven a «aún no disponible» en la web.

begin;

set local lock_timeout = '5s';

do $$
begin
  if to_regclass('public.savings_goals') is null then
    raise notice 'web4_01_rollback: no hay public.savings_goals; nada que quitar';
    return;
  end if;
  execute 'drop policy if exists mcp_reader_select_own on public.savings_goals';
  if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    execute 'revoke select on public.savings_goals from yala_mcp_reader';
    if has_table_privilege('yala_mcp_reader', 'public.savings_goals', 'SELECT') then
      raise exception 'web4_01_rollback: yala_mcp_reader sigue leyendo savings_goals';
    end if;
  end if;
  raise notice 'web4_01_rollback OK';
end;
$$;

commit;
