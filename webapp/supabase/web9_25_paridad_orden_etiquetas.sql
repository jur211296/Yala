-- web9_25_paridad_orden_etiquetas (2026-12-30, YAL-871, el orden de tus etiquetas — staging primero)
--
-- QUÉ GANA LA PERSONA. En la web ordena sus etiquetas y su iPhone recibe ese orden. Hasta ahora se quedaba en un solo teléfono.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`: `web_set_tags_order(p_names, p_hlc)` guarda `tagsSortOrderNames`, los
-- nombres de las etiquetas activas separados por «|» como los escribe `AppPreferences`, por `apply_pref`, el mismo LWW del iPhone. Va
-- aparte de `web_pref_keys()` a propósito, como web9_18, web9_22 y web9_24: el orden entre las migraciones da igual.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: enseña las etiquetas
-- en el orden del iPhone y, al cambiarlo, dice que todavía no está disponible. Exige web3_02 y web6_01. No redefine nada de nadie.
-- Idempotente. Marcha atrás: web9_25_paridad_orden_etiquetas_rollback.sql.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_25: falta web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_25: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_25: falta apply_pref. No se toca.';
  end if;
end $$;

create or replace function public.web_set_tags_order(p_names text, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  -- Vacío no: la app no aplica una lista vacía. Un nombre vacío en medio tampoco lo entendería.
  if p_names is null or p_names = '' or length(p_names) > 40000 or p_names ~ '[[:cntrl:]]'
     or p_names ~ '(^\||\|\||\|$)'
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref('tagsSortOrderNames', p_names, p_hlc);
end;
$$;

revoke execute on function public.web_set_tags_order(text, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_tags_order(text, text) to yala_web;

-- Verificación: aborta si algo no es lo esperado.
do $verify$
declare
  v_sig constant text := 'public.web_set_tags_order(text,text)';
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
  if not coalesce(v_ok, false) or not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
    raise exception 'web9_25 verify: % falta, no es SECURITY DEFINER o yala_web no puede ejecutarla', v_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, v_sig, 'EXECUTE') then
      raise exception 'web9_25 verify: % puede ejecutar %', v_role, v_sig;
    end if;
  end loop;
  raise notice 'web9_25 OK · el orden de las etiquetas, solo para yala_web';
end $verify$;
