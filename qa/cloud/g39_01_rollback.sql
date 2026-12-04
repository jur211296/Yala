-- g39_01 · marcha atrás de `tx_items.subcategory_from_group_id`.
--
-- Solo mientras NINGÚN registro la tenga puesta: borrarla con datos dejaría a los teléfonos de la nube sin saber qué
-- categorías puso el grupo, y conservarían para siempre las que hoy siguen al grupo. Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 12` pide la columna en
-- el Merkle y daría 502 sin ella.

begin;

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.tx_items in access exclusive mode;

do $$
declare
  v_count bigint := 0;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tx_items'
             and column_name = 'subcategory_from_group_id') then
    execute 'select count(*) from public.tx_items where subcategory_from_group_id is not null' into v_count;
  end if;
  if v_count > 0 then
    raise exception 'g39_01_rollback: % registro(s) con la categoría del grupo apuntada; no se borra la columna', v_count;
  end if;
end;
$$;

alter table public.tx_items drop column if exists subcategory_from_group_id;

commit;
