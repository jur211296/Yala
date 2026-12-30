-- web9_19_paridad_flujo (2026-12-30, YAL-863 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web crea su plan de flujo de caja, agrega, cambia y quita líneas, elige cuántos meses ver, decide qué
-- gastos fijos contar a futuro y reinicia el plan, como en el iPhone. Hasta ahora la web solo lo leía (web8_04).
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`:
--   · `web_write_cashflow(p_plan_id, p_plan, p_lines, p_months, p_row_hlc)`: escribe en un plan, todo o nada.
--       p_plan   sus columnas, por unidades, o null. Con un id que no está, crea el plan; si la persona ya tiene otro, `yala_conflict`.
--       p_lines  [{"id", "fields"}]: crea o edita líneas de ESE plan. `fields` null la quita, con sus ajustes de un mes.
--       p_months [{"id", "fields"}]: los ajustes de un solo mes de sus líneas. `fields` null lo quita.
--     Una línea nueva que repite otra (el mismo lado y la misma subcategoría, categoría o pago) es `yala_conflict`: un doble toque o
--     dos pestañas no dejan dos.
--   · `web_reset_cashflow(p_plan_id, p_row_hlc)`: quita el plan, sus líneas y sus ajustes, y olvida lo apagado en «Considerar a
--     futuro» (`CashFlowPlanViewModel.resetPlan`).
--   · `web_cashflow_excluded(p_value, p_row_hlc)`: la preferencia `cashFlowFutureExcludedFixed`, la lista de lo apagado.
-- Todo va por `apply_delta` y `apply_pref`, así que el iPhone lo recibe como lo de otro teléfono.
--
-- LO QUE NO SE PUEDE. Tocar una línea de otro plan (`yala_not_found`), cambiar una línea de lado o de plan, ni una columna fuera de la
-- lista (`yala_bad_request`).
--
-- `web_personal_entities()` suma las tres tablas del plan a la lista que tenga. `yala_web` recibe EXECUTE de las tres funciones y nada
-- más: ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01, web7_03 y web8_04: primero staging, después producción, antes de desplegar la web.
-- Idempotente. Si se vuelve a aplicar web6_01, web7_01 o la marcha atrás de web9_08, hay que volver a aplicar esta. Sin ella la web sigue
-- en pie: el flujo de caja se lee, y guardar contesta `escritura_apagada`. Marcha atrás: web9_19_paridad_flujo_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null then
    raise exception 'web9_19: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_19: falta public.apply_pref(text,text,text). No se toca.';
  end if;
  if (select count(*) from pg_attribute a where a.attrelid = to_regclass('public.cashflow_lines') and not a.attisdropped
        and a.attname in ('amount_changes_raw', 'scheduled_payment_ids_raw', 'limit_extra_amount', 'limit_currency_code', 'limit_foreign_amount')) <> 5 then
    raise exception 'web9_19: a cashflow_lines le faltan columnas (g21_01, g33_01). No se toca.';
  end if;
  if to_regclass('public.cashflow_plans') is null or to_regclass('public.cashflow_overrides') is null then
    raise exception 'web9_19: falta cashflow_plans o cashflow_overrides. No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (nadie lo ejecuta desde fuera) ══════════════════════════════════════════════════════════════════════

do $$
declare
  v_list text[] := public.web_personal_entities();
  v_t text;
begin
  foreach v_t in array array['cashflow_plans', 'cashflow_lines', 'cashflow_overrides'] loop
    if not (v_t = any (v_list)) then
      v_list := v_list || v_t;
    end if;
  end loop;
  execute format(
    'create or replace function public.web_personal_entities() returns text[] language sql immutable '
    'set search_path = public as $body$ select %L::text[] $body$', v_list);
end $$;

revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- Solo las columnas de la lista, con la forma de `web_personal_check_fields`.
create or replace function public.web_cashflow_units(p_entity text, p_fields jsonb, p_allowed text[])
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.web_personal_check_fields(p_entity, p_fields);
  if exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (p_allowed))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
end;
$$;

-- Los elementos de `p_lines` o `p_months`: una lista de {"id", "fields"} sin ids repetidos.
create or replace function public.web_cashflow_items(p_items jsonb, p_max integer)
returns table (item_id uuid, fields jsonb)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if p_items is null or jsonb_typeof(p_items) = 'null' then
    return;
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) > p_max
     or exists (select 1 from jsonb_array_elements(p_items) e where jsonb_typeof(e) <> 'object'
                  or coalesce(e ->> 'id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
     or (select count(distinct lower(e ->> 'id')) from jsonb_array_elements(p_items) e) <> jsonb_array_length(p_items) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return query select (e ->> 'id')::uuid, nullif(e -> 'fields', 'null'::jsonb) from jsonb_array_elements(p_items) with ordinality x (e, n) order by n;
end;
$$;

-- El plan vivo de la persona con ese id, con su candado: dos escrituras sobre él van una detrás de la otra.
create or replace function public.web_cashflow_plan(p_plan_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_plan jsonb := public.web_personal_existing('cashflow_plans', p_plan_id);
begin
  if v_plan is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return v_plan;
end;
$$;

create or replace function public.web_cashflow_line(p_plan_id uuid, p_id uuid, p_fields jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
  v_old jsonb := public.web_personal_existing('cashflow_lines', p_id);
  v_new jsonb;
  v_id uuid;
  v_col text;
begin
  if v_old is not null and (v_old ->> 'plan_ref')::uuid is distinct from p_plan_id then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if p_fields is null then
    if v_old is null then
      raise exception 'yala_not_found' using errcode = 'P0001';
    end if;
    for v_id in select o.sync_id from public.cashflow_overrides o where o.user_id = v_uid and o.line_ref = p_id and not o.deleted order by o.sync_id loop
      perform public.web_personal_apply('cashflow_overrides', v_id, 'tombstone', null, p_row_hlc);
    end loop;
    perform public.web_personal_apply('cashflow_lines', p_id, 'tombstone', null, p_row_hlc);
    return;
  end if;

  perform public.web_cashflow_units('cashflow_lines', p_fields, array['estimation_method', 'manual_amount', 'amount_changes_raw',
    'scheduled_payment_ids_raw', 'limit_extra_amount', 'limit_currency_code', 'limit_foreign_amount', 'scheduled_payment_ref']
    || case when v_old is null then array['name', 'is_income', 'sort_order', 'is_enabled', 'custom_months_raw', 'category_ref', 'subcategory_ref', 'plan_ref'] else '{}'::text[] end);
  select coalesce(v_old, '{}'::jsonb) || jsonb_object_agg(c.key, c.value) into v_new from jsonb_each(p_fields) u, jsonb_each(u.value) c;

  if v_new ->> 'estimation_method' is null
     or not (v_new ->> 'estimation_method' = any (array['average3m', 'average6m', 'average12m', 'lastMonth', 'manual', 'trend', 'custom', 'scheduled'])) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  foreach v_col in array array['manual_amount', 'limit_extra_amount', 'limit_foreign_amount'] loop
    if public.web_personal_has_value(p_fields, v_col) and (public.web_personal_field(p_fields, v_col) #>> '{}')::numeric < 0 then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;
  if (public.web_personal_has_value(p_fields, 'amount_changes_raw')
        and (length(v_new ->> 'amount_changes_raw') > 4000 or v_new ->> 'amount_changes_raw' !~ '^\d{4}-(0[1-9]|1[0-2])=\d{1,13}(\.\d{1,8})?(,\d{4}-(0[1-9]|1[0-2])=\d{1,13}(\.\d{1,8})?)*$'))
     or (public.web_personal_has_value(p_fields, 'scheduled_payment_ids_raw')
        and (length(v_new ->> 'scheduled_payment_ids_raw') > 8000
             or v_new ->> 'scheduled_payment_ids_raw' !~* '^([0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}(,[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12})*)?$'))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'limit_currency_code'))
     or not public.web_personal_ref_ok('categories', public.web_personal_field(p_fields, 'category_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_ref_ok('scheduled_payments', public.web_personal_field(p_fields, 'scheduled_payment_ref')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  if v_old is null then
    if (v_new ->> 'plan_ref')::uuid is distinct from p_plan_id
       or not public.web_personal_name_ok(v_new -> 'name', 200)
       or jsonb_typeof(v_new -> 'is_income') is distinct from 'boolean' or jsonb_typeof(v_new -> 'sort_order') is distinct from 'number'
       or coalesce((v_new ->> 'is_enabled')::boolean, false) is not true then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    -- Una línea por cosa (`FlujoLineasSinDuplicar`). Una sin categoría ni pago no repite nada.
    if exists (
      select 1 from public.cashflow_lines l
       where l.user_id = v_uid and l.plan_ref = p_plan_id and not l.deleted and coalesce(l.is_enabled, true) and l.sync_id <> p_id
         and coalesce(l.is_income, false) = (v_new ->> 'is_income')::boolean
         and case
           when v_new ->> 'estimation_method' = 'scheduled' then
             l.estimation_method = 'scheduled' and v_new ->> 'scheduled_payment_ref' is not null
             and position(lower(v_new ->> 'scheduled_payment_ref') in lower(coalesce(l.scheduled_payment_ids_raw, l.scheduled_payment_ref::text, ''))) > 0
           when l.estimation_method = 'scheduled' then false
           when v_new ->> 'subcategory_ref' is not null then l.subcategory_ref = (v_new ->> 'subcategory_ref')::uuid
           else l.subcategory_ref is null and l.category_ref = (v_new ->> 'category_ref')::uuid
         end) then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
  end if;
  perform public.web_personal_apply('cashflow_lines', p_id, 'upsert', p_fields, p_row_hlc);
end;
$$;

create or replace function public.web_cashflow_month(p_plan_id uuid, p_id uuid, p_fields jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_old jsonb := public.web_personal_existing('cashflow_overrides', p_id);
  v_line uuid := coalesce((v_old ->> 'line_ref')::uuid, (public.web_personal_field(p_fields, 'line_ref') #>> '{}')::uuid);
begin
  if v_old is null and p_fields is null
     or not exists (select 1 from public.cashflow_lines l where l.user_id = (select auth.uid()) and l.sync_id = v_line and l.plan_ref = p_plan_id and not l.deleted) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if p_fields is null then
    perform public.web_personal_apply('cashflow_overrides', p_id, 'tombstone', null, p_row_hlc);
    return;
  end if;
  -- Un ajuste no se edita: se quita el que hay y se pone otro, como en la app.
  perform public.web_cashflow_units('cashflow_overrides', p_fields, array['month_key', 'amount', 'note', 'line_ref']);
  if v_old is not null
     or coalesce(public.web_personal_field(p_fields, 'month_key') #>> '{}', '') !~ '^\d{4}-(0[1-9]|1[0-2])$'
     or not public.web_personal_has_value(p_fields, 'amount') or (public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric < 0
     or length(coalesce(public.web_personal_field(p_fields, 'note') #>> '{}', '')) > 500 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('cashflow_overrides', p_id, 'upsert', p_fields, p_row_hlc);
end;
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

create or replace function public.web_write_cashflow(p_plan_id uuid, p_plan jsonb, p_lines jsonb, p_months jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_plan jsonb;
  v_created boolean;
  v_col text;
  r record;
begin
  -- Un solo plan por persona: crear va en fila con cualquier otra escritura del plan.
  perform pg_advisory_xact_lock(hashtextextended('web9_19|' || v_uid::text, 0));
  v_plan := public.web_personal_existing('cashflow_plans', p_plan_id);
  v_created := v_plan is null;
  if v_created then
    if p_plan is null or jsonb_typeof(p_plan) = 'null' then
      raise exception 'yala_not_found' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.cashflow_plans p where p.user_id = v_uid and not p.deleted) then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
  end if;
  if p_plan is not null and jsonb_typeof(p_plan) <> 'null' then
    perform public.web_cashflow_units('cashflow_plans', p_plan, array['default_months_ahead', 'default_months_back', 'updated_at_domain']
      || case when v_created then array['name', 'starting_balance', 'show_other_expenses', 'show_accumulated_balance', 'created_at'] else '{}'::text[] end);
    foreach v_col in array array['default_months_ahead', 'default_months_back'] loop
      if public.web_personal_touches(p_plan, array[v_col])
         and coalesce(public.web_personal_field(p_plan, v_col) #>> '{}', '') !~ (case when v_col = 'default_months_ahead' then '^([1-9]|1[0-9]|2[0-4])$' else '^([0-9]|1[0-2])$' end) then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
    end loop;
    if v_created and not public.web_personal_has_value(p_plan, 'created_at') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_apply('cashflow_plans', p_plan_id, 'upsert', p_plan, p_row_hlc);
  end if;
  for r in select * from public.web_cashflow_items(p_lines, 500) loop
    perform public.web_cashflow_line(p_plan_id, r.item_id, r.fields, p_row_hlc);
  end loop;
  for r in select * from public.web_cashflow_items(p_months, 500) loop
    perform public.web_cashflow_month(p_plan_id, r.item_id, r.fields, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'sync_id', p_plan_id, 'noop', false, 'created', v_created);
end;
$$;

create or replace function public.web_cashflow_excluded(p_value text, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_list jsonb;
begin
  perform public.web_personal_write_guard();
  if p_value is null or length(p_value) > 20000 or not public.web_personal_is_c1(p_row_hlc) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if p_value <> '' then
    begin
      v_list := p_value::jsonb;
    exception when others then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end;
    if jsonb_typeof(v_list) <> 'array' or exists (
      select 1 from jsonb_array_elements(v_list) e where jsonb_typeof(e) <> 'string'
         or (e #>> '{}') !~ '^(in|out)\|(n|[sc]:[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12})(\|.+)?$') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end if;
  return public.apply_pref('cashFlowFutureExcludedFixed', p_value, p_row_hlc);
end;
$$;

create or replace function public.web_reset_cashflow(p_plan_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_id uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended('web9_19|' || v_uid::text, 0));
  perform public.web_cashflow_plan(p_plan_id);
  for v_id in select l.sync_id from public.cashflow_lines l where l.user_id = v_uid and l.plan_ref = p_plan_id and not l.deleted order by l.sync_id loop
    perform public.web_cashflow_line(p_plan_id, v_id, null, p_row_hlc);
  end loop;
  perform public.web_personal_apply('cashflow_plans', p_plan_id, 'tombstone', null, p_row_hlc);
  -- Lo apagado en «Considerar a futuro» era de este plan.
  perform public.web_cashflow_excluded('', p_row_hlc);
  return jsonb_build_object('op', 'tombstone', 'sync_id', p_plan_id, 'noop', false);
end;
$$;

-- ═══ 3 · Permisos ═════════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_cashflow_units(text, jsonb, text[]) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_cashflow_items(jsonb, integer) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_cashflow_plan(uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_cashflow_line(uuid, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_cashflow_month(uuid, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_write_cashflow(uuid, jsonb, jsonb, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_cashflow_excluded(text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_reset_cashflow(uuid, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_write_cashflow(uuid, jsonb, jsonb, jsonb, text) to yala_web;
grant execute on function public.web_cashflow_excluded(text, text) to yala_web;
grant execute on function public.web_reset_cashflow(uuid, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ═══════════════════════════════════════════════════════════════════
do $verify$
declare
  c_ops constant text[] := array['public.web_write_cashflow(uuid,jsonb,jsonb,jsonb,text)', 'public.web_cashflow_excluded(text,text)', 'public.web_reset_cashflow(uuid,text)'];
  c_common constant text[] := array['public.web_personal_entities()', 'public.web_cashflow_units(text,jsonb,text[])', 'public.web_cashflow_items(jsonb,integer)',
    'public.web_cashflow_plan(uuid)', 'public.web_cashflow_line(uuid,uuid,jsonb,text)', 'public.web_cashflow_month(uuid,uuid,jsonb,text)'];
  v_sig text;
  v_role text;
  v_tbl text;
  v_ok boolean;
begin
  if not (array['tx_items', 'cashflow_plans', 'cashflow_lines', 'cashflow_overrides'] <@ public.web_personal_entities()) then
    raise exception 'web9_19 verify: web_personal_entities() no quedó completa';
  end if;
  foreach v_sig in array c_ops loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_ok, false) then
      raise exception 'web9_19 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_19 verify: yala_web no puede ejecutar %', v_sig;
    end if;
  end loop;
  foreach v_sig in array c_ops || c_common loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_19 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_common loop
    if has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_19 verify: yala_web puede ejecutar % (es interna)', v_sig;
    end if;
  end loop;
  foreach v_tbl in array array['cashflow_plans', 'cashflow_lines', 'cashflow_overrides'] loop
    if has_table_privilege('yala_web', 'public.' || v_tbl, 'INSERT') or has_table_privilege('yala_web', 'public.' || v_tbl, 'UPDATE')
       or has_table_privilege('yala_web', 'public.' || v_tbl, 'DELETE') then
      raise exception 'web9_19 verify: yala_web escribe % a pelo', v_tbl;
    end if;
  end loop;
  raise notice 'web9_19 OK · flujo de caja: escribir, reiniciar y considerar a futuro, solo para yala_web';
end $verify$;
