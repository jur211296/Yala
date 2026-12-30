-- web9_13_mi_mes (2026-12-30, YAL-858, «Mi mes» en la web: EST-05 — staging primero)
--
-- QUÉ GANA LA PERSONA. Puede decir en la web qué día le pagan, poner «Mi mes» como período predeterminado y ver ahí sus
-- presupuestos mensuales de cobro a cobro. Su iPhone lo recibe.
--
-- QUÉ HACE. Reemplaza las dos funciones internas de web9_06, con su misma firma:
--   · `web_pref_keys()`: 23 claves; las 20 de web9_06 más `cicloDeCobro.dia`, `cicloDeCobro.periodoPredeterminado` y
--     `cicloDeCobro.presupuestos`.
--   · `web_pref_value_ok(text, text)`: el día va de 1 a 31; el predeterminado es «payCycle», «lastPayCycle» o ""; el de
--     presupuestos, «true» o «false». Lo demás, igual.
--   No toca `web_apply_pref`, ningún permiso de lectura ni ninguna fila. El iPhone no la necesita: sube sus preferencias por
--   `apply_pref`, que guarda cualquier clave.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: usa el día que
-- suba el iPhone, pero no deja cambiarlo y lo dice. Exige web7_03, web9_02 y web9_06. Idempotente. Volver a correr web9_02 o
-- web9_06 después desharía las tres claves.
-- Marcha atrás: web9_13_mi_mes_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_apply_pref(text,jsonb,text)') is null
     or to_regprocedure('public.web_pref_keys()') is null
     or to_regprocedure('public.web_pref_value_ok(text,text)') is null then
    raise exception 'web9_13: falta web7_03 (preferencias desde la web). No se toca.';
  end if;
  if not ('includeGroupsInPanelTotal' = any (public.web_pref_keys())) then
    raise exception 'web9_13: falta web9_06 (los interruptores de Compartido). No se toca.';
  end if;
end $$;

-- ═══ 1 · Las claves y sus valores ═════════════════════════════════════════════════════════════════════════════════════

-- web_pref_keys(): las claves que la web puede escribir. Interna: nadie la ejecuta desde fuera.
create or replace function public.web_pref_keys()
returns text[]
language sql
immutable
set search_path = public
as $$
  select array['panelSectionsHidden', 'panelSectionsOrder', 'panelTendenciasOrder', 'panelTendenciasHidden',
               'panelPlanificacionOrder', 'panelPlanificacionHidden',
               'defaultCurrencyCode', 'currencyDisplayFormat', 'decimalPlaces', 'defaultPeriod', 'firstWeekday',
               'showVariations', 'expensesOnlyMode', 'colorfulIcons',
               'userName', 'userProfileIcon', 'userProfileStyle',
               'includeGroupsInPanelTotal', 'includeGroupTransactionsInStats', 'includeGroupTransactionsInFeed',
               'cicloDeCobro.dia', 'cicloDeCobro.periodoPredeterminado', 'cicloDeCobro.presupuestos']::text[]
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
  c_trends constant text := '(tendencia_saldo|flujo_efectivo|gasto_por_dia)';
  -- Los del iPhone y, mientras quede abierta una página de antes, los que escribía la web.
  c_planning constant text := '(pagos_planificados|presupuestos|scheduledPayments|budgets)';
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
    when 'panelTendenciasOrder', 'panelTendenciasHidden' then
      return p_text ~ ('^(' || c_trends || '(,' || c_trends || ')*)?$');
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
    when 'showVariations', 'expensesOnlyMode', 'colorfulIcons',
         'includeGroupsInPanelTotal', 'includeGroupTransactionsInStats', 'includeGroupTransactionsInFeed',
         'cicloDeCobro.presupuestos' then
      return p_text in ('true', 'false');
    when 'cicloDeCobro.dia' then
      return p_text ~ '^([1-9]|[12][0-9]|3[01])$';
    -- '' también es un valor: el período predeterminado deja de ser «Mi mes».
    when 'cicloDeCobro.periodoPredeterminado' then
      return p_text in ('', 'payCycle', 'lastPayCycle');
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

-- ═══ 2 · Permisos: internas, no las ejecuta nadie desde fuera ═══════════════════════════════════════════════════════════

revoke execute on function public.web_pref_keys() from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_pref_value_ok(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;

-- ═══ 3 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_role text;
begin
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
    if has_function_privilege(v_role, 'public.web_pref_keys()', 'EXECUTE')
       or has_function_privilege(v_role, 'public.web_pref_value_ok(text,text)', 'EXECUTE') then
      raise exception 'web9_13 verify: % puede ejecutar una interna', v_role;
    end if;
  end loop;
  if not has_function_privilege('yala_web', 'public.web_apply_pref(text,jsonb,text)', 'EXECUTE') then
    raise exception 'web9_13 verify: yala_web ya no puede guardar preferencias';
  end if;
  if array_length(public.web_pref_keys(), 1) <> 23
     or not ('cicloDeCobro.dia' = any (public.web_pref_keys()))
     or not ('includeGroupsInPanelTotal' = any (public.web_pref_keys()))
     or 'timeZoneIdentifier' = any (public.web_pref_keys()) then
    raise exception 'web9_13 verify: la lista blanca no es la esperada';
  end if;
  if not public.web_pref_value_ok('cicloDeCobro.dia', '1')
     or not public.web_pref_value_ok('cicloDeCobro.dia', '31')
     or public.web_pref_value_ok('cicloDeCobro.dia', '0')
     or public.web_pref_value_ok('cicloDeCobro.dia', '32')
     or public.web_pref_value_ok('cicloDeCobro.dia', '05')
     or public.web_pref_value_ok('cicloDeCobro.dia', '')
     or not public.web_pref_value_ok('cicloDeCobro.periodoPredeterminado', '')
     or not public.web_pref_value_ok('cicloDeCobro.periodoPredeterminado', 'lastPayCycle')
     or public.web_pref_value_ok('cicloDeCobro.periodoPredeterminado', 'thisMonth')
     or not public.web_pref_value_ok('cicloDeCobro.presupuestos', 'true')
     or public.web_pref_value_ok('cicloDeCobro.presupuestos', '1')
     or public.web_pref_value_ok('defaultPeriod', 'payCycle')
     or not public.web_pref_value_ok('includeGroupsInPanelTotal', 'false') then
    raise exception 'web9_13 verify: la validación de valores no es la esperada';
  end if;
  raise notice 'web9_13 OK · 23 claves, con las tres de «Mi mes»';
end $verify$;
