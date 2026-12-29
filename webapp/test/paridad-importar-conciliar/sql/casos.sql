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
grant execute on function public.t_expect(text, text) to public;
create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end $$;
grant execute on function public.t_ok(boolean, text) to public;

insert into auth.users values ('11111111-1111-1111-1111-111111111111'), ('22222222-2222-2222-2222-222222222222');
insert into public.profiles values ('11111111-1111-1111-1111-111111111111', 'complete', null), ('22222222-2222-2222-2222-222222222222', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc, server_seq) values
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000a', 'A', 'PEN', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-0000-0000-0000-0000000000ee', 'Ajena', 'PEN', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
insert into public.subcategories (user_id, sync_id, name, hlc, server_seq) values
 ('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-000000000001', 'Café', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-000000000002', 'Taxi', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
-- Un comercio del iPhone con el reloj del FUTURO y uno ajeno.
insert into public.merchant_memory (user_id, sync_id, merchant_canonical, subcategory_ref, count_approved, count_corrected, last_approved_at, aliases, hlc, field_hlcs, server_seq, deleted) values
 ('11111111-1111-1111-1111-111111111111', '99999999-0000-0000-0000-000000000001', 'TAMBO', 'dddddddd-0000-0000-0000-000000000001', 3, 0, '2026-12-01T00:00:00Z', array['TAMBO+'],
  '2099-01-01T00:00:00.000Z-0005-1111111111111111', '{"count_approved":"2099-01-01T00:00:00.000Z-0005-1111111111111111"}', 1, false),
 ('22222222-2222-2222-2222-222222222222', '99999999-0000-0000-0000-000000000002', 'AJENO', 'dddddddd-0000-0000-0000-000000000001', 1, 0, '2026-12-01T00:00:00Z', array['AJENO'],
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, false);

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set H '2026-12-29T10:00:00.000Z-0000-0eb0000000000001'
\set F '{"date":{"date":"2026-11-09T17:00:00.000Z"},"local_day":{"local_day":"2026-11-09"},"money":{"amount":"-12.0000","amount_in_preferred_currency":"-12.0000","exchange_rate":"1.00000000","preferred_currency_code":"PEN","is_exchange_rate_provisional":false},"currency_code":{"currency_code":"PEN"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"}}'

-- 1 · Nadie más ejecuta; la memoria no se lee ni se escribe a pelo; un token que no es de la web no pasa.
select set_config('request.jwt.claims', :'web', false);
set role authenticated;
select t_expect($$select web_import_special_ready()$$, 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect($$select web_merchant_memory()$$, 'permission denied%');
select t_expect($$select count(*) from merchant_memory$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select count(*) from merchant_memory$$, 'permission denied%');
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web"}', false);
select t_expect($$select web_import_special_ready()$$, 'yala_not_authorized');
select t_expect($$select web_merchant_memory()$$, 'yala_not_authorized');
select set_config('request.jwt.claims', :'web', false);
select t_ok((web_import_special_ready() ->> 'ready')::boolean, 'lista para importar ajustes');

-- 2 · Un ajuste: se crea con su tipo, reintentar no duplica y no pisa otro registro.
select t_ok(web_import_special('77777777-0000-0000-0000-000000000001', 'adjustment', :'F', :'H') ->> 'state' = 'creado', 'ajuste creado');
select t_ok((select balance_adjustment_type = 'adjustment' and amount = -12 and transfer_pair_id is null from tx_items where sync_id = '77777777-0000-0000-0000-000000000001'), 'ajuste guardado como ajuste');
select t_ok(web_import_special('77777777-0000-0000-0000-000000000001', 'adjustment', :'F', :'H') ->> 'state' = 'ya_estaba', 'reintento');
select t_expect(format($$select web_import_special('77777777-0000-0000-0000-000000000001', 'transfer', %L, %L)$$, :'F', :'H'), 'yala_conflict');
select t_ok(web_import_special('77777777-0000-0000-0000-000000000002', 'transfer', :'F', :'H') ->> 'state' = 'creado', 'transferencia sin pareja');
select t_expect(format($$select web_import_special('77777777-0000-0000-0000-000000000003', 'initial_balance', %L, %L)$$, :'F', :'H'), 'yala_bad_request');
select t_expect(format($$select web_import_special('77777777-0000-0000-0000-000000000003', 'adjustment', %L, %L)$$, replace(:'F', '00000000000a', '0000000000ee'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_import_special('77777777-0000-0000-0000-000000000003', 'adjustment', %L::jsonb || '{"transfer_pair_id":{"transfer_pair_id":"X"}}', %L)$$, :'F', :'H'), 'yala_not_allowed');

-- 3 · La memoria: solo la propia; un comercio que ya está suma y no cambia de subcategoría; uno nuevo se crea.
select t_ok(web_merchant_memory() = '[{"nombre":"TAMBO","subcategoria":"dddddddd-0000-0000-0000-000000000001"}]'::jsonb, 'lista la propia');
select t_ok((web_learn_merchants('[{"id":"88888888-0000-0000-0000-000000000001","nombre":"TAMBO","crudo":"TAMBO MIRAFLORES","subcategoria":"dddddddd-0000-0000-0000-000000000002"},{"id":"88888888-0000-0000-0000-000000000002","nombre":"UBER TRIP","crudo":"UBER *TRIP","subcategoria":"dddddddd-0000-0000-0000-000000000002"}]', :'H') ->> 'aprendidos')::int = 2, 'aprende dos');
select t_ok(jsonb_array_length(web_merchant_memory()) = 2, 'ya son dos');
reset role;
select t_ok((select count_approved = 4 and aliases = array['TAMBO+', 'TAMBO MIRAFLORES'] and subcategory_ref = 'dddddddd-0000-0000-0000-000000000001' from merchant_memory where sync_id = '99999999-0000-0000-0000-000000000001'), 'suma sin cambiar la subcategoría');
select t_ok((select count_approved = 1 and count_corrected = 0 and aliases = array['UBER *TRIP'] and merchant_canonical = 'UBER TRIP' from merchant_memory where sync_id = '88888888-0000-0000-0000-000000000002'), 'crea el nuevo');
set role yala_web;
select t_expect(format($$select web_learn_merchants('[]', %L)$$, :'H'), 'yala_bad_request');
select t_expect(format($$select web_learn_merchants('[{"id":"88888888-0000-0000-0000-000000000003","nombre":"X","crudo":"X","subcategoria":"dddddddd-0000-0000-0000-000000000009"}]', %L)$$, :'H'), 'yala_bad_request');
reset role;
