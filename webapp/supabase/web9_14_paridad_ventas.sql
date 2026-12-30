-- web9_14_paridad_ventas (2026-12-30, YAL-855 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web vende algo en cuotas, le cobra una cuota o una parte y corrige o borra la venta, como en el
-- iPhone. Hasta ahora la web solo las leía.
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`. Una venta es un pago planificado de ingreso con `sale_*`, y lo
-- cobrado, sus registros enlazados (`VentaCuotasService` de la app):
--   · `web_save_sale(p_sync_id, p_fields, p_collected, p_drafts, p_row_hlc)`: crea o edita la venta.
--   · `web_collect_sale(p_sync_id, p_tx_id, p_tx_fields, p_fields, p_collected, p_drafts, p_row_hlc)`: «Cobré» y «Una parte». El
--     registro del cobro y la cuota que toca, juntos o nada.
--   · `web_delete_sale(p_sync_id, p_with_collected, p_row_hlc)`: borra la venta; lo cobrado se va con ella o se queda sin enlace.
-- `p_collected` es lo cobrado que leyó la web: si mientras tanto entró otro cobro, `yala_conflict` y no se escribe nada.
-- `p_drafts` son los pendientes de la Bandeja que siguen a la venta: `[{"id", "amount"}]`; con `amount` null, se retira.
--
-- LO QUE NO SE PUEDE (`yala_not_allowed`): tocar un pago que no es una venta, uno de Grupos o un préstamo; vender a alguien que no
-- está en tus Personas. Y (`yala_bad_request`): una columna fuera de la lista, cobrar más de lo que falta, un total por debajo de
-- lo cobrado, o cambiar de moneda con algo cobrado.
--
-- `yala_web` recibe EXECUTE de las tres y nada más. Ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01, web9_01 y las tablas de Grupos: primero staging, después producción, antes de
-- desplegar la web. Idempotente. Sin ella la web sigue en pie: las ventas se leen y guardar contesta `escritura_apagada`. Marcha
-- atrás: web9_14_paridad_ventas_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)') is null then
    raise exception 'web9_14: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_inbox_write(uuid,jsonb,text)') is null then
    raise exception 'web9_14: falta web9_01 (web_inbox_*). No se toca.';
  end if;
  if to_regclass('public.split_groups') is null or to_regclass('public.group_members') is null then
    raise exception 'web9_14: faltan las tablas de Grupos. No se toca.';
  end if;
  if (select count(*) from pg_attribute a where a.attrelid = 'public.scheduled_payments'::regclass and not a.attisdropped
        and a.attname in ('sale_total', 'sale_installment_count', 'sale_first_due_date', 'sale_counts_as', 'sale_person_zone_id')) <> 5 then
    raise exception 'web9_14: faltan las columnas sale_* de scheduled_payments. No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (nadie lo ejecuta desde fuera) ══════════════════════════════════════════════════════════════════════

-- La venta, viva y con su candado: dos pestañas que cobran a la vez van una detrás de la otra.
create or replace function public.web_sale_row(p_sync_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_existing('scheduled_payments', p_sync_id);
begin
  if v_row is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_row ->> 'sale_total' is null or v_row ->> 'group_zone_id' is not null or v_row ->> 'loan_principal' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return v_row;
end;
$$;

-- Lo cobrado: la suma de sus registros de ingreso, como `VentaCuotasService.venta(of:)`.
create or replace function public.web_sale_collected(p_sync_id uuid)
returns numeric
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(sum(greatest(0, round(t.amount, 2))), 0) from public.tx_items t
   where t.user_id = (select auth.uid()) and not t.deleted and t.scheduled_payment_ref = p_sync_id
$$;

-- Solo las unidades de la lista.
create or replace function public.web_sale_check_units(p_fields jsonb, p_allowed text[])
returns void
language plpgsql
immutable
set search_path = public
as $$
begin
  if jsonb_typeof(p_fields) is distinct from 'object'
     or exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (p_allowed))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
end;
$$;

-- Los pendientes de la Bandeja de esta venta: con importe, piden eso; sin él, se retiran. Los unidos a otro no se tocan.
create or replace function public.web_sale_move_drafts(p_sync_id uuid, p_drafts jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v jsonb;
  v_row jsonb;
begin
  if jsonb_typeof(p_drafts) is distinct from 'array' or jsonb_array_length(p_drafts) > 200 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  for v in select value from jsonb_array_elements(p_drafts) loop
    if jsonb_typeof(v) <> 'object' or not (v ? 'amount')
       or coalesce(v ->> 'id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or (v ->> 'amount' is not null and v ->> 'amount' !~ '^[0-9]{1,13}(\.[0-9]{1,8})?$') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_row := public.web_personal_row('inbox_drafts', (v ->> 'id')::uuid);
    if v_row is null or (v_row ->> 'source_scheduled_payment_ref')::uuid is distinct from p_sync_id
       or coalesce(v_row ->> 'join_record_raw', '') <> '' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    if coalesce((v_row ->> 'deleted')::boolean, false) or coalesce(v_row ->> 'status_raw', 'pending') <> 'pending' then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    if v ->> 'amount' is null then
      perform public.web_personal_apply('inbox_drafts', (v ->> 'id')::uuid, 'tombstone', null, p_row_hlc);
    else
      perform public.web_inbox_write((v ->> 'id')::uuid, jsonb_build_object('amount', v -> 'amount'), p_row_hlc);
    end if;
  end loop;
end;
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

create or replace function public.web_save_sale(p_sync_id uuid, p_fields jsonb, p_collected numeric, p_drafts jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_old jsonb := public.web_personal_existing('scheduled_payments', p_sync_id);
  v_new jsonb;
  v_collected numeric;
  v_account public.accounts;
begin
  if v_old is not null then
    v_old := public.web_sale_row(p_sync_id);
  end if;
  perform public.web_sale_check_units(p_fields, array['name', 'note', 'split', 'currency_code', 'transaction_type', 'account_ref', 'subcategory_ref',
    'is_recurring', 'recurrence_type', 'recurrence_interval', 'next_due_date', 'end_date', 'day_of_month', 'selected_weekdays', 'yearly_month',
    'yearly_day', 'is_active', 'is_variable_amount', 'payment_category', 'notify_on_due_date', 'notify_days_before', 'last_paid_date',
    'skipped_dates_raw', 'created_at', 'sale_total', 'sale_installment_count', 'sale_first_due_date', 'sale_counts_as', 'sale_person_zone_id']);
  perform public.web_personal_check_fields('scheduled_payments', p_fields);
  v_collected := public.web_sale_collected(p_sync_id);
  if v_collected is distinct from round(p_collected, 2) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  -- Cómo queda la venta: lo guardado con lo que llega encima.
  select coalesce(v_old, '{}'::jsonb) || coalesce(jsonb_object_agg(c.key, c.value), '{}'::jsonb) into v_new
    from jsonb_each(p_fields) u, jsonb_each(u.value) c;
  if not public.web_personal_name_ok(v_new -> 'name', 120)
     or coalesce((v_new ->> 'sale_total')::numeric, 0) <= 0 or (v_new ->> 'sale_total')::numeric < v_collected
     or coalesce((v_new ->> 'sale_installment_count')::integer, 0) not between 2 and 60
     or v_new ->> 'sale_first_due_date' is null or v_new ->> 'next_due_date' is null
     or coalesce(v_new ->> 'sale_counts_as', 'repayment') <> 'repayment'
     or v_new ->> 'transaction_type' is distinct from 'income'
     or v_new ->> 'recurrence_type' is distinct from 'monthly' or not coalesce((v_new ->> 'is_recurring')::boolean, false)
     or coalesce((v_new ->> 'amount')::numeric, 0) <= 0 or v_new ->> 'split_type' is not null
     or not public.web_personal_currency_ok(v_new -> 'currency_code')
     or not public.web_personal_ref_ok('accounts', v_new -> 'account_ref')
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- La cuenta manda en la moneda; con algo cobrado, la moneda ya no cambia (lo cobrado se suma en ella).
  select a.* into v_account from public.accounts a where a.user_id = v_uid and not a.deleted and a.sync_id = (v_new ->> 'account_ref')::uuid;
  if not found or upper(coalesce(v_account.currency_code, '')) <> v_new ->> 'currency_code'
     or (v_account.sync_id is distinct from (v_old ->> 'account_ref')::uuid
         and (coalesce(v_account.is_archived, false) or coalesce(v_account.is_system_account, false)))
     or (v_collected > 0 and v_new ->> 'currency_code' is distinct from v_old ->> 'currency_code') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Quien te compró: una de tus Personas (el grupo de dos). El que ya estaba se queda aunque lo hayas archivado.
  if v_new ->> 'sale_person_zone_id' is not null and v_new ->> 'sale_person_zone_id' is distinct from v_old ->> 'sale_person_zone_id'
     and not exists (select 1 from public.split_groups g join public.group_members m on m.group_id = g.group_id
                      where g.group_id = v_new ->> 'sale_person_zone_id' and coalesce(g.is_person, false) and not g.deleted
                        and m.user_id = v_uid and m.status = 'active' and not m.deleted) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;

  perform public.web_personal_apply('scheduled_payments', p_sync_id, 'upsert', p_fields, p_row_hlc);
  perform public.web_sale_move_drafts(p_sync_id, p_drafts, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false, 'created', v_old is null);
end;
$$;

create or replace function public.web_collect_sale(
  p_sync_id uuid, p_tx_id uuid, p_tx_fields jsonb, p_fields jsonb, p_collected numeric, p_drafts jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_sale jsonb;
  v_collected numeric;
  v_amount numeric;
begin
  perform public.web_personal_write_guard();
  v_sale := public.web_sale_row(p_sync_id);
  if p_tx_id is null or public.web_personal_row('tx_items', p_tx_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_collected := public.web_sale_collected(p_sync_id);
  if v_collected is distinct from round(p_collected, 2) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  perform public.web_sale_check_units(p_tx_fields, array['money', 'currency_code', 'date', 'local_day', 'note', 'account_ref', 'category_ref',
    'subcategory_ref', 'scheduled_payment_ref', 'created_at']);
  perform public.web_personal_check_fields('tx_items', p_tx_fields);
  perform public.web_personal_check_tx(p_tx_fields, null);
  v_amount := (public.web_personal_field(p_tx_fields, 'amount') #>> '{}')::numeric;
  if v_amount <= 0 or v_amount <> round(v_amount, 2) or v_collected + v_amount > round((v_sale ->> 'sale_total')::numeric, 2)
     or public.web_personal_field(p_tx_fields, 'currency_code') #>> '{}' is distinct from v_sale ->> 'currency_code'
     or (public.web_personal_field(p_tx_fields, 'account_ref') #>> '{}')::uuid is distinct from (v_sale ->> 'account_ref')::uuid
     or (public.web_personal_has_value(p_tx_fields, 'subcategory_ref')
         and (public.web_personal_field(p_tx_fields, 'subcategory_ref') #>> '{}')::uuid is distinct from (v_sale ->> 'subcategory_ref')::uuid)
     or (public.web_personal_field(p_tx_fields, 'scheduled_payment_ref') #>> '{}')::uuid is distinct from p_sync_id then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- La cuota que toca después de este cobro.
  perform public.web_sale_check_units(p_fields, array['split', 'next_due_date', 'end_date', 'is_active', 'last_paid_date']);
  if not (p_fields ?& array['split', 'next_due_date', 'is_active'])
     or coalesce((public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric, 0) <= 0
     or public.web_personal_has_value(p_fields, 'split_type')
     or not public.web_personal_has_value(p_fields, 'next_due_date') or not public.web_personal_has_value(p_fields, 'is_active') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_tx_fields, p_row_hlc);
  perform public.web_personal_apply('scheduled_payments', p_sync_id, 'upsert', p_fields, p_row_hlc);
  perform public.web_sale_move_drafts(p_sync_id, p_drafts, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false, 'tx_id', p_tx_id);
end;
$$;

create or replace function public.web_delete_sale(p_sync_id uuid, p_with_collected boolean, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_id uuid;
  v_loose boolean;
  v_n integer := 0;
begin
  perform public.web_sale_row(p_sync_id);
  if p_with_collected is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  for v_id, v_loose in
    select t.sync_id, t.transfer_pair_id is not null or t.split_expense_id is not null or t.split_settlement_id is not null
      from public.tx_items t where t.user_id = v_uid and not t.deleted and t.scheduled_payment_ref = p_sync_id order by t.sync_id
  loop
    -- Una transferencia o uno de Grupos no se borra desde aquí (dejaría coja a su pareja): solo pierde el enlace.
    if p_with_collected and not v_loose then
      perform public.web_personal_apply('tx_items', v_id, 'tombstone', null, p_row_hlc);
    else
      perform public.web_personal_apply('tx_items', v_id, 'upsert',
        jsonb_build_object('scheduled_payment_ref', jsonb_build_object('scheduled_payment_ref', null)), p_row_hlc);
    end if;
    v_n := v_n + 1;
  end loop;
  for v_id in
    select d.sync_id from public.inbox_drafts d
     where d.user_id = v_uid and not d.deleted and d.status_raw = 'pending' and d.source_scheduled_payment_ref = p_sync_id
       and coalesce(d.join_record_raw, '') = '' order by d.sync_id
  loop
    perform public.web_personal_apply('inbox_drafts', v_id, 'tombstone', null, p_row_hlc);
  end loop;
  perform public.web_personal_apply('scheduled_payments', p_sync_id, 'tombstone', null, p_row_hlc);
  return jsonb_build_object('op', 'tombstone', 'sync_id', p_sync_id, 'noop', false, 'collected', v_n);
end;
$$;

-- ═══ 3 · Permisos ═════════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_sale_row(uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_sale_collected(uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_sale_check_units(jsonb, text[]) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_sale_move_drafts(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_save_sale(uuid, jsonb, numeric, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_collect_sale(uuid, uuid, jsonb, jsonb, numeric, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_sale(uuid, boolean, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_save_sale(uuid, jsonb, numeric, jsonb, text) to yala_web;
grant execute on function public.web_collect_sale(uuid, uuid, jsonb, jsonb, numeric, jsonb, text) to yala_web;
grant execute on function public.web_delete_sale(uuid, boolean, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ═══════════════════════════════════════════════════════════════════
do $verify$
declare
  c_ops constant text[] := array['public.web_save_sale(uuid,jsonb,numeric,jsonb,text)',
    'public.web_collect_sale(uuid,uuid,jsonb,jsonb,numeric,jsonb,text)', 'public.web_delete_sale(uuid,boolean,text)'];
  c_common constant text[] := array['public.web_sale_row(uuid)', 'public.web_sale_collected(uuid)', 'public.web_sale_check_units(jsonb,text[])',
    'public.web_sale_move_drafts(uuid,jsonb,text)'];
  v_sig text;
  v_role text;
  v_ok boolean;
begin
  foreach v_sig in array c_ops loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_ok, false) then
      raise exception 'web9_14 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_14 verify: yala_web no puede ejecutar %', v_sig;
    end if;
  end loop;
  foreach v_sig in array c_ops || c_common loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_14 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_common loop
    if has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_14 verify: yala_web puede ejecutar % (es interna)', v_sig;
    end if;
  end loop;
  raise notice 'web9_14 OK · ventas en cuotas: guardar, cobrar y borrar, solo para yala_web';
end $verify$;
