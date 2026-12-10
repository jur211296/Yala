-- g44_01 · marcha atrás de `budgets.limit_rule` y `budgets.limit_rule_percent`.
--
-- Solo mientras NINGÚN presupuesto tenga una regla guardada: borrarlas con datos devolvería esos presupuestos al monto
-- fijo en los teléfonos de la nube. Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 15` pide las columnas
-- en el Merkle y daría 502 sin ellas.

begin;

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.budgets in access exclusive mode;

do $$
declare
  v_count bigint := 0;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'budgets'
             and column_name = 'limit_rule') then
    execute 'select count(*) from public.budgets where limit_rule is not null' into v_count;
  end if;
  if v_count > 0 then
    raise exception 'g44_01_rollback: % presupuesto(s) con una regla del límite; no se borran las columnas', v_count;
  end if;
end;
$$;

alter table public.budgets drop column if exists limit_rule_percent;
alter table public.budgets drop column if exists limit_rule;

commit;
