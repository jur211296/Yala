-- =====================================================================================================
-- prestamos_2_4 · ROLLBACK · quita `split_settlements.is_loan` y `loan_due_date` y devuelve el reader del pull a la forma
-- de g43_01 (`recorded_at` al final). Se lleva la marca de préstamo de las filas que ya la tuvieran: el préstamo queda
-- como un pago normal, que es lo que la app 2.4 ya hace sin las columnas.
-- Script: `bash qa/cloud/prestamos_2_4-remote.sh <staging|production> rollback`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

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

revoke all on function public.groups_pull_rows_split_settlements(text, bigint, int, text) from public, anon;
grant execute on function public.groups_pull_rows_split_settlements(text, bigint, int, text) to authenticated;

alter table public.split_settlements drop column if exists is_loan;
alter table public.split_settlements drop column if exists loan_due_date;

commit;
