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
\set CAFE 'dddddddd-0000-0000-0000-000000000001'
\set TAXI 'dddddddd-0000-0000-0000-000000000002'
\set M '99999999-0000-0000-0000-000000000001'

-- 1 · Solo la web, y con un token de la web.
select set_config('request.jwt.claims', :'web', false);
set role authenticated;
select t_expect(format($$select web_learn_choice('88888888-0000-0000-0000-000000000001', 'X', 'X', %L, %L)$$, :'TAXI', :'H'), 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect(format($$select web_learn_choice('88888888-0000-0000-0000-000000000001', 'X', 'X', %L, %L)$$, :'TAXI', :'H'), 'permission denied%');
reset role; set role yala_web;
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web"}', false);
select t_expect(format($$select web_learn_choice('88888888-0000-0000-0000-000000000001', 'X', 'X', %L, %L)$$, :'TAXI', :'H'), 'yala_not_authorized');
select set_config('request.jwt.claims', :'web', false);

-- 2 · La misma categoría suma una aprobación y guarda cómo venía escrito, aunque el iPhone lleve el reloj adelantado.
select t_ok(web_learn_choice('88888888-0000-0000-0000-000000000001', 'TAMBO', 'TAMBO MIRAFLORES', :'CAFE', :'H') ->> 'estado' = 'aprendido', 'misma categoría');
reset role;
select t_ok((select count_approved = 4 and count_corrected = 0 and subcategory_ref::text = :'CAFE' and aliases = array['TAMBO+', 'TAMBO MIRAFLORES'] from merchant_memory where sync_id = :'M'), 'suma una aprobación');
set role yala_web;

-- 3 · Otra categoría corrige: cambia la que se propone y no suma aprobaciones. El nombre repetido no se duplica.
select t_ok(web_learn_choice('88888888-0000-0000-0000-000000000001', 'TAMBO', 'TAMBO+', :'TAXI', :'H') ->> 'estado' = 'corregido', 'otra categoría');
reset role;
select t_ok((select count_approved = 4 and count_corrected = 1 and subcategory_ref::text = :'TAXI' and aliases = array['TAMBO+', 'TAMBO MIRAFLORES'] and last_approved_at > '2026-12-02' from merchant_memory where sync_id = :'M'), 'corrige la categoría');
select t_ok((select server_seq > 1 from merchant_memory where sync_id = :'M'), 'el iPhone la recibe');
set role yala_web;
select t_ok(web_merchant_memory() = jsonb_build_array(jsonb_build_object('nombre', 'TAMBO', 'subcategoria', :'TAXI')), 'la web ya propone la nueva');

-- 4 · Un comercio nuevo se crea; con un id ocupado, no.
select t_ok(web_learn_choice('88888888-0000-0000-0000-000000000002', 'UBER TRIP', 'UBER *TRIP', :'TAXI', :'H') ->> 'estado' = 'creado', 'crea');
reset role;
select t_ok((select count_approved = 1 and count_corrected = 0 and aliases = array['UBER *TRIP'] from merchant_memory where sync_id = '88888888-0000-0000-0000-000000000002'), 'el nuevo queda como en el iPhone');
set role yala_web;
select t_expect(format($$select web_learn_choice('88888888-0000-0000-0000-000000000002', 'OTRO', 'OTRO', %L, %L)$$, :'TAXI', :'H'), 'yala_conflict');

-- 5 · Lo que no vale, y lo ajeno no se toca.
select t_expect(format($$select web_learn_choice('88888888-0000-0000-0000-000000000003', ' ', 'X', %L, %L)$$, :'TAXI', :'H'), 'yala_bad_request');
select t_expect(format($$select web_learn_choice('88888888-0000-0000-0000-000000000003', 'X', 'X', 'dddddddd-0000-0000-0000-000000000009', %L)$$, :'H'), 'yala_bad_request');
select t_ok(web_learn_choice('88888888-0000-0000-0000-000000000004', 'AJENO', 'AJENO', :'TAXI', :'H') ->> 'estado' = 'creado', 'un nombre que otra persona ya tiene se crea aparte');
reset role;
select t_ok((select count_approved = 1 and count_corrected = 0 and subcategory_ref::text = :'CAFE' from merchant_memory where sync_id = '99999999-0000-0000-0000-000000000002'), 'la ajena sigue igual');
