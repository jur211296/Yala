-- Casos de web9_16 (YAL-857). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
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
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('K', 'clave-de-prueba'),
  ('G', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'), ('V', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455557777'),
  ('P', '0f8e2c1a-aaaa-4222-8333-444455556661'), ('M', '0f8e2c1a-aaaa-4222-8333-444455556662'), ('AB', '0f8e2c1a-aaaa-4222-8333-444455556663'),
  ('X', '0f8e2c1a-aaaa-4222-8333-444455556664'),
  ('BCP', 'cccccccc-0000-4000-8000-000000000001'), ('WISE', 'cccccccc-0000-4000-8000-000000000002'), ('SIS', 'cccccccc-0000-4000-8000-000000000003');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B');

create function prueba.tx(p_amount text, p_cuenta text, p_currency text default 'PEN') returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false),
    'currency_code', jsonb_build_object('currency_code', p_currency), 'date', jsonb_build_object('date', '2026-12-28T17:00:00.000Z'),
    'account_ref', jsonb_build_object('account_ref', prueba.r(p_cuenta))) $$;
create function prueba.cols(p_amount numeric, p_cuenta text) returns jsonb language sql as $$
  select jsonb_build_object('amount', p_amount, 'note', 'Pasaje', 'date', '2026-12-28T17:00:00.000Z', 'account_ref', prueba.r(p_cuenta), 'cached_account_name', 'BCP', 'cached_currency_code', 'PEN') $$;
-- Un pago como lo arma el gateway (`writeSettlement`). `p_mas`: la marca y la fecha.
create function prueba.pagar(p_grupo text, p_id text, p_de text, p_a text, p_importe numeric, p_mas jsonb) returns jsonb language plpgsql as $$
declare v_h text := prueba.h(); v_f jsonb := jsonb_build_object(
  'smoney', jsonb_build_object('amount', p_importe, 'currency_code', 'PEN'), 'date', jsonb_build_object('date', '2026-12-28T17:00:00Z'),
  'from_member_key', jsonb_build_object('from_member_key', prueba.r(p_grupo || p_de)), 'to_member_key', jsonb_build_object('to_member_key', prueba.r(p_grupo || p_a)),
  'is_confirmed', '{"is_confirmed":true}'::jsonb) || p_mas;
begin
  return public.web_add_group_settlement(prueba.r(p_grupo), prueba.r(p_id)::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), prueba.r('K'), v_h);
end $$;
create function prueba.mover(p_id text, p_due timestamptz) returns jsonb language sql as $$ select public.web_update_group_loan_date(prueba.r('G'), prueba.r(p_id)::uuid, p_due, prueba.h()) $$;
create function prueba.cobrar(p_grupo text, p_id text, p_fields jsonb, p_cols jsonb) returns jsonb language sql as $$
  select public.web_person_payment_account(prueba.r(p_grupo), prueba.r(p_id)::uuid, gen_random_uuid(), p_fields, gen_random_uuid(), p_cols, prueba.h()) $$;
create function prueba.pago(p_id text) returns public.split_settlements language sql security definer as $$ select * from public.split_settlements where sync_id = prueba.r(p_id)::uuid $$;
-- Lo que un pago dejó en las cuentas de Ana, siguiendo su marca.
create function prueba.dejo(p_id text) returns text language sql security definer as $$
  select string_agg(a.name || ' ' || t.amount::numeric(10,2) || case when t.split_settlement_id is null then '' else ' CON ENLACE' end, ', ')
    from public.inbox_drafts d join public.tx_items t on t.user_id = d.user_id and t.sync_id = d.approved_transaction_ref join public.accounts a on a.sync_id = t.account_ref and a.user_id = t.user_id
   where d.user_id = prueba.r('A')::uuid and not d.deleted and d.status_raw = 'approved' and d.split_settlement_id = upper(prueba.r(p_id)) $$;
create function prueba.pendientes() returns bigint language sql security definer as $$
  select count(*) from public.inbox_drafts where user_id = prueba.r('A')::uuid and not deleted and status_raw = 'pending' $$;
grant execute on all functions in schema prueba to yala_web;

-- «G»: el grupo de dos de Ana y Bruno. «V»: un viaje de los dos, que no es una persona.
set role yala_web;
select prueba.como('A');
select public.web_create_group(prueba.r('G'), 'Bruno', 'PEN', 'person.2.fill', '#8B5CF6', 'Ana', prueba.r('K'));
select public.web_create_group(prueba.r('V'), 'Viaje', 'PEN', 'airplane', '#8B5CF6', 'Ana', prueba.r('K'));
reset role;
update public.split_groups set is_person = true where group_id = prueba.r('G');
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, field_hlcs, hlc, server_seq)
select prueba.r(g), prueba.r('B'), prueba.r('B')::uuid, extensions.pgp_sym_encrypt('Bruno', prueba.r('K')), 'member', 'active', now(),
       jsonb_build_object('profile', public.server_hlc(), 'membership', public.server_hlc()), public.server_hlc(), 0 from (values ('G'), ('V')) t(g);
insert into prueba.v select g || m, public.web_member_ref(prueba.r(g), prueba.r(m)) from (values ('G'), ('V')) t(g), (values ('A'), ('B')) u(m);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (prueba.r('A')::uuid, prueba.r('BCP')::uuid, 'BCP', 'PEN', false, false, public.server_hlc()), (prueba.r('A')::uuid, prueba.r('WISE')::uuid, 'Wise', 'USD', false, false, public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('SIS')::uuid, 'Grupos', 'PEN', false, true, public.server_hlc());

-- ─── 1 · El préstamo lleva su marca y su fecha (PAGO-15) ─────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como('A');
select prueba.pagar('G', 'P', 'A', 'B', 500, '{"is_loan":{"is_loan":true},"loan_due_date":{"loan_due_date":"2027-01-15T17:00:00Z"}}');
select prueba.ok((prueba.pago('P')).is_loan and (prueba.pago('P')).loan_due_date = '2027-01-15T17:00:00Z', '«Le presté» S/ 500, para el 15 de enero');
select prueba.pagar('G', 'M', 'B', 'A', 80, '{"is_loan":{"is_loan":true},"loan_due_date":{"loan_due_date":null}}');
select prueba.ok((prueba.pago('M')).is_loan and (prueba.pago('M')).loan_due_date is null, '«Me prestó» sin fecha');
select prueba.pagar('G', 'AB', 'B', 'A', 200, '{}');
select prueba.ok(not (prueba.pago('AB')).is_loan, 'un abono es un pago normal');
select prueba.pagar('V', 'X', 'A', 'B', 30, '{}');
select prueba.ok((select r.is_loan and r.amount::numeric = 500 from public.groups_pull_rows_split_settlements(prueba.r('G'), 0, 50, prueba.r('K')) r where r.sync_id = prueba.r('P')::uuid), 'la web lo lee de vuelta con su marca');

-- ─── 2 · La fecha para devolver (PAGO-16) ────────────────────────────────────────────────────────────────────────────
select prueba.mover('P', '2027-02-01T17:00:00Z');
select prueba.ok((prueba.pago('P')).loan_due_date = '2027-02-01T17:00:00Z' and (prueba.pago('P')).is_loan and (prueba.pago('P')).is_confirmed, 'quien prestó la mueve, y lo demás no cambia');
select prueba.mover('P', null);
select prueba.ok((prueba.pago('P')).loan_due_date is null, 'y la quita');
select prueba.falla($$select prueba.mover('M', '2027-02-01T17:00:00Z')$$, 'yala_not_authorized', 'a quien le prestaron no la mueve');
select prueba.falla($$select prueba.mover('AB', '2027-02-01T17:00:00Z')$$, 'yala_not_authorized', 'un abono no tiene fecha');
select prueba.falla($$select prueba.mover('P', '1980-01-01T00:00:00Z')$$, 'yala_bad_request', 'una fecha de otro siglo');
select prueba.falla($$select prueba.mover('X', '2027-02-01T17:00:00Z')$$, 'yala_not_found', 'un pago de otro grupo');
select prueba.como('B');
select prueba.falla($$select prueba.mover('P', '2027-02-01T17:00:00Z')$$, 'yala_not_authorized', 'Bruno no mueve el préstamo de Ana');

-- ─── 3 · El dinero, en tu cuenta ─────────────────────────────────────────────────────────────────────────────────────
reset role;
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, source_type_raw, needs_user_input, status_raw, split_settlement_id, split_group_zone_id, updated_at_domain, hlc) values
 (prueba.r('A')::uuid, gen_random_uuid(), '', -500, '2026-12-28T17:00:00Z', 'groupSettlement', '{account}', 'pending', upper(prueba.r('P')), prueba.r('G'), now(), public.server_hlc());
set role yala_web;
select prueba.como('A');
select prueba.falla($$select prueba.cobrar('G', 'P', prueba.tx('500', 'BCP'), prueba.cols(500, 'BCP'))$$, 'yala_bad_request', 'lo que prestas no entra');
select prueba.falla($$select prueba.cobrar('G', 'AB', prueba.tx('-200', 'BCP'), prueba.cols(-200, 'BCP'))$$, 'yala_bad_request', 'lo que te devuelven no sale');
select prueba.falla($$select prueba.cobrar('G', 'P', prueba.tx('-500', 'BCP'), prueba.cols(-400, 'BCP'))$$, 'yala_bad_request', 'la marca y el registro, con el mismo importe');
select prueba.falla($$select prueba.cobrar('G', 'P', prueba.tx('-500', 'WISE', 'USD'), prueba.cols(-500, 'WISE'))$$, 'yala_bad_request', 'una cuenta en otra moneda');
select prueba.falla($$select prueba.cobrar('G', 'P', prueba.tx('-500', 'SIS'), prueba.cols(-500, 'SIS'))$$, 'yala_bad_request', 'la cuenta de Grupos no es tuya');
select prueba.falla($$select prueba.cobrar('V', 'X', prueba.tx('-30', 'BCP'), prueba.cols(-30, 'BCP'))$$, 'yala_not_allowed', 'un grupo que no es una persona');
select prueba.falla($$select prueba.cobrar('G', 'X', prueba.tx('-30', 'BCP'), prueba.cols(-30, 'BCP'))$$, 'yala_not_found', 'un pago que no es de ese grupo');
select prueba.cobrar('G', 'P', prueba.tx('-500', 'BCP'), prueba.cols(-500, 'BCP'));
select prueba.ok(prueba.dejo('P') = 'BCP -500.00' and prueba.pendientes() = 0, 'prestar sale de la cuenta, sin enlace, y el pendiente del iPhone se va: ' || coalesce(prueba.dejo('P'), '—'));
-- Sin nota ni categoría, como lo manda el Worker si la app aún no creó «Liquidación recibida».
select prueba.cobrar('G', 'M', prueba.tx('80', 'BCP'), prueba.cols(80, 'BCP') || '{"note":"","subcategory_ref":null}');
select prueba.cobrar('G', 'AB', prueba.tx('200', 'BCP'), prueba.cols(200, 'BCP'));
select prueba.ok(prueba.dejo('M') = 'BCP 80.00' and prueba.dejo('AB') = 'BCP 200.00', 'lo que te prestan y lo que te devuelven entra');
select prueba.ok((prueba.cobrar('G', 'P', prueba.tx('-500', 'BCP'), prueba.cols(-500, 'BCP')) ->> 'already')::boolean and prueba.dejo('P') = 'BCP -500.00', 'dos veces no duplica');
select prueba.ok(has_column_privilege('public.inbox_drafts', 'split_settlement_id', 'SELECT') and has_column_privilege('public.inbox_drafts', 'approved_transaction_ref', 'SELECT'), 'la web lee de qué pago es cada registro');
reset role;
\echo casos web9_16: verdes
