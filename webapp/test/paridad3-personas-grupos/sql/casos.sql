-- Casos de web9_28 (YAL-880). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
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
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('K', 'clave-de-prueba'),
  ('G', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'), ('G2', 'SplitGroup-0F8E2C1A-2222-4222-8333-444455556666'),
  ('GN', 'SplitGroup-0F8E2C1A-3333-4222-8333-444455556666'), ('P', '0f8e2c1a-9999-4222-8333-444455556661'), ('P2', '0f8e2c1a-9999-4222-8333-444455556662'),
  ('E', '0f8e2c1a-cccc-4222-8333-444455556661');
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B');
insert into public.profiles (id, kind) select v::uuid, 'complete' from prueba.v where k in ('A', 'B') on conflict do nothing;

create function prueba.persona(p_g text, p_nombre text default 'Rosa', p_clave text default 'P') returns jsonb language sql as
  $$ select public.web_create_person(prueba.r(p_g), p_nombre, 'PEN', '#14B8A6', 'Ana', prueba.r(p_clave), prueba.r('K')) $$;
-- Lo escrito, para comprobarlo desde el rol de la web.
create function prueba.grupo(p_g text) returns text language sql security definer as $$
  select concat_ws('/', extensions.pgp_sym_decrypt(name, prueba.r('K')), icon_name, currency_code, is_person, is_archived, owner_user_id = prueba.r('A')::uuid) from public.split_groups where group_id = prueba.r(p_g) $$;
create function prueba.miembros(p_g text) returns text language sql security definer as $$
  select string_agg(concat_ws('/', extensions.pgp_sym_decrypt(display_name, prueba.r('K')), role, status, coalesce(user_id::text, 'sin cuenta')), ', ' order by role)
    from public.group_members where group_id = prueba.r(p_g) $$;
create function prueba.archivar(p_g text) returns void language sql security definer as $$ update public.split_groups set is_archived = true where group_id = prueba.r(p_g) $$;
create function prueba.pago(p_g text, p_id text) returns void language plpgsql as $$
declare v_h text := prueba.h(); v_f jsonb := jsonb_build_object(
  'smoney', jsonb_build_object('amount', 10, 'currency_code', 'PEN'), 'date', jsonb_build_object('date', '2026-12-28T17:00:00Z'),
  'from_member_key', jsonb_build_object('from_member_key', prueba.r('refP')), 'to_member_key', jsonb_build_object('to_member_key', prueba.r('refA')),
  'is_confirmed', jsonb_build_object('is_confirmed', true), 'recorded_by_member_key', jsonb_build_object('recorded_by_member_key', prueba.r('refA')));
begin
  perform public.web_add_group_settlement(prueba.r(p_g), p_id::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), prueba.r('K'), v_h);
end $$;
-- Un gasto a medias con Rosa, nuevo o corregido, como lo arma el gateway.
create function prueba.gasto(p_g text, p_edit boolean, p_importe numeric, p_id text default null) returns void language plpgsql as $$
declare v_h text := prueba.h(); v_id text := coalesce(p_id, prueba.r('E')); v_f jsonb; v_s jsonb;
begin
  v_f := jsonb_build_object('gmoney', jsonb_build_object('amount', p_importe, 'currency_code', 'PEN'), 'last_edited_by_member_key', jsonb_build_object('last_edited_by_member_key', prueba.r('refA')))
    || case when p_edit then '{}'::jsonb else jsonb_build_object('expense_description', jsonb_build_object('expense_description', 'Taxi'), 'date', jsonb_build_object('date', '2026-12-28T17:00:00.000Z'),
      'paid_by_member_key', jsonb_build_object('paid_by_member_key', prueba.r('refA')), 'split_type', jsonb_build_object('split_type', 'equal'),
      'created_at', jsonb_build_object('created_at', '2026-12-28T17:00:00.000Z'), 'is_settled', jsonb_build_object('is_settled', false)) end;
  select jsonb_agg(jsonb_build_object('sync_id', md5(v_id || k)::uuid,
      'fields', jsonb_build_object('gshare', jsonb_build_object('expense_id', v_id, 'member_key', prueba.r(k), 'amount', p_importe / 2), 'is_paid', jsonb_build_object('is_paid', false)),
      'field_hlcs', jsonb_build_object('gshare', v_h, 'is_paid', v_h))) into v_s from unnest(array['refA', 'refP']) k;
  if p_edit then
    perform public.web_update_group_expense(prueba.r(p_g), v_id::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), v_s, prueba.r('K'), v_h);
  else
    perform public.web_add_group_expense(prueba.r(p_g), v_id::uuid, v_f, (select jsonb_object_agg(k, v_h) from jsonb_object_keys(v_f) k), v_s, prueba.r('K'), v_h);
  end if;
end $$;
create function prueba.gastos(p_g text) returns text language sql security definer as $$
  select string_agg((extensions.pgp_sym_decrypt(amount, prueba.r('K'))::numeric(10,2))::text, ', ') from public.split_expenses where group_id = prueba.r(p_g) and not deleted $$;
create function prueba.pagos(p_g text) returns bigint language sql security definer as $$ select count(*) from public.split_settlements where group_id = prueba.r(p_g) and not deleted $$;

insert into prueba.v select 'ref' || k, public.web_member_ref((select v from prueba.v where k = 'G'), v) from prueba.v where k in ('A', 'P');
set role yala_web;
select prueba.como('A');
-- «Rosa», sin crear un grupo: queda con su sitio y se puede apuntar con ella.
select prueba.ok((prueba.persona('G') ->> 'already')::boolean = false, 'la primera vez no estaba');
select prueba.ok(prueba.grupo('G') = 'Rosa/person.fill/PEN/t/f/t', 'el grupo de dos: ' || prueba.grupo('G'));
select prueba.ok(prueba.miembros('G') = 'Ana/admin/active/' || prueba.r('A') || ', Rosa/member/active/sin cuenta', 'los dos miembros: ' || prueba.miembros('G'));
-- Reenviar el mismo id no añade otra Rosa, aunque la clave del sitio sea nueva.
select prueba.ok((prueba.persona('G', 'Rosa', 'P2') ->> 'already')::boolean, 'un reenvío es «ya estaba»');
select prueba.ok(prueba.miembros('G') not like '%Rosa%Rosa%', 'sigue habiendo una sola Rosa');
-- Con lo que no es.
select prueba.falla($q$ select prueba.persona('G2', '   ') $q$, 'yala_bad_input', 'sin nombre no');
select prueba.falla($q$ select prueba.persona('G2', repeat('x', 81)) $q$, 'yala_bad_input', 'un nombre de 81 no');
select prueba.falla($q$ select prueba.persona('G2', 'Rosa', 'B') $q$, 'yala_bad_request', 'la clave de una cuenta no puede ser un sitio');
select prueba.falla($q$ select public.web_create_person('grupo-cualquiera', 'Rosa', 'PEN', '#14B8A6', 'Ana', prueba.r('P'), prueba.r('K')) $q$, 'yala_bad_request', 'un id que no es de grupo no');
select prueba.falla($q$ select public.create_person_group(prueba.r('G2'), 'Rosa', 'PEN', 'person.fill', '#14B8A6', 'Ana', prueba.r('P'), prueba.r('K')) $q$, 'permission denied', 'la función de la app no se llama desde la web');
-- El id de otra persona, o el de un grupo normal, no se toca.
select public.web_create_group(prueba.r('GN'), 'Viaje', 'PEN', 'airplane', '#14B8A6', 'Ana', prueba.r('K'));
select prueba.falla($q$ select prueba.persona('GN') $q$, 'yala_bad_request', 'un grupo normal no se vuelve persona');
select prueba.como('B');
select prueba.falla($q$ select prueba.persona('G') $q$, 'yala_bad_request', 'lo de otra persona no es «ya estaba»');
-- Sin la web (el conector o nadie) no se crea nada.
select set_config('request.jwt.claims', '{}', false);
select prueba.falla($q$ select prueba.persona('G2') $q$, 'yala_not_authorized', 'sin sesión no');
reset role;

-- GRU-29: en un grupo archivado, un pago ya apuntado se borra y un gasto mal escrito se corrige y se borra; nada nuevo entra.
set role yala_web;
select prueba.como('A');
select prueba.pago('G', '0f8e2c1a-bbbb-4222-8333-444455556661');
select prueba.gasto('G', false, 60);
select prueba.archivar('G');
select prueba.falla($q$ select prueba.pago('G', '0f8e2c1a-bbbb-4222-8333-444455556662') $q$, 'yala_not_authorized', 'archivado, un pago nuevo no entra');
select prueba.falla($q$ select prueba.gasto('G', false, 70, '0f8e2c1a-cccc-4222-8333-444455556669') $q$, 'yala_not_authorized', 'archivado, un gasto nuevo no entra');
select prueba.gasto('G', true, 45);
select prueba.ok(prueba.gastos('G') = '45.00', 'archivado, el gasto se corrige: ' || prueba.gastos('G'));
select prueba.como('B');
select prueba.falla($q$ select public.web_delete_group_expense(prueba.r('G'), prueba.r('E')::uuid, prueba.h()) $q$, 'yala_not_authorized', 'quien no está en el grupo no toca nada');
select prueba.como('A');
select public.web_delete_group_settlement(prueba.r('G'), '0f8e2c1a-bbbb-4222-8333-444455556661', prueba.h());
select prueba.ok(prueba.pagos('G') = 0, 'archivado, el pago se borra');
select public.web_delete_group_expense(prueba.r('G'), prueba.r('E')::uuid, prueba.h());
select prueba.ok(prueba.gastos('G') is null, 'archivado, el gasto se borra');
select prueba.falla($q$ select public.web_group_fix_guard(prueba.r('G')) $q$, 'permission denied', 'la puerta no se llama desde fuera');
reset role;
select 'casos web9_28: verdes';
