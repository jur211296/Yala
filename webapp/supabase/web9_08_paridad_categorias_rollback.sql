-- web9_08_paridad_categorias_rollback (2026-12-29) — marcha atrás de web9_08_paridad_categorias.sql.
--
-- Borra las cinco funciones de web9_08 y su maquinaria, y deja `web_upsert_category`, `web_upsert_subcategory` y
-- `web_upsert_tag` como en web6_01 (copiadas tal cual; `webapp/test/paridad2-categorias/` comprueba que no diverjan). Saca
-- `cashflow_lines` de `web_personal_entities()`, y `merchant_memory` salvo que la use web9_03 (`web_learn_merchants`), y conserva
-- el resto de la lista. No toca ninguna fila: lo
-- que ya se eliminó o se movió desde la web queda como si lo hubiera hecho un iPhone. La web sigue en pie: deja de salir
-- «Eliminar» en categorías y etiquetas. Idempotente.

drop function if exists public.web_category_contents(text, uuid);
drop function if exists public.web_remove_category(text, uuid, text, uuid, text, text);
drop function if exists public.web_create_category(uuid, jsonb, uuid, jsonb, text);
drop function if exists public.web_tag_contents(uuid);
drop function if exists public.web_remove_tag(uuid, text);

create or replace function public.web_upsert_category(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('categories', p_sync_id);
  if public.web_personal_touches(p_fields, array['is_system', 'is_default_seed']) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if (v_existing is null or public.web_personal_touches(p_fields, array['name']))
     and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 80) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('categories', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

create or replace function public.web_upsert_subcategory(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
  v_cat jsonb := public.web_personal_field(p_fields, 'category_ref');
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('subcategories', p_sync_id);
  if public.web_personal_touches(p_fields, array['is_system', 'is_default_seed']) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 80))
     or (v_existing is null and not public.web_personal_has_value(p_fields, 'category_ref'))
     or (v_cat is not null and (jsonb_typeof(v_cat) = 'null' or not public.web_personal_ref_ok('categories', v_cat))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('subcategories', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

create or replace function public.web_upsert_tag(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('tags', p_sync_id);
  if (v_existing is null or public.web_personal_touches(p_fields, array['name']))
     and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 60) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('tags', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

drop function if exists public.web_category_inventory(uuid, text, uuid, boolean);
drop function if exists public.web_category_protected_sub(uuid, uuid);
drop function if exists public.web_category_system_sub(text, boolean, boolean);
drop function if exists public.web_category_letters(text);
drop function if exists public.web_category_apply(text, uuid, text, jsonb, text);
drop function if exists public.web_category_row(text, uuid);
drop function if exists public.web_category_list(jsonb, uuid[], uuid);
drop function if exists public.web_category_budget(jsonb, jsonb, jsonb);
drop function if exists public.web_tag_inventory(uuid, uuid);

do $$
declare
  v_list text[] := array_remove(public.web_personal_entities(), 'cashflow_lines');
begin
  if not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                  where n.nspname = 'public' and p.proname = 'web_learn_merchants') then
    v_list := array_remove(v_list, 'merchant_memory');
  end if;
  execute format(
    'create or replace function public.web_personal_entities() returns text[] language sql immutable '
    'set search_path = public as $body$ select %L::text[] $body$', v_list);
end $$;

revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;

do $verify$
declare
  v_sig text;
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and (p.proname like 'web\_category\_%' or p.proname like 'web\_tag\_%'
                or p.proname in ('web_remove_category', 'web_create_category', 'web_remove_tag'))) then
    raise exception 'web9_08_rollback verify: queda algo de web9_08';
  end if;
  if 'cashflow_lines' = any (public.web_personal_entities()) or not ('tx_items' = any (public.web_personal_entities())) then
    raise exception 'web9_08_rollback verify: web_personal_entities() no quedó como estaba';
  end if;
  foreach v_sig in array array['public.web_upsert_category(uuid,jsonb,text)', 'public.web_upsert_subcategory(uuid,jsonb,text)', 'public.web_upsert_tag(uuid,jsonb,text)'] loop
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') or has_function_privilege('authenticated', v_sig, 'EXECUTE') then
      raise exception 'web9_08_rollback verify: los permisos de % no son los de web6_01', v_sig;
    end if;
  end loop;
  raise notice 'web9_08_rollback OK';
end $verify$;
