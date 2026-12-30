-- Marcha atrás de web9_27: `web_update_group` vuelve a la de web7_02 y se quitan las funciones nuevas. No toca datos: los grupos
-- eliminados, los saldos iniciales y las solicitudes que se hicieran se quedan. Idempotente. No abre transacción propia.

create or replace function public.web_update_group(
  p_group_id text,
  p_fields jsonb,
  p_field_hlcs jsonb,
  p_key text,
  p_row_hlc text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  c_units constant text[] := array['name', 'icon_name', 'color_hex', 'currency_code', 'is_archived'];
  v_unit text;
  v_val jsonb;
begin
  perform public.web_group_caller_guard();
  if p_group_id is null or not public.is_group_admin(p_group_id)
     or not exists (select 1 from public.split_groups g where g.group_id = p_group_id and g.deleted = false) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_fields) is distinct from 'object' or jsonb_typeof(p_field_hlcs) is distinct from 'object'
     or not exists (select 1 from jsonb_object_keys(p_field_hlcs))
     or exists (select 1 from jsonb_object_keys(p_field_hlcs) k where not (k = any (c_units)))
     or exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (c_units)) or not (p_field_hlcs ? k)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  for v_unit in select jsonb_object_keys(p_field_hlcs) loop
    v_val := p_fields -> v_unit -> v_unit;
    if (v_unit = 'name' and (jsonb_typeof(v_val) is distinct from 'string'
                             or length(btrim(v_val #>> '{}')) not between 1 and 120))
       or (v_unit = 'currency_code' and coalesce(v_val #>> '{}', '') !~ '^[A-Z]{3}$')
       or (v_unit = 'icon_name' and coalesce(v_val #>> '{}', '') !~ '^[a-z0-9.]{1,60}$')
       or (v_unit = 'color_hex' and coalesce(v_val #>> '{}', '') !~ '^#[0-9A-Fa-f]{6}$')
       or (v_unit = 'is_archived' and jsonb_typeof(v_val) is distinct from 'boolean') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || p_group_id, 0));
  -- Archivado, solo se desarchiva (como `GroupSettingsView`, que con el grupo archivado no deja editar nada más).
  if exists (select 1 from public.split_groups g where g.group_id = p_group_id and coalesce(g.is_archived, false))
     and exists (select 1 from jsonb_object_keys(p_field_hlcs) k where k <> 'is_archived') then
    raise exception 'yala_group_archived' using errcode = 'P0001';
  end if;
  return public.web_group_apply_or_conflict('split_groups', p_group_id, null, 'upsert', p_fields, p_field_hlcs, p_key, p_row_hlc);
end;
$$;

drop function if exists public.web_delete_group(text, text, text);
drop function if exists public.web_group_has_debts(text, text);
drop function if exists public.web_transfer_group_and_leave(text, text);
drop function if exists public.web_set_group_member_role(text, text, text);
drop function if exists public.web_save_opening_balance(text, uuid, boolean, jsonb, jsonb, jsonb, uuid[], text, text);
drop function if exists public.web_delete_opening_balance(text, uuid, text);
drop function if exists public.web_group_paid_between(text, text[]);
drop function if exists public.web_join_group(text, text, integer, text);
drop function if exists public.web_my_group_requests(text);

revoke execute on function public.web_update_group(text, jsonb, jsonb, text, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_update_group(text, jsonb, jsonb, text, text) to yala_web;
