-- bandeja_2_4 · marcha atrás de `inbox_drafts.ai_suggestion_raw`.
--
-- Solo mientras NINGÚN pendiente tenga la marca guardada: con datos, aborta sin tocar nada. Lo que se perdería es la marca
-- «Sugerido por Yala IA» de los pendientes que ya no caben en la preferencia, nunca un pendiente ni lo que tiene puesto.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 21` pide la columna
-- en el Merkle y daría 502 sin ella.
-- El permiso de la web se va con la columna. Idempotente.

begin;

set local lock_timeout = '5s';

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.inbox_drafts in access exclusive mode;

do $$
declare
  v_rows bigint := 0;
begin
  if exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = 'inbox_drafts' and column_name = 'ai_suggestion_raw') then
    execute 'select count(*) from public.inbox_drafts where ai_suggestion_raw is not null' into v_rows;
  end if;
  if v_rows > 0 then
    raise exception 'bandeja_2_4_rollback: % pendiente(s) con la marca guardada; no se borra la columna', v_rows;
  end if;
end;
$$;

alter table public.inbox_drafts drop column if exists ai_suggestion_raw;

commit;
