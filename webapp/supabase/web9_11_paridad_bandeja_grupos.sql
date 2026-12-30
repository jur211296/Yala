-- web9_11_paridad_bandeja_grupos (2026-12-29) — YAL-852: completar los pendientes de grupo, guardar uno como transferencia y
-- llevar uno a un grupo, desde la Bandeja de la web.
--
-- QUÉ GANA LA PERSONA. En la web elige con qué cuenta pagó su gasto de grupo y su categoría, lo enlaza con uno que ya apuntó,
-- registra un pago del grupo, acepta o rechaza un cambio de monto, pasa un pendiente a transferencia entre sus cuentas y lo
-- comparte con un grupo. Antes todo eso era solo del iPhone.
--
-- QUÉ HACE. Una vista y ocho funciones para `yala_web`:
--   · `inbox_group_drafts`: qué pide cada pendiente de grupo. Que exista le dice a la web que esto ya está aplicado.
--   · `web_draft_group_options`: lo que ya hay en tus registros para ese pendiente. No escribe.
--   · `web_draft_group_account`, `web_draft_group_link`, `web_draft_group_classify`: `approveGroupExpenseAccountDraft`,
--     `linkGroupExpenseDraft` y el puntero de categoría del iPhone.
--   · `web_draft_group_settle`: el pago en su cuenta, SIN `split_settlement_id`, y su marca aprobada (D7 del iPhone).
--   · `web_draft_group_change`: «Ajustar a» y «Dejar en».
--   · `web_draft_to_transfer`: las dos patas, el borrador y, si llegó, la otra pierna.
--   · `web_draft_to_group`: el borrador que ya es un gasto de grupo.
-- Cada operación es una transacción: o queda todo o no queda nada.
--
-- LO CIFRADO. El importe, la descripción y las partes de un gasto de grupo están cifrados y aquí no hay llave: los trae el
-- Worker por el gateway. La base comprueba lo que lee sin ella: que la persona es miembro activo, que el gasto o el pago
-- sigue vivo, su moneda y lo que ya hay en sus registros. Todo lo que escribe es de la persona; de Grupos, nada.
--
-- ERRORES (P0001, los de web6_01):
--   yala_not_authorized · yala_account_reverting · yala_bad_request · yala_not_found · yala_not_allowed · yala_conflict
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: los
-- pendientes de grupo salen solo para leer y no se ofrecen Transferencia ni «Compartido».
-- Exige web6_01, web9_01 y Grupos. Idempotente. Marcha atrás: web9_11_paridad_bandeja_grupos_rollback.sql. No abre
-- transacción propia.

do $$
begin
  if to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_create_transfer(uuid,uuid,jsonb,uuid,jsonb,text)') is null then
    raise exception 'web9_11: falta web6_01 (escritura personal). No se toca.';
  end if;
  if to_regprocedure('public.web_inbox_write(uuid,jsonb,text)') is null
     or to_regprocedure('public.web_inbox_move_payment(jsonb,jsonb,text)') is null then
    raise exception 'web9_11: falta web9_01 (paridad de la Bandeja). No se toca.';
  end if;
  if to_regprocedure('public.is_group_writer(text)') is null or to_regclass('public.split_expenses') is null
     or to_regclass('public.split_settlements') is null then
    raise exception 'web9_11: faltan las tablas de Grupos. No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo que la web lee ═══════════════════════════════════════════════════════════════════════════════════════════

-- Qué pide un pendiente de grupo (`GroupDraftFinalizationLogic`): `account` (la cuenta, y la categoría si falta),
-- `classify` (solo la categoría de tu parte), `settlement` (la cuenta de un pago) o `change` (cambió el monto de un pago ya
-- registrado). Null: se completa en el iPhone (las líneas de «Partir» y el gasto de grupo programado).
create or replace function public.web_draft_group_kind(p_source text, p_needs text[], p_reason text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_source = 'groupExpense' then case
      when p_reason = 'groups.bridge.draftReasonSplitLinesMismatch' then null
      when 'account' = any (p_needs) then 'account'
      when 'subcategory' = any (p_needs) then 'classify' end
    when p_source = 'groupSettlement' then case
      when p_reason = 'groups.bridge.draftReasonSettlementAmountChanged' then 'change'
      when 'account' = any (p_needs) then 'settlement' end
    end
$$;
revoke execute on function public.web_draft_group_kind(text, text[], text) from public, anon, authenticated, yala_mcp_reader;
-- Postgres comprueba el EXECUTE de una función de la vista contra quien consulta (ver web5_01).
grant execute on function public.web_draft_group_kind(text, text[], text) to yala_web;

-- La vista corre con los permisos de su dueño; por eso filtra ella las filas de quien pregunta.
create or replace view public.inbox_group_drafts
with (security_barrier = true)
as
select d.sync_id, public.web_draft_group_kind(d.source_type_raw, d.needs_user_input, d.origin_reason_key) as kind
from public.inbox_drafts d
where d.user_id = (select auth.uid())
  and d.deleted = false
  and coalesce(d.status_raw, 'pending') = 'pending'
  and d.source_type_raw in ('groupExpense', 'groupSettlement');

revoke all on public.inbox_group_drafts from public, anon, authenticated, yala_mcp_reader;
grant select on public.inbox_group_drafts to yala_web;

-- ═══ 2 · Lo común (sin EXECUTE para nadie) ═══════════════════════════════════════════════════════════════════════════

-- Un pendiente de grupo de la clase pedida, de un grupo del que sigues siendo miembro activo. Con candado.
create or replace function public.web_draft_group_pending(p_sync_id uuid, p_kinds text[])
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_kind text;
begin
  -- Dos borradores del mismo gasto no se resuelven a la vez desde dos pestañas. El candado del gasto va antes que el de la
  -- fila: al revés, cada pestaña esperaría la fila de la otra.
  perform pg_advisory_xact_lock(hashtextextended((select auth.uid())::text || coalesce((
    select lower(coalesce(d.split_expense_id, d.split_settlement_id)) from public.inbox_drafts d
     where d.user_id = (select auth.uid()) and d.sync_id = p_sync_id), ''), 0));
  v_row := public.web_personal_row('inbox_drafts', p_sync_id);
  if v_row is null or coalesce((v_row ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if coalesce(v_row ->> 'status_raw', 'pending') <> 'pending' then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  v_kind := public.web_draft_group_kind(v_row ->> 'source_type_raw',
    (select array_agg(x) from jsonb_array_elements_text(coalesce(nullif(v_row -> 'needs_user_input', 'null'::jsonb), '[]'::jsonb)) x),
    v_row ->> 'origin_reason_key');
  if v_kind is null or not (v_kind = any (p_kinds)) or coalesce(v_row ->> 'split_group_zone_id', '') = ''
     or not public.is_group_writer(v_row ->> 'split_group_zone_id') then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return v_row || jsonb_build_object('kind', v_kind);
end;
$$;

-- Un id de grupo guardado como texto (la app lo escribe en mayúsculas), o null.
create or replace function public.web_draft_group_uuid(p_text text)
returns uuid
language sql
immutable
set search_path = ''
as $$
  select case when p_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then p_text::uuid end
$$;

-- Tus registros de un gasto de grupo, con el papel de cada uno: `real` (en una cuenta tuya), `share` (tu parte, en la
-- cuenta «Grupos»), `loan` (lo que prestaste) o `line` (de «Partir»: la escribe solo el puente del iPhone).
create or replace function public.web_draft_group_legs(p_expense_id text)
returns table (sync_id uuid, role text, amount numeric, currency_code text, subcategory_ref uuid)
language sql
stable
security definer
set search_path = public
as $$
  select t.sync_id,
         case when t.split_lines_raw is not null then 'line'
              when not coalesce(a.is_system_account, false) then 'real'
              when t.amount < 0 then 'share' else 'loan' end,
         t.amount, t.currency_code, t.subcategory_ref
    from public.tx_items t
    left join public.accounts a on a.user_id = t.user_id and a.sync_id = t.account_ref
   where t.user_id = (select auth.uid()) and t.deleted = false
     and lower(t.split_expense_id) = lower(p_expense_id)
$$;

-- El gasto de grupo vivo, o nada: su moneda y su reparto (lo que no va cifrado).
create or replace function public.web_draft_group_expense(p_group_id text, p_expense_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_e jsonb;
begin
  select jsonb_build_object('currency_code', upper(e.currency_code), 'split_type', e.split_type) into v_e
    from public.split_expenses e
   where e.group_id = p_group_id and e.sync_id = public.web_draft_group_uuid(p_expense_id) and e.deleted = false;
  if v_e is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return v_e;
end;
$$;

-- El registro de lo que pagaste, en tu cuenta: por el total, en la moneda del gasto. Como el del iPhone.
create or replace function public.web_draft_group_real(p_group_id text, p_expense_id text, p_tx_id uuid, p_fields jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_e jsonb := public.web_draft_group_expense(p_group_id, p_expense_id);
  v_amount numeric;
begin
  if p_tx_id is null or public.web_personal_row('tx_items', p_tx_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_check_tx(p_fields, null);
  v_amount := (public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric;
  if v_amount >= 0 or public.web_personal_touches(p_fields, array['split_total_amount', 'split_type', 'split_my_value', 'split_divisor'])
     or upper(public.web_personal_field(p_fields, 'currency_code') #>> '{}') is distinct from v_e ->> 'currency_code'
     or not exists (select 1 from public.accounts a where a.user_id = (select auth.uid())
                     and a.sync_id = (public.web_personal_field(p_fields, 'account_ref') #>> '{}')::uuid
                     and not coalesce(a.is_system_account, false) and upper(a.currency_code) = v_e ->> 'currency_code') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_fields || public.web_draft_group_fields(
    p_group_id, p_expense_id, -v_amount, v_e ->> 'split_type'), p_row_hlc);
end;
$$;

-- Lo que enlaza un registro con su gasto de grupo. El id, en mayúsculas como `UUID().uuidString`.
create or replace function public.web_draft_group_fields(p_group_id text, p_expense_id text, p_total numeric, p_split_type text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object(
    'split_expense_id', jsonb_build_object('split_expense_id', upper(p_expense_id)),
    'split_group_zone_id', jsonb_build_object('split_group_zone_id', p_group_id),
    'tx_split', jsonb_build_object('split_total_amount', p_total, 'split_type', p_split_type, 'split_my_value', null, 'split_divisor', null))
$$;

-- Lo que queda en «Grupos» cuando lo pagado ya está en tu cuenta (`bridgeVirtualOnly`): el préstamo, en vez de tu parte.
-- `p_loan` = {"id": el registro de tu parte, o uno nuevo, "fields": {…}} o null si no prestaste nada. Con el puente encendido
-- el préstamo ya está y `p_loan` va null.
create or replace function public.web_draft_group_loan(p_group_id text, p_expense_id text, p_total numeric, p_loan jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_share uuid;
  v_mine numeric;
  v_amount numeric := (public.web_personal_field(p_loan -> 'fields', 'amount') #>> '{}')::numeric;
  v_e jsonb;
begin
  if exists (select 1 from public.web_draft_group_legs(p_expense_id) l where l.role = 'line')
     or (select count(*) from public.web_draft_group_legs(p_expense_id) l where l.role = 'share') > 1 then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  select l.sync_id, -l.amount into v_share, v_mine from public.web_draft_group_legs(p_expense_id) l where l.role = 'share';
  if exists (select 1 from public.web_draft_group_legs(p_expense_id) l where l.role = 'loan') then
    -- El préstamo ya está. Tu parte al lado sería contarla dos veces.
    if v_share is not null then
      perform public.web_personal_apply('tx_items', v_share, 'tombstone', '{}'::jsonb, p_row_hlc);
    end if;
    return;
  end if;
  if v_share is null and p_loan is null then
    return;
  end if;
  if v_share is not null and p_total - v_mine <= 0.005 then
    perform public.web_personal_apply('tx_items', v_share, 'tombstone', '{}'::jsonb, p_row_hlc);
    return;
  end if;
  v_e := public.web_draft_group_expense(p_group_id, p_expense_id);
  -- La base sabe cuál es tu parte y calcula ella el préstamo: el Worker tiene que traer el mismo.
  if p_loan is null or (p_loan ->> 'id')::uuid is null or v_amount is null or v_amount <= 0 or v_amount - p_total > 0.005
     or (v_share is not null and ((p_loan ->> 'id')::uuid <> v_share or abs(v_amount - (p_total - v_mine)) > 0.005))
     or (v_share is null and public.web_personal_row('tx_items', (p_loan ->> 'id')::uuid) is not null) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_personal_check_tx(p_loan -> 'fields', null);
  if public.web_personal_touches(p_loan -> 'fields', array['split_total_amount', 'split_type', 'split_my_value', 'split_divisor'])
     or upper(public.web_personal_field(p_loan -> 'fields', 'currency_code') #>> '{}') is distinct from v_e ->> 'currency_code'
     or not exists (select 1 from public.accounts a where a.user_id = (select auth.uid())
                     and a.sync_id = (public.web_personal_field(p_loan -> 'fields', 'account_ref') #>> '{}')::uuid
                     and a.is_system_account and upper(a.currency_code) = v_e ->> 'currency_code')
     or not exists (select 1 from public.subcategories s where s.user_id = (select auth.uid()) and s.deleted = false
                     and s.sync_id = (public.web_personal_field(p_loan -> 'fields', 'subcategory_ref') #>> '{}')::uuid
                     and (s.is_system or s.is_default_seed)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', (p_loan ->> 'id')::uuid, 'upsert', (p_loan -> 'fields')
    || public.web_draft_group_fields(p_group_id, p_expense_id, p_total, v_e ->> 'split_type')
    || case when v_share is null then '{}'::jsonb else jsonb_build_object(
         'need_override', jsonb_build_object('need_override', null),
         'subcategory_from_group_id', jsonb_build_object('subcategory_from_group_id', null)) end, p_row_hlc);
end;
$$;

-- Fuera el pendiente resuelto y los que preguntaban por la misma cuenta. Con categoría puesta, también los que solo la
-- pedían (B6-26); sin ella se quedan: son la vía para ponerla.
create or replace function public.web_draft_group_retire(p_draft_id uuid, p_expense_id text, p_classified boolean, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  for v_id in
    select d.sync_id from public.inbox_drafts d
     where d.user_id = (select auth.uid()) and d.deleted = false and coalesce(d.status_raw, 'pending') = 'pending'
       and (d.sync_id = p_draft_id
            or (d.source_type_raw = 'groupExpense' and lower(d.split_expense_id) = lower(p_expense_id)
                and (public.web_draft_group_kind(d.source_type_raw, d.needs_user_input, d.origin_reason_key) = 'account'
                     or (p_classified and public.web_draft_group_kind(d.source_type_raw, d.needs_user_input, d.origin_reason_key) = 'classify'))))
     order by d.sync_id
  loop
    perform public.web_personal_apply('inbox_drafts', v_id, 'tombstone', '{}'::jsonb, p_row_hlc);
  end loop;
end;
$$;

-- El pago de grupo vivo: su moneda.
create or replace function public.web_draft_group_currency(p_row jsonb)
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_currency text;
begin
  select upper(s.currency_code) into v_currency from public.split_settlements s
   where s.group_id = p_row ->> 'split_group_zone_id' and s.sync_id = public.web_draft_group_uuid(p_row ->> 'split_settlement_id')
     and s.deleted = false;
  if v_currency is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return v_currency;
end;
$$;

-- La marca de un pago ya registrado (`amountChangeTarget`): el borrador aprobado más nuevo con su registro vivo, y el
-- registro. Null si no hay: se borró, o está en otra moneda.
create or replace function public.web_draft_group_target(p_settlement_id text, p_currency text)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object('mark_id', d.sync_id, 'reviewed', coalesce(d.amount, t.amount), 'tx_id', t.sync_id, 'tx_amount', t.amount,
           'currency', upper(t.currency_code), 'account_ref', t.account_ref, 'subcategory_ref', t.subcategory_ref, 'date', t.date)
    from public.inbox_drafts d
    join public.tx_items t on t.user_id = d.user_id and t.sync_id = d.approved_transaction_ref and t.deleted = false
   where d.user_id = (select auth.uid()) and d.deleted = false and d.status_raw = 'approved'
     and d.source_type_raw = 'groupSettlement' and lower(d.split_settlement_id) = lower(p_settlement_id)
     and upper(t.currency_code) = p_currency
   order by d.updated_at_domain desc nulls last, d.sync_id
   limit 1
$$;

-- ═══ 3 · Las operaciones (EXECUTE solo para `yala_web`) ══════════════════════════════════════════════════════════════

-- Lo que hace falta para pintar la hoja de un pendiente de grupo. No escribe.
create or replace function public.web_draft_group_options(p_draft_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_e jsonb;
  v_currency text;
  v_out jsonb;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_draft_group_pending(p_draft_id, array['account', 'classify', 'settlement', 'change']);
  v_out := jsonb_build_object('kind', v_row ->> 'kind', 'group_id', v_row ->> 'split_group_zone_id',
    'needs', v_row -> 'needs_user_input', 'amount', v_row -> 'amount', 'subcategory_ref', v_row -> 'subcategory_ref');
  if v_row ->> 'kind' in ('settlement', 'change') then
    v_currency := public.web_draft_group_currency(v_row);
    return v_out || jsonb_build_object('settlement_id', lower(v_row ->> 'split_settlement_id'), 'currency', v_currency,
      'target', case when v_row ->> 'kind' = 'change' then public.web_draft_group_target(v_row ->> 'split_settlement_id', v_currency) end);
  end if;
  v_e := public.web_draft_group_expense(v_row ->> 'split_group_zone_id', v_row ->> 'split_expense_id');
  return v_out || jsonb_build_object('expense_id', lower(v_row ->> 'split_expense_id'), 'currency', v_e ->> 'currency_code',
    'legs', coalesce((select jsonb_agg(jsonb_build_object('id', l.sync_id, 'role', l.role, 'amount', l.amount,
                        'classified', l.subcategory_ref is not null)) from public.web_draft_group_legs(v_row ->> 'split_expense_id') l), '[]'::jsonb),
    -- «¿Ya lo apuntaste?»: los del mismo importe y moneda, en una cuenta tuya y sin otro enlace. El día lo filtra el Worker, que
    -- conoce la zona de la persona.
    'candidates', case when v_row ->> 'kind' <> 'account' then '[]'::jsonb else coalesce((
      select jsonb_agg(c.j order by c.d desc, c.id) from (
        select t.date as d, t.sync_id as id, jsonb_build_object('id', t.sync_id, 'date', t.date, 'local_day', t.local_day, 'note', t.note,
                 'amount', t.amount, 'account_ref', t.account_ref, 'subcategory_ref', t.subcategory_ref) as j
          from public.tx_items t
          join public.accounts a on a.user_id = t.user_id and a.sync_id = t.account_ref and not coalesce(a.is_system_account, false)
         where t.user_id = (select auth.uid()) and t.deleted = false
           and public.web_draft_group_linkable(t, (v_row ->> 'amount')::numeric, v_e ->> 'currency_code')
           and t.date between (v_row ->> 'date')::timestamptz - interval '2 days' and (v_row ->> 'date')::timestamptz + interval '2 days'
         order by t.date desc, t.sync_id limit 20) c), '[]'::jsonb) end);
end;
$$;

-- ¿Puede ser el registro de este gasto? Mismo importe y moneda, y sin otro dueño: ni de un grupo, ni transferencia, ni ajuste,
-- ni el de un pago de grupo.
create or replace function public.web_draft_group_linkable(p_tx public.tx_items, p_amount numeric, p_currency text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select abs(p_tx.amount - p_amount) < 0.005 and p_tx.amount < 0 and upper(p_tx.currency_code) = p_currency
     and p_tx.split_expense_id is null and p_tx.split_settlement_id is null and p_tx.split_group_zone_id is null
     and p_tx.split_lines_raw is null and p_tx.transfer_pair_id is null and p_tx.balance_adjustment_type is null
     and not exists (select 1 from public.inbox_drafts d where d.user_id = p_tx.user_id and d.deleted = false
                      and d.status_raw = 'approved' and d.source_type_raw = 'groupSettlement'
                      and d.approved_transaction_ref = p_tx.sync_id)
$$;

create or replace function public.web_draft_group_account(p_draft_id uuid, p_tx_id uuid, p_fields jsonb, p_loan jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_draft_group_pending(p_draft_id, array['account']);
  -- Ya está en una de tus cuentas (card 9o4n): otro sería el mismo gasto dos veces. El pendiente sobra y se va, como en la app.
  if exists (select 1 from public.web_draft_group_legs(v_row ->> 'split_expense_id') l where l.role = 'real') then
    perform public.web_personal_apply('inbox_drafts', p_draft_id, 'tombstone', '{}'::jsonb, p_row_hlc);
    return jsonb_build_object('op', 'tombstone', 'noop', false, 'draft_id', p_draft_id, 'already', true);
  end if;
  perform public.web_draft_group_real(v_row ->> 'split_group_zone_id', v_row ->> 'split_expense_id', p_tx_id, p_fields, p_row_hlc);
  perform public.web_draft_group_loan(v_row ->> 'split_group_zone_id', v_row ->> 'split_expense_id',
    -(public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric, p_loan, p_row_hlc);
  perform public.web_draft_group_retire(p_draft_id, v_row ->> 'split_expense_id', public.web_personal_has_value(p_fields, 'subcategory_ref'), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', p_tx_id);
end;
$$;

-- El registro que ya estaba pasa a ser el del gasto. No cambia su importe, su cuenta, su nota ni su categoría.
create or replace function public.web_draft_group_link(p_draft_id uuid, p_tx_id uuid, p_loan jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_e jsonb;
  v_tx public.tx_items;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_draft_group_pending(p_draft_id, array['account']);
  if exists (select 1 from public.web_draft_group_legs(v_row ->> 'split_expense_id') l where l.role = 'real') then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  v_e := public.web_draft_group_expense(v_row ->> 'split_group_zone_id', v_row ->> 'split_expense_id');
  select * into v_tx from public.tx_items t
   where t.user_id = (select auth.uid()) and t.sync_id = p_tx_id and t.deleted = false for update;
  if v_tx.sync_id is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if not public.web_draft_group_linkable(v_tx, (v_row ->> 'amount')::numeric, v_e ->> 'currency_code')
     or not exists (select 1 from public.accounts a where a.user_id = v_tx.user_id and a.sync_id = v_tx.account_ref
                     and not coalesce(a.is_system_account, false)) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', public.web_draft_group_fields(
    v_row ->> 'split_group_zone_id', v_row ->> 'split_expense_id', -v_tx.amount, v_e ->> 'split_type'), p_row_hlc);
  perform public.web_draft_group_loan(v_row ->> 'split_group_zone_id', v_row ->> 'split_expense_id', -v_tx.amount, p_loan, p_row_hlc);
  perform public.web_draft_group_retire(p_draft_id, v_row ->> 'split_expense_id', v_tx.subcategory_ref is not null, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', p_tx_id);
end;
$$;

-- La categoría de tu parte cuando pagó otro. Nunca crea un registro: si aún no llegó del iPhone, `yala_not_allowed`.
create or replace function public.web_draft_group_classify(p_draft_id uuid, p_category uuid, p_subcategory uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_id uuid;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_draft_group_pending(p_draft_id, array['classify']);
  if p_category is null or p_subcategory is null
     or not exists (select 1 from public.subcategories s join public.categories c on c.user_id = s.user_id and c.sync_id = s.category_ref
                     where s.user_id = (select auth.uid()) and s.sync_id = p_subcategory and s.deleted = false
                       and c.deleted = false and c.sync_id = p_category) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.web_draft_group_legs(v_row ->> 'split_expense_id')) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  for v_id in select l.sync_id from public.web_draft_group_legs(v_row ->> 'split_expense_id') l
               where l.role in ('share', 'real') and l.subcategory_ref is null order by l.sync_id loop
    perform public.web_personal_apply('tx_items', v_id, 'upsert', jsonb_build_object(
      'category_ref', jsonb_build_object('category_ref', p_category),
      'subcategory_ref', jsonb_build_object('subcategory_ref', p_subcategory)), p_row_hlc);
  end loop;
  perform public.web_personal_apply('inbox_drafts', p_draft_id, 'tombstone', '{}'::jsonb, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', v_id);
end;
$$;

-- Un pago del grupo en tu cuenta. El registro va SIN `split_settlement_id`: con él, el puente lo borraría al rehacer el pago.
-- Lo que queda es una marca: un borrador aprobado de ese pago, con su registro (`GroupSettlementDraftResolutionLogic`).
create or replace function public.web_draft_group_settle(
  p_draft_id uuid, p_tx_id uuid, p_fields jsonb, p_mark_id uuid, p_cols jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_currency text;
  v_amount numeric;
  v_id uuid;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_draft_group_pending(p_draft_id, array['settlement']);
  v_currency := public.web_draft_group_currency(v_row);
  if exists (select 1 from public.inbox_drafts d where d.user_id = (select auth.uid()) and d.deleted = false
              and d.status_raw = 'approved' and lower(d.split_settlement_id) = lower(v_row ->> 'split_settlement_id'))
     or exists (select 1 from public.tx_items t join public.accounts a on a.user_id = t.user_id and a.sync_id = t.account_ref
                 where t.user_id = (select auth.uid()) and t.deleted = false and not coalesce(a.is_system_account, false)
                   and lower(t.split_settlement_id) = lower(v_row ->> 'split_settlement_id')) then
    -- Ya está en tus cuentas: el pendiente sobra y se va.
    perform public.web_personal_apply('inbox_drafts', p_draft_id, 'tombstone', '{}'::jsonb, p_row_hlc);
    return jsonb_build_object('op', 'tombstone', 'noop', false, 'draft_id', p_draft_id, 'already', true);
  end if;
  if p_tx_id is null or p_mark_id is null or public.web_personal_row('tx_items', p_tx_id) is not null
     or public.web_personal_row('inbox_drafts', p_mark_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_inbox_check(p_cols, array['account_ref', 'cached_account_name', 'cached_subcategory_name',
    'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code']);
  perform public.web_personal_check_tx(p_fields, null);
  v_amount := (public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric;
  if abs(v_amount - (v_row ->> 'amount')::numeric) > 0.005
     or public.web_personal_touches(p_fields, array['split_total_amount', 'split_type', 'split_my_value', 'split_divisor'])
     or upper(public.web_personal_field(p_fields, 'currency_code') #>> '{}') is distinct from v_currency
     or (p_cols ->> 'account_ref')::uuid is distinct from (public.web_personal_field(p_fields, 'account_ref') #>> '{}')::uuid
     or not exists (select 1 from public.accounts a where a.user_id = (select auth.uid()) and a.sync_id = (p_cols ->> 'account_ref')::uuid
                     and not coalesce(a.is_system_account, false) and upper(a.currency_code) = v_currency) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_fields, p_row_hlc);
  perform public.web_inbox_write(p_mark_id, (select jsonb_object_agg(e.key, e.value) from jsonb_each(v_row) e
      where e.key = any (array['note', 'amount', 'date', 'subcategory_ref', 'source_type_raw', 'confidence_amount', 'confidence_date',
        'confidence_merchant', 'confidence_subcategory', 'split_group_zone_id', 'split_settlement_id', 'opt_in_personal_only',
        'origin_reason_key', 'origin_actor_name', 'origin_group_name']))
    || p_cols || jsonb_build_object('status_raw', 'approved', 'approved_transaction_ref', p_tx_id, 'needs_user_input', '[]'::jsonb,
      'created_at', public.web_personal_now()), p_row_hlc);
  for v_id in select d.sync_id from public.inbox_drafts d
               where d.user_id = (select auth.uid()) and d.deleted = false and coalesce(d.status_raw, 'pending') = 'pending'
                 and lower(d.split_settlement_id) = lower(v_row ->> 'split_settlement_id') order by d.sync_id loop
    perform public.web_personal_apply('inbox_drafts', v_id, 'tombstone', '{}'::jsonb, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', p_tx_id);
end;
$$;

-- Cambió el monto de un pago que ya registraste. Con `p_money` (la unidad `money`), el registro y su marca pasan al importe
-- nuevo y los avisos se van; sin él, el aviso queda descartado y no vuelve a preguntar por la misma corrección.
create or replace function public.web_draft_group_change(p_draft_id uuid, p_money jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_target jsonb;
  v_id uuid;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_draft_group_pending(p_draft_id, array['change']);
  if p_money is null then
    perform public.web_inbox_write(p_draft_id, jsonb_build_object('status_raw', 'rejected'), p_row_hlc);
    return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id);
  end if;
  v_target := public.web_draft_group_target(v_row ->> 'split_settlement_id', public.web_draft_group_currency(v_row));
  if v_target is null then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_money) <> 'object'
     or abs((p_money ->> 'amount')::numeric - (v_row ->> 'amount')::numeric) > 0.005 is distinct from false then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', (v_target ->> 'tx_id')::uuid, 'upsert', jsonb_build_object('money', p_money), p_row_hlc);
  perform public.web_inbox_write((v_target ->> 'mark_id')::uuid, jsonb_build_object('amount', v_row -> 'amount'), p_row_hlc);
  for v_id in select d.sync_id from public.inbox_drafts d
               where d.user_id = (select auth.uid()) and d.deleted = false and coalesce(d.status_raw, 'pending') = 'pending'
                 and lower(d.split_settlement_id) = lower(v_row ->> 'split_settlement_id')
                 and public.web_draft_group_kind(d.source_type_raw, d.needs_user_input, d.origin_reason_key) = 'change'
               order by d.sync_id loop
    perform public.web_personal_apply('inbox_drafts', v_id, 'tombstone', '{}'::jsonb, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', v_target ->> 'tx_id');
end;
$$;

-- Un pendiente que era una transferencia (`approveDraftAsTransfer`): las dos patas, el borrador aprobado con la suya
-- (`p_own` = 'out' | 'in') y la otra pierna, si llegó a la Bandeja, con la otra. `p_partner` = {"id", "cols"} o null.
create or replace function public.web_draft_to_transfer(
  p_draft_id uuid, p_own text, p_pair_id uuid, p_out_id uuid, p_out_fields jsonb, p_in_id uuid, p_in_fields jsonb,
  p_cols jsonb, p_partner jsonb, p_payment jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  c_cols constant text[] := array['account_ref', 'subcategory_ref', 'cached_account_name', 'cached_subcategory_name',
    'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code'];
  v_row jsonb;
  v_other jsonb;
  v_alive boolean;
  v_own jsonb;
  v_rest jsonb;
begin
  perform public.web_personal_write_guard();
  -- Los dos borradores se toman en orden de id: la misma transferencia, guardada a la vez desde sus dos mitades, se espera.
  if public.web_draft_group_uuid(p_partner ->> 'id') < p_draft_id then
    perform public.web_personal_row('inbox_drafts', (p_partner ->> 'id')::uuid);
  end if;
  v_row := public.web_inbox_pending(p_draft_id);
  if p_own is null or p_own not in ('out', 'in') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_own := case p_own when 'out' then p_out_fields else p_in_fields end;
  v_rest := case p_own when 'out' then p_in_fields else p_out_fields end;
  perform public.web_inbox_check(p_cols, c_cols);
  v_alive := public.web_inbox_move_payment(v_row, p_payment, p_row_hlc);
  -- Su pata queda enlazada a su pago, y solo al suyo; la otra, a ninguno.
  if (public.web_personal_field(v_own, 'scheduled_payment_ref') #>> '{}')::uuid
       is distinct from (case when v_alive then (v_row ->> 'source_scheduled_payment_ref')::uuid end)
     or public.web_personal_has_value(v_rest, 'scheduled_payment_ref') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if p_partner is not null then
    if jsonb_typeof(p_partner) <> 'object' or (p_partner ->> 'id')::uuid is null or (p_partner ->> 'id')::uuid = p_draft_id then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_other := public.web_inbox_pending((p_partner ->> 'id')::uuid);
    -- Es la otra pierna: en la cuenta de enfrente, por el importe de la otra pata, y no sale de un pago planificado.
    if (v_other ->> 'account_ref')::uuid is distinct from (public.web_personal_field(v_rest, 'account_ref') #>> '{}')::uuid
       or abs((v_other ->> 'amount')::numeric - (public.web_personal_field(v_rest, 'amount') #>> '{}')::numeric) > 0.005 is distinct from false
       or v_other ->> 'source_scheduled_payment_ref' is not null then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    perform public.web_inbox_check(p_partner -> 'cols', c_cols);
  end if;
  if coalesce((public.web_create_transfer(p_pair_id, p_out_id, p_out_fields, p_in_id, p_in_fields, p_row_hlc) ->> 'noop')::boolean, false) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_inbox_write(p_draft_id, p_cols || jsonb_build_object('status_raw', 'approved',
    'approved_transaction_ref', case p_own when 'out' then p_out_id else p_in_id end), p_row_hlc);
  if p_partner is not null then
    perform public.web_inbox_write((p_partner ->> 'id')::uuid, (p_partner -> 'cols') || jsonb_build_object('status_raw', 'approved',
      'approved_transaction_ref', case p_own when 'out' then p_in_id else p_out_id end), p_row_hlc);
  end if;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'pair_id', upper(p_pair_id::text));
end;
$$;

-- El pendiente ya es un gasto de grupo (`handleDraftConvertedToGroupExpense`): se va. Con `p_fields`, lo que pagaste queda
-- en la cuenta que ya habías elegido, con su préstamo en «Grupos»; sin él, el iPhone preguntará la cuenta como siempre.
create or replace function public.web_draft_to_group(
  p_draft_id uuid, p_group_id text, p_expense_id uuid, p_tx_id uuid, p_fields jsonb, p_loan jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_created boolean := false;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_inbox_pending(p_draft_id);
  -- `DraftConversionEligibilityLogic.convertibleSources`: lo que sale de un pago planificado o de la conciliación, no.
  if not (coalesce(v_row ->> 'source_type_raw', '') = any (array['voice', 'receiptPhoto', 'screenshotList', 'screenshotSingle', 'emailAlert',
       'applePay', 'automation', 'siri', 'manual', 'aiConnector', 'yalaWeb']))
     or v_row ->> 'source_scheduled_payment_ref' is not null or not public.is_group_writer(p_group_id) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended((select auth.uid())::text || lower(p_expense_id::text), 0));
  perform public.web_draft_group_expense(p_group_id, p_expense_id::text);
  if p_fields is null then
    if p_loan is not null then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  elsif not exists (select 1 from public.web_draft_group_legs(p_expense_id::text) l where l.role = 'real') then
    perform public.web_draft_group_real(p_group_id, p_expense_id::text, p_tx_id, p_fields, p_row_hlc);
    perform public.web_draft_group_loan(p_group_id, p_expense_id::text,
      -(public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric, p_loan, p_row_hlc);
    -- Si el iPhone ya pasó por aquí, su «¿con qué cuenta?» sobra.
    perform public.web_draft_group_retire(p_draft_id, p_expense_id::text, public.web_personal_has_value(p_fields, 'subcategory_ref'), p_row_hlc);
    v_created := true;
  end if;
  if not v_created then
    perform public.web_personal_apply('inbox_drafts', p_draft_id, 'tombstone', '{}'::jsonb, p_row_hlc);
  end if;
  return jsonb_build_object('op', 'tombstone', 'noop', false, 'draft_id', p_draft_id, 'created', v_created);
end;
$$;

-- ═══ 4 · Permisos ════════════════════════════════════════════════════════════════════════════════════════════════════

do $grants$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'web_draft_group_pending(uuid,text[])', 'web_draft_group_uuid(text)', 'web_draft_group_legs(text)', 'web_draft_group_expense(text,text)',
    'web_draft_group_real(text,text,uuid,jsonb,text)', 'web_draft_group_fields(text,text,numeric,text)',
    'web_draft_group_loan(text,text,numeric,jsonb,text)', 'web_draft_group_retire(uuid,text,boolean,text)',
    'web_draft_group_currency(jsonb)', 'web_draft_group_target(text,text)',
    'web_draft_group_linkable(public.tx_items,numeric,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader, yala_web';
  end loop;
  foreach v_sig in array array[
    'web_draft_group_options(uuid)', 'web_draft_group_account(uuid,uuid,jsonb,jsonb,text)', 'web_draft_group_link(uuid,uuid,jsonb,text)',
    'web_draft_group_classify(uuid,uuid,uuid,text)', 'web_draft_group_settle(uuid,uuid,jsonb,uuid,jsonb,text)',
    'web_draft_group_change(uuid,jsonb,text)', 'web_draft_to_transfer(uuid,text,uuid,uuid,jsonb,uuid,jsonb,jsonb,jsonb,jsonb,text)',
    'web_draft_to_group(uuid,text,uuid,uuid,jsonb,jsonb,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
  end loop;
end $grants$;

-- ═══ 5 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════

do $verify$
declare
  v_f record;
  v_role text;
  v_n int := 0;
begin
  for v_f in select p.oid::regprocedure::text as sig, p.oid, p.proname, p.prosecdef, p.proconfig from pg_proc p
              where p.pronamespace = 'public'::regnamespace and p.proname like 'web\_draft\_%' loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_f.oid, 'EXECUTE') then
        raise exception 'web9_11 verify: % puede ejecutar %', v_role, v_f.sig;
      end if;
    end loop;
    if v_f.proname = any (array['web_draft_group_options', 'web_draft_group_account', 'web_draft_group_link', 'web_draft_group_classify',
         'web_draft_group_settle', 'web_draft_group_change', 'web_draft_to_transfer', 'web_draft_to_group']) then
      v_n := v_n + 1;
      if not v_f.prosecdef or not ('search_path=public' = any (coalesce(v_f.proconfig, array[]::text[]))) then
        raise exception 'web9_11 verify: % no es SECURITY DEFINER o no fija search_path', v_f.sig;
      end if;
      if not has_function_privilege('yala_web', v_f.oid, 'EXECUTE') then
        raise exception 'web9_11 verify: yala_web no puede ejecutar %', v_f.sig;
      end if;
    elsif v_f.proname <> 'web_draft_group_kind' and has_function_privilege('yala_web', v_f.oid, 'EXECUTE') then
      raise exception 'web9_11 verify: yala_web ejecuta el interno %', v_f.sig;
    end if;
  end loop;
  if v_n <> 8 then
    raise exception 'web9_11 verify: hay % operaciones y son 8', v_n;
  end if;
  if not has_table_privilege('yala_web', 'public.inbox_group_drafts', 'SELECT') then
    raise exception 'web9_11 verify: yala_web no lee inbox_group_drafts';
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_table_privilege(v_role, 'public.inbox_group_drafts', 'SELECT') then
      raise exception 'web9_11 verify: % lee inbox_group_drafts', v_role;
    end if;
  end loop;
  raise notice 'web9_11 OK · pendientes de grupo, transferencias y compartir desde la Bandeja de la web';
end $verify$;
