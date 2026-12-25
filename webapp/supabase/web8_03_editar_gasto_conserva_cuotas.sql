-- web8_03_editar_gasto_conserva_cuotas (2026-12-24, YAL-748 — staging primero)
--
-- QUÉ GANA LA PERSONA. Si alguien edita un gasto de grupo en Yala web mientras otra persona lo edita en su iPhone sin
-- conexión, el gasto ya no termina con dos partes por persona. Editar desde la web borraba las partes y creaba otras con id
-- nuevo; el iPhone, al subir después, revivía las suyas y quedaban los dos juegos.
--
-- QUÉ HACE. Vuelve a crear `web_update_group_expense` (web7_02) con un solo cambio: acepta como id de una cuota el que esa
-- persona ya tiene en ESE gasto —viva, o borrada y que vuelve a entrar— y no la borra. Cualquier otro id usado se sigue
-- rechazando, y una cuota con id nuevo entra como antes: el gateway anterior sigue funcionando con esta función.
--
-- ORDEN. Primero esta función (staging, después producción) y luego el gateway. Al revés tampoco se rompe: el gateway nuevo,
-- si la base le rechaza el id, reintenta con cuotas nuevas como hasta hoy.
--
-- La aplica Dan. Guarda: exige web7_02. Idempotente. Marcha atrás: web8_03_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)') is null
     or to_regprocedure('public.web_group_apply_or_conflict(text,text,uuid,text,jsonb,jsonb,text,text)') is null then
    raise exception 'web8_03: falta web7_02. No se toca.';
  end if;
end $$;

create or replace function public.web_update_group_expense(
  p_group_id text,
  p_expense_id uuid,
  p_fields jsonb,
  p_field_hlcs jsonb,
  p_shares jsonb,
  p_key text,
  p_row_hlc text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  c_units constant text[] := array['gmoney', 'expense_description', 'date', 'paid_by_member_key', 'split_type',
                                   'last_edited_by_member_key', 'edited_at'];
  v_amount numeric;
  v_sum numeric := 0;
  v_share jsonb;
  v_sid uuid;
  v_gshare jsonb;
  v_seen text[] := array[]::text[];
  v_ids uuid[] := array[]::uuid[];
  v_old uuid;
  v_dropped integer := 0;
begin
  perform public.web_group_write_guard(p_group_id);
  if p_expense_id is null or jsonb_typeof(p_fields) is distinct from 'object' or jsonb_typeof(p_field_hlcs) is distinct from 'object'
     or jsonb_typeof(p_shares) is distinct from 'array' or jsonb_array_length(p_shares) < 1 or jsonb_array_length(p_shares) > 50
     or not (p_field_hlcs ? 'gmoney') or not (p_field_hlcs ? 'last_edited_by_member_key')
     or exists (select 1 from jsonb_object_keys(p_field_hlcs) k where not (k = any (c_units)))
     or exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (c_units)) or not (p_field_hlcs ? k)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('split_expenses|' || p_expense_id::text, 0));
  if not exists (select 1 from public.split_expenses e
                 where e.group_id = p_group_id and e.sync_id = p_expense_id and e.deleted = false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.split_expenses e
             where e.group_id = p_group_id and e.sync_id = p_expense_id and coalesce(e.is_opening_balance, false)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  v_amount := (p_fields -> 'gmoney' ->> 'amount')::numeric;
  if v_amount is null or v_amount <= 0
     or coalesce(p_fields -> 'gmoney' ->> 'currency_code', '') !~ '^[A-Z]{3}$'
     or (p_field_hlcs ? 'paid_by_member_key'
         and not public.web_group_active_member(p_group_id, p_fields -> 'paid_by_member_key' ->> 'paid_by_member_key'))
     or (p_field_hlcs ? 'split_type'
         and coalesce(p_fields -> 'split_type' ->> 'split_type', '') not in ('equal', 'exact'))
     or (p_field_hlcs ? 'expense_description'
         and (jsonb_typeof(p_fields -> 'expense_description' -> 'expense_description') is distinct from 'string'
              or length(btrim(p_fields -> 'expense_description' ->> 'expense_description')) not between 1 and 120))
     or not public.web_group_caller_ref(p_group_id, p_fields -> 'last_edited_by_member_key' ->> 'last_edited_by_member_key') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  for v_share in select value from jsonb_array_elements(p_shares) loop
    v_sid := (v_share ->> 'sync_id')::uuid;
    v_gshare := v_share -> 'fields' -> 'gshare';
    if v_sid is null or v_gshare is null
       or (v_gshare ->> 'expense_id')::uuid is distinct from p_expense_id
       or (v_gshare ->> 'member_key') = any (v_seen)
       or not public.web_group_active_member(p_group_id, v_gshare ->> 'member_key')
       or (v_gshare ->> 'amount')::numeric < 0
       or v_sid = any (v_ids)
       -- Un id ya usado solo vale si es la cuota de esa misma persona en este gasto (viva, o borrada y que vuelve).
       or exists (select 1 from public.split_shares s
                  where s.sync_id = v_sid
                    and not (s.group_id = p_group_id and s.expense_id = p_expense_id
                             and upper(s.member_key) = upper(v_gshare ->> 'member_key'))) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_seen := array_append(v_seen, v_gshare ->> 'member_key');
    v_ids := array_append(v_ids, v_sid);
    v_sum := v_sum + (v_gshare ->> 'amount')::numeric;
  end loop;
  if abs(v_sum - v_amount) > 0.005 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Las cuotas de quien sale se borran primero; después, el gasto y las de quien está, en su misma fila si ya la tenían.
  for v_old in select s.sync_id from public.split_shares s
               where s.group_id = p_group_id and s.expense_id = p_expense_id and s.deleted = false
                 and not (s.sync_id = any (v_ids)) loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, v_old, 'tombstone', null, null, p_key, p_row_hlc);
    v_dropped := v_dropped + 1;
  end loop;
  perform public.web_group_apply_or_conflict('split_expenses', p_group_id, p_expense_id, 'upsert', p_fields, p_field_hlcs, p_key, p_row_hlc);
  for v_share in select value from jsonb_array_elements(p_shares) loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, (v_share ->> 'sync_id')::uuid, 'upsert',
                                               v_share -> 'fields', v_share -> 'field_hlcs', p_key, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'shares', jsonb_array_length(p_shares), 'dropped', v_dropped);
end;
$$;

-- `create or replace` conserva los permisos; se repiten para que el fichero diga quién puede llamarla.
revoke execute on function public.web_update_group_expense(text, uuid, jsonb, jsonb, jsonb, text, text)
  from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_update_group_expense(text, uuid, jsonb, jsonb, jsonb, text, text) to yala_web;

do $$
declare
  c_f constant text := 'public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)';
begin
  if not has_function_privilege('yala_web', c_f, 'execute') or has_function_privilege('anon', c_f, 'execute')
     or has_function_privilege('authenticated', c_f, 'execute') or has_function_privilege('yala_mcp_reader', c_f, 'execute') then
    raise exception 'web8_03: los permisos de web_update_group_expense no son los esperados.';
  end if;
  raise notice 'web8_03 OK';
end $$;
