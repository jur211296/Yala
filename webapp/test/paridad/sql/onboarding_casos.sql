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

-- A: nunca activó la nube (sin fila). B: fila ligera de Grupos. C: completa, nacida en un iPhone y aún sin subir nada.
-- D: volvió a iCloud (congelada). E: otro teléfono la está migrando.
insert into auth.users values ('11111111-1111-1111-1111-111111111111'), ('22222222-2222-2222-2222-222222222222'),
  ('33333333-3333-3333-3333-333333333333'), ('44444444-4444-4444-4444-444444444444'), ('55555555-5555-5555-5555-555555555555');
insert into public.profiles (id, kind, leader_device_id, personal_claimed_at) values
  ('22222222-2222-2222-2222-222222222222', 'groups_only', null, null),
  ('33333333-3333-3333-3333-333333333333', 'complete', 'A1B2C3D4-0000-0000-0000-000000000000', now());
insert into public.profiles (id, kind, reverse_frozen_at, reverted_at, personal_claimed_at) values
  ('44444444-4444-4444-4444-444444444444', 'groups_only', now(), now(), now());
insert into public.profiles (id, kind, leader_device_id, migration_in_progress, personal_claimed_at) values
  ('55555555-5555-5555-5555-555555555555', 'complete', 'IPHONE-LIDER', true, now());

\set webA '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set webB '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set webC '{"sub":"33333333-3333-3333-3333-333333333333","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set webD '{"sub":"44444444-4444-4444-4444-444444444444","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set webE '{"sub":"55555555-5555-5555-5555-555555555555","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set H '2026-12-18T10:00:00.000Z-0000-0eb0000000000001'

-- 1 · Nadie más ejecuta; las internas, nadie.
set role authenticated;
select set_config('request.jwt.claims', :'webA', false);
select t_expect($$select web_activate_cloud_account('web:abcdef', 'apple')$$, 'permission denied%');
select t_expect($$select web_onboarding_state()$$, 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect($$select web_activate_cloud_account('web:abcdef', 'apple')$$, 'permission denied%');
select t_expect($$select web_onboarding_seed('{}', '2026-12-18T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_onboarding_virgin('11111111-1111-1111-1111-111111111111')$$, 'permission denied%');
select t_expect($$select web_onboarding_cols_ok('{}', array['name'])$$, 'permission denied%');
select t_expect($$select claim_account('web:abcdef', 'apple')$$, 'permission denied%');
select t_expect($$insert into profiles (id, kind) values ('11111111-1111-1111-1111-111111111111', 'complete')$$, 'permission denied%');

-- 2 · Un token que no es de la web no activa ni pregunta.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web"}', false);
select t_expect($$select web_activate_cloud_account('web:abcdef', 'apple')$$, 'yala_not_authorized');
select t_expect($$select web_onboarding_state()$$, 'yala_not_authorized');

-- 3 · A, sin nube: el estado lo dice; la semilla no corre sin cuenta completa; entradas malas.
select set_config('request.jwt.claims', :'webA', false);
select t_ok(web_onboarding_state() = '{"kind":"none","pendiente":false}'::jsonb, 'A: sin fila es none, no pendiente');
select t_expect($$select web_onboarding_seed('{"categories":[],"subcategories":[],"accounts":[],"opening":[]}', '2026-12-18T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_authorized');
select t_expect($$select web_activate_cloud_account('iphone-1', 'apple')$$, 'yala_bad_request');
select t_expect($$select web_activate_cloud_account('web:abcdef', 'github')$$, 'yala_bad_request');
select t_expect($$select web_activate_cloud_account(null, 'apple')$$, 'yala_bad_request');

-- 4 · A activa: queda completa, la lidera la web y está pendiente. Repetir no cambia nada.
select t_ok(web_activate_cloud_account('web:abcdef', 'apple') = '{"state":"created","kind":"complete"}'::jsonb, 'A: activar crea la cuenta completa');
select t_ok(web_onboarding_state() = '{"kind":"complete","pendiente":true}'::jsonb, 'A: completa y pendiente de terminar el alta');
select t_ok((web_activate_cloud_account('web:abcdef', 'apple') ->> 'kind') = 'complete', 'A: activar otra vez es idempotente');
reset role;
select t_ok((select leader_device_id = 'web:abcdef' and provider = 'apple' and kind = 'complete' from profiles where id = '11111111-1111-1111-1111-111111111111'), 'A: la fila la lidera la web');
set role yala_web;
select set_config('request.jwt.claims', :'webA', false);

-- 5 · Paquetes malos: no escriben NADA (toda la función se deshace).
\set cat '{"id":"c0000000-0000-0000-0000-000000000001","fields":{"name":{"name":"Otros"},"color_hex":{"color_hex":"#64748B"},"is_income":{"is_income":false},"is_default_seed":{"is_default_seed":true},"is_visible":{"is_visible":true},"sort_order":{"sort_order":0},"icon_name":{"icon_name":"ellipsis.circle.fill"}}}'
\set sub '{"id":"50000000-0000-0000-0000-000000000001","fields":{"name":{"name":"Ajuste de saldo"},"is_default_seed":{"is_default_seed":true},"is_visible":{"is_visible":true},"sort_order":{"sort_order":0},"nature_raw_value":{"nature_raw_value":"sin_clasificacion"},"icon_name":{"icon_name":"plus.forwardslash.minus"},"category_ref":{"category_ref":"c0000000-0000-0000-0000-000000000001"}}}'
\set acc1 '{"id":"a0000000-0000-0000-0000-000000000001","fields":{"name":{"name":"Efectivo"},"type":{"type":"Efectivo"},"currency_code":{"currency_code":"PEN"}}}'
\set acc2 '{"id":"a0000000-0000-0000-0000-000000000002","fields":{"name":{"name":"Ahorros"},"type":{"type":"Cuenta de ahorros"},"currency_code":{"currency_code":"USD"}}}'
\set open1 '{"id":"70000000-0000-0000-0000-000000000001","fields":{"date":{"date":"2026-12-01T05:00:00.000Z"},"local_day":{"local_day":"2026-12-01"},"money":{"amount":"250.0000","amount_in_preferred_currency":"250.0000","preferred_currency_code":"PEN","exchange_rate":"1","is_exchange_rate_provisional":false},"currency_code":{"currency_code":"PEN"},"note":{"note":"Saldo inicial"},"category_ref":{"category_ref":"c0000000-0000-0000-0000-000000000001"},"subcategory_ref":{"subcategory_ref":"50000000-0000-0000-0000-000000000001"},"account_ref":{"account_ref":"a0000000-0000-0000-0000-000000000001"},"created_at":{"created_at":"2026-12-18T10:00:00.000Z"}}}'
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[{"id":"c0000000-0000-0000-0000-000000000001","fields":{"name":{"name":"X"},"is_system":{"is_system":true}}}],"subcategories":[],"accounts":[' || :'acc1' || '],"opening":[]}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[{"id":"50000000-0000-0000-0000-000000000009","fields":{"name":{"name":"Huérfana"},"category_ref":{"category_ref":"c0000000-0000-0000-0000-000000000099"}}}],"accounts":[' || :'acc1' || '],"opening":[]}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[],"opening":[]}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[' || :'acc2' || '],"opening":[' || :'open1' || ']}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[' || :'acc1' || '],"opening":[' || replace(:'open1', '"PEN"}', '"USD"}') || ']}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[' || :'acc1' || '],"opening":[' || replace(:'open1', '"250.0000"', '"0"') || ']}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[' || :'acc1' || '],"opening":[' || :'open1' || ',' || replace(:'open1', '70000000-0000-0000-0000-000000000001', '70000000-0000-0000-0000-000000000002') || ']}', :'H'), 'yala_bad_request');
select t_expect(format('select web_onboarding_seed(%L, %L)', '{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[' || :'acc1' || '],"opening":[' || replace(:'open1', '"note":{"note":"Saldo inicial"}', '"balance_adjustment_type":{"balance_adjustment_type":"transfer"}') || ']}', :'H'), 'yala_bad_request');
reset role;
select t_ok((select count(*) from categories) = 0 and (select count(*) from accounts) = 0 and (select count(*) from tx_items) = 0, 'paquetes malos: nada escrito');
set role yala_web;
select set_config('request.jwt.claims', :'webA', false);

-- 6 · El paquete bueno: semilla, dos cuentas y el saldo inicial de una, en una transacción.
select t_ok(web_onboarding_seed(('{"categories":[' || :'cat' || '],"subcategories":[' || :'sub' || '],"accounts":[' || :'acc1' || ',' || :'acc2' || '],"opening":[' || :'open1' || ']}')::jsonb, :'H')
  = '{"state":"creada","categories":1,"subcategories":1,"accounts":2,"opening":1}'::jsonb, 'A: la semilla escribe todo');
reset role;
select t_ok((select is_default_seed and not coalesce(is_system, false) from categories where sync_id = 'c0000000-0000-0000-0000-000000000001'), 'semilla: is_default_seed como el iPhone');
select t_ok((select balance_adjustment_type = 'initial_balance' and amount = 250 and account_ref = 'a0000000-0000-0000-0000-000000000001' from tx_items where sync_id = '70000000-0000-0000-0000-000000000001'), 'saldo inicial: registro de ajuste de la cuenta');
select t_ok((select count(*) from accounts where user_id = '11111111-1111-1111-1111-111111111111') = 2, 'dos cuentas');
set role yala_web;
select set_config('request.jwt.claims', :'webA', false);
select t_ok(web_onboarding_state() = '{"kind":"complete","pendiente":false}'::jsonb, 'A: con datos ya no está pendiente');
select t_ok(web_onboarding_seed(('{"categories":[' || :'cat' || '],"subcategories":[],"accounts":[' || :'acc1' || '],"opening":[]}')::jsonb, :'H') = '{"state":"ya_hecho"}'::jsonb, 'A: repetir no siembra dos veces');
-- El alta no abre la puerta al saldo inicial por las vías de siempre.
select t_expect($$select web_upsert_tx_item('70000000-0000-0000-0000-000000000009', '{"balance_adjustment_type":{"balance_adjustment_type":"initial_balance"}}', '2026-12-18T10:00:01.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');

-- 7 · B, ligera de Grupos: activar la promueve y queda pendiente.
select set_config('request.jwt.claims', :'webB', false);
select t_ok((web_activate_cloud_account('web:bbbbbb', 'google') ->> 'kind') = 'complete', 'B: la fila de Grupos pasa a completa');
select t_ok(web_onboarding_state() = '{"kind":"complete","pendiente":true}'::jsonb, 'B: pendiente');

-- 8 · C, nacida en un iPhone que aún no subió nada: nunca pendiente, y la semilla no corre.
select set_config('request.jwt.claims', :'webC', false);
select t_ok(web_onboarding_state() = '{"kind":"complete","pendiente":false}'::jsonb, 'C: la del iPhone no está pendiente');
select t_ok(web_onboarding_seed(('{"categories":[' || :'cat' || '],"subcategories":[],"accounts":[' || :'acc1' || '],"opening":[]}')::jsonb, :'H') = '{"state":"ya_hecho"}'::jsonb, 'C: la web no siembra encima');
reset role;
select t_ok((select count(*) from categories where user_id = '33333333-3333-3333-3333-333333333333') = 0, 'C: nada escrito');
set role yala_web;

-- 9 · D, congelada por la vuelta a iCloud: no se activa desde la web. E, migrando en otro teléfono: conflicto.
select set_config('request.jwt.claims', :'webD', false);
select t_expect($$select web_activate_cloud_account('web:dddddd', 'apple')$$, 'yala_account_reverting');
select set_config('request.jwt.claims', :'webE', false);
select t_expect($$select web_activate_cloud_account('web:eeeeee', 'apple')$$, 'yala_conflict');
select t_ok(web_onboarding_state() = '{"kind":"complete","pendiente":false}'::jsonb, 'E: migrando no está pendiente');
reset role;
select t_ok((select reverse_frozen_at is not null and kind = 'groups_only' from profiles where id = '44444444-4444-4444-4444-444444444444'), 'D: intacta');

select 'TODO VERDE';
