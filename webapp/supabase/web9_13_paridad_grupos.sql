-- web9_13_paridad_grupos (2026-12-30) — YAL-853: repartir gastos de grupo como en el iPhone, confirmar un pago y dejar en tu
-- cuenta lo que apuntas en un grupo, desde Yala web.
--
-- QUÉ GANA LA PERSONA. En la web reparte por porcentaje o por partes, corrige la categoría de un gasto del grupo, confirma el pago
-- que otro apuntó («Sí, lo recibí») y, al apuntar lo que pagó, elige la cuenta y el registro sale en ese momento.
--
-- QUÉ HACE.
--   · `web_update_group_expense` (web9_04): la misma, con dos cambios. Admite los cuatro repartos de la app (`equal`, `exact`,
--     `percentage`, `shares`) y la categoría (`subcategory_name`).
--   · `web_confirm_group_settlement`: `is_confirmed` a verdadero. Solo quien recibe el pago.
--   · `web_group_expense_account`: el gasto que pagaste, en tu cuenta, con su préstamo en «Grupos» (`bridgeExpense`). Los mismos
--     pasos que `web_draft_to_group` de web9_11, sin un pendiente de por medio.
--   · `web_group_settlement_account`: el pago que hiciste, en tu cuenta, SIN `split_settlement_id` y con su marca aprobada (D7 del
--     iPhone), como `web_draft_group_settle`.
-- Cada operación es una transacción: o queda todo o no queda nada.
--
-- LO CIFRADO. El importe y la descripción van cifrados y aquí no hay llave: los trae el Worker por el gateway. La base comprueba lo
-- que lee sin ella: miembro activo, gasto o pago vivo, su moneda, quién pagó y quién recibe.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar el gateway y la web. Sin ella la web no se rompe: un
-- gasto se crea igual con cualquier reparto; al editarlo a porcentaje o partes se guarda como montos exactos; cambiar la categoría
-- y confirmar un pago dicen que no se pudo; y lo apuntado queda en el grupo, con el aviso de completarlo en la app.
-- Exige web9_04, web7_02 y web9_11. Idempotente. Marcha atrás: web9_13_paridad_grupos_rollback.sql, y va antes que la de web9_11.
-- No abre transacción propia.

do $$
begin
  if to_regprocedure('public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)') is null
     or pg_get_functiondef('public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)'::regprocedure) not like '%v_former%' then
    raise exception 'web9_13: falta web9_04 (editar un gasto con quien salió). No se toca.';
  end if;
  if to_regprocedure('public.web_group_apply_or_conflict(text,text,uuid,text,jsonb,jsonb,text,text)') is null
     or to_regprocedure('public.web_member_ref(text,text)') is null then
    raise exception 'web9_13: falta web7_02 (gestión de grupos). No se toca.';
  end if;
  if to_regprocedure('public.web_draft_group_real(text,text,uuid,jsonb,text)') is null
     or to_regprocedure('public.web_draft_group_loan(text,text,numeric,jsonb,text)') is null
     or to_regprocedure('public.web_draft_group_retire(uuid,text,boolean,text)') is null then
    raise exception 'web9_13: falta web9_11 (la Bandeja y los grupos). No se toca.';
  end if;
end $$;

-- ═══ 1 · Editar un gasto: los cuatro repartos y la categoría ═════════════════════════════════════════════════════════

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
                                   'last_edited_by_member_key', 'edited_at', 'subcategory_name'];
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
         and coalesce(p_fields -> 'split_type' ->> 'split_type', '') not in ('equal', 'exact', 'percentage', 'shares'))
     -- La categoría es de todo el grupo: un nombre, o null para dejar el gasto sin ella.
     or (p_field_hlcs ? 'subcategory_name'
         and (jsonb_typeof(p_fields -> 'subcategory_name' -> 'subcategory_name') not in ('string', 'null')
              or jsonb_typeof(p_fields -> 'subcategory_name' -> 'subcategory_name') is null
              or length(btrim(coalesce(p_fields -> 'subcategory_name' ->> 'subcategory_name', 'x'))) not between 1 and 120))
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

-- ═══ 2 · Lo común (sin EXECUTE para nadie) ═══════════════════════════════════════════════════════════════════════════

-- ¿Es quien llama este miembro del grupo? Las filas lo nombran con el id de la app o, en las viejas, con su `member_key`.
create or replace function public.web_group_is_caller(p_group_id text, p_key text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.group_members m
                 where m.group_id = p_group_id and m.deleted = false and m.status = 'active' and m.user_id = (select auth.uid())
                   and upper(p_key) in (upper(public.web_member_ref(m.group_id, m.member_key)), upper(m.member_key)))
$$;

-- ═══ 3 · Confirmar un pago ═══════════════════════════════════════════════════════════════════════════════════════════

-- «Sí, lo recibí» (`SettlementSaldar23Logic`): solo quien recibe. «No me llegó» borra el pago, por `web_delete_group_settlement`.
create or replace function public.web_confirm_group_settlement(p_group_id text, p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_to text;
  v_confirmed boolean;
begin
  perform public.web_group_write_guard(p_group_id);
  if p_sync_id is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('split_settlements|' || p_sync_id::text, 0));
  select s.to_member_key, coalesce(s.is_confirmed, false) into v_to, v_confirmed from public.split_settlements s
   where s.group_id = p_group_id and s.sync_id = p_sync_id and s.deleted = false;
  if v_to is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if not public.web_group_is_caller(p_group_id, v_to) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  if v_confirmed then
    return jsonb_build_object('op', 'upsert', 'noop', false, 'already', true);
  end if;
  perform public.web_group_apply_or_conflict('split_settlements', p_group_id, p_sync_id, 'upsert',
    '{"is_confirmed": {"is_confirmed": true}}'::jsonb, jsonb_build_object('is_confirmed', p_row_hlc), null, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false);
end;
$$;

-- ═══ 4 · Lo que apuntas en un grupo, en tu cuenta ════════════════════════════════════════════════════════════════════

-- El gasto que pagaste. Repetirlo, o que el iPhone ya lo haya registrado, no crea otro: `already`.
create or replace function public.web_group_expense_account(
  p_group_id text, p_expense_id uuid, p_tx_id uuid, p_fields jsonb, p_loan jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_payer text;
begin
  perform public.web_personal_write_guard();
  if p_expense_id is null or not public.is_group_writer(p_group_id) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended((select auth.uid())::text || lower(p_expense_id::text), 0));
  select e.paid_by_member_key into v_payer from public.split_expenses e
   where e.group_id = p_group_id and e.sync_id = p_expense_id and e.deleted = false;
  if v_payer is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if not public.web_group_is_caller(p_group_id, v_payer) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.web_draft_group_legs(p_expense_id::text) l where l.role = 'real') then
    return jsonb_build_object('op', 'upsert', 'noop', false, 'already', true);
  end if;
  perform public.web_draft_group_real(p_group_id, p_expense_id::text, p_tx_id, p_fields, p_row_hlc);
  perform public.web_draft_group_loan(p_group_id, p_expense_id::text,
    -(public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric, p_loan, p_row_hlc);
  -- Si el iPhone ya pasó por aquí, su «¿con qué cuenta?» sobra.
  perform public.web_draft_group_retire(null, p_expense_id::text, public.web_personal_has_value(p_fields, 'subcategory_ref'), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'tx_id', p_tx_id);
end;
$$;

-- El pago que hiciste. `p_cols`: cómo se ve la marca (nota, importe, fecha, categoría y cuenta). La marca aprobada le dice al iPhone
-- que ese pago ya está en una cuenta (`GroupSettlementDraftResolutionLogic`) y no vuelve a preguntar.
create or replace function public.web_group_settlement_account(
  p_group_id text, p_settlement_id uuid, p_tx_id uuid, p_fields jsonb, p_mark_id uuid, p_cols jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_from text;
  v_currency text;
  v_confirmed boolean;
  v_amount numeric;
  v_id uuid;
begin
  perform public.web_personal_write_guard();
  if p_settlement_id is null or not public.is_group_writer(p_group_id) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended((select auth.uid())::text || lower(p_settlement_id::text), 0));
  select s.from_member_key, upper(s.currency_code), coalesce(s.is_confirmed, false) into v_from, v_currency, v_confirmed
    from public.split_settlements s
   where s.group_id = p_group_id and s.sync_id = p_settlement_id and s.deleted = false;
  if v_from is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  -- Un pago sin confirmar todavía no ha movido nada, y la cuenta la elige quien paga (`SettlementFormAccountLogic`).
  if not v_confirmed or not public.web_group_is_caller(p_group_id, v_from) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.inbox_drafts d where d.user_id = (select auth.uid()) and d.deleted = false
              and d.status_raw = 'approved' and lower(d.split_settlement_id) = lower(p_settlement_id::text))
     or exists (select 1 from public.tx_items t join public.accounts a on a.user_id = t.user_id and a.sync_id = t.account_ref
                 where t.user_id = (select auth.uid()) and t.deleted = false and not coalesce(a.is_system_account, false)
                   and lower(t.split_settlement_id) = lower(p_settlement_id::text)) then
    return jsonb_build_object('op', 'upsert', 'noop', false, 'already', true);
  end if;
  if p_tx_id is null or p_mark_id is null or public.web_personal_row('tx_items', p_tx_id) is not null
     or public.web_personal_row('inbox_drafts', p_mark_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_inbox_check(p_cols, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref', 'cached_account_name',
    'cached_subcategory_name', 'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code']);
  perform public.web_personal_check_tx(p_fields, null);
  v_amount := (public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric;
  if v_amount is null or v_amount >= 0 or abs((p_cols ->> 'amount')::numeric - v_amount) > 0.005 is distinct from false
     or public.web_personal_touches(p_fields, array['split_total_amount', 'split_type', 'split_my_value', 'split_divisor'])
     or upper(public.web_personal_field(p_fields, 'currency_code') #>> '{}') is distinct from v_currency
     or (p_cols ->> 'account_ref')::uuid is distinct from (public.web_personal_field(p_fields, 'account_ref') #>> '{}')::uuid
     or not exists (select 1 from public.accounts a where a.user_id = (select auth.uid()) and a.sync_id = (p_cols ->> 'account_ref')::uuid
                     and not coalesce(a.is_system_account, false) and upper(a.currency_code) = v_currency) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_fields, p_row_hlc);
  perform public.web_inbox_write(p_mark_id, p_cols || jsonb_build_object('status_raw', 'approved', 'approved_transaction_ref', p_tx_id,
      'source_type_raw', 'groupSettlement', 'split_group_zone_id', p_group_id, 'split_settlement_id', upper(p_settlement_id::text),
      'confidence_amount', 1, 'confidence_date', 1, 'confidence_merchant', 1, 'confidence_subcategory', 1,
      'needs_user_input', '[]'::jsonb, 'created_at', public.web_personal_now()), p_row_hlc);
  -- Si el iPhone ya preguntó por la cuenta, su pendiente sobra.
  for v_id in select d.sync_id from public.inbox_drafts d
               where d.user_id = (select auth.uid()) and d.deleted = false and coalesce(d.status_raw, 'pending') = 'pending'
                 and lower(d.split_settlement_id) = lower(p_settlement_id::text) order by d.sync_id loop
    perform public.web_personal_apply('inbox_drafts', v_id, 'tombstone', '{}'::jsonb, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'tx_id', p_tx_id);
end;
$$;

-- ═══ 5 · Permisos y verificación ═════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_group_is_caller(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;

do $grants$
declare
  v_sig text;
  v_f regprocedure;
  v_role text;
begin
  foreach v_sig in array array[
    'web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)', 'web_confirm_group_settlement(text,uuid,text)',
    'web_group_expense_account(text,uuid,uuid,jsonb,jsonb,text)', 'web_group_settlement_account(text,uuid,uuid,jsonb,uuid,jsonb,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
    v_f := ('public.' || v_sig)::regprocedure;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_f, 'EXECUTE') then
        raise exception 'web9_13 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
    if not has_function_privilege('yala_web', v_f, 'EXECUTE')
       or not exists (select 1 from pg_proc p where p.oid = v_f and p.prosecdef and array_to_string(p.proconfig, '|') like '%search_path=public%') then
      raise exception 'web9_13 verify: % sin permiso para yala_web, sin SECURITY DEFINER o sin search_path', v_sig;
    end if;
  end loop;
  if has_function_privilege('yala_web', 'public.web_group_is_caller(text,text)', 'EXECUTE') then
    raise exception 'web9_13 verify: yala_web ejecuta el interno web_group_is_caller';
  end if;
  raise notice 'web9_13 OK · repartos, categoría, confirmar pagos y lo apuntado en tu cuenta';
end $grants$;
