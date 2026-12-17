-- web4_01_metas_lectura (2026-12-17, lote 13 de Yala web: Metas de ahorro en Planificación)
--
-- QUÉ HACE. Deja que el rol de solo lectura `yala_mcp_reader` (la web y el conector de IA) LEA las metas de ahorro de
-- la persona: `SELECT` sobre `savings_goals` y una política que solo deja ver las filas propias, la misma que tienen las
-- otras nueve tablas que ya lee (`mcp_reader_select_own`, mcp0_01). Ninguna escritura: el rol sigue sin INSERT, UPDATE
-- ni DELETE en ninguna tabla.
--
-- SIN ESTO la web no se rompe: `/api/metas` recibe 42501, contesta `disponible: false` y el chip Metas dice que aún no
-- está en la web. Presupuestos, Pagos y Cuotas no leen esta tabla.
--
-- REQUISITO. La tabla la crea `qa/cloud/metas_2_4_tables.sql` (Metas 2.4). Si no está, este fichero aborta sin tocar
-- nada. Las columnas que también lee la web (`accounts.annual_yield_rate`, `tx_items.meta_ref`) ya las cubre el
-- `SELECT` de tabla que el rol tiene sobre `accounts` y `tx_items`.
--
-- IDEMPOTENTE. Se puede aplicar dos veces: el GRANT no duplica y la política se crea solo si falta.
-- LO APLICA DAN, en staging y luego en producción. La sesión que lo escribió no lo aplicó.
-- Marcha atrás: web4_01_rollback.sql.

begin;

set local lock_timeout = '5s';

do $$
begin
  if to_regclass('public.savings_goals') is null then
    raise exception 'web4_01: falta public.savings_goals; aplica antes qa/cloud/metas_2_4_tables.sql';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise exception 'web4_01: falta el rol yala_mcp_reader (mcp0_01)';
  end if;
end;
$$;

-- 1. Solo SELECT.
grant select on public.savings_goals to yala_mcp_reader;

-- 2. Solo las filas propias. `(select auth.uid())` se evalúa una vez por consulta, no por fila.
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'savings_goals' and policyname = 'mcp_reader_select_own'
  ) then
    create policy mcp_reader_select_own on public.savings_goals for select to yala_mcp_reader
      using ((select auth.uid()) = user_id);
  end if;
end;
$$;

-- 3. Comprobaciones: si algo no quedó como se espera, se deshace todo.
do $$
begin
  if not has_table_privilege('yala_mcp_reader', 'public.savings_goals', 'SELECT') then
    raise exception 'web4_01: yala_mcp_reader no lee savings_goals';
  end if;
  if has_table_privilege('yala_mcp_reader', 'public.savings_goals', 'INSERT')
     or has_table_privilege('yala_mcp_reader', 'public.savings_goals', 'UPDATE')
     or has_table_privilege('yala_mcp_reader', 'public.savings_goals', 'DELETE') then
    raise exception 'web4_01: yala_mcp_reader puede escribir en savings_goals';
  end if;
  if not exists (
    select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname = 'savings_goals' and c.relrowsecurity
  ) then
    raise exception 'web4_01: savings_goals sin RLS';
  end if;
  raise notice 'web4_01 OK · yala_mcp_reader lee savings_goals, solo filas propias y sin escritura';
end;
$$;

commit;
