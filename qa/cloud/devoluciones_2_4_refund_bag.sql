-- =====================================================================================================
-- devoluciones_2_4 · la unión entre un gasto y sus devoluciones: `tx_items.refund_bag_id` (manifest v20)
--
-- QUÉ GANA EL USUARIO. Pagas S/ 100, S/ 15 eran tuyos y te devuelven S/ 85. Al marcar esos ingresos como «Devolución de
-- gasto», el gasto enseña «Mi parte» y las categorías cuentan S/ 15. Esta columna guarda esa unión en la nube para que
-- el otro dispositivo y la web den la misma cifra. Sin ella, cada uno vería un gasto de S/ 100 y unos ingresos sueltos.
--
-- QUÉ ES. Una columna NULLABLE en `tx_items`, sin default ni CHECK:
--   · refund_bag_id  text  ← `TransactionItem.refundBagID`. El gasto y todas sus devoluciones llevan el MISMO valor.
--                            NULL = el registro no tiene unión, como toda fila de antes.
-- El mismo tipo y patrón que `transfer_pair_id`. Es `text` y no `uuid` por eso: el valor se compara tal cual, sin cambiar
-- mayúsculas ni minúsculas.
-- Sin CHECK por lo mismo que g44_01: rechazaría la fila ENTERA de un teléfono con un valor que este servidor no espera.
-- Sin clave foránea ni restricción de unicidad: una devolución puede llegar por la nube antes que su gasto.
-- Sin índice: hoy ninguna lectura del servidor filtra por ella. Si una función nueva lo hace, que lo mida y lo añada.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g44_01)
--   · Grants a nivel TABLA para `authenticated`: la columna los hereda. El §3 lo comprueba y aborta si no.
--   · `apply_delta` escribe con `jsonb_populate_record` y solo las unidades que trae el delta: una columna nueva no cambia
--     su cuerpo, y un teléfono v19 que edita el gasto no la menciona, así que no la borra.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--
-- === LECTURA DEL CONECTOR Y DE LA WEB ===
-- `yala_mcp_reader` (el conector) lee `tx_items` con grant de TABLA (mcp0_01) y `yala_web` (la web) lo hereda por ser
-- miembro suyo (web3_02): la columna nueva ya les llega. El §2 solo da SELECT de ESTA columna, y solo si a alguno le
-- faltara. Ninguno gana escritura directa, y el §3 lo comprueba. La función con la que escribirá la web es otra pieza.
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió) ===
--   1. Esta migración (staging → producción).
--   2. El Worker del gateway con `manifest_version: 20` (staging, luego producción). Al revés, el Merkle del Worker
--      pediría a PostgREST una columna que la tabla no tiene → 502 en cada verificación de los teléfonos que hablen v20.
--   3. La app y la web. La app declara la menor entre su versión y la que el Worker ANUNCIA (`SyncCapability`).
--
-- === IDEMPOTENTE ===  `add column if not exists`; con la columna ya creada con OTRO tipo aborta (§3).
--
-- Marcha atrás: `devoluciones_2_4_refund_bag_rollback.sql` (solo mientras ningún registro tenga la unión guardada).
-- Script: `bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh <staging|production> <state|apply|rollback>`.
-- Prueba local: `bash gateway/test/devoluciones-e-nube/sql/correr.sh`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · la columna
alter table public.tx_items add column if not exists refund_bag_id text;

comment on column public.tx_items.refund_bag_id is
  'Une un gasto con sus devoluciones: todos llevan el mismo valor. NULL = sin unión. devoluciones_2_4, 2026-12-31.';

-- §2 · la lectura del conector y de la web, solo si no la heredan ya
do $$
declare
  v_role text;
begin
  foreach v_role in array array['yala_mcp_reader', 'yala_web'] loop
    if exists (select 1 from pg_roles where rolname = v_role)
       and not has_column_privilege(v_role, 'public.tx_items', 'refund_bag_id', 'SELECT') then
      execute format('grant select (refund_bag_id) on public.tx_items to %I', v_role);
      raise notice 'devoluciones_2_4 · % no leía la columna: SELECT dado solo en refund_bag_id', v_role;
    end if;
  end loop;
end;
$$;

-- §3 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  v_type text;
  v_nullable text;
  v_default text;
  v_role text;
begin
  select data_type, is_nullable, column_default into v_type, v_nullable, v_default
    from information_schema.columns
   where table_schema = 'public' and table_name = 'tx_items' and column_name = 'refund_bag_id';
  if v_type is distinct from 'text' then
    raise exception 'devoluciones_2_4: tx_items.refund_bag_id existe con tipo % (se esperaba text)', v_type;
  end if;
  if v_nullable <> 'YES' then
    raise exception 'devoluciones_2_4: tx_items.refund_bag_id no es nullable';
  end if;
  if v_default is not null then
    raise exception 'devoluciones_2_4: tx_items.refund_bag_id tiene default %', v_default;
  end if;
  if not has_column_privilege('authenticated', 'public.tx_items', 'refund_bag_id', 'SELECT')
     or not has_column_privilege('authenticated', 'public.tx_items', 'refund_bag_id', 'INSERT')
     or not has_column_privilege('authenticated', 'public.tx_items', 'refund_bag_id', 'UPDATE') then
    raise exception 'devoluciones_2_4: authenticated no hereda SELECT/INSERT/UPDATE en tx_items.refund_bag_id';
  end if;
  foreach v_role in array array['yala_mcp_reader', 'yala_web'] loop
    if not exists (select 1 from pg_roles where rolname = v_role) then
      raise notice 'devoluciones_2_4 · el rol % no existe en este entorno', v_role;
      continue;
    end if;
    if not has_column_privilege(v_role, 'public.tx_items', 'refund_bag_id', 'SELECT') then
      raise exception 'devoluciones_2_4: % no puede leer tx_items.refund_bag_id', v_role;
    end if;
    if has_column_privilege(v_role, 'public.tx_items', 'refund_bag_id', 'INSERT')
       or has_column_privilege(v_role, 'public.tx_items', 'refund_bag_id', 'UPDATE') then
      raise exception 'devoluciones_2_4: % puede escribir tx_items.refund_bag_id', v_role;
    end if;
  end loop;
  raise notice 'devoluciones_2_4 OK · tx_items.refund_bag_id text, nullable, grants heredados';
end;
$$;

commit;
