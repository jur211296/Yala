-- Casos de web9_14 (YAL-855). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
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
  ('DIEGO', 'SplitGroup-diego'), ('AJENO', 'SplitGroup-ajeno'), ('CUSCO', 'SplitGroup-cusco'),
  ('BCP', 'cccccccc-0000-4000-8000-000000000001'), ('WISE', 'cccccccc-0000-4000-8000-000000000002'), ('VIEJA', 'cccccccc-0000-4000-8000-000000000003'),
  ('BBVA', 'cccccccc-0000-4000-8000-000000000006'), ('CAT', 'cccccccc-0000-4000-8000-000000000004'), ('SUB', 'cccccccc-0000-4000-8000-000000000005'),
  ('V', 'eeeeeeee-0000-4000-8000-000000000001'), ('LUZ', 'eeeeeeee-0000-4000-8000-000000000002'), ('VG', 'eeeeeeee-0000-4000-8000-000000000003'),
  ('T1', 'dddddddd-0000-4000-8000-000000000001'), ('T2', 'dddddddd-0000-4000-8000-000000000002'), ('T3', 'dddddddd-0000-4000-8000-000000000003'),
  ('D1', '77777777-0000-4000-8000-000000000001'), ('D2', '77777777-0000-4000-8000-000000000002'), ('D3', '77777777-0000-4000-8000-000000000003');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B', 'C');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B', 'C');

-- Lo que empaqueta el Worker. `p_plano`: {columna: valor}; las del importe viajan juntas.
create function prueba.unidades(p_plano jsonb) returns jsonb language sql as $$
  select coalesce(jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) filter (where e.key <> 'amount'), '{}'::jsonb)
    || case when p_plano ? 'amount' then jsonb_build_object('split', jsonb_build_object('amount', p_plano -> 'amount', 'split_type', null, 'split_total_amount', null,
         'split_participant_ids_raw', null, 'split_values_raw', null)) else '{}'::jsonb end from jsonb_each(p_plano) e $$;
create function prueba.guardar(p_id text, p_plano jsonb, p_cobrado numeric default 0, p_pend jsonb default '[]') returns jsonb language sql as $$
  select public.web_save_sale(prueba.r(p_id)::uuid, prueba.unidades(p_plano), p_cobrado, p_pend, prueba.h()) $$;
create function prueba.alta(p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('name', 'iPhone 13', 'amount', '300.0000', 'currency_code', 'PEN', 'transaction_type', 'income', 'account_ref', prueba.r('BCP'),
    'subcategory_ref', prueba.r('SUB'), 'is_recurring', true, 'recurrence_type', 'monthly', 'recurrence_interval', 1, 'next_due_date', '2026-12-20T05:00:00.000Z',
    'end_date', '2027-05-20T05:00:00.000Z', 'day_of_month', 20, 'is_active', true, 'notify_on_due_date', false, 'notify_days_before', 0, 'last_paid_date', null,
    'created_at', '2026-12-15T17:00:00.000Z', 'sale_total', '1800.0000', 'sale_installment_count', 6, 'sale_first_due_date', '2026-12-20T05:00:00.000Z',
    'sale_counts_as', null, 'sale_person_zone_id', prueba.r('DIEGO')) || p_mas $$;
create function prueba.tx(p_amount text, p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false))
    || prueba.unidades(jsonb_build_object('currency_code', 'PEN', 'date', '2027-01-15T17:00:00.000Z', 'local_day', '2027-01-15', 'note', 'iPhone 13', 'account_ref', prueba.r('BCP'),
       'category_ref', prueba.r('CAT'), 'subcategory_ref', prueba.r('SUB'), 'scheduled_payment_ref', prueba.r('V'), 'created_at', '2027-01-15T17:00:00.000Z') || p_mas) $$;
create function prueba.cobrar(p_tx text, p_amount text, p_plano jsonb, p_cobrado numeric, p_pend jsonb default '[]', p_mas jsonb default '{}', p_venta text default 'V') returns jsonb language sql as $$
  select public.web_collect_sale(prueba.r(p_venta)::uuid, prueba.r(p_tx)::uuid, prueba.tx(p_amount, p_mas), prueba.unidades(p_plano), p_cobrado, p_pend, prueba.h()) $$;
create function prueba.toca(p_amount text, p_fecha text) returns jsonb language sql as $$
  select jsonb_build_object('amount', p_amount, 'next_due_date', p_fecha || 'T05:00:00.000Z', 'is_active', true) $$;
create function prueba.pend(p_k text, p_amount text) returns jsonb language sql as $$ select jsonb_build_object('id', prueba.r(p_k), 'amount', p_amount) $$;
-- Lo escrito, para comprobarlo desde el rol de la web.
create function prueba.venta(p_k text) returns text language sql security definer as $$
  select name || ' · ' || amount::numeric(10,2) || ' · ' || to_char(next_due_date at time zone 'utc', 'YYYY-MM-DD') || ' · ' || sale_total::numeric(10,2) || '/' || sale_installment_count || ' · ' || coalesce(sale_person_zone_id, '—') || case when deleted then ' · borrada' else '' end
    from public.scheduled_payments where user_id = prueba.r('A')::uuid and sync_id = prueba.r(p_k)::uuid $$;
create function prueba.regs() returns text language sql security definer as $$
  select string_agg(amount::numeric(10,2) || case when scheduled_payment_ref is null then ' suelto' else ' enlazado' end, ', ' order by sync_id) from public.tx_items where user_id = prueba.r('A')::uuid and not deleted $$;
create function prueba.pends() returns text language sql security definer as $$
  select string_agg(right(sync_id::text, 1) || '=' || amount::numeric(10,2), ', ' order by sync_id) from public.inbox_drafts where user_id = prueba.r('A')::uuid and not deleted and status_raw = 'pending' $$;
grant execute on all functions in schema prueba to yala_web;

insert into public.split_groups (group_id, currency_code, is_person, hlc, server_seq) values
 (prueba.r('DIEGO'), 'PEN', true, public.server_hlc(), 0), (prueba.r('AJENO'), 'PEN', true, public.server_hlc(), 0), (prueba.r('CUSCO'), 'PEN', false, public.server_hlc(), 0);
insert into public.group_members (group_id, member_key, user_id, role, status, joined_at, hlc, server_seq)
select prueba.r(g), prueba.r(u), prueba.r(u)::uuid, 'member', 'active', now(), public.server_hlc(), 0
  from (values ('DIEGO', 'A'), ('DIEGO', 'B'), ('AJENO', 'B'), ('AJENO', 'C'), ('CUSCO', 'A')) t(g, u);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (prueba.r('A')::uuid, prueba.r('BCP')::uuid, 'BCP', 'PEN', false, false, public.server_hlc()), (prueba.r('A')::uuid, prueba.r('BBVA')::uuid, 'BBVA', 'PEN', false, false, public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('WISE')::uuid, 'Wise', 'USD', false, false, public.server_hlc()), (prueba.r('A')::uuid, prueba.r('VIEJA')::uuid, 'Vieja', 'PEN', true, false, public.server_hlc());
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, prueba.r('CAT')::uuid, 'Ingresos', true, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (prueba.r('A')::uuid, prueba.r('SUB')::uuid, 'Ventas', prueba.r('CAT')::uuid, public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, hlc) values (prueba.r('A')::uuid, prueba.r('LUZ')::uuid, 'Luz', 80, 'PEN', prueba.r('BCP')::uuid, public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, sale_total, sale_installment_count, group_zone_id, hlc) values
 (prueba.r('A')::uuid, prueba.r('VG')::uuid, 'De un grupo', 80, 'PEN', prueba.r('BCP')::uuid, 160, 2, prueba.r('CUSCO'), public.server_hlc());

-- ─── 1 · Quién puede ───────────────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.falla($$select prueba.guardar('V', prueba.alta())$$, 'yala_not_authorized', 'sin sesión');
select prueba.falla($$select public.web_sale_collected(prueba.r('V')::uuid)$$, 'permission denied', 'lo común no se llama desde fuera');
select prueba.como('A');

-- ─── 2 · Crear y editar (PAGO-12) ──────────────────────────────────────────────────────────────────────────────────────
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"sale_total":"0"}'))$$, 'yala_bad_request', 'sin precio');
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"sale_installment_count":1}'))$$, 'yala_bad_request', 'una sola cuota');
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"sale_installment_count":61}'))$$, 'yala_bad_request', 'más de 60');
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"name":" "}'))$$, 'yala_bad_request', 'sin nombre');
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"transaction_type":"expense"}'))$$, 'yala_bad_request', 'una venta es un ingreso');
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"sale_counts_as":"otro"}'))$$, 'yala_bad_request', 'cuenta como ingreso o devolución');
select prueba.falla($$select prueba.guardar('V', prueba.alta('{"group_zone_id":"SplitGroup-cusco"}'))$$, 'yala_bad_request', 'una columna fuera de la lista');
select prueba.falla($$select prueba.guardar('V', prueba.alta(jsonb_build_object('account_ref', prueba.r('WISE'))))$$, 'yala_bad_request', 'la moneda es la de la cuenta');
select prueba.falla($$select prueba.guardar('V', prueba.alta(jsonb_build_object('account_ref', prueba.r('VIEJA'))))$$, 'yala_bad_request', 'una cuenta archivada');
select prueba.falla($$select prueba.guardar('V', prueba.alta(jsonb_build_object('sale_person_zone_id', prueba.r('AJENO'))))$$, 'yala_not_allowed', 'alguien que no está en tus Personas');
select prueba.falla($$select prueba.guardar('V', prueba.alta(jsonb_build_object('sale_person_zone_id', prueba.r('CUSCO'))))$$, 'yala_not_allowed', 'un grupo no es una persona');
select prueba.ok(prueba.venta('V') is null, 'lo rechazado no deja nada');
select prueba.ok((prueba.guardar('V', prueba.alta()) ->> 'created')::boolean, 'crea');
select prueba.ok(prueba.venta('V') = 'iPhone 13 · 300.00 · 2026-12-20 · 1800.00/6 · SplitGroup-diego', 'la venta a Diego: ' || prueba.venta('V'));
select prueba.ok(not (prueba.guardar('V', '{"name":"iPhone 13 azul"}') ->> 'created')::boolean and prueba.venta('V') like 'iPhone 13 azul%', 'edita');
select prueba.falla($$select prueba.guardar('LUZ', '{"name":"Luz 2"}')$$, 'yala_not_allowed', 'un pago que no es venta');
select prueba.falla($$select prueba.guardar('VG', '{"name":"x"}')$$, 'yala_not_allowed', 'una de Grupos');

-- ─── 3 · Cobrar (PAGO-11) ──────────────────────────────────────────────────────────────────────────────────────────────
reset role;
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, source_type_raw, status_raw, source_scheduled_payment_ref, updated_at_domain, hlc)
select prueba.r('A')::uuid, prueba.r(k)::uuid, 'iPhone 13', 300, d::timestamptz, 'scheduledPayment', 'pending', prueba.r(p)::uuid, now(), public.server_hlc()
  from (values ('D1', '2026-12-20', 'V'), ('D2', '2027-01-20', 'V'), ('D3', '2027-01-20', 'LUZ')) t(k, d, p);
set role yala_web;
select prueba.falla($$select prueba.cobrar('T1', '300', prueba.toca('300', '2027-01-20'), 50)$$, 'yala_conflict', 'lo cobrado cambió mientras tanto');
select prueba.falla($$select prueba.cobrar('T1', '1800.01', prueba.toca('300', '2027-01-20'), 0)$$, 'yala_bad_request', 'más de lo que falta');
select prueba.falla($$select prueba.cobrar('T1', '-300', prueba.toca('300', '2027-01-20'), 0)$$, 'yala_bad_request', 'un cobro suma');
select prueba.falla($$select prueba.cobrar('T1', '300', prueba.toca('300', '2027-01-20'), 0, '[]', jsonb_build_object('account_ref', prueba.r('BBVA')))$$, 'yala_bad_request', 'otra cuenta');
select prueba.falla($$select prueba.cobrar('T1', '300', prueba.toca('300', '2027-01-20'), 0, '[]', jsonb_build_object('scheduled_payment_ref', prueba.r('LUZ')))$$, 'yala_bad_request', 'enlazado a otro pago');
select prueba.falla($$select prueba.cobrar('T1', '300', prueba.toca('300', '2027-01-20') || '{"name":"x"}', 0)$$, 'yala_bad_request', 'cobrar no cambia el nombre');
select prueba.falla($$select prueba.cobrar('T1', '300', prueba.toca('300', '2027-01-20'), 0, jsonb_build_array(prueba.pend('D3', null)))$$, 'yala_bad_request', 'el pendiente de otro pago');
select prueba.falla($$select prueba.cobrar('T1', '80', prueba.toca('80', '2027-01-20'), 0, '[]', '{}', 'LUZ')$$, 'yala_not_allowed', 'cobrar algo que no es una venta');
select prueba.ok(prueba.regs() is null and prueba.pends() = '1=300.00, 2=300.00, 3=300.00', 'lo rechazado no deja nada');
select prueba.cobrar('T1', '300', prueba.toca('300', '2027-01-20'), 0, jsonb_build_array(prueba.pend('D1', null)));
select prueba.cobrar('T2', '150', prueba.toca('150', '2027-01-20'), 300, jsonb_build_array(prueba.pend('D2', '150')));
select prueba.ok(prueba.regs() = '300.00 enlazado, 150.00 enlazado' and prueba.venta('V') like '% · 150.00 · 2027-01-20 · %', 'cobré una y una parte de la siguiente: ' || prueba.venta('V'));
select prueba.ok(prueba.pends() = '2=150.00, 3=300.00', 'el pendiente de la cobrada se va y el otro pide lo que falta: ' || prueba.pends());
select prueba.falla($$select prueba.cobrar('T2', '10', prueba.toca('140', '2027-01-20'), 450)$$, 'yala_bad_request', 'el mismo cobro dos veces');
select prueba.falla($$select prueba.cobrar('T3', '10', prueba.toca('140', '2027-01-20'), 450, jsonb_build_array(prueba.pend('D1', null)))$$, 'yala_conflict', 'un pendiente que ya no está');

-- ─── 4 · Editar con algo cobrado ───────────────────────────────────────────────────────────────────────────────────────
select prueba.falla($$select prueba.guardar('V', '{"sale_total":"400"}', 450)$$, 'yala_bad_request', 'un precio por debajo de lo cobrado');
select prueba.falla($$select prueba.guardar('V', jsonb_build_object('account_ref', prueba.r('WISE'), 'currency_code', 'USD'), 450)$$, 'yala_bad_request', 'otra moneda con algo cobrado');
select prueba.falla($$select prueba.guardar('V', '{"name":"x"}', 300)$$, 'yala_conflict', 'lo cobrado que leyó ya no es');
select prueba.guardar('V', jsonb_build_object('account_ref', prueba.r('BBVA'), 'sale_total', '2400', 'amount', '250'), 450, jsonb_build_array(prueba.pend('D2', '250')));
select prueba.ok(prueba.venta('V') = 'iPhone 13 azul · 250.00 · 2027-01-20 · 2400.00/6 · SplitGroup-diego' and prueba.pends() = '2=250.00, 3=300.00', 'otra cuenta de la misma moneda y otro precio');
reset role;
update public.split_groups set is_archived = true, deleted = true where group_id = prueba.r('DIEGO');
set role yala_web;
select prueba.guardar('V', jsonb_build_object('name', 'iPhone 13', 'sale_person_zone_id', prueba.r('DIEGO')), 450);
select prueba.ok(prueba.venta('V') like 'iPhone 13 · % · SplitGroup-diego', 'quien ya estaba se queda');

-- ─── 5 · Lo de otra persona y borrar ───────────────────────────────────────────────────────────────────────────────────
select prueba.como('B');
select prueba.falla($$select public.web_delete_sale(prueba.r('V')::uuid, true, prueba.h())$$, 'yala_not_found', 'la venta de otra persona');
select prueba.como('A');
select prueba.falla($$select public.web_delete_sale(prueba.r('LUZ')::uuid, true, prueba.h())$$, 'yala_not_allowed', 'borrar por aquí un pago normal');
select prueba.falla($$select public.web_delete_sale(prueba.r('V')::uuid, null, prueba.h())$$, 'yala_bad_request', 'hay que decir qué pasa con lo cobrado');
select prueba.ok((public.web_delete_sale(prueba.r('V')::uuid, false, prueba.h()) ->> 'collected')::int = 2, 'dice cuántos cobros');
select prueba.ok(prueba.regs() = '300.00 suelto, 150.00 suelto' and prueba.venta('V') like '%borrada' and prueba.pends() = '3=300.00', 'lo cobrado se queda, sin enlace, y su pendiente se va');
select prueba.falla($$select public.web_delete_sale(prueba.r('V')::uuid, false, prueba.h())$$, 'yala_not_found', 'dos veces');
reset role;
update prueba.v set v = 'eeeeeeee-0000-4000-8000-000000000009' where k = 'V';
set role yala_web;
select prueba.guardar('V', prueba.alta('{"sale_person_zone_id":null}'));
select prueba.cobrar('T3', '1800', '{"amount":"300","next_due_date":"2027-05-20T05:00:00.000Z","is_active":false}', 0);
select prueba.falla($$select prueba.cobrar('D1', '0.01', prueba.toca('300', '2027-05-20'), 1800)$$, 'yala_bad_request', 'ya está cobrada entera');
select public.web_delete_sale(prueba.r('V')::uuid, true, prueba.h());
select prueba.ok(prueba.regs() = '300.00 suelto, 150.00 suelto' and prueba.venta('V') like '%borrada', 'con sus cobros: se van los dos');
reset role;
\echo casos web9_14: verdes
