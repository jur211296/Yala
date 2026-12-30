-- web9_20_permiso_yala_ia (2026-12-30, YAL-861, el permiso de Yala IA en la cuenta — staging primero)
--
-- QUÉ GANA LA PERSONA. El permiso para usar sus datos con Yala IA es uno solo: si lo quita en el iPhone, la web deja de usar la IA, y si
-- lo da o lo quita en la web, el iPhone lo recibe. También puede elegir en la web el tono y el enfoque de los análisis.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`: `web_set_ai_preferences(p_prefs, p_hlc)`. Guarda una o varias claves
-- de una lista cerrada, por `apply_pref` (el mismo LWW del iPhone), todas en una transacción y con el mismo reloj:
--   · los permisos: `aiDataConsentAccepted` (texto, voz y fotos), `aiChatConsentAccepted` (el chat), `aiInsightsConsentAccepted`
--     (Estadísticas), con «true» o «false»; la versión aceptada de los textos (`aiDataConsentVersion`, `aiInsightsConsentVersion`), y
--     `aiCloudExploreConsent` («accepted» o «declined»), que deja al chat leer todo lo necesario para responder;
--   · `insightsTone` e `insightsFocus`, que el iPhone ya sincroniza.
-- Devuelve `{applied: [...], stale: [...]}`: en `stale` van las que perdieron ante algo escrito después en otro aparato.
-- Va aparte de `web_pref_keys()` a propósito: varias migraciones la redefinen, y así el orden entre ellas da igual. Un permiso, además,
-- no es una preferencia de pantalla: no se guarda por la puerta de las demás.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: el permiso guardado se
-- lee igual, y al darlo o quitarlo dice que todavía no se puede guardar. Exige web3_01, web3_02 y web6_01. No redefine nada de nadie.
-- Idempotente. Marcha atrás: web9_20_permiso_yala_ia_rollback.sql.

do $$
begin
  if to_regprocedure('public.yala_is_web_reader()') is null
     or not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_20: falta web3_01 o web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_20: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_20: falta apply_pref. No se toca.';
  end if;
end $$;

create or replace function public.web_set_ai_preferences(p_prefs jsonb, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_key text;
  v_value text;
  v_type text;
  v_applied text[] := '{}';
  v_stale text[] := '{}';
begin
  if v_uid is null or p_prefs is null or jsonb_typeof(p_prefs) <> 'object' or p_prefs = '{}'::jsonb
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Primero se comprueba todo: o vale entero o no se guarda nada.
  for v_key, v_type in select e.key, jsonb_typeof(e.value) from jsonb_each(p_prefs) e loop
    v_value := p_prefs ->> v_key;
    if v_type <> 'string' or not coalesce(case v_key
         when 'aiDataConsentAccepted' then v_value in ('true', 'false')
         when 'aiChatConsentAccepted' then v_value in ('true', 'false')
         when 'aiInsightsConsentAccepted' then v_value in ('true', 'false')
         when 'aiDataConsentVersion' then v_value ~ '^[0-9]{1,3}$'
         when 'aiInsightsConsentVersion' then v_value ~ '^[0-9]{1,3}$'
         when 'aiCloudExploreConsent' then v_value in ('accepted', 'declined')
         when 'insightsTone' then v_value in ('normal', 'considerate', 'sarcastic')
         when 'insightsFocus' then v_value in ('balanced', 'saver', 'cautious')
         else false end, false) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;
  for v_key in select k from jsonb_object_keys(p_prefs) k order by k loop
    if coalesce((public.apply_pref(v_key, p_prefs ->> v_key, p_hlc) ->> 'applied')::boolean, false) then
      v_applied := v_applied || v_key;
    else
      v_stale := v_stale || v_key;
    end if;
  end loop;
  return jsonb_build_object('applied', to_jsonb(v_applied), 'stale', to_jsonb(v_stale));
end;
$$;

revoke execute on function public.web_set_ai_preferences(jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_ai_preferences(jsonb, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════════
do $verify$
declare
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok
    from pg_proc p where p.oid = to_regprocedure('public.web_set_ai_preferences(jsonb,text)');
  if not coalesce(v_ok, false) then
    raise exception 'web9_20 verify: web_set_ai_preferences falta o no es SECURITY DEFINER con search_path fijo';
  end if;
  if not has_function_privilege('yala_web', 'public.web_set_ai_preferences(jsonb,text)', 'EXECUTE') then
    raise exception 'web9_20 verify: yala_web no puede ejecutar web_set_ai_preferences';
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, 'public.web_set_ai_preferences(jsonb,text)', 'EXECUTE') then
      raise exception 'web9_20 verify: % puede ejecutar web_set_ai_preferences', v_role;
    end if;
  end loop;
  raise notice 'web9_20 OK · el permiso de Yala IA, solo para yala_web';
end $verify$;
