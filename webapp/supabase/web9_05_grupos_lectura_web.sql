-- web9_05_grupos_lectura_web (2026-12-29, YAL-836: Grupos no carga en Yala web)
--
-- QUÉ PASABA. `GET /api/grupos` respondía 503 «upstream»: el gateway (`gateway/src/web/groupsReader.ts`) pide los grupos con
-- cinco funciones `groups_pull_rows_*` y, si una falla, no devuelve ninguno. web3_01 le dio a `yala_mcp_reader` permiso de
-- ejecutar las cinco, pero cambiar las columnas que devuelve una función exige DROP + CREATE, y el DROP se lleva sus
-- permisos. Tres migraciones posteriores recrearon tres de ellas y solo se lo devolvieron a `authenticated` (el iPhone):
--   · split_groups       → g37_01_group_is_person
--   · split_expenses     → g43_01_group_activity_dates (antes, g29_01)
--   · split_settlements  → prestamos_2_4_loan_columns (antes, g29_01 y g43_01)
--
-- QUÉ HACE. Vuelve a dar EXECUTE de las cinco a `yala_mcp_reader`. `yala_web`, el rol de la web, es miembro suyo y lo
-- hereda. Nada más: ni tablas, ni políticas, ni escritura, ni `authenticated`.
--
-- POR QUÉ NO ABRE NADA. Las cinco son SECURITY INVOKER: qué filas salen lo siguen decidiendo las políticas
-- `web_reader_select` de web3_01 (token del cliente de la web y persona miembro del grupo). El conector de IA, que comparte
-- el rol, sigue sin ver ninguna.
--
-- IDEMPOTENTE, y sirve de comprobación: si falta algo de web3_01 o el resultado no es el esperado, aborta entero.
-- LO APLICA DAN, en staging y luego en producción (allí los permisos estaban igual el 2026-12-29). La sesión que lo escribió
-- no lo aplicó. No hace falta desplegar el gateway ni la web.
-- SE VUELVE A APLICAR si alguna vez se aplica una marcha atrás de g29_01, g37_01, g43_01 o prestamos_2_4: también recrean
-- estas funciones. Una migración nueva que las recree da el permiso ella misma: lo exige
-- `webapp/test/grupos-lectura-web/permisos.test.ts`.
-- Marcha atrás: web9_05_grupos_lectura_web_rollback.sql.

begin;

set local lock_timeout = '5s';

-- 1. Requisitos: lo que dejó web3_01.
do $$
declare
  t text;
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise exception 'web9_05: falta el rol yala_mcp_reader (mcp0_01)';
  end if;
  if to_regprocedure('public.yala_is_web_reader()') is null then
    raise exception 'web9_05: falta yala_is_web_reader (web3_01)';
  end if;
  foreach t in array array['split_groups', 'group_members', 'split_expenses', 'split_shares', 'split_settlements'] loop
    if to_regprocedure('public.groups_pull_rows_' || t || '(text, bigint, int, text)') is null then
      raise exception 'web9_05: falta groups_pull_rows_%', t;
    end if;
    -- Con SECURITY DEFINER la función se saltaría las políticas, y este permiso abriría los grupos de todos.
    if (select prosecdef from pg_proc where oid = to_regprocedure('public.groups_pull_rows_' || t || '(text, bigint, int, text)')) then
      raise exception 'web9_05: groups_pull_rows_% es SECURITY DEFINER', t;
    end if;
    if not (select relrowsecurity from pg_class where oid = to_regclass('public.' || t)) then
      raise exception 'web9_05: % sin RLS', t;
    end if;
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t
                    and policyname = 'web_reader_select' and cmd = 'SELECT' and qual like '%yala_is_web_reader()%') then
      raise exception 'web9_05: falta la política web_reader_select de % (web3_01)', t;
    end if;
  end loop;
end;
$$;

-- 2. El permiso.
grant execute on function
  public.groups_pull_rows_split_groups(text, bigint, int, text),
  public.groups_pull_rows_group_members(text, bigint, int, text),
  public.groups_pull_rows_split_expenses(text, bigint, int, text),
  public.groups_pull_rows_split_shares(text, bigint, int, text),
  public.groups_pull_rows_split_settlements(text, bigint, int, text)
  to yala_mcp_reader;

-- 3. Comprobaciones: si algo no quedó como se espera, se deshace todo.
do $$
declare
  t text;
  f regprocedure;
  rol text;
begin
  foreach t in array array['split_groups', 'group_members', 'split_expenses', 'split_shares', 'split_settlements'] loop
    f := to_regprocedure('public.groups_pull_rows_' || t || '(text, bigint, int, text)');
    foreach rol in array array['yala_mcp_reader', 'yala_web', 'authenticated'] loop
      if not exists (select 1 from pg_roles where rolname = rol) then
        raise exception 'web9_05: falta el rol %', rol;
      end if;
      if not has_function_privilege(rol, f, 'EXECUTE') then
        raise exception 'web9_05: % no puede ejecutar %', rol, f;
      end if;
    end loop;
    if has_function_privilege('anon', f, 'EXECUTE') then
      raise exception 'web9_05: anon puede ejecutar %', f;
    end if;
    if not has_table_privilege('yala_web', 'public.' || t, 'SELECT') then
      raise exception 'web9_05: yala_web no lee % (web3_01)', t;
    end if;
  end loop;
  raise notice 'web9_05 OK · la web vuelve a leer las cinco partes de Grupos';
end;
$$;

commit;
