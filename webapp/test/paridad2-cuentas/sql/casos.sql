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
-- Leer desde el rol de la web, solo para comprobar.
create function public.t_t(p_id text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = p_id::uuid $$;
create function public.t_a(p_id text) returns public.accounts language sql security definer as $$ select * from public.accounts where sync_id = p_id::uuid $$;
create function public.t_d(p_id text) returns public.inbox_drafts language sql security definer as $$ select * from public.inbox_drafts where sync_id = p_id::uuid $$;
create function public.t_s(p_id text) returns public.scheduled_payments language sql security definer as $$ select * from public.scheduled_payments where sync_id = p_id::uuid $$;
create function public.t_f(p_id text) returns public.favorite_payments language sql security definer as $$ select * from public.favorite_payments where sync_id = p_id::uuid $$;
create function public.t_b(p_id text) returns public.budgets language sql security definer as $$ select * from public.budgets where sync_id = p_id::uuid $$;
create function public.t_saldo(p_acc text) returns numeric language sql security definer as $$ select coalesce(sum(amount), 0) from public.tx_items where account_ref = p_acc::uuid and not deleted $$;
create function public.t_h(p_acc text) returns text language sql as $$ select web_account_contents(p_acc::uuid) ->> 'huella' $$;
-- Un registro nuevo, empaquetado.
create function public.t_campos(p_acc text, p_amount numeric, p_cur text, p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount::text, 'amount_in_preferred_currency', p_amount::text, 'exchange_rate', '1',
      'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false), 'currency_code', jsonb_build_object('currency_code', p_cur),
    'date', '{"date":"2026-12-29T17:00:00.000Z"}'::jsonb, 'account_ref', jsonb_build_object('account_ref', p_acc)) || p_extra $$;
create function public.t_conv(p_amount text) returns jsonb language sql as $$
  select jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'USD', 'is_exchange_rate_provisional', false) $$;
grant execute on all functions in schema public to postgres;
do $$ declare f text; begin
  foreach f in array array['t_expect(text,text)','t_ok(boolean,text)','t_t(text)','t_a(text)','t_d(text)','t_s(text)','t_f(text)','t_b(text)','t_saldo(text)','t_h(text)','t_campos(text,numeric,text,jsonb)','t_conv(text)'] loop
    execute 'grant execute on function public.' || f || ' to public'; end loop; end $$;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set H '2026-12-29T17:00:00.000Z-0000-0eb0000000000001'
-- Cuentas: BCP (soles), Efectivo (soles), Wise (dólares), Visa (tarjeta) con su línea en dólares, Vieja (archivada), Sistema.
\set BCP 'aaaaaaaa-0000-0000-0000-000000000001'
\set EFE 'aaaaaaaa-0000-0000-0000-000000000002'
\set WISE 'aaaaaaaa-0000-0000-0000-000000000003'
\set VISA 'aaaaaaaa-0000-0000-0000-000000000004'
\set VUSD 'aaaaaaaa-0000-0000-0000-000000000005'
\set VIEJA 'aaaaaaaa-0000-0000-0000-000000000006'
\set SIS 'aaaaaaaa-0000-0000-0000-000000000007'
\set GRU 'aaaaaaaa-0000-0000-0000-000000000008'
\set LIB 'aaaaaaaa-0000-0000-0000-000000000009'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, type, is_archived, is_system_account, parent_account_id, hlc) values
 (:'U', :'BCP', 'BCP', 'PEN', 'Cuenta corriente', false, false, null, :'H0'), (:'U', :'EFE', 'Efectivo', 'PEN', 'Efectivo', false, false, null, :'H0'),
 (:'U', :'WISE', 'Wise', 'USD', 'General', false, false, null, :'H0'), (:'U', :'VISA', 'Visa', 'PEN', 'Tarjeta de crédito', false, false, null, :'H0'),
 (:'U', :'VUSD', 'Visa USD', 'USD', 'Tarjeta de crédito', false, false, :'VISA', :'H0'), (:'U', :'VIEJA', 'Vieja', 'PEN', 'General', true, false, null, :'H0'),
 (:'U', :'SIS', 'Grupos PEN', 'PEN', 'General', false, true, null, :'H0'), (:'U', :'GRU', 'Con grupos', 'PEN', 'General', false, false, null, :'H0'),
 (:'U', :'LIB', 'Libre', 'PEN', 'General', false, false, null, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, balance_adjustment_type, transfer_pair_id, split_expense_id, installment_count, split_type, split_total_amount, split_my_value, split_divisor, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000001', 700, 'PEN', '2026-12-01T05:00:00Z', :'BCP', 'initial_balance', null, null, null, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000002', -100, 'PEN', '2026-12-10T05:00:00Z', :'BCP', null, null, null, null, 'exact', 400, 100, 4, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000003', -100, 'PEN', '2026-12-11T05:00:00Z', :'BCP', 'transfer', 'PAR-1', null, null, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000004', 100, 'PEN', '2026-12-11T05:00:00Z', :'EFE', 'transfer', ' par-1 ', null, null, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000005', 50, 'PEN', '2026-12-01T05:00:00Z', :'EFE', 'initial_balance', null, null, null, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000006', -900, 'PEN', '2026-12-01T05:00:00Z', :'VISA', 'initial_balance', null, null, null, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000007', -300, 'PEN', '2026-12-01T05:00:00Z', :'VISA', 'adjustment', null, null, 6, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000008', -60, 'PEN', '2026-12-12T05:00:00Z', :'GRU', null, null, 'G1', null, null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000009', -375, 'PEN', '2026-12-12T05:00:00Z', :'LIB', null, null, null, null, 'exact', 750, 375, 2, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-00000000000a', 1, 'PEN', '2026-12-12T05:00:00Z', :'GRU', null, null, null, null, null, null, null, null, :'H0');
update public.tx_items set split_lines_raw = '{"v":1,"of":"dddddddd-0000-0000-0000-000000000001"}' where sync_id = 'bbbbbbbb-0000-0000-0000-00000000000a';
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, split_type, split_total_amount, group_zone_id, hlc) values
 (:'U', '99999999-0000-0000-0000-000000000001', 'Alquiler', 1500, 'PEN', :'BCP', null, null, null, :'H0'),
 (:'U', '99999999-0000-0000-0000-000000000002', 'Netflix', 75, 'PEN', :'LIB', 'equal', 75, null, :'H0');
insert into public.favorite_payments (user_id, sync_id, name, transaction_type, amount, currency_code, account_ref, destination_account_ref, display_order, hlc) values
 (:'U', '88888888-0000-0000-0000-000000000001', 'A efectivo', 'transfer', 20, 'PEN', :'BCP', :'EFE', 0, :'H0'),
 (:'U', '88888888-0000-0000-0000-000000000002', 'A BCP', 'transfer', 20, 'USD', :'WISE', :'BCP', 1, :'H0'),
 (:'U', '88888888-0000-0000-0000-000000000003', 'Café', 'expense', 7.5, null, :'LIB', null, 2, :'H0'),
 (:'U', '88888888-0000-0000-0000-000000000004', 'Sin monto', 'expense', null, 'PEN', :'LIB', null, 3, :'H0');
insert into public.inbox_drafts (user_id, sync_id, amount, status_raw, source_type_raw, date, account_ref, cached_currency_code, created_at, hlc) values
 (:'U', 'ffffffff-0000-0000-0000-000000000001', -15, 'pending', 'applePay', '2026-12-28T05:00:00Z', :'LIB', 'PEN', '2026-12-28T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000002', -9, 'approved', 'applePay', '2026-12-20T05:00:00Z', :'BCP', 'PEN', '2026-12-20T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000003', -12, null, 'manual', '2026-12-20T05:00:00Z', :'BCP', null, '2026-12-20T05:00:00Z', :'H0');
insert into public.budgets (user_id, sync_id, name, currency_code, limit_amount, natures, account_ids, hlc) values
 (:'U', '77777777-0000-0000-0000-000000000001', 'Comida', 'PEN', 800, array['esencial'], array[:'BCP', :'WISE']::uuid[], :'H0'),
 (:'U', '77777777-0000-0000-0000-000000000002', 'Solo GRU', 'PEN', 100, null, array[:'WISE']::uuid[], :'H0');

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set otra '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'

-- 1 · Quién puede.
select set_config('request.jwt.claims', :'web', false);
set role yala_mcp_reader;
select t_expect($$select web_account_contents('aaaaaaaa-0000-0000-0000-000000000001')$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_account_inventory('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-000000000001', false)$$, 'permission denied%');
select t_expect($$select web_account_rewrite(null, '{}', 'PEN', null, null, 'x')$$, 'permission denied%');
select set_config('request.jwt.claims', :'otra', false);
select t_expect($$select web_account_contents('aaaaaaaa-0000-0000-0000-000000000001')$$, 'yala_not_found');
select t_expect(format('select web_remove_account(%L, null, %L, null, %L)', :'BCP', 'x', :'H'), 'yala_not_found');
select set_config('request.jwt.claims', :'web', false);

-- 2 · Lo que cuelga.
select t_ok((select jsonb_array_length(c -> 'tx') = 3 and jsonb_array_length(c -> 'drafts') = 1 and jsonb_array_length(c -> 'scheduled') = 1
  and jsonb_array_length(c -> 'favorites') = 2 and jsonb_array_length(c -> 'budgets') = 1 from web_account_contents(:'BCP') c), 'BCP: 3 registros, 1 pendiente (el aprobado no cuenta), 1 pago, 2 favoritos, 1 presupuesto');
select t_ok((select e ->> 'partner_account' = :'EFE' and e ->> 'blocked' = 'transfer' from web_account_contents(:'BCP') c, jsonb_array_elements(c -> 'tx') e where e ->> 'type' = 'transfer'), 'la pareja, aunque el id venga con espacios o en minúsculas');
select t_ok((select bool_and((e ->> 'group')::boolean) from web_account_contents(:'GRU') c, jsonb_array_elements(c -> 'tx') e), 'un gasto de grupo y una línea derivada son de Grupos');

-- 3 · Corregir el saldo: Yala dice 500, el banco 480 (CTA-20).
select t_ok(t_saldo(:'BCP') = 500, 'BCP parte de 500');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'BCP', 'adjustment', 'otra', t_campos(:'BCP', -20, 'PEN'), :'H'), 'yala_conflict');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'BCP', 'adjustment', t_h(:'BCP'), t_campos(:'BCP', -20, 'USD'), :'H'), 'yala_bad_request');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'BCP', 'adjustment', t_h(:'BCP'), t_campos(:'EFE', -20, 'PEN'), :'H'), 'yala_bad_request');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'BCP', 'adjustment', t_h(:'BCP'), t_campos(:'BCP', 0, 'PEN'), :'H'), 'yala_bad_request');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'BCP', 'transfer', t_h(:'BCP'), t_campos(:'BCP', -20, 'PEN'), :'H'), 'yala_bad_request');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'BCP', 'adjustment', t_h(:'BCP'), t_campos(:'BCP', -20, 'PEN', '{"split_expense_id":{"split_expense_id":"G"}}'), :'H'), 'yala_bad_request');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, null, %L)', :'SIS', 'adjustment', t_h(:'SIS'), t_campos(:'SIS', -20, 'PEN'), :'H'), 'yala_not_allowed');
select web_correct_balance(:'BCP', 'adjustment', 'bbbbbbbb-0000-0000-0000-000000000020', t_h(:'BCP'), t_campos(:'BCP', -20, 'PEN'), null, :'H');
select t_ok(t_saldo(:'BCP') = 480 and (t_t('bbbbbbbb-0000-0000-0000-000000000020')).balance_adjustment_type = 'adjustment', 'queda en 480 con un ajuste de -20');
-- Y cambiando el saldo de partida: de 700 a 720 vuelve a 500, y sigue habiendo uno solo.
select web_correct_balance(:'BCP', 'initial_balance', 'bbbbbbbb-0000-0000-0000-000000000021', t_h(:'BCP'), t_campos(:'BCP', 720, 'PEN'), null, :'H');
select t_ok(t_saldo(:'BCP') = 500 and (t_t('bbbbbbbb-0000-0000-0000-000000000001')).deleted and (t_t('bbbbbbbb-0000-0000-0000-000000000021')).balance_adjustment_type = 'initial_balance', 'el saldo de partida se reemplaza');
select web_correct_balance(:'VIEJA', 'initial_balance', 'bbbbbbbb-0000-0000-0000-000000000022', t_h(:'VIEJA'), t_campos(:'VIEJA', 5, 'PEN'), null, :'H');
select t_ok(t_saldo(:'VIEJA') = 5, 'una archivada también se corrige');
-- La tarjeta: su parte en cuotas se mueve de fecha con el saldo de partida, sin cambiar de importe.
\set parte '[{"id":"bbbbbbbb-0000-0000-0000-000000000007","fields":{"date":{"date":"2026-11-01T05:00:00.000Z"},"local_day":{"local_day":"2026-11-01"},"money":{"amount":"-300","amount_in_preferred_currency":"-300","exchange_rate":"1","preferred_currency_code":"PEN","is_exchange_rate_provisional":false}}}]'
\set nota '{"meta_ref":{"meta_ref":"saldoInicial:a1=30000,edicion=1"}}'
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, %L, %L)', :'VISA', 'initial_balance', t_h(:'VISA'), t_campos(:'VISA', -950, 'PEN'), replace(:'parte', '"-300","amount_in', '"-1","amount_in'), :'H'), 'yala_bad_request');
select t_expect(format('select web_correct_balance(%L, %L, gen_random_uuid(), %L, %L, %L, %L)', :'VISA', 'initial_balance', t_h(:'VISA'), t_campos(:'VISA', -950, 'PEN', '{"meta_ref":{"meta_ref":"uso:x"}}'), null, :'H'), 'yala_bad_request');
select web_correct_balance(:'VISA', 'initial_balance', 'bbbbbbbb-0000-0000-0000-000000000023', t_h(:'VISA'), t_campos(:'VISA', -950, 'PEN', :'nota'), :'parte', :'H');
select t_ok((t_t('bbbbbbbb-0000-0000-0000-000000000007')).local_day = '2026-11-01' and (t_t('bbbbbbbb-0000-0000-0000-000000000023')).meta_ref like 'saldoInicial:%' and t_saldo(:'VISA') = -1250, 'la tarjeta');

-- 4 · Cambiar la moneda (CTA-21).
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'BCP', 'USD', t_h(:'BCP'), '{}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'GRU', 'USD', t_h(:'GRU'), '{}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'VUSD', 'EUR', t_h(:'VUSD'), '{}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'VISA', 'USD', t_h(:'VISA'), '{}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'LIB', 'usd', t_h(:'LIB'), '{}', :'H'), 'yala_bad_request');
-- Sin una de las conversiones, nada: LIB sigue en soles entera.
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'LIB', 'USD', t_h(:'LIB'), '{}', :'H'), 'yala_bad_request');
select t_ok((t_a(:'LIB')).currency_code = 'PEN' and t_saldo(:'LIB') = -375, 'el fallo no deja nada a medias');
select jsonb_build_object('tx_items', jsonb_build_object('bbbbbbbb-0000-0000-0000-000000000009', t_conv('-100') || '{"split_total_amount":"200","split_my_value":"100"}'),
  'inbox_drafts', '{"ffffffff-0000-0000-0000-000000000001":"-4"}'::jsonb, 'scheduled_payments', '{"99999999-0000-0000-0000-000000000002":"20"}'::jsonb,
  'favorite_payments', '{"88888888-0000-0000-0000-000000000003":"2","88888888-0000-0000-0000-000000000004":null}'::jsonb) as conv \gset
-- Con una conversión de más, tampoco.
select t_expect(format('select web_change_account_currency(%L, %L, %L, %L, %L)', :'LIB', 'USD', t_h(:'LIB'), jsonb_set(:'conv', '{tx_items,bbbbbbbb-0000-0000-0000-000000000001}', t_conv('1')), :'H'), 'yala_bad_request');
select web_change_account_currency(:'LIB', 'USD', t_h(:'LIB'), :'conv', :'H');
select t_ok((t_a(:'LIB')).currency_code = 'USD' and t_saldo(:'LIB') = -100 and (t_t('bbbbbbbb-0000-0000-0000-000000000009')).currency_code = 'USD', 'la cuenta y su historial, en dólares');
select t_ok((select (x).split_total_amount = 200 and (x).split_my_value = 100 and (x).split_divisor = 2 and (x).split_type = 'exact' from (select t_t('bbbbbbbb-0000-0000-0000-000000000009') x) q), 'lo dividido viaja con el importe');
select t_ok((select (s).amount = 20 and (s).currency_code = 'USD' and (s).split_type = 'equal' from (select t_s('99999999-0000-0000-0000-000000000002') s) q), 'el pago planificado');
select t_ok((t_f('88888888-0000-0000-0000-000000000003')).currency_code = 'USD' and (t_f('88888888-0000-0000-0000-000000000003')).amount = 2 and (t_f('88888888-0000-0000-0000-000000000004')).amount is null, 'los favoritos');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000001')).amount = -4 and (t_d('ffffffff-0000-0000-0000-000000000001')).cached_currency_code = 'USD', 'el pendiente');

-- 5 · Eliminar moviendo (CTA-19): BCP a Efectivo.
select t_expect(format('select web_remove_account(%L, %L, %L, null, %L)', :'BCP', :'BCP', t_h(:'BCP'), :'H'), 'yala_bad_request');
select t_expect(format('select web_remove_account(%L, %L, %L, null, %L)', :'BCP', :'VIEJA', t_h(:'BCP'), :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_account(%L, %L, %L, null, %L)', :'BCP', :'SIS', t_h(:'BCP'), :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_account(%L, %L, %L, null, %L)', :'BCP', :'WISE', t_h(:'BCP'), :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_account(%L, %L, %L, null, %L)', :'BCP', :'EFE', 'vieja', :'H'), 'yala_conflict');
select t_ok(t_saldo(:'BCP') = 500 and t_saldo(:'EFE') = 150, 'antes de mover');
select web_remove_account(:'BCP', :'EFE', t_h(:'BCP'), null, :'H');
select t_ok((t_a(:'BCP')).deleted and t_saldo(:'BCP') = 0 and t_saldo(:'EFE') = 650, 'el saldo del destino suma el de la cuenta: 150 + 500');
select t_ok((t_t('bbbbbbbb-0000-0000-0000-000000000003')).deleted and (t_t('bbbbbbbb-0000-0000-0000-000000000004')).deleted, 'la transferencia entre las dos se quita entera');
select t_ok((t_t('bbbbbbbb-0000-0000-0000-000000000021')).balance_adjustment_type = 'adjustment' and (t_t('bbbbbbbb-0000-0000-0000-000000000005')).balance_adjustment_type = 'initial_balance', 'el saldo de partida que llega entra como ajuste');
select t_ok((t_f('88888888-0000-0000-0000-000000000001')).account_ref = :'EFE' and (t_f('88888888-0000-0000-0000-000000000001')).destination_account_ref is null, 'un favorito de la cuenta a la destino se queda sin destino');
select t_ok((t_f('88888888-0000-0000-0000-000000000002')).account_ref = :'WISE' and (t_f('88888888-0000-0000-0000-000000000002')).destination_account_ref = :'EFE', 'el que llevaba dinero a la cuenta lo lleva a la destino');
select t_ok((t_s('99999999-0000-0000-0000-000000000001')).account_ref = :'EFE' and (t_d('ffffffff-0000-0000-0000-000000000003')).account_ref = :'EFE' and (t_d('ffffffff-0000-0000-0000-000000000002')).account_ref = :'BCP', 'pago y pendiente se mueven; el ya aprobado no');
select t_ok((select (b).account_ids = array[:'EFE', :'WISE']::uuid[] and (b).limit_amount = 800 and (b).natures = array['esencial'] from (select t_b('77777777-0000-0000-0000-000000000001') b) q), 'el presupuesto mira a la destino, con lo demás igual');
select t_expect(format('select web_account_contents(%L)', :'BCP'), 'yala_not_found');

-- 6 · Mover un gasto de grupo a otra de su moneda sí; borrarlo, no.
select t_expect(format('select web_remove_account(%L, null, %L, null, %L)', :'GRU', t_h(:'GRU'), :'H'), 'yala_not_allowed');
select t_ok(not (t_t('bbbbbbbb-0000-0000-0000-000000000008')).deleted, 'nada a medias');
select web_remove_account(:'GRU', :'EFE', t_h(:'GRU'), null, :'H');
select t_ok((t_t('bbbbbbbb-0000-0000-0000-000000000008')).account_ref = :'EFE' and (t_t('bbbbbbbb-0000-0000-0000-000000000008')).split_expense_id = 'G1', 'el gasto de grupo se mueve tal cual');

-- 7 · Mover a otra moneda, convirtiendo: LIB (dólares) a Efectivo (soles).
select t_expect(format('select web_remove_account(%L, %L, %L, null, %L)', :'LIB', :'EFE', t_h(:'LIB'), :'H'), 'yala_bad_request');
select jsonb_build_object('tx_items', jsonb_build_object('bbbbbbbb-0000-0000-0000-000000000009', t_conv('-375') || '{"split_total_amount":"750","split_my_value":"375"}'),
  'inbox_drafts', '{"ffffffff-0000-0000-0000-000000000001":"-15"}'::jsonb, 'scheduled_payments', '{"99999999-0000-0000-0000-000000000002":"75"}'::jsonb,
  'favorite_payments', '{"88888888-0000-0000-0000-000000000003":"7.5","88888888-0000-0000-0000-000000000004":null}'::jsonb) as conv \gset
select web_remove_account(:'LIB', :'EFE', t_h(:'LIB'), :'conv', :'H');
select t_ok((select (x).amount = -375 and (x).currency_code = 'PEN' and (x).account_ref = :'EFE' from (select t_t('bbbbbbbb-0000-0000-0000-000000000009') x) q) and (t_f('88888888-0000-0000-0000-000000000003')).account_ref = :'EFE', 'llega convertido');

-- 8 · Eliminar borrando: Efectivo → Wise tiene una transferencia nueva; Wise la conserva como registro normal.
reset role;
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, balance_adjustment_type, transfer_pair_id, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000030', -10, 'USD', '2026-12-13T05:00:00Z', :'VUSD', 'transfer', 'PAR-2', :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000031', 10, 'USD', '2026-12-13T05:00:00Z', :'WISE', 'transfer', 'PAR-2', :'H0');
set role yala_web;
select web_remove_account(:'WISE', null, t_h(:'WISE'), null, :'H');
select t_ok((t_a(:'WISE')).deleted and (t_t('bbbbbbbb-0000-0000-0000-000000000031')).deleted, 'Wise y sus registros se borran');
select t_ok((select not (x).deleted and (x).transfer_pair_id is null and (x).balance_adjustment_type is null and (x).amount = -10 from (select t_t('bbbbbbbb-0000-0000-0000-000000000030') x) q), 'la otra pata se queda como registro normal');
select t_ok((t_f('88888888-0000-0000-0000-000000000002')).account_ref is null and (t_f('88888888-0000-0000-0000-000000000002')).destination_account_ref = :'EFE', 'el favorito se queda sin cuenta');
select t_ok((t_b('77777777-0000-0000-0000-000000000002')).account_ids is null and (t_b('77777777-0000-0000-0000-000000000001')).account_ids = array[:'EFE']::uuid[], 'un presupuesto que solo miraba esa cuenta pasa a mirar todas');
-- Vacía, sin más.
select web_remove_account(:'VIEJA', null, t_h(:'VIEJA'), null, :'H');
select t_ok((t_a(:'VIEJA')).deleted, 'una archivada se elimina');
select t_expect(format('select web_remove_account(%L, null, %L, null, %L)', :'SIS', t_h(:'SIS'), :'H'), 'yala_not_allowed');

-- 9 · Una cuenta grande: 5 000 registros en una sola operación.
reset role;
insert into public.accounts (user_id, sync_id, name, currency_code, hlc) values (:'U', 'aaaaaaaa-0000-0000-0000-0000000000ff', 'Grande', 'PEN', :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, hlc)
  select :'U', gen_random_uuid(), -1, 'PEN', '2026-12-13T05:00:00Z', 'aaaaaaaa-0000-0000-0000-0000000000ff', :'H0' from generate_series(1, 5000);
set role yala_web;
select t_saldo(:'EFE') as antes \gset
select clock_timestamp() as t0 \gset
select web_remove_account('aaaaaaaa-0000-0000-0000-0000000000ff', :'EFE', t_h('aaaaaaaa-0000-0000-0000-0000000000ff'), null, :'H') ->> 'moved' as movidos \gset
select 'TIEMPO: mover 5000 registros, ' || round(extract(epoch from clock_timestamp() - :'t0'::timestamptz)::numeric, 2) || ' s';
select t_ok(:'movidos' = '5000' and t_saldo(:'EFE') = :'antes'::numeric - 5000, '5 000 registros movidos');

-- 10 · Con la cuenta volviendo a iCloud no se escribe nada.
reset role; update public.profiles set reverse_frozen_at = now() where id = :'U'; set role yala_web;
select t_expect(format('select web_remove_account(%L, null, %L, null, %L)', :'EFE', 'x', :'H'), 'yala_account_reverting');
reset role;
select 'TODO VERDE';
