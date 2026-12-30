-- Casos de web9_20 (YAL-861). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web` con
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
insert into public.user_preferences (user_id, key, value, hlc) values (prueba.r('B'), 'aiChatConsentAccepted', 'true', prueba.h());

set role yala_web;
-- ── Dar y quitar ──
select prueba.como('A');
select prueba.ok(public.web_set_ai_preferences('{"aiChatConsentAccepted":"true","aiCloudExploreConsent":"accepted"}', prueba.h())
  = '{"applied": ["aiChatConsentAccepted", "aiCloudExploreConsent"], "stale": []}'::jsonb, 'el permiso del chat se guarda entero');
select prueba.ok(prueba.pref('A', 'aiChatConsentAccepted') = 'true' and prueba.pref('A', 'aiCloudExploreConsent') = 'accepted', 'y queda en la cuenta');
select prueba.ok(public.web_set_ai_preferences('{"aiChatConsentAccepted":"false"}', prueba.h()) ->> 'applied' = '["aiChatConsentAccepted"]'
  and prueba.pref('A', 'aiChatConsentAccepted') = 'false', 'se quita');
select prueba.ok(jsonb_array_length(public.web_set_ai_preferences('{"aiDataConsentAccepted":"true","aiDataConsentVersion":"1","aiInsightsConsentAccepted":"true","aiInsightsConsentVersion":"1"}', prueba.h()) -> 'applied') = 4, 'los otros dos, con su versión');
select prueba.ok(jsonb_array_length(public.web_set_ai_preferences('{"insightsTone":"sarcastic","insightsFocus":"saver"}', prueba.h()) -> 'applied') = 2
  and prueba.pref('A', 'insightsTone') = 'sarcastic', 'el tono y el enfoque');
-- ── Lo que el iPhone escribió después manda ──
select prueba.ok(public.web_set_ai_preferences('{"aiChatConsentAccepted":"true"}', '2020-01-01T00:00:00.000Z-0000-0eb0000000000001')
  = '{"applied": [], "stale": ["aiChatConsentAccepted"]}'::jsonb and prueba.pref('A', 'aiChatConsentAccepted') = 'false', 'un permiso viejo no vuelve a encender lo que se quitó');
-- ── Solo lo de uno ──
select prueba.ok(prueba.pref('B', 'aiChatConsentAccepted') = 'true' and prueba.filas('B') = 1, 'lo de otra persona no se toca');
-- ── Lo que no vale: no se guarda nada ──
select prueba.falla(format($$select public.web_set_ai_preferences('{"insightsTone":"normal","defaultCurrencyCode":"USD"}', %L)$$, prueba.h()), 'yala_bad_request', 'otra preferencia no entra por aquí');
select prueba.ok(prueba.pref('A', 'insightsTone') = 'sarcastic' and prueba.pref('A', 'defaultCurrencyCode') is null, 'y la que valía tampoco se guardó');
select prueba.falla(format($$select public.web_set_ai_preferences('{"aiChatConsentAccepted":true}', %L)$$, prueba.h()), 'yala_bad_request', 'un booleano suelto no: el iPhone lee texto');
select prueba.falla(format($$select public.web_set_ai_preferences('{"aiChatConsentAccepted":"si"}', %L)$$, prueba.h()), 'yala_bad_request', 'ni otro texto');
select prueba.falla(format($$select public.web_set_ai_preferences('{"aiChatConsentAccepted":null}', %L)$$, prueba.h()), 'yala_bad_request', 'ni nulo');
select prueba.falla(format($$select public.web_set_ai_preferences('{"aiCloudExploreConsent":"true"}', %L)$$, prueba.h()), 'yala_bad_request', 'el del chat completo tiene sus dos valores');
select prueba.falla(format($$select public.web_set_ai_preferences('{"insightsTone":"cruel"}', %L)$$, prueba.h()), 'yala_bad_request', 'un tono que no existe');
select prueba.falla(format($$select public.web_set_ai_preferences('{"aiDataConsentVersion":"1; drop"}', %L)$$, prueba.h()), 'yala_bad_request', 'una versión que no es número');
select prueba.falla(format($$select public.web_set_ai_preferences('{}', %L)$$, prueba.h()), 'yala_bad_request', 'vacío');
select prueba.falla(format($$select public.web_set_ai_preferences('[]', %L)$$, prueba.h()), 'yala_bad_request', 'una lista');
select prueba.falla(format($$select public.web_set_ai_preferences(null, %L)$$, prueba.h()), 'yala_bad_request', 'nulo');
select prueba.falla($$select public.web_set_ai_preferences('{"insightsTone":"normal"}', 'ayer')$$, 'yala_bad_request', 'un reloj que no lo es');
-- ── A quién no ──
select prueba.como('G');
select prueba.falla(format($$select public.web_set_ai_preferences('{"aiDataConsentAccepted":"true"}', %L)$$, prueba.h()), 'yala_', 'una cuenta solo de Grupos no escribe aquí');
select prueba.ok(prueba.filas('G') = 0, 'y no le queda ninguna fila');
select prueba.como('A', 'otro-cliente');
select prueba.falla(format($$select public.web_set_ai_preferences('{"insightsTone":"normal"}', %L)$$, prueba.h()), 'yala_not_authorized', 'otro cliente no escribe');
select prueba.falla($$select public.apply_pref('aiChatConsentAccepted', 'true', 'x')$$, 'permission denied', 'la función del iPhone no se llama suelta');
reset role;
select 'casos web9_20: verdes';
