-- Casos de web9_13 (YAL-853). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
-- con los claims de la web; lo escrito se comprueba como `postgres`. Cada fallo sale como «FALLO …».
\pset tuples_only on
\pset format unaligned
create schema prueba;
grant usage on schema prueba to yala_web;
create table prueba.v (k text primary key, v text);
create sequence prueba.hs;
create function prueba.r(p_k text) returns text language sql stable security definer as $$ select v from prueba.v where k = p_k $$;
create function prueba.h() returns text language sql volatile security definer as
  $$ select to_char(clock_timestamp() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') || '-' || lpad(nextval('prueba.hs')::text, 4, '0') || '-0eb0000000000001' $$;
create function prueba.como(p_quien text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', prueba.r(p_quien), 'role', 'yala_web', 'client_id', '03e0f13b-818f-4a93-8e69-701ea6343fda')::text, false) $$;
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

insert into prueba.v values
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('C', 'aaaaaaaa-0000-4000-8000-000000000003'),
  ('G', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'), ('K', 'clave-de-prueba'),
  ('E', '0f8e2c1a-aaaa-4222-8333-444455556666'), ('S', '0f8e2c1a-bbbb-4222-8333-444455556661'), ('S2', '0f8e2c1a-bbbb-4222-8333-444455556662'),
  ('BCP', 'cccccccc-0000-4000-8000-000000000001'), ('WISE', 'cccccccc-0000-4000-8000-000000000002'), ('SIS', 'cccccccc-0000-4000-8000-000000000003'),
  ('CAT', 'cccccccc-0000-4000-8000-000000000004'), ('SUB', 'cccccccc-0000-4000-8000-000000000005'), ('PRES', 'cccccccc-0000-4000-8000-000000000006'),
  ('T1', 'dddddddd-0000-4000-8000-000000000001'), ('T2', 'dddddddd-0000-4000-8000-000000000002'), ('T3', 'dddddddd-0000-4000-8000-000000000003'),
  ('M1', 'dddddddd-0000-4000-8000-0000000000a1');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B', 'C');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B', 'C');
grant execute on all functions in schema prueba to yala_web;

-- Un registro como lo empaqueta el Worker.
create function prueba.tx(p_amount text, p_cuenta text, p_sub text default null, p_currency text default 'PEN') returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false),
    'currency_code', jsonb_build_object('currency_code', p_currency), 'date', jsonb_build_object('date', '2026-12-28T17:00:00.000Z'),
    'account_ref', jsonb_build_object('account_ref', prueba.r(p_cuenta)), 'subcategory_ref', jsonb_build_object('subcategory_ref', prueba.r(p_sub))) $$;
-- El gasto del grupo como lo arma el gateway. `p_partes`: {"A": 70, "B": 30}.
create function prueba.cuotas_de(p_partes jsonb, p_h text) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('sync_id', '0f8e2c1a-000' || ascii(e.key) % 10 || '-4222-8333-444455556666',
    'fields', jsonb_build_object('gshare', jsonb_build_object('expense_id', prueba.r('E'), 'member_key', prueba.r('ref' || e.key), 'amount', e.value)),
    'field_hlcs', jsonb_build_object('gshare', p_h))) from jsonb_each(p_partes) e $$;
create function prueba.editar(p_importe numeric, p_partes jsonb, p_mas jsonb) returns jsonb language plpgsql as $$
declare v_h text := prueba.h(); v_f jsonb;
begin
  v_f := jsonb_build_object('gmoney', jsonb_build_object('amount', p_importe, 'currency_code', 'PEN'),
    'last_edited_by_member_key', jsonb_build_object('last_edited_by_member_key', prueba.r('refA'))) || p_mas;
  return public.web_update_group_expense(prueba.r('G'), prueba.r('E')::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k),
    prueba.cuotas_de(p_partes, v_h), prueba.r('K'), v_h);
end $$;
create function prueba.pagar(p_id text, p_de text, p_a text, p_quien text, p_confirmado boolean) returns jsonb language plpgsql as $$
declare v_h text := prueba.h(); v_f jsonb := jsonb_build_object(
  'smoney', jsonb_build_object('amount', 50, 'currency_code', 'PEN'), 'date', jsonb_build_object('date', '2026-12-28T17:00:00Z'),
  'from_member_key', jsonb_build_object('from_member_key', prueba.r('ref' || p_de)), 'to_member_key', jsonb_build_object('to_member_key', prueba.r('ref' || p_a)),
  'is_confirmed', jsonb_build_object('is_confirmed', p_confirmado), 'recorded_by_member_key', jsonb_build_object('recorded_by_member_key', prueba.r('ref' || p_quien)));
begin
  return public.web_add_group_settlement(prueba.r('G'), prueba.r(p_id)::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), prueba.r('K'), v_h);
end $$;
-- Lo escrito, para comprobarlo desde el rol de la web.
create function prueba.gasto() returns text language sql security definer as $$
  select e.split_type || ' · ' || coalesce(e.subcategory_name, '—') || ' · ' || (
    select string_agg(trim(trailing '.' from trim(trailing '0' from extensions.pgp_sym_decrypt(s.amount, prueba.r('K')))), '/' order by s.sync_id) from public.split_shares s where s.expense_id = e.sync_id and not s.deleted)
    from public.split_expenses e where e.sync_id = prueba.r('E')::uuid $$;
create function prueba.pago(p_id text) returns public.split_settlements language sql security definer as $$ select * from public.split_settlements where sync_id = prueba.r(p_id)::uuid $$;
create function prueba.importe_pago(p_id text) returns numeric language sql security definer as $$ select extensions.pgp_sym_decrypt((prueba.pago(p_id)).amount, prueba.r('K'))::numeric $$;
create function prueba.mios(p_k text) returns text language sql security definer as $$
  select string_agg(a.name || ' ' || t.amount::numeric(10,2), ', ' order by t.amount) from public.tx_items t join public.accounts a on a.sync_id = t.account_ref and a.user_id = t.user_id
   where t.user_id = prueba.r('A')::uuid and not t.deleted and (upper(t.split_expense_id) = upper(prueba.r(p_k)) or t.sync_id::text = prueba.r(p_k)) $$;
create function prueba.borradores(p_estado text) returns bigint language sql security definer as $$
  select count(*) from public.inbox_drafts where user_id = prueba.r('A')::uuid and not deleted and status_raw = p_estado $$;
grant execute on all functions in schema prueba to yala_web;

set role yala_web;
select prueba.como('A');
select public.web_create_group(prueba.r('G'), 'Viaje', 'PEN', 'person.2.fill', '#8B5CF6', 'Ana', prueba.r('K'));
reset role;
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, field_hlcs, hlc, server_seq)
select prueba.r('G'), prueba.r(k), prueba.r(k)::uuid, extensions.pgp_sym_encrypt(n, prueba.r('K')), 'member', 'active', now(),
       jsonb_build_object('profile', public.server_hlc(), 'membership', public.server_hlc()), public.server_hlc(), 0
  from (values ('B', 'Bruno'), ('C', 'Carla')) t(k, n);
insert into prueba.v select 'ref' || k, public.web_member_ref(prueba.r('G'), prueba.r(k)) from (values ('A'), ('B'), ('C')) t(k);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (prueba.r('A')::uuid, prueba.r('BCP')::uuid, 'BCP', 'PEN', false, false, public.server_hlc()), (prueba.r('A')::uuid, prueba.r('WISE')::uuid, 'Wise', 'USD', false, false, public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('SIS')::uuid, 'Grupos', 'PEN', false, true, public.server_hlc());
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, prueba.r('CAT')::uuid, 'Comida', false, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, is_system, hlc) values
 (prueba.r('A')::uuid, prueba.r('SUB')::uuid, 'Restaurante', prueba.r('CAT')::uuid, false, public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('PRES')::uuid, 'Préstamo a grupos', prueba.r('CAT')::uuid, true, public.server_hlc());

-- ─── 1 · Repartos y categoría (GRU-05, GRU-07) ───────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como('A');
do $$
declare v_h text := prueba.h(); v_f jsonb := jsonb_build_object(
  'gmoney', '{"amount":100,"currency_code":"PEN"}'::jsonb, 'expense_description', '{"expense_description":"Cena"}'::jsonb, 'date', '{"date":"2026-12-28T17:00:00Z"}'::jsonb,
  'paid_by_member_key', jsonb_build_object('paid_by_member_key', prueba.r('refA')), 'split_type', '{"split_type":"percentage"}'::jsonb, 'subcategory_name', '{"subcategory_name":"Restaurante"}'::jsonb);
begin
  perform public.web_add_group_expense(prueba.r('G'), prueba.r('E')::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), prueba.cuotas_de('{"A":70,"B":30}', v_h), prueba.r('K'), v_h);
end $$;
select prueba.ok(prueba.gasto() = 'percentage · Restaurante · 70/30', 'crear por porcentaje y con categoría: ' || prueba.gasto());
select prueba.editar(120, '{"A":84,"B":36}', '{"split_type":{"split_type":"percentage"}}');
select prueba.ok(prueba.gasto() = 'percentage · Restaurante · 84/36', 'GRU-05: de 100 a 120, 84 y 36: ' || prueba.gasto());
select prueba.editar(120, '{"A":80,"B":40}', '{"split_type":{"split_type":"shares"},"subcategory_name":{"subcategory_name":"Mercado"}}');
select prueba.ok(prueba.gasto() = 'shares · Mercado · 80/40', 'por partes, y otra categoría: ' || prueba.gasto());
select prueba.editar(120, '{"A":80,"B":40}', '{"subcategory_name":{"subcategory_name":null}}');
select prueba.ok(prueba.gasto() = 'shares · — · 80/40', 'quitar la categoría: ' || prueba.gasto());
select prueba.falla($$select prueba.editar(120, '{"A":80,"B":40}', '{"split_type":{"split_type":"azar"}}')$$, 'yala_bad_request', 'un reparto que no existe');
select prueba.falla($$select prueba.editar(120, '{"A":80,"B":30}', '{"split_type":{"split_type":"percentage"}}')$$, 'yala_bad_request', 'partes que no suman');
select prueba.falla($$select prueba.editar(120, '{"A":80,"B":40}', '{"subcategory_name":{"subcategory_name":"  "}}')$$, 'yala_bad_request', 'una categoría en blanco');
select prueba.falla($$select prueba.editar(120, '{"A":80,"B":40}', '{"subcategory_name":{"subcategory_name":7}}')$$, 'yala_bad_request', 'una categoría que no es texto');
select prueba.falla($$select prueba.editar(120, '{"A":80,"B":40}', '{"subcategory_name":{}}')$$, 'yala_bad_request', 'una categoría sin valor');
select prueba.falla($$select prueba.editar(120, '{"A":80,"B":40}', '{"is_settled":{"is_settled":true}}')$$, 'yala_bad_request', 'lo demás del gasto sigue cerrado');

-- ─── 2 · Confirmar un pago (GRU-06): Bruno apunta por Ana un pago de S/ 50 a Carla ───────────────────────────────────
select prueba.como('B');
select prueba.pagar('S', 'A', 'C', 'B', false);
select prueba.falla(format('select public.web_confirm_group_settlement(%L, %L, prueba.h())', prueba.r('G'), prueba.r('S')), 'yala_not_authorized', 'quien lo apuntó no lo confirma');
select prueba.como('A');
select prueba.falla(format('select public.web_confirm_group_settlement(%L, %L, prueba.h())', prueba.r('G'), prueba.r('S')), 'yala_not_authorized', 'quien paga no lo confirma');
select prueba.falla(format('select public.web_group_settlement_account(%L, %L, %L, prueba.tx(''-50'', ''BCP''), %L, ''{"amount":-50}'', prueba.h())', prueba.r('G'), prueba.r('S'), prueba.r('T2'), prueba.r('M1')), 'yala_not_allowed', 'sin confirmar no sale de ninguna cuenta');
select prueba.ok(not (prueba.pago('S')).is_confirmed, 'sigue pendiente');
select prueba.como('C');
select prueba.falla(format('select public.web_confirm_group_settlement(%L, %L, prueba.h())', prueba.r('G'), gen_random_uuid()), 'yala_not_found', 'un pago que no está');
select public.web_confirm_group_settlement(prueba.r('G'), prueba.r('S')::uuid, prueba.h());
select prueba.ok((prueba.pago('S')).is_confirmed and (prueba.pago('S')).recorded_by_member_key = prueba.r('refB') and prueba.importe_pago('S') = 50,
                 'Carla lo confirma, y ni el importe ni quién lo apuntó cambian');
select prueba.ok((public.web_confirm_group_settlement(prueba.r('G'), prueba.r('S')::uuid, prueba.h()) ->> 'already')::boolean, 'confirmarlo dos veces no hace nada');

-- ─── 3 · El gasto, en tu cuenta (GRU-08) ─────────────────────────────────────────────────────────────────────────────
create function pg_temp.gasto_en(p_tx text, p_campos jsonb, p_loan jsonb) returns jsonb language sql as $$
  select public.web_group_expense_account(prueba.r('G'), prueba.r('E')::uuid, prueba.r(p_tx)::uuid, p_campos, p_loan, prueba.h()) $$;
create function pg_temp.prestamo(p_importe text) returns jsonb language sql as $$ select jsonb_build_object('id', prueba.r('T3'), 'fields', prueba.tx(p_importe, 'SIS', 'PRES')) $$;
select prueba.como('B');
select prueba.falla($$select pg_temp.gasto_en('T1', prueba.tx('-120', 'BCP'), null)$$, 'yala_not_allowed', 'quien no lo pagó no lo registra');
select prueba.como('A');
select prueba.falla($$select pg_temp.gasto_en('T1', prueba.tx('-120', 'WISE', null, 'USD'), null)$$, 'yala_bad_request', 'una cuenta en otra moneda');
select prueba.falla($$select pg_temp.gasto_en('T1', prueba.tx('-120', 'SIS'), null)$$, 'yala_bad_request', 'ni la cuenta Grupos');
select prueba.falla($$select pg_temp.gasto_en('T1', prueba.tx('120', 'BCP'), null)$$, 'yala_bad_request', 'un gasto no suma');
select prueba.ok(prueba.mios('E') is null, 'lo rechazado no deja nada');
select pg_temp.gasto_en('T1', prueba.tx('-120', 'BCP', 'SUB'), pg_temp.prestamo('40'));
select prueba.ok(prueba.mios('E') = 'BCP -120.00, Grupos 40.00', 'salen 120 de la cuenta y 40 son préstamo: ' || coalesce(prueba.mios('E'), 'nada'));
select prueba.ok((pg_temp.gasto_en('T2', prueba.tx('-120', 'BCP', 'SUB'), pg_temp.prestamo('40')) ->> 'already')::boolean and prueba.mios('E') = 'BCP -120.00, Grupos 40.00', 'dos veces no duplica');

-- ─── 4 · El pago, en tu cuenta (GRU-08) ──────────────────────────────────────────────────────────────────────────────
create function pg_temp.pago_en(p_campos jsonb, p_cols jsonb) returns jsonb language sql as $$
  select public.web_group_settlement_account(prueba.r('G'), prueba.r('S2')::uuid, prueba.r('T2')::uuid, p_campos, prueba.r('M1')::uuid, p_cols, prueba.h()) $$;
create function pg_temp.cols(p_amount numeric, p_cuenta text) returns jsonb language sql as $$
  select jsonb_build_object('amount', p_amount, 'note', 'Taxi', 'date', '2026-12-28T17:00:00.000Z', 'account_ref', prueba.r(p_cuenta), 'cached_account_name', 'BCP', 'cached_currency_code', 'PEN') $$;
select prueba.pagar('S2', 'A', 'B', 'A', true);
reset role;
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, source_type_raw, needs_user_input, status_raw, split_settlement_id, split_group_zone_id, updated_at_domain, hlc) values
 (prueba.r('A')::uuid, gen_random_uuid(), '', -50, '2026-12-28T17:00:00Z', 'groupSettlement', '{account}', 'pending', upper(prueba.r('S2')), prueba.r('G'), now(), public.server_hlc());
set role yala_web;
select prueba.falla($$select pg_temp.pago_en(prueba.tx('50', 'BCP'), pg_temp.cols(50, 'BCP'))$$, 'yala_bad_request', 'lo que pagas no entra');
select prueba.falla($$select pg_temp.pago_en(prueba.tx('-50', 'BCP'), pg_temp.cols(-40, 'BCP'))$$, 'yala_bad_request', 'la marca y el registro, con el mismo importe');
select prueba.falla($$select pg_temp.pago_en(prueba.tx('-50', 'WISE', null, 'USD'), pg_temp.cols(-50, 'WISE'))$$, 'yala_bad_request', 'una cuenta en otra moneda');
select prueba.falla($$select pg_temp.pago_en(prueba.tx('-50', 'BCP'), pg_temp.cols(-50, 'BCP') || '{"status_raw":"pending"}')$$, 'yala_bad_request', 'la marca no la decide quien llama');
select prueba.falla($$select pg_temp.pago_en(prueba.tx('-50', 'BCP'), pg_temp.cols(-50, 'BCP') - 'amount')$$, 'yala_bad_request', 'una marca sin importe');
select pg_temp.pago_en(prueba.tx('-50', 'BCP'), pg_temp.cols(-50, 'BCP'));
select prueba.ok(prueba.mios('T2') = 'BCP -50.00' and prueba.borradores('approved') = 1 and prueba.borradores('pending') = 0, 'sale de la cuenta, con su marca, y el pendiente del iPhone se va');
select prueba.ok((pg_temp.pago_en(prueba.tx('-50', 'BCP'), pg_temp.cols(-50, 'BCP')) ->> 'already')::boolean, 'dos veces no duplica');
reset role;
select prueba.ok((select split_settlement_id is null from public.tx_items where sync_id = prueba.r('T2')::uuid)
  and (select upper(split_settlement_id) = upper(prueba.r('S2')) and approved_transaction_ref = prueba.r('T2')::uuid and source_type_raw = 'groupSettlement' from public.inbox_drafts where sync_id = prueba.r('M1')::uuid),
  'el registro va suelto y la marca lo enlaza (D7)');
\echo casos web9_13: verdes
