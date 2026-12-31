-- web9_34_paridad_saldo_inicial_cuotas (2026-12-31, YAL-916 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web: pasar a cuotas una parte del saldo inicial de una tarjeta, cambiarla o devolverla.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`:
--   · `web_split_initial_balance(p_account_id, p_before, p_after, p_rows, p_row_hlc)`: escribe juntos el saldo inicial de una cuenta
--     y sus partes en cuotas. Compara lo que sumaban al leerlos y lo que suman al acabar: si el iPhone se adelantó, no escribe nada
--     (`yala_conflict`). Todo pasa por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone.
--
-- `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguna. Ningún permiso de tabla nuevo. El bloque final lo comprueba.
--
-- ERRORES (P0001 con `yala_*`, como web6_01): `yala_not_authorized`, `yala_account_reverting`, `yala_bad_request`,
-- `yala_not_found`, `yala_not_allowed` (cuenta archivada o de sistema, o una fila que no es de esto) y `yala_conflict`.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web7_05: primero staging, después producción. No redefine nada de otra parte. Idempotente.
-- Sin ella, la web sigue: solo esto contesta que aún no está activado. Marcha atrás: web9_34_paridad_saldo_inicial_cuotas_rollback.sql.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array['web_personal_write_guard()', 'web_personal_apply(text,uuid,text,jsonb,text)', 'web_personal_row(text,uuid)',
      'web_personal_check_tx(jsonb,jsonb)', 'web_personal_field(jsonb,text)', 'web_personal_touches(jsonb,text[])',
      'web_onboarding_cols_ok(jsonb,text[])'] loop
    if to_regprocedure('public.' || v_sig) is null then
      raise exception 'web9_34: falta % (web6_01 o web7_05). No se toca.', v_sig;
    end if;
  end loop;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_34: falta el rol yala_web (web3_02). No se toca.';
  end if;
  if (select count(*) from pg_attribute a where a.attrelid = to_regclass('public.tx_items') and not a.attisdropped
        and a.attname in ('installment_count', 'installment_annual_rate', 'installment_first_due_date', 'meta_ref')) <> 4 then
    raise exception 'web9_34: faltan las columnas de cuotas en tx_items. No se toca.';
  end if;
end $$;

-- ═══ 1 · El saldo inicial y sus partes en cuotas ═════════════════════════════════════════════════════════════════════

-- `p_rows` = [{"id", "kind": "initial" | "part", "op": "upsert" | "delete" | "promote", "fields"}], de 1 a 4. Una parte es un ajuste
-- con cuotas; `promote` la convierte en el saldo inicial. `p_before` y `p_after`: lo que sumaban y lo que sumarán todos ellos.
create or replace function public.web_split_initial_balance(p_account_id uuid, p_before numeric, p_after numeric, p_rows jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  c_cols constant text[] := array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'preferred_currency_code', 'exchange_rate',
    'is_exchange_rate_provisional', 'currency_code', 'note', 'category_ref', 'subcategory_ref', 'account_ref', 'created_at',
    'installment_count', 'installment_annual_rate', 'installment_first_due_date', 'meta_ref', 'tag_refs', 'need_override'];
  v_sum numeric;
  v_r jsonb;
  v_id uuid;
  v_old jsonb;
  v_f jsonb;
  v_kind text;
  v_op text;
begin
  if p_account_id is null or p_before is null or p_after is null or jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 4 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- La misma llave que web8_01: poner el saldo inicial y repartirlo a la vez van en fila india.
  perform pg_advisory_xact_lock(hashtextextended('web8_01|saldo|' || v_uid::text || '|' || p_account_id::text, 0));
  if not exists (select 1 from public.accounts a where a.user_id = v_uid and a.sync_id = p_account_id and not a.deleted) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.accounts a where a.user_id = v_uid and a.sync_id = p_account_id
               and (coalesce(a.is_archived, false) or coalesce(a.is_system_account, false))) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(sum(t.amount), 0) into v_sum from public.tx_items t
   where t.user_id = v_uid and t.account_ref = p_account_id and not t.deleted
     and (t.balance_adjustment_type = 'initial_balance' or (t.balance_adjustment_type = 'adjustment' and t.installment_count is not null));

  if abs(v_sum - p_before) >= 0.005 then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  for v_r in select e from jsonb_array_elements(p_rows) e loop
    v_kind := v_r ->> 'kind';
    v_op := v_r ->> 'op';
    if coalesce(v_r ->> 'id', '') !~* '^[0-9a-f-]{36}$' or not (coalesce(v_kind, '') = any (array['initial', 'part']))
       or not (coalesce(v_op, '') = any (array['upsert', 'delete', 'promote'])) or (v_op = 'promote' and v_kind <> 'part') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_id := (v_r ->> 'id')::uuid;
    v_old := public.web_personal_row('tx_items', v_id);
    if v_old is not null then
      -- Solo el saldo inicial de esta cuenta o una parte suya, viva.
      if coalesce((v_old ->> 'deleted')::boolean, false) then
        raise exception 'yala_conflict' using errcode = 'P0001';
      end if;
      if lower(v_old ->> 'account_ref') is distinct from p_account_id::text
         or (v_kind = 'initial' and v_old ->> 'balance_adjustment_type' is distinct from 'initial_balance')
         or (v_kind = 'part' and (v_old ->> 'balance_adjustment_type' is distinct from 'adjustment' or v_old ->> 'installment_count' is null)) then
        raise exception 'yala_not_allowed' using errcode = 'P0001';
      end if;
    end if;
    if v_old is null and v_op <> 'upsert' then
      raise exception 'yala_not_found' using errcode = 'P0001';
    end if;
    if v_op = 'delete' then
      perform public.web_personal_apply('tx_items', v_id, 'tombstone', null, p_row_hlc);
      continue;
    end if;
    v_f := v_r -> 'fields';
    if not public.web_onboarding_cols_ok(v_f, c_cols)
       or (public.web_personal_touches(v_f, array['account_ref'])
           and lower(public.web_personal_field(v_f, 'account_ref') #>> '{}') is distinct from p_account_id::text)
       or (v_kind = 'initial' and public.web_personal_touches(v_f, array['installment_count', 'installment_annual_rate', 'installment_first_due_date']))
       -- Al convertirse en saldo inicial pierde las cuotas y conserva su importe.
       or (v_op = 'promote' and (public.web_personal_touches(v_f, array['amount', 'date', 'currency_code'])
           or public.web_personal_field(v_f, 'installment_count') is distinct from 'null'::jsonb
           or public.web_personal_field(v_f, 'installment_first_due_date') is distinct from 'null'::jsonb))
       or (v_kind = 'part' and v_op = 'upsert' and public.web_personal_touches(v_f, array['installment_count'])
           and coalesce(public.web_personal_field(v_f, 'installment_count') #>> '{}', '') !~ '^([1-9]|[1-5][0-9]|60)$')
       or (v_kind = 'part' and v_op = 'upsert' and (v_old is null or public.web_personal_touches(v_f, array['installment_first_due_date']))
           and coalesce(jsonb_typeof(public.web_personal_field(v_f, 'installment_first_due_date')), '') <> 'string')
       or (v_kind = 'part' and v_old is null and public.web_personal_field(v_f, 'installment_count') is null) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_check_tx(v_f, v_old);
    if v_old is null or v_op = 'promote' then
      v_f := v_f || jsonb_build_object('balance_adjustment_type', jsonb_build_object('balance_adjustment_type',
                                       case when v_kind = 'initial' or v_op = 'promote' then 'initial_balance' else 'adjustment' end));
    end if;
    perform public.web_personal_apply('tx_items', v_id, 'upsert', v_f, p_row_hlc);
  end loop;

  select coalesce(sum(t.amount), 0) into v_sum from public.tx_items t
   where t.user_id = v_uid and t.account_ref = p_account_id and not t.deleted
     and (t.balance_adjustment_type = 'initial_balance' or (t.balance_adjustment_type = 'adjustment' and t.installment_count is not null));
  if abs(v_sum - p_after) >= 0.005
     or (select count(*) from public.tx_items t where t.user_id = v_uid and t.account_ref = p_account_id and not t.deleted
           and t.balance_adjustment_type = 'initial_balance') > 1
     or exists (select 1 from public.tx_items t where t.user_id = v_uid and t.account_ref = p_account_id and not t.deleted
           and t.balance_adjustment_type = 'adjustment' and t.installment_count is not null and t.amount >= 0) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return jsonb_build_object('op', 'upsert', 'noop', false);
end;
$$;

-- ═══ 2 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_split_initial_balance(uuid, numeric, numeric, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_split_initial_balance(uuid, numeric, numeric, jsonb, text) to yala_web;

-- ═══ 3 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_sig constant text := 'public.web_split_initial_balance(uuid,numeric,numeric,jsonb,text)';
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(c_sig);
  if not coalesce(v_ok, false) then
    raise exception 'web9_34 verify: % falta o no es SECURITY DEFINER con search_path fijo', c_sig;
  end if;
  if not has_function_privilege('yala_web', c_sig, 'EXECUTE') then
    raise exception 'web9_34 verify: yala_web no puede ejecutar %', c_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, c_sig, 'EXECUTE') then
      raise exception 'web9_34 verify: % puede ejecutar %', v_role, c_sig;
    end if;
  end loop;
  if has_table_privilege('yala_web', 'public.tx_items', 'INSERT, UPDATE, DELETE') then
    raise exception 'web9_34 verify: yala_web escribe directo en tx_items';
  end if;
  raise notice 'web9_34 OK · el saldo inicial y sus partes en cuotas, solo para yala_web';
end $verify$;
