-- web9_22_paridad_presupuestos (2026-12-30, YAL-870, las alertas de presupuesto desde la web: PRE-07 — staging primero)
--
-- QUÉ GANA LA PERSONA. Un presupuesto creado en la web con alertas avisa. El iPhone solo las manda si, además de las del presupuesto,
-- está encendido «Alertas de presupuesto» en Notificaciones, que nace apagado. La app lo enciende al crear uno con alertas; con esto, la
-- web también, y lo puede encender o apagar en Ajustes.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`: `web_set_budget_alerts(p_on, p_hlc)`. Guarda `budgetAlertsEnabled`
-- («true» o «false») por `apply_pref`, el mismo LWW del iPhone. Devuelve `{applied: bool}`: `false` si perdió ante algo posterior.
-- Va aparte de `web_pref_keys()` a propósito, como web9_20: varias migraciones la redefinen, y así el orden entre ellas da igual.
-- Los porcentajes y la estrella de cada presupuesto no la necesitan: ya se escriben con `web_upsert_budget` (web6_01).
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: el presupuesto se
-- guarda con sus alertas y la página dice que falta encenderlas en el iPhone. Exige web3_01, web3_02 y web6_01. No redefine nada de
-- nadie. Idempotente. Marcha atrás: web9_22_paridad_presupuestos_rollback.sql.

do $$
begin
  if to_regprocedure('public.yala_is_web_reader()') is null
     or not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_22: falta web3_01 o web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_22: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_22: falta apply_pref. No se toca.';
  end if;
end $$;

create or replace function public.web_set_budget_alerts(p_on boolean, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
begin
  if v_uid is null or p_on is null
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return jsonb_build_object('applied',
    coalesce((public.apply_pref('budgetAlertsEnabled', case when p_on then 'true' else 'false' end, p_hlc) ->> 'applied')::boolean, false));
end;
$$;

revoke execute on function public.web_set_budget_alerts(boolean, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_budget_alerts(boolean, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════════
do $verify$
declare
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok
    from pg_proc p where p.oid = to_regprocedure('public.web_set_budget_alerts(boolean,text)');
  if not coalesce(v_ok, false) then
    raise exception 'web9_22 verify: web_set_budget_alerts falta o no es SECURITY DEFINER con search_path fijo';
  end if;
  if not has_function_privilege('yala_web', 'public.web_set_budget_alerts(boolean,text)', 'EXECUTE') then
    raise exception 'web9_22 verify: yala_web no puede ejecutar web_set_budget_alerts';
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, 'public.web_set_budget_alerts(boolean,text)', 'EXECUTE') then
      raise exception 'web9_22 verify: % puede ejecutar web_set_budget_alerts', v_role;
    end if;
  end loop;
  raise notice 'web9_22 OK · las alertas de presupuesto, solo para yala_web';
end $verify$;
