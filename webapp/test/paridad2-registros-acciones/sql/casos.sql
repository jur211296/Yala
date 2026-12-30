-- Casos de web9_10. Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase.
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
create function public.t_id(p_n text) returns uuid language sql immutable as $$ select ('bbbbbbbb-0000-0000-0000-0000000000' || p_n)::uuid $$;
create function public.t_t(p_n text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = t_id(p_n) $$;
create function public.t_vivas(p_gasto text) returns bigint language sql security definer as $$ select count(*) from public.tx_items where split_expense_id = p_gasto and not deleted $$;
create function public.t_gastos() returns bigint language sql security definer as $$ select count(*) from public.split_expenses $$;
create function public.t_col(p_col text, p_val jsonb) returns jsonb language sql immutable as $$ select jsonb_build_object(p_col, jsonb_build_object(p_col, p_val)) $$;
create function public.t_money(p_amount text) returns jsonb language sql immutable as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false)) $$;
create sequence public.t_reloj;
-- Un reloj que avanza en cada llamada.
create function public.t_h() returns text language sql volatile security definer as $$
  select '2026-12-29T17:00:00.000Z-' || lpad(to_hex(nextval('public.t_reloj')), 4, '0') || '-0eb0000000000001' $$;

\set G 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'
\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set BCP 'aaaaaaaa-0000-0000-0000-000000000001'
\set SIP 'aaaaaaaa-0000-0000-0000-000000000002'
\set WISE 'aaaaaaaa-0000-0000-0000-000000000003'
\set VIEJA 'aaaaaaaa-0000-0000-0000-000000000006'
\set SIS 'aaaaaaaa-0000-0000-0000-000000000007'
\set CAT 'cccccccc-0000-0000-0000-000000000001'
\set ING 'cccccccc-0000-0000-0000-000000000009'
\set SUB 'cccccccc-0000-0000-0000-000000000002'
\set PRESTAMO 'cccccccc-0000-0000-0000-000000000003'
\set TRANS 'cccccccc-0000-0000-0000-000000000004'
\set SUELDO 'cccccccc-0000-0000-0000-000000000005'
insert into auth.users (id) values (:'U'), (:'V');
insert into public.profiles (id, kind) values (:'U', 'complete'), (:'V', 'complete');
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (:'U', :'BCP', 'BCP', 'PEN', false, false, :'H0'), (:'U', :'SIP', 'Sip', 'PEN', false, false, :'H0'), (:'U', :'WISE', 'Wise', 'USD', false, false, :'H0'),
 (:'U', :'VIEJA', 'Vieja', 'PEN', true, false, :'H0'), (:'U', :'SIS', 'Grupos PEN', 'PEN', false, true, :'H0');
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (:'U', :'CAT', 'Comida', false, :'H0'), (:'U', :'ING', 'Ingresos', true, :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, is_system, hlc) values
 (:'U', :'SUB', 'Comisiones', :'CAT', false, :'H0'), (:'U', :'PRESTAMO', 'Préstamo a grupos', :'CAT', true, :'H0'),
 (:'U', :'TRANS', 'Transferencia entre cuentas', :'CAT', true, :'H0'), (:'U', :'SUELDO', 'Sueldo', :'ING', false, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, amount_in_preferred_currency, exchange_rate, preferred_currency_code, is_exchange_rate_provisional, date, local_day, account_ref, category_ref, subcategory_ref, note, balance_adjustment_type, split_total_amount, split_type, split_my_value, split_expense_id, split_group_zone_id, split_lines_raw, created_at, hlc) values
 (:'U', t_id('01'), -90, 'PEN', -90, 1, 'PEN', false, '2026-12-10T17:00:00.123Z', '2026-12-10', :'BCP', :'CAT', :'SUB', 'Cena', null, null, null, null, null, null, null, '2026-12-10T17:00:00Z', :'H0'),
 (:'U', t_id('02'), 90, 'PEN', 90, 1, 'PEN', false, '2026-12-10T17:00:00Z', '2026-12-10', :'BCP', :'ING', :'SUELDO', 'Sueldo', null, null, null, null, null, null, null, null, :'H0'),
 (:'U', t_id('03'), -90, 'PEN', -90, 1, 'PEN', false, '2026-12-10T17:00:00.123Z', '2026-12-10', :'BCP', :'CAT', :'SUB', 'Con mi parte', null, 180, 'equal', 2, null, null, null, null, :'H0'),
 (:'U', t_id('04'), -90, 'PEN', -90, 1, 'PEN', false, '2026-12-10T17:00:00.123Z', '2026-12-10', :'VIEJA', :'CAT', :'SUB', 'Archivada', null, null, null, null, null, null, null, null, :'H0'),
 (:'U', t_id('05'), -90, 'PEN', -90, 1, 'PEN', false, '2026-12-10T17:00:00.123Z', '2026-12-10', :'WISE', :'CAT', :'SUB', 'Otra moneda', null, null, null, null, null, null, null, null, :'H0'),
 -- Pía pagó 510 por mí: mi parte entera, en «Grupos».
 (:'U', t_id('10'), -510, 'PEN', -510, 1, 'PEN', false, '2026-12-11T17:00:00Z', '2026-12-11', :'SIS', :'CAT', :'SUB', 'Recarga', null, 510, 'equal', null, 'PIA', :'G', null, '2026-12-11T17:00:00Z', :'H0'),
 -- Pagué 100 entre dos: la real y el préstamo.
 (:'U', t_id('20'), -100, 'PEN', -100, 1, 'PEN', false, '2026-12-12T17:00:00Z', '2026-12-12', :'BCP', :'CAT', :'SUB', 'Súper', null, 100, 'equal', null, 'SUPER', :'G', null, '2026-12-12T17:00:00Z', :'H0'),
 (:'U', t_id('21'), 50, 'PEN', 50, 1, 'PEN', false, '2026-12-12T17:00:00Z', '2026-12-12', :'SIS', :'CAT', :'PRESTAMO', 'Súper', null, 100, 'equal', null, 'SUPER', :'G', null, '2026-12-12T17:00:00Z', :'H0'),
 (:'V', t_id('0f'), -99, 'PEN', -99, 1, 'PEN', false, '2026-12-12T05:00:00Z', '2026-12-12', null, null, null, null, null, null, null, null, 'PIA', :'G', null, null, :'H0');

select set_config('t.g', :'G', false), set_config('t.u', :'U', false);
insert into public.split_groups (group_id, owner_user_id, currency_code, hlc) select :'G', :'U', 'PEN', :'H0';
insert into public.group_members (group_id, member_key, user_id, status, hlc) values (:'G', :'U', :'U', 'active', :'H0'), (:'G', :'V', :'V', 'active', :'H0');

-- El gasto que arma el gateway: `p_total` entre los dos, con la parte de cada uno.
create function public.t_pasar(p_n text, p_gasto uuid, p_total numeric, p_mia numeric, p_loan uuid, p_fecha text default '2026-12-10T17:00:00.123Z', p_paga text default null) returns jsonb language plpgsql as $$
declare
  g text := current_setting('t.g');
  yo text := current_setting('t.yo');
  otro text := current_setting('t.otro');
  h text := t_h();
begin
  return public.web_move_record_to_group(g, p_gasto,
    jsonb_build_object('gmoney', jsonb_build_object('amount', p_total, 'currency_code', 'PEN')) || t_col('expense_description', '"Cena"') || t_col('date', to_jsonb(p_fecha))
      || t_col('created_at', to_jsonb(p_fecha)) || t_col('paid_by_member_key', to_jsonb(coalesce(p_paga, yo))) || t_col('split_type', '"equal"')
      || t_col('is_settled', 'false') || t_col('is_opening_balance', 'false') || t_col('subcategory_name', '"Comisiones"') || t_col('last_edited_by_member_key', to_jsonb(yo)),
    (select jsonb_object_agg(k, h) from unnest(array['gmoney','expense_description','date','created_at','paid_by_member_key','split_type','is_settled','is_opening_balance','subcategory_name','last_edited_by_member_key']) k),
    (select jsonb_agg(jsonb_build_object('sync_id', md5(p_gasto::text || m.k)::uuid,
        'fields', jsonb_build_object('gshare', jsonb_build_object('expense_id', p_gasto, 'member_key', m.k, 'amount', m.a), 'is_paid', jsonb_build_object('is_paid', false)),
        'field_hlcs', jsonb_build_object('gshare', h, 'is_paid', h)))
       from (values (yo, p_mia), (otro, p_total - p_mia)) m(k, a)),
    'clave', h, t_id(p_n), p_loan);
end $$;
-- Una escritura con la versión de ahora, o nueva.
create function public.t_w(p_n text, p_fields jsonb) returns jsonb language sql as $$ select jsonb_build_object('id', t_id(p_n), 'seq', (t_t(p_n)).server_seq, 'fields', p_fields) $$;
create function public.t_d(p_n text) returns jsonb language sql as $$ select jsonb_build_object('id', t_id(p_n), 'seq', (t_t(p_n)).server_seq) $$;
create function public.t_partir(p_n text, p_w jsonb, p_d jsonb default '[]') returns jsonb language sql as $$ select web_set_share_lines(t_id(p_n), p_w, p_d, t_h()) $$;
-- Una pata nueva de una línea.
create function public.t_linea(p_gasto text, p_of text, p_monto text, p_extra jsonb default '{}') returns jsonb language sql as $$
  select t_money(p_monto) || t_col('currency_code', '"PEN"') || t_col('date', '"2026-12-11T17:00:00.000Z"') || t_col('local_day', '"2026-12-11"')
    || t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000007"') || t_col('split_expense_id', to_jsonb(p_gasto)) || t_col('split_group_zone_id', to_jsonb(current_setting('t.g')))
    || t_col('split_lines_raw', to_jsonb('{"of":"' || p_of || '","v":1}')) || p_extra $$;
create function public.t_entrada(p_of text, p_monto text, p_cuenta text) returns jsonb language sql as $$
  select t_money(p_monto) || t_col('currency_code', '"PEN"') || t_col('date', '"2026-12-11T17:00:00.000Z"') || t_col('account_ref', to_jsonb(p_cuenta))
    || t_col('balance_adjustment_type', '"transfer"') || t_col('transfer_pair_id', to_jsonb(p_of)) || t_col('split_lines_raw', to_jsonb('{"of":"' || p_of || '","v":1}')) $$;
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.proname like 't\_%' and p.pronamespace = 'public'::regnamespace loop
    execute 'grant execute on function ' || f || ' to public'; end loop; end $$;
select set_config('t.yo', public.web_member_ref(:'G', :'U'), false), set_config('t.otro', public.web_member_ref(:'G', :'V'), false);

select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);

-- 1 · Quién puede.
set role yala_mcp_reader;
select t_expect($$select web_share_lines(t_id('10'))$$, 'permission denied%');
select t_expect($$select t_partir('10', '[]')$$, 'permission denied%');
reset role;
set role yala_web;
select t_expect($$select web_share_family('11111111-1111-1111-1111-111111111111', 'PIA')$$, 'permission denied%');

-- 2 · Pasar a un grupo: lo que no se puede no deja nada escrito.
select t_expect($$select t_pasar('02', '0f8e2c1a-0000-4222-8333-000000000002', 90, 45, t_id('a1'))$$, 'yala_not_allowed');
select t_expect($$select t_pasar('03', '0f8e2c1a-0000-4222-8333-000000000003', 90, 45, t_id('a1'))$$, 'yala_not_allowed');
select t_expect($$select t_pasar('04', '0f8e2c1a-0000-4222-8333-000000000004', 90, 45, t_id('a1'))$$, 'yala_not_allowed');
select t_expect($$select t_pasar('05', '0f8e2c1a-0000-4222-8333-000000000005', 90, 45, t_id('a1'))$$, 'yala_not_allowed');
select t_expect($$select t_pasar('10', '0f8e2c1a-0000-4222-8333-000000000006', 510, 45, t_id('a1'))$$, 'yala_not_allowed');
select t_expect($$select t_pasar('0f', '0f8e2c1a-0000-4222-8333-000000000006', 99, 45, t_id('a1'))$$, 'yala_not_found');
select t_expect($$select t_pasar('01', '0f8e2c1a-0000-4222-8333-000000000001', 80, 45, t_id('a1'))$$, 'yala_bad_request');
select t_expect($$select t_pasar('01', '0f8e2c1a-0000-4222-8333-000000000001', 90, 45, t_id('a1'), '2026-12-11T17:00:00.123Z')$$, 'yala_bad_request');
select t_expect($$select t_pasar('01', '0f8e2c1a-0000-4222-8333-000000000001', 90, 45, t_id('a1'), '2026-12-10T17:00:00.123Z', current_setting('t.otro'))$$, 'yala_bad_request');
select t_ok(t_gastos() = 0 and (t_t('01')).split_expense_id is null, 'un rechazo dejó algo');

-- 3 · S/ 90 entre dos: el registro es la pata real, me deben 45 y mi parte son 45.
select t_ok(t_pasar('01', '0f8e2c1a-0000-4222-8333-000000000001', 90, 45, t_id('a1')) @> '{"noop":false,"loan":true}', 'pasar');
select t_ok((t_t('01')).split_expense_id = '0F8E2C1A-0000-4222-8333-000000000001' and (t_t('01')).split_group_zone_id = current_setting('t.g')
        and (t_t('01')).amount = -90 and (t_t('01')).note = 'Cena' and (t_t('01')).account_ref = 'aaaaaaaa-0000-0000-0000-000000000001'
        and (t_t('01')).split_total_amount = 90 and (t_t('01')).split_type = 'equal' and (t_t('01')).subcategory_from_group_id is null, 'el registro enlazado');
select t_ok((t_t('a1')).amount = 45 and (t_t('a1')).account_ref = 'aaaaaaaa-0000-0000-0000-000000000007' and (t_t('a1')).split_expense_id = (t_t('01')).split_expense_id
        and (t_t('a1')).date = (t_t('01')).date and (t_t('a1')).amount_in_preferred_currency = 45, 'el préstamo');
select t_ok(t_gastos() = 1, 'un gasto en el grupo');
select t_ok(t_pasar('01', '0f8e2c1a-0000-4222-8333-000000000001', 90, 45, t_id('a2')) @> '{"noop":true}' and t_gastos() = 1 and (t_t('a2')).sync_id is null, 'reenviar no duplica');
select t_expect($$select t_pasar('01', '0f8e2c1a-0000-4222-8333-000000000009', 90, 45, t_id('a2'))$$, 'yala_not_allowed');

-- 4 · Leer para partir.
select t_ok(web_share_lines(t_id('20')) @> '{"bridge":true,"expense":"SUPER"}' and jsonb_array_length(web_share_lines(t_id('21')) -> 'rows') = 2, 'las patas del gasto');
select t_expect($$select web_share_lines(t_id('02'))$$, 'yala_not_allowed');
select t_expect($$select web_share_lines(t_id('0f'))$$, 'yala_not_found');
reset role;
insert into public.user_preferences (user_id, key, value, hlc, server_seq) values (:'U', 'bridgeGroupExpensesToPersonalAccounts', 'false', :'H0', 1);
set role yala_web;
select t_ok((web_share_lines(t_id('20')) ->> 'bridge') = 'false', 'el puente apagado para todos');
reset role;
insert into public.group_bridge_prefs (user_id, sync_id, group_zone_id, bridge_override, hlc) values (:'U', t_id('b1'), :'G', true, :'H0');
set role yala_web;
select t_ok((web_share_lines(t_id('20')) ->> 'bridge') = 'true', 'encendido solo para este grupo');

-- 5 · Pía: 510 = 500 a Sip + 10 de comisión. La pata se queda con el gasto y la recarga es un par.
\set L1 'DDDDDDDD-0000-4000-8000-000000000001'
\set L2 'DDDDDDDD-0000-4000-8000-000000000002'
create temp table w (k text primary key, v jsonb);
insert into w values
 ('receta', t_money('-10.0000') || t_col('split_lines_raw', to_jsonb('{"l":[{"a":"500","d":"AAAAAAAA-0000-0000-0000-000000000002","i":"' || :'L1' || '","k":"t"},{"a":"10","i":"' || :'L2' || '","k":"e","s":"CCCCCCCC-0000-0000-0000-000000000002"}],"v":1}'))),
 ('sale', jsonb_build_object('id', t_id('c1'), 'seq', null, 'fields', t_linea('PIA', :'L1', '-500.0000', t_col('balance_adjustment_type', '"transfer"') || t_col('transfer_pair_id', to_jsonb(:'L1'::text)) || t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000004"')))),
 ('entra', jsonb_build_object('id', t_id('c2'), 'seq', null, 'fields', t_entrada(:'L1', '500.0000', :'SIP')));
select t_expect($$select t_partir('10', jsonb_build_array(t_w('10', (select v from w where k = 'receta'))))$$, 'yala_bad_request');
select t_expect($$select t_partir('10', jsonb_build_array(t_w('10', (select v from w where k = 'receta')), (select v from w where k = 'sale')))$$, 'yala_bad_request');
select t_expect($$select t_partir('10', jsonb_build_array(t_w('10', (select v from w where k = 'receta')), (select v from w where k = 'sale'), jsonb_build_object('id', t_id('c2'), 'seq', null, 'fields', t_entrada('DDDDDDDD-0000-4000-8000-000000000001', '400.0000', 'aaaaaaaa-0000-0000-0000-000000000002'))))$$, 'yala_bad_request');
select t_expect($$select t_partir('10', jsonb_build_array(t_w('10', (select v from w where k = 'receta')), (select v from w where k = 'sale'), jsonb_build_object('id', t_id('c2'), 'seq', null, 'fields', t_entrada('DDDDDDDD-0000-4000-8000-000000000001', '500.0000', 'aaaaaaaa-0000-0000-0000-000000000003'))))$$, 'yala_bad_request');
select t_ok(t_vivas('PIA') = 2 and (t_t('10')).amount = -510 and (t_t('c1')).sync_id is null, 'un rechazo dejó medio reparto');
select t_ok(t_partir('10', jsonb_build_array(t_w('10', (select v from w where k = 'receta')), (select v from w where k = 'sale'), (select v from w where k = 'entra'))) @> '{"written":3}', 'partir en recarga y comisión');
select t_ok((t_t('10')).amount = -10 and (t_t('c1')).amount = -500 and (t_t('c2')).amount = 500 and (t_t('c2')).split_expense_id is null, 'las patas de Pía');
select t_ok(jsonb_array_length(web_share_lines(t_id('10')) -> 'rows') = 3, 'la entrada sale con las patas aunque no lleve el gasto');
select t_expect($$select t_partir('10', jsonb_build_array(jsonb_build_object('id', t_id('10'), 'seq', 1, 'fields', t_col('split_lines_raw', 'null'))))$$, 'yala_conflict');
-- Vuelve a una sola línea.
select t_expect($$select t_partir('10', jsonb_build_array(t_w('10', t_money('-510.0000') || t_col('split_lines_raw', 'null'))), jsonb_build_array(t_d('c1')))$$, 'yala_bad_request');
select t_ok(t_partir('10', jsonb_build_array(t_w('10', t_money('-510.0000') || t_col('split_lines_raw', 'null'))), jsonb_build_array(t_d('c1'), t_d('c2'))) @> '{"deleted":2}', 'volver a una línea');
select t_ok((t_t('c1')).deleted and (t_t('c2')).deleted and (t_t('10')).amount = -510, 'sin las patas de las líneas');

-- 6 · El súper que pagué: 50 son míos, 30 + 20. La real no cambia y el préstamo engorda en 20.
insert into w values
 ('linea', jsonb_build_object('id', t_id('d1'), 'seq', null, 'fields', t_linea('SUPER', :'L2', '-20.0000', t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"')))),
 ('receta2', t_col('split_lines_raw', to_jsonb('{"l":[{"a":"30"},{"a":"20"}],"v":1}'::text)));
select t_expect($$select t_partir('20', jsonb_build_array(t_w('20', (select v from w where k = 'receta2') || t_money('-80.0000')), (select v from w where k = 'linea')))$$, 'yala_bad_request');
select t_expect($$select t_partir('20', jsonb_build_array(t_w('20', (select v from w where k = 'receta2')), (select v from w where k = 'linea')))$$, 'yala_bad_request');
select t_ok(t_partir('20', jsonb_build_array(t_w('20', (select v from w where k = 'receta2')), t_w('21', t_money('70.0000')), (select v from w where k = 'linea'))) @> '{"written":3}', 'partir lo que pagué');
select t_ok((t_t('20')).amount = -100 and (t_t('21')).amount = 70 and (t_t('d1')).amount = -20, 'las patas del súper');
-- Ni otra fila, ni otra columna, ni otra cuenta.
select t_expect($$select t_partir('20', jsonb_build_array(t_w('02', t_col('note', '"x"'))))$$, 'yala_not_allowed');
select t_expect($$select t_partir('20', jsonb_build_array(t_w('20', t_col('scheduled_payment_ref', 'null'))))$$, 'yala_bad_request');
select t_expect($$select t_partir('20', jsonb_build_array(t_w('20', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000002"'))))$$, 'yala_bad_request');
select t_expect($$select t_partir('20', jsonb_build_array(t_w('20', t_col('note', '"x"'))), jsonb_build_array(t_d('20')))$$, 'yala_bad_request');
select t_expect($$select t_partir('21', jsonb_build_array(t_w('21', t_col('note', '"x"'))))$$, 'yala_not_allowed');
select t_expect($$select t_partir('01', jsonb_build_array(t_w('01', t_col('note', '"x"')), jsonb_build_object('id', t_id('e1'), 'seq', null, 'fields', t_entrada('DDDDDDDD-0000-4000-8000-000000000003', '5.0000', 'aaaaaaaa-0000-0000-0000-000000000002'))))$$, 'yala_bad_request');

reset role;
select 'TODO VERDE';
