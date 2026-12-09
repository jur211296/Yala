-- =====================================================================================================
-- g41_01 · el logo del catálogo elegido a mano en un pago planificado: `scheduled_payments.brand_logo_id` (manifest v14)
--
-- QUÉ GANA EL USUARIO. Si eliges a mano el logo de un comercio del catálogo para un pago planificado (un banco o una
-- suscripción que Yala no reconoció por el nombre), o eliges «Sin logo», tu otro dispositivo lo ve igual. Por iCloud ya
-- viajaba en `CD_brandLogoID`. En Modo Nube, sin esta columna, el otro dispositivo volvía al logo automático.
--
-- QUÉ ES. Una columna `text` NULLABLE con el id del comercio del catálogo, o `none` («Sin logo», y también lo que la app
-- guarda junto a una foto propia para que una versión vieja enseñe el icono por defecto). NULL = automático por el
-- nombre, como todo pago de antes. Sin CHECK, por lo mismo que g32_01 y g40_01: el catálogo crece con cada versión de la
-- app, y un CHECK rechazaría la fila ENTERA de un teléfono más nuevo con un id que este servidor no conoce.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g32_01)
--   · Grants a nivel TABLA para `authenticated`: la columna los hereda. El §2 lo comprueba y aborta si no.
--   · El rol de lectura del conector de IA (`yala_mcp_reader`, mcp0_01) lee `scheduled_payments` con grant de TABLA,
--     no por columna (a diferencia de `inbox_drafts`): la columna le llega igual que `custom_logo_ref` hoy. Es un id de
--     logo, sin dato personal. El §2 solo lo informa.
--   · `apply_delta` escribe con `jsonb_populate_record`: una columna nueva no cambia su cuerpo.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--
-- === EL ORDEN DE DESPLIEGUE ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 14` (staging, luego producción). Al revés, el Merkle del Worker pediría la
--      columna a PostgREST en una tabla que no la tiene → 502 en cada verificación de cada teléfono que hable v14.
--   3. La app. La app declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v13 no emite ni hashea
--      la columna (la apunta y la sube al llegar la v14), así que puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con una columna ya creada con OTRO tipo aborta (§2).
--
-- Marcha atrás: `g41_01_rollback.sql` (solo mientras ningún pago tenga un logo elegido a mano).
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · la columna
alter table public.scheduled_payments add column if not exists brand_logo_id text;

comment on column public.scheduled_payments.brand_logo_id is
  'Logo del catálogo elegido a mano (id del comercio) o none (Sin logo / foto propia). NULL = automático. g41_01, 2026-12-06.';

-- §2 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  v_type text;
  v_nullable text;
begin
  select data_type, is_nullable into v_type, v_nullable
    from information_schema.columns
   where table_schema = 'public' and table_name = 'scheduled_payments' and column_name = 'brand_logo_id';
  if v_type is distinct from 'text' then
    raise exception 'g41_01: scheduled_payments.brand_logo_id existe con tipo % (se esperaba text)', v_type;
  end if;
  if v_nullable <> 'YES' then
    raise exception 'g41_01: scheduled_payments.brand_logo_id no es nullable';
  end if;
  if not has_column_privilege('authenticated', 'public.scheduled_payments', 'brand_logo_id', 'SELECT')
     or not has_column_privilege('authenticated', 'public.scheduled_payments', 'brand_logo_id', 'INSERT')
     or not has_column_privilege('authenticated', 'public.scheduled_payments', 'brand_logo_id', 'UPDATE') then
    raise exception 'g41_01: authenticated no hereda SELECT/INSERT/UPDATE en scheduled_payments.brand_logo_id';
  end if;
  if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise notice 'g41_01 · yala_mcp_reader lee brand_logo_id: %',
      has_column_privilege('yala_mcp_reader', 'public.scheduled_payments', 'brand_logo_id', 'SELECT');
  end if;
  raise notice 'g41_01 OK · scheduled_payments.brand_logo_id text nullable, grants heredados';
end;
$$;

commit;
