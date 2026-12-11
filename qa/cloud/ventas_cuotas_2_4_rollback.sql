-- ventas_cuotas_2_4 · marcha atrás de las columnas de la venta en cuotas (`scheduled_payments.sale_*`).
--
-- Solo mientras NINGUNA fila tenga valor en ellas: borrarlas con datos quitaría las ventas en los teléfonos de la nube.
-- Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 18` pide las columnas
-- en el Merkle y daría 502 sin ellas.

begin;

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.scheduled_payments in access exclusive mode;

do $$
declare
  v_sp bigint := 0;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'scheduled_payments'
             and column_name = 'sale_total') then
    execute 'select count(*) from public.scheduled_payments where sale_total is not null
               or sale_installment_count is not null or sale_first_due_date is not null
               or sale_counts_as is not null or sale_person_zone_id is not null' into v_sp;
  end if;
  if v_sp > 0 then
    raise exception 'ventas_cuotas_2_4_rollback: % venta(s) con datos; no se borran las columnas', v_sp;
  end if;
end;
$$;

alter table public.scheduled_payments drop column if exists sale_total;
alter table public.scheduled_payments drop column if exists sale_installment_count;
alter table public.scheduled_payments drop column if exists sale_first_due_date;
alter table public.scheduled_payments drop column if exists sale_counts_as;
alter table public.scheduled_payments drop column if exists sale_person_zone_id;

commit;
