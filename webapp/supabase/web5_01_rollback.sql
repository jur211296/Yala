-- Marcha atrás de web5_01_bandeja_columnas: quita la vista de unidos, el permiso del lector sobre su función, la función
-- y el SELECT de las trece columnas.
-- Deja los permisos de `inbox_drafts` como los dejó web1_01. Idempotente. La Bandeja de la web vuelve a leer las
-- columnas de siempre (lo hace sola al recibir 42501) y sale como antes del lote 14.

begin;

set local lock_timeout = '5s';

drop view if exists public.inbox_draft_joins;

do $$
begin
  if to_regprocedure('public.yala_web_fuentes_unidas(text)') is not null
     and exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    revoke execute on function public.yala_web_fuentes_unidas(text) from yala_mcp_reader;
  end if;
end;
$$;

drop function if exists public.yala_web_fuentes_unidas(text);

do $$
begin
  if to_regclass('public.inbox_drafts') is null or not exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise notice 'web5_01_rollback: no hay inbox_drafts o yala_mcp_reader; nada más que quitar';
    return;
  end if;
  execute 'revoke select (account_ref, subcategory_ref, tag_refs, confidence_amount, confidence_date, '
    || 'confidence_merchant, confidence_subcategory, cached_subcategory_icon, cached_category_color_hex, '
    || 'origin_reason_key, origin_actor_name, origin_group_name, split_group_zone_id) '
    || 'on public.inbox_drafts from yala_mcp_reader';
  if has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'origin_actor_name', 'SELECT') then
    raise exception 'web5_01_rollback: yala_mcp_reader sigue leyendo las columnas de web5_01';
  end if;
  if not has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'evidence', 'SELECT') then
    raise exception 'web5_01_rollback: se llevó por delante una columna de web1_01';
  end if;
  raise notice 'web5_01_rollback OK';
end;
$$;

commit;
