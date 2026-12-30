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
create function public.t_d(p_n text) returns uuid language sql immutable as $$ select ('dddddddd-0000-0000-0000-0000000000' || p_n)::uuid $$;
create function public.t_g(p_n text) returns text language sql immutable as $$ select 'EEEEEEEE-0000-0000-0000-0000000000' || upper(p_n) $$;
-- Leer desde el rol de la web, solo para comprobar.
create function public.t_t(p_n text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = t_id(p_n) $$;
create function public.t_b(p_n text) returns public.inbox_drafts language sql security definer as $$ select * from public.inbox_drafts where sync_id = t_d(p_n) $$;
-- La suma de lo que un gasto de grupo deja en tus registros: siempre tiene que dar tu parte.
create function public.t_neto(p_g text) returns numeric language sql security definer as $$ select sum(amount) from public.tx_items where split_expense_id = t_g(p_g) and not deleted $$;
create function public.t_tx(p_amount text, p_cuenta uuid, p_sub uuid default null, p_currency text default 'PEN', p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false),
    'currency_code', jsonb_build_object('currency_code', p_currency), 'date', jsonb_build_object('date', '2026-12-28T17:00:00.000Z'),
    'account_ref', jsonb_build_object('account_ref', p_cuenta), 'subcategory_ref', jsonb_build_object('subcategory_ref', p_sub)) || p_mas $$;
create function public.t_h() returns text language sql as $$ select '2026-12-29T17:00:00.000Z-0000-0eb0000000000001' $$;
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.proname like 't\_%' and p.pronamespace = 'public'::regnamespace loop
    execute 'grant execute on function ' || f || ' to public'; end loop; end $$;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set BCP 'aaaaaaaa-0000-0000-0000-000000000001'
\set AHO 'aaaaaaaa-0000-0000-0000-000000000002'
\set WISE 'aaaaaaaa-0000-0000-0000-000000000003'
\set SIS 'aaaaaaaa-0000-0000-0000-000000000007'
\set CAT 'cccccccc-0000-0000-0000-000000000001'
\set SUB 'cccccccc-0000-0000-0000-000000000002'
\set PRESTAMO 'cccccccc-0000-0000-0000-000000000003'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (:'U', :'BCP', 'BCP', 'PEN', false, false, :'H0'), (:'U', :'AHO', 'Ahorros', 'PEN', false, false, :'H0'), (:'U', :'WISE', 'Wise', 'USD', false, false, :'H0'),
 (:'U', :'SIS', 'Grupos', 'PEN', false, true, :'H0');
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (:'U', :'CAT', 'Comida', false, :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, is_system, hlc) values
 (:'U', :'SUB', 'Restaurante', :'CAT', false, :'H0'), (:'U', :'PRESTAMO', 'Préstamo a grupos', :'CAT', true, :'H0');
insert into public.group_members (group_id, member_key, user_id, status, hlc) values ('cusco', 'yo', :'U', 'active', :'H0'), ('ajeno', 'yo', :'U', 'left', :'H0'), ('cusco', 'v', :'V', 'active', :'H0');
insert into public.split_expenses (group_id, sync_id, currency_code, split_type, deleted, hlc) values
 ('cusco', t_g('01')::uuid, 'PEN', 'equal', false, :'H0'), ('cusco', t_g('02')::uuid, 'PEN', 'equal', false, :'H0'), ('cusco', t_g('03')::uuid, 'PEN', 'equal', false, :'H0'),
 ('cusco', t_g('04')::uuid, 'PEN', 'exact', false, :'H0'), ('cusco', t_g('05')::uuid, 'PEN', 'equal', true, :'H0'), ('ajeno', t_g('06')::uuid, 'PEN', 'equal', false, :'H0'),
 ('cusco', t_g('07')::uuid, 'PEN', 'equal', false, :'H0'), ('cusco', t_g('08')::uuid, 'PEN', 'equal', false, :'H0'), ('cusco', t_g('09')::uuid, 'PEN', 'equal', false, :'H0');
insert into public.split_settlements (group_id, sync_id, currency_code, deleted, hlc) values ('cusco', t_g('a1')::uuid, 'PEN', false, :'H0'), ('cusco', t_g('a2')::uuid, 'PEN', false, :'H0'), ('cusco', t_g('a3')::uuid, 'PEN', false, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, subcategory_ref, split_expense_id, split_group_zone_id, split_lines_raw, transfer_pair_id, note, hlc) values
 -- 01: pagué S/ 120 y me tocan 40, con el puente encendido (el préstamo ya está).
 (:'U', t_id('01'), 80, 'PEN', '2026-12-28T17:00:00Z', :'SIS', :'PRESTAMO', t_g('01'), 'cusco', null, null, null, :'H0'),
 -- 02: lo mismo con el puente apagado (mi parte).
 (:'U', t_id('02'), -40, 'PEN', '2026-12-28T17:00:00Z', :'SIS', null, t_g('02'), 'cusco', null, null, null, :'H0'),
 -- 03: lo pagó Lucía; me tocan 40.
 (:'U', t_id('03'), -40, 'PEN', '2026-12-28T17:00:00Z', :'SIS', null, t_g('03'), 'cusco', null, null, null, :'H0'),
 -- 04: mi parte, partida en líneas.
 (:'U', t_id('04'), -40, 'PEN', '2026-12-28T17:00:00Z', :'SIS', null, t_g('04'), 'cusco', '{"v":1,"l":[]}', null, null, :'H0'),
 -- 07: solo para mí, con el puente apagado.
 (:'U', t_id('07'), -30, 'PEN', '2026-12-28T17:00:00Z', :'SIS', null, t_g('07'), 'cusco', null, null, null, :'H0'),
 (:'U', t_id('08'), 60, 'PEN', '2026-12-28T17:00:00Z', :'SIS', :'PRESTAMO', t_g('08'), 'cusco', null, null, null, :'H0'),
 (:'U', t_id('0a'), -90, 'PEN', '2026-12-28T15:00:00Z', :'BCP', :'SUB', null, null, null, null, 'Cena que ya apunté', :'H0'),
 (:'U', t_id('0b'), -90, 'PEN', '2026-12-28T15:00:00Z', :'BCP', null, null, null, null, 'PAR', 'Transferencia', :'H0'),
 (:'U', t_id('0c'), 25, 'PEN', '2026-12-20T15:00:00Z', :'BCP', null, null, null, null, null, 'Pago ya registrado', :'H0');
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, account_ref, source_type_raw, needs_user_input, status_raw, split_expense_id, split_group_zone_id, split_settlement_id, origin_reason_key, opt_in_personal_only, approved_transaction_ref, updated_at_domain, hlc) values
 (:'U', t_d('01'), 'Cena', -120, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account,subcategory}', 'pending', t_g('01'), 'cusco', null, 'groups.bridge.draftReasonRemoteCreate', false, null, now(), :'H0'),
 (:'U', t_d('11'), 'Cena', -40, '2026-12-28T17:00:00Z', :'SIS', 'groupExpense', '{subcategory}', 'pending', t_g('01'), 'cusco', null, null, false, null, now(), :'H0'),
 (:'U', t_d('02'), 'Taxi', -120, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account}', 'pending', t_g('02'), 'cusco', null, null, true, null, now(), :'H0'),
 (:'U', t_d('03'), 'Cena', -40, '2026-12-28T17:00:00Z', :'SIS', 'groupExpense', '{subcategory}', 'pending', t_g('03'), 'cusco', null, null, false, null, now(), :'H0'),
 (:'U', t_d('04'), 'Líneas', -120, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account}', 'pending', t_g('04'), 'cusco', null, null, true, null, now(), :'H0'),
 (:'U', t_d('14'), 'Líneas', -40, '2026-12-28T17:00:00Z', null, 'groupExpense', '{subcategory}', 'pending', t_g('04'), 'cusco', null, 'groups.bridge.draftReasonSplitLinesMismatch', false, null, now(), :'H0'),
 (:'U', t_d('05'), 'Borrado', -40, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account}', 'pending', t_g('05'), 'cusco', null, null, false, null, now(), :'H0'),
 (:'U', t_d('06'), 'De un grupo del que salí', -40, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account}', 'pending', t_g('06'), 'ajeno', null, null, false, null, now(), :'H0'),
 (:'U', t_d('07'), 'Solo mío', -30, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account}', 'pending', t_g('07'), 'cusco', null, null, true, null, now(), :'H0'),
 (:'U', t_d('08'), 'Cena', -90, '2026-12-28T17:00:00Z', null, 'groupExpense', '{account,subcategory}', 'pending', t_g('08'), 'cusco', null, null, false, null, now(), :'H0'),
 (:'U', t_d('21'), 'Pago de Lucía', 50, '2026-12-28T17:00:00Z', null, 'groupSettlement', '{account}', 'pending', null, 'cusco', t_g('a1'), null, false, null, now(), :'H0'),
 (:'U', t_d('22'), 'Pago de Lucía', 25, '2026-12-20T17:00:00Z', :'BCP', 'groupSettlement', '{}', 'approved', null, 'cusco', t_g('a2'), null, false, t_id('0c'), now(), :'H0'),
 (:'U', t_d('23'), 'Pago de Lucía', 35, '2026-12-28T17:00:00Z', null, 'groupSettlement', '{}', 'pending', null, 'cusco', t_g('a2'), 'groups.bridge.draftReasonSettlementAmountChanged', false, null, now(), :'H0'),
 (:'U', t_d('24'), 'Pago borrado', 35, '2026-12-28T17:00:00Z', null, 'groupSettlement', '{}', 'pending', null, 'cusco', t_g('a3'), 'groups.bridge.draftReasonSettlementAmountChanged', false, null, now(), :'H0'),
 (:'U', t_d('31'), 'Transferencia a Ahorros', -500, '2026-12-28T17:00:00Z', :'BCP', 'emailAlert', '{subcategory}', 'pending', null, null, null, null, false, null, now(), :'H0'),
 (:'U', t_d('32'), 'Abono', 500, '2026-12-28T18:00:00Z', :'AHO', 'emailAlert', '{subcategory}', 'pending', null, null, null, null, false, null, now(), :'H0'),
 (:'U', t_d('33'), 'Sola', -70, '2026-12-28T17:00:00Z', :'BCP', 'applePay', '{subcategory}', 'pending', null, null, null, null, false, null, now(), :'H0'),
 (:'U', t_d('41'), 'Cena', -180, '2026-12-28T17:00:00Z', :'BCP', 'applePay', '{subcategory}', 'pending', null, null, null, null, false, null, now(), :'H0'),
 (:'U', t_d('42'), 'Sin cuenta', -180, '2026-12-28T17:00:00Z', null, 'voice', '{account}', 'pending', null, null, null, null, false, null, now(), :'H0'),
 (:'U', t_d('43'), 'Netflix', -45, '2026-12-28T17:00:00Z', null, 'scheduledPayment', '{account}', 'pending', null, null, null, null, false, null, now(), :'H0');

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set otra '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
select set_config('request.jwt.claims', :'web', false);

-- 1 · Quién puede, y qué pide cada pendiente.
set role yala_mcp_reader;
select t_expect($$select web_draft_group_options(t_d('01'))$$, 'permission denied%');
select t_expect($$select * from inbox_group_drafts$$, 'permission denied%');
reset role;
set role yala_web;
select t_expect($$select web_draft_group_legs('x')$$, 'permission denied%');
select t_ok((select string_agg(right(sync_id::text, 2) || coalesce(kind, '-'), ' ' order by sync_id) from inbox_group_drafts)
  = '01account 02account 03classify 04account 05account 06account 07account 08account 11classify 14- 21settlement 23change 24change', 'lo que pide cada uno');
select set_config('request.jwt.claims', :'otra', false);
select t_ok((select count(*) from inbox_group_drafts) = 0, 'se ven los pendientes de otra persona');
select t_expect($$select web_draft_group_options(t_d('01'))$$, 'yala_not_found');
select set_config('request.jwt.claims', :'web', false);

-- 2 · Las opciones.
select t_ok(web_draft_group_options(t_d('02')) @> jsonb_build_object('kind', 'account', 'currency', 'PEN', 'group_id', 'cusco', 'legs', jsonb_build_array(jsonb_build_object('role', 'share', 'amount', -40, 'id', t_id('02')))), 'opciones de un gasto');
select t_ok(web_draft_group_options(t_d('08')) -> 'candidates' @> jsonb_build_array(jsonb_build_object('id', t_id('0a'))) and jsonb_array_length(web_draft_group_options(t_d('08')) -> 'candidates') = 1, '¿Ya lo apuntaste?: solo el que no es de otra cosa');
select t_ok(web_draft_group_options(t_d('23')) -> 'target' @> jsonb_build_object('tx_id', t_id('0c'), 'tx_amount', 25, 'reviewed', 25), 'el pago que cambió');
select t_ok(jsonb_typeof(web_draft_group_options(t_d('24')) -> 'target') = 'null', 'un aviso sin registro no tiene qué ajustar');
select t_expect($$select web_draft_group_options(t_d('05'))$$, 'yala_not_found');
select t_expect($$select web_draft_group_options(t_d('06'))$$, 'yala_not_allowed');
select t_expect($$select web_draft_group_options(t_d('14'))$$, 'yala_not_allowed');
select t_expect($$select web_draft_group_options(t_d('41'))$$, 'yala_not_allowed');

-- 3 · Pagué yo: la cuenta y la categoría.
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L, null, %L), null, t_h())', '01', '51', '-120', :'WISE', 'USD'), 'yala_bad_request');
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), null, t_h())', '01', '51', '120', :'BCP'), 'yala_bad_request');
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), null, t_h())', '01', '51', '-120', :'SIS'), 'yala_bad_request');
select web_draft_group_account(t_d('01'), t_id('51'), t_tx('-120', :'BCP', :'SUB'), null, t_h());
select t_ok((t_t('51')).amount = -120 and (t_t('51')).split_expense_id = t_g('01') and (t_t('51')).split_group_zone_id = 'cusco' and (t_t('51')).split_total_amount = 120 and (t_t('51')).split_type = 'equal', 'el registro de lo que pagué');
select t_ok((t_b('01')).deleted and (t_b('11')).deleted, 'el pendiente y su hermano se van');
select t_ok(t_neto('01') = -40, 'cuenta solo mi parte');
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), null, t_h())', '01', '52', '-120', :'BCP'), 'yala_not_found');

-- 4 · Con el puente apagado, mi parte pasa a préstamo.
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), null, t_h())', '02', '53', '-120', :'BCP'), 'yala_conflict');
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), jsonb_build_object(%L, t_id(%L), %L, t_tx(%L, %L, %L)), t_h())', '02', '53', '-120', :'BCP', 'id', '02', 'fields', '70', :'SIS', :'PRESTAMO'), 'yala_conflict');
select t_ok((t_t('53')).sync_id is null and not (t_b('02')).deleted, 'un fallo no deja nada a medias');
select web_draft_group_account(t_d('02'), t_id('53'), t_tx('-120', :'BCP'), jsonb_build_object('id', t_id('02'), 'fields', t_tx('80', :'SIS', :'PRESTAMO')), t_h());
select t_ok((t_t('02')).amount = 80 and (t_t('02')).subcategory_ref = :'PRESTAMO' and t_neto('02') = -40, 'mi parte pasó a préstamo');
select web_draft_group_account(t_d('07'), t_id('54'), t_tx('-30', :'BCP'), null, t_h());
select t_ok((t_t('07')).deleted and t_neto('07') = -30, 'solo para mí: sin préstamo');
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), null, t_h())', '04', '55', '-120', :'BCP'), 'yala_not_allowed');

-- 5 · Pagó otro: solo la categoría de mi parte.
select t_expect(format('select web_draft_group_account(t_d(%L), t_id(%L), t_tx(%L, %L), null, t_h())', '03', '55', '-40', :'BCP'), 'yala_not_allowed');
select t_expect(format('select web_draft_group_classify(t_d(%L), %L, t_id(%L), t_h())', '03', :'CAT', '01'), 'yala_bad_request');
select web_draft_group_classify(t_d('03'), :'CAT', :'SUB', t_h());
select t_ok((t_t('03')).subcategory_ref = :'SUB' and (t_t('03')).amount = -40 and (t_b('03')).deleted, 'mi parte con su categoría');

-- 6 · Enlazar con el que ya apunté.
select t_expect($$select web_draft_group_link(t_d('08'), t_id('0b'), null, t_h())$$, 'yala_conflict');
select web_draft_group_link(t_d('08'), t_id('0a'), null, t_h());
select t_ok((t_t('0a')).split_expense_id = t_g('08') and (t_t('0a')).note = 'Cena que ya apunté' and (t_t('0a')).subcategory_ref = :'SUB' and t_neto('08') = -30 and (t_b('08')).deleted, 'enlazado sin duplicar');

-- 7 · Un pago del grupo.
select t_expect(format('select web_draft_group_settle(t_d(%L), t_id(%L), t_tx(%L, %L), t_d(%L), jsonb_build_object(%L, %L), t_h())', '21', '61', '60', :'BCP', '61', 'account_ref', :'BCP'), 'yala_bad_request');
select web_draft_group_settle(t_d('21'), t_id('61'), t_tx('50', :'BCP'), t_d('61'), jsonb_build_object('account_ref', :'BCP', 'cached_account_name', 'BCP'), t_h());
select t_ok((t_t('61')).amount = 50 and (t_t('61')).split_settlement_id is null and (t_t('61')).split_group_zone_id is null, 'el registro del pago va suelto (D7)');
select t_ok((t_b('21')).deleted and (t_b('61')).status_raw = 'approved' and (t_b('61')).split_settlement_id = t_g('a1') and (t_b('61')).approved_transaction_ref = t_id('61') and (t_b('61')).note = 'Pago de Lucía', 'y deja su marca');

-- 7 bis · Otro aparato lo volvió a dejar pendiente: ya está en tus cuentas, y no se apunta dos veces.
reset role;
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, source_type_raw, needs_user_input, status_raw, split_expense_id, split_group_zone_id, split_settlement_id, opt_in_personal_only, updated_at_domain, hlc) values
 (:'U', t_d('25'), 'Pago de Lucía', 50, '2026-12-28T17:00:00Z', 'groupSettlement', '{account}', 'pending', null, 'cusco', t_g('a1'), false, now(), :'H0'),
 (:'U', t_d('12'), 'Cena', -120, '2026-12-28T17:00:00Z', 'groupExpense', '{account}', 'pending', t_g('01'), 'cusco', null, false, now(), :'H0');
set role yala_web;
select t_ok((web_draft_group_settle(t_d('25'), t_id('62'), '{}', t_d('62'), '{}', t_h()) ->> 'already')::boolean and (t_b('25')).deleted and (t_t('62')).sync_id is null, 'el pago ya estaba');
select t_ok((web_draft_group_account(t_d('12'), t_id('63'), '{}', null, t_h()) ->> 'already')::boolean and (t_b('12')).deleted and (t_t('63')).sync_id is null, 'el gasto ya estaba');

-- 8 · Cambió el monto de un pago.
select t_expect(format('select web_draft_group_change(t_d(%L), t_tx(%L, %L) -> %L, t_h())', '23', '99', :'BCP', 'money'), 'yala_bad_request');
select t_expect(format('select web_draft_group_change(t_d(%L), t_tx(%L, %L) -> %L, t_h())', '24', '35', :'BCP', 'money'), 'yala_conflict');
select web_draft_group_change(t_d('23'), t_tx('35', :'BCP') -> 'money', t_h());
select t_ok((t_t('0c')).amount = 35 and (t_b('22')).amount = 35 and (t_b('23')).deleted, 'ajustado');
select web_draft_group_change(t_d('24'), null, t_h());
select t_ok((t_b('24')).status_raw = 'rejected' and not (t_b('24')).deleted, 'dejado como está');

-- 9 · Transferencia: S/ 500 de BCP a Ahorros, con las dos partes en la Bandeja.
select t_expect(format('select web_draft_to_transfer(t_d(%L), %L, gen_random_uuid(), t_id(%L), t_tx(%L, %L), t_id(%L), t_tx(%L, %L), %L, null, null, t_h())', '31', 'out', '71', '-500', :'BCP', '72', '500', :'BCP', '{}'), 'yala_bad_request');
select t_expect(format('select web_draft_to_transfer(t_d(%L), %L, gen_random_uuid(), t_id(%L), t_tx(%L, %L), t_id(%L), t_tx(%L, %L), %L, jsonb_build_object(%L, t_d(%L), %L, %L::jsonb), null, t_h())', '31', 'out', '71', '-500', :'BCP', '72', '500', :'AHO', '{}', 'id', '33', 'cols', '{}'), 'yala_conflict');
select t_ok((t_b('31')).status_raw = 'pending' and (t_t('71')).sync_id is null, 'nada a medias');
select web_draft_to_transfer(t_d('31'), 'out', gen_random_uuid(), t_id('71'), t_tx('-500', :'BCP'), t_id('72'), t_tx('500', :'AHO'),
  jsonb_build_object('account_ref', :'BCP'), jsonb_build_object('id', t_d('32'), 'cols', jsonb_build_object('account_ref', :'AHO')), null, t_h());
select t_ok((t_t('71')).transfer_pair_id = (t_t('72')).transfer_pair_id and (t_t('71')).balance_adjustment_type = 'transfer' and (t_t('71')).amount + (t_t('72')).amount = 0, 'las dos patas');
select t_ok((t_b('31')).status_raw = 'approved' and (t_b('31')).approved_transaction_ref = t_id('71') and (t_b('32')).status_raw = 'approved' and (t_b('32')).approved_transaction_ref = t_id('72'), 'los dos pendientes, guardados con su pata');
select web_draft_to_transfer(t_d('33'), 'out', gen_random_uuid(), t_id('73'), t_tx('-70', :'BCP'), t_id('74'), t_tx('70', :'AHO'), jsonb_build_object('account_ref', :'BCP'), null, null, t_h());
select t_ok((t_b('33')).status_raw = 'approved', 'una sola parte también');

-- 10 · Llevar un pendiente a un grupo: cena de S/ 180 entre tres.
select t_expect(format('select web_draft_to_group(t_d(%L), %L, %L, null, null, null, t_h())', '41', 'ajeno', t_g('06')), 'yala_not_allowed');
select t_expect(format('select web_draft_to_group(t_d(%L), %L, %L, null, null, null, t_h())', '43', 'cusco', t_g('09')), 'yala_not_allowed');
select t_expect(format('select web_draft_to_group(t_d(%L), %L, %L, null, null, null, t_h())', '41', 'cusco', t_g('05')), 'yala_not_found');
select web_draft_to_group(t_d('41'), 'cusco', t_g('09')::uuid, t_id('81'), t_tx('-180', :'BCP', :'SUB'), jsonb_build_object('id', t_id('82'), 'fields', t_tx('120', :'SIS', :'PRESTAMO')), t_h());
select t_ok((t_b('41')).deleted and (t_t('81')).account_ref = :'BCP' and t_neto('09') = -60, 'queda en su cuenta y cuenta tu parte');
select web_draft_to_group(t_d('42'), 'cusco', t_g('09')::uuid, null, null, null, t_h());
select t_ok((t_b('42')).deleted and t_neto('09') = -60, 'sin cuenta, solo se va el pendiente');
reset role;
select 'TODO VERDE';
