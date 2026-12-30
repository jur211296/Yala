-- web9_10_paridad_registros_acciones (2026-12-29, YAL-850 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web, como en el iPhone: pasa un gasto suyo a un grupo sin apuntarlo dos veces, y parte su parte
-- de un gasto de grupo en varias categorías o recargas a sus cuentas.
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`:
--   · `web_move_record_to_group(…)`: en UNA transacción crea el gasto del grupo (con `web_add_group_expense`, sus reglas) y
--     enlaza el registro, que pasa a ser su pata real, como `GroupExpenseService.convertPersonalTransaction` de la app. El
--     registro conserva su cuenta, su nota, sus etiquetas y su categoría. Si ya existen la cuenta «Grupos» de esa moneda y la
--     subcategoría del préstamo, añade también lo que te deben; si no, lo añade el iPhone al sincronizar. Reenviarla es `noop`.
--   · `web_share_lines(p_id)`: las patas de un gasto de grupo y las entradas de sus recargas, para partir tu parte. Solo lee.
--   · `web_set_share_lines(…)`: guarda la receta en la pata que el puente conserva y deja sus patas como las escribiría él
--     (`GroupTransactionBridge+SplitLines`), todo o nada. Si una fila cambió desde que se leyó (`seq`), `yala_conflict`.
--
-- LO QUE NO SE PUEDE (`yala_not_allowed` o `yala_bad_request`):
--   · Pasar a un grupo algo que no sea un gasto propio, en una cuenta tuya no archivada y en su moneda: ni ingresos, ni
--     transferencias, ni ajustes, ni «Mi parte», ni lo que ya es de un grupo (`PersonalToGroupConversionLogic`). El gasto sale
--     por el mismo monto, moneda y fecha del registro, y pagado por ti.
--   · Al partir: cambiar lo que suman las patas del gasto (tu parte), tocar el importe o la cuenta de lo que pagaste, escribir una
--     fila que no sea de ese gasto o dejar una recarga sin su entrada por el mismo importe.
--
-- `yala_web` recibe EXECUTE de esas tres y nada más. Ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web9_09: primero staging, después producción, antes de desplegar el gateway y la web.
-- Idempotente. Sin ella la web sigue en pie: «Compartido» dice que todavía no se puede y «Partir tu parte» no sale. Marcha atrás:
-- web9_10_paridad_registros_acciones_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null then
    raise exception 'web9_10: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_record_class(public.tx_items)') is null
     or to_regprocedure('public.web_record_lines_kind(text)') is null
     or to_regprocedure('public.web_record_pair_key(text)') is null then
    raise exception 'web9_10: falta web9_09 (web_record_*). No se toca.';
  end if;
  if to_regprocedure('public.web_add_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)') is null
     or to_regprocedure('public.web_member_ref(text,text)') is null then
    raise exception 'web9_10: falta web3_02 (escritura de Grupos). No se toca.';
  end if;
  if to_regclass('public.group_bridge_prefs') is null or to_regclass('public.user_preferences') is null then
    raise exception 'web9_10: faltan group_bridge_prefs o user_preferences. No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (sin EXECUTE para nadie) ══════════════════════════════════════════════════════════════════════════

-- El id de línea de una marca `{"of":"<id>","v":1}` (en mayúsculas), o null.
create or replace function public.web_share_line_of(p_raw text)
returns text
language plpgsql
immutable
set search_path = public
as $$
declare
  v jsonb;
begin
  if public.web_record_lines_kind(p_raw) is distinct from 'leg' then
    return null;
  end if;
  v := p_raw::jsonb;
  -- Con `k` es lo cobrado de una venta, que lleva otra pasada del puente.
  return case when v ? 'k' then null else upper(btrim(v ->> 'of')) end;
end;
$$;

-- Las patas del gasto y las entradas de sus recargas: estas no llevan el gasto (decisión D4 del puente), se encuentran por la
-- marca o la pareja de su línea.
create or replace function public.web_share_family(p_uid uuid, p_expense text)
returns uuid[]
language sql
stable
security definer
set search_path = public
as $$
  with legs as (
    select t.* from public.tx_items t where t.user_id = p_uid and not t.deleted and t.split_expense_id = p_expense
  ), lines as (
    select public.web_share_line_of(l.split_lines_raw) as id from legs l
    union select public.web_record_pair_key(l.transfer_pair_id) from legs l
    union select upper(x ->> 'i') from legs l, jsonb_array_elements(l.split_lines_raw::jsonb -> 'l') x
           where public.web_record_lines_kind(l.split_lines_raw) = 'recipe'
  )
  select coalesce(array_agg(s.sync_id order by s.sync_id), '{}') from (
    select l.sync_id from legs l
    union
    select t.sync_id from public.tx_items t
     where t.user_id = p_uid and not t.deleted and t.split_expense_id is null and t.split_settlement_id is null
       and t.split_lines_raw is not null and public.web_share_line_of(t.split_lines_raw) is not null
       and (public.web_share_line_of(t.split_lines_raw) in (select id from lines where id is not null)
            or public.web_record_pair_key(t.transfer_pair_id) in (select id from lines where id is not null))
  ) s
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

create or replace function public.web_move_record_to_group(
  p_group_id text,
  p_expense_id uuid,
  p_fields jsonb,
  p_field_hlcs jsonb,
  p_shares jsonb,
  p_key text,
  p_row_hlc text,
  p_record_id uuid,
  p_loan_id uuid
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_expense text := upper(p_expense_id::text);
  v_tx public.tx_items;
  v_acc public.accounts;
  v_income boolean;
  v_me text;
  v_mine numeric;
  v_lent numeric;
  v_type text;
  v_sys uuid;
  v_sub uuid;
  v_cat uuid;
  v_loan boolean := false;
  v_split jsonb;
  v_r jsonb;
begin
  if p_record_id is null or p_expense_id is null or p_loan_id is null or p_loan_id = p_record_id then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  select * into v_tx from public.tx_items t where t.user_id = v_uid and t.sync_id = p_record_id and not t.deleted for update;
  if not found then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  -- El mismo envío otra vez: ya está hecho.
  if v_tx.split_expense_id = v_expense then
    return jsonb_build_object('op', 'upsert', 'noop', true, 'reason', 'exists');
  end if;

  -- ¿Se puede? `PersonalToGroupConversionLogic.verdict`.
  select * into v_acc from public.accounts a where a.user_id = v_uid and a.sync_id = v_tx.account_ref and not a.deleted;
  if public.web_record_class(v_tx) <> 'own' or v_tx.balance_adjustment_type is not null or v_tx.transfer_pair_id is not null
     or coalesce(v_tx.amount, 0) >= 0 or v_acc.sync_id is null
     or coalesce(v_acc.is_system_account, false) or coalesce(v_acc.is_archived, false)
     or upper(coalesce(v_acc.currency_code, '')) <> upper(coalesce(v_tx.currency_code, ''))
     or v_tx.split_total_amount is not null or v_tx.split_my_value is not null
     or exists (select 1 from public.inbox_drafts d where d.user_id = v_uid and not d.deleted
                  and d.approved_transaction_ref = v_tx.sync_id and d.source_type_raw = 'groupSettlement') then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(c.is_income, false) into v_income from public.categories c
   where c.user_id = v_uid and not c.deleted
     and c.sync_id = coalesce(v_tx.category_ref, (select s.category_ref from public.subcategories s where s.user_id = v_uid and s.sync_id = v_tx.subcategory_ref));
  if coalesce(v_income, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;

  -- El gasto es el registro: su monto, su moneda y su instante, pagado por quien lo pasa.
  select public.web_member_ref(m.group_id, m.member_key) into v_me from public.group_members m
   where m.group_id = p_group_id and m.user_id = v_uid and m.status = 'active' and not m.deleted
     and public.web_member_ref(m.group_id, m.member_key) = p_fields -> 'paid_by_member_key' ->> 'paid_by_member_key';
  if v_me is null
     or (p_fields -> 'gmoney' ->> 'amount')::numeric is distinct from -v_tx.amount
     or upper(p_fields -> 'gmoney' ->> 'currency_code') is distinct from upper(v_tx.currency_code)
     or date_trunc('milliseconds', (p_fields -> 'date' ->> 'date')::timestamptz) is distinct from date_trunc('milliseconds', v_tx.date) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  v_r := public.web_add_group_expense(p_group_id, p_expense_id, p_fields, p_field_hlcs, p_shares, p_key, p_row_hlc);
  if coalesce((v_r ->> 'noop')::boolean, false) then
    -- El gasto ya estaba y el registro no es el suyo: enlazarlo ahora lo contaría dos veces.
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  v_type := p_fields -> 'split_type' ->> 'split_type';
  v_split := jsonb_build_object('split_expense_id', jsonb_build_object('split_expense_id', v_expense),
    'split_group_zone_id', jsonb_build_object('split_group_zone_id', p_group_id),
    'tx_split', jsonb_build_object('split_type', v_type, 'split_total_amount', (-v_tx.amount)::text, 'split_my_value', null, 'split_divisor', null));
  perform public.web_personal_apply('tx_items', v_tx.sync_id, 'upsert', v_split, p_row_hlc);

  -- Lo que te deben, en «Grupos» (`createVirtualLent`). El iPhone la rehace en su siguiente pasada con el mismo importe.
  select coalesce(sum((s.value -> 'fields' -> 'gshare' ->> 'amount')::numeric), 0) into v_mine
    from jsonb_array_elements(p_shares) s where s.value -> 'fields' -> 'gshare' ->> 'member_key' = v_me;
  v_lent := -v_tx.amount - v_mine;
  if v_lent > 0 then
    select a.sync_id into v_sys from public.accounts a
     where a.user_id = v_uid and not a.deleted and coalesce(a.is_system_account, false)
       and upper(a.currency_code) = upper(v_tx.currency_code)
     order by a.sync_id limit 1;
    -- La subcategoría se reconoce por su nombre en cualquier idioma, como en la app (`GroupBridgeSystemEntities`).
    select s.sync_id, s.category_ref into v_sub, v_cat from public.subcategories s
     where s.user_id = v_uid and not s.deleted and (coalesce(s.is_system, false) or coalesce(s.is_default_seed, false))
       and s.name = any (array['Darlehen an Gruppen', 'Empréstimo a grupos', 'Lening aan groepen', 'Loan to groups', 'Pożyczka dla grup',
                               'Prestito ai gruppi', 'Prêt aux groupes', 'Préstamo a grupos', 'グループへの貸付', '向群组借出'])
     order by coalesce(s.is_system, false) desc, s.sync_id limit 1;
    if v_sys is not null and v_sub is not null then
      if exists (select 1 from public.tx_items t where t.user_id = v_uid and t.sync_id = p_loan_id) then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      perform public.web_personal_apply('tx_items', p_loan_id, 'upsert', v_split || jsonb_build_object(
        'money', jsonb_build_object('amount', v_lent::text,
          'amount_in_preferred_currency', round(v_lent * coalesce(v_tx.exchange_rate, 1), 4)::text,
          'exchange_rate', coalesce(v_tx.exchange_rate, 1)::text,
          'preferred_currency_code', v_tx.preferred_currency_code,
          'is_exchange_rate_provisional', coalesce(v_tx.is_exchange_rate_provisional, false) or v_tx.exchange_rate is null),
        'currency_code', jsonb_build_object('currency_code', v_tx.currency_code),
        'date', jsonb_build_object('date', to_char(v_tx.date at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')),
        'local_day', jsonb_build_object('local_day', v_tx.local_day),
        'note', jsonb_build_object('note', p_fields -> 'expense_description' ->> 'expense_description'),
        'account_ref', jsonb_build_object('account_ref', v_sys),
        'subcategory_ref', jsonb_build_object('subcategory_ref', v_sub),
        'category_ref', jsonb_build_object('category_ref', v_cat),
        'created_at', jsonb_build_object('created_at', public.web_personal_now())), p_row_hlc);
      v_loan := true;
    end if;
  end if;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'loan', v_loan);
end;
$$;

create or replace function public.web_share_lines(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_tx public.tx_items;
  v_bridge boolean;
begin
  select * into v_tx from public.tx_items t where t.user_id = v_uid and t.sync_id = p_id and not t.deleted;
  if not found then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_tx.split_expense_id is null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  -- `BridgeModeResolver`: lo elegido para ese grupo; si no, lo de todos; si no, activo.
  select b.bridge_override into v_bridge from public.group_bridge_prefs b
   where b.user_id = v_uid and not b.deleted and b.group_zone_id = v_tx.split_group_zone_id and b.bridge_override is not null
   order by b.sync_id limit 1;
  if v_bridge is null then
    select lower(p.value) not in ('false', '0') into v_bridge from public.user_preferences p
     where p.user_id = v_uid and p.key = 'bridgeGroupExpensesToPersonalAccounts' and p.value is not null;
  end if;
  return jsonb_build_object('expense', v_tx.split_expense_id, 'bridge', coalesce(v_bridge, true), 'rows', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', t.sync_id, 'seq', t.server_seq, 'leg', t.split_expense_id is not null, 'amount', t.amount, 'currency_code', t.currency_code,
      'date', t.date, 'local_day', t.local_day, 'note', t.note, 'account_ref', t.account_ref, 'category_ref', t.category_ref,
      'subcategory_ref', t.subcategory_ref, 'tag_refs', t.tag_refs, 'type', t.balance_adjustment_type, 'pair', t.transfer_pair_id,
      'lines', t.split_lines_raw, 'kind', public.web_record_lines_kind(t.split_lines_raw), 'zone', t.split_group_zone_id,
      'split_total_amount', t.split_total_amount, 'split_type', t.split_type,
      'exchange_rate', t.exchange_rate, 'preferred_currency_code', t.preferred_currency_code,
      'is_exchange_rate_provisional', t.is_exchange_rate_provisional, 'created_at', t.created_at,
      'system', (select coalesce(a.is_system_account, false) from public.accounts a where a.user_id = v_uid and a.sync_id = t.account_ref and not a.deleted))
      order by t.created_at nulls last, t.sync_id), '[]'::jsonb)
      from public.tx_items t where t.user_id = v_uid and t.sync_id = any (public.web_share_family(v_uid, v_tx.split_expense_id))));
end;
$$;

-- `p_writes`: `[{id, seq, fields}]`, con `seq` null si la fila es nueva. `p_deletes`: `[{id, seq}]`.
create or replace function public.web_set_share_lines(p_holder uuid, p_writes jsonb, p_deletes jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  c_cols constant text[] := array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'exchange_rate', 'preferred_currency_code',
    'is_exchange_rate_provisional', 'currency_code', 'note', 'category_ref', 'subcategory_ref', 'account_ref', 'tag_refs', 'created_at',
    'balance_adjustment_type', 'transfer_pair_id', 'split_expense_id', 'split_group_zone_id', 'split_lines_raw', 'split_total_amount',
    'split_type', 'split_my_value', 'split_divisor'];
  v_uid uuid := public.web_personal_write_guard();
  v_holder public.tx_items;
  v_after public.tx_items;
  v_tx public.tx_items;
  v_family uuid[];
  v_seen uuid[] := '{}';
  v_before numeric;
  v_sum numeric;
  v_real boolean;
  v_id uuid;
  e jsonb;
begin
  if jsonb_typeof(p_writes) is distinct from 'array' or jsonb_typeof(p_deletes) is distinct from 'array'
     or jsonb_array_length(p_writes) not between 1 and 100 or jsonb_array_length(p_deletes) > 100 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  select * into v_holder from public.tx_items t where t.user_id = v_uid and t.sync_id = p_holder and not t.deleted for update;
  if not found then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_holder.split_expense_id is null or v_holder.split_settlement_id is not null or coalesce(v_holder.amount, 0) >= 0
     or public.web_record_lines_kind(v_holder.split_lines_raw) is not distinct from 'leg'
     or coalesce(v_holder.balance_adjustment_type, 'transfer') <> 'transfer' then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  select not coalesce(a.is_system_account, false) into v_real from public.accounts a
   where a.user_id = v_uid and a.sync_id = v_holder.account_ref and not a.deleted;
  if v_real is null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  v_family := public.web_share_family(v_uid, v_holder.split_expense_id);
  perform 1 from public.tx_items t where t.user_id = v_uid and t.sync_id = any (v_family) order by t.sync_id for update;
  select sum(t.amount) into v_before from public.tx_items t
   where t.user_id = v_uid and not t.deleted and t.split_expense_id = v_holder.split_expense_id;

  -- Todo es de este gasto y sigue como se leyó.
  for e in select value from jsonb_array_elements(p_writes || p_deletes) loop
    if jsonb_typeof(e) is distinct from 'object' or coalesce(e ->> 'id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_id := (e ->> 'id')::uuid;
    if v_id = any (v_seen) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_seen := v_seen || v_id;
    v_tx := null;
    select * into v_tx from public.tx_items t where t.user_id = v_uid and t.sync_id = v_id;
    if jsonb_typeof(e -> 'seq') is distinct from 'number' then
      if v_tx.sync_id is not null or not (e ? 'fields') then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
    elsif v_tx.sync_id is null or v_tx.deleted or v_tx.server_seq <> (e ->> 'seq')::numeric then
      raise exception 'yala_conflict' using errcode = 'P0001';
    elsif not (v_id = any (v_family)) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
  end loop;

  for e in select value from jsonb_array_elements(p_writes) loop
    if jsonb_typeof(e -> 'fields') is distinct from 'object'
       or exists (select 1 from jsonb_each(e -> 'fields') f, jsonb_object_keys(case when jsonb_typeof(f.value) = 'object' then f.value else '{}' end) k
                   where not (k = any (c_cols)))
       or not public.web_personal_currency_ok(public.web_personal_field(e -> 'fields', 'currency_code'))
       or not public.web_personal_currency_ok(public.web_personal_field(e -> 'fields', 'preferred_currency_code'))
       or not public.web_personal_ref_ok('accounts', public.web_personal_field(e -> 'fields', 'account_ref'))
       or not public.web_personal_ref_ok('categories', public.web_personal_field(e -> 'fields', 'category_ref'))
       or not public.web_personal_ref_ok('subcategories', public.web_personal_field(e -> 'fields', 'subcategory_ref'))
       or not public.web_personal_refs_ok('tags', public.web_personal_field(e -> 'fields', 'tag_refs')) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'upsert', e -> 'fields', p_row_hlc);
  end loop;
  for e in select value from jsonb_array_elements(p_deletes) loop
    select * into v_tx from public.tx_items t where t.user_id = v_uid and t.sync_id = (e ->> 'id')::uuid;
    -- Solo se va lo que escribe el puente: una línea, su entrada o el préstamo.
    if v_tx.sync_id = p_holder or (public.web_share_line_of(v_tx.split_lines_raw) is null
         and not (v_real and v_tx.amount > 0 and v_tx.balance_adjustment_type is null and v_tx.split_lines_raw is null)) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    perform public.web_personal_apply('tx_items', v_tx.sync_id, 'tombstone', null, p_row_hlc);
  end loop;

  -- Cómo queda: tu parte no cambia, lo que pagaste tampoco, y cada recarga entra en una cuenta tuya por lo que sale.
  select * into v_after from public.tx_items t where t.user_id = v_uid and t.sync_id = p_holder;
  select sum(t.amount) into v_sum from public.tx_items t
   where t.user_id = v_uid and not t.deleted and t.split_expense_id = v_holder.split_expense_id;
  if abs(v_sum - v_before) > 0.005 or v_after.amount >= 0
     or v_after.split_expense_id is distinct from v_holder.split_expense_id
     or v_after.split_group_zone_id is distinct from v_holder.split_group_zone_id
     or v_after.account_ref is distinct from v_holder.account_ref or v_after.currency_code is distinct from v_holder.currency_code
     or public.web_record_lines_kind(v_after.split_lines_raw) is not distinct from 'leg'
     or (v_real and (v_after.amount <> v_holder.amount or v_after.balance_adjustment_type is not null))
     or exists (
       select 1 from public.tx_items t left join public.accounts a on a.user_id = t.user_id and a.sync_id = t.account_ref and not a.deleted
        where t.user_id = v_uid and not t.deleted and t.sync_id <> p_holder and t.sync_id = any (v_family || v_seen)
          and (a.sync_id is null or upper(t.currency_code) is distinct from upper(v_holder.currency_code)
               or case when t.split_expense_id is not null
                    then t.split_expense_id <> v_holder.split_expense_id or not coalesce(a.is_system_account, false)
                      or t.split_group_zone_id is distinct from v_holder.split_group_zone_id
                      or (public.web_share_line_of(t.split_lines_raw) is not null and t.amount >= 0)
                    -- Una entrada: marcada, con su pareja, en una cuenta tuya de esa moneda.
                    else public.web_share_line_of(t.split_lines_raw) is null or t.amount <= 0 or coalesce(a.is_system_account, false)
                      or upper(coalesce(a.currency_code, '')) <> upper(t.currency_code)
                      or t.balance_adjustment_type is distinct from 'transfer' or t.split_group_zone_id is not null
                      or not exists (select 1 from public.tx_items s where s.user_id = v_uid and not s.deleted
                                       and s.split_expense_id = v_holder.split_expense_id and s.balance_adjustment_type = 'transfer'
                                       and public.web_record_pair_key(s.transfer_pair_id) = public.web_record_pair_key(t.transfer_pair_id)
                                       and s.amount = -t.amount)
                    end))
     or exists (
       select 1 from public.tx_items s where s.user_id = v_uid and not s.deleted and s.split_expense_id = v_holder.split_expense_id
          and s.balance_adjustment_type = 'transfer'
          and (select count(*) from public.tx_items t where t.user_id = v_uid and not t.deleted and t.split_expense_id is null
                 and public.web_record_pair_key(t.transfer_pair_id) = public.web_record_pair_key(s.transfer_pair_id)) <> 1) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'written', jsonb_array_length(p_writes), 'deleted', jsonb_array_length(p_deletes));
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_share_line_of(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_share_family(uuid, text) from public, anon, authenticated, yala_mcp_reader, yala_web;

revoke execute on function public.web_move_record_to_group(text, uuid, jsonb, jsonb, jsonb, text, text, uuid, uuid) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_share_lines(uuid) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_set_share_lines(uuid, jsonb, jsonb, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_move_record_to_group(text, uuid, jsonb, jsonb, jsonb, text, text, uuid, uuid) to yala_web;
grant execute on function public.web_share_lines(uuid) to yala_web;
grant execute on function public.web_set_share_lines(uuid, jsonb, jsonb, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array['public.web_move_record_to_group(text,uuid,jsonb,jsonb,jsonb,text,text,uuid,uuid)',
    'public.web_share_lines(uuid)', 'public.web_set_share_lines(uuid,jsonb,jsonb,text)'];
  c_helpers constant text[] := array['public.web_share_line_of(text)', 'public.web_share_family(uuid,text)'];
  v_sig text;
  v_role text;
  v_secdef boolean;
begin
  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_10 verify: falta %', v_sig;
    end if;
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_secdef from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_secdef, false) then
      raise exception 'web9_10 verify: % no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_10 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_10 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_helpers loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if to_regprocedure(v_sig) is null or has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_10 verify: % falta o la puede ejecutar %', v_sig, v_role;
      end if;
    end loop;
  end loop;
  raise notice 'web9_10 OK · pasar a un grupo y partir tu parte: tres funciones, solo para yala_web';
end $verify$;
