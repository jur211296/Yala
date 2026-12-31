-- Casos de web9_30 (YAL-893). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`.
\set ON_ERROR_STOP on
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
create function public.t_t(p_n text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = ('bbbbbbbb-0000-0000-0000-0000000000' || p_n)::uuid $$;
create function public.t_saldo(p_acc text) returns numeric language sql security definer as $$ select coalesce(sum(amount), 0) from public.tx_items where account_ref = p_acc::uuid and not deleted $$;
create function public.t_ids() returns text language sql as $$ select string_agg(right(e ->> 'id', 2), ',' order by e ->> 'id') from web_orphan_records() c, jsonb_array_elements(c -> 'tx') e $$;
create function public.t_h() returns text language sql as $$ select web_orphan_records() ->> 'huella' $$;
grant execute on function public.t_expect(text, text), public.t_ok(boolean, text), public.t_t(text), public.t_saldo(text), public.t_ids(), public.t_h() to public;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set H '2026-12-29T17:00:00.000Z-0000-0eb0000000000001'
\set BCP 'aaaaaaaa-0000-0000-0000-000000000001'
\set WISE 'aaaaaaaa-0000-0000-0000-000000000003'
\set VIEJA 'aaaaaaaa-0000-0000-0000-000000000006'
\set SIS 'aaaaaaaa-0000-0000-0000-000000000007'
\set BORRADA 'aaaaaaaa-0000-0000-0000-000000000009'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, deleted, hlc) values
 (:'U', :'BCP', 'BCP', 'PEN', false, false, false, :'H0'), (:'U', :'WISE', 'Wise', 'USD', false, false, false, :'H0'),
 (:'U', :'VIEJA', 'Vieja', 'PEN', true, false, false, :'H0'), (:'U', :'SIS', 'Grupos', 'PEN', false, true, false, :'H0'),
 (:'U', :'BORRADA', 'Borrada', 'PEN', false, false, true, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, balance_adjustment_type, transfer_pair_id, split_expense_id, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000001', 900, 'PEN', '2026-12-01T05:00:00Z', null, 'initial_balance', null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000002', -230, 'PEN', '2026-12-20T05:00:00Z', :'BORRADA', null, null, null, :'H0'),
 -- Una transferencia con BCP, otra con Wise y otra entera sin cuenta.
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000003', -100, 'PEN', '2026-12-11T05:00:00Z', null, 'transfer', 'PAR-1', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000004', 100, 'PEN', '2026-12-11T05:00:00Z', :'BCP', 'transfer', ' par-1 ', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000005', -340, 'PEN', '2026-12-12T05:00:00Z', null, 'transfer', 'PAR-2', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000006', 100, 'USD', '2026-12-12T05:00:00Z', :'WISE', 'transfer', 'PAR-2', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000007', -50, 'PEN', '2026-12-13T05:00:00Z', null, 'transfer', 'PAR-3', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000008', 50, 'PEN', '2026-12-13T05:00:00Z', :'BORRADA', 'transfer', 'PAR-3', null, :'H0'),
 -- No cuentan: uno de un grupo, uno de una cuenta que aún no llegó y uno con su cuenta.
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000009', -60, 'PEN', '2026-12-12T05:00:00Z', null, null, null, 'G1', :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000010', -7, 'PEN', '2026-12-12T05:00:00Z', 'aaaaaaaa-0000-0000-0000-0000000000ff', null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000011', -8, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000012', -20, 'USD', '2026-12-12T05:00:00Z', null, null, null, null, :'H0'),
 (:'V', 'bbbbbbbb-0000-0000-0000-000000000013', -99, 'PEN', '2026-12-12T05:00:00Z', null, null, null, null, :'H0');
\set conv '{"tx_items":{"bbbbbbbb-0000-0000-0000-000000000012":{"amount":"-68.0000","amount_in_preferred_currency":"-68.0000","exchange_rate":"1","preferred_currency_code":"PEN","is_exchange_rate_provisional":false}}}'

-- 1 · Quién puede.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_mcp_reader;
select t_expect('select web_orphan_records()', 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_orphan_inventory('11111111-1111-1111-1111-111111111111', false)$$, 'permission denied%');

-- 2 · Cuáles son.
select t_ok(t_ids() = '01,02,03,05,07,08,12', 'los sin cuenta y los de una cuenta eliminada; ni los de un grupo, ni los de una cuenta que no llegó: ' || t_ids());
select t_ok((select e ->> 'partner_account' = :'BCP' and not (e ->> 'inside')::boolean from web_orphan_records() c, jsonb_array_elements(c -> 'tx') e where e ->> 'id' like '%03'), 'la pareja con cuenta');
select t_ok((select count(*) = 2 from web_orphan_records() c, jsonb_array_elements(c -> 'tx') e where (e ->> 'inside')::boolean), 'la transferencia con las dos patas aquí');

-- 3 · Lo que no se puede, y no deja nada a medias.
select t_expect(format('select web_adopt_orphans(%L, %L, %L, %L)', :'BCP', 'otra', :'conv', :'H'), 'yala_conflict');
select t_expect(format('select web_adopt_orphans(%L, %L, %L, %L)', :'VIEJA', t_h(), :'conv', :'H'), 'yala_not_allowed');
select t_expect(format('select web_adopt_orphans(%L, %L, %L, %L)', :'SIS', t_h(), :'conv', :'H'), 'yala_not_allowed');
select t_expect(format('select web_adopt_orphans(%L, %L, %L, %L)', :'BORRADA', t_h(), :'conv', :'H'), 'yala_not_allowed');
select t_expect(format('select web_adopt_orphans(null, %L, null, %L)', t_h(), :'H'), 'yala_bad_request');
select t_expect(format('select web_adopt_orphans(%L, %L, %L, %L)', :'BCP', t_h(), '{}', :'H'), 'yala_bad_request');
select t_ok(t_ids() = '01,02,03,05,07,08,12' and not (t_t('07')).deleted, 'el fallo no deja nada a medias');

-- 4 · A BCP: 900 − 230 − 340 − 68 llegan, la transferencia con BCP y la que estaba entera aquí se quitan.
select t_ok(r ->> 'moved' = '4' and r ->> 'converted' = '1' and r ->> 'collapsed' = '3', 'cuántos: ' || r::text) from web_adopt_orphans(:'BCP', t_h(), :'conv', :'H') r;
select t_ok(t_saldo(:'BCP') = -8 + 900 - 230 - 340 - 68, 'el saldo de BCP: ' || t_saldo(:'BCP'));
select t_ok((t_t('01')).balance_adjustment_type = 'adjustment', 'el saldo inicial entra como un ajuste');
select t_ok((t_t('12')).currency_code = 'PEN' and (t_t('12')).amount = -68, 'el de dólares, convertido');
select t_ok((t_t('05')).balance_adjustment_type = 'transfer' and (t_t('05')).account_ref = :'BCP' and not (t_t('06')).deleted, 'la transferencia con otra cuenta sigue siéndolo');
select t_ok((t_t('03')).deleted and (t_t('04')).deleted and (t_t('07')).deleted and (t_t('08')).deleted, 'las que quedarían dentro de BCP se quitan enteras');
select t_ok((t_t('09')).account_ref is null and (t_t('13')).account_ref is null and not (t_t('13')).deleted, 'ni lo de un grupo ni lo de otra persona se toca');
select t_ok(jsonb_array_length(web_orphan_records() -> 'tx') = 0, 'ya no queda ninguno');
select t_expect(format('select web_adopt_orphans(%L, %L, null, %L)', :'BCP', t_h(), :'H'), 'yala_conflict');
select 'casos web9_30: TODO VERDE';
