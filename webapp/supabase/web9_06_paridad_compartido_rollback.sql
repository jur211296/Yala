-- web9_06_paridad_compartido_rollback (2026-12-29) — marcha atrás de web9_06_paridad_compartido.sql.
--
-- Deja `web_pref_keys()` y `web_pref_value_ok(text, text)` como en web9_02 (17 claves) y quita al lector las dos columnas de
-- `inbox_drafts`. No toca ninguna fila: los interruptores guardados se quedan. Con la web nueva desplegada no rompe nada: los
-- tres interruptores dejan de poder cambiarse ahí, y «Quitar de aquí» deja de salir. Idempotente.

do $$
begin
  if to_regprocedure('public.web_apply_pref(text,jsonb,text)') is null
     or to_regprocedure('public.web_pref_keys()') is null
     or to_regprocedure('public.web_pref_value_ok(text,text)') is null then
    raise exception 'web9_06_rollback: falta web7_03 (preferencias desde la web). No se toca.';
  end if;
end $$;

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

revoke execute on function public.web_pref_keys() from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_pref_value_ok(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;

revoke select (split_expense_id, opt_in_personal_only) on public.inbox_drafts from yala_mcp_reader;

do $verify$
begin
  if array_length(public.web_pref_keys(), 1) <> 17
     or public.web_pref_value_ok('includeGroupsInPanelTotal', 'true')
     or not public.web_pref_value_ok('panelTendenciasOrder', 'tendencia_saldo')
     or has_function_privilege('yala_web', 'public.web_pref_keys()', 'EXECUTE')
     or has_column_privilege('yala_web', 'public.inbox_drafts', 'split_expense_id', 'SELECT')
     or not has_column_privilege('yala_web', 'public.inbox_drafts', 'split_group_zone_id', 'SELECT') then
    raise exception 'web9_06_rollback verify: no quedó como en web9_02';
  end if;
  raise notice 'web9_06_rollback OK · como en web9_02';
end $verify$;
