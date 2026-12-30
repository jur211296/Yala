-- G1, con Ana (…01) y Bruno (…02) y una fila de cada tipo; G2, de Carla (…03), del que Ana no es miembro. Entran como dueño
-- de las tablas, con lo cifrado cifrado con la llave de prueba.
begin;
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000000001'), ('00000000-0000-0000-0000-000000000002'), ('00000000-0000-0000-0000-000000000003');
create function pg_temp.c(t text) returns bytea language sql as $$ select extensions.pgp_sym_encrypt(t, 'llave-de-prueba') $$;
create function pg_temp.h() returns text language sql as $$ select '2026-12-01T10:00:00.000Z-0000-aaaaaaaaaaaaaaaa' $$;
insert into public.split_groups (group_id, name, currency_code, owner_user_id, hlc) values
  ('G1', pg_temp.c('Viaje'), 'PEN', '00000000-0000-0000-0000-000000000001', pg_temp.h()),
  ('G2', pg_temp.c('Ajeno'), 'PEN', '00000000-0000-0000-0000-000000000003', pg_temp.h());
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, hlc) values
  ('G1', 'ana', '00000000-0000-0000-0000-000000000001', pg_temp.c('Ana'), 'admin', 'active', now(), pg_temp.h()),
  ('G1', 'bruno', '00000000-0000-0000-0000-000000000002', pg_temp.c('Bruno'), 'member', 'active', now(), pg_temp.h()),
  ('G2', 'carla', '00000000-0000-0000-0000-000000000003', pg_temp.c('Carla'), 'admin', 'active', now(), pg_temp.h());
insert into public.split_expenses (group_id, sync_id, amount, currency_code, expense_description, date, paid_by_member_key, hlc)
  select g, ('00000000-0000-0000-0000-0000000000e' || right(g, 1))::uuid, pg_temp.c('90.0000'), 'PEN', pg_temp.c('Cena'), now(), m, pg_temp.h()
  from (values ('G1', 'ana'), ('G2', 'carla')) v(g, m);
insert into public.split_shares (group_id, sync_id, expense_id, member_key, amount, hlc)
  select g, ('00000000-0000-0000-0000-0000000000a' || right(g, 1))::uuid,
         ('00000000-0000-0000-0000-0000000000e' || right(g, 1))::uuid, m, pg_temp.c('45.0000'), pg_temp.h()
  from (values ('G1', 'bruno'), ('G2', 'carla')) v(g, m);
insert into public.split_settlements (group_id, sync_id, from_member_key, to_member_key, amount, currency_code, date, hlc)
  select g, ('00000000-0000-0000-0000-0000000000b' || right(g, 1))::uuid, m, m, pg_temp.c('10.0000'), 'PEN', now(), pg_temp.h()
  from (values ('G1', 'bruno'), ('G2', 'carla')) v(g, m);
commit;

-- Lo que hace el gateway por cada grupo (`readGroupsForWeb`): su fila de miembro y las cinco funciones, con la sesión de
-- quien pregunta. `p_web`: el token es del cliente de la web (si no, el del conector de IA, que comparte el rol).
create schema prueba;
grant usage on schema prueba to public;
create function prueba.sesion(p_uid text, p_web boolean) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p_uid, false),
         set_config('request.jwt.claims', jsonb_build_object('sub', p_uid,
           'client_id', case when p_web then '03e0f13b-818f-4a93-8e69-701ea6343fda' end)::text, false) $$;
create function prueba.filas(p_grupo text) returns text language sql as $$
  select concat_ws(' ',
    (select count(*) from public.group_members where group_id = p_grupo),
    (select string_agg(name, ',') from public.groups_pull_rows_split_groups(p_grupo, 0, 1000, 'llave-de-prueba')),
    (select string_agg(display_name, ',' order by display_name) from public.groups_pull_rows_group_members(p_grupo, 0, 1000, 'llave-de-prueba')),
    (select string_agg(amount, ',') from public.groups_pull_rows_split_expenses(p_grupo, 0, 1000, 'llave-de-prueba')),
    (select string_agg(amount, ',') from public.groups_pull_rows_split_shares(p_grupo, 0, 1000, 'llave-de-prueba')),
    (select string_agg(amount, ',') from public.groups_pull_rows_split_settlements(p_grupo, 0, 1000, 'llave-de-prueba'))) $$;
create function prueba.espera(p_que text, p_sale text, p_espera text) returns void language plpgsql as $$
begin
  if p_sale is distinct from p_espera then raise exception 'FALLO: % — esperaba «%», salió «%»', p_que, p_espera, p_sale; end if;
end $$;
