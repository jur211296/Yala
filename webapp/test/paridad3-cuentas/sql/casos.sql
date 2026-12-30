-- Casos de web9_24 (YAL-869). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web` con
-- los claims de la web; lo escrito se comprueba como `postgres`. Cada fallo sale como «FALLO …».
\pset tuples_only on
\pset format unaligned
create schema prueba;
grant usage on schema prueba to yala_web;
create table prueba.v (k text primary key, v uuid);
create sequence prueba.hs;
create function prueba.r(p_k text) returns uuid language sql stable security definer as $$ select v from prueba.v where k = p_k $$;
create function prueba.h() returns text language sql volatile security definer as
  $$ select to_char(clock_timestamp() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') || '-' || lpad(nextval('prueba.hs')::text, 4, '0') || '-0eb0000000000001' $$;
create function prueba.como(p_quien text, p_cliente text default '03e0f13b-818f-4a93-8e69-701ea6343fda') returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', prueba.r(p_quien), 'role', 'yala_web', 'client_id', p_cliente)::text, false) $$;
create function prueba.ok(p_cond boolean, p_que text) returns void language plpgsql as $$
begin if p_cond is distinct from true then raise exception 'FALLO: %', p_que; end if; end $$;
create function prueba.falla(p_sql text, p_msg text, p_que text) returns void language plpgsql as $$
declare v_fallo boolean := false;
begin
  begin execute p_sql;
  exception when others then
    if position(p_msg in sqlerrm) = 0 then raise exception 'FALLO: % — esperaba «%», salió «%»', p_que, p_msg, sqlerrm; end if;
    v_fallo := true;
  end;
  if not v_fallo then raise exception 'FALLO: % — no falló', p_que; end if;
end $$;
create function prueba.pref(p_quien text, p_clave text) returns text language sql security definer as $$
  select value from public.user_preferences where user_id = prueba.r(p_quien) and key = p_clave $$;
create function prueba.filas(p_quien text) returns bigint language sql security definer as $$
  select count(*) from public.user_preferences where user_id = prueba.r(p_quien) $$;
grant execute on all functions in schema prueba to yala_web;

insert into prueba.v values
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('G', 'aaaaaaaa-0000-4000-8000-000000000003');
insert into auth.users (id) select v from prueba.v;
insert into public.profiles (id, kind) select v, case when k = 'G' then 'groups_only' else 'complete' end from prueba.v;
insert into public.user_preferences (user_id, key, value, hlc) values
  (prueba.r('B'), 'accountCardDesigns', '{"AAAAAAAA-0000-4000-8000-0000000000B1":{"ch":true,"t":"gold"}}', prueba.h()),
  (prueba.r('B'), 'panelMoneyAccountOverrides', 'AAAAAAAA-0000-4000-8000-0000000000B1:1', prueba.h());
insert into prueba.v values ('visa', 'cccccccc-0000-4000-8000-000000000001'), ('bcp', 'bbbbbbbb-0000-4000-8000-000000000002'),
  ('grupos', 'cccccccc-0000-4000-8000-000000000003'), ('borrada', 'cccccccc-0000-4000-8000-000000000004'), ('ajena', 'cccccccc-0000-4000-8000-000000000005');

insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, deleted, hlc) values
  (prueba.r('A'), prueba.r('visa'), 'Visa', 'PEN', false, false, false, prueba.h()), (prueba.r('A'), prueba.r('bcp'), 'BCP', 'PEN', false, false, false, prueba.h()),
  (prueba.r('A'), prueba.r('grupos'), 'Grupos PEN', 'PEN', false, true, false, prueba.h()), (prueba.r('A'), prueba.r('borrada'), 'Vieja', 'PEN', false, false, true, prueba.h()),
  (prueba.r('B'), prueba.r('ajena'), 'Ajena', 'PEN', false, false, false, prueba.h());

set role yala_web;
select prueba.como('A');
-- El orden.
select prueba.ok(public.web_set_accounts_order('Sueldo|Efectivo|Ahorros, casa', prueba.h()) = '{"applied": true}'::jsonb
  and prueba.pref('A', 'accountsSortOrderNames') = 'Sueldo|Efectivo|Ahorros, casa', 'el orden, con el texto que lee el iPhone');
select prueba.falla(format($$select public.web_set_accounts_order('', %L)$$, prueba.h()), 'yala_bad_request', 'un orden vacío: la app no lo aplica');
select prueba.falla(format($$select public.web_set_accounts_order('A||B', %L)$$, prueba.h()), 'yala_bad_request', 'un nombre vacío en medio');
select prueba.falla($$select public.web_set_accounts_order('A|B', 'ayer')$$, 'yala_bad_request', 'un reloj que no lo es');
select prueba.ok(public.web_set_accounts_order('Z', '2020-01-01T00:00:00.000Z-0000-0eb0000000000001') = '{"applied": false}'::jsonb
  and prueba.pref('A', 'accountsSortOrderNames') = 'Sueldo|Efectivo|Ahorros, casa', 'lo que el iPhone escribió después manda');
-- «Tu dinero hoy»: cambia solo esa cuenta.
select prueba.ok(public.web_set_account_money(prueba.r('visa'), true, prueba.h()) = '{"applied": true}'::jsonb
  and prueba.pref('A', 'panelMoneyAccountOverrides') = 'CCCCCCCC-0000-4000-8000-000000000001:1', 'la tarjeta suma, con el id en mayúsculas de la app');
select prueba.ok(public.web_set_account_money(prueba.r('bcp'), false, prueba.h()) is not null
  and prueba.pref('A', 'panelMoneyAccountOverrides') = 'BBBBBBBB-0000-4000-8000-000000000002:0,CCCCCCCC-0000-4000-8000-000000000001:1', 'la segunda conserva la primera, en orden');
select prueba.ok(public.web_set_account_money(prueba.r('visa'), null, prueba.h()) is not null
  and prueba.pref('A', 'panelMoneyAccountOverrides') = 'BBBBBBBB-0000-4000-8000-000000000002:0', 'volver a lo de su tipo la quita');
select prueba.ok(public.web_set_account_money(prueba.r('bcp'), null, prueba.h()) is not null and prueba.pref('A', 'panelMoneyAccountOverrides') = '', 'sin ninguna, vacío');
select prueba.ok(public.web_set_account_money(prueba.r('grupos'), false, prueba.h()) is not null and prueba.pref('A', 'panelMoneyAccountOverrides') = 'CCCCCCCC-0000-4000-8000-000000000003:0', 'la de Grupos se elige, como en la app');
select prueba.ok(public.web_set_account_money(prueba.r('grupos'), null, prueba.h()) is not null and prueba.pref('A', 'panelMoneyAccountOverrides') = '', 'y vuelve a la de su tipo');
select prueba.falla(format($$select public.web_set_account_money(%L, true, %L)$$, prueba.r('borrada'), prueba.h()), 'yala_', 'una eliminada no');
select prueba.falla(format($$select public.web_set_account_money(%L, true, %L)$$, prueba.r('ajena'), prueba.h()), 'yala_not_found', 'la de otra persona no');
-- El diseño.
select prueba.ok(public.web_set_account_design(prueba.r('visa'), '{"t":"aurora","ch":true,"d":"1256"}', prueba.h()) = '{"applied": true}'::jsonb
  and prueba.pref('A', 'accountCardDesigns')::jsonb = '{"CCCCCCCC-0000-4000-8000-000000000001":{"t":"aurora","ch":true,"d":"1256"}}'::jsonb, 'el diseño, con las claves de la app');
select prueba.ok(public.web_set_account_design(prueba.r('bcp'), '{"t":"gold","ch":false,"c":"#0EA5E9","p":"dots","i":"airplane"}', prueba.h()) is not null
  and (select count(*) from jsonb_object_keys(prueba.pref('A', 'accountCardDesigns')::jsonb)) = 2, 'el de otra cuenta se conserva');
select prueba.ok(public.web_set_account_design(prueba.r('visa'), null, prueba.h()) is not null
  and prueba.pref('A', 'accountCardDesigns')::jsonb ? 'BBBBBBBB-0000-4000-8000-000000000002'
  and not prueba.pref('A', 'accountCardDesigns')::jsonb ? 'CCCCCCCC-0000-4000-8000-000000000001', 'volver al original quita solo la suya');
select prueba.ok(public.web_set_account_design(prueba.r('bcp'), null, prueba.h()) is not null and prueba.pref('A', 'accountCardDesigns') = '', 'sin ninguno, vacío');
select prueba.falla(format($$select public.web_set_account_design(%L, '{"t":"aurora","ch":true,"d":"4111111111111111"}', %L)$$, prueba.r('visa'), prueba.h()), 'yala_bad_request', 'el número entero nunca se guarda');
select prueba.falla(format($$select public.web_set_account_design(%L, '{"t":"aurora","ch":true,"cvv":"123"}', %L)$$, prueba.r('visa'), prueba.h()), 'yala_bad_request', 'una clave que la app no tiene');
select prueba.falla(format($$select public.web_set_account_design(%L, '{"t":"aurora"}', %L)$$, prueba.r('visa'), prueba.h()), 'yala_bad_request', 'sin decir si lleva chip');
select prueba.falla(format($$select public.web_set_account_design(%L, '{"t":"aurora","ch":true}', %L)$$, prueba.r('grupos'), prueba.h()), 'yala_not_allowed', 'la de Grupos no se diseña');
-- Lo ajeno.
select prueba.ok(prueba.filas('B') = 2 and prueba.pref('B', 'accountCardDesigns') like '%gold%', 'lo de otra persona no se toca');
select prueba.ok(prueba.filas('A') = 3, 'solo las tres preferencias');
select prueba.como('G');
select prueba.falla(format($$select public.web_set_accounts_order('A', %L)$$, prueba.h()), 'yala_', 'una cuenta solo de Grupos no escribe aquí');
select prueba.ok(prueba.filas('G') = 0, 'y no le queda ninguna fila');
select prueba.como('A', 'otro-cliente');
select prueba.falla(format($$select public.web_set_accounts_order('A', %L)$$, prueba.h()), 'yala_not_authorized', 'otro cliente no escribe');
reset role;
-- Un texto roto no tumba nada: se empieza de cero, como lo lee la app.
update public.user_preferences set value = 'no es json' where user_id = prueba.r('A') and key = 'accountCardDesigns';
update public.user_preferences set value = 'basura,cccccccc-0000-4000-8000-000000000001:0' where user_id = prueba.r('A') and key = 'panelMoneyAccountOverrides';
set role yala_web;
select prueba.como('A');
select prueba.ok(public.web_set_account_design(prueba.r('visa'), '{"t":"snow","ch":true}', prueba.h()) is not null and prueba.pref('A', 'accountCardDesigns')::jsonb ->> 'CCCCCCCC-0000-4000-8000-000000000001' like '%snow%', 'sobre un diseño ilegible');
select prueba.ok(public.web_set_account_money(prueba.r('visa'), true, prueba.h()) is not null and prueba.pref('A', 'panelMoneyAccountOverrides') = 'CCCCCCCC-0000-4000-8000-000000000001:1', 'lo que no se entiende sale, y no queda la misma dos veces');
reset role;
select 'casos web9_24: verdes';
