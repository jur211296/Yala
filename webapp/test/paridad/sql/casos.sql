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
insert into public.profiles values ('11111111-1111-1111-1111-111111111111', 'complete', null),
                                   ('22222222-2222-2222-2222-222222222222', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc, server_seq) values
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000a', 'A', 'PEN', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000b', 'B', 'USD', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-0000-0000-0000-0000000000ee', 'Ajena', 'PEN', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
insert into public.subcategories (user_id, sync_id, name, hlc, server_seq) values ('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-000000000001', 'Café', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
insert into public.tags (user_id, sync_id, name, hlc, server_seq) values ('11111111-1111-1111-1111-111111111111', 'eeeeeeee-0000-0000-0000-000000000001', 'Viaje', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
-- Un favorito del iPhone con el reloj del FUTURO, uno ajeno y uno borrado.
insert into public.favorite_payments (user_id, sync_id, name, transaction_type, amount, display_order, created_at, hlc, field_hlcs, server_seq, deleted) values
 ('11111111-1111-1111-1111-111111111111', '99999999-0000-0000-0000-000000000001', 'Taxi', 'expense', 12, 1, '2026-12-01T00:00:00Z',
  '2099-01-01T00:00:00.000Z-0005-1111111111111111', '{"name":"2099-01-01T00:00:00.000Z-0005-1111111111111111"}', 1, false),
 ('22222222-2222-2222-2222-222222222222', '99999999-0000-0000-0000-000000000002', 'Ajeno', 'expense', 5, 0, '2026-12-01T00:00:00Z',
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, false),
 ('11111111-1111-1111-1111-111111111111', '99999999-0000-0000-0000-000000000003', 'Borrado', 'expense', 5, 0, '2026-12-01T00:00:00Z',
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, true);

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set H '2026-12-17T10:00:00.000Z-0000-0eb0000000000001'
\set N '77777777-0000-0000-0000-000000000001'

-- 1 · Nadie más ejecuta; la web no escribe la tabla a pelo; el conector sigue sin leerla.
set role authenticated;
select set_config('request.jwt.claims', :'web', false);
select t_expect($$select web_list_favorite_payments()$$, 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect($$select web_upsert_favorite_payment('77777777-0000-0000-0000-000000000001', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
select t_expect($$select web_delete_favorite_payment('99999999-0000-0000-0000-000000000001', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
select t_expect($$select count(*) from favorite_payments$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_personal_entities()$$, 'permission denied%');
select t_expect($$insert into favorite_payments (user_id, sync_id, hlc) values ('11111111-1111-1111-1111-111111111111', gen_random_uuid(), 'x')$$, 'permission denied%');

-- 2 · El guard: un token que no es de la web no lista.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web"}', false);
select t_expect($$select web_list_favorite_payments()$$, 'yala_not_authorized');
select set_config('request.jwt.claims', :'web', false);

-- 3 · Listar: solo los vivos de la persona, sin user_id ni relojes por columna.
select t_ok(jsonb_array_length(web_list_favorite_payments()) = 1, 'lista: uno vivo y propio');
select t_ok((web_list_favorite_payments() -> 0 ->> 'name') = 'Taxi', 'lista: el taxi');
select t_ok(not (web_list_favorite_payments() -> 0 ? 'user_id') and not (web_list_favorite_payments() -> 0 ? 'field_hlcs'), 'lista: sin user_id ni field_hlcs');

-- 4 · Crear: nombre y tipo obligatorios; dominio.
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"transaction_type":{"transaction_type":"expense"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"gasto"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"amount":{"amount":"0"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"need_override":{"need_override":"lujo"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"currency_code":{"currency_code":"pen"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"display_order":{"display_order":-1}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-0000000000ee"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"tag_refs":{"tag_refs":["eeeeeeee-0000-0000-0000-000000000009"]}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"transfer"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"},"destination_account_ref":{"destination_account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
-- Columna del servidor o que no existe: la forma la rechaza web6_01.
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"hlc":{"hlc":"x"}}', %L)$$, :'N', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"color":{"color":"x"}}', %L)$$, :'N', :'H'), 'yala_bad_request');

select t_ok((web_upsert_favorite_payment(:'N',
  '{"name":{"name":"Café"},"transaction_type":{"transaction_type":"expense"},"amount":{"amount":"8.5000"},"currency_code":{"currency_code":"PEN"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"},"subcategory_ref":{"subcategory_ref":"dddddddd-0000-0000-0000-000000000001"},"tag_refs":{"tag_refs":["eeeeeeee-0000-0000-0000-000000000001"]},"need_override":{"need_override":"opcional"},"note":{"note":"con leche"},"display_order":{"display_order":0},"created_at":{"created_at":"2026-12-18T08:00:00.000Z"}}',
  :'H') ->> 'created')::boolean, 'crear favorito de gasto');
select t_ok(jsonb_array_length(web_list_favorite_payments()) = 2, 'lista: ya son dos');
select t_ok((web_list_favorite_payments() -> 0 ->> 'name') = 'Café', 'lista: por display_order');
reset role;
select t_ok((select amount = 8.5 and field_hlcs ? 'amount' and field_hlcs ? 'tag_refs' from favorite_payments where sync_id = :'N'), 'guardado con sus relojes por columna');
set role yala_web;

-- 5 · Editar: solo lo que llega; una transferencia con el mismo origen y destino, no.
select t_ok(not (web_upsert_favorite_payment(:'N', '{"display_order":{"display_order":5}}', '2026-12-17T10:00:01.000Z-0000-0eb0000000000001') ->> 'created')::boolean, 'reordenar');
select t_ok((web_list_favorite_payments() -> 0 ->> 'name') = 'Taxi', 'el orden cambió');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"transaction_type":{"transaction_type":"transfer"},"destination_account_ref":{"destination_account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"}}', %L)$$, :'N', '2026-12-17T10:00:02.000Z-0000-0eb0000000000001'), 'yala_bad_request');
select t_ok((web_upsert_favorite_payment(:'N', '{"transaction_type":{"transaction_type":"transfer"},"destination_account_ref":{"destination_account_ref":"aaaaaaaa-0000-0000-0000-00000000000b"},"amount":{"amount":null}}', '2026-12-17T10:00:03.000Z-0000-0eb0000000000001') ->> 'op') = 'upsert', 'pasar a transferencia y quitar el monto');
-- Un favorito del iPhone con el reloj del futuro: la edición de la web le gana igual.
select t_ok((web_upsert_favorite_payment('99999999-0000-0000-0000-000000000001', '{"name":{"name":"Taxi al trabajo"}}', :'H') ->> 'hlc') > '2099-01-01T00:00:00.000Z-0005', 'el reloj sube por encima de la fila');
reset role;
select t_ok((select name from favorite_payments where sync_id = '99999999-0000-0000-0000-000000000001') = 'Taxi al trabajo', 'editado aunque el iPhone iba adelantado');
select t_ok((select amount is null and destination_account_ref = 'aaaaaaaa-0000-0000-0000-00000000000b' from favorite_payments where sync_id = :'N'), 'monto quitado, destino puesto');
set role yala_web;

-- 6 · Borrar: tombstone; lo ajeno, lo borrado y lo inexistente son yala_not_found; no se resucita.
select t_expect($$select web_delete_favorite_payment('99999999-0000-0000-0000-000000000002', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_expect($$select web_delete_favorite_payment('99999999-0000-0000-0000-000000000003', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_expect($$select web_delete_favorite_payment('99999999-0000-0000-0000-0000000000ff', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_ok((web_delete_favorite_payment(:'N', '2026-12-17T10:00:05.000Z-0000-0eb0000000000001') ->> 'op') = 'tombstone', 'borrar favorito');
select t_ok(jsonb_array_length(web_list_favorite_payments()) = 1, 'lista: vuelve a uno');
select t_expect(format($$select web_upsert_favorite_payment(%L, '{"name":{"name":"Otra vez"}}', %L)$$, :'N', '2026-12-17T10:00:06.000Z-0000-0eb0000000000001'), 'yala_not_found');

-- 7 · El ajeno no cambió, y la cuenta congelada no lista ni escribe.
reset role;
select t_ok((select name from favorite_payments where sync_id = '99999999-0000-0000-0000-000000000002') = 'Ajeno', 'lo ajeno no se toca');
update public.profiles set reverse_frozen_at = now() where id = '11111111-1111-1111-1111-111111111111';
set role yala_web;
select t_expect($$select web_list_favorite_payments()$$, 'yala_account_reverting');
reset role;

select 'TODO VERDE';
