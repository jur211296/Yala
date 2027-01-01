-- web9_31_paridad_apariencia (2026-12-31, YAL-883, la Gota, los textos de ayuda, la línea de promedio y el idioma de voz — staging primero)
--
-- QUÉ GANA LA PERSONA. En Ajustes de la web enciende y apaga la Gota sitio por sitio, los «?» de las gráficas y la línea de promedio, y
-- elige en qué idioma dicta. Vale en la web y en su iPhone.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`: `web_set_look_pref(p_key, p_value, p_hlc)` guarda una de siete
-- preferencias por `apply_pref`, el mismo LWW del iPhone:
--   · `averageLineMode`: «0» (ninguna), «1» (una) o «2» (por tramos).
--   · `voiceLanguage`: «system» (el de la app) o uno de los diez de `VoiceLanguage`.
--   · `showWidgetHints`, `mascotaVisible`, `mascotaEnVacios`, `mascotaEnPresupuestos` y `mascotaEnGrupos`: «true» o «false».
-- El tema del iPhone (`temaDeLaApp`) solo se lee: la web no lo cambia. Va aparte de `web_pref_keys()` a propósito, como web9_29: el orden
-- entre las migraciones da igual.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: respeta lo que suba el
-- iPhone, la Gota se sigue ocultando en ese navegador y, al cambiar lo demás, dice que todavía no está disponible. Exige web3_02 y
-- web6_01. No redefine nada de nadie. Idempotente. Marcha atrás: web9_31_paridad_apariencia_rollback.sql.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_31: falta web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_31: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_31: falta apply_pref. No se toca.';
  end if;
end $$;

create or replace function public.web_set_look_pref(p_key text, p_value text, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_ok boolean;
begin
  perform public.web_personal_write_guard();
  v_ok := case
    when p_value is null then false
    when p_key = 'averageLineMode' then p_value in ('0', '1', '2')
    when p_key = 'voiceLanguage' then p_value in ('system', 'es', 'en', 'pt', 'fr', 'de', 'it', 'nl', 'pl', 'ja', 'zh')
    when p_key in ('showWidgetHints', 'mascotaVisible', 'mascotaEnVacios', 'mascotaEnPresupuestos', 'mascotaEnGrupos') then p_value in ('true', 'false')
    else false
  end;
  if v_ok is distinct from true
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref(p_key, p_value, p_hlc);
end;
$$;

revoke execute on function public.web_set_look_pref(text, text, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_look_pref(text, text, text) to yala_web;

-- Verificación: aborta si algo no es lo esperado.
do $verify$
declare
  v_sig constant text := 'public.web_set_look_pref(text,text,text)';
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
  if not coalesce(v_ok, false) or not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
    raise exception 'web9_31 verify: % falta, no es SECURITY DEFINER o yala_web no puede ejecutarla', v_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, v_sig, 'EXECUTE') then
      raise exception 'web9_31 verify: % puede ejecutar %', v_role, v_sig;
    end if;
  end loop;
  raise notice 'web9_31 OK · la Gota, las ayudas, el promedio y la voz, solo para yala_web';
end $verify$;
