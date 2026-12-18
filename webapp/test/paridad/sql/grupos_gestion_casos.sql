-- Casos de web7_02 (gestionar Grupos desde la web). Los corre `grupos_gestion.sh` sobre una base efímera, NUNCA sobre
-- Supabase. Las llamadas van como `yala_web` con los claims de la web, igual que llegarían por PostgREST; lo que se
-- comprueba de las filas (y lo que va cifrado) se lee como `postgres`. Cada fallo sale como «FALLO …».
\pset tuples_only on
\pset format unaligned

-- ─── Andamiaje (como postgres) ─────────────────────────────────────────────────────────────────────────────────────
create schema prueba;
grant usage on schema prueba to yala_web;
create table prueba.v (k text primary key, v text);
grant select on prueba.v to yala_web;
create sequence prueba.hs;

create function prueba.r(p_k text) returns text language sql stable security definer as
  $$ select v from prueba.v where k = p_k $$;
-- Un reloj que siempre avanza: la hora de pared (como `RelojHlc` del gateway) y un contador para el mismo milisegundo.
create function prueba.h() returns text language sql volatile security definer as
  $$ select to_char(clock_timestamp() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') || '-'
            || lpad(nextval('prueba.hs')::text, 4, '0') || '-aaaaaaaaaaaaaaaa' $$;
-- Quién llama: su uid y, con `p_web`, el `client_id` de Yala web (si no, un token del iPhone).
create function prueba.como(p_uid text, p_web boolean default true) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p_uid, false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p_uid, 'role', 'authenticated',
           'client_id', case when p_web then '03e0f13b-818f-4a93-8e69-701ea6343fda' else null end)::text, false);
$$;
create function prueba.ok(p_cond boolean, p_que text) returns void language plpgsql as $$
begin
  if p_cond is distinct from true then raise exception 'FALLO: %', p_que; end if;
end $$;
-- Que una llamada falle con ese mensaje (y que no deje nada: corre en su propia subtransacción).
create function prueba.falla(p_sql text, p_msg text, p_que text) returns void language plpgsql as $$
declare
  v_fallo boolean := false;
begin
  begin
    execute p_sql;
  exception when others then
    if position(p_msg in sqlerrm) = 0 then
      raise exception 'FALLO: % — esperaba «%», salió «%»', p_que, p_msg, sqlerrm;
    end if;
    v_fallo := true;
  end;
  if not v_fallo then raise exception 'FALLO: % — no falló', p_que; end if;
end $$;
grant execute on all functions in schema prueba to yala_web;

insert into auth.users (id) values
  ('aaaaaaaa-0000-4000-8000-000000000001'), ('aaaaaaaa-0000-4000-8000-000000000002'),
  ('aaaaaaaa-0000-4000-8000-000000000003'), ('aaaaaaaa-0000-4000-8000-000000000004');
insert into prueba.v values
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'),
  ('C', 'aaaaaaaa-0000-4000-8000-000000000003'), ('D', 'aaaaaaaa-0000-4000-8000-000000000004'),
  ('G', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'), ('K', 'clave-de-prueba'),
  ('E', '0f8e2c1a-aaaa-4222-8333-444455556666'), ('S', '0f8e2c1a-bbbb-4222-8333-444455556666');

-- ─── 1 · Crear un grupo ───────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como(prueba.r('A'));
select prueba.ok((public.web_create_group(prueba.r('G'), ' Viaje ', 'PEN', 'person.2.fill', '#8B5CF6', 'Ana', prueba.r('K'))
                  ->> 'already')::boolean = false, 'crear: la primera vez crea');
select prueba.ok((public.web_create_group(prueba.r('G'), 'Viaje', 'PEN', 'person.2.fill', '#8B5CF6', 'Ana', prueba.r('K'))
                  ->> 'already')::boolean, 'crear: el reenvío de su dueño es «ya estaba»');
select prueba.falla(format('select public.web_create_group(%L, %L, %L, %L, %L, %L, %L)', 'SplitGroup-0f8e2c1a-1111-4222-8333-444455556666',
                    'X', 'PEN', 'person.2.fill', '#8B5CF6', 'Ana', prueba.r('K')), 'yala_bad_request', 'crear: id fuera de la forma de la app');
select prueba.falla(format('select public.web_create_group(%L, %L, %L, %L, %L, %L, %L)', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455550000',
                    'X', 'PEN', 'person.2.fill', 'rojo', 'Ana', prueba.r('K')), 'yala_bad_request', 'crear: color que no es hex');
select prueba.falla(format('select public.web_create_group(%L, %L, %L, %L, %L, %L, %L)', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455550000',
                    '   ', 'PEN', 'person.2.fill', '#8B5CF6', 'Ana', prueba.r('K')), 'yala_bad_input', 'crear: sin nombre');
select prueba.como(prueba.r('B'));
select prueba.falla(format('select public.web_create_group(%L, %L, %L, %L, %L, %L, %L)', prueba.r('G'),
                    'Mío', 'PEN', 'person.2.fill', '#8B5CF6', 'Beto', prueba.r('K')), 'yala_bad_request', 'crear: el id de otro no se pisa');
select prueba.como(prueba.r('B'), false);
select prueba.falla(format('select public.web_create_group(%L, %L, %L, %L, %L, %L, %L)', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455550001',
                    'X', 'PEN', 'person.2.fill', '#8B5CF6', 'Beto', prueba.r('K')), 'yala_not_authorized', 'crear: un token que no es de la web');
reset role;
select prueba.ok(g.simplify_debts and g.default_split_type = 'equal' and not g.show_debts_in_single_currency
                 and not g.members_can_invite and g.icon_name = 'person.2.fill' and g.color_hex = '#8B5CF6'
                 and extensions.pgp_sym_decrypt(g.name, prueba.r('K')) = 'Viaje', 'crear: los valores por defecto de la app')
  from public.split_groups g where g.group_id = prueba.r('G');
select prueba.ok(m.role = 'admin' and m.status = 'active', 'crear: quien crea es admin')
  from public.group_members m where m.group_id = prueba.r('G') and m.member_key = prueba.r('A');

-- Los demás miembros, como los dejaría el iPhone: Beto y Caro activos, Dani pidiendo entrar.
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, field_hlcs, hlc, server_seq)
select prueba.r('G'), prueba.r(k), prueba.r(k)::uuid, extensions.pgp_sym_encrypt(n, prueba.r('K')), 'member', st, now(),
       jsonb_build_object('profile', public.server_hlc(), 'membership', public.server_hlc()), public.server_hlc(), 0
  from (values ('B', 'Beto', 'active'), ('C', 'Caro', 'active'), ('D', 'Dani', 'pendingApproval')) t(k, n, st);
insert into prueba.v select 'ref' || k, public.web_member_ref(prueba.r('G'), prueba.r(k)) from (values ('A'), ('B'), ('C'), ('D')) t(k);

-- ─── 2 · Ajustes ──────────────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como(prueba.r('A'));
select public.web_update_group(prueba.r('G'), '{"name":{"name":"Viaje 2"},"color_hex":{"color_hex":"#22C55E"}}',
       jsonb_build_object('name', prueba.h(), 'color_hex', prueba.h()), prueba.r('K'), prueba.h());
select prueba.falla(format('select public.web_update_group(%L, %L, %L, %L, %L)', prueba.r('G'), '{"name":{"name":"Viejo"}}',
                    '{"name":"2020-01-01T00:00:00.000Z-0000-aaaaaaaaaaaaaaaa"}', prueba.r('K'), '2020-01-01T00:00:00.000Z-0000-aaaaaaaaaaaaaaaa'),
                    'yala_conflict', 'ajustes: un reloj viejo no pisa y lo dice');
select prueba.falla(format('select public.web_update_group(%L, %L, %L, %L, %L)', prueba.r('G'), '{"owner_user_id":{"owner_user_id":"x"}}',
                    jsonb_build_object('owner_user_id', prueba.h()), prueba.r('K'), prueba.h()), 'yala_bad_request', 'ajustes: solo sus cinco unidades');
select prueba.como(prueba.r('B'));
select prueba.falla(format('select public.web_update_group(%L, %L, %L, %L, %L)', prueba.r('G'), '{"name":{"name":"Mío"}}',
                    jsonb_build_object('name', prueba.h()), prueba.r('K'), prueba.h()), 'yala_not_authorized', 'ajustes: quien no administra');
reset role;
select prueba.ok(extensions.pgp_sym_decrypt(g.name, prueba.r('K')) = 'Viaje 2' and g.color_hex = '#22C55E', 'ajustes: nombre y color guardados')
  from public.split_groups g where g.group_id = prueba.r('G');

-- ─── 3 · Editar un gasto ─────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como(prueba.r('A'));
select public.web_add_group_expense(prueba.r('G'), prueba.r('E')::uuid,
  jsonb_build_object('gmoney', jsonb_build_object('amount', 90, 'currency_code', 'PEN'),
                     'expense_description', jsonb_build_object('expense_description', 'Cena'),
                     'date', jsonb_build_object('date', '2026-12-10T20:00:00Z'),
                     'paid_by_member_key', jsonb_build_object('paid_by_member_key', prueba.r('refA')),
                     'split_type', jsonb_build_object('split_type', 'equal')),
  (select jsonb_object_agg(u, prueba.h()) from unnest(array['gmoney','expense_description','date','paid_by_member_key','split_type']) u),
  jsonb_build_array(
    jsonb_build_object('sync_id', '0f8e2c1a-0001-4222-8333-444455556666', 'fields', jsonb_build_object('gshare',
      jsonb_build_object('expense_id', prueba.r('E'), 'member_key', prueba.r('refA'), 'amount', 45)), 'field_hlcs', jsonb_build_object('gshare', prueba.h())),
    jsonb_build_object('sync_id', '0f8e2c1a-0002-4222-8333-444455556666', 'fields', jsonb_build_object('gshare',
      jsonb_build_object('expense_id', prueba.r('E'), 'member_key', prueba.r('refB'), 'amount', 45)), 'field_hlcs', jsonb_build_object('gshare', prueba.h()))),
  prueba.r('K'), prueba.h());

-- Una edición de Beto (miembro, no admin): 100 entre los tres. El cuerpo, armado como el gateway.
create temp table edicion as select 1;
reset role;
create function prueba.editar(p_quien text, p_importe numeric, p_partes jsonb, p_hlc text default null, p_editor text default null)
returns jsonb language plpgsql as $$
declare
  v_h text := coalesce(p_hlc, prueba.h());
  v_shares jsonb := '[]';
  v_p jsonb;
begin
  for v_p in select value from jsonb_array_elements(p_partes) loop
    v_shares := v_shares || jsonb_build_array(jsonb_build_object(
      'sync_id', v_p ->> 'id',
      'fields', jsonb_build_object('gshare', jsonb_build_object('expense_id', prueba.r('E'),
                  'member_key', prueba.r('ref' || (v_p ->> 'k')), 'amount', (v_p ->> 'a')::numeric)),
      'field_hlcs', jsonb_build_object('gshare', v_h)));
  end loop;
  return public.web_update_group_expense(prueba.r('G'), prueba.r('E')::uuid,
    jsonb_build_object('gmoney', jsonb_build_object('amount', p_importe, 'currency_code', 'PEN'),
                       'expense_description', jsonb_build_object('expense_description', 'Cena con postre'),
                       'split_type', jsonb_build_object('split_type', 'equal'),
                       'last_edited_by_member_key', jsonb_build_object('last_edited_by_member_key', prueba.r('ref' || coalesce(p_editor, p_quien))),
                       'edited_at', jsonb_build_object('edited_at', '2026-12-18T10:00:00Z')),
    (select jsonb_object_agg(u, v_h) from unnest(array['gmoney','expense_description','split_type','last_edited_by_member_key','edited_at']) u),
    v_shares, prueba.r('K'), v_h);
end $$;
grant execute on function prueba.editar(text, numeric, jsonb, text, text) to yala_web;
set role yala_web;
select prueba.como(prueba.r('B'));
select prueba.falla($$select prueba.editar('B', 100, '[{"id":"0f8e2c1a-0011-4222-8333-444455556666","k":"A","a":50},{"id":"0f8e2c1a-0012-4222-8333-444455556666","k":"B","a":40}]')$$,
                    'yala_bad_request', 'editar: las cuotas tienen que sumar el importe');
select prueba.falla($$select prueba.editar('B', 90, '[{"id":"0f8e2c1a-0001-4222-8333-444455556666","k":"A","a":45},{"id":"0f8e2c1a-0012-4222-8333-444455556666","k":"B","a":45}]')$$,
                    'yala_bad_request', 'editar: una cuota con id ya usado');
select prueba.falla($$select prueba.editar('B', 90, '[{"id":"0f8e2c1a-0011-4222-8333-444455556666","k":"A","a":45},{"id":"0f8e2c1a-0012-4222-8333-444455556666","k":"D","a":45}]')$$,
                    'yala_bad_request', 'editar: una cuota para quien aún no es miembro');
select prueba.falla($$select prueba.editar('B', 90, '[{"id":"0f8e2c1a-0011-4222-8333-444455556666","k":"A","a":90}]', null, 'A')$$,
                    'yala_bad_request', 'editar: firmar la edición con otro nombre');
select prueba.falla($$select prueba.editar('B', 90, '[{"id":"0f8e2c1a-0011-4222-8333-444455556666","k":"A","a":90}]', '2020-01-01T00:00:00.000Z-0000-aaaaaaaaaaaaaaaa')$$,
                    'yala_conflict', 'editar: un reloj viejo aborta TODO');
select prueba.editar('B', 100, '[{"id":"0f8e2c1a-0021-4222-8333-444455556666","k":"A","a":33.34},{"id":"0f8e2c1a-0022-4222-8333-444455556666","k":"B","a":33.33},{"id":"0f8e2c1a-0023-4222-8333-444455556666","k":"C","a":33.33}]');
reset role;
select prueba.ok(count(*) = 3 and sum(extensions.pgp_sym_decrypt(s.amount, prueba.r('K'))::numeric) = 100,
                 'editar: tres cuotas vivas que suman 100')
  from public.split_shares s where s.group_id = prueba.r('G') and s.expense_id = prueba.r('E')::uuid and not s.deleted;
select prueba.ok(count(*) = 2, 'editar: las dos cuotas de antes quedan borradas (también tras el intento que abortó)')
  from public.split_shares s where s.group_id = prueba.r('G') and s.expense_id = prueba.r('E')::uuid and s.deleted;
select prueba.ok(extensions.pgp_sym_decrypt(e.amount, prueba.r('K'))::numeric = 100 and e.last_edited_by_member_key = prueba.r('refB')
                 and extensions.pgp_sym_decrypt(e.expense_description, prueba.r('K')) = 'Cena con postre'
                 and e.paid_by_member_key = prueba.r('refA'), 'editar: el gasto, con quién lo editó y quién pagó intacto')
  from public.split_expenses e where e.group_id = prueba.r('G') and e.sync_id = prueba.r('E')::uuid;

-- ─── 4 · Borrar gastos y pagos ───────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como(prueba.r('B'));
select public.web_add_group_settlement(prueba.r('G'), prueba.r('S')::uuid,
  jsonb_build_object('smoney', jsonb_build_object('amount', 33.33, 'currency_code', 'PEN'),
                     'from_member_key', jsonb_build_object('from_member_key', prueba.r('refB')),
                     'to_member_key', jsonb_build_object('to_member_key', prueba.r('refA')),
                     'date', jsonb_build_object('date', '2026-12-11T10:00:00Z'),
                     'is_confirmed', jsonb_build_object('is_confirmed', true)),
  (select jsonb_object_agg(u, prueba.h()) from unnest(array['smoney','from_member_key','to_member_key','date','is_confirmed']) u),
  prueba.r('K'), prueba.h());
select prueba.falla(format('select public.web_delete_group_expense(%L, %L, %L)', prueba.r('G'), prueba.r('E'), prueba.h()),
                    'yala_expense_locked', 'borrar: un pago confirmado posterior bloquea el gasto (regla de la app)');
select prueba.como(prueba.r('C'));
select public.web_delete_group_settlement(prueba.r('G'), prueba.r('S')::uuid, prueba.h());
select public.web_delete_group_expense(prueba.r('G'), prueba.r('E')::uuid, prueba.h());
select prueba.falla(format('select public.web_delete_group_expense(%L, %L, %L)', prueba.r('G'), prueba.r('E'), prueba.h()),
                    'yala_not_found', 'borrar: un gasto ya borrado');
reset role;
select prueba.ok(s.deleted, 'borrar: el pago') from public.split_settlements s where s.sync_id = prueba.r('S')::uuid;
select prueba.ok(e.deleted, 'borrar: el gasto') from public.split_expenses e where e.sync_id = prueba.r('E')::uuid;
select prueba.ok(count(*) = 0, 'borrar: sin cuotas vivas del gasto borrado')
  from public.split_shares s where s.expense_id = prueba.r('E')::uuid and not s.deleted;

-- ─── 5 · Miembros ────────────────────────────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como(prueba.r('B'));
select prueba.falla(format('select public.web_approve_group_member(%L, %L)', prueba.r('G'), prueba.r('D')), 'yala_not_authorized',
                    'miembros: quien no administra no aprueba');
select public.web_update_group_member_name(prueba.r('G'), 'Betito', prueba.r('K'));
select prueba.como(prueba.r('A'));
select public.web_approve_group_member(prueba.r('G'), prueba.r('D'));
select public.web_remove_group_member(prueba.r('G'), prueba.r('C'));
select prueba.falla(format('select public.web_remove_group_member(%L, %L)', prueba.r('G'), prueba.r('A')), 'yala_cannot_remove_owner',
                    'miembros: al dueño no se lo quita');
reset role;
select prueba.ok(string_agg(m.member_key || '=' || m.status, ',' order by m.member_key)
                 = format('%s=active,%s=active,%s=removed,%s=active', prueba.r('A'), prueba.r('B'), prueba.r('C'), prueba.r('D')),
                 'miembros: aprobada Dani y quitada Caro')
  from public.group_members m where m.group_id = prueba.r('G');
select prueba.ok(extensions.pgp_sym_decrypt(m.display_name, prueba.r('K')) = 'Betito', 'miembros: Beto cambió su nombre')
  from public.group_members m where m.group_id = prueba.r('G') and m.member_key = prueba.r('B');

-- ─── 6 · Enlaces ─────────────────────────────────────────────────────────────────────────────────────────────────
insert into public.group_invites (token, group_id, created_by, created_at, expires_at, revoked, uses, max_uses) values
  ('00000000000000000000000000000001', prueba.r('G'), prueba.r('A')::uuid, now(), now() + interval '7 days', false, 2, 20),
  ('00000000000000000000000000000002', prueba.r('G'), prueba.r('A')::uuid, now(), now() - interval '1 day', false, 0, null),
  ('00000000000000000000000000000003', prueba.r('G'), prueba.r('A')::uuid, now(), null, true, 0, null),
  ('00000000000000000000000000000004', 'SplitGroup-otro', prueba.r('A')::uuid, now(), null, false, 0, null);
set role yala_web;
select prueba.como(prueba.r('A'));
select prueba.ok(jsonb_array_length(l) = 1 and l -> 0 ->> 'token' = '00000000000000000000000000000001'
                 and (l -> 0 ->> 'uses')::int = 2, 'enlaces: solo los vivos del grupo')
  from (select public.web_list_group_invites(prueba.r('G')) l) x;
select prueba.falla(format('select public.web_revoke_group_invite(%L, %L)', prueba.r('G'), '00000000000000000000000000000004'),
                    'yala_invalid_invite', 'enlaces: no se revoca el de otro grupo');
select public.web_revoke_group_invite(prueba.r('G'), '00000000000000000000000000000001');
select prueba.como(prueba.r('B'));
select prueba.falla(format('select public.web_list_group_invites(%L)', prueba.r('G')), 'yala_not_authorized', 'enlaces: solo un admin los ve');
reset role;
select prueba.ok(i.revoked, 'enlaces: revocado') from public.group_invites i where i.token = '00000000000000000000000000000001';

-- ─── 7 · Archivar, desarchivar y salir ───────────────────────────────────────────────────────────────────────────
set role yala_web;
select prueba.como(prueba.r('A'));
select public.web_update_group(prueba.r('G'), '{"is_archived":{"is_archived":true}}', jsonb_build_object('is_archived', prueba.h()), prueba.r('K'), prueba.h());
select prueba.falla(format('select public.web_update_group(%L, %L, %L, %L, %L)', prueba.r('G'), '{"name":{"name":"Otro"}}',
                    jsonb_build_object('name', prueba.h()), prueba.r('K'), prueba.h()), 'yala_group_archived', 'archivado: no se renombra');
select prueba.falla(format('select public.web_delete_group_settlement(%L, %L, %L)', prueba.r('G'), prueba.r('S'), prueba.h()),
                    'yala_not_authorized', 'archivado: no se borra nada');
select public.web_update_group(prueba.r('G'), '{"is_archived":{"is_archived":false}}', jsonb_build_object('is_archived', prueba.h()), prueba.r('K'), prueba.h());
select prueba.falla(format('select public.web_leave_group(%L)', prueba.r('G')), 'yala_owner_cannot_leave', 'salir: el dueño no sale');
select prueba.como(prueba.r('B'));
select public.web_leave_group(prueba.r('G'));
reset role;
select prueba.ok(not g.is_archived, 'archivado: desarchivado') from public.split_groups g where g.group_id = prueba.r('G');
select prueba.ok(m.status = 'left', 'salir: Beto salió') from public.group_members m where m.group_id = prueba.r('G') and m.member_key = prueba.r('B');

-- ─── 8 · Permisos ────────────────────────────────────────────────────────────────────────────────────────────────
select prueba.ok(not has_function_privilege('yala_web', 'public.apply_group_delta(text,text,uuid,text,jsonb,jsonb,text,text,integer)', 'execute'),
                 'permisos: la web no llega a apply_group_delta');
select prueba.ok(not has_function_privilege('yala_web', 'public.create_group(text,text,text,text,text,text,text,text,boolean,boolean,boolean)', 'execute'),
                 'permisos: ni a create_group');
select prueba.ok(not has_function_privilege('yala_mcp_reader', 'public.web_create_group(text,text,text,text,text,text,text)', 'execute')
                 and not has_function_privilege('authenticated', 'public.web_delete_group_expense(text,uuid,text)', 'execute'),
                 'permisos: ni el conector ni el iPhone llegan a web7_02');
set role yala_web;
select prueba.falla($$update public.split_groups set color_hex = '#000000'$$, 'permission denied', 'permisos: sin UPDATE directo');
select prueba.falla($$delete from public.split_expenses$$, 'permission denied', 'permisos: sin DELETE directo');
reset role;
\echo 'casos web7_02: verdes'
