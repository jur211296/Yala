-- Marcha atrás de web9_35_devoluciones_de_gasto. Devuelve `web_personal_apply` y `web_personal_check_tx` a las de web6_01, letra por letra, y
-- borra lo demás. No toca datos: las uniones ya guardadas se quedan y el iPhone las sigue viendo. Idempotente.
--
-- Si alguna de las dos ya no es la de aquí ni la de web6_01, alguien la cambió después: no se toca.

do $$
declare
  v_src text;
begin
  select p.prosrc into v_src from pg_proc p where p.oid = to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)');
  if v_src is null or (md5(v_src) not in ('d1b12f96f6c6040ceaba5b288fae2dd9', 'd46312968d13f0eec34ed4a28f25fecc')) then
    raise exception 'web9_35_rollback: web_personal_apply falta o no es la de web9_35 ni la de web6_01. No se toca.';
  end if;
  select p.prosrc into v_src from pg_proc p where p.oid = to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)');
  if v_src is null or (md5(v_src) not in ('69ce04e79ef939210d6177a1a8527e1c', '87d06608fdc40077154e97deb43958d9')) then
    raise exception 'web9_35_rollback: web_personal_check_tx falta o no es la de web9_35 ni la de web6_01. No se toca.';
  end if;
end $$;

create or replace function public.web_personal_apply(p_entity text, p_sync_id uuid, p_op text, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_row(p_entity, p_sync_id);
  v_hlc text := public.web_personal_hlc_lift(p_row_hlc, public.web_personal_hlc_floor(v_row));
  v_units text[];
  v_fh jsonb := '{}'::jsonb;
  v_unit text;
  v_r jsonb;
begin
  if p_op = 'upsert' then
    v_units := public.web_personal_check_fields(p_entity, p_fields);
    foreach v_unit in array v_units loop
      v_fh := v_fh || jsonb_build_object(v_unit, v_hlc);
    end loop;
    v_r := public.apply_delta(p_entity, p_sync_id, 'upsert', p_fields, v_fh, v_hlc, 1);
  elsif p_op = 'tombstone' then
    v_r := public.apply_delta(p_entity, p_sync_id, 'tombstone', '{}'::jsonb, '{}'::jsonb, v_hlc, 1);
  else
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if coalesce((v_r ->> 'noop')::boolean, false) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return jsonb_build_object('op', p_op, 'sync_id', p_sync_id, 'hlc', v_hlc, 'noop', false);
end;
$$;

create or replace function public.web_personal_check_tx(p_fields jsonb, p_existing jsonb)
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_account jsonb := public.web_personal_field(p_fields, 'account_ref');
begin
  if public.web_personal_touches(p_fields, array['split_expense_id', 'split_group_zone_id', 'split_settlement_id',
       'split_lines_raw', 'subcategory_from_group_id', 'transfer_pair_id', 'balance_adjustment_type']) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if p_existing is not null then
    if p_existing ->> 'split_expense_id' is not null or p_existing ->> 'split_settlement_id' is not null
       or p_existing ->> 'split_group_zone_id' is not null then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    if p_existing ->> 'transfer_pair_id' is not null
       and public.web_personal_touches(p_fields, array['amount', 'account_ref', 'currency_code']) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
  elsif not public.web_personal_has_value(p_fields, 'amount')
        or not public.web_personal_has_value(p_fields, 'currency_code')
        or jsonb_typeof(public.web_personal_field(p_fields, 'date')) is distinct from 'string'
        or not public.web_personal_has_value(p_fields, 'account_ref') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if v_account is not null then
    if jsonb_typeof(v_account) = 'null' or not public.web_personal_ref_ok('accounts', v_account)
       or exists (select 1 from public.accounts a where a.user_id = (select auth.uid())
                    and a.sync_id = (v_account #>> '{}')::uuid and coalesce(a.is_archived, false)) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end if;
  if not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'preferred_currency_code'))
     or not public.web_personal_ref_ok('categories', public.web_personal_field(p_fields, 'category_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_ref_ok('scheduled_payments', public.web_personal_field(p_fields, 'scheduled_payment_ref'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
end;
$$;

drop function if exists public.web_link_refund(uuid, jsonb, uuid, text);
drop function if exists public.web_unlink_refund(uuid, jsonb, text);
drop function if exists public.web_approve_refund_draft(uuid, uuid, jsonb, uuid, jsonb, jsonb, text);
drop function if exists public.web_delete_with_refunds(uuid[], boolean, text);
drop function if exists public.web_refund_contents(uuid[]);
drop function if exists public.web_refund_join(uuid, uuid, jsonb, uuid, text);
drop function if exists public.web_refund_after(jsonb, uuid[], text);
drop function if exists public.web_refund_release(uuid, text, uuid[], text);
drop function if exists public.web_refund_still(uuid, text);
drop function if exists public.web_refund_ordinary(public.tx_items);
drop function if exists public.web_refund_rows(uuid, uuid);
drop function if exists public.web_refund_expense(uuid, text);
drop function if exists public.web_refund_home(uuid);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and (p.proname like 'web\_refund\_%' or p.proname in ('web_link_refund', 'web_unlink_refund',
                'web_approve_refund_draft', 'web_delete_with_refunds') or (p.proname like 'web\_personal\_%' and p.prosrc like '%refund%'))) then
    raise exception 'web9_35_rollback verify: queda algo de web9_35';
  end if;
  raise notice 'web9_35_rollback OK';
end $verify$;
