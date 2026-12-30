-- Casos de web9_18 (YAL-859). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web`
-- con los claims de la web; lo escrito se comprueba como `postgres`. Cada fallo sale como «FALLO …».
\pset tuples_only on
\pset format unaligned
create schema prueba;
grant usage on schema prueba to yala_web;
create table prueba.v (k text primary key, v uuid);
create sequence prueba.hs;
create function prueba.r(p_k text) returns uuid language sql stable security definer as $$ select v from prueba.v where k = p_k $$;
create function prueba.h() returns text language sql volatile security definer as
  $$ select to_char(clock_timestamp() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') || '-' || lpad(nextval('prueba.hs')::text, 4, '0') || '-0eb0000000000001' $$;
create function prueba.como(p_quien text, p_cliente text default '03e0f13b-818f-4a93-8e69-701ea6343fda') returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', prueba.r(p_quien), 'role', 'yala_web', 'client_id', p_cliente)::text, false) $$;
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
create function prueba.pref(p_quien text) returns text language sql security definer as $$
  select value from public.user_preferences where user_id = prueba.r(p_quien) and key = 'secondaryCurrencies' $$;
-- Lo que queda de una persona en cualquier tabla: 0 tras eliminar su cuenta.
create function prueba.queda(p_quien text) returns bigint language sql security definer as $$
  select (select count(*) from auth.users where id = prueba.r(p_quien)) + (select count(*) from public.profiles where id = prueba.r(p_quien))
    + (select count(*) from public.accounts where user_id = prueba.r(p_quien)) + (select count(*) from public.tx_items where user_id = prueba.r(p_quien))
    + (select count(*) from public.user_preferences where user_id = prueba.r(p_quien)) + (select count(*) from public.group_members where user_id = prueba.r(p_quien))
    + (select count(*) from public.push_tokens where user_id = prueba.r(p_quien)) $$;
create function prueba.nombre(p_grupo text, p_clave text) returns text language sql security definer set search_path = public, extensions as $$
  select pgp_sym_decrypt(display_name, 'llave') || ' · ' || status || ' · ' || coalesce(role, '') from group_members where group_id = p_grupo and member_key = p_clave $$;
create function prueba.dueno(p_grupo text) returns uuid language sql security definer as $$ select owner_user_id from public.split_groups where group_id = p_grupo $$;
grant execute on all functions in schema prueba to yala_web;

insert into prueba.v values
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('G', 'aaaaaaaa-0000-4000-8000-000000000003'),
  ('NADA', 'aaaaaaaa-0000-4000-8000-000000000004'), ('VUELVE', 'aaaaaaaa-0000-4000-8000-000000000005'), ('VOLVIO', 'aaaaaaaa-0000-4000-8000-000000000006');
insert into auth.users (id) select v from prueba.v;
insert into public.profiles (id, kind) select v, case when k = 'G' then 'groups_only' else 'complete' end from prueba.v where k <> 'NADA';
update public.profiles set reverse_in_progress = true, migration_updated_at = now() - interval '10 minutes' where id = prueba.r('VUELVE');
update public.profiles set reverse_frozen_at = now() where id = prueba.r('VOLVIO');
insert into public.accounts (user_id, sync_id, name, currency_code, hlc) select v, gen_random_uuid(), 'Efectivo ' || k, 'PEN', prueba.h() from prueba.v where k <> 'NADA';
insert into public.tx_items (user_id, sync_id, amount, currency_code, hlc) select v, gen_random_uuid(), -10, 'PEN', prueba.h() from prueba.v where k in ('A', 'B');
insert into public.user_preferences (user_id, key, value, hlc) select v, 'defaultCurrencyCode', 'PEN', prueba.h() from prueba.v where k in ('A', 'B', 'VOLVIO');
-- Un grupo de A con B, otro de B con A, y un aviso registrado de cada uno.
insert into public.split_groups (group_id, name, owner_user_id, hlc) values
  ('grupo-de-a', extensions.pgp_sym_encrypt('Casa', 'llave'), prueba.r('A'), prueba.h()), ('grupo-de-b', extensions.pgp_sym_encrypt('Viaje', 'llave'), prueba.r('B'), prueba.h());
insert into public.group_members (group_id, member_key, user_id, display_name, role, status, joined_at, hlc)
  select g, lower(k), prueba.r(k), extensions.pgp_sym_encrypt('Persona ' || k, 'llave'), case when right(g, 1) = lower(k) then 'admin' else 'member' end, 'active', now(), prueba.h()
    from unnest(array['grupo-de-a', 'grupo-de-b']) g, unnest(array['A', 'B']) k;
insert into public.push_tokens (user_id, device_token) select v, 'tok-' || k from prueba.v where k in ('A', 'B');
-- Una foto de logo de cada uno.
insert into storage.buckets values ('scheduled-payment-logos'), ('otro');
insert into storage.objects (bucket_id, name) values ('scheduled-payment-logos', prueba.r('A') || '/a.jpg'), ('scheduled-payment-logos', prueba.r('B') || '/b.jpg'), ('otro', prueba.r('A') || '/x.jpg');

set role yala_web;
-- ── Secundarias ──
select prueba.como('A');
select prueba.ok((public.web_set_secondary_currencies('USD,EUR', prueba.h()) ->> 'applied')::boolean and prueba.pref('A') = 'USD,EUR', 'se guardan dos, en su orden');
select prueba.ok((public.web_set_secondary_currencies('EUR', prueba.h()) ->> 'applied')::boolean and prueba.pref('A') = 'EUR', 'se quita una');
select prueba.ok((public.web_set_secondary_currencies('', prueba.h()) ->> 'applied')::boolean and prueba.pref('A') = '', 'se quitan todas');
select prueba.ok(not (public.web_set_secondary_currencies('BRL', '2020-01-01T00:00:00.000Z-0000-0eb0000000000001') ->> 'applied')::boolean and prueba.pref('A') = '', 'pierde ante lo que el iPhone escribió después');
select prueba.falla(format($$select public.web_set_secondary_currencies('USD,EUR,BRL', %L)$$, prueba.h()), 'yala_bad_request', 'tres no');
select prueba.falla(format($$select public.web_set_secondary_currencies('USD,USD', %L)$$, prueba.h()), 'yala_bad_request', 'repetida no');
select prueba.falla(format($$select public.web_set_secondary_currencies('USD,PEN', %L)$$, prueba.h()), 'yala_bad_request', 'la principal no');
select prueba.falla(format($$select public.web_set_secondary_currencies('usd', %L)$$, prueba.h()), 'yala_bad_request', 'minúsculas no');
select prueba.falla(format($$select public.web_set_secondary_currencies(E'USD\n', %L)$$, prueba.h()), 'yala_bad_request', 'un salto de línea no');
select prueba.falla(format($$select public.web_set_secondary_currencies(null, %L)$$, prueba.h()), 'yala_bad_request', 'nulo no');
select prueba.falla($$select public.web_set_secondary_currencies('USD', 'ayer')$$, 'yala_bad_request', 'un reloj que no lo es, no');
select prueba.como('VOLVIO');
select prueba.falla(format($$select public.web_set_secondary_currencies('USD', %L)$$, prueba.h()), 'yala_', 'una cuenta que volvió a iCloud no escribe');
select prueba.como('A', 'otro-cliente');
select prueba.falla(format($$select public.web_set_secondary_currencies('USD', %L)$$, prueba.h()), 'yala_not_authorized', 'otro cliente no escribe');
-- ── Las fotos: solo la carpeta de uno ──
select prueba.como('A');
select prueba.ok((select string_agg(name, ',') from storage.objects) = prueba.r('A') || '/a.jpg', 've solo la suya, y solo del bucket de logos');
-- ── Eliminar la cuenta: a quién no ──
select prueba.falla($$select public.web_delete_account('')$$, 'yala_bad_request', 'sin llave no se borra');
select prueba.falla($$select public.web_delete_account(null)$$, 'yala_bad_request', 'llave nula tampoco');
select prueba.falla($$select public.delete_personal_account()$$, 'permission denied', 'la función del iPhone no se llama suelta');
select prueba.falla($$select public.groups_forget_user('llave')$$, 'permission denied', 'ni la de Grupos');
select prueba.como('A', 'otro-cliente');
select prueba.falla($$select public.web_delete_account('llave')$$, 'yala_not_authorized', 'otro cliente no borra');
select prueba.como('VUELVE');
select prueba.falla($$select public.web_delete_account('llave')$$, 'yala_conflict', 'con una vuelta a iCloud en curso, no');
select prueba.ok(prueba.queda('VUELVE') > 0, 'y no borró nada');
-- ── Eliminar la cuenta de A, dueña de un grupo y miembro de otro ──
select prueba.como('A');
select prueba.ok((public.web_delete_account('llave') ->> 'deleted')::boolean, 'A elimina su cuenta');
select prueba.ok(prueba.queda('A') = 0, 'de A no queda nada');
select prueba.ok(prueba.dueno('grupo-de-a') = prueba.r('B') and prueba.nombre('grupo-de-a', 'b') = 'Persona B · active · admin', 'su grupo pasa a B, que lo administra');
select prueba.ok(prueba.nombre('grupo-de-a', 'a') like '__deleted_user__ · removed%' and prueba.nombre('grupo-de-b', 'a') like '__deleted_user__ · removed%', 'su nombre queda como usuario eliminado');
select prueba.ok(prueba.queda('B') = 8, 'lo de B sigue entero');
select prueba.ok((public.web_delete_account('llave') ->> 'deleted')::boolean, 'repetirlo no falla: ya no hay nada');
delete from storage.objects where bucket_id = 'scheduled-payment-logos';
reset role;
select prueba.ok((select string_agg(name, ',' order by name) from storage.objects) = prueba.r('A') || '/x.jpg,' || prueba.r('B') || '/b.jpg', 'el mismo token borra solo su foto, también después de eliminar la cuenta');
set role yala_web;
-- ── Los demás casos ──
select prueba.como('G');
select prueba.ok((public.web_delete_account('llave') ->> 'deleted')::boolean and prueba.queda('G') = 0, 'una cuenta solo de Grupos también');
select prueba.como('NADA');
select prueba.ok((public.web_delete_account('llave') ->> 'deleted')::boolean and prueba.queda('NADA') = 0, 'una sin terminar de crear también');
select prueba.como('VOLVIO');
select prueba.ok((public.web_delete_account('llave') ->> 'deleted')::boolean and prueba.queda('VOLVIO') = 0, 'y una que ya volvió a iCloud');
reset role;
update public.profiles set migration_updated_at = now() - interval '2 hours' where id = prueba.r('VUELVE');
set role yala_web;
select prueba.como('VUELVE');
select prueba.ok((public.web_delete_account('llave') ->> 'deleted')::boolean and prueba.queda('VUELVE') = 0, 'un traspaso abandonado hace dos horas no la bloquea');
-- ── A medias no se queda: si el borrado personal falla, los grupos siguen como estaban ──
reset role;
create function prueba.rompe() returns trigger language plpgsql as $$ begin raise exception 'roto'; end $$;
create trigger rompe before delete on public.tags for each statement execute function prueba.rompe();
set role yala_web;
select prueba.como('B');
select prueba.falla($$select public.web_delete_account('llave')$$, 'roto', 'el borrado de B falla a la mitad');
select prueba.ok(prueba.queda('B') = 8 and prueba.nombre('grupo-de-b', 'b') = 'Persona B · active · admin', 'y B sigue entero, también en sus grupos');
reset role;
select 'casos web9_18: verdes';
