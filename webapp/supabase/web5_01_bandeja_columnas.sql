-- web5_01_bandeja_columnas (2026-12-17, lote 14 de Yala web: la Bandeja dice de dónde viene cada gasto y qué le falta)
--
-- QUÉ HACE. Dos cosas, las dos aditivas y de solo lectura:
--   1. El rol de solo lectura `yala_mcp_reader` (y con él `yala_web`, que es miembro desde web3_02) puede leer de
--      `inbox_drafts` trece columnas más: la cuenta, la subcategoría y las etiquetas por id, la confianza de lo leído,
--      el ícono y el color que guardó el iPhone, y de qué grupo viene y quién lo registró (`origin_*`,
--      `split_group_zone_id`). Mismas filas que ya lee: la política `mcp_reader_select_own` de web1_01 no cambia.
--   2. La vista `inbox_draft_joins`: de cada pendiente UNIDO, solo de dónde llegó cada fuente absorbida (su tipo, su
--      evidencia y si traía importe). La columna `join_record_raw` NO se concede: dentro guarda, por cada fuente, el texto
--      crudo que dictó o fotografió la persona, que este rol no lee nunca (lo comparte el conector de IA). La vista lo
--      deja fuera construyendo un objeto nuevo con esos tres campos. El lector puede ejecutar la función de la vista
--      (`yala_web_fuentes_unidas`), que solo transforma el texto que se le pasa: no lee ninguna tabla.
--
-- SIN ESTO la web no se rompe: la Bandeja pide las columnas nuevas, recibe 42501 y vuelve a pedir las de web1_01
-- (`webapp/src/worker/lecturas/bandeja.ts`). Sale como antes: sin etiquetas, confianza, grupo, unidos ni «Ya registrado».
--
-- IDEMPOTENTE. Se puede aplicar dos veces. Aborta sin tocar nada si falta el rol, la tabla o alguna columna.
-- LO APLICA DAN, en staging y luego en producción. La sesión que lo escribió no lo aplicó.
-- Marcha atrás: web5_01_rollback.sql.

begin;

set local lock_timeout = '5s';

do $$
declare
  faltan text;
begin
  if to_regclass('public.inbox_drafts') is null then
    raise exception 'web5_01: falta public.inbox_drafts';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise exception 'web5_01: falta el rol yala_mcp_reader (mcp0_01)';
  end if;
  select string_agg(c, ', ') into faltan
  from unnest(array[
    'account_ref', 'subcategory_ref', 'tag_refs', 'confidence_amount', 'confidence_date', 'confidence_merchant',
    'confidence_subcategory', 'cached_subcategory_icon', 'cached_category_color_hex', 'origin_reason_key',
    'origin_actor_name', 'origin_group_name', 'split_group_zone_id', 'join_record_raw', 'status_raw', 'deleted', 'user_id'
  ]) as c
  where not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'inbox_drafts' and column_name = c
  );
  if faltan is not null then
    raise exception 'web5_01: a inbox_drafts le faltan columnas: %', faltan;
  end if;
end;
$$;

-- 1 · Las columnas nuevas, solo SELECT ---------------------------------------------------------------------------
grant select (account_ref, subcategory_ref, tag_refs, confidence_amount, confidence_date, confidence_merchant,
  confidence_subcategory, cached_subcategory_icon, cached_category_color_hex, origin_reason_key, origin_actor_name,
  origin_group_name, split_group_zone_id)
  on public.inbox_drafts to yala_mcp_reader;

-- 2 · Las fuentes de un pendiente unido, sin texto crudo ----------------------------------------------------------
-- El registro lo escribe la app (`Yala/App/Logic/InboxJoinRecord.swift`, versión 1): `members[]` con `sourceTypeRaw`,
-- `evidence` y `fields.amount`. Uno ilegible, de una versión mayor o sin miembros da NULL, como en la app («no se
-- entiende»: la fila enseña su origen de siempre).
create or replace function public.yala_web_fuentes_unidas(p_registro text)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  j jsonb;
  fuentes jsonb;
begin
  if p_registro is null or p_registro = '' then
    return null;
  end if;
  begin
    j := p_registro::jsonb;
  exception when others then
    return null;
  end;
  if jsonb_typeof(j) <> 'object' or jsonb_typeof(j -> 'members') is distinct from 'array' then
    return null;
  end if;
  if jsonb_typeof(j -> 'version') is distinct from 'number' or (j ->> 'version')::numeric > 1 then
    return null;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'source_type_raw', m ->> 'sourceTypeRaw',
           'evidence', m ->> 'evidence',
           'has_amount', coalesce(jsonb_typeof(m -> 'fields' -> 'amount') = 'number', false)
         ) order by o), '[]'::jsonb)
    into fuentes
  from jsonb_array_elements(j -> 'members') with ordinality as e(m, o)
  where jsonb_typeof(m) = 'object';
  if jsonb_array_length(fuentes) = 0 then
    return null;
  end if;
  return fuentes;
end;
$$;

-- Postgres comprueba el EXECUTE de una función de la vista contra quien consulta, no contra el dueño de la vista: sin este
-- permiso, leer `inbox_draft_joins` da 42501 y «Unido con…» no sale nunca. `yala_web` lo hereda de `yala_mcp_reader`.
revoke execute on function public.yala_web_fuentes_unidas(text) from public, anon, authenticated;
grant execute on function public.yala_web_fuentes_unidas(text) to yala_mcp_reader;

-- La vista corre con los permisos de su dueño (no `security_invoker`): así el lector no necesita `join_record_raw`.
-- Por eso filtra ella misma las filas de quien pregunta (`auth.uid()`), y `security_barrier` impide que un filtro de
-- la consulta se evalúe antes que el suyo.
create or replace view public.inbox_draft_joins
with (security_barrier = true)
as
select d.sync_id, public.yala_web_fuentes_unidas(d.join_record_raw) as fuentes
from public.inbox_drafts d
where d.user_id = (select auth.uid())
  and d.deleted = false
  and d.status_raw = 'pending'
  and d.join_record_raw is not null
  and d.join_record_raw <> '';

-- Supabase da por defecto todo sobre lo nuevo de `public` a anon y authenticated: fuera. Solo el lector.
revoke all on public.inbox_draft_joins from public, anon, authenticated;
grant select on public.inbox_draft_joins to yala_mcp_reader;

-- 3 · Comprobaciones: si algo no quedó como se espera, se deshace todo ----------------------------------------------
do $$
begin
  if not has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'origin_actor_name', 'SELECT') then
    raise exception 'web5_01: yala_mcp_reader no lee las columnas nuevas';
  end if;
  if has_column_privilege('yala_mcp_reader', 'public.inbox_drafts', 'join_record_raw', 'SELECT') then
    raise exception 'web5_01: yala_mcp_reader lee join_record_raw; debe leer solo la vista';
  end if;
  if has_table_privilege('yala_mcp_reader', 'public.inbox_drafts', 'INSERT')
     or has_table_privilege('yala_mcp_reader', 'public.inbox_drafts', 'UPDATE')
     or has_table_privilege('yala_mcp_reader', 'public.inbox_drafts', 'DELETE') then
    raise exception 'web5_01: yala_mcp_reader puede escribir en inbox_drafts';
  end if;
  if not has_table_privilege('yala_mcp_reader', 'public.inbox_draft_joins', 'SELECT') then
    raise exception 'web5_01: yala_mcp_reader no lee inbox_draft_joins';
  end if;
  if has_table_privilege('anon', 'public.inbox_draft_joins', 'SELECT') then
    raise exception 'web5_01: anon lee inbox_draft_joins';
  end if;
  if not has_function_privilege('yala_mcp_reader', 'public.yala_web_fuentes_unidas(text)', 'EXECUTE') then
    raise exception 'web5_01: yala_mcp_reader no puede ejecutar yala_web_fuentes_unidas; la vista le daría 42501';
  end if;
  if has_function_privilege('anon', 'public.yala_web_fuentes_unidas(text)', 'EXECUTE')
     or has_function_privilege('authenticated', 'public.yala_web_fuentes_unidas(text)', 'EXECUTE') then
    raise exception 'web5_01: anon o authenticated pueden ejecutar yala_web_fuentes_unidas';
  end if;
  raise notice 'web5_01 OK · la Bandeja lee 13 columnas más y las fuentes unidas, sin texto crudo';
end;
$$;

commit;
