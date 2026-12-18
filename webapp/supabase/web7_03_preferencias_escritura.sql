-- web7_03_preferencias_escritura (2026-12-18, paridad de Yala web con iOS, parte 7 de 9 — staging primero)
--
-- QUÉ GANA LA PERSONA. Desde la web elige qué secciones del Panel ve y en qué orden, cambia sus preferencias (decimales,
-- formato de las divisas, variaciones, período por defecto, primer día de la semana, «Solo gastos», íconos de color,
-- moneda principal) y su tarjeta de perfil (nombre, símbolo, emoji o iniciales, color y fondo). El iPhone lo baja en su
-- siguiente `/prefs/pull`, como si lo hubiera cambiado otro iPhone.
--
-- QUÉ HACE. Una sola función SECURITY DEFINER, `web_apply_pref(p_key, p_value, p_hlc)`:
--   1. `web_personal_write_guard()` lo primero (web6_01): token `yala_web`, cuenta completa y backend NO congelado
--      (`profiles.reverse_frozen_at`; con la vuelta a iCloud en curso, `yala_account_reverting`, como `/prefs/push`).
--   2. LISTA BLANCA explícita de claves (`web_pref_keys()`) y, para cada una, el valor que la app sabe leer
--      (`web_pref_value_ok`, el texto de `PrefValueCodec`): una clave fuera de la lista o un valor que no es de su forma
--      es `yala_bad_request`, sin tocar nada.
--   3. El HLC tiene que ser c1 (`<ISO de 24>-<contador 4 hex>-<nodo 16 hex>`), el que acepta `cap_future_hlc()`.
--   4. Delega en `public.apply_pref(key, value, hlc)`: el mismo LWW por clave que usa el iPhone (gana el HLC mayor). La
--      tabla es `user_preferences` y el valor viaja como TEXTO, igual que lo sube el iPhone: `p_value` es un jsonb de tipo
--      string y se desenvuelve.
--   `yala_web` recibe EXECUTE de ella y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. Las dos
--   internas, nadie. Ningún permiso de tabla sobre `user_preferences`. El bloque final lo comprueba y aborta si no.
--
-- LA LISTA BLANCA (`PrefSyncKey` de la app, `Yala/Services/CloudSync/PreferenceMergeLogic.swift`):
--   · Panel: `panelSectionsHidden`, `panelSectionsOrder`, `panelPlanificacionOrder`, `panelPlanificacionHidden`. Listas
--     separadas por coma de los nombres de la app (`PanelSectionKind`, `WidgetType`); "" es un valor válido (todo a la
--     vista, el orden de fábrica), como en la app.
--   · Preferencias: `defaultCurrencyCode` (tres letras), `currencyDisplayFormat` (`symbol`|`code`), `decimalPlaces` (0-2),
--     `defaultPeriod` (los de `DetailPeriod` sin `custom`), `firstWeekday` (1|2), `showVariations`, `expensesOnlyMode`,
--     `colorfulIcons` («true»|«false»).
--   · Tarjeta de perfil: `userName` (1 a 60, sin espacios en los bordes ni caracteres de control), `userProfileIcon` (un
--     nombre de SF Symbol), `userProfileStyle` ("" o el JSON corto de `ProfileStyle`: `k` symbol|emoji|initials, `e`,
--     `a` #RRGGBB, `t`).
--   Lo que NO entra a propósito: el idioma (`appLanguageOverride`) y lo que describe el aparato o lo escribe la app sola
--   (`timeZoneIdentifier`, los consentimientos). El tema de la web no existe en la app como preferencia sincronizada.
--   Las claves de cadena que la app solo aplica si no están vacías (`defaultCurrencyCode`, `userName`, `defaultPeriod`,
--   `userProfileIcon`, `currencyDisplayFormat`) no aceptan "": el iPhone lo ignoraría y la web y el teléfono divergirían.
--
-- ERRORES: los de web6_01 (P0001 con `yala_*` en `message`; el Worker los traduce).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01: primero staging, después producción. No redefine nada de web6_01 ni de
-- web7_01. Guarda: exige `web_personal_write_guard()` (web6_01), `apply_pref(text,text,text)` y el rol `yala_web`.
-- Idempotente. Marcha atrás: web7_03_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web7_03: falta web6_01 (web_personal_write_guard). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web7_03: falta public.apply_pref(text, text, text). No se toca.';
  end if;
  if to_regclass('public.user_preferences') is null then
    raise exception 'web7_03: falta public.user_preferences. No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web7_03: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · La lista blanca ═══════════════════════════════════════════════════════════════════════════════════════════

-- web_pref_keys(): las claves que la web puede escribir. Interna: nadie la ejecuta desde fuera.
create or replace function public.web_pref_keys()
returns text[]
language sql
immutable
set search_path = public
as $$
  select array['panelSectionsHidden', 'panelSectionsOrder', 'panelPlanificacionOrder', 'panelPlanificacionHidden',
               'defaultCurrencyCode', 'currencyDisplayFormat', 'decimalPlaces', 'defaultPeriod', 'firstWeekday',
               'showVariations', 'expensesOnlyMode', 'colorfulIcons',
               'userName', 'userProfileIcon', 'userProfileStyle']::text[]
$$;

-- web_pref_value_ok(p_key, p_text): ¿es `p_text` un valor que la app sabe leer para `p_key`? Pura; interna.
create or replace function public.web_pref_value_ok(p_key text, p_text text)
returns boolean
language plpgsql
immutable
set search_path = public
as $$
declare
  c_sections constant text := '(accounts|health|tendencias|distribucion|planificacion|latestRecords|tools)';
  c_movable constant text := '(tendencias|distribucion|planificacion|latestRecords|tools)';
  c_planning constant text := '(scheduledPayments|budgets)';
  v_style jsonb;
  v_k text;
begin
  if p_key is null or p_text is null or length(p_text) > 400 then
    return false;
  end if;
  case p_key
    when 'panelSectionsHidden' then
      return p_text ~ ('^(' || c_sections || '(,' || c_sections || ')*)?$');
    when 'panelSectionsOrder' then
      return p_text ~ ('^(' || c_movable || '(,' || c_movable || ')*)?$');
    when 'panelPlanificacionOrder', 'panelPlanificacionHidden' then
      return p_text ~ ('^(' || c_planning || '(,' || c_planning || ')*)?$');
    when 'defaultCurrencyCode' then
      return p_text ~ '^[A-Z]{3}$';
    when 'currencyDisplayFormat' then
      return p_text in ('symbol', 'code');
    when 'decimalPlaces' then
      return p_text in ('0', '1', '2');
    when 'defaultPeriod' then
      return p_text in ('thisWeek', 'last7Days', 'last30Days', 'thisMonth', 'lastMonth', 'thisYear', 'lastYear', 'allTime');
    when 'firstWeekday' then
      return p_text in ('1', '2');
    when 'showVariations', 'expensesOnlyMode', 'colorfulIcons' then
      return p_text in ('true', 'false');
    when 'userName' then
      return btrim(p_text) <> '' and btrim(p_text) = p_text and char_length(p_text) <= 60
             and p_text !~ '[[:cntrl:]]';
    when 'userProfileIcon' then
      return p_text ~ '^[a-z0-9]+(\.[a-z0-9]+){0,4}$' and length(p_text) <= 60;
    when 'userProfileStyle' then
      if p_text = '' then
        return true;
      end if;
      begin
        v_style := p_text::jsonb;
      exception when others then
        return false;
      end;
      if jsonb_typeof(v_style) <> 'object' then
        return false;
      end if;
      for v_k in select jsonb_object_keys(v_style) loop
        if v_k not in ('k', 'e', 'a', 't') then
          return false;
        end if;
      end loop;
      return jsonb_typeof(v_style -> 'k') = 'string'
         and (v_style ->> 'k') in ('symbol', 'emoji', 'initials')
         and (not (v_style ? 'e') or (jsonb_typeof(v_style -> 'e') = 'string' and char_length(v_style ->> 'e') between 1 and 16))
         and (not (v_style ? 'a') or (jsonb_typeof(v_style -> 'a') = 'string' and (v_style ->> 'a') ~ '^#[0-9A-Fa-f]{6}$'))
         and (not (v_style ? 't') or (jsonb_typeof(v_style -> 't') = 'string' and (v_style ->> 't') ~ '^[A-Za-z0-9]{1,24}$'));
    else
      return false;
  end case;
end;
$$;

-- ═══ 2 · La operación ══════════════════════════════════════════════════════════════════════════════════════════════

-- web_apply_pref(p_key, p_value, p_hlc): una preferencia de la lista blanca, por el LWW de `apply_pref`.
create or replace function public.web_apply_pref(p_key text, p_value jsonb, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_text text;
begin
  perform public.web_personal_write_guard();
  if p_key is null or not (p_key = any (public.web_pref_keys()))
     or p_value is null or jsonb_typeof(p_value) <> 'string'
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_text := p_value #>> '{}';
  if not public.web_pref_value_ok(p_key, v_text) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref(p_key, v_text, p_hlc);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_pref_keys() from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_pref_value_ok(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_apply_pref(text, jsonb, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_apply_pref(text, jsonb, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_sig constant text := 'public.web_apply_pref(text,jsonb,text)';
  v_role text;
  v_priv text;
  v_secdef boolean;
  v_config text[];
begin
  if to_regprocedure(c_sig) is null then
    raise exception 'web7_03 verify: falta %', c_sig;
  end if;
  select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(c_sig);
  if not v_secdef then
    raise exception 'web7_03 verify: % no es SECURITY DEFINER', c_sig;
  end if;
  if v_config is null or not ('search_path=public' = any (v_config)) then
    raise exception 'web7_03 verify: % sin search_path=public', c_sig;
  end if;
  if not has_function_privilege('yala_web', c_sig, 'EXECUTE') then
    raise exception 'web7_03 verify: yala_web no puede ejecutar %', c_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, c_sig, 'EXECUTE') then
      raise exception 'web7_03 verify: % puede ejecutar %', v_role, c_sig;
    end if;
  end loop;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
    if has_function_privilege(v_role, 'public.web_pref_keys()', 'EXECUTE')
       or has_function_privilege(v_role, 'public.web_pref_value_ok(text,text)', 'EXECUTE') then
      raise exception 'web7_03 verify: % puede ejecutar una interna de web7_03', v_role;
    end if;
  end loop;

  -- La lista blanca dice que no a lo que no es suyo.
  if public.web_pref_value_ok('timeZoneIdentifier', 'America/Lima')
     or public.web_pref_value_ok('appLanguageOverride', 'es')
     or public.web_pref_value_ok('cloudConsentAcceptedAt', '1')
     or 'timeZoneIdentifier' = any (public.web_pref_keys())
     or array_length(public.web_pref_keys(), 1) <> 15 then
    raise exception 'web7_03 verify: la lista blanca no es la esperada';
  end if;
  if not public.web_pref_value_ok('panelSectionsOrder', 'latestRecords,tendencias,distribucion,planificacion,tools')
     or not public.web_pref_value_ok('panelSectionsHidden', '')
     or public.web_pref_value_ok('panelSectionsOrder', 'accounts')
     or public.web_pref_value_ok('decimalPlaces', '3')
     or public.web_pref_value_ok('userName', '')
     or not public.web_pref_value_ok('userProfileStyle', '{"a":"#6366F1","k":"initials"}')
     or public.web_pref_value_ok('userProfileStyle', '{"k":"symbol","x":1}') then
    raise exception 'web7_03 verify: la validación de valores no es la esperada';
  end if;

  -- Ni la web ni el conector escriben `user_preferences` a pelo.
  foreach v_priv in array array['INSERT', 'UPDATE', 'DELETE'] loop
    if has_table_privilege('yala_web', 'public.user_preferences', v_priv)
       or has_table_privilege('yala_mcp_reader', 'public.user_preferences', v_priv) then
      raise exception 'web7_03 verify: yala_web o yala_mcp_reader tiene % en user_preferences', v_priv;
    end if;
  end loop;

  raise notice 'web7_03 OK · web_apply_pref solo para yala_web, con lista blanca de 15 claves; ningún permiso de tabla nuevo';
end $verify$;
