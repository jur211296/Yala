\set ON_ERROR_STOP on
-- web9_35: las devoluciones de un gasto. Los números son los del ejemplo de la propuesta: una cena de 100 con 30, 30 y 25 devueltos.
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
create function public.t_d(p_id text) returns public.inbox_drafts language sql security definer as $$ select * from public.inbox_drafts where sync_id = p_id::uuid $$;
create function public.t_h() returns text language sql immutable as $$ select '2027-01-01T17:00:00.000Z-0000-0eb0000000000001' $$;
create function public.t_col(p_col text, p_val jsonb) returns jsonb language sql as $$ select jsonb_build_object(p_col, jsonb_build_object(p_col, p_val)) $$;
create function public.t_money(p_amount text) returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false)) $$;
-- Un ingreso nuevo, como lo manda el Worker.
create function public.t_nuevo(p_amount text) returns jsonb language sql as $$
  select t_money(p_amount) || t_col('currency_code', '"PEN"') || t_col('date', '"2027-01-01T17:00:00.000Z"') || t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000001"') $$;
create function public.t_cat(p_sub text, p_cat text) returns jsonb language sql as $$
  select t_col('subcategory_ref', to_jsonb(p_sub)) || t_col('category_ref', to_jsonb(p_cat)) $$;
-- «categoría · unión sí o no», o «borrado».
create function public.t_como(p_n text) returns text language sql security definer as $$
  select case when t.deleted then 'borrado' else coalesce(s.name, '-') || '/' || coalesce(c.name, '-') || case when t.refund_bag_id is null then '' else ' +' end end
    from public.tx_items t left join public.subcategories s on s.sync_id = t.subcategory_ref left join public.categories c on c.sync_id = t.category_ref where t.sync_id = t_id(p_n) $$;
create function public.t_link(p_n text, p_fields jsonb, p_gasto text) returns jsonb language sql as $$ select web_link_refund(t_id(p_n), p_fields, t_id(p_gasto), t_h()) $$;
create function public.t_saldo() returns numeric language sql security definer as $$ select sum(amount) from public.tx_items where account_ref = 'aaaaaaaa-0000-0000-0000-000000000001' and not deleted $$;
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.proname like 't\_%' and p.pronamespace = 'public'::regnamespace loop
    execute 'grant execute on function ' || f || ' to public'; end loop; end $$;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set BCP 'aaaaaaaa-0000-0000-0000-000000000001'
\set COMIDA 'cccccccc-0000-0000-0000-000000000001'
\set REST 'cccccccc-0000-0000-0000-000000000002'
\set VIAJES 'cccccccc-0000-0000-0000-000000000003'
\set HOTEL 'cccccccc-0000-0000-0000-000000000004'
\set INGRESOS 'cccccccc-0000-0000-0000-000000000005'
\set REEMB 'cccccccc-0000-0000-0000-000000000006'
\set SUELDO 'cccccccc-0000-0000-0000-000000000007'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values (:'U', :'BCP', 'BCP', 'PEN', false, false, :'H0');
insert into public.categories (user_id, sync_id, name, is_income, hlc) values
 (:'U', :'COMIDA', 'Comida', false, :'H0'), (:'U', :'VIAJES', 'Viajes', false, :'H0'), (:'U', :'INGRESOS', 'Ingresos', true, :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, is_system, is_default_seed, hlc) values
 (:'U', :'REST', 'Restaurantes', :'COMIDA', false, true, :'H0'), (:'U', :'HOTEL', 'Hotel', :'VIAJES', false, true, :'H0'),
 (:'U', :'REEMB', 'Reembolsos', :'INGRESOS', false, true, :'H0'), (:'U', :'SUELDO', 'Sueldo', :'INGRESOS', false, true, :'H0'),
 -- Con el mismo nombre pero de gasto: no es la buena.
 (:'U', 'cccccccc-0000-0000-0000-000000000000', 'Reembolsos', :'COMIDA', false, true, :'H0');
insert into public.scheduled_payments (user_id, sync_id, name, sale_total, sale_counts_as, hlc) values
 (:'U', '99999999-0000-0000-0000-000000000001', 'Laptop', 900, 'repayment', :'H0'), (:'U', '99999999-0000-0000-0000-000000000002', 'Alquiler', null, null, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, subcategory_ref, category_ref, balance_adjustment_type, transfer_pair_id, split_expense_id, split_group_zone_id, scheduled_payment_ref, refund_bag_id, hlc) values
 (:'U', t_id('01'), -100, 'PEN', '2026-12-10T05:00:00Z', :'BCP', :'REST', :'COMIDA', null, null, null, null, null, null, :'H0'),
 (:'U', t_id('02'), 30, 'PEN', '2026-12-11T05:00:00Z', :'BCP', :'SUELDO', :'INGRESOS', null, null, null, null, null, null, :'H0'),
 (:'U', t_id('03'), -200, 'PEN', '2026-12-12T05:00:00Z', :'BCP', :'HOTEL', :'VIAJES', null, null, null, null, null, null, :'H0'),
 (:'U', t_id('04'), -50, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, 'transfer', 'P1', null, null, null, null, :'H0'),
 (:'U', t_id('05'), 50, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, 'transfer', 'P1', null, null, null, null, :'H0'),
 (:'U', t_id('06'), -60, 'PEN', '2026-12-12T05:00:00Z', :'BCP', :'REST', :'COMIDA', null, null, 'G1', 'Z', null, null, :'H0'),
 (:'U', t_id('07'), -70, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, 'adjustment', null, null, null, null, null, :'H0'),
 (:'U', t_id('08'), 300, 'PEN', '2026-12-12T05:00:00Z', :'BCP', :'SUELDO', :'INGRESOS', null, null, null, null, '99999999-0000-0000-0000-000000000001', null, :'H0'),
 (:'U', t_id('09'), 40, 'PEN', '2026-12-12T05:00:00Z', :'BCP', :'SUELDO', :'INGRESOS', null, null, null, null, null, null, :'H0'),
 -- Unida a un gasto que aún no llegó.
 (:'U', t_id('0a'), 15, 'PEN', '2026-12-12T05:00:00Z', :'BCP', :'REST', :'COMIDA', null, null, null, null, null, 'HUERFANA', :'H0'),
 (:'V', t_id('0b'), -80, 'PEN', '2026-12-12T05:00:00Z', null, null, null, null, null, null, null, null, 'DE-V', :'H0'),
 (:'V', t_id('0c'), 80, 'PEN', '2026-12-12T05:00:00Z', null, null, null, null, null, null, null, null, 'DE-V', :'H0');
insert into public.inbox_drafts (user_id, sync_id, amount, note, status_raw, source_type_raw, date, source_scheduled_payment_ref, approved_transaction_ref, split_settlement_id, created_at, hlc) values
 (:'U', 'ffffffff-0000-0000-0000-000000000001', 25, 'YAPE', 'pending', 'emailAlert', '2026-12-28T15:00:00Z', null, null, null, '2026-12-28T15:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000002', 25, 'YAPE', 'pending', 'emailAlert', '2026-12-28T15:00:00Z', null, null, null, '2026-12-28T15:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000003', 40, 'préstamo', 'approved', 'groupSettlement', '2026-12-12T05:00:00Z', null, t_id('09'), 'S1', '2026-12-12T05:00:00Z', :'H0');

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set otra '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
select set_config('request.jwt.claims', :'web', false);

-- 1 · Quién ejecuta qué.
set role authenticated;
select t_expect($$select t_link('02', null, '01')$$, 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect($$select web_refund_contents(array[t_id('01')])$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_refund_release('11111111-1111-1111-1111-111111111111', 'X', array[t_id('02')], t_h())$$, 'permission denied%');
select t_expect($$select web_refund_join('11111111-1111-1111-1111-111111111111', t_id('02'), null, t_id('01'), t_h())$$, 'permission denied%');
select t_expect($$select web_upsert_tx_item(t_id('02'), t_col('refund_bag_id', '"X"'), t_h())$$, 'yala_not_allowed');
select t_expect($$select t_link('02', t_col('refund_bag_id', '"X"'), '01')$$, 'yala_not_allowed');

-- 2 · Unir un ingreso que ya estaba: la cena de 100 y los 30 de Ana.
select t_ok((t_link('02', null, '01') ->> 'noop')::boolean is false, 'unir');
select t_ok(t_como('01') = 'Restaurantes/Comida +' and t_como('02') = 'Restaurantes/Comida +', 'los dos unidos, con la categoría del gasto: ' || t_como('02'));
select t_ok((t_t('01')).refund_bag_id = (t_t('02')).refund_bag_id and (t_t('01')).refund_bag_id ~ '^[0-9A-F-]{36}$', 'el mismo texto, en mayúsculas como el iPhone');
select t_ok((t_t('01')).amount = -100 and (t_t('02')).amount = 30, 'los importes no se tocan');
select t_ok((t_link('02', null, '01') ->> 'noop')::boolean, 'unir otra vez no escribe nada');
-- Una nueva, en el mismo guardado; la categoría que traiga no cuenta.
select t_ok((t_link('10', t_nuevo('30') || t_cat(:'SUELDO', :'INGRESOS'), '01') ->> 'created')::boolean, 'crear unida');
select t_ok(t_como('10') = 'Restaurantes/Comida +' and (t_t('10')).refund_bag_id = (t_t('01')).refund_bag_id, 'nueva con la categoría del gasto');
-- Editar y unir a la vez; y cambiar de gasto.
select t_ok((t_link('10', t_money('25'), '03') ->> 'created')::boolean is false, 'cambiar de gasto');
select t_ok((t_t('10')).amount = 25 and t_como('10') = 'Hotel/Viajes +' and (t_t('10')).refund_bag_id = (t_t('03')).refund_bag_id, 'ahora es del hotel');
select t_ok((t_t('10')).refund_bag_id <> (t_t('01')).refund_bag_id, 'cada gasto con su unión');
select t_link('10', null, '01');

-- 3 · Lo que no puede ser, y no deja nada a medias.
select t_expect($$select t_link('02', null, '04')$$, 'yala_not_allowed');
select t_expect($$select t_link('02', null, '06')$$, 'yala_not_allowed');
select t_expect($$select t_link('02', null, '07')$$, 'yala_not_allowed');
select t_expect($$select t_link('02', null, '10')$$, 'yala_not_allowed');
select t_expect($$select t_link('05', null, '01')$$, 'yala_not_allowed');
select t_expect($$select t_link('08', null, '01')$$, 'yala_not_allowed');
select t_expect($$select t_link('09', null, '01')$$, 'yala_not_allowed');
select t_expect($$select t_link('03', null, '01')$$, 'yala_not_allowed');
select t_expect($$select t_link('01', null, '01')$$, 'yala_bad_request');
select t_expect($$select t_link('02', null, '77')$$, 'yala_not_found');
select t_expect($$select t_link('11', t_nuevo('-30'), '03')$$, 'yala_not_allowed');
select t_expect($$select t_link('11', t_money('30'), '03')$$, 'yala_bad_request');
select t_ok((t_t('11')).sync_id is null and t_como('08') = 'Sueldo/Ingresos', 'un intento que falla no deja nada');
-- Lo de otra persona no existe para ti.
select t_expect($$select t_link('02', null, '0b')$$, 'yala_not_found');
select t_expect($$select web_unlink_refund(t_id('0c'), null, t_h())$$, 'yala_not_found');
select t_ok(web_refund_contents(array[t_id('0b'), t_id('0c')]) = '{"loose":0,"follows":[],"home":"Reembolsos"}', 'contar lo ajeno da cero');
select t_ok((web_delete_with_refunds(array[t_id('0b')], true, t_h()) ->> 'deleted')::int = 0, 'borrar lo ajeno no borra');
select set_config('request.jwt.claims', :'otra', false);
select t_expect($$select t_link('0c', null, '01')$$, 'yala_not_found');
select t_ok((t_t('0b')).refund_bag_id = 'DE-V' and not (t_t('0b')).deleted and not (t_t('0c')).deleted, 'lo de la otra persona sigue igual');
select set_config('request.jwt.claims', :'web', false);

-- 4 · Cambiar la categoría del gasto: sus devoluciones la siguen, también al editar varios y al deshacer.
select web_upsert_tx_item(t_id('01'), t_cat(:'HOTEL', :'VIAJES'), t_h());
select t_ok(t_como('02') = 'Hotel/Viajes +' and t_como('10') = 'Hotel/Viajes +', 'siguen al gasto');
select web_upsert_tx_item(t_id('01'), t_col('note', '"Cena"'), t_h());
select t_ok((t_t('02')).note is null, 'la nota no');
select t_ok((web_edit_records(jsonb_build_array(
  jsonb_build_object('id', t_id('02'), 'seq', (t_t('02')).server_seq, 'fields', t_cat(:'REST', :'COMIDA')),
  jsonb_build_object('id', t_id('01'), 'seq', (t_t('01')).server_seq, 'fields', t_cat(:'REST', :'COMIDA'))), false, t_h()) ->> 'changed')::int = 2, 'varios: el gasto y una de las suyas');
select t_ok(t_como('01') = 'Restaurantes/Comida +' and t_como('02') = 'Restaurantes/Comida +' and t_como('10') = 'Restaurantes/Comida +', 'y la otra también los sigue');
select t_ok(web_refund_contents(array[t_id('01'), t_id('02')]) = '{"loose":1,"follows":[],"home":"Reembolsos"}', 'con el gasto elegido, una se quedaría sola');
select t_ok(web_refund_contents(array[t_id('02'), t_id('0a'), t_id('03')]) -> 'follows' = jsonb_build_array(t_id('02')), 'sigue a un gasto no elegido; la huérfana no');
-- Deshacer varios cuando alguien tocó el gasto después: él se queda como está, y la suya con él.
create temp table hecho as select web_edit_records(jsonb_build_array(
  jsonb_build_object('id', t_id('01'), 'seq', (t_t('01')).server_seq, 'fields', t_cat(:'HOTEL', :'VIAJES')),
  jsonb_build_object('id', t_id('02'), 'seq', (t_t('02')).server_seq, 'fields', t_cat(:'HOTEL', :'VIAJES'))), false, t_h()) -> 'rows' as r;
select web_upsert_tx_item(t_id('01'), t_col('note', '"otra"'), t_h());
select t_ok((web_edit_records((select jsonb_agg(x || jsonb_build_object('fields', t_cat(:'REST', :'COMIDA'))) from hecho, jsonb_array_elements(r) x), true, t_h()) ->> 'skipped')::int = 1, 'el gasto no vuelve');
select t_ok(t_como('01') = 'Hotel/Viajes +' and t_como('02') = 'Hotel/Viajes +' and t_como('10') = 'Hotel/Viajes +', 'deshacer no la separa de su gasto: ' || t_como('02'));
select web_upsert_tx_item(t_id('01'), t_cat(:'REST', :'COMIDA'), t_h());

-- 5 · Quitar una: el gasto recupera su monto y ella va a «Reembolsos».
select t_ok((web_unlink_refund(t_id('10'), null, t_h()) ->> 'noop')::boolean is false, 'quitar');
select t_ok(t_como('10') = 'Reembolsos/Ingresos' and t_como('01') = 'Restaurantes/Comida +' and t_como('02') = 'Restaurantes/Comida +', 'solo ella');
select t_ok((web_unlink_refund(t_id('10'), null, t_h()) ->> 'noop')::boolean, 'quitar otra vez no hace nada');
select t_link('10', null, '01');
select web_unlink_refund(t_id('10'), t_cat(:'SUELDO', :'INGRESOS') || t_col('note', '"regalo"'), t_h());
select t_ok(t_como('10') = 'Sueldo/Ingresos' and (t_t('10')).note = 'regalo', 'con otra categoría elegida, esa');
select t_expect($$select web_unlink_refund(t_id('01'), null, t_h())$$, 'yala_not_allowed');
select t_link('10', null, '01');

-- 6 · El gasto pasa a ingreso, y una devolución pasa a gasto.
select web_upsert_tx_item(t_id('02'), t_money('-30'), t_h());
select t_ok(t_como('02') = 'Restaurantes/Comida', 'una devolución que pasa a gasto sale de la unión');
select web_upsert_tx_item(t_id('02'), t_money('30'), t_h());
select t_link('02', null, '01');
select web_upsert_tx_item(t_id('01'), t_money('100') || t_cat(:'SUELDO', :'INGRESOS'), t_h());
select t_ok(t_como('01') = 'Sueldo/Ingresos' and t_como('02') = 'Reembolsos/Ingresos' and t_como('10') = 'Reembolsos/Ingresos', 'el gasto que pasa a ingreso suelta las suyas');
-- Un gasto con devoluciones se vuelve devolución de otro, en un paso.
select web_upsert_tx_item(t_id('01'), t_money('-100') || t_cat(:'REST', :'COMIDA'), t_h());
select t_link('02', null, '01');
select t_link('01', t_money('100'), '03');
select t_ok(t_como('01') = 'Hotel/Viajes +' and (t_t('01')).refund_bag_id = (t_t('03')).refund_bag_id and t_como('02') = 'Reembolsos/Ingresos', 'pasa a ser devolución del hotel');
select web_unlink_refund(t_id('01'), t_money('-100') || t_cat(:'REST', :'COMIDA'), t_h());
select t_ok(t_como('01') = 'Restaurantes/Comida', 'y vuelve a ser la cena');

-- 7 · Dos gastos en la misma unión (dos teléfonos sin conexión): manda el más antiguo.
select t_link('02', null, '01');
reset role;
update public.tx_items set refund_bag_id = (t_t('01')).refund_bag_id where sync_id = t_id('03');
set role yala_web;
select web_upsert_tx_item(t_id('03'), t_cat(:'HOTEL', :'VIAJES') || t_col('note', '"x"'), t_h());
select t_ok(t_como('02') = 'Restaurantes/Comida +', 'el que no manda no lleva categoría');
select t_link('10', null, '03');
select t_ok((t_t('03')).refund_bag_id <> (t_t('01')).refund_bag_id and (t_t('10')).refund_bag_id = (t_t('03')).refund_bag_id, 'el que no manda estrena unión');
reset role;
update public.tx_items set refund_bag_id = (t_t('01')).refund_bag_id where sync_id in (t_id('03'), t_id('10'));
set role yala_web;
select t_link('03', t_money('20'), '01');
select t_ok((t_t('03')).refund_bag_id = (t_t('01')).refund_bag_id and t_como('03') = 'Restaurantes/Comida +', 'el segundo gasto pasa a devolución del primero');
select web_unlink_refund(t_id('03'), t_money('-200') || t_cat(:'HOTEL', :'VIAJES'), t_h());

-- 8 · Guardar un ingreso de la Bandeja como devolución.
\set COLS '{"account_ref":"aaaaaaaa-0000-0000-0000-000000000001","subcategory_ref":null,"cached_subcategory_name":"Devolución de gasto • Cena"}'
select web_approve_refund_draft('ffffffff-0000-0000-0000-000000000001', t_id('12'), t_nuevo('25'), t_id('01'), :'COLS', null, t_h());
select t_ok(t_como('12') = 'Restaurantes/Comida +' and (t_t('12')).refund_bag_id = (t_t('01')).refund_bag_id and (t_t('12')).amount = 25, 'el registro nace unido');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000001')).status_raw = 'approved' and (t_d('ffffffff-0000-0000-0000-000000000001')).approved_transaction_ref = t_id('12'), 'y el pendiente, guardado');
select t_expect($$select web_approve_refund_draft('ffffffff-0000-0000-0000-000000000002', t_id('13'), t_nuevo('25'), t_id('04'), '{}', null, t_h())$$, 'yala_not_allowed');
select t_expect($$select web_approve_refund_draft('ffffffff-0000-0000-0000-000000000002', t_id('13'), t_nuevo('25'), t_id('77'), '{}', null, t_h())$$, 'yala_not_found');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000002')).status_raw = 'pending' and (t_t('13')).sync_id is null, 'si el gasto no vale, el pendiente sigue ahí');

-- 9 · Eliminar. 01 tiene 02, 10 y 12.
select t_ok(web_refund_contents(array[t_id('01')]) -> 'loose' = '3', 'tres devoluciones');
create temp table antes as select t_saldo() as s;
select web_delete_tx_item(t_id('12'), t_h());
select t_ok(t_como('12') = 'borrado' and t_como('01') = 'Restaurantes/Comida +' and (t_t('01')).amount = -100, 'eliminar una devolución deja el gasto');
select t_ok(t_saldo() = (select s - 25 from antes), 'solo sale su dinero');
-- Solo el gasto.
select t_ok(web_delete_with_refunds(array[t_id('01')], false, t_h()) @> '{"deleted":1,"refunds":0}', 'solo el gasto');
select t_ok(t_como('01') = 'borrado' and t_como('02') = 'Reembolsos/Ingresos' and t_como('10') = 'Reembolsos/Ingresos', 'las suyas quedan en «Reembolsos»');
select t_ok(t_saldo() = (select s - 25 + 100 from antes), 'las devoluciones siguen en la cuenta');
-- Con sus devoluciones.
select t_link('02', null, '03');
select t_link('10', null, '03');
select t_ok(web_delete_with_refunds(array[t_id('03'), t_id('10')], true, t_h()) @> '{"deleted":3,"refunds":1}', 'el gasto y las suyas, sin contar dos veces la elegida');
select t_ok(t_como('02') = 'borrado' and t_como('03') = 'borrado' and t_como('10') = 'borrado', 'todo fuera');
-- Un gasto de grupo no se borra, y sus devoluciones (unidas en otra versión) tampoco.
reset role;
update public.tx_items set refund_bag_id = 'GRUPO' where sync_id in (t_id('06'), t_id('0a'));
set role yala_web;
select t_ok(web_delete_with_refunds(array[t_id('06')], true, t_h()) @> '{"deleted":0,"group":1,"refunds":0}' and t_como('0a') = 'Restaurantes/Comida +', 'lo de un grupo se queda');
select t_expect($$select web_delete_with_refunds('{}', true, t_h())$$, 'yala_bad_request');
select t_expect($$select web_delete_with_refunds(array[t_id('06')], null, t_h())$$, 'yala_bad_request');

-- 10 · Sin «Reembolsos» (borrada o renombrada): sin categoría, que en positivo también es ingreso.
select t_link('20', t_nuevo('9'), '21') from (select web_upsert_tx_item(t_id('21'), t_nuevo('-10') || t_cat('cccccccc-0000-0000-0000-000000000002', 'cccccccc-0000-0000-0000-000000000001'), t_h())) x;
reset role;
update public.subcategories set name = 'Me devuelven' where sync_id = :'REEMB';
set role yala_web;
select web_delete_tx_item(t_id('21'), t_h());
select t_ok(t_como('20') = '-/-' and not (t_t('20')).deleted, 'sin «Reembolsos», sin categoría: ' || t_como('20'));
select t_ok(web_refund_contents(array[t_id('20')]) -> 'home' = 'null', 'y se sabe');
-- Con el iCloud volviendo, nada escribe.
reset role;
update public.profiles set reverse_frozen_at = now() where id = :'U';
set role yala_web;
select t_expect($$select t_link('20', null, '21')$$, 'yala_account_reverting');
reset role;
update public.profiles set reverse_frozen_at = null where id = :'U';
update public.subcategories set name = 'Reembolsos' where sync_id = :'REEMB';
select 'TODO VERDE';
