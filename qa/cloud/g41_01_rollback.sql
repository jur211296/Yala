-- g41_01 · marcha atrás de `scheduled_payments.brand_logo_id`.
--
-- Solo mientras NINGÚN pago tenga un logo elegido a mano: borrarla con datos devolvería esos pagos al logo automático en
-- los teléfonos de la nube. Con datos, aborta sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 14` pide la columna en
-- el Merkle y daría 502 sin ella.

begin;

-- El conteo y el `drop` bajo el MISMO lock (el molde de g18_01_rollback).
lock table public.scheduled_payments in access exclusive mode;

do $$
declare
  v_count bigint := 0;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'scheduled_payments'
             and column_name = 'brand_logo_id') then
    execute 'select count(*) from public.scheduled_payments where brand_logo_id is not null' into v_count;
  end if;
  if v_count > 0 then
    raise exception 'g41_01_rollback: % pago(s) con un logo elegido; no se borra la columna', v_count;
  end if;
end;
$$;

alter table public.scheduled_payments drop column if exists brand_logo_id;

commit;
