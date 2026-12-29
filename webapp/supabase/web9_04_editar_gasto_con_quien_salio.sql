-- web9_04_editar_gasto_con_quien_salio (2026-12-29, YAL-824 — staging primero)
--
-- QUÉ GANA LA PERSONA. Corregir desde Yala web un gasto en el que participó (o que pagó) alguien que ya salió del grupo, sin
-- quitarle su parte. Ejemplo: hotel de 90 entre Ana, Bruno y Carla; Carla sale; Ana corrige el nombre y siguen 30, 30 y 30.
-- Hasta aquí la base solo admitía miembros activos, así que la parte de Carla tenía que repartirse entre los demás.
--
-- QUÉ HACE. Vuelve a crear `web_update_group_expense` (web8_03) con un solo cambio: además de los miembros activos admite, como
-- participante o como quien pagó, a quien ya no está activo pero SIGUE en ese gasto: tiene una cuota viva o es su pagador
-- (`GroupExpenseService.updateExpense` de la app). Quien salió y no está en el gasto no puede entrar.
--
-- ORDEN. Primero esta función (staging, después producción) y luego el gateway. Al revés no se rompe nada: la base rechaza la
-- edición con quien ya salió, no cambia el gasto y la web enseña el error. Lo demás funciona igual.
--
-- La aplica Dan. Guarda: exige web8_03. Idempotente. Marcha atrás: web9_04_editar_gasto_con_quien_salio_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)') is null
     or to_regprocedure('public.web_member_ref(text,text)') is null
     or pg_get_functiondef('public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)'::regprocedure) not like '%v_ids uuid[]%' then
    raise exception 'web9_04: falta web8_03. No se toca.';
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
  v_former text[];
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

  -- Quien ya no está en el grupo pero sigue en ESTE gasto: tiene una cuota viva o lo pagó. Se lee de la base, no de lo que
  -- manda quien llama, y tiene que seguir siendo una fila del grupo.
  select coalesce(array_agg(public.web_member_ref(m.group_id, m.member_key)), array[]::text[]) into v_former
    from public.group_members m
   where m.group_id = p_group_id and m.deleted = false and m.status <> 'active'
     and (exists (select 1 from public.split_shares s
                   where s.group_id = p_group_id and s.expense_id = p_expense_id and s.deleted = false
                     and upper(s.member_key) in (upper(public.web_member_ref(m.group_id, m.member_key)), upper(m.member_key)))
          or exists (select 1 from public.split_expenses e
                      where e.group_id = p_group_id and e.sync_id = p_expense_id
                        and upper(e.paid_by_member_key) in (upper(public.web_member_ref(m.group_id, m.member_key)), upper(m.member_key))));

  v_amount := (p_fields -> 'gmoney' ->> 'amount')::numeric;
  if v_amount is null or v_amount <= 0
     or coalesce(p_fields -> 'gmoney' ->> 'currency_code', '') !~ '^[A-Z]{3}$'
     or (p_field_hlcs ? 'paid_by_member_key'
         and not public.web_group_active_member(p_group_id, p_fields -> 'paid_by_member_key' ->> 'paid_by_member_key')
         and not coalesce((p_fields -> 'paid_by_member_key' ->> 'paid_by_member_key') = any (v_former), false))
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
       or (not public.web_group_active_member(p_group_id, v_gshare ->> 'member_key')
           and not coalesce((v_gshare ->> 'member_key') = any (v_former), false))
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
    raise exception 'web9_04: los permisos de web_update_group_expense no son los esperados.';
  end if;
  raise notice 'web9_04 OK';
end $$;
