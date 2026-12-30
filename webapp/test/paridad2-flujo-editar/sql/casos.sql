-- Casos de web9_19 (YAL-863). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web` con
-- los claims de la web; lo escrito se comprueba por funciones de `postgres`. Cada fallo sale como «FALLO …».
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
  ('CAT', 'cccccccc-0000-4000-8000-000000000001'), ('SUPER', 'cccccccc-0000-4000-8000-000000000002'), ('CINE', 'cccccccc-0000-4000-8000-000000000003'), ('PAGO', 'eeeeeeee-0000-4000-8000-000000000001'),
  ('P1', '10000000-0000-4000-8000-000000000001'), ('P2', '10000000-0000-4000-8000-000000000002'), ('PB', '10000000-0000-4000-8000-000000000003'),
  ('L1', '20000000-0000-4000-8000-000000000001'), ('L2', '20000000-0000-4000-8000-000000000002'), ('L3', '20000000-0000-4000-8000-000000000003'), ('L4', '20000000-0000-4000-8000-000000000004'), ('LB', '20000000-0000-4000-8000-000000000009'),
  ('O1', '30000000-0000-4000-8000-000000000001'), ('O2', '30000000-0000-4000-8000-000000000002');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B');
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, prueba.r('CAT')::uuid, 'Comida', false, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (prueba.r('A')::uuid, prueba.r('SUPER')::uuid, 'Supermercado', prueba.r('CAT')::uuid, public.server_hlc()), (prueba.r('A')::uuid, prueba.r('CINE')::uuid, 'Cine', prueba.r('CAT')::uuid, public.server_hlc());
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, hlc) values (prueba.r('A')::uuid, prueba.r('PAGO')::uuid, 'Netflix', 45, 'PEN', public.server_hlc());

create function prueba.unidades(p jsonb) returns jsonb language sql as $$ select jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) from jsonb_each(p) e $$;
create function prueba.plan(p_mas jsonb default '{}') returns jsonb language sql as $$
  select prueba.unidades('{"name":"","starting_balance":"1200.0000","default_months_ahead":6,"default_months_back":3,"show_other_expenses":true,"show_accumulated_balance":true,"created_at":"2026-12-18T17:00:00.000Z","updated_at_domain":"2026-12-18T17:00:00.000Z"}'::jsonb || p_mas) $$;
create function prueba.linea(p_id text, p_mas jsonb default '{}', p_plan text default 'P1') returns jsonb language sql as $$
  select jsonb_build_object('id', prueba.r(p_id), 'fields', prueba.unidades(jsonb_build_object('name', 'Supermercado', 'is_income', false, 'sort_order', 1, 'is_enabled', true, 'estimation_method', 'manual', 'manual_amount', '600.0000',
    'custom_months_raw', null, 'amount_changes_raw', null, 'scheduled_payment_ids_raw', null, 'limit_extra_amount', null, 'limit_currency_code', null, 'limit_foreign_amount', null, 'category_ref', prueba.r('CAT'), 'subcategory_ref', prueba.r('SUPER'),
    'scheduled_payment_ref', null, 'plan_ref', prueba.r(p_plan)) || p_mas)) $$;
create function prueba.cambio(p_id text, p jsonb) returns jsonb language sql as $$ select jsonb_build_object('id', prueba.r(p_id), 'fields', case when p is null then null else prueba.unidades(p) end) $$;
create function prueba.mes(p_id text, p_linea text, p_mas jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('id', prueba.r(p_id), 'fields', prueba.unidades(jsonb_build_object('month_key', '2027-02', 'amount', '400.0000', 'note', '', 'line_ref', prueba.r(p_linea)) || p_mas)) $$;
create function prueba.escribir(p_plan text, p_campos jsonb, p_lineas jsonb default null, p_meses jsonb default null) returns jsonb language sql as $$
  select public.web_write_cashflow(prueba.r(p_plan)::uuid, p_campos, p_lineas, p_meses, prueba.h()) $$;
create function prueba.lineas() returns text language sql security definer as $$
  select string_agg(l.name || ' ' || l.estimation_method || ' ' || coalesce(l.manual_amount::numeric(10,2)::text, '-') || coalesce(' ' || l.amount_changes_raw, '')
    || coalesce((select ' [' || string_agg(o.month_key || '=' || o.amount::numeric(10,2), ',' order by o.month_key) || ']' from public.cashflow_overrides o where o.line_ref = l.sync_id and not o.deleted), ''), ' · ' order by l.sync_id)
    from public.cashflow_lines l where l.user_id = prueba.r('A')::uuid and not l.deleted $$;
create function prueba.planes() returns text language sql security definer as $$
  select string_agg(default_months_ahead || '/' || default_months_back, ', ') from public.cashflow_plans where user_id = prueba.r('A')::uuid and not deleted $$;
create function prueba.pref() returns text language sql security definer as $$ select value from public.user_preferences where user_id = prueba.r('A')::uuid and key = 'cashFlowFutureExcludedFixed' $$;
create function prueba.sueltos() returns bigint language sql security definer as $$ select count(*) from public.cashflow_overrides where user_id = prueba.r('A')::uuid and not deleted $$;
grant execute on all functions in schema prueba to yala_web;

-- ─── 1 · Quién puede ───────────────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.falla($$select prueba.escribir('P1', prueba.plan())$$, 'yala_not_authorized', 'sin sesión');
select prueba.falla($$select public.web_cashflow_line(prueba.r('P1')::uuid, prueba.r('L1')::uuid, null, prueba.h())$$, 'permission denied', 'lo común no se llama desde fuera');
select prueba.como('A');

-- ─── 2 · Crear (EST-59) ────────────────────────────────────────────────────────────────────────────────────────────────
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.linea('L1')))$$, 'yala_not_found', 'una línea sin plan');
select prueba.falla($$select prueba.escribir('P1', prueba.plan('{"default_months_ahead":0}'))$$, 'yala_bad_request', 'cero meses adelante');
select prueba.falla($$select prueba.escribir('P1', prueba.plan('{"default_months_ahead":25}'))$$, 'yala_bad_request', 'más de 24 adelante');
select prueba.falla($$select prueba.escribir('P1', prueba.plan('{"default_months_back":13}'))$$, 'yala_bad_request', 'más de 12 atrás');
select prueba.falla($$select prueba.escribir('P1', prueba.plan('{"created_at":null}'))$$, 'yala_bad_request', 'sin fecha');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1'), prueba.linea('L2', '{"estimation_method":"magia"}')))$$, 'yala_bad_request', 'un método que no existe');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1', '{"name":" "}')))$$, 'yala_bad_request', 'sin nombre');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1', '{"manual_amount":"-1"}')))$$, 'yala_bad_request', 'un límite negativo');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1', jsonb_build_object('subcategory_ref', prueba.r('PAGO')))))$$, 'yala_bad_request', 'una subcategoría que no está');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1', '{}', 'P2')))$$, 'yala_bad_request', 'una línea de otro plan');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1'), prueba.linea('L1')))$$, 'yala_bad_request', 'dos con el mismo id');
select prueba.falla($$select prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1'), prueba.linea('L2')))$$, 'yala_conflict', 'dos líneas de lo mismo');
select prueba.ok(prueba.planes() is null and prueba.lineas() is null, 'lo rechazado no deja nada');
select prueba.ok((prueba.escribir('P1', prueba.plan(), jsonb_build_array(prueba.linea('L1'), prueba.linea('L2', jsonb_build_object('name', 'Netflix', 'estimation_method', 'scheduled', 'manual_amount', null, 'subcategory_ref', null, 'category_ref', null, 'scheduled_payment_ref', prueba.r('PAGO'))))) ->> 'created')::boolean, 'crea');
select prueba.ok(prueba.planes() = '6/3' and prueba.lineas() = 'Supermercado manual 600.00 · Netflix scheduled -', 'el plan y sus dos líneas: ' || prueba.lineas());
select prueba.falla($$select prueba.escribir('P2', prueba.plan())$$, 'yala_conflict', 'un segundo plan');

-- ─── 3 · Agregar, cambiar y quitar (EST-60) ────────────────────────────────────────────────────────────────────────────
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.linea('L3')))$$, 'yala_conflict', 'otra de Supermercado');
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.linea('L3', jsonb_build_object('estimation_method', 'scheduled', 'scheduled_payment_ref', prueba.r('PAGO')))))$$, 'yala_conflict', 'otra del mismo pago');
select prueba.escribir('P1', null, jsonb_build_array(prueba.linea('L3', jsonb_build_object('name', 'Cine', 'subcategory_ref', prueba.r('CINE'))), prueba.linea('L4', '{"name":"Viaje","category_ref":null,"subcategory_ref":null}')));
select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', '{"amount_changes_raw":"2027-01=700"}')));
select prueba.ok(prueba.lineas() = 'Supermercado manual 600.00 2027-01=700 · Netflix scheduled - · Cine manual 600.00 · Viaje manual 600.00', 'de 600 a 700 desde enero: ' || prueba.lineas());
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', '{"amount_changes_raw":"enero=700"}')))$$, 'yala_bad_request', 'un cambio que la app no lee');
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', '{"is_income":true}')))$$, 'yala_bad_request', 'una línea no cambia de lado');
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', '{"scheduled_payment_ids_raw":"Netflix"}')))$$, 'yala_bad_request', 'pagos que no son ids');
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', '{"limit_currency_code":"dolares"}')))$$, 'yala_bad_request', 'una moneda que no es');
select prueba.escribir('P1', null, null, jsonb_build_array(prueba.mes('O1', 'L1')));
select prueba.ok(prueba.lineas() like 'Supermercado manual 600.00 2027-01=700 [2027-02=400.00] · %', 'solo febrero: ' || prueba.lineas());
select prueba.falla($$select prueba.escribir('P1', null, null, jsonb_build_array(prueba.mes('O1', 'L1', '{"amount":"500"}')))$$, 'yala_bad_request', 'un ajuste no se edita');
select prueba.falla($$select prueba.escribir('P1', null, null, jsonb_build_array(prueba.mes('O2', 'L1', '{"month_key":"2027-13"}')))$$, 'yala_bad_request', 'un mes que no existe');
select prueba.falla($$select prueba.escribir('P1', null, null, jsonb_build_array(prueba.mes('O2', 'LB')))$$, 'yala_not_found', 'un ajuste de una línea que no está');
select prueba.escribir('P1', null, null, jsonb_build_array(prueba.cambio('O1', null), prueba.mes('O2', 'L1', '{"amount":"450"}')));
select prueba.ok(prueba.sueltos() = 1 and prueba.lineas() like '%[2027-02=450.00]%', 'se cambia quitando uno y poniendo otro');
select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', null)));
select prueba.ok(prueba.lineas() = 'Netflix scheduled - · Cine manual 600.00 · Viaje manual 600.00' and prueba.sueltos() = 0, 'la línea se va con sus ajustes');
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L1', '{"manual_amount":"1"}')))$$, 'yala_not_found', 'una quitada no vuelve');

-- ─── 4 · Lo de otra persona ────────────────────────────────────────────────────────────────────────────────────────────
select prueba.como('B');
select prueba.falla($$select prueba.escribir('P1', null, jsonb_build_array(prueba.cambio('L2', null)))$$, 'yala_not_found', 'el plan de otra persona');
select prueba.ok((prueba.escribir('PB', prueba.plan()) ->> 'created')::boolean, 'cada una con su plan');
select prueba.falla($$select prueba.escribir('PB', null, jsonb_build_array(prueba.cambio('L2', null)))$$, 'yala_not_found', 'una línea de otra persona');
select prueba.como('A');

-- ─── 5 · Meses, considerar a futuro y reiniciar (EST-65, EST-66) ───────────────────────────────────────────────────────
select prueba.escribir('P1', prueba.unidades('{"default_months_ahead":12,"default_months_back":0}'));
select prueba.ok(prueba.planes() = '12/0', 'los meses');
select prueba.falla($$select prueba.escribir('P1', prueba.unidades('{"show_other_expenses":false}'))$$, 'yala_bad_request', 'lo demás del plan no se toca');
select prueba.falla($$select public.web_cashflow_excluded('["hola"]', prueba.h())$$, 'yala_bad_request', 'una clave que no es');
select prueba.falla($$select public.web_cashflow_excluded('{"a":1}', prueba.h())$$, 'yala_bad_request', 'algo que no es una lista');
select prueba.falla($$select public.web_cashflow_excluded('[]', 'ayer')$$, 'yala_bad_request', 'sin reloj');
select public.web_cashflow_excluded('["out|n|gym","out|s:CCCCCCCC-0000-4000-8000-000000000003"]', prueba.h());
select prueba.ok(prueba.pref() like '["out|n|gym"%', 'lo apagado');
select prueba.falla($$select public.web_reset_cashflow(prueba.r('P2')::uuid, prueba.h())$$, 'yala_not_found', 'reiniciar uno que no está');
select public.web_reset_cashflow(prueba.r('P1')::uuid, prueba.h());
select prueba.ok(prueba.planes() is null and prueba.lineas() is null and prueba.sueltos() = 0 and prueba.pref() = '', 'no queda nada del plan');
select prueba.ok((prueba.escribir('P2', prueba.plan(), jsonb_build_array(prueba.linea('LB', '{}', 'P2'))) ->> 'created')::boolean, 'y se puede hacer otro');
select public.web_reset_cashflow(prueba.r('P2')::uuid, prueba.h());
reset role;
update public.profiles set reverse_frozen_at = now() where id = prueba.r('A')::uuid;
set role yala_web;
select prueba.falla($$select prueba.escribir('P1', prueba.plan())$$, 'yala_account_reverting', 'volviendo a iCloud');
reset role;
update public.profiles set reverse_frozen_at = null where id = prueba.r('A')::uuid;
select 'casos web9_19: verdes';
