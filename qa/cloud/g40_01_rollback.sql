-- g40_01 · marcha atrás de `inbox_drafts.chosen_group_id`.
--
-- Solo mientras NINGÚN borrador tenga un grupo elegido: borrarla con datos dejaría esos borradores como personales en los
-- teléfonos de la nube. Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 13` pide la columna en
-- el Merkle y daría 502 sin ella.

begin;

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.inbox_drafts in access exclusive mode;

do $$
declare
  v_count bigint := 0;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'inbox_drafts'
             and column_name = 'chosen_group_id') then
    execute 'select count(*) from public.inbox_drafts where chosen_group_id is not null' into v_count;
  end if;
  if v_count > 0 then
    raise exception 'g40_01_rollback: % borrador(es) con un grupo elegido; no se borra la columna', v_count;
  end if;
end;
$$;

alter table public.inbox_drafts drop column if exists chosen_group_id;

commit;
