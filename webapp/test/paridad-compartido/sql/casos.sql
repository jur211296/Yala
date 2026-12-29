-- web9_06 aplicada: los tres interruptores de Compartido (PANEL-06) y el gasto de cada borrador (BAN-23).
\set ON_ERROR_STOP on
\set WEB '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
insert into public.user_preferences (user_id, key, value, hlc) values
 ('11111111-1111-1111-1111-111111111111', 'includeGroupTransactionsInFeed', 'false', '2026-12-29T18:00:00.000Z-0000-0000000000000001');
select set_config('request.jwt.claims', :'WEB', false);
set role yala_web;
select t_ok((web_apply_pref('includeGroupsInPanelTotal', '"false"', '2026-12-29T12:00:00.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'apagar grupos en el saldo');
select t_ok(t_v('includeGroupsInPanelTotal') = 'false', 'queda como lo lee el iPhone');
select t_ok((web_apply_pref('includeGroupTransactionsInStats', '"true"', '2026-12-29T12:00:01.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'encender grupos en Estadísticas');
select t_ok(not (web_apply_pref('includeGroupTransactionsInFeed', '"true"', '2026-12-29T12:00:02.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'pierde ante el iPhone, que escribió después');
select t_expect($$select web_apply_pref('includeGroupsInPanelTotal', '"no"', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('includeGroupsInWidgets', '"true"', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_ok((select count(*) from (select split_expense_id, opt_in_personal_only from public.inbox_drafts) x) = 0, 'el gasto de cada borrador se puede leer');
select t_expect($$select raw_text from public.inbox_drafts$$, 'permission denied%');
select t_expect($$select join_record_raw from public.inbox_drafts$$, 'permission denied%');
select t_expect($$select web_pref_keys()$$, 'permission denied%');
reset role;
\echo TODO VERDE
