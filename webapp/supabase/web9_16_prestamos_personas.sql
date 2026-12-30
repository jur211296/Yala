-- web9_16_prestamos_personas (2026-12-30) — YAL-857: préstamos con personas desde Yala web.
--
-- QUÉ GANA LA PERSONA. En la web apunta «Le presté» y «Me prestó», registra un abono y mueve la fecha para devolver. El dinero sale
-- de su cuenta o entra a ella en ese momento, y prestar no cuenta como gasto ni que te devuelvan como ingreso.
--
-- QUÉ HACE.
--   · `web_update_group_loan_date`: la fecha acordada de un préstamo. Solo quien prestó, como la ficha del iPhone.
--   · `web_person_payment_account`: el dinero de un préstamo o de un abono, en tu cuenta, en los dos sentidos. Es
--     `web_group_settlement_account` (web9_13), que solo admite lo que pagas tú, para el grupo de dos con una persona. El registro va
--     SIN `split_settlement_id` y con su marca aprobada (D7 del iPhone): al sincronizar no lo duplica ni vuelve a preguntar.
--   · Dos columnas de `inbox_drafts` en lectura: de qué pago es la marca y qué registro dejó. Con ellas la web sabe qué registros son
--     de un préstamo (`PrestamosEnEstadisticas`).
-- El préstamo en sí lo escribe `web_add_group_settlement` (web3_02), que no cambia: la marca y la fecha son columnas en claro.
--
-- LO CIFRADO. El importe va cifrado y aquí no hay llave: lo trae el Worker por el gateway. La base comprueba lo que lee sin ella.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, DESPUÉS de `qa/cloud/prestamos_2_4_loan_columns.sql` y de web9_13, y ANTES
-- de desplegar el gateway y la web. Sin ella la web no se rompe: mover la fecha dice que no se pudo, el préstamo queda sin su registro
-- y el iPhone pregunta la cuenta, y Estadísticas cuenta como antes lo apuntado desde la Bandeja.
-- Idempotente. Marcha atrás: web9_16_prestamos_personas_rollback.sql, y va antes que la de web9_13. No abre transacción propia.

do $$
begin
  if not exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'split_settlements' and column_name = 'loan_due_date') then
    raise exception 'web9_16: falta prestamos_2_4_loan_columns (qa/cloud). No se toca.';
  end if;
  if to_regprocedure('public.web_group_is_caller(text,text)') is null then
    raise exception 'web9_16: falta web9_13 (paridad de grupos). No se toca.';
  end if;
end $$;

-- ═══ 1 · La fecha para devolver ══════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_update_group_loan_date(p_group_id text, p_sync_id uuid, p_due_date timestamptz, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_from text;
  v_loan boolean;
begin
  perform public.web_group_write_guard(p_group_id);
  if p_sync_id is null or p_due_date not between timestamptz '2000-01-01' and now() + interval '51 years' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('split_settlements|' || p_sync_id::text, 0));
  select s.from_member_key, s.is_loan into v_from, v_loan from public.split_settlements s
   where s.group_id = p_group_id and s.sync_id = p_sync_id and s.deleted = false;
  if v_from is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if not v_loan or not public.web_group_is_caller(p_group_id, v_from) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  perform public.web_group_apply_or_conflict('split_settlements', p_group_id, p_sync_id, 'upsert',
    jsonb_build_object('loan_due_date', jsonb_build_object('loan_due_date', p_due_date)),
    jsonb_build_object('loan_due_date', p_row_hlc), null, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false);
end;
$$;

-- ═══ 2 · El dinero, en tu cuenta ═════════════════════════════════════════════════════════════════════════════════════

-- `p_cols`: cómo se ve la marca. Pagas tú: sale (negativo). Te pagan: entra (positivo). Repetirlo no crea otro: `already`.
create or replace function public.web_person_payment_account(
  p_group_id text, p_settlement_id uuid, p_tx_id uuid, p_fields jsonb, p_mark_id uuid, p_cols jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_from text;
  v_to text;
  v_currency text;
  v_confirmed boolean;
  v_pays boolean;
  v_amount numeric;
  v_id uuid;
begin
  perform public.web_personal_write_guard();
  if p_settlement_id is null or not public.is_group_writer(p_group_id)
     or not exists (select 1 from public.split_groups g where g.group_id = p_group_id and g.is_person) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended((select auth.uid())::text || lower(p_settlement_id::text), 0));
  select s.from_member_key, s.to_member_key, upper(s.currency_code), coalesce(s.is_confirmed, false) into v_from, v_to, v_currency, v_confirmed
    from public.split_settlements s
   where s.group_id = p_group_id and s.sync_id = p_settlement_id and s.deleted = false;
  if v_from is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  v_pays := public.web_group_is_caller(p_group_id, v_from);
  if not v_confirmed or not (v_pays or public.web_group_is_caller(p_group_id, v_to)) then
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
  if v_amount is null or v_amount = 0 or (v_amount < 0) is distinct from v_pays
     or abs((p_cols ->> 'amount')::numeric - v_amount) > 0.005 is distinct from false
     or public.web_personal_touches(p_fields, array['split_total_amount', 'split_type', 'split_my_value', 'split_divisor'])
     or upper(public.web_personal_field(p_fields, 'currency_code') #>> '{}') is distinct from v_currency
     or (p_cols ->> 'account_ref')::uuid is distinct from (public.web_personal_field(p_fields, 'account_ref') #>> '{}')::uuid
     or not exists (select 1 from public.accounts a where a.user_id = (select auth.uid()) and a.sync_id = (p_cols ->> 'account_ref')::uuid
                     and a.deleted = false and not coalesce(a.is_system_account, false) and upper(a.currency_code) = v_currency) then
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

-- ═══ 3 · Permisos y verificación ═════════════════════════════════════════════════════════════════════════════════════

grant select (split_settlement_id, approved_transaction_ref) on public.inbox_drafts to yala_mcp_reader;

do $grants$
declare
  v_sig text;
  v_f regprocedure;
  v_role text;
begin
  foreach v_sig in array array['web_update_group_loan_date(text,uuid,timestamptz,text)', 'web_person_payment_account(text,uuid,uuid,jsonb,uuid,jsonb,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
    v_f := ('public.' || v_sig)::regprocedure;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_f, 'EXECUTE') then
        raise exception 'web9_16 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
    if not has_function_privilege('yala_web', v_f, 'EXECUTE')
       or not exists (select 1 from pg_proc p where p.oid = v_f and p.prosecdef and array_to_string(p.proconfig, '|') like '%search_path=public%') then
      raise exception 'web9_16 verify: % sin permiso para yala_web, sin SECURITY DEFINER o sin search_path', v_sig;
    end if;
  end loop;
  if not has_column_privilege('yala_web', 'public.inbox_drafts', 'approved_transaction_ref', 'SELECT') then
    raise exception 'web9_16 verify: la web no lee de qué registro es la marca de un pago';
  end if;
  raise notice 'web9_16 OK · préstamos con personas desde la web';
end $grants$;
