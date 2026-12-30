-- Casos de web9_15 (YAL-856). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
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
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'),
  ('BCP', 'cccccccc-0000-4000-8000-000000000001'), ('WISE', 'cccccccc-0000-4000-8000-000000000002'), ('VIEJA', 'cccccccc-0000-4000-8000-000000000003'),
  ('CAT', 'cccccccc-0000-4000-8000-000000000004'), ('SUB', 'cccccccc-0000-4000-8000-000000000005'),
  ('P', 'eeeeeeee-0000-4000-8000-000000000001'), ('LUZ', 'eeeeeeee-0000-4000-8000-000000000002'), ('PG', 'eeeeeeee-0000-4000-8000-000000000003'), ('VENTA', 'eeeeeeee-0000-4000-8000-000000000004'),
  ('T1', 'dddddddd-0000-4000-8000-000000000001'), ('T2', 'dddddddd-0000-4000-8000-000000000002'),
  ('D1', '77777777-0000-4000-8000-000000000001'), ('D2', '77777777-0000-4000-8000-000000000002'), ('D3', '77777777-0000-4000-8000-000000000003');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B');

-- Lo que empaqueta el Worker. `p_plano`: {columna: valor}; las del importe viajan juntas.
create function prueba.unidades(p_plano jsonb) returns jsonb language sql as $$
  select coalesce(jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) filter (where e.key <> 'amount'), '{}'::jsonb)
    || case when p_plano ? 'amount' then jsonb_build_object('split', jsonb_build_object('amount', p_plano -> 'amount', 'split_type', null, 'split_total_amount', null,
         'split_participant_ids_raw', null, 'split_values_raw', null)) else '{}'::jsonb end from jsonb_each(p_plano) e $$;
create function prueba.dia(p text) returns timestamptz language sql immutable as $$ select (p || 'T05:00:00Z')::timestamptz $$;
create function prueba.guardar(p_id text, p_plano jsonb, p_visto text default null, p_tx text default null, p_tx_plano jsonb default null) returns jsonb language sql as $$
  select public.web_save_loan(prueba.r(p_id)::uuid, prueba.unidades(p_plano), prueba.dia(p_visto), prueba.r(p_tx)::uuid, p_tx_plano, prueba.h()) $$;
create function prueba.alta(p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('name', 'Laptop', 'amount', '500.0000', 'currency_code', 'PEN', 'transaction_type', 'expense', 'account_ref', prueba.r('BCP'),
    'subcategory_ref', prueba.r('SUB'), 'is_recurring', true, 'recurrence_type', 'monthly', 'recurrence_interval', 1, 'next_due_date', '2027-01-10T05:00:00.000Z',
    'end_date', '2027-10-10T05:00:00.000Z', 'day_of_month', 10, 'is_active', true, 'is_variable_amount', false, 'payment_category', 'recurring', 'notify_on_due_date', false,
    'notify_days_before', 3, 'skipped_dates_raw', '[]'::jsonb, 'created_at', '2027-01-05T17:00:00.000Z', 'loan_principal', '5000.0000', 'loan_annual_rate', '0.35000000',
    'loan_installment_count', 12, 'loan_first_due_date', '2026-11-10T05:00:00.000Z') || p_mas $$;
create function prueba.tx(p_amount text, p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('money', jsonb_build_object('amount', p_amount, 'amount_in_preferred_currency', p_amount, 'exchange_rate', '1', 'preferred_currency_code', 'PEN', 'is_exchange_rate_provisional', false))
    || prueba.unidades(jsonb_build_object('currency_code', 'PEN', 'date', '2027-01-15T17:00:00.000Z', 'local_day', '2027-01-15', 'note', 'Laptop', 'account_ref', prueba.r('BCP'),
       'created_at', '2027-01-15T17:00:00.000Z') || p_mas) $$;
create function prueba.final(p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('category_ref', prueba.r('CAT'), 'subcategory_ref', prueba.r('SUB'), 'scheduled_payment_ref', prueba.r('P')) || p_mas $$;
create function prueba.terminar(p_amount text default '-4267.30', p_visto text default '2027-01-10', p_plano jsonb default '{}', p_mas jsonb default '{}', p_drafts jsonb default '[]', p_id text default 'P') returns jsonb language sql as $$
  select public.web_finish_loan(prueba.r(p_id)::uuid, prueba.dia(p_visto), prueba.r('T2')::uuid, prueba.tx(p_amount, prueba.final(p_mas)),
    prueba.unidades('{"next_due_date":"2027-11-10T05:00:00.000Z","is_active":false,"last_paid_date":"2027-01-15T05:00:00.000Z"}'::jsonb || p_plano), p_drafts, prueba.h()) $$;
-- Lo escrito, para comprobarlo desde el rol de la web.
create function prueba.prestamo(p_k text) returns text language sql security definer as $$
  select name || ' · ' || amount::numeric(10,2) || ' · ' || to_char(next_due_date at time zone 'utc', 'YYYY-MM-DD') || ' · ' || loan_principal::numeric(10,2) || '/' || loan_installment_count || ' · ' || coalesce(loan_annual_rate::numeric(6,4)::text, 'sin') || case when is_active then '' else ' · apagado' end
    from public.scheduled_payments where user_id = prueba.r('A')::uuid and sync_id = prueba.r(p_k)::uuid $$;
create function prueba.regs() returns text language sql security definer as $$
  select string_agg(amount::numeric(10,2) || case when scheduled_payment_ref is null then ' suelto' else ' enlazado' end, ', ' order by sync_id) from public.tx_items where user_id = prueba.r('A')::uuid and not deleted $$;
create function prueba.pends() returns text language sql security definer as $$
  select string_agg(right(sync_id::text, 1), ', ' order by sync_id) from public.inbox_drafts where user_id = prueba.r('A')::uuid and not deleted and status_raw = 'pending' $$;
grant execute on all functions in schema prueba to yala_web;

insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values
 (prueba.r('A')::uuid, prueba.r('BCP')::uuid, 'BCP', 'PEN', false, false, public.server_hlc()), (prueba.r('A')::uuid, prueba.r('WISE')::uuid, 'Wise', 'USD', false, false, public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('VIEJA')::uuid, 'Vieja', 'PEN', true, false, public.server_hlc());
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, prueba.r('CAT')::uuid, 'Finanzas', false, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (prueba.r('A')::uuid, prueba.r('SUB')::uuid, 'Préstamos', prueba.r('CAT')::uuid, public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, next_due_date, hlc) values (prueba.r('A')::uuid, prueba.r('LUZ')::uuid, 'Luz', 80, 'PEN', prueba.r('BCP')::uuid, prueba.dia('2027-01-10'), public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, next_due_date, loan_principal, loan_installment_count, group_zone_id, hlc) values
 (prueba.r('A')::uuid, prueba.r('PG')::uuid, 'De un grupo', 80, 'PEN', prueba.r('BCP')::uuid, prueba.dia('2027-01-10'), 160, 2, 'SplitGroup-cusco', public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, next_due_date, sale_total, sale_installment_count, hlc) values
 (prueba.r('A')::uuid, prueba.r('VENTA')::uuid, 'Una venta', 80, 'PEN', prueba.r('BCP')::uuid, prueba.dia('2027-01-10'), 160, 2, public.server_hlc());

-- ─── 1 · Quién puede ───────────────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.falla($$select prueba.guardar('P', prueba.alta())$$, 'yala_not_authorized', 'sin sesión');
select prueba.falla($$select public.web_loan_row(prueba.r('P')::uuid, null)$$, 'permission denied', 'lo común no se llama desde fuera');
select prueba.como('A');

-- ─── 2 · Crear y editar (PAGO-13) ──────────────────────────────────────────────────────────────────────────────────────
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"loan_principal":"0"}'))$$, 'yala_bad_request', 'sin monto');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"loan_installment_count":0}'))$$, 'yala_bad_request', 'sin cuotas');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"loan_installment_count":361}'))$$, 'yala_bad_request', 'más de 360');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"loan_annual_rate":"10.1"}'))$$, 'yala_bad_request', 'una TEA imposible');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"loan_annual_rate":"-0.1"}'))$$, 'yala_bad_request', 'una TEA negativa');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"loan_first_due_date":null}'))$$, 'yala_bad_request', 'sin primera cuota');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"end_date":null}'))$$, 'yala_bad_request', 'sin última cuota');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"name":" "}'))$$, 'yala_bad_request', 'sin nombre');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"transaction_type":"income"}'))$$, 'yala_bad_request', 'un préstamo es un gasto');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"recurrence_type":"weekly"}'))$$, 'yala_bad_request', 'cada mes');
select prueba.falla($$select prueba.guardar('P', prueba.alta('{"sale_total":"10"}'))$$, 'yala_bad_request', 'una columna fuera de la lista');
select prueba.falla($$select prueba.guardar('P', prueba.alta(jsonb_build_object('account_ref', prueba.r('WISE'))))$$, 'yala_bad_request', 'la moneda es la de la cuenta');
select prueba.falla($$select prueba.guardar('P', prueba.alta(jsonb_build_object('account_ref', prueba.r('VIEJA'))))$$, 'yala_bad_request', 'una cuenta archivada');
select prueba.falla($$select prueba.guardar('P', prueba.alta(), '2027-01-10')$$, 'yala_not_found', 'editar uno que no está');
select prueba.falla($$select prueba.guardar('P', prueba.alta(), null, 'T1', prueba.tx('4999'))$$, 'yala_bad_request', 'un desembolso que no es lo prestado');
select prueba.falla($$select prueba.guardar('P', prueba.alta(), null, 'T1', prueba.tx('5000', jsonb_build_object('scheduled_payment_ref', prueba.r('LUZ'))))$$, 'yala_bad_request', 'el desembolso no se enlaza');
select prueba.falla($$select prueba.guardar('P', prueba.alta(), null, null, prueba.tx('5000'))$$, 'yala_bad_request', 'un desembolso sin su id');
select prueba.ok(prueba.prestamo('P') is null and prueba.regs() is null, 'lo rechazado no deja nada');
select prueba.ok((prueba.guardar('P', prueba.alta(), null, 'T1', prueba.tx('5000')) ->> 'created')::boolean, 'crea');
select prueba.ok(prueba.prestamo('P') = 'Laptop · 500.00 · 2027-01-10 · 5000.00/12 · 0.3500' and prueba.regs() = '5000.00 suelto', 'con su desembolso: ' || prueba.prestamo('P'));
select prueba.falla($$select prueba.guardar('P', '{"name":"x"}', '2026-12-10')$$, 'yala_conflict', 'la próxima fecha que leyó ya no es');
select prueba.falla($$select prueba.guardar('P', '{"name":"x"}', null)$$, 'yala_conflict', 'crear encima de uno que ya está');
select prueba.falla($$select prueba.guardar('P', '{"name":"x"}', '2027-01-10', 'T2', prueba.tx('5000'))$$, 'yala_bad_request', 'el desembolso, solo al crear');
select prueba.ok(not (prueba.guardar('P', '{"name":"Laptop nueva","loan_annual_rate":null}', '2027-01-10') ->> 'created')::boolean and prueba.prestamo('P') = 'Laptop nueva · 500.00 · 2027-01-10 · 5000.00/12 · sin', 'edita');
select prueba.falla($$select prueba.guardar('LUZ', '{"name":"x"}', '2027-01-10')$$, 'yala_not_allowed', 'un pago que no es préstamo');
select prueba.falla($$select prueba.guardar('PG', '{"name":"x"}', '2027-01-10')$$, 'yala_not_allowed', 'uno de Grupos');
select prueba.falla($$select prueba.guardar('VENTA', '{"name":"x"}', '2027-01-10')$$, 'yala_not_allowed', 'una venta');
reset role;
update public.accounts set is_archived = true where sync_id = prueba.r('BCP')::uuid;
set role yala_web;
select prueba.guardar('P', '{"name":"Laptop"}', '2027-01-10');
select prueba.ok(prueba.prestamo('P') like 'Laptop · %', 'la cuenta que ya tenía se queda aunque esté archivada');
reset role;
update public.accounts set is_archived = false where sync_id = prueba.r('BCP')::uuid;

-- ─── 3 · Terminar (PAGO-14) ────────────────────────────────────────────────────────────────────────────────────────────
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, source_type_raw, status_raw, source_scheduled_payment_ref, updated_at_domain, hlc)
select prueba.r('A')::uuid, prueba.r(k)::uuid, 'x', -500, d::timestamptz, 'scheduledPayment', 'pending', prueba.r(p)::uuid, now(), public.server_hlc()
  from (values ('D1', '2026-12-10', 'P'), ('D2', '2027-01-10', 'P'), ('D3', '2027-01-10', 'LUZ')) t(k, d, p);
set role yala_web;
select prueba.falla($$select prueba.terminar('-4267.30', '2026-12-10')$$, 'yala_conflict', 'se pagó una cuota mientras tanto');
select prueba.falla($$select prueba.terminar('4267.30')$$, 'yala_bad_request', 'el pago final resta');
select prueba.falla($$select prueba.terminar('-5000.01')$$, 'yala_bad_request', 'más de lo prestado');
select prueba.falla($$select prueba.terminar(p_mas => jsonb_build_object('scheduled_payment_ref', prueba.r('LUZ')))$$, 'yala_bad_request', 'enlazado a otro pago');
select prueba.falla($$select prueba.terminar(p_mas => jsonb_build_object('subcategory_ref', null))$$, 'yala_bad_request', 'otra categoría');
select prueba.falla($$select prueba.terminar(p_plano => '{"is_active":true}')$$, 'yala_bad_request', 'terminado es apagado');
select prueba.falla($$select prueba.terminar(p_plano => '{"next_due_date":"2027-10-10T05:00:00.000Z"}')$$, 'yala_bad_request', 'con la fecha detrás de la última cuota');
select prueba.falla($$select prueba.terminar(p_plano => '{"last_paid_date":null}')$$, 'yala_bad_request', 'con su fecha de pago');
select prueba.falla($$select prueba.terminar(p_plano => '{"name":"x"}')$$, 'yala_bad_request', 'terminar no cambia el nombre');
select prueba.falla($$select prueba.terminar(p_drafts => jsonb_build_array(prueba.r('D3')))$$, 'yala_bad_request', 'el pendiente de otro pago');
select prueba.falla($$select prueba.terminar(p_drafts => '["no-es-un-id"]')$$, 'yala_bad_request', 'un id que no vale');
select prueba.falla($$select prueba.terminar(p_id => 'LUZ')$$, 'yala_not_allowed', 'terminar algo que no es un préstamo');
select prueba.ok(prueba.regs() = '5000.00 suelto' and prueba.pends() = '1, 2, 3' and prueba.prestamo('P') not like '%apagado', 'lo rechazado no deja nada');
select prueba.como('B');
select prueba.falla($$select prueba.terminar()$$, 'yala_not_found', 'el de otra persona');
select prueba.como('A');
select prueba.terminar(p_drafts => jsonb_build_array(prueba.r('D2')));
select prueba.ok(prueba.prestamo('P') = 'Laptop · 500.00 · 2027-11-10 · 5000.00/12 · sin · apagado' and prueba.regs() = '5000.00 suelto, -4267.30 enlazado', 'terminado con su pago final: ' || prueba.prestamo('P'));
select prueba.ok(prueba.pends() = '1, 3', 'el pendiente de la cuota atrasada se queda: ' || prueba.pends());
select prueba.falla($$select prueba.terminar()$$, 'yala_conflict', 'dos veces');

-- ─── 4 · Eliminar: lo hace web6_01 ─────────────────────────────────────────────────────────────────────────────────────
select public.web_delete_scheduled_payment(prueba.r('P')::uuid, prueba.h());
select prueba.falla($$select prueba.guardar('P', '{"name":"x"}', '2027-11-10')$$, 'yala_', 'ya no está');
select prueba.ok(prueba.regs() like '5000.00 suelto, -4267.30%', 'sus registros se quedan: ' || prueba.regs());
reset role;
\echo casos web9_15: verdes
