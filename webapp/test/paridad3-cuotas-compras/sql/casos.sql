-- Casos de web9_34 (YAL-916). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`.
\set ON_ERROR_STOP on
create sequence public.t_hs;
create function public.t_h() returns text language sql volatile security definer as
  $$ select '2026-12-31T17:00:00.000Z-' || lpad(nextval('public.t_hs')::text, 4, '0') || '-0eb0000000000001' $$;
create function public.t_expect(p_sql text, p_err text) returns void language plpgsql as $$
begin
  begin execute p_sql;
  exception when others then
    if sqlerrm like p_err then return; end if;
    raise exception 'FALLO: % → «%» (esperaba «%»)', p_sql, sqlerrm, p_err;
  end;
  raise exception 'FALLO: % no falló (esperaba «%»)', p_sql, p_err;
end $$;
create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end $$;
create function public.t_foto(p_acc text) returns text language sql security definer as $$
  select string_agg(coalesce(balance_adjustment_type, '-') || ' ' || amount::numeric(12,2) || coalesce(' ' || installment_count, ''), '; ' order by balance_adjustment_type nulls last, amount)
    from public.tx_items where account_ref = p_acc::uuid and not deleted $$;
create function public.t_intereses(p_acc text) returns text language sql security definer as $$
  select string_agg(local_day::text, ',' order by local_day) from public.tx_items where account_ref = p_acc::uuid and not deleted and meta_ref like 'cuotaInteres:%' $$;
-- Una fila de `p_rows`, con cada columna en su unidad; el dinero, junto.
create function public.t_fila(p_n text, p_kind text, p_op text, p_plano jsonb default null) returns jsonb language sql as $$
  select jsonb_build_object('id', 'bbbbbbbb-0000-0000-0000-0000000000' || p_n, 'kind', p_kind, 'op', p_op) || case when p_plano is null then '{}'::jsonb else jsonb_build_object('fields',
    (select coalesce(jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) filter (where e.key <> 'amount'), '{}'::jsonb) from jsonb_each(p_plano) e)
    || case when p_plano ? 'amount' then jsonb_build_object('money', jsonb_build_object('amount', p_plano ->> 'amount', 'amount_in_preferred_currency', p_plano ->> 'amount',
         'preferred_currency_code', 'PEN', 'exchange_rate', '1', 'is_exchange_rate_provisional', false)) else '{}'::jsonb end) end $$;
create function public.t_parte(p_monto text, p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('amount', p_monto, 'currency_code', 'PEN', 'date', '2026-09-01T17:00:00Z', 'account_ref', 'aaaaaaaa-0000-0000-0000-000000000001', 'installment_count', 6,
    'installment_first_due_date', '2027-01-05T05:00:00Z', 'meta_ref', 'saldoEnCuotas:X:A:120000', 'created_at', '2026-12-31T17:00:00Z') || p_mas $$;
create function public.t_pide(p_antes numeric, p_despues numeric, p_rows jsonb, p_acc text default '01') returns jsonb language sql as $$
  select public.web_split_initial_balance(('aaaaaaaa-0000-0000-0000-0000000000' || p_acc)::uuid, p_antes, p_despues, p_rows, public.t_h()) $$;
grant execute on all functions in schema public to public;
revoke execute on function public.web_split_initial_balance(uuid, numeric, numeric, jsonb, text) from public;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set VISA 'aaaaaaaa-0000-0000-0000-000000000001'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (:'U', :'VISA', 'Visa', 'PEN', false, false, :'H0'), (:'U', 'aaaaaaaa-0000-0000-0000-000000000002', 'Vieja', 'PEN', true, false, :'H0'), (:'V', 'aaaaaaaa-0000-0000-0000-000000000003', 'Ajena', 'PEN', false, false, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, balance_adjustment_type, installment_count, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000001', -2500.10, 'PEN', '2026-09-01T17:00:00Z', :'VISA', 'initial_balance', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000002', -80, 'PEN', '2026-12-05T17:00:00Z', :'VISA', null, 3, :'H0'),
 (:'V', 'bbbbbbbb-0000-0000-0000-000000000003', -900, 'PEN', '2026-09-01T17:00:00Z', 'aaaaaaaa-0000-0000-0000-000000000003', 'initial_balance', null, :'H0');

-- 1 · Quién puede.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role authenticated;
select t_expect($$select t_pide(0, 0, '[]')$$, 'permission denied%');
reset role; set role yala_web;

-- 2 · Pasar una parte: la suma no cambia.
select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', t_parte('-1200.0000')), t_fila('01', 'initial', 'upsert', '{"amount":"-1300.1000","meta_ref":"saldoInicial:A=120000"}')));
select t_ok(t_foto(:'VISA') = 'adjustment -1200.00 6; initial_balance -1300.10; - -80.00 3', 'pasa: ' || t_foto(:'VISA'));

-- 3 · Lo que no se escribe.
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"amount":"-900.0000"}')))$$, 'yala_conflict');
select t_expect($$select t_pide(-2500.00, -2500.00, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"installment_count":3}')))$$, 'yala_conflict');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"amount":"100.0000"}'), t_fila('01', 'initial', 'upsert', '{"amount":"-2600.1000"}')))$$, 'yala_conflict');
select t_expect($$select t_pide(-2500.10, -2510.10, jsonb_build_array(t_fila('11', 'initial', 'upsert', '{"amount":"-10.0000","currency_code":"PEN","date":"2026-09-01T17:00:00Z","account_ref":"aaaaaaaa-0000-0000-0000-000000000001"}')))$$, 'yala_conflict');
select t_expect($$select t_pide(-2500.10, -2500.10, '[]')$$, 'yala_bad_request');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"installment_count":61}')))$$, 'yala_bad_request');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"installment_first_due_date":null}')))$$, 'yala_bad_request');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"balance_adjustment_type":"transfer"}')))$$, 'yala_bad_request');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('01', 'initial', 'upsert', '{"installment_count":3}')))$$, 'yala_bad_request');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('01', 'initial', 'promote', '{"note":"x"}')))$$, 'yala_bad_request');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"account_ref":"aaaaaaaa-0000-0000-0000-000000000002"}')))$$, 'yala_bad_request');
-- Un gasto normal, aunque esté en cuotas, no es una parte.
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('02', 'part', 'delete')))$$, 'yala_not_allowed');
select t_expect($$select t_pide(-2500.10, -2500.10, jsonb_build_array(t_fila('77', 'part', 'delete')))$$, 'yala_not_found');
select t_expect($$select t_pide(0, 0, jsonb_build_array(t_fila('10', 'part', 'delete')), '02')$$, 'yala_not_allowed');
select t_expect($$select t_pide(-900, -900, jsonb_build_array(t_fila('03', 'initial', 'delete')), '03')$$, 'yala_not_found');
select t_ok(t_foto(:'VISA') = 'adjustment -1200.00 6; initial_balance -1300.10; - -80.00 3', 'nada de lo rechazado quedó: ' || t_foto(:'VISA'));

-- 4 · Con algo por descontar que dejó otro teléfono, la suma pasa a la esperada.
select t_pide(-2500.10, -2400.10, jsonb_build_array(t_fila('01', 'initial', 'upsert', '{"amount":"-1200.1000","meta_ref":"saldoInicial:A=120000,B=10000"}')));
-- 5 · Devolver: otra fila en lugar del saldo inicial.
select t_pide(-2400.10, -2400.10, jsonb_build_array(t_fila('10', 'part', 'delete'), t_fila('01', 'initial', 'delete'),
  t_fila('12', 'initial', 'upsert', '{"amount":"-2400.1000","currency_code":"PEN","date":"2026-09-01T17:00:00Z","account_ref":"aaaaaaaa-0000-0000-0000-000000000001","note":"Saldo inicial","meta_ref":"saldoInicial:desempate=7,vA=1,version=9"}')));
select t_ok(t_foto(:'VISA') = 'initial_balance -2400.10; - -80.00 3', 'devuelve: ' || t_foto(:'VISA'));
select t_expect($$select t_pide(-2400.10, -2400.10, jsonb_build_array(t_fila('10', 'part', 'upsert', '{"installment_count":3}')))$$, 'yala_conflict');

-- 6 · Sin saldo inicial, la parte pasa a serlo; con otro vivo, no.
select t_pide(-2400.10, -2400.10, jsonb_build_array(t_fila('12', 'initial', 'upsert', '{"amount":"-1800.1000"}'), t_fila('13', 'part', 'upsert', t_parte('-600.0000'))));
\set soltar '{"note":"Saldo inicial","installment_count":null,"installment_annual_rate":null,"installment_first_due_date":null,"meta_ref":null}'
select t_expect($$select t_pide(-2400.10, -2400.10, jsonb_build_array(t_fila('13', 'part', 'promote', '{"installment_count":null,"installment_first_due_date":null}')))$$, 'yala_conflict');
select t_pide(-2400.10, -600, jsonb_build_array(t_fila('12', 'initial', 'delete')));
select t_expect($$select t_pide(-600, -600, jsonb_build_array(t_fila('13', 'part', 'promote', '{"note":"x"}')))$$, 'yala_bad_request');
select t_pide(-600, -600, jsonb_build_array(t_fila('13', 'part', 'promote', :'soltar')));
select t_ok(t_foto(:'VISA') = 'initial_balance -600.00; - -80.00 3', 'la parte pasa a saldo inicial: ' || t_foto(:'VISA'));
reset role;
select t_ok((select amount from public.tx_items where sync_id = 'bbbbbbbb-0000-0000-0000-000000000003') = -900, 'lo ajeno, intacto');
select 'TODO VERDE';
