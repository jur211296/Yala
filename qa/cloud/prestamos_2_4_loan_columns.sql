-- =====================================================================================================
-- prestamos_2_4 · Grupos: un pago entre dos personas puede ser un PRÉSTAMO, con su fecha acordada
--
-- QUÉ GANA EL USUARIO. Desde 2.4 la ficha de una persona tiene «Le presté / Me prestó» (card
-- `tablero-seguimiento-de-deudas-personales-xjgs`). En el teléfono el préstamo es una liquidación marcada
-- (`SplitSettlement.isLoan`, `loanDueDate`). Sin estas columnas la marca NO viaja: el préstamo se sincroniza como un
-- pago normal (importe, sentido, fecha y nota llegan enteros), pero el otro teléfono y la otra persona no lo ven como
-- préstamo ni ven su fecha acordada. Con ellas, Diego lo ve al revés («Te prestó») en su ficha (criterio 9).
--
-- QUÉ ES. Dos columnas de `split_settlements`, en claro (una marca y una fecha, no un monto ni un texto del usuario: el
-- modelo de amenaza de G7 cifra montos y textos libres):
--   · `is_loan`       boolean NOT NULL DEFAULT false ← `SplitSettlement.isLoan` (molde de g37_01 `is_person`)
--   · `loan_due_date` timestamptz NULLABLE           ← `SplitSettlement.loanDueDate` (NULL = sin fecha acordada)
-- `loanRemindMe` NO viaja: es la preferencia de aviso de quien prestó, no un hecho del préstamo.
-- `is_loan` con default `false` sí, a diferencia de g43_01: todas las filas que ya existen son pagos normales, que es
-- exactamente lo que dice el default.
--
-- === QUÉ TOCA Y QUÉ NO ===
--   · `apply_group_delta` NO cambia: columnas en claro por `jsonb_populate_record`, como g29_01, g37_01 y g43_01.
--   · Grant de UPDATE POR COLUMNA para `authenticated` (no se hereda; sin él el push del delta entero da 42501).
--   · El reader del pull de `split_settlements` devuelve las dos AL FINAL, tras `recorded_at` de g43_01. Cambiar el
--     RETURNS TABLE exige DROP + CREATE, y el EXECUTE se re-otorga aquí.
--   · El reader de `split_expenses` no cambia.
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió) ===
--   0. g43_01 (y en producción g37_01) ya aplicadas: §1 exige el reader con `recorded_at` al final.
--   1. Esta migración.
--   2. Lado app y Worker, en un encargo aparte: `group_capability_manifest.json` v6 con las dos columnas `since: 6`,
--      `GroupsSyncCapability.columnSince`, el emisor (`GroupEntityEmissionMap`) y el apply. Hasta entonces la app 2.4
--      NO las emite (son campos solo locales) y el préstamo viaja como pago normal: nada se pierde ni se rompe.
--   Un Worker v5 con esta migración aplicada ignora las columnas extra del reader (lee por nombre).
--
-- === IDEMPOTENTE === `add column if not exists`; el reader se recrea entero. Con un reader en otra forma, o una columna
-- ya creada con OTRO tipo, aborta entera (§1 y §4). Sin md5 medido: esta sesión no tiene acceso al servidor.
--
-- Marcha atrás: `prestamos_2_4_rollback.sql`. Script: `bash qa/cloud/prestamos_2_4-remote.sh <staging|production> <state|apply|rollback>`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · el reader tiene que estar como lo dejó g43_01 (`recorded_at` al final) o ya como lo deja esta migración.
do $$
declare
  v_set text;
begin
  v_set := pg_get_function_result('public.groups_pull_rows_split_settlements(text, bigint, int, text)'::regprocedure);
  if v_set not like '%recorded_at timestamp with time zone)'
     and v_set not like '%recorded_at timestamp with time zone, is_loan boolean, loan_due_date timestamp with time zone)' then
    raise exception 'prestamos_2_4 ABORTA: groups_pull_rows_split_settlements no está como lo dejó g43_01 (%)', v_set;
  end if;
end;
$$;

-- §2 · las columnas y su grant de UPDATE (por columna, no se hereda)
alter table public.split_settlements add column if not exists is_loan boolean not null default false;
alter table public.split_settlements add column if not exists loan_due_date timestamptz;
grant update (is_loan, loan_due_date) on public.split_settlements to authenticated;

comment on column public.split_settlements.is_loan is
  'Grupos: el pago es un préstamo entre dos personas (SplitSettlement.isLoan). prestamos_2_4, 2026-12-10.';
comment on column public.split_settlements.loan_due_date is
  'Grupos: fecha acordada de devolución del préstamo (SplitSettlement.loanDueDate). NULL = sin fecha. prestamos_2_4, 2026-12-10.';

-- §3 · reader del pull con las columnas nuevas AL FINAL
drop function if exists public.groups_pull_rows_split_settlements(text, bigint, int, text);
create function public.groups_pull_rows_split_settlements(
  p_group_id text, p_after_seq bigint, p_limit int, p_key text
) returns table(
  group_id text, sync_id uuid, from_member_key text, to_member_key text, amount text, currency_code text,
  note text, date timestamptz, is_confirmed boolean, field_hlcs jsonb, hlc text, deleted boolean,
  deleted_hlc text, server_seq bigint, schema_version integer, updated_at timestamptz,
  recorded_by_member_key text, recorded_at timestamptz, is_loan boolean, loan_due_date timestamptz
) language sql security invoker stable set search_path = public, extensions as $$
  select
    t.group_id, t.sync_id, t.from_member_key, t.to_member_key,
    public.yala_try_decrypt(t.amount, p_key), t.currency_code,
    public.yala_try_decrypt(t.note, p_key), t.date, t.is_confirmed, t.field_hlcs,
    t.hlc, t.deleted, t.deleted_hlc, t.server_seq, t.schema_version, t.updated_at,
    t.recorded_by_member_key, t.recorded_at, t.is_loan, t.loan_due_date
  from public.split_settlements t
  where t.group_id = p_group_id and t.server_seq > p_after_seq
  order by t.server_seq asc
  limit p_limit
$$;

revoke all on function public.groups_pull_rows_split_settlements(text, bigint, int, text) from public, anon;
grant execute on function public.groups_pull_rows_split_settlements(text, bigint, int, text) to authenticated;

-- §4 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
begin
  if (select data_type || '/' || is_nullable || '/' || coalesce(column_default, '')
        from information_schema.columns
       where table_schema = 'public' and table_name = 'split_settlements' and column_name = 'is_loan')
     is distinct from 'boolean/NO/false' then
    raise exception 'prestamos_2_4: split_settlements.is_loan tiene que ser boolean NOT NULL DEFAULT false';
  end if;
  if (select data_type || '/' || is_nullable || '/' || coalesce(column_default, '')
        from information_schema.columns
       where table_schema = 'public' and table_name = 'split_settlements' and column_name = 'loan_due_date')
     is distinct from 'timestamp with time zone/YES/' then
    raise exception 'prestamos_2_4: split_settlements.loan_due_date tiene que ser timestamptz NULLABLE sin default';
  end if;
  if not has_column_privilege('authenticated', 'public.split_settlements', 'is_loan', 'SELECT')
     or not has_column_privilege('authenticated', 'public.split_settlements', 'is_loan', 'INSERT')
     or not has_column_privilege('authenticated', 'public.split_settlements', 'is_loan', 'UPDATE')
     or not has_column_privilege('authenticated', 'public.split_settlements', 'loan_due_date', 'SELECT')
     or not has_column_privilege('authenticated', 'public.split_settlements', 'loan_due_date', 'INSERT')
     or not has_column_privilege('authenticated', 'public.split_settlements', 'loan_due_date', 'UPDATE') then
    raise exception 'prestamos_2_4: authenticated sin SELECT/INSERT/UPDATE en las columnas nuevas';
  end if;
  if pg_get_function_result('public.groups_pull_rows_split_settlements(text, bigint, int, text)'::regprocedure)
       not like '%recorded_at timestamp with time zone, is_loan boolean, loan_due_date timestamp with time zone)' then
    raise exception 'prestamos_2_4: el reader de split_settlements no devuelve is_loan y loan_due_date al final';
  end if;
  if not has_function_privilege('authenticated',
       'public.groups_pull_rows_split_settlements(text, bigint, int, text)', 'EXECUTE') then
    raise exception 'prestamos_2_4: authenticated perdió el EXECUTE del reader';
  end if;
  raise notice 'prestamos_2_4 OK';
end;
$$;

commit;
