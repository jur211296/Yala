-- Casos de web9_29 (YAL-881). Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase. Las llamadas van como `yala_web` con
-- los claims de la web; lo escrito se comprueba como `postgres`. Cada fallo sale como «FALLO …».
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
create function prueba.pref(p_quien text, p_clave text) returns text language sql security definer as $$
  select value from public.user_preferences where user_id = prueba.r(p_quien) and key = p_clave $$;
create function prueba.filas(p_quien text) returns bigint language sql security definer as $$
  select count(*) from public.user_preferences where user_id = prueba.r(p_quien) $$;
grant execute on all functions in schema prueba to yala_web;

insert into prueba.v values
  ('A', 'aaaaaaaa-0000-4000-8000-000000000001'), ('B', 'aaaaaaaa-0000-4000-8000-000000000002'), ('G', 'aaaaaaaa-0000-4000-8000-000000000003');
insert into auth.users (id) select v from prueba.v;
insert into public.profiles (id, kind) select v, case when k = 'G' then 'groups_only' else 'complete' end from prueba.v;
insert into public.user_preferences (user_id, key, value, hlc) values
  (prueba.r('B'), 'cifraGrande.elegida', 'dinero', prueba.h()), (prueba.r('A'), 'panelSectionsHidden', 'tools', prueba.h());

set role yala_web;
select prueba.como('A');
-- La cifra: se guarda, se cambia y solo toca lo suyo.
select prueba.ok((public.web_set_panel_pref('cifraGrande.elegida', 'queda', prueba.h()) ->> 'applied')::boolean, 'elegir la cifra');
select prueba.ok(prueba.pref('A', 'cifraGrande.elegida') = 'queda', 'con el texto de la app');
select prueba.ok((public.web_set_panel_pref('cifraGrande.elegida', 'saldo', prueba.h()) ->> 'applied')::boolean, 'cambiarla');
select prueba.ok(prueba.pref('A', 'cifraGrande.elegida') = 'saldo', 'queda la última');
select prueba.ok(prueba.pref('B', 'cifraGrande.elegida') = 'dinero', 'la de otra persona no se toca');
select prueba.ok(not (public.web_set_panel_pref('cifraGrande.elegida', 'dinero', '2020-01-01T00:00:00.000Z-0000-0eb0000000000001') ->> 'applied')::boolean, 'manda el cambio más nuevo');
select prueba.ok(prueba.pref('A', 'cifraGrande.elegida') = 'saldo', 'y no se pierde');
-- Las tarjetas de Distribución.
select prueba.ok((public.web_set_panel_pref('panelDistribucionHidden', 'distribucion_por_etiquetas', prueba.h()) ->> 'applied')::boolean, 'quitar Etiquetas');
select prueba.ok(prueba.pref('A', 'panelDistribucionHidden') = 'distribucion_por_etiquetas', 'con el nombre del iPhone');
select prueba.ok((public.web_set_panel_pref('panelDistribucionHidden', '', prueba.h()) ->> 'applied')::boolean, 'nada oculto también es un valor');
select prueba.ok(prueba.pref('A', 'panelDistribucionHidden') = '', 'y se guarda vacío');
select prueba.ok((public.web_set_panel_pref('panelDistribucionOrder', 'gasto_del_mes,categorias_torta,categorias_principales,subcategorias_torta,subcategorias_principales,gastos_por_naturaleza,distribucion_por_etiquetas', prueba.h()) ->> 'applied')::boolean, 'las siete en otro orden');
select prueba.ok(prueba.pref('A', 'panelSectionsHidden') = 'tools', 'las secciones no se mueven');
-- Lo que la app no entendería.
select prueba.falla($q$select public.web_set_panel_pref('cifraGrande.elegida', 'patrimonio', prueba.h())$q$, 'yala_bad_request', 'una cifra que no existe');
select prueba.falla($q$select public.web_set_panel_pref('cifraGrande.elegida', '', prueba.h())$q$, 'yala_bad_request', 'ninguna cifra');
select prueba.falla($q$select public.web_set_panel_pref('cifraGrande.elegida', null, prueba.h())$q$, 'yala_bad_request', 'nulo');
select prueba.falla($q$select public.web_set_panel_pref('panelDistribucionHidden', 'tagsPie', prueba.h())$q$, 'yala_bad_request', 'el nombre de Swift');
select prueba.falla($q$select public.web_set_panel_pref('panelDistribucionOrder', 'gasto_del_mes,gasto_del_mes', prueba.h())$q$, 'yala_bad_request', 'uno repetido');
select prueba.falla($q$select public.web_set_panel_pref('panelDistribucionOrder', 'gasto_del_mes,', prueba.h())$q$, 'yala_bad_request', 'uno vacío');
select prueba.falla($q$select public.web_set_panel_pref('defaultCurrencyCode', 'saldo', prueba.h())$q$, 'yala_bad_request', 'otra preferencia');
select prueba.falla($q$select public.web_set_panel_pref(null, 'saldo', prueba.h())$q$, 'yala_bad_request', 'sin clave');
select prueba.falla($q$select public.web_set_panel_pref('cifraGrande.elegida', 'saldo', 'ayer')$q$, 'yala_bad_request', 'una marca de tiempo que no es');
-- Quién puede.
select prueba.como('G');
select prueba.falla($q$select public.web_set_panel_pref('cifraGrande.elegida', 'queda', prueba.h())$q$, 'yala_', 'una cuenta solo de Grupos');
select prueba.como('A', '00000000-0000-4000-8000-000000000000');
select prueba.falla($q$select public.web_set_panel_pref('cifraGrande.elegida', 'queda', prueba.h())$q$, 'yala_', 'otro cliente');
reset role;
select prueba.ok(prueba.pref('A', 'cifraGrande.elegida') = 'saldo', 'nada de lo rechazado se guardó');
\echo casos web9_29: verdes
