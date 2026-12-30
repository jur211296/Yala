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
create function public.t_t(p_n text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = ('bbbbbbbb-0000-0000-0000-0000000000' || p_n)::uuid $$;
create function public.t_id(p_n text) returns uuid language sql immutable as $$ select ('bbbbbbbb-0000-0000-0000-0000000000' || p_n)::uuid $$;
create function public.t_money(p_amount text) returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false)) $$;
create function public.t_col(p_col text, p_val jsonb) returns jsonb language sql as $$ select jsonb_build_object(p_col, jsonb_build_object(p_col, p_val)) $$;
-- Un cambio con la versión de ahora.
create function public.t_e(p_n text, p_fields jsonb) returns jsonb language sql as $$ select jsonb_build_object('id', t_id(p_n), 'seq', (t_t(p_n)).server_seq, 'fields', p_fields) $$;
create function public.t_editar(p_edits jsonb, p_undo boolean default false) returns jsonb language sql as $$
  select web_edit_records(p_edits, p_undo, '2026-12-29T17:00:00.000Z-0000-0eb0000000000001') $$;
create function public.t_borrar(p_ids uuid[]) returns jsonb language sql as $$ select web_delete_records(p_ids, '2026-12-29T17:00:00.000Z-0000-0eb0000000000001') $$;
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.proname like 't\_%' and p.pronamespace = 'public'::regnamespace loop
    execute 'grant execute on function ' || f || ' to public'; end loop; end $$;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set BCP 'aaaaaaaa-0000-0000-0000-000000000001'
\set EFE 'aaaaaaaa-0000-0000-0000-000000000002'
\set WISE 'aaaaaaaa-0000-0000-0000-000000000003'
\set VIEJA 'aaaaaaaa-0000-0000-0000-000000000006'
\set SIS 'aaaaaaaa-0000-0000-0000-000000000007'
\set CAT 'cccccccc-0000-0000-0000-000000000001'
\set SUB 'cccccccc-0000-0000-0000-000000000002'
\set PRESTAMO 'cccccccc-0000-0000-0000-000000000003'
\set TAG 'eeeeeeee-0000-0000-0000-000000000001'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (:'U', :'BCP', 'BCP', 'PEN', false, false, :'H0'), (:'U', :'EFE', 'Efectivo', 'PEN', false, false, :'H0'), (:'U', :'WISE', 'Wise', 'USD', false, false, :'H0'),
 (:'U', :'VIEJA', 'Vieja', 'PEN', true, false, :'H0'), (:'U', :'SIS', 'Grupos PEN', 'PEN', false, true, :'H0');
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (:'U', :'CAT', 'Transporte', false, :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, is_system, hlc) values
 (:'U', :'SUB', 'Taxi', :'CAT', false, :'H0'), (:'U', :'PRESTAMO', 'Préstamo a grupos', :'CAT', true, :'H0');
insert into public.tags (user_id, sync_id, name, hlc) values (:'U', :'TAG', 'viaje', :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, subcategory_ref, balance_adjustment_type, transfer_pair_id, split_expense_id, split_settlement_id, split_group_zone_id, split_lines_raw, note, hlc) values
 (:'U', t_id('01'), -10, 'PEN', '2026-12-10T05:00:00Z', :'BCP', null, null, null, null, null, null, null, 'a', :'H0'),
 (:'U', t_id('02'), -20, 'PEN', '2026-12-10T05:00:00Z', :'BCP', null, null, null, null, null, null, null, 'b', :'H0'),
 (:'U', t_id('03'), -550, 'PEN', '2026-12-11T05:00:00Z', :'BCP', null, 'transfer', 'PAR-1', null, null, null, null, null, :'H0'),
 (:'U', t_id('04'), 550, 'PEN', '2026-12-11T05:00:00Z', :'EFE', null, 'transfer', ' par-1 ', null, null, null, null, null, :'H0'),
 (:'U', t_id('05'), -60, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, null, 'G1', null, 'Z', null, null, :'H0'),
 (:'U', t_id('06'), -30, 'PEN', '2026-12-12T05:00:00Z', :'SIS', null, null, null, 'G2', null, 'Z', null, null, :'H0'),
 (:'U', t_id('07'), 30, 'PEN', '2026-12-12T05:00:00Z', :'SIS', :'PRESTAMO', null, null, 'G1', null, 'Z', null, null, :'H0'),
 (:'U', t_id('08'), -15, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, null, null, 'S1', 'Z', null, null, :'H0'),
 (:'U', t_id('09'), -15, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, null, null, null, null, '{"v":1,"of":"x"}', null, :'H0'),
 (:'U', t_id('0a'), -15, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, null, null, 'G3', null, 'Z', '{"v":1,"l":[{"a":"1"},{"a":"2"}]}', null, :'H0'),
 (:'U', t_id('0b'), 45, 'PEN', '2026-12-12T05:00:00Z', :'BCP', null, 'adjustment', null, null, null, null, null, null, :'H0'),
 (:'U', t_id('0c'), -5, 'PEN', '2026-12-12T05:00:00Z', :'VIEJA', null, null, null, null, null, null, null, null, :'H0'),
 (:'V', t_id('0f'), -99, 'PEN', '2026-12-12T05:00:00Z', null, null, null, null, null, null, null, null, null, :'H0');

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set otra '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
select set_config('request.jwt.claims', :'web', false);

-- 1 · Quién puede.
set role yala_mcp_reader;
select t_expect($$select web_records_contents(array[t_id('01')])$$, 'permission denied%');
select t_expect($$select t_borrar(array[t_id('01')])$$, 'permission denied%');
reset role;
set role yala_web;
select t_expect($$select web_record_columns()$$, 'permission denied%');

-- 2 · Leer: lo pedido y la otra pata, con su clase. Lo de otra persona no sale.
select t_ok(jsonb_array_length(web_records_contents(array[t_id('01'), t_id('0f')]) -> 'rows') = 1, 'lo ajeno sale');
select t_ok((select count(*) = 2 and count(*) filter (where (r ->> 'asked')::boolean) = 1 and count(distinct r ->> 'pair') = 1
               from jsonb_array_elements(web_records_contents(array[t_id('03')]) -> 'rows') r), 'la pareja no sale');
select t_ok((select string_agg(r ->> 'class', ',' order by r ->> 'id') = 'own,paid,share,locked,locked,locked,paid,own'
               from jsonb_array_elements(web_records_contents(array[t_id('01'), t_id('05'), t_id('06'), t_id('07'), t_id('08'), t_id('09'), t_id('0a'), t_id('0b')]) -> 'rows') r), 'las clases');
select t_expect($$select web_records_contents('{}')$$, 'yala_bad_request');

-- 3 · Editar varios: todo o nada.
select t_ok((t_editar(jsonb_build_array(t_e('01', t_col('note', '"x"')), t_e('02', t_col('note', '"x"')))) ->> 'changed')::int = 2, 'dos notas');
select t_ok((t_t('01')).note = 'x' and (t_t('02')).note = 'x', 'las notas no se guardaron');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('note', '"y"')), jsonb_build_object('id', t_id('02'), 'seq', 1, 'fields', t_col('note', '"y"'))))$$, 'yala_conflict');
select t_ok((t_t('01')).note = 'x', 'un conflicto dejó medio cambio');
select t_expect($$select t_editar(jsonb_build_array(jsonb_build_object('id', t_id('0f'), 'seq', 1, 'fields', t_col('note', '"y"'))))$$, 'yala_not_found');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('note', '"y"')), t_e('01', t_col('note', '"z"'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('transfer_pair_id', '"X"'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('installment_count', '3'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('need_override', '"mucha"'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('currency_code', '"USD"'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000006"'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000007"'))))$$, 'yala_bad_request');
select t_ok((t_editar(jsonb_build_array(t_e('01', t_col('need_override', '"opcional"') || t_col('tag_refs', '["eeeeeeee-0000-0000-0000-000000000001"]') || t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"')))) ->> 'changed')::int = 1, 'necesidad, etiqueta y categoría');

-- 4 · Una transferencia: S/ 550 pasan a S/ 500 en las dos patas; a medias, no.
select t_expect($$select t_editar(jsonb_build_array(t_e('03', t_money('-500.0000'))))$$, 'yala_bad_request');
select t_ok((t_t('03')).amount = -550, 'una pata sola se guardó');
select t_ok((t_editar(jsonb_build_array(t_e('03', t_money('-500.0000')), t_e('04', t_money('500.0000')))) ->> 'changed')::int = 2, 'las dos patas');
select t_ok((t_t('03')).amount = -500 and (t_t('04')).amount = 500, 'el monto nuevo');
select t_expect($$select t_editar(jsonb_build_array(t_e('04', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000001"'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('03', t_money('500.0000')), t_e('04', t_money('500.0000'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('03', t_col('date', '"2026-12-20T05:00:00.000Z"'))))$$, 'yala_bad_request');
select t_expect($$select t_editar(jsonb_build_array(t_e('03', t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"'))))$$, 'yala_not_allowed');
select t_ok((t_editar(jsonb_build_array(t_e('03', t_col('note', '"solo esta"')))) ->> 'changed')::int = 1, 'la nota de una pata');
select t_ok((t_editar(jsonb_build_array(t_e('04', t_money('130.0000') || t_col('currency_code', '"USD"') || t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000003"')))) ->> 'changed')::int = 1, 'el destino pasa a dólares');

-- 5 · Lo de un grupo.
select t_ok((t_editar(jsonb_build_array(t_e('05', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000002"') || t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"') || t_col('category_ref', '"cccccccc-0000-0000-0000-000000000001"')),
                                              t_e('06', t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"')))) ->> 'changed')::int = 2, 'clasificar lo de un grupo');
select t_expect($$select t_editar(jsonb_build_array(t_e('05', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000003"'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('05', t_money('-1.0000'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('05', t_col('note', '"n"'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('05', t_col('need_override', '"opcional"'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('06', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000001"'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('07', t_col('tag_refs', '[]'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('08', t_col('tag_refs', '[]'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('09', t_col('tag_refs', '[]'))))$$, 'yala_not_allowed');
select t_expect($$select t_editar(jsonb_build_array(t_e('0a', t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"'))))$$, 'yala_not_allowed');
select t_ok((t_editar(jsonb_build_array(t_e('0a', t_col('tag_refs', '["eeeeeeee-0000-0000-0000-000000000001"]')))) ->> 'changed')::int = 1, 'las etiquetas de una receta');

-- 6 · «Deshacer»: lo que cambió después no se pisa, ni la otra pata; y se puede volver a una cuenta archivada.
create temp table antes as select t_e('01', t_col('note', '"antes"')) as a, t_e('02', t_col('note', '"antes"')) as b, t_e('03', t_col('note', '"antes"')) as c, t_e('04', t_col('note', '"antes"')) as d;
select t_ok((t_editar(jsonb_build_array(t_e('02', t_col('note', '"otro"')), t_e('04', t_col('note', '"otro"')))) ->> 'changed')::int = 2, 'otro cambio');
create temp table r as select t_editar(jsonb_build_array(a, b, c, d), true) as x from antes;
select t_ok((select (x ->> 'changed')::int = 1 and (x ->> 'skipped')::int = 3 from r), 'cuántos volvieron');
select t_ok((t_t('01')).note = 'antes' and (t_t('02')).note = 'otro' and (t_t('03')).note = 'solo esta', 'deshacer pisó un cambio');
select t_ok((t_editar(jsonb_build_array(t_e('01', t_col('account_ref', '"aaaaaaaa-0000-0000-0000-000000000006"'))), true) ->> 'changed')::int = 1, 'volver a una cuenta archivada');

-- 7 · Borrar: con la pareja, sin lo de un grupo y sin fallar por uno que ya no está.
select t_ok(t_borrar(array[t_id('01'), t_id('03'), t_id('05'), t_id('09'), t_id('0f')]) @> '{"deleted":3,"group":2}', 'cuántos se borraron');
select t_ok((t_t('01')).deleted and (t_t('03')).deleted and (t_t('04')).deleted and not (t_t('05')).deleted and not (t_t('0f')).deleted, 'qué se borró');
select t_ok(t_borrar(array[t_id('01')]) @> '{"deleted":0,"noop":true}', 'borrar dos veces');
select t_expect($$select t_editar(jsonb_build_array(t_e('01', t_col('note', '"y"'))))$$, 'yala_not_found');
select t_expect($$select t_borrar('{}')$$, 'yala_bad_request');

-- 8 · Otra persona, y la cuenta volviendo a iCloud.
select set_config('request.jwt.claims', :'otra', false);
select t_ok(t_borrar(array[t_id('02')]) @> '{"deleted":0}', 'se borró lo de otra persona');
select t_expect($$select t_editar(jsonb_build_array(t_e('02', t_col('note', '"y"'))))$$, 'yala_not_found');
select set_config('request.jwt.claims', :'web', false);
reset role;
update public.profiles set reverse_frozen_at = now() where id = :'U';
set role yala_web;
select t_expect($$select t_borrar(array[t_id('02')])$$, 'yala_account_reverting');
select t_expect($$select web_records_contents(array[t_id('02')])$$, 'yala_account_reverting');
reset role;
update public.profiles set reverse_frozen_at = null;

-- 9 · Mil a la vez.
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, hlc)
 select :'U', ('dddddddd-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, -1, 'PEN', '2026-12-13T05:00:00Z', :'BCP', :'H0' from generate_series(1, 1000) n;
analyze public.tx_items;
set role yala_web;
do $$ declare t0 timestamptz := clock_timestamp(); t1 timestamptz; t2 timestamptz; v jsonb; ids uuid[]; begin
  select array_agg(('dddddddd-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid) into ids from generate_series(1, 1000) n;
  v := web_records_contents(ids);
  v := t_editar((select jsonb_agg(jsonb_build_object('id', r -> 'id', 'seq', r -> 'seq', 'fields', t_col('subcategory_ref', '"cccccccc-0000-0000-0000-000000000002"') || t_col('category_ref', '"cccccccc-0000-0000-0000-000000000001"'))) from jsonb_array_elements(v -> 'rows') r));
  t1 := clock_timestamp();
  if (v ->> 'changed')::int <> 1000 then raise exception 'FALLO: mil editados'; end if;
  if (t_borrar(ids) ->> 'deleted')::int <> 1000 then raise exception 'FALLO: mil borrados'; end if;
  t2 := clock_timestamp();
  raise notice 'TIEMPO mil registros: leer y editar % ms, borrar % ms', round(extract(epoch from t1 - t0) * 1000), round(extract(epoch from t2 - t1) * 1000);
end $$;
reset role;
\echo TODO VERDE
