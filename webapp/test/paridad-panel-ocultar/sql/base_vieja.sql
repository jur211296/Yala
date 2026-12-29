-- La base de hoy, sin web9_02: lo que la web nueva se encuentra si se despliega antes que la migración.
\set ON_ERROR_STOP on
create function public.t_expect(p_sql text, p_err text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    if sqlerrm like p_err then return; end if;
    raise exception 'FALLO: % → «%» (esperaba «%»)', p_sql, sqlerrm, p_err;
  end;
  raise exception 'FALLO: % no falló (esperaba «%»)', p_sql, p_err;
end $$;
create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end $$;
create function public.t_v(p_key text) returns text language sql security definer as $$
  select value from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111' and key = p_key $$;
insert into auth.users values ('11111111-1111-1111-1111-111111111111'), ('22222222-2222-2222-2222-222222222222');
insert into public.profiles values ('11111111-1111-1111-1111-111111111111', 'complete', null), ('22222222-2222-2222-2222-222222222222', 'complete', now());

select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_web;
select t_expect($$select web_apply_pref('panelPlanificacionHidden', '"presupuestos"', '2026-12-29T10:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('panelTendenciasHidden', '"flujo_efectivo"', '2026-12-29T10:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_ok((web_apply_pref('panelSectionsHidden', '"tools"', '2026-12-29T10:00:00.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'las secciones se guardan sin web9_02');
