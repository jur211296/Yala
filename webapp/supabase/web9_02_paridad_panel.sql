-- web9_02_paridad_panel (2026-12-29, YAL-828, paridad del Panel: PANEL-01, 15 y 17 — staging primero)
--
-- QUÉ GANA LA PERSONA. Lo que oculta u ordena en «Configurar Panel» de la web se ve igual en su iPhone, y guardar en la web no
-- borra lo que tenía puesto allí.
--
-- QUÉ PASABA. web7_03 admitía en `panelPlanificacionOrder` y `panelPlanificacionHidden` los nombres `scheduledPayments` y
-- `budgets`. El iPhone guarda y entiende `pagos_planificados` y `presupuestos` (el `rawValue` de `WidgetType`) e ignora los
-- otros. Y las tarjetas de Tendencias no se podían guardar desde la web.
--
-- QUÉ HACE. Reemplaza las dos funciones internas de web7_03, con su misma firma:
--   · `web_pref_keys()`: 17 claves; las 15 de web7_03 más `panelTendenciasOrder` y `panelTendenciasHidden`.
--   · `web_pref_value_ok(text, text)`: Planificación admite los nombres del iPhone (y los viejos, para que la web de antes siga
--     guardando entre esta migración y su despliegue); Tendencias, `tendencia_saldo`, `flujo_efectivo` y `gasto_por_dia`.
--   No toca `web_apply_pref`, que las llama, ni ninguna fila de `user_preferences`: lo guardado con los nombres viejos lo
--   corrige la web la próxima vez que la persona guarde su Panel.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: lo demás de
-- «Configurar Panel» se guarda, y la hoja dice que las tarjetas de Tendencias y de Planificación todavía no.
-- Exige web7_03. Idempotente. Volver a correr web7_03 después la desharía. Marcha atrás: web9_02_paridad_panel_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_apply_pref(text,jsonb,text)') is null
     or to_regprocedure('public.web_pref_keys()') is null
     or to_regprocedure('public.web_pref_value_ok(text,text)') is null then
    raise exception 'web9_02: falta web7_03 (preferencias desde la web). No se toca.';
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
      raise exception 'web9_02 verify: % puede ejecutar una interna', v_role;
    end if;
  end loop;
  if not has_function_privilege('yala_web', 'public.web_apply_pref(text,jsonb,text)', 'EXECUTE') then
    raise exception 'web9_02 verify: yala_web ya no puede guardar preferencias';
  end if;
  if array_length(public.web_pref_keys(), 1) <> 17
     or not ('panelTendenciasOrder' = any (public.web_pref_keys()))
     or not ('panelTendenciasHidden' = any (public.web_pref_keys()))
     or 'timeZoneIdentifier' = any (public.web_pref_keys()) then
    raise exception 'web9_02 verify: la lista blanca no es la esperada';
  end if;
  if not public.web_pref_value_ok('panelPlanificacionHidden', 'presupuestos')
     or not public.web_pref_value_ok('panelPlanificacionOrder', 'pagos_planificados,presupuestos')
     or not public.web_pref_value_ok('panelPlanificacionOrder', 'budgets,scheduledPayments')
     or not public.web_pref_value_ok('panelTendenciasOrder', 'tendencia_saldo,gasto_por_dia,flujo_efectivo')
     or not public.web_pref_value_ok('panelTendenciasHidden', '')
     or public.web_pref_value_ok('panelTendenciasHidden', 'presupuestos')
     or public.web_pref_value_ok('panelPlanificacionHidden', 'tendencia_saldo')
     or public.web_pref_value_ok('panelSectionsOrder', 'accounts')
     or public.web_pref_value_ok('decimalPlaces', '3') then
    raise exception 'web9_02 verify: la validación de valores no es la esperada';
  end if;
  raise notice 'web9_02 OK · 17 claves; Planificación y Tendencias con los nombres del iPhone';
end $verify$;
