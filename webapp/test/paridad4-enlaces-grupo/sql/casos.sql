-- Casos de web9_33 (YAL-892). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como
-- `authenticated` con el JWT del iPhone, igual que las reenvía el gateway.
\pset tuples_only on
\pset format unaligned
create schema prueba;
grant usage on schema prueba to authenticated, anon;
create table prueba.v (k text primary key, v text);
create function prueba.r(p_k text) returns text language sql stable security definer as $$ select v from prueba.v where k = p_k $$;
create function prueba.como(p_quien text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_quien is null then '' else jsonb_build_object('sub', prueba.r(p_quien), 'role', 'authenticated')::text end, false) $$;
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
  ('G', 'SplitGroup-0F8E2C1A-1111-4222-8333-444455556666'), ('G2', 'SplitGroup-0F8E2C1A-2222-4222-8333-444455556666'),
  ('T1', repeat('a', 32)), ('T2', repeat('b', 32)), ('T3', repeat('c', 32)), ('T4', repeat('d', 32)), ('T5', repeat('e', 32)), ('T6', repeat('f', 32));
insert into auth.users (id) select v::uuid from prueba.v where k in ('A', 'B', 'C');

-- A crea los dos grupos y B entra al primero como miembro normal. C no está en ninguno.
set role authenticated;
select prueba.como('A');
select public.create_group(prueba.r('G'), 'Viaje', 'PEN', 'airplane', '#8B5CF6', 'Ana', 'equal', 'clave-de-prueba', true, false, false);
select public.create_group(prueba.r('G2'), 'Piso', 'PEN', 'house', '#8B5CF6', 'Ana', 'equal', 'clave-de-prueba', true, false, false);
reset role;
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, hlc)
  values (prueba.r('G'), 'b-en-g', prueba.r('B')::uuid, extensions.pgp_sym_encrypt('Beto', 'clave-de-prueba'), 'member', 'active', '2026-12-31T00:00:00.000Z-0001-0000000000000001');
insert into public.group_invites (token, group_id, created_at, expires_at, revoked, uses, max_uses) values
  (prueba.r('T1'), prueba.r('G'), now() - interval '2 days', now() + interval '5 days', false, 2, null),
  (prueba.r('T2'), prueba.r('G'), now() - interval '1 day', null, false, 0, 1),
  (prueba.r('T3'), prueba.r('G'), now() - interval '9 days', now() - interval '2 days', false, 0, null),
  (prueba.r('T4'), prueba.r('G'), now(), now() + interval '7 days', true, 0, null),
  (prueba.r('T5'), prueba.r('G'), now(), now() + interval '7 days', false, 1, 1),
  (prueba.r('T6'), prueba.r('G2'), now(), now() + interval '7 days', false, 0, null);

set role authenticated;
-- Los vivos, del más nuevo al más viejo; ni el caducado, ni el revocado, ni el gastado, ni el de otro grupo.
select prueba.como('A');
select prueba.ok((select string_agg(e ->> 'token', ',' order by n) from jsonb_array_elements(public.list_group_invites(prueba.r('G'))) with ordinality t(e, n))
  = prueba.r('T2') || ',' || prueba.r('T1'), 'los enlaces vivos del grupo, en orden');
select prueba.ok((public.list_group_invites(prueba.r('G')) -> 1 ->> 'uses')::int = 2 and public.list_group_invites(prueba.r('G')) -> 1 -> 'max_uses' = 'null'::jsonb,
  'usos, y sin tope cuando no lo tiene');
select prueba.ok(public.list_group_invites(prueba.r('G')) -> 0 -> 'expires_at' = 'null'::jsonb, 'un enlace que no caduca');
select prueba.ok((select array_agg(k order by k) from jsonb_object_keys(public.list_group_invites(prueba.r('G')) -> 0) k)
  = array['created_at', 'expires_at', 'max_uses', 'token', 'uses'], 'nada más que esas cinco cosas');
-- Revocar con la función de siempre lo saca de la lista.
select public.revoke_invite(prueba.r('T1'));
select prueba.ok(jsonb_array_length(public.list_group_invites(prueba.r('G'))) = 1, 'el revocado ya no sale');
select public.revoke_invite(prueba.r('T2'));
select prueba.ok(public.list_group_invites(prueba.r('G')) = '[]'::jsonb, 'sin enlaces, lista vacía');
-- Quien no administra, quien no está y quien no entró.
select prueba.como('B');
select prueba.falla($$ select public.list_group_invites(prueba.r('G')) $$, 'yala_not_authorized', 'un miembro que no administra');
select prueba.como('C');
select prueba.falla($$ select public.list_group_invites(prueba.r('G')) $$, 'yala_not_authorized', 'alguien de fuera');
select prueba.falla($$ select public.list_group_invites('SplitGroup-no-existe') $$, 'yala_not_authorized', 'un grupo que no existe responde igual');
select prueba.falla($$ select public.list_group_invites(null) $$, 'yala_not_authorized', 'sin grupo');
select prueba.como(null);
select prueba.falla($$ select public.list_group_invites(prueba.r('G')) $$, 'yala_not_authorized', 'sin sesión');
reset role;
-- Un administrador que salió del grupo.
update public.group_members set status = 'left' where group_id = prueba.r('G2');
set role authenticated;
select prueba.como('A');
select prueba.falla($$ select public.list_group_invites(prueba.r('G2')) $$, 'yala_not_authorized', 'un administrador que ya salió');
reset role;
set role anon;
select prueba.falla($$ select public.list_group_invites('x') $$, 'permission denied', 'anon no la puede llamar');
reset role;
select 'casos web9_33: verdes';
