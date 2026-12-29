-- web9_01_paridad_bandeja (2026-12-29, YAL-821, paridad de la Bandeja: BAN-01, 02, 05, 09, 10 y 12 — staging primero)
--
-- DECISIÓN. Jürgen, 29-dic: la Bandeja de la web tiene que hacer lo mismo que la de la app. web6_01 dejó fuera los
-- pendientes de un pago planificado y los que Yala unió («esta parte no lo replica»); esto los abre.
--
-- QUÉ HACE.
--   1. Vista `inbox_draft_links`: por cada borrador de la persona, de qué pago planificado sale, qué registro dejó al
--      guardarse y con qué se unió. Solo la lee `yala_web`. El TEXTO CRUDO no sale: del registro de unión se quita
--      `rawText` de cada fuente, y del aviso de Apple Pay solo sale la moneda de su importe.
--   2. Siete funciones SECURITY DEFINER, cada una en una transacción y escribiendo por `apply_delta`, como web6_01:
--      · web_edit_linked_draft       editar un pendiente planificado o unido.
--      · web_approve_linked_draft    guardarlo: crea el registro, marca el borrador y deja el pago hecho.
--      · web_discard_linked_draft    descartarlo: pasa a Archivados y salta esa fecha del pago.
--      · web_return_draft            «Volver a pendientes» desde Archivados (también quita el salto del pago).
--      · web_delete_draft            «Eliminar para siempre» desde Archivados.
--      · web_join_drafts             «Es el mismo» y «Sí, es ese pago»: una fila absorbe a la otra.
--      · web_separate_draft          «Separar»: cada fuente vuelve como un pendiente aparte.
--
-- CÓMO SE REPARTE EL TRABAJO. Las fechas del pago (cuál se salta, cuál es la siguiente) y qué campos quedan al unir los
-- calcula el Worker, con las mismas reglas que el iPhone y sus pruebas. La base comprueba que nada cambió entre leer y
-- escribir (`expect` del pago, importe y fecha de los borradores → `yala_conflict`), valida y escribe. El registro de unión
-- (`join_record_raw`, el `InboxJoinRecord` del iPhone) se completa AQUÍ con el texto crudo, que el Worker no ve nunca.
--
-- LO QUE NO HACE. Completar un gasto o una liquidación de Grupos (los escribe el puente del iPhone): editar, guardar,
-- descartar, unir o separar uno da `yala_not_allowed`. Archivado, sí puede volver a pendientes o eliminarse, con las mismas
-- excepciones que el iPhone (un gasto de grupo, y la marca de una liquidación ya registrada). No toca las funciones de
-- web6_01: los pendientes sueltos siguen por ellas.
--
-- ERRORES (P0001, los de web6_01):
--   yala_not_authorized · yala_account_reverting · yala_bad_request · yala_not_found · yala_not_allowed · yala_conflict
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: enseña
-- esos pendientes solo para leer, los saca de «Guardar los completos» y esconde los botones nuevos.
-- Exige web5_01 y web6_01. Idempotente. Marcha atrás: web9_01_paridad_bandeja_rollback.sql. No abre transacción propia.

do $$
begin
  if to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)') is null
     or to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_01: falta web6_01 (escritura personal). No se toca.';
  end if;
  if to_regclass('public.inbox_draft_joins') is null then
    raise exception 'web9_01: falta web5_01 (columnas de la Bandeja). No se toca.';
  end if;
  if not exists (select 1 from pg_attribute where attrelid = 'public.inbox_drafts'::regclass
                  and attname = 'join_record_raw' and not attisdropped) then
    raise exception 'web9_01: falta inbox_drafts.join_record_raw (g36_01). No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo que la web lee ═══════════════════════════════════════════════════════════════════════════════════════════

-- El registro de unión ya leído: objeto de versión 1 con al menos una fuente, o null si no se entiende (como
-- `InboxJoinRecord.read`: lo que no se entiende ni se une ni se separa).
create or replace function public.yala_web_registro_de_union(p_raw text)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  j jsonb;
begin
  if p_raw is null or p_raw = '' then
    return null;
  end if;
  begin
    j := p_raw::jsonb;
  exception when others then
    return null;
  end;
  if jsonb_typeof(j) <> 'object' or jsonb_typeof(j -> 'members') is distinct from 'array'
     or jsonb_typeof(j -> 'version') is distinct from 'number'
     or jsonb_typeof(j -> 'holderBefore') is distinct from 'object'
     or jsonb_typeof(j -> 'holderAfter') is distinct from 'object'
     or jsonb_typeof(j -> 'holderSource') is distinct from 'object' then
    return null;
  end if;
  if (j ->> 'version')::numeric > 1 or jsonb_array_length(j -> 'members') = 0
     or exists (select 1 from jsonb_array_elements(j -> 'members') m
                 where jsonb_typeof(m) <> 'object' or jsonb_typeof(m -> 'fields') is distinct from 'object'
                    or jsonb_typeof(m -> 'facts') is distinct from 'object') then
    return null;
  end if;
  return j;
end;
$$;

-- El mismo, sin el texto crudo de cada fuente.
create or replace function public.yala_web_union_sin_texto(p_raw text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when j is null then null else
    jsonb_set(j, '{members}', (select jsonb_agg(m - 'rawText' order by o)
                                 from jsonb_array_elements(j -> 'members') with ordinality as e(m, o))) end
  from (select public.yala_web_registro_de_union(p_raw) as j) t
$$;

-- La moneda del importe de un aviso de Apple Pay («S/ 89.90» → PEN), y nada más de su texto. Null con un símbolo que no
-- dice cuál es (`$`, `kr`). Mismas reglas que `ApplePayAmountParser`.
create or replace function public.yala_web_moneda_del_importe(p_raw text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_raw is null then null
    when p_raw ~ '[0-9]\s+[A-Za-z]{3}\s*$' then upper(substring(p_raw from '([A-Za-z]{3})\s*$'))
    when strpos(p_raw, 'MX$') > 0 then 'MXN'
    when strpos(p_raw, 'COP$') > 0 then 'COP'
    when strpos(p_raw, 'R$') > 0 then 'BRL'
    when strpos(p_raw, 'A$') > 0 then 'AUD'
    when strpos(p_raw, 'C$') > 0 then 'CAD'
    when strpos(p_raw, 'NZ$') > 0 then 'NZD'
    when strpos(p_raw, 'HK$') > 0 then 'HKD'
    when strpos(p_raw, 'S/') > 0 then 'PEN'
    when strpos(p_raw, '€') > 0 then 'EUR'
    when strpos(p_raw, '£') > 0 then 'GBP'
    when strpos(p_raw, '¥') > 0 then 'JPY'
    when strpos(p_raw, 'Fr') > 0 or strpos(p_raw, '₣') > 0 then 'CHF'
    else null end
$$;

-- Postgres comprueba el EXECUTE de una función de la vista contra quien consulta (ver web5_01).
revoke execute on function public.yala_web_registro_de_union(text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.yala_web_union_sin_texto(text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.yala_web_moneda_del_importe(text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.yala_web_registro_de_union(text) to yala_web;
grant execute on function public.yala_web_union_sin_texto(text) to yala_web;
grant execute on function public.yala_web_moneda_del_importe(text) to yala_web;

-- La vista corre con los permisos de su dueño; por eso filtra ella las filas de quien pregunta.
create or replace view public.inbox_draft_links
with (security_barrier = true)
as
select d.sync_id,
       d.status_raw,
       d.source_type_raw,
       d.source_scheduled_payment_ref as payment_ref,
       d.approved_transaction_ref as approved_ref,
       coalesce(d.join_record_raw, '') <> '' as joined,
       public.yala_web_union_sin_texto(d.join_record_raw) as join_info,
       case when d.source_type_raw = 'applePay' and d.account_ref is null and d.cached_currency_code is null
            then public.yala_web_moneda_del_importe(d.raw_text) end as notice_currency
from public.inbox_drafts d
where d.user_id = (select auth.uid())
  and d.deleted = false;

revoke all on public.inbox_draft_links from public, anon, authenticated, yala_mcp_reader;
grant select on public.inbox_draft_links to yala_web;

-- ═══ 2 · Lo común (sin EXECUTE para nadie) ═══════════════════════════════════════════════════════════════════════════

-- ¿Es de Grupos?
create or replace function public.web_inbox_is_group(p_row jsonb)
returns boolean
language sql
immutable
set search_path = public
as $$
  select p_row ->> 'split_expense_id' is not null or p_row ->> 'split_settlement_id' is not null
      or p_row ->> 'split_group_zone_id' is not null
      or coalesce(p_row ->> 'source_type_raw', '') in ('groupExpense', 'groupSettlement', 'groupScheduledExpense')
$$;

-- Un pendiente que la web puede tocar, también si sale de un pago planificado o está unido. No de Grupos. Un registro de
-- unión que no se entiende (de una versión posterior) no se toca: `yala_not_allowed`.
create or replace function public.web_inbox_pending(p_sync_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_row('inbox_drafts', p_sync_id);
begin
  if v_row is null or coalesce((v_row ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if coalesce(v_row ->> 'status_raw', 'pending') <> 'pending' then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if public.web_inbox_is_group(v_row)
     or (coalesce(v_row ->> 'join_record_raw', '') <> ''
         and public.yala_web_registro_de_union(v_row ->> 'join_record_raw') is null) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return v_row;
end;
$$;

-- Un borrador ya archivado (guardado o descartado), también de Grupos salvo lo que el iPhone protege: un gasto de grupo
-- y la marca de una liquidación con su registro. Un guardado cuyo registro sigue vivo no vuelve a pendientes ni se quita
-- su rastro: se abre el registro.
create or replace function public.web_inbox_archived(p_sync_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_row('inbox_drafts', p_sync_id);
begin
  if v_row is null or coalesce((v_row ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if coalesce(v_row ->> 'status_raw', 'pending') not in ('approved', 'rejected') then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if v_row ->> 'source_type_raw' = 'groupExpense' then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return v_row;
end;
$$;

create or replace function public.web_inbox_tx_alive(p_row jsonb)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_row ->> 'approved_transaction_ref' is not null
     and public.web_personal_alive('tx_items', (p_row ->> 'approved_transaction_ref')::uuid)
$$;

-- Escribir en un borrador. Como `web_personal_apply`, sin su tope de 32 768: un registro de unión lleva dentro el texto
-- de cada fuente. Las columnas las elige siempre una función de este fichero, no quien llama.
create or replace function public.web_inbox_write(p_sync_id uuid, p_cols jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_hlc text := public.web_personal_hlc_lift(p_row_hlc,
                  public.web_personal_hlc_floor(public.web_personal_row('inbox_drafts', p_sync_id)));
  v_cols jsonb := p_cols || jsonb_build_object('updated_at_domain', public.web_personal_now());
  v_fields jsonb;
  v_hlcs jsonb;
  v_r jsonb;
begin
  if length(p_cols::text) > 262144 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  select jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)), jsonb_object_agg(e.key, v_hlc)
    into v_fields, v_hlcs from jsonb_each(v_cols) e;
  v_r := public.apply_delta('inbox_drafts', p_sync_id, 'upsert', v_fields, v_hlcs, v_hlc, 1);
  if coalesce((v_r ->> 'noop')::boolean, false) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
end;
$$;

-- Los campos planos que manda el Worker para un borrador: solo los de `p_allowed`, con referencias vivas y valores válidos.
create or replace function public.web_inbox_check(p_cols jsonb, p_allowed text[])
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_fields jsonb;
begin
  if jsonb_typeof(p_cols) is distinct from 'object'
     or exists (select 1 from jsonb_object_keys(p_cols) k where not (k = any (p_allowed))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if p_cols = '{}'::jsonb then
    return;
  end if;
  select jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) into v_fields from jsonb_each(p_cols) e;
  perform public.web_personal_check_fields('inbox_drafts', v_fields);
  if not public.web_personal_ref_ok('accounts', p_cols -> 'account_ref')
     or not public.web_personal_ref_ok('subcategories', p_cols -> 'subcategory_ref')
     or not public.web_personal_refs_ok('tags', p_cols -> 'tag_refs')
     or not public.web_personal_currency_ok(p_cols -> 'cached_currency_code') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
end;
$$;

-- Mover el pago del que sale el borrador. `p_payment` = {"id", "expect": {las cuatro columnas leídas}, "set": {las que
-- cambian}}. Con el pago vivo es obligatorio: guardar o descartar sin moverlo lo dejaría vencido y volvería a salir. Si el
-- pago ya no existe no hay nada que mover. Devuelve si el pago sigue vivo.
create or replace function public.web_inbox_move_payment(p_row jsonb, p_payment jsonb, p_row_hlc text)
returns boolean
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  c_cols constant text[] := array['last_paid_date', 'next_due_date', 'is_active', 'skipped_dates_raw'];
  v_ref uuid := (p_row ->> 'source_scheduled_payment_ref')::uuid;
  v_pay jsonb;
  v_expect jsonb := p_payment -> 'expect';
  v_set jsonb := p_payment -> 'set';
  v_fields jsonb;
begin
  if v_ref is null then
    if p_payment is not null then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    return false;
  end if;
  v_pay := public.web_personal_row('scheduled_payments', v_ref);
  if v_pay is null or coalesce((v_pay ->> 'deleted')::boolean, false) then
    return false;
  end if;
  if jsonb_typeof(p_payment) is distinct from 'object' or (p_payment ->> 'id')::uuid is distinct from v_ref
     or jsonb_typeof(v_expect) is distinct from 'object' or jsonb_typeof(v_set) is distinct from 'object'
     or not (v_expect ?& c_cols)
     or exists (select 1 from jsonb_object_keys(v_set) k where not (k = any (c_cols))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if (v_expect ->> 'last_paid_date')::timestamptz is distinct from (v_pay ->> 'last_paid_date')::timestamptz
     or (v_expect ->> 'next_due_date')::timestamptz is distinct from (v_pay ->> 'next_due_date')::timestamptz
     or (v_expect ->> 'is_active')::boolean is distinct from (v_pay ->> 'is_active')::boolean
     or coalesce(nullif(v_expect -> 'skipped_dates_raw', 'null'::jsonb), '[]'::jsonb)
        is distinct from coalesce(nullif(v_pay -> 'skipped_dates_raw', 'null'::jsonb), '[]'::jsonb) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if v_set <> '{}'::jsonb then
    if (v_set ? 'next_due_date' and jsonb_typeof(v_set -> 'next_due_date') <> 'string')
       or (v_set ? 'last_paid_date' and jsonb_typeof(v_set -> 'last_paid_date') <> 'string')
       or (v_set ? 'is_active' and jsonb_typeof(v_set -> 'is_active') <> 'boolean')
       or (v_set ? 'skipped_dates_raw' and (jsonb_typeof(v_set -> 'skipped_dates_raw') <> 'array'
           or exists (select 1 from jsonb_array_elements(v_set -> 'skipped_dates_raw') k
                       where jsonb_typeof(k) <> 'string' or (k #>> '{}') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'))) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    select jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)) into v_fields from jsonb_each(v_set) e;
    perform public.web_personal_apply('scheduled_payments', v_ref, 'upsert', v_fields, p_row_hlc);
  end if;
  return true;
end;
$$;

-- ═══ 3 · Las operaciones (EXECUTE solo para `yala_web`) ══════════════════════════════════════════════════════════════

create or replace function public.web_edit_linked_draft(p_sync_id uuid, p_cols jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  perform public.web_inbox_pending(p_sync_id);
  if p_cols = '{}'::jsonb then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_inbox_check(p_cols, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref', 'tag_refs',
    'needs_user_input', 'newly_created_tag_names', 'cached_account_name', 'cached_subcategory_name',
    'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code']);
  perform public.web_inbox_write(p_sync_id, p_cols, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false);
end;
$$;

-- `p_cols`: la cuenta y la categoría con las que se guarda y las copias para pintar (`cached_*`), que Archivados necesita.
create or replace function public.web_approve_linked_draft(
  p_draft_id uuid, p_tx_id uuid, p_tx_fields jsonb, p_cols jsonb, p_payment jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_alive boolean;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_inbox_pending(p_draft_id);
  if p_tx_id is null or public.web_personal_row('tx_items', p_tx_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_inbox_check(p_cols, array['account_ref', 'subcategory_ref', 'cached_account_name',
    'cached_subcategory_name', 'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code']);
  perform public.web_personal_check_tx(p_tx_fields, null);
  v_alive := public.web_inbox_move_payment(v_row, p_payment, p_row_hlc);
  -- El registro queda enlazado a su pago, y solo al suyo.
  if (public.web_personal_field(p_tx_fields, 'scheduled_payment_ref') #>> '{}')::uuid
     is distinct from (case when v_alive then (v_row ->> 'source_scheduled_payment_ref')::uuid end) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_tx_fields, p_row_hlc);
  perform public.web_inbox_write(p_draft_id, p_cols || jsonb_build_object(
    'status_raw', 'approved', 'approved_transaction_ref', p_tx_id), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', p_tx_id);
end;
$$;

-- `p_occurrence` (instante o null): la fecha que se queda en el pendiente archivado cuando la suya no era la de la
-- ocurrencia que se salta (`setScheduledOccurrenceDate`). En uno unido vive en `holderBefore.date`.
create or replace function public.web_discard_linked_draft(
  p_sync_id uuid, p_occurrence timestamptz, p_payment jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_rec jsonb;
  v_cols jsonb := jsonb_build_object('status_raw', 'rejected');
begin
  perform public.web_personal_write_guard();
  v_row := public.web_inbox_pending(p_sync_id);
  perform public.web_inbox_move_payment(v_row, p_payment, p_row_hlc);
  if p_occurrence is not null then
    v_rec := public.yala_web_registro_de_union(v_row ->> 'join_record_raw');
    if v_rec -> 'holderSource' ->> 'source' = 'planned' and v_rec -> 'holderBefore' ? 'date' then
      v_cols := v_cols || jsonb_build_object('join_record_raw', jsonb_set(v_rec, '{holderBefore,date}',
        to_jsonb(floor(extract(epoch from p_occurrence) * 1000)))::text);
    else
      v_cols := v_cols || jsonb_build_object('date', to_char(p_occurrence at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'));
    end if;
  end if;
  perform public.web_inbox_write(p_sync_id, v_cols, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false);
end;
$$;

-- `p_needs`: lo que le sigue faltando (`updateNeedsUserInput`: account, subcategory, amount).
create or replace function public.web_return_draft(p_sync_id uuid, p_needs jsonb, p_payment jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_inbox_archived(p_sync_id);
  if public.web_inbox_tx_alive(v_row) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_needs) is distinct from 'array'
     or exists (select 1 from jsonb_array_elements(p_needs) n
                 where jsonb_typeof(n) <> 'string' or not ((n #>> '{}') = any (array['account', 'subcategory', 'amount']))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_inbox_move_payment(v_row, p_payment, p_row_hlc);
  perform public.web_inbox_write(p_sync_id, jsonb_build_object('status_raw', 'pending', 'needs_user_input', p_needs), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false);
end;
$$;

-- Solo desde Archivados: la fecha del pago ya se saltó al descartar, y el registro de un guardado se queda.
create or replace function public.web_delete_draft(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_inbox_archived(p_sync_id);
  -- La marca de una liquidación ya registrada evita que se vuelva a preguntar por ella (`isLiveSettlementApprovalMark`),
  -- y el aviso de que cambió su importe guarda la decisión de la persona.
  if v_row ->> 'source_type_raw' = 'groupSettlement'
     and (v_row ->> 'origin_reason_key' is not null
          or (v_row ->> 'status_raw' = 'approved' and public.web_inbox_tx_alive(v_row))) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('inbox_drafts', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- «Es el mismo» y «Sí, es ese pago». `p_arriving_id` desaparece dentro de `p_holder_id`.
--   p_new_holder  null si el que sostiene ya existe; si no, las columnas del borrador del pago planificado que se crea.
--   p_cols        los campos que quedan en el que sostiene.
--   p_join        {"source", "before", "after", "member", "estimate"} del `InboxJoinRecord`: la fuente y los campos del que
--                 sostiene antes y después, y lo absorbido SIN texto crudo (lo pone la base). Y "expect", lo que leyó el
--                 Worker: importes y fuentes de los dos, y la próxima fecha del pago si se crea su borrador.
create or replace function public.web_join_drafts(
  p_holder_id uuid, p_arriving_id uuid, p_new_holder jsonb, p_cols jsonb, p_join jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_arriving jsonb;
  v_holder jsonb;
  v_theirs jsonb;
  v_rec jsonb;
  v_members jsonb;
  v_pay jsonb;
  v_pay_id uuid;
begin
  perform public.web_personal_write_guard();
  if p_holder_id is null or p_holder_id = p_arriving_id or jsonb_typeof(p_join) is distinct from 'object'
     or jsonb_typeof(p_join -> 'source') is distinct from 'object' or jsonb_typeof(p_join -> 'before') is distinct from 'object'
     or jsonb_typeof(p_join -> 'after') is distinct from 'object' or jsonb_typeof(p_join -> 'member') is distinct from 'object'
     or jsonb_typeof(p_join -> 'member' -> 'fields') is distinct from 'object'
     or jsonb_typeof(p_join -> 'member' -> 'facts') is distinct from 'object'
     or p_join -> 'member' ? 'rawText' or length(p_join::text) > 32768 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_arriving := public.web_inbox_pending(p_arriving_id);
  if v_arriving ->> 'source_scheduled_payment_ref' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  v_theirs := public.yala_web_registro_de_union(v_arriving ->> 'join_record_raw');

  if p_new_holder is not null then
    perform public.web_inbox_check(p_new_holder, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref',
      'tag_refs', 'source_type_raw', 'evidence', 'confidence_amount', 'confidence_date', 'confidence_merchant',
      'confidence_subcategory', 'needs_user_input', 'created_at', 'source_scheduled_payment_ref']);
    v_pay_id := (p_new_holder ->> 'source_scheduled_payment_ref')::uuid;
    if v_pay_id is null or coalesce(p_new_holder ->> 'source_type_raw', '') not in ('scheduledPayment', 'subscription')
       or public.web_personal_row('inbox_drafts', p_holder_id) is not null then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_pay := public.web_personal_row('scheduled_payments', v_pay_id);
    if v_pay is null or coalesce((v_pay ->> 'deleted')::boolean, false) then
      raise exception 'yala_not_found' using errcode = 'P0001';
    end if;
    if v_pay ->> 'group_zone_id' is not null then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    -- Entre leer y escribir el iPhone pudo crear el suyo, o pagarlo.
    if not coalesce((v_pay ->> 'is_active')::boolean, false)
       or (v_pay ->> 'next_due_date')::timestamptz is distinct from (p_join -> 'expect' ->> 'next_due')::timestamptz
       or exists (select 1 from public.inbox_drafts d where d.user_id = (select auth.uid()) and d.deleted = false
                    and d.status_raw = 'pending' and d.source_scheduled_payment_ref = v_pay_id) then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    perform public.web_inbox_write(p_holder_id, p_new_holder || jsonb_build_object('status_raw', 'pending'), p_row_hlc);
    v_holder := public.web_personal_row('inbox_drafts', p_holder_id);
  else
    v_holder := public.web_inbox_pending(p_holder_id);
  end if;
  v_rec := public.yala_web_registro_de_union(v_holder ->> 'join_record_raw');

  -- Solo un pago planificado absorbe a uno que ya tenía algo unido.
  if v_theirs is not null and v_holder ->> 'source_scheduled_payment_ref' is null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  -- Lo que el Worker leyó tiene que seguir así.
  if (coalesce(v_theirs -> 'holderBefore', v_arriving) ->> 'amount')::numeric
       is distinct from (p_join -> 'member' -> 'fields' ->> 'amount')::numeric
     or (p_join -> 'expect' ->> 'arriving_amount')::numeric is distinct from (v_arriving ->> 'amount')::numeric
     or (p_join -> 'expect' ->> 'holder_amount')::numeric is distinct from (v_holder ->> 'amount')::numeric
     or coalesce((p_join -> 'expect' ->> 'arriving_members')::int, 0) <> coalesce(jsonb_array_length(v_theirs -> 'members'), 0)
     or coalesce((p_join -> 'expect' ->> 'holder_members')::int, 0) <> coalesce(jsonb_array_length(v_rec -> 'members'), 0) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  v_members := jsonb_build_array((p_join -> 'member') || case when v_arriving ->> 'raw_text' is null then '{}'::jsonb
                                   else jsonb_build_object('rawText', v_arriving ->> 'raw_text') end)
               || coalesce(v_theirs -> 'members', '[]'::jsonb);
  if v_rec is null then
    v_rec := jsonb_build_object('version', 1, 'holderSource', p_join -> 'source', 'holderBefore', p_join -> 'before',
                                'holderAfter', p_join -> 'after', 'members', v_members);
    if p_new_holder is not null then
      v_rec := v_rec || jsonb_build_object('holderCreatedByJoin', true);
    end if;
    if jsonb_typeof(p_join -> 'estimate') = 'boolean' then
      v_rec := v_rec || jsonb_build_object('holderIsEstimate', p_join -> 'estimate');
    end if;
  else
    v_rec := v_rec || jsonb_build_object('holderAfter', p_join -> 'after', 'members', (v_rec -> 'members') || v_members);
  end if;

  perform public.web_inbox_check(p_cols, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref',
    'confidence_subcategory', 'needs_user_input', 'cached_account_name', 'cached_subcategory_name', 'cached_category_color_hex',
    'cached_subcategory_icon', 'cached_currency_code']);
  perform public.web_inbox_write(p_holder_id, p_cols || jsonb_build_object('join_record_raw', v_rec::text), p_row_hlc);
  perform public.web_personal_apply('inbox_drafts', p_arriving_id, 'tombstone', null, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'sync_id', p_holder_id, 'joined', p_arriving_id);
end;
$$;

-- «Separar». `p_cols`: lo que recupera el que sostiene. `p_members`: una entrada por fuente unida, en orden:
-- {"id": id nuevo, "cols": {sus columnas}}. El texto crudo de cada una lo pone la base. Si el pago planificado solo
-- existía para casar el cargo (`holderCreatedByJoin`), su borrador se borra.
create or replace function public.web_separate_draft(p_sync_id uuid, p_cols jsonb, p_members jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_rec jsonb;
  v_m jsonb;
  v_e jsonb;
  v_i integer;
  v_id uuid;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_inbox_pending(p_sync_id);
  v_rec := public.yala_web_registro_de_union(v_row ->> 'join_record_raw');
  if v_rec is null then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_members) is distinct from 'array' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if jsonb_array_length(p_members) <> jsonb_array_length(v_rec -> 'members') then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  for v_i in 0 .. jsonb_array_length(p_members) - 1 loop
    v_e := p_members -> v_i;
    v_m := v_rec -> 'members' -> v_i;
    v_id := (v_e ->> 'id')::uuid;
    if v_id is null or public.web_personal_row('inbox_drafts', v_id) is not null then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_inbox_check(v_e -> 'cols', array['note', 'amount', 'date', 'account_ref', 'subcategory_ref',
      'source_type_raw', 'evidence', 'confidence_amount', 'confidence_date', 'confidence_merchant',
      'confidence_subcategory', 'needs_user_input', 'cached_account_name', 'cached_subcategory_name',
      'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code', 'created_at']);
    if (v_e -> 'cols' ->> 'amount')::numeric is distinct from (v_m -> 'fields' ->> 'amount')::numeric
       or v_e -> 'cols' ->> 'source_type_raw' is distinct from v_m ->> 'sourceTypeRaw'
       or coalesce(v_e -> 'cols' ->> 'source_type_raw', '') in ('groupExpense', 'groupSettlement', 'groupScheduledExpense') then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    perform public.web_inbox_write(v_id, (v_e -> 'cols') || jsonb_build_object(
      'status_raw', 'pending', 'raw_text', v_m -> 'rawText'), p_row_hlc);
  end loop;
  if coalesce((v_rec ->> 'holderCreatedByJoin')::boolean, false) then
    perform public.web_personal_apply('inbox_drafts', p_sync_id, 'tombstone', null, p_row_hlc);
  else
    perform public.web_inbox_check(p_cols, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref',
      'confidence_subcategory', 'needs_user_input', 'cached_account_name', 'cached_subcategory_name',
      'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code']);
    perform public.web_inbox_write(p_sync_id, p_cols || jsonb_build_object('join_record_raw', null), p_row_hlc);
  end if;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'sync_id', p_sync_id);
end;
$$;

-- ═══ 4 · Permisos ════════════════════════════════════════════════════════════════════════════════════════════════════

do $grants$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'web_inbox_is_group(jsonb)', 'web_inbox_pending(uuid)', 'web_inbox_archived(uuid)', 'web_inbox_tx_alive(jsonb)',
    'web_inbox_write(uuid,jsonb,text)', 'web_inbox_check(jsonb,text[])', 'web_inbox_move_payment(jsonb,jsonb,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader, yala_web';
  end loop;
  foreach v_sig in array array[
    'web_edit_linked_draft(uuid,jsonb,text)',
    'web_approve_linked_draft(uuid,uuid,jsonb,jsonb,jsonb,text)', 'web_discard_linked_draft(uuid,timestamptz,jsonb,text)',
    'web_return_draft(uuid,jsonb,jsonb,text)', 'web_delete_draft(uuid,text)',
    'web_join_drafts(uuid,uuid,jsonb,jsonb,jsonb,text)', 'web_separate_draft(uuid,jsonb,jsonb,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
  end loop;
end $grants$;

-- ═══ 5 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════

do $verify$
declare
  v_sig text;
  v_role text;
  v_def boolean;
  v_conf text[];
begin
  foreach v_sig in array array[
    'public.web_edit_linked_draft(uuid,jsonb,text)', 'public.web_approve_linked_draft(uuid,uuid,jsonb,jsonb,jsonb,text)',
    'public.web_discard_linked_draft(uuid,timestamptz,jsonb,text)', 'public.web_return_draft(uuid,jsonb,jsonb,text)',
    'public.web_delete_draft(uuid,text)', 'public.web_join_drafts(uuid,uuid,jsonb,jsonb,jsonb,text)',
    'public.web_separate_draft(uuid,jsonb,jsonb,text)'] loop
    select p.prosecdef, p.proconfig into v_def, v_conf from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_def, false) or not ('search_path=public' = any (coalesce(v_conf, array[]::text[]))) then
      raise exception 'web9_01 verify: % falta, no es SECURITY DEFINER o no fija search_path', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_01 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_01 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array array[
    'public.web_inbox_pending(uuid)', 'public.web_inbox_archived(uuid)', 'public.web_inbox_write(uuid,jsonb,text)',
    'public.web_inbox_check(jsonb,text[])', 'public.web_inbox_move_payment(jsonb,jsonb,text)',
    'public.web_inbox_tx_alive(jsonb)', 'public.web_inbox_is_group(jsonb)'] loop
    if has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_01 verify: yala_web ejecuta el interno %', v_sig;
    end if;
  end loop;
  if not has_table_privilege('yala_web', 'public.inbox_draft_links', 'SELECT') then
    raise exception 'web9_01 verify: yala_web no lee inbox_draft_links';
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_table_privilege(v_role, 'public.inbox_draft_links', 'SELECT') then
      raise exception 'web9_01 verify: % lee inbox_draft_links', v_role;
    end if;
  end loop;
  raise notice 'web9_01 OK · pendientes planificados y unidos, Archivados, unir y separar desde la web';
end $verify$;
