-- Casos de web9_23 (YAL-872). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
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
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('BCP', 'cccccccc-0000-4000-8000-000000000001'),
  ('P', 'eeeeeeee-0000-4000-8000-000000000001'), ('LARGO', 'eeeeeeee-0000-4000-8000-000000000002'), ('VENTA', 'eeeeeeee-0000-4000-8000-000000000003'), ('LUZ', 'eeeeeeee-0000-4000-8000-000000000004'),
  ('D1', '77777777-0000-4000-8000-000000000001'), ('D2', '77777777-0000-4000-8000-000000000002'), ('D3', '77777777-0000-4000-8000-000000000003'), ('D4', '77777777-0000-4000-8000-000000000004');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B');

create function prueba.dia(p text) returns timestamptz language sql immutable as $$ select (p || 'T05:00:00Z')::timestamptz $$;
-- Lo que empaqueta el Worker: cada columna en su unidad; las del reparto, juntas.
create function prueba.unidades(p_plano jsonb) returns jsonb language sql as $$
  select coalesce(jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) filter (where e.key <> 'amount' and e.key not like 'split_%'), '{}'::jsonb)
    || case when p_plano ? 'amount' then jsonb_build_object('split', jsonb_build_object('amount', null, 'split_type', null, 'split_total_amount', null, 'split_participant_ids_raw', null, 'split_values_raw', null)
         || (select jsonb_object_agg(x.key, x.value) from jsonb_each(p_plano) x where x.key = 'amount' or x.key like 'split_%')) else '{}'::jsonb end from jsonb_each(p_plano) e $$;
create function prueba.guardar(p_id text, p_plano jsonb) returns jsonb language sql as $$ select public.web_save_payment(prueba.r(p_id)::uuid, prueba.unidades(p_plano), prueba.h()) $$;
create function prueba.comun(p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('name', 'Internet', 'amount', '45.0000', 'currency_code', 'PEN', 'transaction_type', 'expense', 'account_ref', prueba.r('BCP'), 'is_recurring', true, 'recurrence_type', 'monthly',
    'recurrence_interval', 1, 'next_due_date', '2027-01-05T05:00:00.000Z', 'day_of_month', 5, 'is_active', true, 'is_variable_amount', false, 'payment_category', 'recurring',
    'notify_on_due_date', true, 'notify_days_before', 3, 'skipped_dates_raw', '[]'::jsonb, 'created_at', '2027-01-02T17:00:00.000Z') || p_mas $$;
create function prueba.compartido(p_mas jsonb default '{}') returns jsonb language sql as $$
  select prueba.comun('{"amount":"40.0000","account_ref":null,"group_zone_id":"SplitGroup-depa","split_type":"equal","split_total_amount":"120.0000","split_participant_ids_raw":"7F53DFFC-0FD2-356C-DE7B-F878DBBF7371,F106C721-F05E-BADC-18DB-14695563CF76,F6A96B9E-6FCE-8608-5D80-DCAB4C794290","split_values_raw":null}'::jsonb || p_mas) $$;
create function prueba.nota(p_id text, p_vence text, p_set jsonb, p_drafts text[] default '{}') returns jsonb language sql as $$
  select public.web_note_shared_payment(jsonb_build_object('id', prueba.r(p_id), 'expect', jsonb_build_object('last_paid_date', null, 'next_due_date', p_vence || 'T05:00:00.000Z', 'is_active', true, 'skipped_dates_raw', '[]'::jsonb), 'set', p_set),
    (select coalesce(array_agg(prueba.r(d)::uuid), '{}') from unnest(p_drafts) d), prueba.h()) $$;
create function prueba.pago(p_k text) returns text language sql security definer as $$
  select left(name, 20) || ' · ' || amount::numeric(10,2) || coalesce('/' || split_total_amount::numeric(10,2), '') || ' · ' || to_char(next_due_date at time zone 'utc', 'YYYY-MM-DD') || case when group_zone_id is null then '' else ' · ' || group_zone_id end
    from public.scheduled_payments where user_id = prueba.r('A')::uuid and sync_id = prueba.r(p_k)::uuid and not deleted $$;
create function prueba.pends() returns text language sql security definer as $$
  select string_agg(right(sync_id::text, 1), ', ' order by sync_id) from public.inbox_drafts where user_id = prueba.r('A')::uuid and not deleted $$;
grant execute on all functions in schema prueba to yala_web;

insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values (prueba.r('A')::uuid, prueba.r('BCP')::uuid, 'BCP', 'PEN', false, false, public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, next_due_date, hlc) values (prueba.r('A')::uuid, prueba.r('LUZ')::uuid, 'Luz', 80, 'PEN', prueba.r('BCP')::uuid, prueba.dia('2027-01-10'), public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, account_ref, next_due_date, sale_total, sale_installment_count, sale_person_zone_id, hlc) values
 (prueba.r('A')::uuid, prueba.r('VENTA')::uuid, 'Una venta', 80, 'PEN', prueba.r('BCP')::uuid, prueba.dia('2027-01-10'), 160, 2, 'SplitPerson-luis', public.server_hlc());
insert into public.split_groups (group_id, name, owner_user_id, hlc) values ('SplitGroup-depa', 'Depa', prueba.r('A')::uuid, public.server_hlc()), ('SplitGroup-ajeno', 'Ajeno', prueba.r('B')::uuid, public.server_hlc());
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, hlc) values
 ('SplitGroup-depa', prueba.r('A'), prueba.r('A')::uuid, 'Ana', 'admin', 'active', now(), public.server_hlc()), ('SplitGroup-ajeno', prueba.r('B'), prueba.r('B')::uuid, 'Beto', 'admin', 'active', now(), public.server_hlc());

-- ─── 1 · Quién puede ───────────────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.falla($$select prueba.guardar('P', prueba.comun())$$, 'yala_not_authorized', 'sin sesión');
select prueba.como('A');

-- ─── 2 · Guardar (PAGO-24 y 30) ────────────────────────────────────────────────────────────────────────────────────────
select prueba.falla($$select prueba.guardar('P', prueba.comun('{"name":" "}'))$$, 'yala_bad_request', 'sin nombre');
select prueba.falla($$select prueba.guardar('P', prueba.comun(jsonb_build_object('name', repeat('a', 2001))))$$, 'yala_bad_request', 'un nombre sin fin');
select prueba.falla($$select prueba.guardar('P', prueba.comun('{"account_ref":null}'))$$, 'yala_bad_request', 'uno propio pide cuenta');
select prueba.falla($$select prueba.guardar('P', prueba.comun('{"split_total_amount":"120"}'))$$, 'yala_bad_request', 'un total sin grupo');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"group_zone_id":"SplitGroup-ajeno"}'))$$, 'yala_not_allowed', 'un grupo ajeno');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"amount":"121"}'))$$, 'yala_bad_request', 'tu parte pasa del total');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"transaction_type":"income"}'))$$, 'yala_bad_request', 'uno compartido es un gasto');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"split_type":"otro"}'))$$, 'yala_bad_request', 'un reparto que no existe');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"split_participant_ids_raw":"Luis"}'))$$, 'yala_bad_request', 'entre nadie');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"split_type":"percentage"}'))$$, 'yala_bad_request', 'porcentajes sin valores');
select prueba.falla($$select prueba.guardar('P', prueba.compartido('{"sale_person_zone_id":"x"}'))$$, 'yala_not_allowed', 'una venta no se toca');
select prueba.falla($$select prueba.guardar('VENTA', '{"name":"x"}')$$, 'yala_not_allowed', 'una venta guardada tampoco');
select prueba.ok(prueba.pago('P') is null, 'lo rechazado no deja nada');
select prueba.ok((prueba.guardar('P', prueba.compartido()) ->> 'created')::boolean, 'crea uno compartido, sin cuenta');
select prueba.ok(prueba.pago('P') = 'Internet · 40.00/120.00 · 2027-01-05 · SplitGroup-depa', 'tu parte y el total: ' || prueba.pago('P'));
select prueba.ok(not (prueba.guardar('P', '{"name":"Fibra"}') ->> 'created')::boolean and prueba.pago('P') like 'Fibra · 40.00/120.00%', 'cambiar solo el nombre deja el reparto');
select prueba.ok((prueba.guardar('LARGO', prueba.comun(jsonb_build_object('name', repeat('b', 300)))) ->> 'created')::boolean, 'un nombre largo, como en la app');
select prueba.ok((prueba.guardar('LUZ', '{"group_zone_id":"SplitGroup-depa","amount":"20","split_type":"exact","split_total_amount":"80","split_participant_ids_raw":"7F53DFFC-0FD2-356C-DE7B-F878DBBF7371","split_values_raw":"7F53DFFC-0FD2-356C-DE7B-F878DBBF7371:80","transaction_type":"expense"}') ->> 'op') = 'upsert', 'uno propio pasa a compartirse');
select prueba.ok((prueba.guardar('LUZ', '{"group_zone_id":null,"amount":"80"}') ->> 'op') = 'upsert' and prueba.pago('LUZ') = 'Luz · 80.00 · 2027-01-10', 'y vuelve a ser solo tuyo: ' || prueba.pago('LUZ'));

-- ─── 3 · El gasto ya está en el grupo ──────────────────────────────────────────────────────────────────────────────────
reset role;
insert into public.inbox_drafts (user_id, sync_id, status_raw, source_type_raw, source_scheduled_payment_ref, date, hlc) values
 (prueba.r('A')::uuid, prueba.r('D1')::uuid, 'pending', 'groupScheduledExpense', prueba.r('P')::uuid, prueba.dia('2027-01-05'), public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('D2')::uuid, 'pending', 'scheduledPayment', prueba.r('LUZ')::uuid, prueba.dia('2027-01-05'), public.server_hlc()),
 (prueba.r('A')::uuid, prueba.r('D3')::uuid, 'pending', 'groupScheduledExpense', prueba.r('P')::uuid, prueba.dia('2027-02-05'), public.server_hlc());
set role yala_web;
select prueba.falla($$select prueba.nota('LUZ', '2027-01-10', '{}')$$, 'yala_not_allowed', 'uno que no se comparte');
select prueba.falla($$select prueba.nota('D4', '2027-01-10', '{}')$$, 'yala_not_found', 'uno que no está');
select prueba.falla($$select prueba.nota('P', '2026-12-05', '{}')$$, 'yala_conflict', 'el iPhone ya lo movió');
select prueba.falla($$select prueba.nota('P', '2027-01-05', '{"amount":"1"}')$$, 'yala_bad_request', 'solo la fecha');
select prueba.falla($$select prueba.nota('P', '2027-01-05', '{"next_due_date":"2027-02-05T05:00:00.000Z"}', '{D2}')$$, 'yala_bad_request', 'un pendiente de otro pago');
select prueba.ok(prueba.nota('P', '2027-01-05', '{}') is not null and prueba.pago('P') like '%2027-01-05%' and prueba.pends() = '1, 2, 3', 'comprobar no cambia nada');
select prueba.ok(prueba.nota('P', '2027-01-05', '{"next_due_date":"2027-02-05T05:00:00.000Z","last_paid_date":"2027-01-05T05:00:00.000Z"}', '{D1,D4}') is not null, 'mueve la fecha');
select prueba.ok(prueba.pago('P') like '%2027-02-05%' and prueba.pends() = '2, 3', 'y quita solo el pendiente de ese día: ' || prueba.pends());

-- ─── 4 · Otra persona y eliminar ───────────────────────────────────────────────────────────────────────────────────────
select prueba.como('B');
select prueba.falla($$select public.web_delete_shared_payment(prueba.r('P')::uuid, prueba.h())$$, 'yala_not_found', 'el de otra persona no existe');
select prueba.como('A');
select prueba.falla($$select public.web_delete_shared_payment(prueba.r('LUZ')::uuid, prueba.h())$$, 'yala_not_allowed', 'uno propio va por su función');
select prueba.falla($$select public.web_delete_shared_payment(prueba.r('VENTA')::uuid, prueba.h())$$, 'yala_not_allowed', 'una venta');
select prueba.ok(public.web_delete_shared_payment(prueba.r('P')::uuid, prueba.h()) ->> 'op' is not null and prueba.pago('P') is null and prueba.pends() = '2', 'se elimina con su pendiente');

-- ─── 5 · La foto ───────────────────────────────────────────────────────────────────────────────────────────────────────
insert into storage.objects (bucket_id, name) values ('scheduled-payment-logos', prueba.r('A') || '/16e6a7fc-fb81-4ff2-bd80-69988919a04c.jpg');
select prueba.falla($$insert into storage.objects (bucket_id, name) values ('scheduled-payment-logos', prueba.r('B') || '/16e6a7fc-fb81-4ff2-bd80-69988919a04c.jpg')$$, 'row-level security', 'en la carpeta de otra persona');
select prueba.falla($$insert into storage.objects (bucket_id, name) values ('otro', prueba.r('A') || '/16e6a7fc-fb81-4ff2-bd80-69988919a04c.jpg')$$, 'row-level security', 'en otro bucket');
select prueba.falla($$insert into storage.objects (bucket_id, name) values ('scheduled-payment-logos', prueba.r('A') || '/x.html')$$, 'row-level security', 'algo que no es su foto');
select prueba.falla($$update storage.objects set name = 'x'$$, 'permission denied', 'no se reemplaza');
reset role;
select 'casos web9_23: verdes';
