-- =====================================================================================================
-- g40_01 · el grupo elegido de un borrador de la Bandeja: `inbox_drafts.chosen_group_id` (manifest v13)
--
-- QUÉ GANA EL USUARIO. Desde 2.3.1, si eliges un grupo en un borrador de la Bandeja y tocas «Dejar para después», el
-- borrador vuelve con ese grupo (decisión A de Jürgen del 4-dic-2026). Antes volvía como gasto personal. Por iCloud viaja
-- en `CD_chosenGroupID`. En Modo Nube, sin esta columna, tu otro teléfono vería el borrador sin grupo.
--
-- QUÉ ES. Una columna `text` NULLABLE con el UUID del grupo en minúsculas. NULL = borrador personal, como todo borrador
-- de antes.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g36_01)
--   · Grants a nivel TABLA para `authenticated`: la columna los hereda. El §2 lo comprueba y aborta si no.
--   · El rol de lectura de Yala web y del conector de IA (`yala_mcp_reader`, web1_01) lee `inbox_drafts` con grants por
--     COLUMNA: la nueva NO le llega. Es un identificador de un grupo del store de Grupos, que ese rol no necesita para
--     leer un borrador; si algún día lo necesita, se le da con su propio grant. El §2 lo comprueba.
--   · `apply_delta` escribe con `jsonb_populate_record`: una columna nueva no cambia su cuerpo.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--
-- === EL ORDEN DE DESPLIEGUE ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 13`. Al revés, el Merkle del Worker pediría la columna a PostgREST en una tabla
--      que no la tiene → 502 en cada verificación de cada teléfono que hable v13.
--   3. La app. La app declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v12 no emite ni hashea
--      la columna (la apunta y la sube al llegar la v13), así que puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con una columna ya creada con OTRO tipo aborta (§2).
--
-- Marcha atrás: `g40_01_rollback.sql` (solo mientras ningún borrador tenga un grupo elegido).
-- =====================================================================================================

begin;

-- §1 · la columna
alter table public.inbox_drafts add column if not exists chosen_group_id text;

comment on column public.inbox_drafts.chosen_group_id is
  'El grupo (UUID en minúsculas) elegido en un borrador dejado para después. NULL = personal. g40_01, 2026-12-05.';

-- §2 · comprobaciones: aborta la transacción entera si algo no es lo esperado
do $$
declare
  v_type text;
  v_nullable text;
begin
  select data_type, is_nullable into v_type, v_nullable
    from information_schema.columns
   where table_schema = 'public' and table_name = 'inbox_drafts' and column_name = 'chosen_group_id';
  if v_type is distinct from 'text' then
    raise exception 'g40_01: inbox_drafts.chosen_group_id existe con tipo % (se esperaba text)', v_type;
  end if;
  if v_nullable <> 'YES' then
    raise exception 'g40_01: inbox_drafts.chosen_group_id no es nullable';
  end if;
  if not has_column_privilege('authenticated', 'public.inbox_drafts', 'chosen_group_id', 'SELECT')
     or not has_column_privilege('authenticated', 'public.inbox_drafts', 'chosen_group_id', 'INSERT')
     or not has_column_privilege('authenticated', 'public.inbox_drafts', 'chosen_group_id', 'UPDATE') then
    raise exception 'g40_01: authenticated no hereda SELECT/INSERT/UPDATE en inbox_drafts.chosen_group_id';
  end if;
  if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader')
     and has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'chosen_group_id', 'SELECT') then
    raise exception 'g40_01: yala_mcp_reader puede leer inbox_drafts.chosen_group_id (sus grants deberían ser por columna)';
  end if;
  raise notice 'g40_01 OK · inbox_drafts.chosen_group_id text nullable, grants heredados, fuera del rol de lectura web';
end;
$$;

commit;
