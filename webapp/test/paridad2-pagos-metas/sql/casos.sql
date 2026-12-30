-- Casos de web9_12. Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase.
\set ON_ERROR_STOP on
create function public.t_expect(p_sql text, p_err text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    if sqlerrm like p_err then return; end if;
    raise exception 'FALLO: % → «%» (esperaba «%»)', p_sql, sqlerrm, p_err;
  end;
  raise exception 'FALLO: % no falló (esperaba «%»)', p_sql, p_err;
end $$;
create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end $$;
-- Leer la tabla entera desde el rol de la web, solo para comprobar.
create function public.t_d(p_id text) returns public.inbox_drafts language sql security definer as $$ select * from public.inbox_drafts where sync_id = p_id::uuid $$;
create function public.t_p(p_id text) returns public.scheduled_payments language sql security definer as $$ select * from public.scheduled_payments where sync_id = p_id::uuid $$;
create function public.t_t(p_id text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = p_id::uuid $$;
grant execute on function public.t_expect(text, text), public.t_ok(boolean, text), public.t_d(text), public.t_p(text), public.t_t(text) to public;

create function public.t_a(p_id text) returns public.accounts language sql security definer as $$ select * from public.accounts where sync_id = p_id::uuid $$;
create function public.t_g(p_id text) returns public.savings_goals language sql security definer as $$ select * from public.savings_goals where sync_id = p_id::uuid $$;
grant execute on function public.t_a(text), public.t_g(text) to public;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set H '2026-12-30T17:00:00.000Z-0000-0eb0000000000001'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, hlc) values (:'U', 'aaaaaaaa-0000-0000-0000-00000000000a', 'BCP', 'PEN', false, :'H0');
insert into public.categories (user_id, sync_id, name, hlc) values (:'U', 'cccccccc-0000-0000-0000-000000000001', 'Casa', :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (:'U', 'dddddddd-0000-0000-0000-000000000001', 'Luz', 'cccccccc-0000-0000-0000-000000000001', :'H0');
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, transaction_type, is_recurring, recurrence_type, recurrence_interval, next_due_date, is_active, group_zone_id, hlc) values
 (:'U', '99999999-0000-0000-0000-000000000001', 'Luz', 120, 'PEN', 'expense', true, 'monthly', 1, '2026-12-30T05:00:00Z', true, null, :'H0'),
 (:'U', '99999999-0000-0000-0000-000000000002', 'Sueldo', 3000, 'PEN', 'income', true, 'monthly', 1, '2026-12-30T05:00:00Z', true, null, :'H0'),
 (:'U', '99999999-0000-0000-0000-000000000003', 'En pausa', 10, 'PEN', 'expense', true, 'monthly', 1, '2026-12-30T05:00:00Z', false, null, :'H0'),
 (:'U', '99999999-0000-0000-0000-000000000004', 'De un grupo', 10, 'PEN', 'expense', true, 'monthly', 1, '2026-12-30T05:00:00Z', true, 'SplitGroup-1', :'H0'),
 (:'V', '99999999-0000-0000-0000-000000000005', 'De otra persona', 10, 'PEN', 'expense', true, 'monthly', 1, '2026-12-30T05:00:00Z', true, null, :'H0');
\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set luz '{"note":"Luz","amount":"-120.0000","date":"2026-12-30T05:00:00.000Z","account_ref":"aaaaaaaa-0000-0000-0000-00000000000a","subcategory_ref":"dddddddd-0000-0000-0000-000000000001","tag_refs":[],"source_type_raw":"scheduledPayment","evidence":null,"confidence_amount":"1.0","confidence_date":"1.0","confidence_merchant":"1.0","confidence_subcategory":"1.0","needs_user_input":[]}'
\set D1 'ffffffff-0000-0000-0000-000000000001'
\set D2 'ffffffff-0000-0000-0000-000000000002'
\set LUZ '99999999-0000-0000-0000-000000000001'
\set SUELDO '99999999-0000-0000-0000-000000000002'
select set_config('request.jwt.claims', :'web', false);

-- 1 · Quién ejecuta.
set role yala_mcp_reader;
select t_expect($$select web_new_payment_draft('ffffffff-0000-0000-0000-000000000001', '99999999-0000-0000-0000-000000000001', '{}', 'x')$$, 'permission denied%');
reset role; set role yala_web;

-- 2 · El pendiente de un pago que vence hoy (PAGO-53).
select t_ok((web_new_payment_draft(:'D1', :'LUZ', :'luz', :'H') ->> 'noop') = 'false', 'se crea');
select t_ok((select status_raw = 'pending' and source_scheduled_payment_ref = :'LUZ' and amount = -120 and note = 'Luz' and date = '2026-12-30T05:00:00Z' and created_at is not null and confidence_amount = '1.0' from t_d(:'D1')), 'como el del iPhone');
select t_ok((select payment_ref = :'LUZ' and status_raw = 'pending' from inbox_draft_links where sync_id = :'D1'), 'la Bandeja lo ve con su pago');
select t_ok((web_new_payment_draft(:'D2', :'LUZ', :'luz', :'H') ->> 'reason') = 'exists', 'con uno pendiente no se crea otro');
select t_ok((select sync_id is null from t_d(:'D2')), 'y no queda nada del segundo');
select t_ok((web_new_payment_draft(:'D2', :'SUELDO', :'luz'::jsonb || '{"amount":"3000.0000","note":"Sueldo"}', :'H') ->> 'noop') = 'false', 'un ingreso, en positivo');

-- 3 · Lo que no se puede.
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', :'D1', :'LUZ', :'luz', :'H'), 'yala_bad_request');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), '99999999-0000-0000-0000-000000000003', :'luz', :'H'), 'yala_not_allowed');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), '99999999-0000-0000-0000-000000000004', :'luz', :'H'), 'yala_not_allowed');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), '99999999-0000-0000-0000-000000000005', :'luz', :'H'), 'yala_not_found');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), :'SUELDO', :'luz', :'H'), 'yala_bad_request');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), :'LUZ', :'luz'::jsonb || '{"source_type_raw":"groupExpense"}', :'H'), 'yala_bad_request');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), :'LUZ', :'luz'::jsonb || '{"raw_text":"x"}', :'H'), 'yala_bad_request');
select t_expect(format('select web_new_payment_draft(%L, %L, %L, %L)', gen_random_uuid(), :'LUZ', :'luz'::jsonb || '{"account_ref":"aaaaaaaa-0000-0000-0000-0000000000ff"}', :'H'), 'yala_bad_request');

-- 4 · Descartarlo al saltar la fecha: con el pago vivo hay que decir cómo está.
\set como '{"id":"99999999-0000-0000-0000-000000000001","expect":{"last_paid_date":null,"next_due_date":"2026-12-30T05:00:00Z","is_active":true,"skipped_dates_raw":["2026-12-30"]},"set":{}}'
select t_ok(web_upsert_scheduled_payment(:'LUZ', '{"skipped_dates_raw":{"skipped_dates_raw":["2026-12-30"]}}', :'H') is not null, 'saltar');
select t_expect(format('select web_discard_linked_draft(%L, null, null, %L)', :'D1', :'H'), 'yala_bad_request');
select t_ok(web_discard_linked_draft(:'D1', null, :'como', :'H') is not null and (select status_raw = 'rejected' from t_d(:'D1')), 'se descarta');
select t_ok((select next_due_date = '2026-12-30T05:00:00Z' and skipped_dates_raw = '{2026-12-30}' from t_p(:'LUZ')), 'y el pago queda como estaba');

-- 5 · Lo que YAL-851 escribe por las funciones de web6_01.
\set money '{"amount":"-800.0000","amount_in_preferred_currency":"-800.0000","exchange_rate":"1.00000000","preferred_currency_code":"PEN","is_exchange_rate_provisional":false}'
select t_ok(web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', jsonb_build_object('money', :'money'::jsonb, 'currency_code', '{"currency_code":"PEN"}'::jsonb, 'date', '{"date":"2026-12-30T17:00:00.000Z"}'::jsonb,
  'account_ref', '{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"}'::jsonb, 'meta_ref', '{"meta_ref":"uso:88888888-0000-0000-0000-000000000001"}'::jsonb), :'H') is not null, 'un gasto de una meta, sin categoría');
select t_ok((select meta_ref = 'uso:88888888-0000-0000-0000-000000000001' and subcategory_ref is null from t_t('bbbbbbbb-0000-0000-0000-000000000001')), 'con su marca');
select t_ok(web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"scheduled_payment_ref":{"scheduled_payment_ref":"99999999-0000-0000-0000-000000000001"}}', :'H') is not null, 'enlazar un registro');
select t_ok(web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"scheduled_payment_ref":{"scheduled_payment_ref":null}}', :'H') is not null and (select scheduled_payment_ref is null from t_t('bbbbbbbb-0000-0000-0000-000000000001')), 'y soltarlo');
select t_ok(web_upsert_account('aaaaaaaa-0000-0000-0000-00000000000a', '{"annual_yield_rate":{"annual_yield_rate":"0.04500000"},"term_deposit_maturity":{"term_deposit_maturity":"2027-06-30T05:00:00.000Z"}}', :'H') is not null, 'la TREA');
select t_ok((select annual_yield_rate = 0.045 and term_deposit_maturity = '2027-06-30T05:00:00Z' from t_a('aaaaaaaa-0000-0000-0000-00000000000a')), 'guardada');
select t_ok(web_upsert_savings_goal('88888888-0000-0000-0000-000000000001', '{"name":{"name":"Viaje"},"target_amount":{"target_amount":"5000.0000"},"initial_allocations_raw":{"initial_allocations_raw":"{\"AAAAAAAA-0000-0000-0000-00000000000A\":300000}"}}', :'H') is not null, 'una meta que empieza con dinero');
select t_ok((select initial_allocations_raw = '{"AAAAAAAA-0000-0000-0000-00000000000A":300000}' from t_g('88888888-0000-0000-0000-000000000001')), 'con su reparto');
reset role;
\echo TODO VERDE
