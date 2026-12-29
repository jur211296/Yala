-- web8_04_flujo_lectura (2026-12-29, Yala web: Reportes › Flujo de caja)
--
-- QUÉ HACE. Deja que el rol de solo lectura `yala_mcp_reader` (la web y el conector de IA) LEA el plan de flujo de caja
-- de la persona: `SELECT` sobre `cashflow_plans`, `cashflow_lines` y `cashflow_overrides`, y en cada una la política que
-- solo deja ver las filas propias (`mcp_reader_select_own`), la misma de las demás tablas que ya lee. Ninguna escritura.
-- `yala_web` es miembro de `yala_mcp_reader`, así que hereda esta lectura y nada más.
-- Decisión de Jürgen del 2026-12-29 («Web y la IA», card YAL-812).
--
-- SIN ESTO la web no se rompe: `/api/flujo-de-caja` recibe 42501, contesta `disponible: false` y la pestaña dice «Aquí
-- todavía no puedes ver tu flujo de caja». El conector no tiene hoy ninguna herramienta que lea estas tablas.
--
-- CATÁLOGO DE STAGING, leído el 2026-12-29 sin aplicar nada: las tres tablas existen con RLS, tienen las columnas que
-- lee la web, sus políticas se llaman `<tabla>_select|insert|update|delete` y ninguna `mcp_reader_select_own`.
--
-- IDEMPOTENTE. Se puede aplicar dos veces: el GRANT no duplica y cada política se crea solo si falta. Si ya hay una con
-- ese nombre y otra condición, la comprobación final aborta y no queda nada a medias.
-- LO APLICA DAN, en staging y luego en producción. La sesión que lo escribió no lo aplicó.
-- Marcha atrás: web8_04_rollback.sql.

begin;

set local lock_timeout = '5s';

-- 1. Requisitos: el rol, y las tablas con RLS y con las columnas que lee la web (`webapp/src/worker/lecturas/flujo.ts`).
do $$
declare
  r record;
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise exception 'web8_04: falta el rol yala_mcp_reader (mcp0_01)';
  end if;
  for r in
    select * from (values
      ('cashflow_plans', array['user_id', 'sync_id', 'deleted', 'default_months_ahead', 'default_months_back', 'show_other_expenses', 'created_at']),
      ('cashflow_lines', array['user_id', 'sync_id', 'deleted', 'name', 'is_income', 'sort_order', 'is_enabled', 'estimation_method', 'manual_amount',
                               'custom_months_raw', 'amount_changes_raw', 'scheduled_payment_ids_raw', 'limit_extra_amount', 'limit_currency_code',
                               'limit_foreign_amount', 'category_ref', 'subcategory_ref', 'scheduled_payment_ref', 'plan_ref']),
      ('cashflow_overrides', array['user_id', 'sync_id', 'deleted', 'month_key', 'amount', 'line_ref'])
    ) as t(tabla, columnas)
  loop
    if to_regclass('public.' || r.tabla) is null then
      raise exception 'web8_04: falta public.%', r.tabla;
    end if;
    if not (select c.relrowsecurity from pg_class c where c.oid = to_regclass('public.' || r.tabla)) then
      raise exception 'web8_04: % sin RLS', r.tabla;
    end if;
    if exists (
      select 1 from unnest(r.columnas) as col
      where not exists (
        select 1 from pg_attribute a
        where a.attrelid = to_regclass('public.' || r.tabla) and a.attname = col and not a.attisdropped
      )
    ) then
      raise exception 'web8_04: a % le faltan columnas que lee la web', r.tabla;
    end if;
  end loop;
end;
$$;

-- 2. Solo SELECT.
grant select on public.cashflow_plans, public.cashflow_lines, public.cashflow_overrides to yala_mcp_reader;

-- 3. Solo las filas propias. `(select auth.uid())` se evalúa una vez por consulta, no por fila.
do $$
declare
  tabla text;
begin
  foreach tabla in array array['cashflow_plans', 'cashflow_lines', 'cashflow_overrides'] loop
    if not exists (
      select 1 from pg_policies
      where schemaname = 'public' and tablename = tabla and policyname = 'mcp_reader_select_own'
    ) then
      execute format(
        'create policy mcp_reader_select_own on public.%I for select to yala_mcp_reader using ((select auth.uid()) = user_id)',
        tabla
      );
    end if;
  end loop;
end;
$$;

-- 4. Comprobaciones: si algo no quedó como se espera, se deshace todo.
do $$
declare
  tabla text;
  permiso text;
begin
  foreach tabla in array array['cashflow_plans', 'cashflow_lines', 'cashflow_overrides'] loop
    if not has_table_privilege('yala_mcp_reader', 'public.' || tabla, 'SELECT') then
      raise exception 'web8_04: yala_mcp_reader no lee %', tabla;
    end if;
    foreach permiso in array array['INSERT', 'UPDATE', 'DELETE', 'TRUNCATE'] loop
      if has_table_privilege('yala_mcp_reader', 'public.' || tabla, permiso) then
        raise exception 'web8_04: yala_mcp_reader tiene % en %', permiso, tabla;
      end if;
    end loop;
    if has_any_column_privilege('yala_mcp_reader', 'public.' || tabla, 'INSERT, UPDATE') then
      raise exception 'web8_04: yala_mcp_reader puede escribir en alguna columna de %', tabla;
    end if;
    if not exists (
      select 1 from pg_policies
      where schemaname = 'public' and tablename = tabla and policyname = 'mcp_reader_select_own'
        and cmd = 'SELECT' and permissive = 'PERMISSIVE' and roles = array['yala_mcp_reader']::name[]
        and regexp_replace(qual, '\s', '', 'g') = '((SELECTauth.uid()ASuid)=user_id)'
    ) then
      raise exception 'web8_04: la política mcp_reader_select_own de % no es la de filas propias', tabla;
    end if;
  end loop;
  raise notice 'web8_04 OK · yala_mcp_reader lee el plan de flujo de caja, solo filas propias y sin escritura';
end;
$$;

commit;
