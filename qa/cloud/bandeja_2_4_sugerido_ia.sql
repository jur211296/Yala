-- =====================================================================================================
-- bandeja_2_4 · lo que propuso Yala IA en un pendiente: `inbox_drafts.ai_suggestion_raw` (manifest v21, YAL-937)
--
-- QUÉ GANA EL USUARIO. «Sugerido por Yala IA» sale en la web en todos los pendientes que lo tienen en el iPhone. Hasta
-- ahora la marca viajaba en una preferencia con sitio para 50: con más pendientes, los más antiguos la perdían.
--
-- QUÉ ES. Una columna NULLABLE en `inbox_drafts`, sin default ni CHECK:
--   · ai_suggestion_raw  text  ← `InboxDraft.aiSuggestionRaw`. «cuenta:subcategoría», con sus identificadores; un lado
--                                vacío es «no la propuso». NULL = la IA no propuso nada, como toda fila de antes.
-- Solo dos identificadores de cosas que la fila ya nombra (`account_ref`, `subcategory_ref`): ni importe, ni comercio, ni
-- texto del aviso. La marca se enseña mientras lo propuesto siga puesto; por eso nadie la borra al corregir.
-- Sin CHECK por lo mismo que g40_01: rechazaría la fila ENTERA de un teléfono con un valor que este servidor no espera.
--
-- === POR QUÉ NO HACE FALTA NADA MÁS === (lo mismo que g40_01)
--   · Grants a nivel TABLA para `authenticated`: la columna los hereda. El §3 lo comprueba y aborta si no.
--   · `apply_delta` escribe con `jsonb_populate_record` y solo las unidades que trae el delta: una columna nueva no cambia
--     su cuerpo, y un teléfono v20 que edita el pendiente no la menciona, así que no la borra.
--   · RLS, `stamp_server_seq` y `cap_future_hlc` son por fila.
--
-- === LECTURA: SOLO LA WEB ===
-- `yala_mcp_reader` (el conector de IA) lee `inbox_drafts` por COLUMNAS (web1_01, web5_01), así que esta no le llega, y
-- no se le da. `yala_web` es miembro suyo y hereda su política de filas propias (`mcp_reader_select_own`): recibe SELECT de
-- ESTA columna y nada más. El §3 comprueba que la web la lee, que el conector y `anon` no, y que la web no la escribe.
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió) ===
--   0. `devoluciones_2_4_refund_bag.sql` (manifest v20) va antes: el Worker v21 pide las dos columnas.
--   1. Esta migración (staging → producción).
--   2. El Worker del gateway con `manifest_version: 21` (staging, luego producción). Al revés, el Merkle del Worker
--      pediría a PostgREST una columna que la tabla no tiene → 502 en cada verificación de los teléfonos que hablen v21.
--   3. La app y la web. La app declara la menor entre su versión y la que el Worker ANUNCIA (`SyncCapability`); la web,
--      sin la columna o sin el permiso, sigue leyendo la preferencia.
--
-- === IDEMPOTENTE ===  `add column if not exists`; con la columna ya creada con OTRO tipo aborta (§3).
--
-- Marcha atrás: `bandeja_2_4_sugerido_ia_rollback.sql` (solo mientras ningún pendiente tenga la marca guardada).
-- Script: `bash qa/cloud/bandeja_2_4_sugerido_ia-remote.sh <staging|production> <state|apply|rollback>`.
-- Prueba local: `bash webapp/test/bandeja-sugerido-ia/sql/correr.sh`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · la columna
alter table public.inbox_drafts add column if not exists ai_suggestion_raw text;

comment on column public.inbox_drafts.ai_suggestion_raw is
  'Lo que propuso Yala IA: «cuenta:subcategoría», por identificador. NULL = nada. bandeja_2_4, 2026-12-31.';

-- §2 · la web la lee; el conector no
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'yala_web') then
    grant select (ai_suggestion_raw) on public.inbox_drafts to yala_web;
  else
    raise notice 'bandeja_2_4 · el rol yala_web no existe en este entorno';
  end if;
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
   where table_schema = 'public' and table_name = 'inbox_drafts' and column_name = 'ai_suggestion_raw';
  if v_type is distinct from 'text' then
    raise exception 'bandeja_2_4: inbox_drafts.ai_suggestion_raw existe con tipo % (se esperaba text)', v_type;
  end if;
  if v_nullable <> 'YES' then
    raise exception 'bandeja_2_4: inbox_drafts.ai_suggestion_raw no es nullable';
  end if;
  if v_default is not null then
    raise exception 'bandeja_2_4: inbox_drafts.ai_suggestion_raw tiene default %', v_default;
  end if;
  if not has_column_privilege('authenticated', 'public.inbox_drafts', 'ai_suggestion_raw', 'SELECT')
     or not has_column_privilege('authenticated', 'public.inbox_drafts', 'ai_suggestion_raw', 'INSERT')
     or not has_column_privilege('authenticated', 'public.inbox_drafts', 'ai_suggestion_raw', 'UPDATE') then
    raise exception 'bandeja_2_4: authenticated no hereda SELECT/INSERT/UPDATE en inbox_drafts.ai_suggestion_raw';
  end if;
  foreach v_role in array array['yala_mcp_reader', 'anon'] loop
    if exists (select 1 from pg_roles where rolname = v_role)
       and has_column_privilege(v_role, 'public.inbox_drafts', 'ai_suggestion_raw', 'SELECT') then
      raise exception 'bandeja_2_4: % puede leer inbox_drafts.ai_suggestion_raw', v_role;
    end if;
  end loop;
  if exists (select 1 from pg_roles where rolname = 'yala_web') then
    if not has_column_privilege('yala_web', 'public.inbox_drafts', 'ai_suggestion_raw', 'SELECT') then
      raise exception 'bandeja_2_4: yala_web no puede leer inbox_drafts.ai_suggestion_raw';
    end if;
    if has_column_privilege('yala_web', 'public.inbox_drafts', 'ai_suggestion_raw', 'INSERT')
       or has_column_privilege('yala_web', 'public.inbox_drafts', 'ai_suggestion_raw', 'UPDATE') then
      raise exception 'bandeja_2_4: yala_web puede escribir inbox_drafts.ai_suggestion_raw';
    end if;
  end if;
  raise notice 'bandeja_2_4 OK · inbox_drafts.ai_suggestion_raw text, nullable; la lee la web y no el conector';
end;
$$;

commit;
