-- =====================================================================================================
-- cuotas_2_4 · compras en cuotas con tarjeta y préstamos del banco (manifest v15, `SyncCapability.cuotasSince`)
--
-- QUÉ GANA EL USUARIO. Desde 2.4 un gasto con tarjeta de crédito se puede pasar a cuotas (el chip Cuotas de
-- Planificación) y un préstamo del banco se registra en Planificados con su TEA y su avance. Por iCloud los datos ya
-- viajan en sus `CD_`. En Modo Nube, sin estas columnas, el otro dispositivo vería el gasto entero sin cuotas y el
-- préstamo como un pago mensual sin monto financiado ni avance.
--
-- QUÉ ES. Siete columnas NULLABLE, sin default: NULL = no es una compra en cuotas / no es un préstamo, como toda fila de
-- antes. Sin CHECK, por lo mismo que g41_01: un CHECK rechazaría la fila ENTERA de un teléfono con un valor que este
-- servidor no espera.
--   tx_items
--     · installment_count          integer        ← `TransactionItem.installmentCount` (2…60 hoy)
--     · installment_annual_rate    numeric(18,8)  ← `installmentAnnualRate` (TEA como fracción; NULL = sin intereses)
--     · installment_first_due_date timestamptz    ← `installmentFirstDueDate` (el pago de la tarjeta con la cuota 1)
--   scheduled_payments
--     · loan_principal             numeric(18,4)  ← `ScheduledPayment.loanPrincipal` (monto financiado)
--     · loan_annual_rate           numeric(18,8)  ← `loanAnnualRate` (TEA como fracción; NULL = sin intereses)
--     · loan_installment_count     integer        ← `loanInstallmentCount`
--     · loan_first_due_date        timestamptz    ← `loanFirstDueDate`
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g41_01)
--   · Grants a nivel TABLA para `authenticated`: las columnas los heredan. El §2 lo comprueba y aborta si no.
--   · `apply_delta` escribe con `jsonb_populate_record`: una columna nueva no cambia su cuerpo.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--   · `yala_mcp_reader` (conector de IA) solo se informa en el §2.
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió) ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 15` (staging, luego producción). Al revés, el Merkle del Worker pediría las
--      columnas a PostgREST en tablas que no las tienen → 502 en cada verificación de cada teléfono que hable v15.
--   3. La app. La app declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v14 no emite ni hashea
--      las columnas (las apunta por columna y las sube al llegar la v15), así que puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con una columna ya creada con OTRO tipo aborta (§2).
--
-- Marcha atrás: `cuotas_2_4_rollback.sql` (solo mientras ninguna fila tenga valor en ellas).
-- Script: `bash qa/cloud/cuotas_2_4-remote.sh <staging|production> <state|apply|rollback>`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · las columnas
alter table public.tx_items add column if not exists installment_count integer;
alter table public.tx_items add column if not exists installment_annual_rate numeric(18,8);
alter table public.tx_items add column if not exists installment_first_due_date timestamptz;
alter table public.scheduled_payments add column if not exists loan_principal numeric(18,4);
alter table public.scheduled_payments add column if not exists loan_annual_rate numeric(18,8);
alter table public.scheduled_payments add column if not exists loan_installment_count integer;
alter table public.scheduled_payments add column if not exists loan_first_due_date timestamptz;

comment on column public.tx_items.installment_count is
  'Compra en cuotas con tarjeta: número de cuotas. NULL = no está en cuotas. cuotas_2_4, 2026-12-10.';
comment on column public.scheduled_payments.loan_principal is
  'Préstamo del banco: monto financiado. NULL = no es un préstamo. cuotas_2_4, 2026-12-10.';

-- §2 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  r record;
  v_type text;
  v_nullable text;
begin
  for r in
    select * from (values
      ('tx_items', 'installment_count', 'integer'),
      ('tx_items', 'installment_annual_rate', 'numeric'),
      ('tx_items', 'installment_first_due_date', 'timestamp with time zone'),
      ('scheduled_payments', 'loan_principal', 'numeric'),
      ('scheduled_payments', 'loan_annual_rate', 'numeric'),
      ('scheduled_payments', 'loan_installment_count', 'integer'),
      ('scheduled_payments', 'loan_first_due_date', 'timestamp with time zone')
    ) as t(tbl, col, typ)
  loop
    select data_type, is_nullable into v_type, v_nullable
      from information_schema.columns
     where table_schema = 'public' and table_name = r.tbl and column_name = r.col;
    if v_type is distinct from r.typ then
      raise exception 'cuotas_2_4: %.% existe con tipo % (se esperaba %)', r.tbl, r.col, v_type, r.typ;
    end if;
    if v_nullable <> 'YES' then
      raise exception 'cuotas_2_4: %.% no es nullable', r.tbl, r.col;
    end if;
    if not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'SELECT')
       or not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'INSERT')
       or not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'UPDATE') then
      raise exception 'cuotas_2_4: authenticated no hereda SELECT/INSERT/UPDATE en %.%', r.tbl, r.col;
    end if;
    if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
      raise notice 'cuotas_2_4 · yala_mcp_reader lee %.%: %', r.tbl, r.col,
        has_column_privilege('yala_mcp_reader', 'public.' || r.tbl, r.col, 'SELECT');
    end if;
  end loop;
  raise notice 'cuotas_2_4 OK · 3 columnas en tx_items y 4 en scheduled_payments, nullable, grants heredados';
end;
$$;

commit;
