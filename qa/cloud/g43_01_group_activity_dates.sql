-- =====================================================================================================
-- g43_01 · Grupos: cuándo se editó un gasto y cuándo se registró una liquidación viajan por el canal
--
-- QUÉ GANA EL USUARIO. El recordatorio de deuda («👋 Te recordamos que le debes S/ 50 a Ana…») cuenta desde el último
-- gasto o pago entre las dos personas y desde 2.4 dice su fecha («Última actividad: 2 de noviembre.»). Hasta hoy
-- contaba con la fecha que TECLEA la persona: un pago en efectivo del 1 de agosto registrado el 15 de septiembre
-- dejaba la deuda «quieta desde hace 45 días» y el aviso podía salir minutos después de registrarlo; editar hoy un gasto
-- de hace dos meses tampoco movía el reloj. Ticket `groups-settlement-reminder-stale-clock` (notificaciones 2.4, parte 3).
--
-- QUÉ ES. Dos columnas `timestamptz` NULLABLE, en claro como `date` y `created_at` (una hora, no un monto ni un texto del
-- usuario: el modelo de amenaza de G7 cifra montos y textos libres):
--   · `split_expenses.edited_at`     ← `SplitExpense.editedAt`      (hora del sistema de la última edición)
--   · `split_settlements.recorded_at` ← `SplitSettlement.recordedAt` (hora del sistema del registro)
-- NULL = no se sabe (filas anteriores, o escritas por una app que no la conoce): el teléfono cae a `created_at` y a
-- `date`, que es lo que medía antes. NULLABLE y no `default now()`, a propósito: un default rellenaría TODAS las filas
-- que ya existen con la hora de la migración, y esa deuda parecería recién movida en todos los teléfonos.
-- `edited_at` y no `updated_at`: `updated_at` ya existe y es una columna del sistema que no viaja
-- (`GROUP_SERVER_AUTHORED` en `gateway/src/groups/canon.ts`).
--
-- === QUÉ TOCA Y QUÉ NO ===
--   · `apply_group_delta` NO cambia: las columnas en claro entran por `jsonb_populate_record` (v_plain_fields), y
--     ninguna de las dos es † (no va en `v_tcols`). Igual que g29_01 y g37_01.
--   · El UPDATE de `authenticated` es POR COLUMNA en las tablas de Grupos (hallazgo #1 de G1) y NO se hereda: sin el
--     grant, el push daría 42501 → `yala_not_authorized` y se rechazaría el delta ENTERO. INSERT y SELECT sí se heredan.
--   · Los readers del pull devuelven columnas explícitas: la nueva va AL FINAL (el gateway lee por nombre). Cambiar el
--     RETURNS TABLE exige DROP + CREATE, y el DROP se lleva el EXECUTE: se re-otorga aquí, en la misma transacción.
--   · `web_add_group_settlement` (web3_02) no cambia: delega en `apply_group_delta`. El Worker v5 manda `recorded_at`.
--   · Los triggers por fila (`opening_balance_guard`, `expense_author_from_v2_clients`, `cap_future_hlc`) no cambian.
--     Una edición desde una app v4 no manda `edited_at` y la columna conserva la de antes: ese gasto cuenta como antes
--     de 2.4 (residual aceptado: nunca adelanta un aviso, solo no lo retrasa).
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan) ===
--   1. Esta migración. En PRODUCCIÓN, solo después de g37_01 (la v4, hoy solo en staging): el Worker v5 lleva también
--      `split_groups.is_person`, y `check-groups-columns-applied.mjs` del predeploy no le deja desplegar sin ella.
--   2. El Worker con `group_capability_manifest.json` v5 (las dos columnas con `since: 5`). Al revés, el Merkle y el pull
--      del Worker pedirían al reader una columna que no devuelve.
--   3. La app. Declara la versión que el Worker ANUNCIA (`GroupsSyncCapability`): contra un Worker v4 no emite ni hashea
--      las columnas, así que puede salir antes que 1-2; lo que no subió lo re-emite al cruzar a v5.
--   Un Worker v4 con esta migración aplicada ignora la columna extra del reader (lee por nombre): orden 1 → 2 sin hueco.
--
-- === IDEMPOTENTE === `add column if not exists`; los readers se recrean enteros. Con un reader en una forma que no es
-- la de g29_01 ni la de llegada, o con una columna ya creada con OTRO tipo, aborta entera (§1 y §4). No hay md5 medido:
-- esta sesión no tiene acceso al servidor (lo aplica Dan), así que §1 comprueba la FORMA del reader, no su cuerpo.
--
-- Marcha atrás: `g43_01_rollback.sql`. Script: `bash qa/cloud/g43_01-remote.sh <staging|production> <state|apply|rollback>`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · los readers tienen que estar como los dejó g29_01 (autor al final) o ya como los deja esta migración.
do $$
declare
  v_exp text;
  v_set text;
begin
  v_exp := pg_get_function_result('public.groups_pull_rows_split_expenses(text, bigint, int, text)'::regprocedure);
  v_set := pg_get_function_result('public.groups_pull_rows_split_settlements(text, bigint, int, text)'::regprocedure);
  if v_exp not like '%last_edited_by_member_key text)'
     and v_exp not like '%last_edited_by_member_key text, edited_at timestamp with time zone)' then
    raise exception 'g43_01 ABORTA: groups_pull_rows_split_expenses no está como lo dejó g29_01 (%)', v_exp;
  end if;
  if v_set not like '%recorded_by_member_key text)'
     and v_set not like '%recorded_by_member_key text, recorded_at timestamp with time zone)' then
    raise exception 'g43_01 ABORTA: groups_pull_rows_split_settlements no está como lo dejó g29_01 (%)', v_set;
  end if;
end;
$$;

-- §2 · las columnas y su grant de UPDATE (por columna, no se hereda)
alter table public.split_expenses add column if not exists edited_at timestamptz;
alter table public.split_settlements add column if not exists recorded_at timestamptz;
grant update (edited_at) on public.split_expenses to authenticated;
grant update (recorded_at) on public.split_settlements to authenticated;

comment on column public.split_expenses.edited_at is
  'Grupos: hora del sistema de la última edición del gasto (SplitExpense.editedAt). NULL = no se sabe. g43_01, 2026-12-09.';
comment on column public.split_settlements.recorded_at is
  'Grupos: hora del sistema en que se registró la liquidación (SplitSettlement.recordedAt). NULL = no se sabe. g43_01, 2026-12-09.';

-- §3 · readers del pull con la columna nueva AL FINAL
drop function if exists public.groups_pull_rows_split_expenses(text, bigint, int, text);
create function public.groups_pull_rows_split_expenses(
  p_group_id text, p_after_seq bigint, p_limit int, p_key text
) returns table(
  group_id text, sync_id uuid, amount text, currency_code text, expense_description text,
  note text, date timestamptz, created_at timestamptz, paid_by_member_key text, split_type text,
  is_settled boolean, is_opening_balance boolean, subcategory_name text, field_hlcs jsonb,
  hlc text, deleted boolean, deleted_hlc text, server_seq bigint, schema_version integer, updated_at timestamptz,
  last_edited_by_member_key text, edited_at timestamptz
) language sql security invoker stable set search_path = public, extensions as $$
  select
    t.group_id, t.sync_id,
    public.yala_try_decrypt(t.amount, p_key), t.currency_code,
    public.yala_try_decrypt(t.expense_description, p_key),
    public.yala_try_decrypt(t.note, p_key),
    t.date, t.created_at, t.paid_by_member_key, t.split_type,
    t.is_settled, t.is_opening_balance, t.subcategory_name, t.field_hlcs,
    t.hlc, t.deleted, t.deleted_hlc, t.server_seq, t.schema_version, t.updated_at,
    t.last_edited_by_member_key, t.edited_at
  from public.split_expenses t
  where t.group_id = p_group_id and t.server_seq > p_after_seq
  order by t.server_seq asc
  limit p_limit
$$;

drop function if exists public.groups_pull_rows_split_settlements(text, bigint, int, text);
create function public.groups_pull_rows_split_settlements(
  p_group_id text, p_after_seq bigint, p_limit int, p_key text
) returns table(
  group_id text, sync_id uuid, from_member_key text, to_member_key text, amount text, currency_code text,
  note text, date timestamptz, is_confirmed boolean, field_hlcs jsonb, hlc text, deleted boolean,
  deleted_hlc text, server_seq bigint, schema_version integer, updated_at timestamptz,
  recorded_by_member_key text, recorded_at timestamptz
) language sql security invoker stable set search_path = public, extensions as $$
  select
    t.group_id, t.sync_id, t.from_member_key, t.to_member_key,
    public.yala_try_decrypt(t.amount, p_key), t.currency_code,
    public.yala_try_decrypt(t.note, p_key), t.date, t.is_confirmed, t.field_hlcs,
    t.hlc, t.deleted, t.deleted_hlc, t.server_seq, t.schema_version, t.updated_at,
    t.recorded_by_member_key, t.recorded_at
  from public.split_settlements t
  where t.group_id = p_group_id and t.server_seq > p_after_seq
  order by t.server_seq asc
  limit p_limit
$$;

revoke all on function
  public.groups_pull_rows_split_expenses(text, bigint, int, text),
  public.groups_pull_rows_split_settlements(text, bigint, int, text)
  from public, anon;
grant execute on function
  public.groups_pull_rows_split_expenses(text, bigint, int, text),
  public.groups_pull_rows_split_settlements(text, bigint, int, text)
  to authenticated;

-- §4 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  r record;
begin
  for r in select * from (values ('split_expenses', 'edited_at'),
                                 ('split_settlements', 'recorded_at')) v(t, c) loop
    if (select data_type from information_schema.columns
         where table_schema = 'public' and table_name = r.t and column_name = r.c)
       is distinct from 'timestamp with time zone' then
      raise exception 'g43_01: %.% no es timestamptz', r.t, r.c;
    end if;
    if (select is_nullable from information_schema.columns
         where table_schema = 'public' and table_name = r.t and column_name = r.c) is distinct from 'YES'
       or (select column_default from information_schema.columns
            where table_schema = 'public' and table_name = r.t and column_name = r.c) is not null then
      raise exception 'g43_01: %.% tiene que ser NULLABLE y sin default (las filas de antes son «no se sabe»)', r.t, r.c;
    end if;
    if not has_column_privilege('authenticated', 'public.' || r.t, r.c, 'SELECT')
       or not has_column_privilege('authenticated', 'public.' || r.t, r.c, 'INSERT')
       or not has_column_privilege('authenticated', 'public.' || r.t, r.c, 'UPDATE') then
      raise exception 'g43_01: authenticated sin SELECT/INSERT/UPDATE en %.%', r.t, r.c;
    end if;
  end loop;
  if pg_get_function_result('public.groups_pull_rows_split_expenses(text, bigint, int, text)'::regprocedure)
       not like '%last_edited_by_member_key text, edited_at timestamp with time zone)' then
    raise exception 'g43_01: el reader de split_expenses no devuelve edited_at al final';
  end if;
  if pg_get_function_result('public.groups_pull_rows_split_settlements(text, bigint, int, text)'::regprocedure)
       not like '%recorded_by_member_key text, recorded_at timestamp with time zone)' then
    raise exception 'g43_01: el reader de split_settlements no devuelve recorded_at al final';
  end if;
  if not has_function_privilege('authenticated', 'public.groups_pull_rows_split_expenses(text, bigint, int, text)', 'EXECUTE')
     or not has_function_privilege('authenticated', 'public.groups_pull_rows_split_settlements(text, bigint, int, text)', 'EXECUTE')
     or has_function_privilege('anon', 'public.groups_pull_rows_split_expenses(text, bigint, int, text)', 'EXECUTE')
     or has_function_privilege('anon', 'public.groups_pull_rows_split_settlements(text, bigint, int, text)', 'EXECUTE') then
    raise exception 'g43_01: EXECUTE de los readers mal otorgado';
  end if;
  raise notice 'g43_01 OK';
end;
$$;

commit;
