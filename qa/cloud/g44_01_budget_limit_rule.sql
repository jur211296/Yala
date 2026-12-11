-- =====================================================================================================
-- g44_01 · la regla del límite de un presupuesto: `budgets.limit_rule` y `budgets.limit_rule_percent` (manifest v15)
--
-- QUÉ GANA EL USUARIO. Si eliges que el límite de un presupuesto mensual siga lo que ganas (un porcentaje) o lo que
-- gastas, tu otro dispositivo en la nube calcula el mismo límite. Por iCloud ya viajaba en `CD_limitRule` y
-- `CD_limitRulePercent`. En Modo Nube, sin estas columnas, el otro dispositivo veía el monto escrito.
--
-- QUÉ ES. Dos columnas NULLABLE en `budgets`, sin CHECK:
--   · limit_rule          text           — `incomePercent` o `typicalSpending`. NULL = fijo, como todo presupuesto de
--                                          antes: la app emite NULL para «fijo», así el Merkle cuadra sin reescribir filas.
--   · limit_rule_percent  numeric(18,4)  — el porcentaje de «según lo que ganas» (0…100). NULL = 0.
-- Sin CHECK por lo mismo que g32_01, g40_01 y g41_01: un teléfono más nuevo con una regla que este servidor no conoce no
-- puede ver rechazada la fila ENTERA. La app lee una regla que no entiende como fija.
-- El valor por defecto es NULL a propósito (y no `'fixed'` NOT NULL): `apply_delta` escribe con
-- `jsonb_populate_record`, y un teléfono v14 que crea un presupuesto no manda la columna.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g41_01)
--   · Grants a nivel TABLA para `authenticated`: las columnas los heredan. El §2 lo comprueba y aborta si no.
--   · El rol de lectura del conector de IA (`yala_mcp_reader`) lee `budgets` con grant de tabla: el §2 solo lo informa.
--     Son la regla y un porcentaje, sin dato personal.
--   · `apply_delta` escribe con `jsonb_populate_record`: una columna nueva no cambia su cuerpo.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--
-- === EL ORDEN DE DESPLIEGUE ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 15` (staging, luego producción). Al revés, el Merkle del Worker pediría las
--      columnas a PostgREST en una tabla que no las tiene → 502 en cada verificación de cada teléfono que hable v15.
--   3. La app. La app declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v14 no emite ni hashea
--      las columnas (apunta el presupuesto y lo sube al llegar la v15), así que puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con una columna ya creada con OTRO tipo aborta (§2).
--
-- Marcha atrás: `g44_01_rollback.sql` (solo mientras ningún presupuesto tenga una regla guardada).
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · las columnas
alter table public.budgets add column if not exists limit_rule text;
alter table public.budgets add column if not exists limit_rule_percent numeric(18,4);

comment on column public.budgets.limit_rule is
  'Cómo se fija el límite: incomePercent o typicalSpending. NULL = fijo. g44_01, 2026-12-10.';
comment on column public.budgets.limit_rule_percent is
  'Porcentaje de «según lo que ganas» (0…100). NULL = 0. g44_01, 2026-12-10.';

-- §2 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  v_col text;
  v_expected text;
  v_type text;
  v_nullable text;
  v_scale int;
begin
  foreach v_col in array array['limit_rule', 'limit_rule_percent'] loop
    v_expected := case v_col when 'limit_rule' then 'text' else 'numeric' end;
    select data_type, is_nullable, numeric_scale into v_type, v_nullable, v_scale
      from information_schema.columns
     where table_schema = 'public' and table_name = 'budgets' and column_name = v_col;
    if v_type is distinct from v_expected then
      raise exception 'g44_01: budgets.% existe con tipo % (se esperaba %)', v_col, v_type, v_expected;
    end if;
    if v_col = 'limit_rule_percent' and v_scale is distinct from 4 then
      raise exception 'g44_01: budgets.limit_rule_percent tiene escala % (se esperaba 4)', v_scale;
    end if;
    if v_nullable <> 'YES' then
      raise exception 'g44_01: budgets.% no es nullable', v_col;
    end if;
    if not has_column_privilege('authenticated', 'public.budgets', v_col, 'SELECT')
       or not has_column_privilege('authenticated', 'public.budgets', v_col, 'INSERT')
       or not has_column_privilege('authenticated', 'public.budgets', v_col, 'UPDATE') then
      raise exception 'g44_01: authenticated no hereda SELECT/INSERT/UPDATE en budgets.%', v_col;
    end if;
    if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
      raise notice 'g44_01 · yala_mcp_reader lee budgets.%: %', v_col,
        has_column_privilege('yala_mcp_reader', 'public.budgets', v_col, 'SELECT');
    end if;
  end loop;
  raise notice 'g44_01 OK · budgets.limit_rule text y limit_rule_percent numeric(18,4), nullables, grants heredados';
end;
$$;

commit;
