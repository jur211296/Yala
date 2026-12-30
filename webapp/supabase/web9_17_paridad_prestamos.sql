-- web9_17_paridad_prestamos (2026-12-30, YAL-856 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web anota un préstamo del banco, lo corrige y lo termina antes de tiempo, como en el iPhone. Hasta
-- ahora la web solo los leía.
--
-- QUÉ HACE. Dos funciones SECURITY DEFINER, solo para `yala_web`. Un préstamo es un pago planificado mensual de gasto con `loan_*`:
--   · `web_save_loan(p_sync_id, p_fields, p_next_due, p_tx_id, p_tx_fields, p_row_hlc)`: lo crea o lo edita. Al crearlo puede
--     llevar el desembolso, un ingreso por lo prestado: los dos o ninguno.
--   · `web_finish_loan(p_sync_id, p_next_due, p_tx_id, p_tx_fields, p_fields, p_drafts, p_row_hlc)`: «Terminar el préstamo». El
--     gasto del pago final, el préstamo apagado y sus pendientes de la Bandeja (`p_drafts`, sus ids) retirados, juntos o nada.
-- `p_next_due` es la próxima fecha que leyó la web (null al crear): si mientras tanto se pagó una cuota, `yala_conflict` y no se
-- escribe nada. Así no se termina dos veces ni con una deuda vieja.
--
-- Eliminarlo no necesita nada nuevo: `web_delete_scheduled_payment` (web6_01) ya lo admite, y sus registros se quedan.
--
-- LO QUE NO SE PUEDE (`yala_not_allowed`): tocar un pago que no es un préstamo, uno de Grupos o una venta. Y (`yala_bad_request`):
-- una columna fuera de la lista, un desembolso que no sea lo prestado, o un pago final mayor que lo prestado.
--
-- `yala_web` recibe EXECUTE de las dos y nada más. Ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01 (no depende de web9_14): primero staging, después producción, antes de desplegar la
-- web. Idempotente. Sin ella la web sigue en pie: los préstamos se leen y se eliminan, y guardar o terminar contesta
-- `escritura_apagada`. Marcha atrás: web9_17_paridad_prestamos_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)') is null then
    raise exception 'web9_17: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if (select count(*) from pg_attribute a where a.attrelid = 'public.scheduled_payments'::regclass and not a.attisdropped
        and a.attname in ('loan_principal', 'loan_annual_rate', 'loan_installment_count', 'loan_first_due_date', 'sale_total')) <> 5 then
    raise exception 'web9_17: faltan las columnas loan_* o sale_total de scheduled_payments. No se toca.';
  end if;
  if not exists (select 1 from pg_attribute a where a.attrelid = 'public.inbox_drafts'::regclass and not a.attisdropped
        and a.attname = 'source_scheduled_payment_ref') then
    raise exception 'web9_17: falta source_scheduled_payment_ref de inbox_drafts. No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (nadie lo ejecuta desde fuera) ══════════════════════════════════════════════════════════════════════

-- El préstamo, vivo, con su candado y con la próxima fecha que leyó la web: dos pestañas van una detrás de la otra.
create or replace function public.web_loan_row(p_sync_id uuid, p_next_due timestamptz)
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
  if v_row ->> 'loan_principal' is null or v_row ->> 'group_zone_id' is not null or v_row ->> 'sale_total' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if (v_row ->> 'next_due_date')::timestamptz is distinct from p_next_due then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return v_row;
end;
$$;

-- Solo las unidades de la lista.
create or replace function public.web_loan_check_units(p_fields jsonb, p_allowed text[])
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

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

create or replace function public.web_save_loan(
  p_sync_id uuid, p_fields jsonb, p_next_due timestamptz, p_tx_id uuid, p_tx_fields jsonb, p_row_hlc text)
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
  v_account public.accounts;
begin
  if v_old is not null then
    v_old := public.web_loan_row(p_sync_id, p_next_due);
  elsif p_next_due is not null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  perform public.web_loan_check_units(p_fields, array['name', 'split', 'currency_code', 'transaction_type', 'account_ref', 'subcategory_ref',
    'is_recurring', 'recurrence_type', 'recurrence_interval', 'next_due_date', 'end_date', 'day_of_month', 'is_active', 'is_variable_amount',
    'payment_category', 'notify_on_due_date', 'notify_days_before', 'skipped_dates_raw', 'created_at', 'loan_principal', 'loan_annual_rate',
    'loan_installment_count', 'loan_first_due_date']);
  perform public.web_personal_check_fields('scheduled_payments', p_fields);

  -- Cómo queda el préstamo: lo guardado con lo que llega encima.
  select coalesce(v_old, '{}'::jsonb) || coalesce(jsonb_object_agg(c.key, c.value), '{}'::jsonb) into v_new
    from jsonb_each(p_fields) u, jsonb_each(u.value) c;
  if not public.web_personal_name_ok(v_new -> 'name', 120)
     or coalesce((v_new ->> 'loan_principal')::numeric, 0) <= 0
     or coalesce((v_new ->> 'loan_annual_rate')::numeric, 0) not between 0 and 10
     or coalesce((v_new ->> 'loan_installment_count')::integer, 0) not between 1 and 360
     or v_new ->> 'loan_first_due_date' is null or v_new ->> 'next_due_date' is null or v_new ->> 'end_date' is null
     or v_new ->> 'transaction_type' is distinct from 'expense'
     or v_new ->> 'recurrence_type' is distinct from 'monthly' or not coalesce((v_new ->> 'is_recurring')::boolean, false)
     or coalesce((v_new ->> 'amount')::numeric, 0) <= 0 or v_new ->> 'split_type' is not null
     or not public.web_personal_currency_ok(v_new -> 'currency_code')
     or not public.web_personal_ref_ok('accounts', v_new -> 'account_ref')
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- La cuenta manda en la moneda. Una archivada, solo si ya era la suya.
  select a.* into v_account from public.accounts a where a.user_id = v_uid and not a.deleted and a.sync_id = (v_new ->> 'account_ref')::uuid;
  if not found or upper(coalesce(v_account.currency_code, '')) <> v_new ->> 'currency_code'
     or (v_account.sync_id is distinct from (v_old ->> 'account_ref')::uuid
         and (coalesce(v_account.is_archived, false) or coalesce(v_account.is_system_account, false))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- El desembolso: solo al crear, un ingreso por lo prestado en la misma cuenta, sin categoría ni enlace al préstamo.
  if p_tx_id is null and p_tx_fields is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if p_tx_id is not null then
    if v_old is not null or public.web_personal_row('tx_items', p_tx_id) is not null then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_loan_check_units(p_tx_fields, array['money', 'currency_code', 'date', 'local_day', 'note', 'account_ref', 'created_at']);
    perform public.web_personal_check_fields('tx_items', p_tx_fields);
    perform public.web_personal_check_tx(p_tx_fields, null);
    if (public.web_personal_field(p_tx_fields, 'amount') #>> '{}')::numeric is distinct from round((v_new ->> 'loan_principal')::numeric, 2)
       or public.web_personal_field(p_tx_fields, 'currency_code') #>> '{}' is distinct from v_new ->> 'currency_code'
       or (public.web_personal_field(p_tx_fields, 'account_ref') #>> '{}')::uuid is distinct from (v_new ->> 'account_ref')::uuid then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end if;

  perform public.web_personal_apply('scheduled_payments', p_sync_id, 'upsert', p_fields, p_row_hlc);
  if p_tx_id is not null then
    perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_tx_fields, p_row_hlc);
  end if;
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false, 'created', v_old is null, 'tx_id', p_tx_id);
end;
$$;

create or replace function public.web_finish_loan(
  p_sync_id uuid, p_next_due timestamptz, p_tx_id uuid, p_tx_fields jsonb, p_fields jsonb, p_drafts jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_loan jsonb;
  v_amount numeric;
  v_id text;
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  v_loan := public.web_loan_row(p_sync_id, p_next_due);
  if p_tx_id is null or public.web_personal_row('tx_items', p_tx_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- El pago final: un gasto de su cuenta y su categoría, enlazado, que no pasa de lo prestado si va en la misma moneda.
  perform public.web_loan_check_units(p_tx_fields, array['money', 'currency_code', 'date', 'local_day', 'note', 'account_ref', 'category_ref',
    'subcategory_ref', 'scheduled_payment_ref', 'created_at']);
  perform public.web_personal_check_fields('tx_items', p_tx_fields);
  perform public.web_personal_check_tx(p_tx_fields, null);
  v_amount := (public.web_personal_field(p_tx_fields, 'amount') #>> '{}')::numeric;
  if v_amount is null or v_amount >= 0
     or (public.web_personal_field(p_tx_fields, 'currency_code') #>> '{}' is not distinct from v_loan ->> 'currency_code'
         and -v_amount > round((v_loan ->> 'loan_principal')::numeric, 2))
     or (public.web_personal_field(p_tx_fields, 'account_ref') #>> '{}')::uuid is distinct from (v_loan ->> 'account_ref')::uuid
     or (public.web_personal_field(p_tx_fields, 'subcategory_ref') #>> '{}')::uuid is distinct from (v_loan ->> 'subcategory_ref')::uuid
     or (public.web_personal_field(p_tx_fields, 'scheduled_payment_ref') #>> '{}')::uuid is distinct from p_sync_id then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Terminado: apagado y con la próxima fecha detrás de la última cuota.
  perform public.web_loan_check_units(p_fields, array['next_due_date', 'is_active', 'last_paid_date']);
  if not (p_fields ?& array['next_due_date', 'is_active', 'last_paid_date']) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_check_fields('scheduled_payments', p_fields);
  if coalesce((public.web_personal_field(p_fields, 'is_active') #>> '{}')::boolean, true)
     or coalesce((public.web_personal_field(p_fields, 'next_due_date') #>> '{}')::timestamptz <= greatest(p_next_due, (v_loan ->> 'end_date')::timestamptz), true)
     or not public.web_personal_has_value(p_fields, 'last_paid_date') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  if jsonb_typeof(p_drafts) is distinct from 'array' or jsonb_array_length(p_drafts) > 200 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_tx_fields, p_row_hlc);
  perform public.web_personal_apply('scheduled_payments', p_sync_id, 'upsert', p_fields, p_row_hlc);
  -- Los pendientes de las cuotas que ya no vienen. Uno unido a otro aviso no se toca: dentro lleva una compra por revisar.
  for v_id in select value from jsonb_array_elements_text(p_drafts) loop
    if v_id is null or v_id !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_row := public.web_personal_row('inbox_drafts', v_id::uuid);
    if v_row is null or (v_row ->> 'source_scheduled_payment_ref')::uuid is distinct from p_sync_id
       or coalesce(v_row ->> 'join_record_raw', '') <> '' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    if coalesce((v_row ->> 'deleted')::boolean, false) or coalesce(v_row ->> 'status_raw', 'pending') <> 'pending' then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    perform public.web_personal_apply('inbox_drafts', v_id::uuid, 'tombstone', null, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false, 'tx_id', p_tx_id);
end;
$$;

-- ═══ 3 · Permisos ═════════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_loan_row(uuid, timestamptz) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_loan_check_units(jsonb, text[]) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_save_loan(uuid, jsonb, timestamptz, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_finish_loan(uuid, timestamptz, uuid, jsonb, jsonb, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_save_loan(uuid, jsonb, timestamptz, uuid, jsonb, text) to yala_web;
grant execute on function public.web_finish_loan(uuid, timestamptz, uuid, jsonb, jsonb, jsonb, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ═══════════════════════════════════════════════════════════════════
do $verify$
declare
  c_ops constant text[] := array['public.web_save_loan(uuid,jsonb,timestamptz,uuid,jsonb,text)',
    'public.web_finish_loan(uuid,timestamptz,uuid,jsonb,jsonb,jsonb,text)'];
  c_common constant text[] := array['public.web_loan_row(uuid,timestamptz)', 'public.web_loan_check_units(jsonb,text[])'];
  v_sig text;
  v_role text;
  v_ok boolean;
begin
  foreach v_sig in array c_ops loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_ok, false) then
      raise exception 'web9_17 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_17 verify: yala_web no puede ejecutar %', v_sig;
    end if;
  end loop;
  foreach v_sig in array c_ops || c_common loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_17 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_common loop
    if has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_17 verify: yala_web puede ejecutar % (es interna)', v_sig;
    end if;
  end loop;
  raise notice 'web9_17 OK · préstamos del banco: guardar y terminar, solo para yala_web';
end $verify$;
