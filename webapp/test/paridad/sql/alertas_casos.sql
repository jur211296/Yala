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
-- Las semillas que crea el iPhone (una con el reloj del FUTURO), una ajena y una borrada.
insert into public.notification_items (user_id, sync_id, name, text, hour, minute, type_raw, is_active, icon_name, color_hex, created_at, sort_order, report_data_type, report_day_preference, weekdays_raw, hlc, field_hlcs, server_seq, deleted) values
 ('11111111-1111-1111-1111-111111111111', '0a000000-0000-0000-0000-000000000001', 'Fin del día', '¿Registraste todo?', 20, 0, 'endOfDay', false, 'moon.stars.fill', '#5E5CE6', '2026-12-01T00:00:00Z', 0, null, null, null,
  '2099-01-01T00:00:00.000Z-0005-1111111111111111', '{"is_active":"2099-01-01T00:00:00.000Z-0005-1111111111111111"}', 1, false),
 ('11111111-1111-1111-1111-111111111111', '0a000000-0000-0000-0000-000000000002', 'Reporte semanal', '', 9, 0, 'weeklyReport', false, 'calendar.badge.clock', '#32ADE6', '2026-12-01T00:00:00Z', 3, 'expenses', 'monday', null,
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, false),
 ('11111111-1111-1111-1111-111111111111', '0a000000-0000-0000-0000-000000000003', 'Grupos', '', 10, 0, 'groups', false, 'person.2.fill', '#8B5CF6', '2026-12-01T00:00:00Z', 6, null, null, null,
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, false),
 ('11111111-1111-1111-1111-111111111111', '0a000000-0000-0000-0000-000000000004', 'Reporte diario', '', 21, 0, 'dailyReport', false, 'chart.bar.fill', '#30D158', '2026-12-01T00:00:00Z', 2, 'expenses', 'monday', null,
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, false),
 ('11111111-1111-1111-1111-111111111111', '0a000000-0000-0000-0000-000000000005', 'Viejo', 'x', 9, 0, 'custom', true, 'bell.fill', '#64D2FF', '2026-12-01T00:00:00Z', 9, null, null, null,
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, true),
 ('22222222-2222-2222-2222-222222222222', '0a000000-0000-0000-0000-0000000000ee', 'Ajeno', 'x', 9, 0, 'custom', true, 'bell.fill', '#64D2FF', '2026-12-01T00:00:00Z', 0, null, null, null,
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1, false);

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set H '2026-12-17T10:00:00.000Z-0000-0eb0000000000001'
\set N '77777777-0000-0000-0000-000000000001'
\set nuevo '{"type_raw":{"type_raw":"custom"},"name":{"name":"Ahorro"},"text":{"text":"Pasa algo a la meta"},"hour":{"hour":8},"minute":{"minute":30},"is_active":{"is_active":true},"icon_name":{"icon_name":"star.fill"},"color_hex":{"color_hex":"#FF9500"},"created_at":{"created_at":"2026-12-18T08:00:00.000Z"},"sort_order":{"sort_order":7},"weekdays_raw":{"weekdays_raw":["2","4","6"]}}'

-- 1 · Nadie más ejecuta; la web no escribe la tabla a pelo; las internas, nadie.
set role authenticated;
select set_config('request.jwt.claims', :'web', false);
select t_expect($$select web_list_notification_items()$$, 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect($$select web_upsert_notification_item('77777777-0000-0000-0000-000000000001', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
select t_expect($$select web_delete_notification_item('0a000000-0000-0000-0000-000000000001', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
select t_expect($$select count(*) from notification_items$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_notification_int_ok('1', 0, 2)$$, 'permission denied%');
select t_expect($$select web_personal_entities()$$, 'permission denied%');
select t_expect($$insert into notification_items (user_id, sync_id, hlc) values ('11111111-1111-1111-1111-111111111111', gen_random_uuid(), 'x')$$, 'permission denied%');

-- 2 · El guard: un token que no es de la web no lista.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web"}', false);
select t_expect($$select web_list_notification_items()$$, 'yala_not_authorized');
select set_config('request.jwt.claims', :'web', false);

-- 3 · Listar: solo las vivas de la persona, por sort_order, sin user_id ni relojes por columna.
select t_ok(jsonb_array_length(web_list_notification_items()) = 4, 'lista: cuatro vivas y propias');
select t_ok((web_list_notification_items() -> 0 ->> 'type_raw') = 'endOfDay' and (web_list_notification_items() -> 3 ->> 'type_raw') = 'groups', 'lista: por sort_order');
select t_ok(not (web_list_notification_items() -> 0 ? 'user_id') and not (web_list_notification_items() -> 0 ? 'field_hlcs'), 'lista: sin user_id ni field_hlcs');

-- 4 · Crear: solo `custom`, con nombre, texto, hora, minuto y fecha; cada valor con su forma.
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{type_raw,type_raw}', '"endOfDay"'), :'H'), 'yala_not_allowed');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', :'nuevo'::jsonb - 'type_raw', :'H'), 'yala_not_allowed');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', :'nuevo'::jsonb - 'text', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', :'nuevo'::jsonb - 'created_at', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{name,name}', '"Un nombre que pasa de los treinta caracteres"'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{name,name}', '" Ahorro"'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{text,text}', '""'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{hour,hour}', '24'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{minute,minute}', '"30"'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{minute,minute}', '7.5'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{color_hex,color_hex}', '"naranja"'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{icon_name,icon_name}', '"<svg>"'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{is_active,is_active}', '"true"'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{weekdays_raw,weekdays_raw}', '["2","2"]'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{weekdays_raw,weekdays_raw}', '["8"]'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{weekdays_raw,weekdays_raw}', '[2]'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', jsonb_set(:'nuevo'::jsonb, '{weekdays_raw,weekdays_raw}', '["1","2","3","4","5","6","7"]'), :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', :'nuevo'::jsonb || '{"report_data_type":{"report_data_type":"expenses"}}', :'H'), 'yala_not_allowed');
-- Columna del servidor o que no existe: la forma la rechaza web6_01.
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', :'nuevo'::jsonb || '{"hlc":{"hlc":"x"}}', :'H'), 'yala_bad_request');
select t_expect(format($$select web_upsert_notification_item(%L, %L, %L)$$, :'N', :'nuevo'::jsonb || '{"sonido":{"sonido":"x"}}', :'H'), 'yala_bad_request');

select t_ok((web_upsert_notification_item(:'N', :'nuevo', :'H') ->> 'created')::boolean, 'crear recordatorio propio');
select t_ok(jsonb_array_length(web_list_notification_items()) = 5, 'lista: ya son cinco');
reset role;
select t_ok((select weekdays_raw = array['2','4','6'] and hour = 8 and is_active and field_hlcs ? 'weekdays_raw' from notification_items where sync_id = :'N'), 'guardado con sus días y sus relojes por columna');
set role yala_web;

-- 5 · Editar: lo que cada tipo deja.
select t_ok(not (web_upsert_notification_item(:'N', '{"weekdays_raw":{"weekdays_raw":null},"name":{"name":"Ahorro semanal"}}', '2026-12-17T10:00:01.000Z-0000-0eb0000000000001') ->> 'created')::boolean, 'custom: todos los días y otro nombre');
select t_expect(format($$select web_upsert_notification_item(%L, '{"type_raw":{"type_raw":"endOfDay"}}', %L)$$, :'N', '2026-12-17T10:00:02.000Z-0000-0eb0000000000001'), 'yala_not_allowed');
select t_expect(format($$select web_upsert_notification_item(%L, '{"created_at":{"created_at":"2026-12-18T08:00:00.000Z"}}', %L)$$, :'N', '2026-12-17T10:00:02.000Z-0000-0eb0000000000001'), 'yala_not_allowed');
-- Fin del día (semilla con el reloj del futuro): encender, hora y texto sí; nombre, ícono y días no. La web le gana igual.
select t_ok((web_upsert_notification_item('0a000000-0000-0000-0000-000000000001', '{"is_active":{"is_active":true},"hour":{"hour":21},"minute":{"minute":15},"text":{"text":"¿Ya registraste lo de hoy?"}}', :'H') ->> 'hlc') > '2099-01-01T00:00:00.000Z-0005', 'semilla: el reloj sube por encima de la fila');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000001', '{"name":{"name":"Noche"}}', '2026-12-17T10:00:03.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000001', '{"color_hex":{"color_hex":"#000000"}}', '2026-12-17T10:00:03.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000001', '{"weekdays_raw":{"weekdays_raw":["2"]}}', '2026-12-17T10:00:03.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
-- Reporte semanal: el reporte con sus dos columnas juntas y el día de su período; ni texto ni días.
select t_ok((web_upsert_notification_item('0a000000-0000-0000-0000-000000000002', '{"report_data_type":{"report_data_type":"balance"},"report_day_preference":{"report_day_preference":"sunday"}}', '2026-12-17T10:00:04.000Z-0000-0eb0000000000001') ->> 'op') = 'upsert', 'semanal: balance el domingo');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000002', '{"report_data_type":{"report_data_type":"income"}}', '2026-12-17T10:00:05.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000002', '{"report_data_type":{"report_data_type":"income"},"report_day_preference":{"report_day_preference":"lastDay"}}', '2026-12-17T10:00:05.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000002', '{"report_data_type":{"report_data_type":"saldo"},"report_day_preference":{"report_day_preference":"monday"}}', '2026-12-17T10:00:05.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000002', '{"text":{"text":"hola"}}', '2026-12-17T10:00:05.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000002', '{"weekdays_raw":{"weekdays_raw":["2"]}}', '2026-12-17T10:00:05.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
-- Reporte diario: días sí.
select t_ok((web_upsert_notification_item('0a000000-0000-0000-0000-000000000004', '{"weekdays_raw":{"weekdays_raw":["2","3","4","5","6"]}}', '2026-12-17T10:00:06.000Z-0000-0eb0000000000001') ->> 'op') = 'upsert', 'diario: solo entre semana');
-- Grupos: solo encender; sin horario.
select t_ok((web_upsert_notification_item('0a000000-0000-0000-0000-000000000003', '{"is_active":{"is_active":true}}', '2026-12-17T10:00:07.000Z-0000-0eb0000000000001') ->> 'op') = 'upsert', 'grupos: encender');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000003', '{"hour":{"hour":9}}', '2026-12-17T10:00:08.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
reset role;
select t_ok((select is_active and hour = 21 and minute = 15 and text = '¿Ya registraste lo de hoy?' and name = 'Fin del día' from notification_items where sync_id = '0a000000-0000-0000-0000-000000000001'), 'semilla editada aunque el iPhone iba adelantado');
select t_ok((select report_data_type = 'balance' and report_day_preference = 'sunday' from notification_items where sync_id = '0a000000-0000-0000-0000-000000000002'), 'reporte semanal guardado');
select t_ok((select weekdays_raw is null and name = 'Ahorro semanal' from notification_items where sync_id = :'N'), 'custom: todos los días');
set role yala_web;

-- 6 · Borrar: solo los propios; lo ajeno, lo borrado y lo inexistente son yala_not_found; no se resucita.
select t_expect($$select web_delete_notification_item('0a000000-0000-0000-0000-000000000001', '2026-12-17T10:00:09.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_delete_notification_item('0a000000-0000-0000-0000-0000000000ee', '2026-12-17T10:00:09.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_expect($$select web_delete_notification_item('0a000000-0000-0000-0000-000000000005', '2026-12-17T10:00:09.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_expect($$select web_delete_notification_item('0a000000-0000-0000-0000-0000000000ff', '2026-12-17T10:00:09.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_ok((web_delete_notification_item(:'N', '2026-12-17T10:00:10.000Z-0000-0eb0000000000001') ->> 'op') = 'tombstone', 'borrar recordatorio propio');
select t_ok(jsonb_array_length(web_list_notification_items()) = 4, 'lista: vuelve a cuatro');
select t_expect(format($$select web_upsert_notification_item(%L, '{"name":{"name":"Otra vez"}}', %L)$$, :'N', '2026-12-17T10:00:11.000Z-0000-0eb0000000000001'), 'yala_not_found');

-- 7 · El ajeno no cambió, y la cuenta congelada no lista ni escribe.
reset role;
select t_ok((select name from notification_items where sync_id = '0a000000-0000-0000-0000-0000000000ee') = 'Ajeno', 'lo ajeno no se toca');
update public.profiles set reverse_frozen_at = now() where id = '11111111-1111-1111-1111-111111111111';
set role yala_web;
select t_expect($$select web_list_notification_items()$$, 'yala_account_reverting');
select t_expect($$select web_upsert_notification_item('0a000000-0000-0000-0000-000000000001', '{"is_active":{"is_active":false}}', '2026-12-17T10:00:12.000Z-0000-0eb0000000000001')$$, 'yala_account_reverting');
reset role;
update public.profiles set reverse_frozen_at = null where id = '11111111-1111-1111-1111-111111111111';

select 'TODO VERDE';
