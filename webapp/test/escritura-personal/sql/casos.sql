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
                                   ('22222222-2222-2222-2222-222222222222', 'groups_only', null);
-- Cuenta A (viva), cuenta B (viva), cuenta archivada, cuenta del sistema; categoría, subcategoría, etiqueta.
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc, server_seq) values
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000a', 'A', 'PEN', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000b', 'B', 'USD', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000c', 'Arch', 'PEN', true, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-00000000000d', 'Sys', 'PEN', false, true, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1),
 ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-0000-0000-0000-0000000000ee', 'Ajena', 'PEN', false, false, '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
insert into public.categories (user_id, sync_id, name, hlc, server_seq) values ('11111111-1111-1111-1111-111111111111', 'cccccccc-0000-0000-0000-000000000001', 'Comida', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc, server_seq) values ('11111111-1111-1111-1111-111111111111', 'dddddddd-0000-0000-0000-000000000001', 'Café', 'cccccccc-0000-0000-0000-000000000001', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
insert into public.tags (user_id, sync_id, name, hlc, server_seq) values ('11111111-1111-1111-1111-111111111111', 'eeeeeeee-0000-0000-0000-000000000001', 'Viaje', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1);
-- Un registro con el reloj del FUTURO (iPhone adelantado) y uno de Grupos.
insert into public.tx_items (user_id, sync_id, amount, currency_code, account_ref, date, note, hlc, field_hlcs, server_seq) values
 ('11111111-1111-1111-1111-111111111111', 'bbbbbbbb-0000-0000-0000-000000000099', -5, 'PEN', 'aaaaaaaa-0000-0000-0000-00000000000a', '2026-12-17T00:00:00Z', 'viejo',
  '2099-01-01T00:00:00.000Z-0005-1111111111111111', '{"note":"2099-01-01T00:00:00.000Z-0005-1111111111111111"}', 1),
 ('11111111-1111-1111-1111-111111111111', 'bbbbbbbb-0000-0000-0000-000000000098', -5, 'PEN', 'aaaaaaaa-0000-0000-0000-00000000000a', '2026-12-17T00:00:00Z', 'grupo',
  '2026-12-17T09:00:00.000Z-0000-0000000000000001', '{}', 1);
update public.tx_items set split_expense_id = 'X' where sync_id = 'bbbbbbbb-0000-0000-0000-000000000098';
-- Borradores: pendiente normal, de Grupos, de pago programado.
insert into public.inbox_drafts (user_id, sync_id, amount, note, status_raw, hlc, server_seq, split_expense_id, source_scheduled_payment_ref) values
 ('11111111-1111-1111-1111-111111111111', 'ffffffff-0000-0000-0000-000000000001', -12, 'café', 'pending', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1, null, null),
 ('11111111-1111-1111-1111-111111111111', 'ffffffff-0000-0000-0000-000000000002', -12, 'grupo', 'pending', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1, 'X', null),
 ('11111111-1111-1111-1111-111111111111', 'ffffffff-0000-0000-0000-000000000003', -12, 'pago', 'pending', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1, null, 'aaaaaaaa-0000-0000-0000-00000000000a'),
 ('11111111-1111-1111-1111-111111111111', 'ffffffff-0000-0000-0000-000000000004', -3, 'descartar', 'pending', '2026-12-17T09:00:00.000Z-0000-0000000000000001', 1, null, null);

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set H '2026-12-17T10:00:00.000Z-0000-0eb0000000000001'

-- 1 · Otros roles no pueden ejecutar.
set role authenticated;
select set_config('request.jwt.claims', :'web', false);
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
reset role; set role yala_mcp_reader;
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
select t_expect($$select web_personal_write_guard()$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_personal_apply('tags', 'eeeeeeee-0000-0000-0000-000000000002', 'upsert', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'permission denied%');
select t_expect($$insert into tx_items (user_id, sync_id, hlc) values ('11111111-1111-1111-1111-111111111111', gen_random_uuid(), 'x')$$, 'permission denied%');

-- 2 · El guard: rol, cliente, cuenta solo Grupos, cuenta congelada.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_mcp_reader","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_authorized');
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"otro"}', false);
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_authorized');
select set_config('request.jwt.claims', '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_authorized');
reset role; update profiles set reverse_frozen_at = now() where id = '11111111-1111-1111-1111-111111111111'; set role yala_web;
select set_config('request.jwt.claims', :'web', false);
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_account_reverting');
reset role; update profiles set reverse_frozen_at = null; set role yala_web;

-- 3 · Registros.
select t_ok((web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{
  "money":{"amount":-25.5,"amount_in_preferred_currency":-25.5,"exchange_rate":1,"preferred_currency_code":"PEN","is_exchange_rate_provisional":false},
  "currency_code":{"currency_code":"PEN"},"date":{"date":"2026-12-17T15:00:00.000Z"},
  "account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"},"note":{"note":"almuerzo"},
  "subcategory_ref":{"subcategory_ref":"dddddddd-0000-0000-0000-000000000001"},"tag_refs":{"tag_refs":["eeeeeeee-0000-0000-0000-000000000001"]}}',
  :'H') ->> 'created')::boolean, 'crear registro');
-- grupo money a medias
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000002', '{"money":{"amount":-1},"currency_code":{"currency_code":"PEN"},"date":{"date":"2026-12-17T15:00:00.000Z"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
-- columna de grupo como unidad suelta
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"amount":{"amount":-1}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
-- columna del servidor
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"user_id":{"user_id":"22222222-2222-2222-2222-222222222222"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
-- columna inexistente, NaN, HLC mal formado
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"nada":{"nada":1}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"money":{"amount":"NaN","amount_in_preferred_currency":1,"exchange_rate":1,"preferred_currency_code":"PEN","is_exchange_rate_provisional":false}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"note":{"note":"x"}}', 'ayer')$$, 'yala_bad_request');
-- cuenta archivada, cuenta ajena, divisa rara, puente de Grupos, transferencia a mano
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000c"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-0000000000ee"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"currency_code":{"currency_code":"pen"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"split_expense_id":{"split_expense_id":"X"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"transfer_pair_id":{"transfer_pair_id":"X"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000001', '{"balance_adjustment_type":{"balance_adjustment_type":"transfer"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000098', '{"note":{"note":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_delete_tx_item('bbbbbbbb-0000-0000-0000-000000000098', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
-- crear sin cuenta
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000003', '{"money":{"amount":-1,"amount_in_preferred_currency":-1,"exchange_rate":1,"preferred_currency_code":"PEN","is_exchange_rate_provisional":false},"currency_code":{"currency_code":"PEN"},"date":{"date":"2026-12-17T15:00:00.000Z"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
-- editar: el reloj del iPhone adelantado no gana a una edición de la web hecha después
select t_ok((web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000099', '{"note":{"note":"nuevo"}}', :'H') ->> 'hlc') = '2099-01-01T00:00:00.000Z-0006-0eb0000000000001', 'HLC subido por encima de la fila');
reset role;
select t_ok((select note from tx_items where sync_id = 'bbbbbbbb-0000-0000-0000-000000000099') = 'nuevo', 'la edición ganó');
select t_ok((select amount from tx_items where sync_id = 'bbbbbbbb-0000-0000-0000-000000000001') = -25.5, 'importe guardado');
select t_ok((select field_hlcs ? 'money' and field_hlcs ? 'note' from tx_items where sync_id = 'bbbbbbbb-0000-0000-0000-000000000001'), 'field_hlcs por unidad');
set role yala_web;
-- borrar uno normal; volver a borrarlo es not_found; upsert sobre borrado, not_found
select t_ok((web_delete_tx_item('bbbbbbbb-0000-0000-0000-000000000099', :'H') ->> 'deleted')::int = 1, 'borrar registro');
select t_expect($$select web_delete_tx_item('bbbbbbbb-0000-0000-0000-000000000099', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000099', '{"note":{"note":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');

-- 4 · Transferencia.
\set leg '{"money":{"amount":%s,"amount_in_preferred_currency":%s,"exchange_rate":1,"preferred_currency_code":"PEN","is_exchange_rate_provisional":false},"currency_code":{"currency_code":"PEN"},"date":{"date":"2026-12-17T15:00:00.000Z"},"account_ref":{"account_ref":"%s"}}'
select t_ok((web_create_transfer('abcdef99-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000010',
   format(:'leg', -100, -100, 'aaaaaaaa-0000-0000-0000-00000000000a')::jsonb, 'bbbbbbbb-0000-0000-0000-000000000011',
   format(:'leg', 100, 100, 'aaaaaaaa-0000-0000-0000-00000000000b')::jsonb, :'H') ->> 'legs')::int = 2, 'transferencia creada');
select t_ok((web_create_transfer('abcdef99-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000010',
   format(:'leg', -100, -100, 'aaaaaaaa-0000-0000-0000-00000000000a')::jsonb, 'bbbbbbbb-0000-0000-0000-000000000011',
   format(:'leg', 100, 100, 'aaaaaaaa-0000-0000-0000-00000000000b')::jsonb, :'H') ->> 'reason') = 'exists', 'reenvío idempotente');
select t_expect(format($$select web_create_transfer('99999999-0000-0000-0000-000000000002', 'bbbbbbbb-0000-0000-0000-000000000012', %L, 'bbbbbbbb-0000-0000-0000-000000000013', %L, '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$,
   format(:'leg', 100, 100, 'aaaaaaaa-0000-0000-0000-00000000000a'), format(:'leg', 100, 100, 'aaaaaaaa-0000-0000-0000-00000000000b')), 'yala_bad_request');
select t_expect(format($$select web_create_transfer('99999999-0000-0000-0000-000000000002', 'bbbbbbbb-0000-0000-0000-000000000012', %L, 'bbbbbbbb-0000-0000-0000-000000000013', %L, '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$,
   format(:'leg', -100, -100, 'aaaaaaaa-0000-0000-0000-00000000000a'), format(:'leg', 100, 100, 'aaaaaaaa-0000-0000-0000-00000000000a')), 'yala_bad_request');
select t_expect($$select web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000010', '{"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000b"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_ok((web_upsert_tx_item('bbbbbbbb-0000-0000-0000-000000000010', '{"note":{"note":"a ahorros"}}', :'H') ->> 'created') = 'false', 'nota de una pata');
reset role;
select t_ok((select count(*) from tx_items where transfer_pair_id = 'abcdef99-0000-0000-0000-000000000001' and balance_adjustment_type = 'transfer') = 0, 'el par va en mayúsculas');
select t_ok((select count(*) from tx_items where transfer_pair_id = 'abcdef99-0000-0000-0000-000000000001' collate "C" or transfer_pair_id = upper('abcdef99-0000-0000-0000-000000000001')) = 2, 'dos patas con el par');
set role yala_web;
select t_ok((web_delete_tx_item('bbbbbbbb-0000-0000-0000-000000000011', :'H') ->> 'deleted')::int = 2, 'borrar una pata borra las dos');
reset role;
select t_ok((select bool_and(deleted) from tx_items where transfer_pair_id = upper('abcdef99-0000-0000-0000-000000000001')), 'las dos borradas');
set role yala_web;

-- 5 · Bandeja.
select t_ok((web_update_inbox_draft('ffffffff-0000-0000-0000-000000000001', '{"note":{"note":"café grande"},"amount":{"amount":-14}}', :'H') ->> 'noop') = 'false', 'editar borrador');
select t_expect($$select web_update_inbox_draft('ffffffff-0000-0000-0000-000000000001', '{"status_raw":{"status_raw":"approved"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_update_inbox_draft('ffffffff-0000-0000-0000-000000000002', '{"note":{"note":"x"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_discard_inbox_draft('ffffffff-0000-0000-0000-000000000003', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_discard_inbox_draft('ffffffff-0000-0000-0000-0000000000aa', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_ok((web_approve_inbox_draft('ffffffff-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000020',
   format(:'leg', -14, -14, 'aaaaaaaa-0000-0000-0000-00000000000a')::jsonb, :'H') ->> 'tx_id') = 'bbbbbbbb-0000-0000-0000-000000000020', 'aprobar borrador');
select t_expect(format($$select web_approve_inbox_draft('ffffffff-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000021', %L, '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$,
   format(:'leg', -14, -14, 'aaaaaaaa-0000-0000-0000-00000000000a')), 'yala_conflict');
-- aprobar con registro inválido: no queda nada a medias
select t_expect(format($$select web_approve_inbox_draft('ffffffff-0000-0000-0000-000000000004', 'bbbbbbbb-0000-0000-0000-000000000022', %L, '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$,
   format(:'leg', -3, -3, 'aaaaaaaa-0000-0000-0000-00000000000c')), 'yala_bad_request');
select t_ok((web_discard_inbox_draft('ffffffff-0000-0000-0000-000000000004', :'H') ->> 'noop') = 'false', 'descartar borrador');
reset role;
select t_ok((select status_raw = 'approved' and approved_transaction_ref = 'bbbbbbbb-0000-0000-0000-000000000020' and note = 'café grande' from inbox_drafts where sync_id = 'ffffffff-0000-0000-0000-000000000001'), 'borrador aprobado y enlazado');
select t_ok((select count(*) from tx_items where sync_id = 'bbbbbbbb-0000-0000-0000-000000000022') = 0, 'aprobación fallida no deja registro');
select t_ok((select status_raw from inbox_drafts where sync_id = 'ffffffff-0000-0000-0000-000000000004') = 'rejected', 'descartado = rejected');
set role yala_web;

-- 6 · Cuentas, categorías, etiquetas.
select t_ok((web_upsert_account('aaaaaaaa-0000-0000-0000-000000000010', '{"name":{"name":"Nueva"},"currency_code":{"currency_code":"EUR"}}', :'H') ->> 'created')::boolean, 'crear cuenta');
select t_expect($$select web_upsert_account('aaaaaaaa-0000-0000-0000-000000000011', '{"name":{"name":"Sin divisa"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_account('aaaaaaaa-0000-0000-0000-000000000010', '{"is_system_account":{"is_system_account":true}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_account('aaaaaaaa-0000-0000-0000-000000000010', '{"parent_account_id":{"parent_account_id":"aaaaaaaa-0000-0000-0000-000000000010"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_archive_account('aaaaaaaa-0000-0000-0000-00000000000d', true, '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_ok((web_archive_account('aaaaaaaa-0000-0000-0000-000000000010', true, :'H') ->> 'noop') = 'false', 'archivar cuenta');
select t_ok((web_upsert_category('cccccccc-0000-0000-0000-000000000002', '{"name":{"name":"Ocio"},"is_income":{"is_income":false}}', :'H') ->> 'created')::boolean, 'crear categoría');
select t_expect($$select web_upsert_category('cccccccc-0000-0000-0000-000000000002', '{"is_system":{"is_system":true}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_expect($$select web_upsert_subcategory('dddddddd-0000-0000-0000-000000000002', '{"name":{"name":"Cine"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_ok((web_upsert_subcategory('dddddddd-0000-0000-0000-000000000002', '{"name":{"name":"Cine"},"category_ref":{"category_ref":"cccccccc-0000-0000-0000-000000000002"}}', :'H') ->> 'created')::boolean, 'crear subcategoría');
select t_expect($$select web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"   "}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_ok((web_upsert_tag('eeeeeeee-0000-0000-0000-000000000002', '{"name":{"name":"Casa"}}', :'H') ->> 'created')::boolean, 'crear etiqueta');

-- 7 · Presupuestos, metas, pagos programados.
select t_expect($$select web_upsert_budget('12121212-0000-0000-0000-000000000001', '{"name":{"name":"Mes"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_budget('12121212-0000-0000-0000-000000000001', '{"name":{"name":"Mes"},"budget":{"limit_amount":0,"currency_code":"PEN","natures":[],"subcategory_ids":[],"account_ids":[],"tag_refs":[]}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_budget('12121212-0000-0000-0000-000000000001', '{"name":{"name":"Mes"},"budget":{"limit_amount":500,"currency_code":"PEN","natures":[],"subcategory_ids":["dddddddd-0000-0000-0000-0000000000ff"],"account_ids":[],"tag_refs":[]}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_ok((web_upsert_budget('12121212-0000-0000-0000-000000000001', '{"name":{"name":"Mes"},"period_type":{"period_type":"monthly"},"budget":{"limit_amount":500,"currency_code":"PEN","natures":[],"subcategory_ids":["dddddddd-0000-0000-0000-000000000001"],"account_ids":[],"tag_refs":[]}}', :'H') ->> 'created')::boolean, 'crear presupuesto');
select t_ok((web_delete_budget('12121212-0000-0000-0000-000000000001', :'H') ->> 'op') = 'tombstone', 'borrar presupuesto');
select t_expect($$select web_delete_budget('12121212-0000-0000-0000-000000000001', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_found');
select t_expect($$select web_upsert_savings_goal('13131313-0000-0000-0000-000000000001', '{"name":{"name":"Viaje"},"target_amount":{"target_amount":-1}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_ok((web_upsert_savings_goal('13131313-0000-0000-0000-000000000001', '{"name":{"name":"Viaje"},"target_amount":{"target_amount":3000},"currency_code":{"currency_code":"PEN"}}', :'H') ->> 'created')::boolean, 'crear meta');
select t_ok((web_delete_savings_goal('13131313-0000-0000-0000-000000000001', :'H') ->> 'op') = 'tombstone', 'borrar meta');
select t_expect($$select web_upsert_scheduled_payment('14141414-0000-0000-0000-000000000001', '{"name":{"name":"Luz"},"currency_code":{"currency_code":"PEN"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_bad_request');
select t_expect($$select web_upsert_scheduled_payment('14141414-0000-0000-0000-000000000001', '{"group_zone_id":{"group_zone_id":"G"}}', '2026-12-17T10:00:00.000Z-0000-0eb0000000000001')$$, 'yala_not_allowed');
select t_ok((web_upsert_scheduled_payment('14141414-0000-0000-0000-000000000001', '{"name":{"name":"Luz"},"currency_code":{"currency_code":"PEN"},"account_ref":{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000a"},"split":{"amount":80,"split_type":null,"split_total_amount":null,"split_participant_ids_raw":null,"split_values_raw":null}}', :'H') ->> 'created')::boolean, 'crear pago programado');
select t_ok((web_delete_scheduled_payment('14141414-0000-0000-0000-000000000001', :'H') ->> 'op') = 'tombstone', 'borrar pago programado');
reset role;
select 'TODO VERDE' as resultado;
