-- devoluciones_2_4 · marcha atrás de `tx_items.refund_bag_id`.
--
-- Solo mientras NINGÚN registro tenga la unión guardada: borrarla con datos separaría los gastos de sus devoluciones en
-- los teléfonos de la nube y las categorías volverían a contar el total. Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 20` pide la columna
-- en el Merkle y daría 502 sin ella.
-- Los permisos de la columna se van con ella. Idempotente.

begin;

set local lock_timeout = '5s';

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.tx_items in access exclusive mode;

do $$
declare
  v_rows bigint := 0;
begin
  if exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = 'tx_items' and column_name = 'refund_bag_id') then
    execute 'select count(*) from public.tx_items where refund_bag_id is not null' into v_rows;
  end if;
  if v_rows > 0 then
    raise exception 'devoluciones_2_4_rollback: % registro(s) con la unión guardada; no se borra la columna', v_rows;
  end if;
end;
$$;

alter table public.tx_items drop column if exists refund_bag_id;

commit;
