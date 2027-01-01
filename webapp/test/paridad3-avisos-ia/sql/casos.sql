-- Casos de web9_32 (YAL-884). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web` con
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
  (prueba.r('B'), 'avisos24.general', 'true', prueba.h()), (prueba.r('A'), 'defaultCurrencyCode', 'PEN', prueba.h());

set role yala_web;
select prueba.como('A');
-- Cada una se guarda con el texto de la app y solo toca lo suyo.
select prueba.ok((public.web_set_notice_pref('avisos24.general', 'false', prueba.h()) ->> 'applied')::boolean, 'apagar todos');
select prueba.ok(prueba.pref('A', 'avisos24.general') = 'false', 'con el texto de la app');
select prueba.ok(prueba.pref('B', 'avisos24.general') = 'true', 'los de otra persona no se tocan');
select prueba.ok((public.web_set_notice_pref(k, v, prueba.h()) ->> 'applied')::boolean, k || ' ' || v)
  from unnest(array['avisos24.silencio.encendido', 'avisos24.gastosPorRevisar', 'avisos24.tarjeta', 'avisos24.prestamos', 'avisos24.presupuestoInteligente',
                    'groupSettlementRemindersEnabled', 'insightsShowQuickStats', 'insightsShowPendingPayments', 'insightsShowSubscriptions',
                    'insightsShowBudgetsAtRisk', 'insightsShowNature', 'insightsShowTexts']) k, unnest(array['true', 'false']) v;
select prueba.ok((public.web_set_notice_pref('avisos24.silencio.horas', v, prueba.h()) ->> 'applied')::boolean, 'silencio ' || v) from unnest(array['1320-420', '0-1439', '60-60']) v;
select prueba.ok(not (public.web_set_notice_pref('avisos24.silencio.horas', '1-2', '2020-01-01T00:00:00.000Z-0000-0eb0000000000001') ->> 'applied')::boolean, 'manda el cambio más nuevo');
select prueba.ok(prueba.pref('A', 'avisos24.silencio.horas') = '60-60', 'y no se pierde');
-- Lo que la app no entendería.
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '1440-0', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: 1440-0');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '0-1440', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: 0-1440');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '1320', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: 1320');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '22:00-7:00', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: 22:00-7:00');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '-1-5', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: -1-5');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: ');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.silencio.horas', '99999-1', prueba.h())$q$, 'yala_bad_request', 'unas horas que no son: 99999-1');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.tarjeta', '1', prueba.h())$q$, 'yala_bad_request', 'un sí que no es de la app');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.general', null, prueba.h())$q$, 'yala_bad_request', 'nulo');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.migrado', 'true', prueba.h())$q$, 'yala_bad_request', 'la marca de un teléfono');
select prueba.falla($q$select public.web_set_notice_pref('budgetAlertsEnabled', 'true', prueba.h())$q$, 'yala_bad_request', 'la que tiene su función');
select prueba.falla($q$select public.web_set_notice_pref('defaultCurrencyCode', 'true', prueba.h())$q$, 'yala_bad_request', 'otra preferencia');
select prueba.falla($q$select public.web_set_notice_pref(null, 'true', prueba.h())$q$, 'yala_bad_request', 'sin clave');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.general', 'true', 'ayer')$q$, 'yala_bad_request', 'una marca de tiempo que no es');
-- Quién puede.
select prueba.como('G');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.general', 'true', prueba.h())$q$, 'yala_', 'una cuenta solo de Grupos');
select prueba.como('A', '00000000-0000-4000-8000-000000000000');
select prueba.falla($q$select public.web_set_notice_pref('avisos24.general', 'true', prueba.h())$q$, 'yala_', 'otro cliente');
reset role;
select prueba.ok(prueba.pref('A', 'avisos24.general') = 'false' and prueba.pref('A', 'defaultCurrencyCode') = 'PEN' and prueba.pref('A', 'avisos24.migrado') is null, 'nada de lo rechazado se guardó');
\echo casos web9_32: verdes
