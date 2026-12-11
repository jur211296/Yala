-- =====================================================================================================
-- ventas_cuotas_2_4 · ventas en cuotas (manifest v18, `SyncCapability.ventasCuotasSince`)
--
-- QUÉ GANA EL USUARIO. Desde 2.4 algo que vendiste y te pagan en cuotas se registra en Cuotas → Ventas, con la persona
-- que te paga (opcional) y si cuenta como ingreso o como «me están devolviendo». Por iCloud los datos ya viajan en sus
-- `CD_`. En Modo Nube, sin estas columnas, el otro dispositivo vería la venta como un ingreso mensual suelto, sin total,
-- sin avance y sin persona.
--
-- QUÉ ES. Cinco columnas NULLABLE en `scheduled_payments`, sin default: NULL = no es una venta, como toda fila de antes.
-- Sin CHECK, por lo mismo que g41_01: un CHECK rechazaría la fila ENTERA de un teléfono con un valor que este servidor no
-- espera.
--     · sale_total             numeric(18,4)  ← `ScheduledPayment.saleTotal` (lo que te pagan en total)
--     · sale_installment_count integer        ← `saleInstallmentCount` (en cuántas cuotas)
--     · sale_first_due_date    timestamptz    ← `saleFirstDueDate` (la fecha de la cuota 1)
--     · sale_counts_as         text           ← `saleCountsAs` (`repayment` = «me están devolviendo»; NULL = ingreso)
--     · sale_person_zone_id    text           ← `salePersonZoneID` (el grupo de dos de la persona; NULL = sin persona)
--
-- La v17 la toma Metas 2.4 (PR #1434). Si al desplegar esto el Worker sale de `2.4` sin las columnas de Metas, el
-- manifest dirá 18 igual: despliega antes las de Metas (su `*_columns.sql`) o las dos en la misma ventana.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g41_01 y cuotas_2_4)
--   · Grants a nivel TABLA para `authenticated`: las columnas los heredan. El §2 lo comprueba y aborta si no.
--   · `apply_delta` escribe con `jsonb_populate_record`: una columna nueva no cambia su cuerpo.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--   · `yala_mcp_reader` (conector de IA) solo se informa en el §2.
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió) ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 18` (staging, luego producción). Al revés, el Merkle del Worker pediría las
--      columnas a PostgREST en una tabla que no las tiene → 502 en cada verificación de cada teléfono que hable v18.
--   3. La app. La app declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v16 no emite ni hashea
--      las columnas (las apunta por columna y las sube al llegar la v18), así que puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con una columna ya creada con OTRO tipo aborta (§2).
--
-- Marcha atrás: `ventas_cuotas_2_4_rollback.sql` (solo mientras ninguna fila tenga valor en ellas).
-- Script: `bash qa/cloud/ventas_cuotas_2_4-remote.sh <staging|production> <state|apply|rollback>`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · las columnas
alter table public.scheduled_payments add column if not exists sale_total numeric(18,4);
alter table public.scheduled_payments add column if not exists sale_installment_count integer;
alter table public.scheduled_payments add column if not exists sale_first_due_date timestamptz;
alter table public.scheduled_payments add column if not exists sale_counts_as text;
alter table public.scheduled_payments add column if not exists sale_person_zone_id text;

comment on column public.scheduled_payments.sale_total is
  'Venta en cuotas: lo que te pagan en total. NULL = no es una venta. ventas_cuotas_2_4, 2026-12-11.';
comment on column public.scheduled_payments.sale_counts_as is
  'Venta en cuotas: `repayment` = me están devolviendo; NULL = ingreso. ventas_cuotas_2_4, 2026-12-11.';

-- §2 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  r record;
  v_type text;
  v_nullable text;
begin
  for r in
    select * from (values
      ('scheduled_payments', 'sale_total', 'numeric'),
      ('scheduled_payments', 'sale_installment_count', 'integer'),
      ('scheduled_payments', 'sale_first_due_date', 'timestamp with time zone'),
      ('scheduled_payments', 'sale_counts_as', 'text'),
      ('scheduled_payments', 'sale_person_zone_id', 'text')
    ) as t(tbl, col, typ)
  loop
    select data_type, is_nullable into v_type, v_nullable
      from information_schema.columns
     where table_schema = 'public' and table_name = r.tbl and column_name = r.col;
    if v_type is distinct from r.typ then
      raise exception 'ventas_cuotas_2_4: %.% existe con tipo % (se esperaba %)', r.tbl, r.col, v_type, r.typ;
    end if;
    if v_nullable <> 'YES' then
      raise exception 'ventas_cuotas_2_4: %.% no es nullable', r.tbl, r.col;
    end if;
    if not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'SELECT')
       or not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'INSERT')
       or not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'UPDATE') then
      raise exception 'ventas_cuotas_2_4: authenticated no hereda SELECT/INSERT/UPDATE en %.%', r.tbl, r.col;
    end if;
    if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
      raise notice 'ventas_cuotas_2_4 · yala_mcp_reader lee %.%: %', r.tbl, r.col,
        has_column_privilege('yala_mcp_reader', 'public.' || r.tbl, r.col, 'SELECT');
    end if;
  end loop;
  raise notice 'ventas_cuotas_2_4 OK · 5 columnas en scheduled_payments, nullable, grants heredados';
end;
$$;

commit;
