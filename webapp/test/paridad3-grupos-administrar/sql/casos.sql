-- Casos de web9_27 (YAL-878). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
-- con los claims de la web y los mismos argumentos que manda el gateway; lo escrito se comprueba como `postgres`.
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
  ('D', 'aaaaaaaa-0000-4000-8000-000000000004'),
  ('G', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'), ('G2', 'SplitGroup-0F8E2C1A-2222-4222-8333-444455556666'), ('K', 'clave-de-prueba'),
  ('O1', '0f8e2c1a-0001-4222-8333-444455556661'), ('O2', '0f8e2c1a-0002-4222-8333-444455556661'), ('O3', '0f8e2c1a-0003-4222-8333-444455556661'),
  ('O4', '0f8e2c1a-0004-4222-8333-444455556661'), ('S1', '0f8e2c1a-bbbb-4222-8333-444455556661'), ('S2', '0f8e2c1a-bbbb-4222-8333-444455556662');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B', 'C', 'D');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B', 'C', 'D') on conflict do nothing;

-- Un ajuste del grupo como lo arma el gateway: una unidad por columna.
create function prueba.ajuste(p_g text, p_cambios jsonb) returns jsonb language plpgsql as $$
declare v_h text := prueba.h();
begin
  return public.web_update_group(prueba.r(p_g), (select jsonb_object_agg(key, jsonb_build_object(key, value)) from jsonb_each(p_cambios)),
    (select jsonb_object_agg(k, v_h) from jsonb_object_keys(p_cambios) k), prueba.r('K'), v_h);
end $$;
create function prueba.apertura(p_id text, p_edit boolean, p_debe text, p_a text, p_importe numeric, p_reemplaza text[] default '{}', p_moneda text default 'PEN', p_quien text default 'A')
returns jsonb language plpgsql as $$
declare v_h text := prueba.h(); v_f jsonb; v_s jsonb;
begin
  v_f := jsonb_build_object('gmoney', jsonb_build_object('amount', p_importe, 'currency_code', p_moneda),
    'expense_description', jsonb_build_object('expense_description', 'Saldo inicial'), 'date', jsonb_build_object('date', '2026-12-28T17:00:00.000Z'),
    'paid_by_member_key', jsonb_build_object('paid_by_member_key', prueba.r('ref' || p_a)), 'split_type', jsonb_build_object('split_type', 'exact'),
    'is_opening_balance', jsonb_build_object('is_opening_balance', true),
    'last_edited_by_member_key', jsonb_build_object('last_edited_by_member_key', prueba.r('ref' || p_quien)))
    || case when p_edit then '{}'::jsonb else jsonb_build_object('created_at', jsonb_build_object('created_at', '2026-12-28T17:00:00.000Z'), 'is_settled', jsonb_build_object('is_settled', false)) end;
  v_s := jsonb_build_object('sync_id', md5(p_id || p_debe)::uuid,
    'fields', jsonb_build_object('gshare', jsonb_build_object('expense_id', prueba.r(p_id), 'member_key', prueba.r('ref' || p_debe), 'amount', p_importe), 'is_paid', jsonb_build_object('is_paid', false)),
    'field_hlcs', jsonb_build_object('gshare', v_h, 'is_paid', v_h));
  return public.web_save_opening_balance(prueba.r('G'), prueba.r(p_id)::uuid, p_edit, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), v_s,
    (select coalesce(array_agg(prueba.r(x)::uuid), '{}') from unnest(p_reemplaza) x), prueba.r('K'), v_h);
end $$;
create function prueba.pagar(p_id text, p_de text, p_a text, p_importe numeric) returns jsonb language plpgsql as $$
declare v_h text := prueba.h(); v_f jsonb := jsonb_build_object(
  'smoney', jsonb_build_object('amount', p_importe, 'currency_code', 'PEN'), 'date', jsonb_build_object('date', '2026-12-28T17:00:00Z'),
  'from_member_key', jsonb_build_object('from_member_key', prueba.r('ref' || p_de)), 'to_member_key', jsonb_build_object('to_member_key', prueba.r('ref' || p_a)),
  'is_confirmed', jsonb_build_object('is_confirmed', true), 'recorded_by_member_key', jsonb_build_object('recorded_by_member_key', prueba.r('refA')));
begin
  return public.web_add_group_settlement(prueba.r('G'), prueba.r(p_id)::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), prueba.r('K'), v_h);
end $$;
-- Lo escrito, para comprobarlo desde el rol de la web.
create function prueba.grupo(p_g text) returns public.split_groups language sql security definer as $$ select * from public.split_groups where group_id = prueba.r(p_g) $$;
create function prueba.tope(p_g text) returns numeric language sql security definer as $$ select extensions.pgp_sym_decrypt(budget_limit_amount, prueba.r('K'))::numeric from public.split_groups where group_id = prueba.r(p_g) $$;
create function prueba.rol(p_g text, p_q text) returns text language sql security definer as $$ select role || '/' || status from public.group_members where group_id = prueba.r(p_g) and user_id = prueba.r(p_q)::uuid $$;
create function prueba.aperturas() returns text language sql security definer as $$
  select coalesce(string_agg((select k from prueba.v where v = e.sync_id::text) || ':' ||
    (select k from prueba.v where v = s.member_key) || '>' || (select k from prueba.v where v = e.paid_by_member_key) || ' ' ||
    extensions.pgp_sym_decrypt(e.amount, prueba.r('K'))::numeric(10,2) || '/' || extensions.pgp_sym_decrypt(s.amount, prueba.r('K'))::numeric(10,2), ', ' order by e.sync_id), '')
    from public.split_expenses e join public.split_shares s on s.expense_id = e.sync_id and not s.deleted where e.is_opening_balance and not e.deleted $$;
create function prueba.consent(p_q text) returns text language sql security definer as $$ select string_agg(text_version || ' ' || path, ',') from public.groups_consents where user_id = prueba.r(p_q)::uuid $$;
create function prueba.anotar(p_k text, p_v text) returns void language sql security definer as $$ insert into prueba.v values (p_k, p_v) on conflict (k) do update set v = excluded.v $$;
create function prueba.sin_cuenta(p_g text, p_clave text) returns void language sql security definer as $$
  insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, field_hlcs, hlc, deleted, schema_version)
  values (prueba.r(p_g), p_clave, null, extensions.pgp_sym_encrypt('Hueco', prueba.r('K')), 'member', 'active', now(), '{}', public.server_hlc(), false, 1) $$;
grant execute on all functions in schema prueba to yala_web;

set role yala_web;
select prueba.como('A');
select public.web_create_group(prueba.r('G'), 'Viaje a Cusco', 'PEN', 'airplane', '#8B5CF6', 'Ana', prueba.r('K'));
select prueba.anotar('T', public.create_group_invite(prueba.r('G'), 604800, 20));

-- ═══ Entrar con una invitación (GRU-39) ═══
select prueba.como('B');
select prueba.ok(public.web_my_group_requests(prueba.r('K')) = '[]'::jsonb, 'sin solicitudes, lista vacía');
select prueba.falla($$select public.web_join_group(prueba.r('T'), 'Bruno', null, prueba.r('K'))$$, 'yala_bad_input', 'sin aceptar los cuatro puntos no se entra');
select prueba.ok(prueba.rol('G', 'B') is null, 'y no queda nada escrito');
select prueba.falla($$select public.web_join_group('00000000000000000000000000000000', 'Bruno', 1, prueba.r('K'))$$, 'yala_invalid_invite', 'un enlace que no existe');
select prueba.ok(public.web_join_group(prueba.r('T'), 'Bruno', 1, prueba.r('K')) ->> 'status' = 'pendingApproval', 'pide entrar');
select prueba.ok(prueba.consent('B') = '1 web-join', 'queda qué texto aceptó');
select prueba.ok((public.web_join_group(prueba.r('T'), 'Bruno', 1, prueba.r('K')) ->> 'changed')::boolean = false, 'abrir otra vez el enlace no pide dos veces');
select prueba.ok(public.web_my_group_requests(prueba.r('K')) #>> '{0,name}' = 'Viaje a Cusco' and public.web_my_group_requests(prueba.r('K')) #>> '{0,status}' = 'pendingApproval', 'el grupo sale esperando aprobación, con su nombre');
select prueba.ok((select count(*) from jsonb_object_keys(public.web_my_group_requests(prueba.r('K')) -> 0)) = 6, 'y nada más que su nombre, ícono, color, estado y fecha');
select prueba.como('C');
select public.web_join_group(prueba.r('T'), 'Carla', 1, prueba.r('K'));
select prueba.ok(jsonb_array_length(public.web_my_group_requests(prueba.r('K'))) = 1, 'cada quien ve solo lo suyo');
select prueba.como('D');
select public.web_join_group(prueba.r('T'), 'Dora', 1, prueba.r('K'));
select prueba.como('A');
select public.web_approve_group_member(prueba.r('G'), prueba.r('B'));
select public.web_approve_group_member(prueba.r('G'), prueba.r('C'));
select public.web_remove_group_member(prueba.r('G'), prueba.r('D'));
select prueba.como('D');
select prueba.ok(public.web_my_group_requests(prueba.r('K')) #>> '{0,status}' = 'rejected', 'a quien no aprobaron le sale rechazada');
select prueba.como('B');
select prueba.ok(public.web_my_group_requests(prueba.r('K')) = '[]'::jsonb, 'ya dentro, no espera nada');
reset role;
insert into prueba.v select 'ref' || k, public.web_member_ref((select v from prueba.v where k = 'G'), v) from prueba.v where k in ('A', 'B', 'C');
set role yala_web;

-- ═══ Ajustes (GRU-12, GRU-13, GRU-43) ═══
select prueba.falla($$select prueba.ajuste('G', '{"simplify_debts": false}')$$, 'yala_not_authorized', 'un miembro no cambia ajustes');
select prueba.como('A');
select prueba.ajuste('G', '{"simplify_debts": false, "default_split_type": "percentage", "budget_limit_amount": 3000}');
select prueba.ok(not (prueba.grupo('G')).simplify_debts and (prueba.grupo('G')).default_split_type = 'percentage' and prueba.tope('G') = 3000, 'menos pagos, reparto y presupuesto');
select prueba.ajuste('G', '{"budget_limit_amount": null}');
select prueba.ok((prueba.grupo('G')).budget_limit_amount is null, 'quitar el presupuesto');
select prueba.falla($$select prueba.ajuste('G', '{"budget_limit_amount": 0}')$$, 'yala_bad_request', 'un presupuesto de cero');
select prueba.falla($$select prueba.ajuste('G', '{"budget_limit_amount": -5}')$$, 'yala_bad_request', 'un presupuesto negativo');
select prueba.falla($$select prueba.ajuste('G', '{"budget_limit_amount": 100000000000000000}')$$, 'yala_bad_request', 'un presupuesto que no cabe');
select prueba.falla($$select prueba.ajuste('G', '{"default_split_type": "azar"}')$$, 'yala_bad_request', 'un reparto que no existe');
select prueba.falla($$select prueba.ajuste('G', '{"members_can_invite": true}')$$, 'yala_bad_request', 'un ajuste que la web no toca');
select prueba.falla($$select prueba.ajuste('G', '{"currency_code": "USD"}')$$, 'yala_single_currency_off', 'la moneda, sin «una sola moneda»');
select prueba.ajuste('G', '{"currency_code": "USD", "show_debts_in_single_currency": true}');
select prueba.ok((prueba.grupo('G')).currency_code = 'USD' and (prueba.grupo('G')).show_debts_in_single_currency, 'el dueño la cambia al encenderlo');
select prueba.ajuste('G', '{"currency_code": "PEN"}');
select prueba.ok(public.web_set_group_member_role(prueba.r('G'), prueba.r('B'), 'admin') ->> 'role' = 'admin', 'nombrar administrador');
select prueba.como('B');
select prueba.falla($$select prueba.ajuste('G', '{"currency_code": "USD"}')$$, 'yala_owner_only', 'Bruno administra y no cambia la moneda');
select prueba.falla($$select prueba.ajuste('G', '{"show_debts_in_single_currency": false}')$$, 'yala_owner_only', 'ni «una sola moneda»');
select prueba.ajuste('G', '{"simplify_debts": true, "name": "Cusco 2026"}');
select prueba.ok((prueba.grupo('G')).simplify_debts, 'pero sí «Menos pagos» y el nombre');

-- ═══ Administradores (GRU-16) ═══
select prueba.falla($$select public.web_set_group_member_role(prueba.r('G'), prueba.r('A'), 'member')$$, 'yala_cannot_change_owner_role', 'a quien lo creó no se le quita');
select prueba.como('C');
select prueba.falla($$select public.web_set_group_member_role(prueba.r('G'), prueba.r('C'), 'admin')$$, 'yala_not_authorized', 'nadie se nombra a sí mismo');
select prueba.como('A');
select public.web_set_group_member_role(prueba.r('G'), prueba.r('B'), 'member');
select prueba.ok(prueba.rol('G', 'B') = 'member/active', 'quitar administrador');
select prueba.sin_cuenta('G', 'hueco-1');
select prueba.falla($$select public.web_set_group_member_role(prueba.r('G'), 'hueco-1', 'admin')$$, 'yala_member_not_eligible', 'alguien sin cuenta no administra');

-- ═══ Saldos iniciales (GRU-18) ═══
select prueba.apertura('O1', false, 'B', 'A', 150);
select prueba.ok(prueba.aperturas() = 'O1:refB>refA 150.00/150.00', 'Bruno ya te debía 150');
select prueba.ok((prueba.apertura('O1', false, 'B', 'A', 150) ->> 'already')::boolean, 'un reenvío no lo duplica');
select prueba.falla($$select prueba.apertura('O2', false, 'A', 'B', 20)$$, 'yala_opening_pair_taken', 'la misma pareja al revés, sin aceptar el reemplazo');
select prueba.apertura('O2', false, 'A', 'B', 20, '{O1}');
select prueba.ok(prueba.aperturas() = 'O2:refA>refB 20.00/20.00', 'reemplazar deja uno solo');
select prueba.apertura('O3', false, 'A', 'B', 7, '{}', 'USD');
select prueba.apertura('O2', true, 'C', 'A', 45.5);
select prueba.ok(prueba.aperturas() = 'O2:refC>refA 45.50/45.50, O3:refA>refB 7.00/7.00', 'cambiar importe y personas; otra moneda va aparte');
select prueba.falla($$select prueba.apertura('O4', false, 'B', 'B', 5)$$, 'yala_bad_request', 'consigo mismo');
select prueba.falla($$select prueba.apertura('O4', true, 'B', 'A', 5)$$, 'yala_not_found', 'editar uno que no está');
select prueba.como('C');
select prueba.falla($$select prueba.apertura('O4', false, 'B', 'A', 5, '{}', 'PEN', 'C')$$, 'yala_opening_balance_not_admin', 'un miembro no pone saldos');
select prueba.falla($$select public.web_delete_opening_balance(prueba.r('G'), prueba.r('O2')::uuid, prueba.h())$$, 'yala_opening_balance_not_admin', 'ni los quita');
select prueba.falla($$select public.web_update_group_expense(prueba.r('G'), prueba.r('O2')::uuid, '{"gmoney":{"amount":1,"currency_code":"PEN"}}', '{"gmoney":"x","last_edited_by_member_key":"x"}', '[{}]', prueba.r('K'), prueba.h())$$, 'yala_bad_request', 'editar gasto sigue sin tocar un saldo inicial');
select prueba.como('A');

-- ═══ Eliminar (GRU-14) ═══
select prueba.falla($$select public.web_delete_group(prueba.r('G'), prueba.r('K'), prueba.h())$$, 'yala_group_has_debts', 'con deudas no se elimina, aunque sean de otros');
select prueba.pagar('S1', 'C', 'A', 45.5);
select prueba.falla($$select public.web_delete_opening_balance(prueba.r('G'), prueba.r('O2')::uuid, prueba.h())$$, 'yala_opening_balance_locked', 'con un pago confirmado no se quita');
select prueba.falla($$select prueba.apertura('O2', true, 'C', 'A', 50)$$, 'yala_opening_balance_locked', 'ni se cambia');
select prueba.apertura('O4', false, 'C', 'A', 5);
select prueba.ok(prueba.aperturas() like '%O4:refC>refA 5.00/5.00%', 'uno nuevo de esa pareja va aparte');
select prueba.pagar('S2', 'C', 'A', 5);
select prueba.falla($$select public.web_delete_group(prueba.r('G'), prueba.r('K'), prueba.h())$$, 'yala_group_has_debts', 'queda la deuda en dólares');
select prueba.falla($$select public.web_delete_group(prueba.r('G'), 'otra-llave', prueba.h())$$, '', 'con otra llave aborta, no elimina');

select public.web_create_group(prueba.r('G2'), 'De prueba', 'EUR', 'airplane', '#8B5CF6', 'Ana', prueba.r('K'));
select prueba.anotar('T2', public.create_group_invite(prueba.r('G2'), 604800, 20));
select prueba.como('B');
select prueba.falla($$select public.web_delete_group(prueba.r('G2'), prueba.r('K'), prueba.h())$$, 'yala_owner_only', 'solo el dueño elimina');
select prueba.como('A');
select public.web_delete_group(prueba.r('G2'), prueba.r('K'), prueba.h());
select prueba.ok((prueba.grupo('G2')).is_hidden_for_all, 'el grupo de prueba desaparece');
select prueba.ok((public.web_delete_group(prueba.r('G2'), prueba.r('K'), prueba.h()) ->> 'already')::boolean, 'eliminar dos veces es «ya estaba»');
select prueba.como('D');
select prueba.falla($$select public.web_join_group(prueba.r('T2'), 'Dora', 1, prueba.r('K'))$$, 'yala_group_deleted', 'nadie entra a un grupo eliminado');

-- ═══ Dejar el grupo a otra persona (GRU-15) ═══
select prueba.como('B');
select prueba.falla($$select public.web_transfer_group_and_leave(prueba.r('G'), prueba.r('C'))$$, 'yala_owner_only', 'solo el dueño lo cede');
select prueba.como('A');
select prueba.falla($$select public.web_leave_group(prueba.r('G'))$$, 'yala_owner_cannot_leave', 'el dueño no sale sin más');
select prueba.falla($$select public.web_transfer_group_and_leave(prueba.r('G'), 'hueco-1')$$, 'yala_member_not_eligible', 'a alguien sin cuenta no');
select prueba.falla($$select public.web_transfer_group_and_leave(prueba.r('G'), prueba.r('D'))$$, 'yala_member_not_found', 'ni a quien no está');
select prueba.ok(prueba.rol('G', 'A') = 'admin/active', 'y Ana sigue dentro');
select public.web_transfer_group_and_leave(prueba.r('G'), prueba.r('C'));
select prueba.ok((prueba.grupo('G')).owner_user_id = prueba.r('C')::uuid and prueba.rol('G', 'C') = 'admin/active' and prueba.rol('G', 'A') like '%/left', 'Carla queda al frente y Ana sale');
reset role;
\echo casos web9_27: verdes
