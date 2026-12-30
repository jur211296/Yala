-- web9_15 aplicada: el día de cobro, «Mi mes» predeterminado y los presupuestos por «Mi mes» (EST-05).
\set ON_ERROR_STOP on
\set WEB '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
insert into public.user_preferences (user_id, key, value, hlc) values
 ('11111111-1111-1111-1111-111111111111', 'cicloDeCobro.presupuestos', 'false', '2026-12-30T18:00:00.000Z-0000-0000000000000001');
select set_config('request.jwt.claims', :'WEB', false);
set role yala_web;
select t_ok((web_apply_pref('cicloDeCobro.dia', '"25"', '2026-12-30T12:00:00.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'guardar el día');
select t_ok(t_v('cicloDeCobro.dia') = '25', 'queda como lo lee el iPhone');
select t_ok((web_apply_pref('cicloDeCobro.dia', '"31"', '2026-12-30T12:00:01.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'cambiar el día');
select t_ok((web_apply_pref('cicloDeCobro.periodoPredeterminado', '"payCycle"', '2026-12-30T12:00:02.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'Mi mes predeterminado');
select t_ok((web_apply_pref('cicloDeCobro.periodoPredeterminado', '""', '2026-12-30T12:00:03.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'dejar de tenerlo');
select t_ok(t_v('cicloDeCobro.periodoPredeterminado') = '', 'quitarlo viaja como vacío');
select t_ok(not (web_apply_pref('cicloDeCobro.presupuestos', '"true"', '2026-12-30T12:00:04.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'pierde ante el iPhone, que escribió después');
select t_expect($$select web_apply_pref('cicloDeCobro.dia', '"0"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('cicloDeCobro.dia', '"32"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('cicloDeCobro.dia', '"25.5"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('cicloDeCobro.dia', '""', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('cicloDeCobro.periodoPredeterminado', '"thisMonth"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('cicloDeCobro.presupuestos', '"1"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('cicloDeCobro.otra', '"1"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('defaultPeriod', '"payCycle"', '2026-12-30T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_ok((web_apply_pref('defaultPeriod', '"thisMonth"', '2026-12-30T14:00:00.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'lo de antes sigue igual');
select t_expect($$select web_pref_keys()$$, 'permission denied%');
reset role;
\echo TODO VERDE
