-- =====================================================================================================
-- g39_01 · la categoría que el grupo le puso a tu registro: `tx_items.subcategory_from_group_id` (manifest v12)
--
-- QUÉ GANA EL USUARIO. Desde 2.3.1, cuando alguien cambia la categoría de un gasto compartido (en «Editar» o desde otro
-- teléfono), tu registro sigue la nueva si no la tocaste, y conserva la tuya si la elegiste (decisión A de Jürgen del
-- 3-dic-2026). Para saberlo, tu registro guarda qué categoría le puso el grupo; por iCloud viaja en
-- `CD_subcategoryFromGroupID`. En Modo Nube, sin esta columna, tu otro teléfono no sabría si la categoría la elegiste tú.
--
-- QUÉ ES. Una columna `text` NULLABLE con el `Subcategory.shortcutID` (texto). NULL = registro de antes o que no es de un
-- gasto de grupo: el puente conserva su categoría, como siempre.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g36_01)
--   · Grants a nivel TABLA para `authenticated`: la columna los hereda. El §2 lo comprueba y aborta si no.
--   · El rol de lectura de Yala web y del conector de IA (`yala_mcp_reader`, mcp0_01) lee `tx_items` con grant de TABLA:
--     la columna le llega. Es un identificador de categoría, sin texto de la persona; no se le quita.
--   · `apply_delta` escribe con `jsonb_populate_record`: una columna nueva no cambia su cuerpo.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--
-- === EL ORDEN DE DESPLIEGUE ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 12`. Al revés, el Merkle del Worker pediría la columna a PostgREST en una tabla
--      que no la tiene → 502 en cada verificación de cada teléfono que hable v12.
--   3. La app. La app declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v11 no emite ni hashea
--      la columna (la apunta y la sube al llegar la v12), así que puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con una columna ya creada con OTRO tipo aborta (§2).
--
-- Marcha atrás: `g39_01_rollback.sql` (solo mientras ningún registro la tenga puesta).
-- =====================================================================================================

begin;

-- §1 · la columna
alter table public.tx_items add column if not exists subcategory_from_group_id text;

comment on column public.tx_items.subcategory_from_group_id is
  'La categoría (Subcategory.shortcutID) que el grupo le puso a este registro de un gasto de grupo. NULL = de antes o sin grupo. g39_01, 2026-12-04.';

-- §2 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  v_type text;
  v_nullable text;
begin
  select data_type, is_nullable into v_type, v_nullable
    from information_schema.columns
   where table_schema = 'public' and table_name = 'tx_items' and column_name = 'subcategory_from_group_id';
  if v_type is distinct from 'text' then
    raise exception 'g39_01: tx_items.subcategory_from_group_id existe con tipo % (se esperaba text)', v_type;
  end if;
  if v_nullable <> 'YES' then
    raise exception 'g39_01: tx_items.subcategory_from_group_id no es nullable';
  end if;
  if not has_column_privilege('authenticated', 'public.tx_items', 'subcategory_from_group_id', 'SELECT')
     or not has_column_privilege('authenticated', 'public.tx_items', 'subcategory_from_group_id', 'INSERT')
     or not has_column_privilege('authenticated', 'public.tx_items', 'subcategory_from_group_id', 'UPDATE') then
    raise exception 'g39_01: authenticated no hereda SELECT/INSERT/UPDATE en tx_items.subcategory_from_group_id';
  end if;
  raise notice 'g39_01 OK · tx_items.subcategory_from_group_id text nullable, grants heredados';
end;
$$;

commit;
