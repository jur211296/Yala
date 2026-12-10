-- cuotas_2_4 · marcha atrás de las columnas de compras en cuotas (`tx_items`) y préstamos del banco
-- (`scheduled_payments`).
--
-- Solo mientras NINGUNA fila tenga valor en ellas: borrarlas con datos quitaría las cuotas y los préstamos en los
-- teléfonos de la nube. Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 15` pide las columnas
-- en el Merkle y daría 502 sin ellas.

begin;

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.tx_items in access exclusive mode;
lock table public.scheduled_payments in access exclusive mode;

do $$
declare
  v_tx bigint := 0;
  v_sp bigint := 0;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tx_items'
             and column_name = 'installment_count') then
    execute 'select count(*) from public.tx_items where installment_count is not null
               or installment_annual_rate is not null or installment_first_due_date is not null' into v_tx;
  end if;
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'scheduled_payments'
             and column_name = 'loan_principal') then
    execute 'select count(*) from public.scheduled_payments where loan_principal is not null
               or loan_annual_rate is not null or loan_installment_count is not null
               or loan_first_due_date is not null' into v_sp;
  end if;
  if v_tx > 0 or v_sp > 0 then
    raise exception 'cuotas_2_4_rollback: % compra(s) en cuotas y % préstamo(s) con datos; no se borran las columnas',
      v_tx, v_sp;
  end if;
end;
$$;

alter table public.tx_items drop column if exists installment_count;
alter table public.tx_items drop column if exists installment_annual_rate;
alter table public.tx_items drop column if exists installment_first_due_date;
alter table public.scheduled_payments drop column if exists loan_principal;
alter table public.scheduled_payments drop column if exists loan_annual_rate;
alter table public.scheduled_payments drop column if exists loan_installment_count;
alter table public.scheduled_payments drop column if exists loan_first_due_date;

commit;
