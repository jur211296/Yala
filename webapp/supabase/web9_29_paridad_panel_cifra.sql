-- web9_29_paridad_panel_cifra (2026-12-30, YAL-881, la cifra grande y las tarjetas de Distribución — staging primero)
--
-- QUÉ GANA LA PERSONA. Elige en la web qué cifra ve en grande («Tu saldo hoy», «Tu dinero hoy» o «Te queda») y qué tarjetas de
-- Distribución salen en su Panel, y su iPhone lo recibe.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`: `web_set_panel_pref(p_key, p_value, p_hlc)` guarda una de tres
-- preferencias por `apply_pref`, el mismo LWW del iPhone:
--   · `cifraGrande.elegida`: «saldo», «dinero» o «queda» (`CifraGrande` en la app).
--   · `panelDistribucionOrder` y `panelDistribucionHidden`: los siete widgets de la sección por su `rawValue`, separados por coma y sin
--     repetir. "" también es un valor: nada oculto.
-- Va aparte de `web_pref_keys()` a propósito, como web9_18, web9_22, web9_24 y web9_25: el orden entre las migraciones da igual.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: respeta lo que suba el
-- iPhone y, al cambiarlo, dice que todavía no está disponible. Exige web3_02 y web6_01. No redefine nada de nadie. Idempotente.
-- Marcha atrás: web9_29_paridad_panel_cifra_rollback.sql.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_29: falta web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_29: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_29: falta apply_pref. No se toca.';
  end if;
end $$;

create or replace function public.web_set_panel_pref(p_key text, p_value text, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  c_widgets constant text := '(categorias_torta|subcategorias_torta|gastos_por_naturaleza|gasto_del_mes|categorias_principales|subcategorias_principales|distribucion_por_etiquetas)';
  v_ok boolean;
  v_list text[];
begin
  perform public.web_personal_write_guard();
  v_ok := case
    when p_value is null then false
    when p_key = 'cifraGrande.elegida' then p_value in ('saldo', 'dinero', 'queda')
    when p_key in ('panelDistribucionOrder', 'panelDistribucionHidden') then
      length(p_value) <= 400 and p_value ~ ('^(' || c_widgets || '(,' || c_widgets || ')*)?$')
    else false
  end;
  if v_ok is distinct from true
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_list := string_to_array(p_value, ',');
  if cardinality(v_list) <> (select count(distinct x) from unnest(v_list) x) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref(p_key, p_value, p_hlc);
end;
$$;

revoke execute on function public.web_set_panel_pref(text, text, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_panel_pref(text, text, text) to yala_web;

-- Verificación: aborta si algo no es lo esperado.
do $verify$
declare
  v_sig constant text := 'public.web_set_panel_pref(text,text,text)';
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
  if not coalesce(v_ok, false) or not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
    raise exception 'web9_29 verify: % falta, no es SECURITY DEFINER o yala_web no puede ejecutarla', v_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, v_sig, 'EXECUTE') then
      raise exception 'web9_29 verify: % puede ejecutar %', v_role, v_sig;
    end if;
  end loop;
  raise notice 'web9_29 OK · la cifra grande y las tarjetas de Distribución, solo para yala_web';
end $verify$;
