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
create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end $$;
-- Leer la tabla entera desde el rol de la web, solo para comprobar.
create function public.t_d(p_id text) returns public.inbox_drafts language sql security definer as $$ select * from public.inbox_drafts where sync_id = p_id::uuid $$;
create function public.t_p(p_id text) returns public.scheduled_payments language sql security definer as $$ select * from public.scheduled_payments where sync_id = p_id::uuid $$;
create function public.t_t(p_id text) returns public.tx_items language sql security definer as $$ select * from public.tx_items where sync_id = p_id::uuid $$;
grant execute on function public.t_expect(text, text), public.t_ok(boolean, text), public.t_d(text), public.t_p(text), public.t_t(text) to public;

\set U '11111111-1111-1111-1111-111111111111'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
insert into auth.users values (:'U'), ('22222222-2222-2222-2222-222222222222');
insert into public.profiles values (:'U', 'complete', null), ('22222222-2222-2222-2222-222222222222', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, hlc) values
 (:'U', 'aaaaaaaa-0000-0000-0000-00000000000a', 'BCP', 'PEN', false, :'H0');
insert into public.categories (user_id, sync_id, name, hlc) values (:'U', 'cccccccc-0000-0000-0000-000000000001', 'Casa', :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (:'U', 'dddddddd-0000-0000-0000-000000000001', 'Alquiler', 'cccccccc-0000-0000-0000-000000000001', :'H0');
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, transaction_type, is_recurring, recurrence_type, recurrence_interval, next_due_date, is_active, hlc) values
 (:'U', '99999999-0000-0000-0000-000000000001', 'Alquiler', 1500, 'PEN', 'expense', true, 'monthly', 1, '2026-12-29T05:00:00Z', true, :'H0'),
 (:'U', '99999999-0000-0000-0000-000000000002', 'Netflix', 44.90, 'PEN', 'expense', true, 'monthly', 1, '2026-12-30T05:00:00Z', true, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000001', -9, 'PEN', '2026-12-20T05:00:00Z', :'H0');
insert into public.inbox_drafts (user_id, sync_id, amount, note, status_raw, source_type_raw, date, raw_text, evidence, source_scheduled_payment_ref, approved_transaction_ref, split_settlement_id, created_at, hlc) values
 (:'U', 'ffffffff-0000-0000-0000-000000000001', -1500, 'Alquiler', 'pending', 'scheduledPayment', '2026-12-29T05:00:00Z', null, null, '99999999-0000-0000-0000-000000000001', null, null, '2026-12-29T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000002', -1500, 'Alquiler', 'pending', 'scheduledPayment', '2026-11-29T05:00:00Z', null, null, '99999999-0000-0000-0000-000000000001', null, null, '2026-11-29T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000003', -12, 'Cafe Altomayo', 'pending', 'applePay', '2026-12-28T15:00:00Z', 'S/ 12.00 SECRETO', null, null, null, null, '2026-12-28T15:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000004', -12, 'ALTOMAYO SAC', 'pending', 'emailAlert', '2026-12-28T05:00:00Z', 'correo SECRETO', 'BCP · ****4321', null, null, null, '2026-12-28T16:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000005', -44.90, 'NETFLIX.COM', 'pending', 'emailAlert', '2026-12-29T05:00:00Z', 'cargo SECRETO', 'BCP · ****4321', null, null, null, '2026-12-29T16:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000006', -9, 'guardado', 'approved', 'applePay', '2026-12-20T05:00:00Z', '$ 9', null, null, 'bbbbbbbb-0000-0000-0000-000000000001', null, '2026-12-20T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000007', -200, 'descartado', 'rejected', 'manual', '2026-12-20T05:00:00Z', null, null, null, null, null, '2026-12-20T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000008', -30, 'liquidación', 'approved', 'groupSettlement', '2026-12-20T05:00:00Z', null, null, null, 'bbbbbbbb-0000-0000-0000-000000000001', 'S1', '2026-12-20T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-000000000009', -30, 'liquidación', 'pending', 'groupSettlement', '2026-12-20T05:00:00Z', null, null, null, null, 'S2', '2026-12-20T05:00:00Z', :'H0'),
 (:'U', 'ffffffff-0000-0000-0000-00000000000a', -5, 'raro', 'pending', 'manual', '2026-12-20T05:00:00Z', null, null, null, null, null, '2026-12-20T05:00:00Z', :'H0');
update public.inbox_drafts set join_record_raw = '{"version":2,"members":[]}' where sync_id = 'ffffffff-0000-0000-0000-00000000000a';

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set otra '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set H '2026-12-29T17:00:00.000Z-0000-0eb0000000000001'

-- 1 · Quién lee y quién ejecuta.
select set_config('request.jwt.claims', :'web', false);
set role yala_mcp_reader;
select t_expect($$select * from inbox_draft_links$$, 'permission denied%');
select t_expect($$select web_delete_draft('ffffffff-0000-0000-0000-000000000007', 'x')$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select join_record_raw from inbox_drafts$$, 'permission denied%');
select t_expect($$select raw_text from inbox_drafts$$, 'permission denied%');
select t_expect($$select web_inbox_write('ffffffff-0000-0000-0000-000000000007', '{"note":"x"}', 'x')$$, 'permission denied%');
select t_ok((select count(*) = 10 from inbox_draft_links), 'la vista enseña los borradores de la persona');
select t_ok((select payment_ref = '99999999-0000-0000-0000-000000000001' from inbox_draft_links where sync_id = 'ffffffff-0000-0000-0000-000000000001'), 'pago de origen');
select t_ok((select notice_currency = 'PEN' from inbox_draft_links where sync_id = 'ffffffff-0000-0000-0000-000000000003'), 'moneda del aviso de Apple Pay');
select t_ok((select notice_currency is null from inbox_draft_links where sync_id = 'ffffffff-0000-0000-0000-000000000006'), 'un $ suelto no dice la moneda');
select t_ok((select joined and join_info is null from inbox_draft_links where sync_id = 'ffffffff-0000-0000-0000-00000000000a'), 'registro de otra versión: unido, sin datos');
select set_config('request.jwt.claims', :'otra', false);
select t_ok((select count(*) = 0 from inbox_draft_links), 'otra persona no ve nada');
select t_expect($$select web_delete_draft('ffffffff-0000-0000-0000-000000000007', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select set_config('request.jwt.claims', :'web', false);

-- 2 · Alquiler S/ 1,500: descartar el atrasado y guardar el de hoy (BAN-01).
\set esperado '{"last_paid_date":null,"next_due_date":"2026-12-29T05:00:00Z","is_active":true,"skipped_dates_raw":null}'
select t_expect($$select web_discard_linked_draft('ffffffff-0000-0000-0000-000000000002', null, null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select web_discard_linked_draft('ffffffff-0000-0000-0000-000000000002', null, jsonb_build_object('id', '99999999-0000-0000-0000-000000000001',
  'expect', :'esperado'::jsonb, 'set', '{"skipped_dates_raw":["2026-11-29"]}'::jsonb), :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000002')).status_raw = 'rejected', 'descartado');
select t_ok((t_p('99999999-0000-0000-0000-000000000001')).skipped_dates_raw = array['2026-11-29'], 'se salta su fecha');
\set tx '{"money":{"amount":"-1500","amount_in_preferred_currency":"-1500","exchange_rate":"1","preferred_currency_code":"PEN","is_exchange_rate_provisional":false},"currency_code":{"currency_code":"PEN"},"date":{"date":"2026-12-29T05:00:00.000Z"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"},"subcategory_ref":{"subcategory_ref":"dddddddd-0000-0000-0000-000000000001"},"scheduled_payment_ref":{"scheduled_payment_ref":"99999999-0000-0000-0000-000000000001"}}'
-- Con el pago leído antes del descarte: conflicto, y nada a medias.
select t_expect(format('select web_approve_linked_draft(%L, %L, %L, %L, %L, %L)', 'ffffffff-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000010', :'tx', '{}',
  jsonb_build_object('id', '99999999-0000-0000-0000-000000000001', 'expect', :'esperado'::jsonb, 'set', '{}'::jsonb), :'H'), 'yala_conflict');
select t_ok((t_t('bbbbbbbb-0000-0000-0000-000000000010')).sync_id is null, 'el conflicto no deja registro');
\set esperado '{"last_paid_date":null,"next_due_date":"2026-12-29T05:00:00Z","is_active":true,"skipped_dates_raw":["2026-11-29"]}'
-- El registro tiene que ir enlazado a su pago.
select t_expect(format('select web_approve_linked_draft(%L, %L, %L, %L, %L, %L)', 'ffffffff-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000010', :'tx'::jsonb - 'scheduled_payment_ref', '{}',
  jsonb_build_object('id', '99999999-0000-0000-0000-000000000001', 'expect', :'esperado'::jsonb, 'set', '{}'::jsonb), :'H'), 'yala_bad_request');
select web_approve_linked_draft('ffffffff-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000010', :'tx'::jsonb, '{"cached_account_name":"BCP"}'::jsonb,
  jsonb_build_object('id', '99999999-0000-0000-0000-000000000001', 'expect', :'esperado'::jsonb,
    'set', '{"last_paid_date":"2026-12-29T05:00:00.000Z","next_due_date":"2027-01-29T05:00:00.000Z"}'::jsonb), :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000001')).approved_transaction_ref = 'bbbbbbbb-0000-0000-0000-000000000010', 'guardado y enlazado');
select t_ok((t_p('99999999-0000-0000-0000-000000000001')).next_due_date = '2027-01-29T05:00:00Z' and (t_p('99999999-0000-0000-0000-000000000001')).last_paid_date = '2026-12-29T05:00:00Z', 'el pago queda hecho');
select t_expect($$select web_edit_linked_draft('ffffffff-0000-0000-0000-000000000001', '{"note":"x"}', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_conflict');

-- 3 · Volver a pendientes (BAN-05).
\set esperado '{"last_paid_date":"2026-12-29T05:00:00Z","next_due_date":"2027-01-29T05:00:00Z","is_active":true,"skipped_dates_raw":["2026-11-29"]}'
select web_return_draft('ffffffff-0000-0000-0000-000000000002', '["account"]', jsonb_build_object('id', '99999999-0000-0000-0000-000000000001',
  'expect', :'esperado'::jsonb, 'set', '{"skipped_dates_raw":[]}'::jsonb), :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000002')).status_raw = 'pending' and (t_d('ffffffff-0000-0000-0000-000000000002')).needs_user_input = array['account'], 'vuelve con lo que falta');
select t_ok((t_p('99999999-0000-0000-0000-000000000001')).skipped_dates_raw = array[]::text[], 'la fecha ya no está saltada');
select t_expect($$select web_return_draft('ffffffff-0000-0000-0000-000000000006', '[]', null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_conflict');
select web_return_draft('ffffffff-0000-0000-0000-000000000007', '[]', null, :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000007')).status_raw = 'pending', 'el descartado de S/ 200 vuelve');

-- 4 · Eliminar para siempre (BAN-12).
select t_expect($$select web_delete_draft('ffffffff-0000-0000-0000-000000000007', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_conflict');
select t_expect($$select web_delete_draft('ffffffff-0000-0000-0000-000000000008', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select web_delete_draft('ffffffff-0000-0000-0000-000000000006', :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000006')).deleted and not (t_t('bbbbbbbb-0000-0000-0000-000000000001')).deleted, 'se elimina el borrador, no su registro');

-- 5 · Café S/ 12 por Apple Pay y por correo: es el mismo (BAN-09), y separar.
\set union '{"source":{"source":"applePay","currencyCode":"PEN","hasExactTime":true},"before":{"note":"Cafe Altomayo","amount":-12,"date":1798470000000},"after":{"note":"Cafe Altomayo","amount":-12,"date":1798470000000,"cachedCurrencyCode":"PEN"},"member":{"facts":{"source":"bankEmail","currencyCode":"PEN","last4":"4321","hasExactTime":false},"fields":{"note":"ALTOMAYO SAC","amount":-12,"date":1798434000000},"sourceTypeRaw":"emailAlert","createdAt":1798473600000,"evidence":"BCP · ****4321","joinedAt":1798560000000},"expect":{"arriving_amount":-12,"holder_amount":-12}}'
select t_expect(format('select web_join_drafts(%L, %L, null, %L, %L, %L)', 'ffffffff-0000-0000-0000-000000000003', 'ffffffff-0000-0000-0000-000000000004', '{"amount":"-12"}', jsonb_set(:'union', '{expect,holder_amount}', '-13'), :'H'), 'yala_conflict');
select t_expect(format('select web_join_drafts(%L, %L, null, %L, %L, %L)', 'ffffffff-0000-0000-0000-000000000003', 'ffffffff-0000-0000-0000-000000000009', '{"amount":"-12"}', :'union', :'H'), 'yala_not_allowed');
select web_join_drafts('ffffffff-0000-0000-0000-000000000003', 'ffffffff-0000-0000-0000-000000000004', null, '{"amount":"-12","cached_currency_code":"PEN"}', :'union', :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000004')).deleted, 'el que llegó desaparece');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000003')).join_record_raw::jsonb -> 'members' -> 0 ->> 'rawText' = 'correo SECRETO', 'el texto crudo viaja dentro del registro');
select t_ok((select join_info::text not like '%SECRETO%' and jsonb_array_length(join_info -> 'members') = 1 from inbox_draft_links where sync_id = 'ffffffff-0000-0000-0000-000000000003'), 'y la web no lo lee');
select t_expect($$select web_separate_draft('ffffffff-0000-0000-0000-000000000003', '{}', '[]', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_conflict');
select web_separate_draft('ffffffff-0000-0000-0000-000000000003', '{"note":"Cafe Altomayo"}',
  '[{"id":"ffffffff-0000-0000-0000-0000000000b1","cols":{"note":"ALTOMAYO SAC","amount":"-12","date":"2026-12-28T05:00:00.000Z","source_type_raw":"emailAlert","evidence":"BCP · ****4321","created_at":"2026-12-28T16:00:00.000Z","needs_user_input":["account","subcategory"]}}]', :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-0000000000b1')).raw_text = 'correo SECRETO' and (t_d('ffffffff-0000-0000-0000-0000000000b1')).status_raw = 'pending', 'la fuente vuelve entera');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000003')).join_record_raw is null, 'y el que sostenía queda suelto');

-- 6 · «¿Es tu pago «Netflix»?» sin pendiente propio todavía (BAN-10), y separar borra el que se creó.
\set netflix '{"source":{"source":"planned","currencyCode":"PEN","hasExactTime":false},"before":{"note":"Netflix","amount":-44.90,"date":1798606800000},"after":{"note":"Netflix","amount":-44.90,"date":1798520400000,"cachedCurrencyCode":"PEN"},"member":{"facts":{"source":"bankEmail","currencyCode":"PEN","hasExactTime":false},"fields":{"note":"NETFLIX.COM","amount":-44.90,"date":1798520400000},"sourceTypeRaw":"emailAlert","createdAt":1798560000000,"joinedAt":1798560000000},"estimate":true,"expect":{"arriving_amount":-44.90,"holder_amount":-44.90,"next_due":"2026-12-30T05:00:00Z"}}'
\set nuevo '{"note":"Netflix","amount":"-44.90","date":"2026-12-30T05:00:00.000Z","source_type_raw":"subscription","created_at":"2026-12-29T17:00:00.000Z","needs_user_input":["account"],"source_scheduled_payment_ref":"99999999-0000-0000-0000-000000000002"}'
select t_expect(format('select web_join_drafts(%L, %L, %L, %L, %L, %L)', 'ffffffff-0000-0000-0000-0000000000c1', 'ffffffff-0000-0000-0000-000000000005', :'nuevo', '{"amount":"-44.90"}', jsonb_set(:'netflix', '{expect,next_due}', '"2027-01-30T05:00:00Z"'), :'H'), 'yala_conflict');
select web_join_drafts('ffffffff-0000-0000-0000-0000000000c1', 'ffffffff-0000-0000-0000-000000000005', :'nuevo', '{"amount":"-44.90","date":"2026-12-29T05:00:00.000Z"}', :'netflix', :'H');
select t_ok((select payment_ref = '99999999-0000-0000-0000-000000000002' and (join_info ->> 'holderCreatedByJoin')::boolean and (join_info ->> 'holderIsEstimate')::boolean from inbox_draft_links where sync_id = 'ffffffff-0000-0000-0000-0000000000c1'), 'enlazado con el pago, recordando el estimado');
select web_separate_draft('ffffffff-0000-0000-0000-0000000000c1', null,
  '[{"id":"ffffffff-0000-0000-0000-0000000000b2","cols":{"note":"NETFLIX.COM","amount":"-44.90","date":"2026-12-29T05:00:00.000Z","source_type_raw":"emailAlert","created_at":"2026-12-29T16:00:00.000Z"}}]', :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-0000000000c1')).deleted and (t_d('ffffffff-0000-0000-0000-0000000000b2')).raw_text = 'cargo SECRETO', 'separar borra el creado y devuelve el cargo');

-- 7 · Lo que no se toca.
select t_expect($$select web_edit_linked_draft('ffffffff-0000-0000-0000-000000000009', '{"note":"x"}', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_edit_linked_draft('ffffffff-0000-0000-0000-00000000000a', '{"note":"x"}', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_edit_linked_draft('ffffffff-0000-0000-0000-000000000002', '{"join_record_raw":"x"}', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select web_edit_linked_draft('ffffffff-0000-0000-0000-000000000002', '{"note":"Alquiler nov"}', :'H');
select t_ok((t_d('ffffffff-0000-0000-0000-000000000002')).note = 'Alquiler nov', 'editar un planificado');
reset role;
update public.profiles set reverse_frozen_at = now() where id = :'U';
set role yala_web;
select t_expect($$select web_delete_draft('ffffffff-0000-0000-0000-000000000007', '2026-12-29T17:00:00.000Z-0000-0eb0000000000001')$$, 'yala_account_reverting');
\echo TODO VERDE
