-- Marcha atrás de web9_05_grupos_lectura_web: deja los permisos como estaban el 2026-12-29, es decir, quita a
-- `yala_mcp_reader` el EXECUTE de las tres funciones que lo habían perdido. Las de miembros y repartos no se tocan: ya lo
-- tenían de web3_01. **Con esto Grupos vuelve a no cargar en la web** (503). No toca datos, ni políticas, ni el iPhone.
-- Idempotente.

begin;

set local lock_timeout = '5s';

revoke execute on function
  public.groups_pull_rows_split_groups(text, bigint, int, text),
  public.groups_pull_rows_split_expenses(text, bigint, int, text),
  public.groups_pull_rows_split_settlements(text, bigint, int, text)
  from yala_mcp_reader;

do $$
declare
  t text;
begin
  foreach t in array array['split_groups', 'split_expenses', 'split_settlements'] loop
    if has_function_privilege('yala_mcp_reader', 'public.groups_pull_rows_' || t || '(text, bigint, int, text)', 'EXECUTE') then
      raise exception 'web9_05_rollback: yala_mcp_reader sigue ejecutando groups_pull_rows_%', t;
    end if;
    if not has_function_privilege('authenticated', 'public.groups_pull_rows_' || t || '(text, bigint, int, text)', 'EXECUTE') then
      raise exception 'web9_05_rollback: authenticated se quedó sin groups_pull_rows_%', t;
    end if;
  end loop;
  raise notice 'web9_05_rollback OK';
end;
$$;

commit;
