-- Casos de web9_22 (YAL-870). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web` con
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
insert into public.user_preferences (user_id, key, value, hlc) values (prueba.r('B'), 'budgetAlertsEnabled', 'true', prueba.h());

set role yala_web;
select prueba.como('A');
select prueba.ok(public.web_set_budget_alerts(true, prueba.h()) = '{"applied": true}'::jsonb and prueba.pref('A', 'budgetAlertsEnabled') = 'true', 'se encienden, con el texto que lee el iPhone');
select prueba.ok(public.web_set_budget_alerts(false, prueba.h()) = '{"applied": true}'::jsonb and prueba.pref('A', 'budgetAlertsEnabled') = 'false', 'se apagan');
select prueba.ok(public.web_set_budget_alerts(true, '2020-01-01T00:00:00.000Z-0000-0eb0000000000001') = '{"applied": false}'::jsonb
  and prueba.pref('A', 'budgetAlertsEnabled') = 'false', 'lo que el iPhone escribió después manda');
select prueba.ok(prueba.filas('A') = 1, 'no toca ninguna otra preferencia');
select prueba.ok(prueba.pref('B', 'budgetAlertsEnabled') = 'true' and prueba.filas('B') = 1, 'lo de otra persona no se toca');
select prueba.falla(format($$select public.web_set_budget_alerts(null, %L)$$, prueba.h()), 'yala_bad_request', 'nulo');
select prueba.falla($$select public.web_set_budget_alerts(true, 'ayer')$$, 'yala_bad_request', 'un reloj que no lo es');
select prueba.falla($$select public.web_set_budget_alerts(true, null)$$, 'yala_bad_request', 'sin reloj');
select prueba.como('G');
select prueba.falla(format($$select public.web_set_budget_alerts(true, %L)$$, prueba.h()), 'yala_', 'una cuenta solo de Grupos no escribe aquí');
select prueba.ok(prueba.filas('G') = 0, 'y no le queda ninguna fila');
select prueba.como('A', 'otro-cliente');
select prueba.falla(format($$select public.web_set_budget_alerts(true, %L)$$, prueba.h()), 'yala_not_authorized', 'otro cliente no escribe');
reset role;
select 'casos web9_22: verdes';
