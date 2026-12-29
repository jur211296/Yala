-- web9_06_paridad_compartido (2026-12-29, YAL-832, paridad de Compartido: PANEL-06 y BAN-23 — staging primero)
--
-- QUÉ GANA LA PERSONA. Puede cambiar en la web si lo de sus grupos cuenta en su saldo, en Estadísticas y en Registros, y su
-- iPhone lo recibe. Y en la Bandeja de la web puede quitar de ese navegador un gasto de grupo que no reconoce, y ver si le
-- quedaron gastos de grupo repetidos.
--
-- QUÉ HACE.
--   1. Reemplaza las dos funciones internas de web9_02, con su misma firma:
--      · `web_pref_keys()`: 20 claves; las 17 de web9_02 más `includeGroupsInPanelTotal`, `includeGroupTransactionsInStats` e
--        `includeGroupTransactionsInFeed`.
--      · `web_pref_value_ok(text, text)`: las tres nuevas admiten «true» y «false». Lo demás, igual.
--   2. El rol de solo lectura puede leer de `inbox_drafts` dos columnas más: `split_expense_id` (de qué gasto de grupo sale el
--      borrador) y `opt_in_personal_only`. Mismas filas que ya lee: la política de web1_01 no cambia. El texto crudo, nunca.
--   No toca `web_apply_pref` ni ninguna fila.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: respeta los
-- tres interruptores como estén en el iPhone, pero no deja cambiarlos y lo dice; y en la Bandeja no sale «Quitar de aquí».
-- Exige web5_01, web7_03 y web9_02. Idempotente. Volver a correr web9_02 después desharía las tres claves.
-- Marcha atrás: web9_06_paridad_compartido_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_apply_pref(text,jsonb,text)') is null
     or to_regprocedure('public.web_pref_keys()') is null
     or to_regprocedure('public.web_pref_value_ok(text,text)') is null then
    raise exception 'web9_06: falta web7_03 (preferencias desde la web). No se toca.';
  end if;
  if not ('panelTendenciasOrder' = any (public.web_pref_keys())) then
    raise exception 'web9_06: falta web9_02 (preferencias del Panel). No se toca.';
  end if;
  if (select count(*) from information_schema.columns
      where table_schema = 'public' and table_name = 'inbox_drafts'
        and column_name in ('split_expense_id', 'opt_in_personal_only', 'split_group_zone_id')) <> 3
     or not has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'split_group_zone_id', 'SELECT') then
    raise exception 'web9_06: falta web5_01 (las columnas de la Bandeja). No se toca.';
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
               'includeGroupsInPanelTotal', 'includeGroupTransactionsInStats', 'includeGroupTransactionsInFeed']::text[]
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
         'includeGroupsInPanelTotal', 'includeGroupTransactionsInStats', 'includeGroupTransactionsInFeed' then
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

-- ═══ 3 · De qué gasto de grupo sale un borrador ═════════════════════════════════════════════════════════════════════════

grant select (split_expense_id, opt_in_personal_only) on public.inbox_drafts to yala_mcp_reader;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_role text;
begin
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
    if has_function_privilege(v_role, 'public.web_pref_keys()', 'EXECUTE')
       or has_function_privilege(v_role, 'public.web_pref_value_ok(text,text)', 'EXECUTE') then
      raise exception 'web9_06 verify: % puede ejecutar una interna', v_role;
    end if;
  end loop;
  if not has_function_privilege('yala_web', 'public.web_apply_pref(text,jsonb,text)', 'EXECUTE') then
    raise exception 'web9_06 verify: yala_web ya no puede guardar preferencias';
  end if;
  if array_length(public.web_pref_keys(), 1) <> 20
     or not ('panelTendenciasOrder' = any (public.web_pref_keys()))
     or not ('panelTendenciasHidden' = any (public.web_pref_keys()))
     or 'timeZoneIdentifier' = any (public.web_pref_keys()) then
    raise exception 'web9_06 verify: la lista blanca no es la esperada';
  end if;
  if not public.web_pref_value_ok('includeGroupsInPanelTotal', 'false')
     or not public.web_pref_value_ok('includeGroupTransactionsInStats', 'true')
     or not public.web_pref_value_ok('includeGroupTransactionsInFeed', 'false')
     or public.web_pref_value_ok('includeGroupTransactionsInFeed', '')
     or public.web_pref_value_ok('includeGroupsInPanelTotal', '0')
     or not public.web_pref_value_ok('panelPlanificacionOrder', 'pagos_planificados,presupuestos')
     or not public.web_pref_value_ok('panelTendenciasHidden', '')
     or public.web_pref_value_ok('decimalPlaces', '3') then
    raise exception 'web9_06 verify: la validación de valores no es la esperada';
  end if;
  if not has_column_privilege('yala_web', 'public.inbox_drafts', 'split_expense_id', 'SELECT')
     or not has_column_privilege('yala_web', 'public.inbox_drafts', 'opt_in_personal_only', 'SELECT')
     or has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'raw_text', 'SELECT')
     or has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'join_record_raw', 'SELECT')
     or has_table_privilege('yala_mcp_reader', 'public.inbox_drafts', 'UPDATE') then
    raise exception 'web9_06 verify: el lector no lee las columnas esperadas de inbox_drafts';
  end if;
  raise notice 'web9_06 OK · 20 claves; los tres interruptores de Compartido y el gasto de cada borrador';
end $verify$;
