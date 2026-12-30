-- web9_08_paridad_categorias (2026-12-29, YAL-848 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web, como en el iPhone: elimina una categoría o una subcategoría moviendo sus registros a otra,
-- y elimina una etiqueta sin perder los registros que la llevan. Las categorías que Yala usa para tus grupos no se tocan.
--
-- QUÉ HACE. Cinco funciones SECURITY DEFINER nuevas, solo para `yala_web`:
--   · `web_category_contents(p_kind, p_id)`: lo que cuelga de una categoría (`p_kind = 'category'`) o de una subcategoría
--     (`'subcategory'`), si se puede eliminar, y la `huella` de sus registros. Solo lee.
--   · `web_remove_category(p_kind, p_id, p_mode, p_to, p_huella, p_row_hlc)`: la elimina. `p_mode`:
--       'empty'  — no tiene registros. Si los tiene, `yala_conflict`.
--       'move'   — sus registros pasan a la subcategoría `p_to`. Con una categoría viaja todo lo demás
--                  (`CategoryRecordsMoveService.moveAllAndDelete`); con una subcategoría, solo los registros
--                  (`SubcategoryTransferViewModel.transferTransactions`), y lo demás se queda sin subcategoría.
--       'delete' — solo una subcategoría: borra sus registros (`deleteTransactions`). `p_huella` dice cuáles vio la persona.
--   · `web_create_category(p_id, p_fields, p_sub_id, p_sub_fields, p_row_hlc)`: una categoría y su primera subcategoría, juntas.
--   · `web_tag_contents(p_id)`: cuántos registros llevan una etiqueta. Solo lee.
--   · `web_remove_tag(p_id, p_row_hlc)`: la quita de todo lo que la lleva y la elimina (`EntityDeletionService.deleteTag`).
-- Y cambia tres de web6_01, que quedan con la misma firma y los mismos permisos:
--   · `web_upsert_category` y `web_upsert_subcategory` rechazan las de sistema (`is_system`: «Grupos», «Cobros de grupos»).
--   · `web_upsert_tag` acepta 20 letras de nombre y no 60 (`TagNameLimit`).
--
-- LO QUE NO SE ELIMINA. Una categoría o subcategoría de sistema, ni la que guarda «Ajustes de saldo» o la de las
-- transferencias: sus registros son saldos iniciales y transferencias, y pasarían a contarse como gastos. La nube no guarda
-- ese papel: se reconoce con la regla de la app (`Subcategory.inferredSystemRole`: sembrada por Yala y con uno de esos
-- nombres). Por eso la web no puede renombrarlas; y si se renombró en un iPhone, se la reconoce por lo que guarda: sembrada
-- por Yala y con todos sus registros de ajuste o de transferencia. Un registro de Grupos o la pata de una transferencia se mueve, pero no se borra desde aquí: el siguiente sync
-- devolvería el primero y la segunda dejaría coja a su pareja.
--
-- Escriben por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone. Cada operación es
-- una sola transacción. Para eso `web_personal_entities()` suma `merchant_memory` y `cashflow_lines` a la lista que tenga:
-- ninguna función con EXECUTE deja elegir la tabla, así que la web no gana otra forma de escribir en ellas.
--
-- `yala_web` recibe EXECUTE de esas cinco y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. Ningún
-- permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01 y web7_01: primero staging, después producción, antes de desplegar la web.
-- Idempotente. Si alguien vuelve a aplicar web6_01, web7_01 o la marcha atrás de web7_01 o de web9_03, hay que volver a aplicar esta. Sin
-- ella la web sigue en pie: no sale «Eliminar» y lo demás funciona. Marcha atrás: web9_08_paridad_categorias_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_existing(text,uuid)') is null
     or to_regprocedure('public.web_upsert_category(uuid,jsonb,text)') is null
     or to_regprocedure('public.web_upsert_subcategory(uuid,jsonb,text)') is null
     or to_regprocedure('public.web_upsert_tag(uuid,jsonb,text)') is null then
    raise exception 'web9_08: falta web6_01 (web_personal_*, web_upsert_*). No se toca.';
  end if;
  if not ('favorite_payments' = any (public.web_personal_entities())) then
    raise exception 'web9_08: falta web7_01 (favoritos). No se toca.';
  end if;
  if to_regclass('public.merchant_memory') is null or to_regclass('public.cashflow_lines') is null then
    raise exception 'web9_08: falta public.merchant_memory o public.cashflow_lines. No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_08: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (sin EXECUTE para nadie) ══════════════════════════════════════════════════════════════════════════

do $$
declare
  v_list text[] := public.web_personal_entities();
  v_t text;
begin
  foreach v_t in array array['merchant_memory', 'cashflow_lines'] loop
    if not (v_t = any (v_list)) then
      v_list := v_list || v_t;
    end if;
  end loop;
  execute format(
    'create or replace function public.web_personal_entities() returns text[] language sql immutable '
    'set search_path = public as $body$ select %L::text[] $body$', v_list);
end $$;

revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- ¿La subcategoría es de sistema? Marcada (`is_system`), o sembrada por Yala con el nombre de «Ajustes de saldo» o de las
-- transferencias en algún idioma (`Subcategory.isAnySystem`). Los nombres son los de `Yala/Models/Subcategory.swift`, y
-- `webapp/test/paridad2-categorias/` comprueba que coincidan.
create or replace function public.web_category_system_sub(p_name text, p_seed boolean, p_system boolean)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(p_system, false) or (coalesce(p_seed, false) and coalesce(p_name = any (array[
    'Ajustes de saldo', 'Balance adjustments', 'Balance adjustment', 'Saldoanpassungen', 'Saldoanpassung',
    'Ajustements de solde', 'Ajustement de solde', 'Rettifiche del saldo', 'Aggiustamento saldo', 'Ajuste de saldo',
    'Saldo-aanpassing', 'Korekta salda', '残高調整', '余额调整',
    'Transferencia entre cuentas', 'Transfer between accounts', 'Überweisung zwischen Konten', 'Virement entre comptes',
    'Trasferimento tra conti', 'Transferência entre contas', 'Transferencia entre contas',
    'Overschrijving tussen rekeningen', 'Transfer między kontami', '口座間振替', '账户间转账',
    'Account transfer', 'Kontoüberweisung', 'Rekeningoverdracht', '口座振替', '账户转账']), false))
$$;

-- ¿No se elimina ni recibe registros? La de sistema, y la que un iPhone renombró: sembrada por Yala y con todos sus registros de
-- ajuste o de transferencia.
create or replace function public.web_category_protected_sub(p_uid uuid, p_sub uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((
    select public.web_category_system_sub(s.name, s.is_default_seed, s.is_system)
           or (coalesce(s.is_default_seed, false)
               and coalesce((select bool_and(t.balance_adjustment_type is not null) from public.tx_items t
                              where t.user_id = p_uid and t.subcategory_ref = p_sub and not t.deleted), false))
      from public.subcategories s where s.user_id = p_uid and s.sync_id = p_sub), false)
$$;

-- Cuántas letras tiene un nombre, casi como `String.count` de Swift: un emoji compuesto, una bandera o una letra con su tilde
-- aparte cuentan una. El Worker cuenta exacto; aquí solo se frena lo que de verdad pasa del máximo.
create or replace function public.web_category_letters(p_text text)
returns integer
language sql
immutable
set search_path = public
as $$
  select length(regexp_replace(regexp_replace(regexp_replace(normalize(btrim(coalesce(p_text, ''))),
    '[\U0001F1E6-\U0001F1FF]{2}', 'x', 'g'),
    '[\u0300-\u036F\u20D0-\u20FF\uFE00-\uFE0F\U0001F3FB-\U0001F3FF\U000E0020-\U000E007F]', '', 'g'),
    '\u200D.', '', 'g'))
$$;

-- Lo que cuelga de una categoría o de una subcategoría. `null` si no existe o está borrada. Con `p_lock`, bloquea esas filas
-- hasta el final de la transacción.
create or replace function public.web_category_inventory(p_uid uuid, p_kind text, p_id uuid, p_lock boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_cat uuid;
  v_subs uuid[];
  v_protected boolean;
  v_income boolean;
  v_tx jsonb;
  v_drafts jsonb;
  v_sched uuid[];
  v_favs uuid[];
  v_mem uuid[];
  v_lines uuid[];
  v_budgets jsonb;
  v_huella text;
begin
  if p_kind is null or p_kind not in ('category', 'subcategory') or p_id is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if p_kind = 'category' then
    select to_jsonb(c) into v_row from public.categories c where c.user_id = p_uid and c.sync_id = p_id and not c.deleted;
    if v_row is null then
      return null;
    end if;
    v_cat := p_id;
    select coalesce(array_agg(s.sync_id order by s.sync_id), array[]::uuid[]),
           coalesce(bool_or(public.web_category_protected_sub(p_uid, s.sync_id)), false)
      into v_subs, v_protected
      from public.subcategories s where s.user_id = p_uid and s.category_ref = p_id and not s.deleted;
    v_protected := v_protected or coalesce((v_row ->> 'is_system')::boolean, false);
    v_income := coalesce((v_row ->> 'is_income')::boolean, false);
  else
    select to_jsonb(s) into v_row from public.subcategories s where s.user_id = p_uid and s.sync_id = p_id and not s.deleted;
    if v_row is null then
      return null;
    end if;
    v_subs := array[p_id];
    select coalesce(c.is_system, false), coalesce(c.is_income, false) into v_protected, v_income
      from public.categories c where c.user_id = p_uid and c.sync_id = (v_row ->> 'category_ref')::uuid and not c.deleted;
    v_protected := coalesce(v_protected, false)
      or public.web_category_protected_sub(p_uid, p_id);
  end if;

  -- También los presupuestos, que se reescriben enteros: un límite que el iPhone suba a la vez no se pisa.
  if p_lock then
    perform 1 from public.categories c where c.user_id = p_uid and c.sync_id = v_cat for update;
    perform 1 from public.subcategories s where s.user_id = p_uid and s.sync_id = any (v_subs) order by s.sync_id for update;
    perform 1 from public.tx_items t where t.user_id = p_uid and (t.subcategory_ref = any (v_subs) or t.category_ref = v_cat) and not t.deleted order by t.sync_id for update;
    perform 1 from public.inbox_drafts d where d.user_id = p_uid and d.subcategory_ref = any (v_subs) and not d.deleted order by d.sync_id for update;
    perform 1 from public.scheduled_payments s where s.user_id = p_uid and s.subcategory_ref = any (v_subs) and not s.deleted order by s.sync_id for update;
    perform 1 from public.favorite_payments f where f.user_id = p_uid and f.subcategory_ref = any (v_subs) and not f.deleted order by f.sync_id for update;
    perform 1 from public.merchant_memory m where m.user_id = p_uid and m.subcategory_ref = any (v_subs) and not m.deleted order by m.sync_id for update;
    perform 1 from public.cashflow_lines l where l.user_id = p_uid and (l.subcategory_ref = any (v_subs) or l.category_ref = v_cat) and not l.deleted order by l.sync_id for update;
    perform 1 from public.budgets b where b.user_id = p_uid and (b.subcategory_ids && v_subs or b.category_id = v_cat) and not b.deleted order by b.sync_id for update;
  end if;

  -- Los que llevan la categoría o una de sus subcategorías: uno antiguo puede tener la segunda y no la primera.
  select coalesce(jsonb_agg(jsonb_build_object('id', t.sync_id, 'seq', t.server_seq,
           'keep', t.split_expense_id is not null or t.split_settlement_id is not null or t.split_group_zone_id is not null
                   or nullif(t.split_lines_raw, '') is not null
                   or t.transfer_pair_id is not null or t.balance_adjustment_type is not null) order by t.sync_id), '[]'::jsonb)
    into v_tx
    from public.tx_items t
   where t.user_id = p_uid and (t.subcategory_ref = any (v_subs) or t.category_ref = v_cat) and not t.deleted;
  select coalesce(jsonb_agg(jsonb_build_object('id', d.sync_id, 'pending', coalesce(d.status_raw, 'pending') = 'pending') order by d.sync_id), '[]'::jsonb)
    into v_drafts from public.inbox_drafts d where d.user_id = p_uid and d.subcategory_ref = any (v_subs) and not d.deleted;
  select coalesce(array_agg(s.sync_id order by s.sync_id), array[]::uuid[]) into v_sched
    from public.scheduled_payments s where s.user_id = p_uid and s.subcategory_ref = any (v_subs) and not s.deleted;
  select coalesce(array_agg(f.sync_id order by f.sync_id), array[]::uuid[]) into v_favs
    from public.favorite_payments f where f.user_id = p_uid and f.subcategory_ref = any (v_subs) and not f.deleted;
  select coalesce(array_agg(m.sync_id order by m.sync_id), array[]::uuid[]) into v_mem
    from public.merchant_memory m where m.user_id = p_uid and m.subcategory_ref = any (v_subs) and not m.deleted;
  select coalesce(array_agg(l.sync_id order by l.sync_id), array[]::uuid[]) into v_lines
    from public.cashflow_lines l where l.user_id = p_uid and (l.subcategory_ref = any (v_subs) or l.category_ref = v_cat) and not l.deleted;
  -- `only`: sin estas subcategorías su filtro se queda vacío, que significa «todas».
  select coalesce(jsonb_agg(jsonb_build_object('id', b.sync_id,
           'counts', coalesce(b.subcategory_ids && v_subs, false),
           'only', coalesce(b.subcategory_ids && v_subs, false)
                   and not exists (select 1 from public.subcategories s where s.user_id = p_uid and not s.deleted
                                    and s.sync_id = any (b.subcategory_ids) and not (s.sync_id = any (v_subs)))) order by b.sync_id), '[]'::jsonb)
    into v_budgets
    from public.budgets b where b.user_id = p_uid and (b.subcategory_ids && v_subs or b.category_id = v_cat) and not b.deleted;

  select md5(coalesce(string_agg((e ->> 'id') || ':' || (e ->> 'seq'), ',' order by e ->> 'id'), '')) into v_huella
    from jsonb_array_elements(v_tx) e;

  return jsonb_build_object('kind', p_kind, 'id', p_id, 'name', v_row ->> 'name', 'is_income', v_income, 'protected', v_protected,
    'subs', to_jsonb(v_subs), 'tx', v_tx, 'drafts', v_drafts, 'scheduled', to_jsonb(v_sched), 'favorites', to_jsonb(v_favs),
    'memories', to_jsonb(v_mem), 'lines', to_jsonb(v_lines), 'budgets', v_budgets, 'huella', v_huella);
end;
$$;

-- Lo que lleva una etiqueta, tabla por tabla: `{"tx_items": [ids], …}`.
create or replace function public.web_tag_inventory(p_uid uuid, p_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'tx_items', (select coalesce(jsonb_agg(t.sync_id order by t.sync_id), '[]'::jsonb) from public.tx_items t where t.user_id = p_uid and p_id = any (t.tag_refs) and not t.deleted),
    'inbox_drafts', (select coalesce(jsonb_agg(t.sync_id order by t.sync_id), '[]'::jsonb) from public.inbox_drafts t where t.user_id = p_uid and p_id = any (t.tag_refs) and not t.deleted),
    'scheduled_payments', (select coalesce(jsonb_agg(t.sync_id order by t.sync_id), '[]'::jsonb) from public.scheduled_payments t where t.user_id = p_uid and p_id = any (t.tag_refs) and not t.deleted),
    'favorite_payments', (select coalesce(jsonb_agg(t.sync_id order by t.sync_id), '[]'::jsonb) from public.favorite_payments t where t.user_id = p_uid and p_id = any (t.tag_refs) and not t.deleted),
    'budgets', (select coalesce(jsonb_agg(t.sync_id order by t.sync_id), '[]'::jsonb) from public.budgets t where t.user_id = p_uid and p_id = any (t.tag_refs) and not t.deleted))
$$;

-- Una fila de la persona, sin candado propio: quien llama ya la bloqueó con `for update`.
create or replace function public.web_category_row(p_entity text, p_sync_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  if not (p_entity = any (public.web_personal_entities())) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  execute format('select to_jsonb(t) from public.%I t where t.user_id = $1 and t.sync_id = $2', p_entity)
     into v_row using (select auth.uid()), p_sync_id;
  return v_row;
end;
$$;

-- `web_personal_apply` para una fila ya bloqueada con `for update`. La de web6_01 pide además un candado por fila, que dura
-- hasta el final de la transacción: con unos 10.000 registros llena la tabla de candados y la operación falla siempre.
create or replace function public.web_category_apply(p_entity text, p_sync_id uuid, p_op text, p_fields jsonb, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_hlc text := public.web_personal_hlc_lift(p_row_hlc, public.web_personal_hlc_floor(public.web_category_row(p_entity, p_sync_id)));
  v_fh jsonb := '{}'::jsonb;
  v_r jsonb;
begin
  if p_op = 'tombstone' then
    v_r := public.apply_delta(p_entity, p_sync_id, 'tombstone', '{}'::jsonb, '{}'::jsonb, v_hlc, 1);
  else
    select jsonb_object_agg(u, v_hlc) into v_fh from unnest(public.web_personal_check_fields(p_entity, p_fields)) u;
    v_r := public.apply_delta(p_entity, p_sync_id, 'upsert', p_fields, v_fh, v_hlc, 1);
  end if;
  if coalesce((v_r ->> 'noop')::boolean, false) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
end;
$$;

-- Una lista de ids sin `p_out` y con `p_in`, sin repetir. Vacía va en `null`: el iPhone la lee igual que una lista vacía.
create or replace function public.web_category_list(p_list jsonb, p_out uuid[], p_in uuid)
returns jsonb
language sql
immutable
set search_path = public
as $$
  select coalesce(jsonb_agg(x.id order by x.id), 'null'::jsonb) from (
    select distinct e.v::uuid as id
      from jsonb_array_elements_text(case when jsonb_typeof(p_list) = 'array' then p_list else '[]'::jsonb end) e(v)
     where not (e.v::uuid = any (p_out))
    union select p_in where p_in is not null) x
$$;

-- El grupo `budget` de un presupuesto, entero, con estas subcategorías y etiquetas.
create or replace function public.web_category_budget(p_row jsonb, p_subs jsonb, p_tags jsonb)
returns jsonb
language sql
immutable
set search_path = public
as $$
  select jsonb_build_object('budget', jsonb_build_object('limit_amount', p_row -> 'limit_amount', 'currency_code', p_row -> 'currency_code',
    'natures', p_row -> 'natures', 'subcategory_ids', p_subs, 'account_ids', p_row -> 'account_ids', 'tag_refs', p_tags))
$$;

-- ═══ 2 · Las tres de web6_01 que cambian ════════════════════════════════════════════════════════════════════════════

-- web_upsert_category: como en web6_01, y una de sistema no se edita, ni se oculta, ni se ordena.
create or replace function public.web_upsert_category(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('categories', p_sync_id);
  if public.web_personal_touches(p_fields, array['is_system', 'is_default_seed'])
     or coalesce((v_existing ->> 'is_system')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if (v_existing is null or public.web_personal_touches(p_fields, array['name']))
     and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 80) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('categories', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_upsert_subcategory: como en web6_01, y una de sistema no se edita, ni se cuelga nada de una categoría de sistema, ni se
-- renombra la de los ajustes de saldo o la de las transferencias.
create or replace function public.web_upsert_subcategory(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_existing jsonb;
  v_cat jsonb := public.web_personal_field(p_fields, 'category_ref');
begin
  v_existing := public.web_personal_existing('subcategories', p_sync_id);
  if public.web_personal_touches(p_fields, array['is_system', 'is_default_seed'])
     or coalesce((v_existing ->> 'is_system')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 80))
     or (v_existing is null and not public.web_personal_has_value(p_fields, 'category_ref'))
     or (v_cat is not null and (jsonb_typeof(v_cat) = 'null' or not public.web_personal_ref_ok('categories', v_cat))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- «Ajustes de saldo» y la de las transferencias se reconocen por el nombre: con otro perderían su protección.
  if public.web_personal_touches(p_fields, array['name']) and v_existing ->> 'name' is distinct from (public.web_personal_field(p_fields, 'name') #>> '{}')
     and public.web_category_system_sub(v_existing ->> 'name', (v_existing ->> 'is_default_seed')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.categories c where c.user_id = v_uid and c.is_system
              and c.sync_id in ((v_cat #>> '{}')::uuid, (v_existing ->> 'category_ref')::uuid)) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('subcategories', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_upsert_tag: como en web6_01, con 20 letras de nombre. Una que ya tenga más se puede editar sin tocarle el nombre.
create or replace function public.web_upsert_tag(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('tags', p_sync_id);
  if (v_existing is null or public.web_personal_touches(p_fields, array['name']))
     and (not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 400)
          or public.web_category_letters(public.web_personal_field(p_fields, 'name') #>> '{}') > 20) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('tags', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- ═══ 3 · Las operaciones nuevas (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════

create or replace function public.web_category_contents(p_kind text, p_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v jsonb := public.web_category_inventory(v_uid, p_kind, p_id, false);
begin
  if v is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object('kind', p_kind, 'id', p_id, 'name', v -> 'name', 'is_income', v -> 'is_income', 'protected', v -> 'protected',
    'records', jsonb_array_length(v -> 'tx'),
    'only_move', exists (select 1 from jsonb_array_elements(v -> 'tx') e where (e ->> 'keep')::boolean),
    'scheduled', jsonb_array_length(v -> 'scheduled'), 'favorites', jsonb_array_length(v -> 'favorites'),
    'drafts', (select count(*) from jsonb_array_elements(v -> 'drafts') e where (e ->> 'pending')::boolean),
    'budgets', (select count(*) from jsonb_array_elements(v -> 'budgets') e where (e ->> 'counts')::boolean),
    'budgets_only', (select count(*) from jsonb_array_elements(v -> 'budgets') e where (e ->> 'only')::boolean),
    'huella', v -> 'huella');
end;
$$;

create or replace function public.web_remove_category(p_kind text, p_id uuid, p_mode text, p_to uuid, p_huella text, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_inv jsonb;
  v_subs uuid[];
  v_to jsonb;
  v_to_cat uuid;
  -- Mover una categoría se lleva todo; en lo demás, lo que no es un registro se queda sin subcategoría.
  v_follow boolean := p_kind = 'category' and p_mode = 'move';
  v_sub jsonb;
  v_row jsonb;
  v_cols jsonb;
  v_lines uuid[];
  e jsonb;
  v_id uuid;
begin
  if p_mode is null or p_mode not in ('empty', 'move', 'delete') or (p_mode = 'move') <> (p_to is not null)
     or (p_mode = 'delete' and (p_kind is distinct from 'subcategory' or p_huella is null)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Dos peticiones a la vez sobre las mismas subcategorías van en fila india, en el mismo orden, ANTES de leer lo que hay
  -- dentro: si no, mover a una subcategoría mientras otra pestaña la elimina dejaría los registros sin sitio.
  v_inv := public.web_category_inventory(v_uid, p_kind, p_id, false);
  if v_inv is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  for v_id in select distinct x.id from (select x.value::uuid as id from jsonb_array_elements_text(v_inv -> 'subs') x union all select p_to) x
               where x.id is not null order by x.id loop
    perform public.web_personal_row('subcategories', v_id);
  end loop;
  v_inv := public.web_category_inventory(v_uid, p_kind, p_id, true);
  if v_inv is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if (v_inv ->> 'protected')::boolean then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(x.value::uuid), array[]::uuid[]) into v_subs from jsonb_array_elements_text(v_inv -> 'subs') x;

  if p_mode = 'move' then
    v_to := public.web_personal_row('subcategories', p_to);
    if v_to is null or (v_to ->> 'deleted')::boolean then
      raise exception 'yala_not_found' using errcode = 'P0001';
    end if;
    v_to_cat := (v_to ->> 'category_ref')::uuid;
    if p_to = any (v_subs) or (p_kind = 'category' and v_to_cat = p_id) or not coalesce((v_to ->> 'is_visible')::boolean, true)
       or public.web_category_protected_sub(v_uid, p_to)
       or not exists (select 1 from public.categories c where c.user_id = v_uid and c.sync_id = v_to_cat and not c.deleted
                        and not coalesce(c.is_system, false) and coalesce(c.is_income, false) = (v_inv ->> 'is_income')::boolean) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
  elsif p_mode = 'empty' and jsonb_array_length(v_inv -> 'tx') > 0 then
    raise exception 'yala_conflict' using errcode = 'P0001';
  elsif p_mode = 'delete' then
    if v_inv ->> 'huella' is distinct from p_huella then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    if exists (select 1 from jsonb_array_elements(v_inv -> 'tx') x where (x.value ->> 'keep')::boolean) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
  end if;

  -- Registros.
  for e in select value from jsonb_array_elements(v_inv -> 'tx') loop
    if p_mode = 'delete' then
      perform public.web_category_apply('tx_items', (e ->> 'id')::uuid, 'tombstone', null, p_row_hlc);
    else
      perform public.web_category_apply('tx_items', (e ->> 'id')::uuid, 'upsert', jsonb_build_object(
        'subcategory_ref', jsonb_build_object('subcategory_ref', p_to), 'category_ref', jsonb_build_object('category_ref', v_to_cat)), p_row_hlc);
    end if;
  end loop;

  -- Lo demás que apunta a la subcategoría: sigue a los registros o se queda sin ella.
  v_sub := jsonb_build_object('subcategory_ref', jsonb_build_object('subcategory_ref', case when v_follow then p_to end));
  for v_id in select x.value::uuid from jsonb_array_elements_text(v_inv -> 'scheduled') x loop
    perform public.web_personal_apply('scheduled_payments', v_id, 'upsert', v_sub, p_row_hlc);
  end loop;
  for v_id in select x.value::uuid from jsonb_array_elements_text(v_inv -> 'favorites') x loop
    perform public.web_personal_apply('favorite_payments', v_id, 'upsert', v_sub, p_row_hlc);
  end loop;
  for v_id in select x.value::uuid from jsonb_array_elements_text(v_inv -> 'memories') x loop
    perform public.web_personal_apply('merchant_memory', v_id, 'upsert', v_sub, p_row_hlc);
  end loop;
  for e in select value from jsonb_array_elements(v_inv -> 'drafts') loop
    perform public.web_personal_apply('inbox_drafts', (e ->> 'id')::uuid, 'upsert',
      case when (e ->> 'pending')::boolean then v_sub else '{"subcategory_ref":{"subcategory_ref":null}}'::jsonb end, p_row_hlc);
  end loop;

  -- Flujo de caja. Una línea que llega a un sitio que ya tiene la suya se apaga: su previsión no se cuenta dos veces.
  select coalesce(array_agg(x.value::uuid), array[]::uuid[]) into v_lines from jsonb_array_elements_text(v_inv -> 'lines') x;
  foreach v_id in array v_lines loop
    v_row := public.web_personal_row('cashflow_lines', v_id);
    v_cols := '{}'::jsonb;
    if v_row ->> 'subcategory_ref' is not null then
      v_cols := v_cols || v_sub;
    end if;
    if p_kind = 'category' then
      v_cols := v_cols || jsonb_build_object('category_ref', jsonb_build_object('category_ref', case when v_follow then v_to_cat end));
    end if;
    if v_follow and exists (select 1 from public.cashflow_lines l where l.user_id = v_uid and not l.deleted and not (l.sync_id = any (v_lines))
         and l.plan_ref is not distinct from (v_row ->> 'plan_ref')::uuid
         and case when v_row ->> 'subcategory_ref' is not null then l.subcategory_ref = p_to
                  else l.subcategory_ref is null and l.category_ref = v_to_cat end) then
      v_cols := v_cols || '{"is_enabled":{"is_enabled":false}}'::jsonb;
    end if;
    perform public.web_personal_apply('cashflow_lines', v_id, 'upsert', v_cols, p_row_hlc);
  end loop;

  -- Presupuestos: con una categoría que se mueve, pasan a contar el destino en su lugar.
  for e in select value from jsonb_array_elements(v_inv -> 'budgets') loop
    v_row := public.web_personal_row('budgets', (e ->> 'id')::uuid);
    v_cols := '{}'::jsonb;
    if (e ->> 'counts')::boolean then
      v_cols := public.web_category_budget(v_row, public.web_category_list(v_row -> 'subcategory_ids', v_subs, case when v_follow then p_to end), v_row -> 'tag_refs');
    end if;
    if p_kind = 'category' and (v_row ->> 'category_id')::uuid = p_id then
      v_cols := v_cols || '{"category_id":{"category_id":null}}'::jsonb;
    end if;
    perform public.web_personal_apply('budgets', (e ->> 'id')::uuid, 'upsert', v_cols, p_row_hlc);
  end loop;

  -- Un registro que llegó mientras tanto no puede quedarse apuntando a algo que ya no está.
  if exists (select 1 from public.tx_items t where t.user_id = v_uid and not t.deleted
               and (t.subcategory_ref = any (v_subs) or (p_kind = 'category' and t.category_ref = p_id))) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  foreach v_id in array v_subs loop
    perform public.web_personal_apply('subcategories', v_id, 'tombstone', null, p_row_hlc);
  end loop;
  if p_kind = 'category' then
    perform public.web_personal_apply('categories', p_id, 'tombstone', null, p_row_hlc);
  end if;
  return jsonb_build_object('op', 'tombstone', 'sync_id', p_id, 'records', jsonb_array_length(v_inv -> 'tx'));
end;
$$;

-- Una categoría nueva nace con su primera subcategoría: al registrar se elige una, y sin ella no hay nada que elegir.
create or replace function public.web_create_category(p_id uuid, p_fields jsonb, p_sub_id uuid, p_sub_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  if p_id is null or p_sub_id is null or lower(public.web_personal_field(p_sub_fields, 'category_ref') #>> '{}') is distinct from p_id::text then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if public.web_personal_row('categories', p_id) is not null or public.web_personal_row('subcategories', p_sub_id) is not null then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_upsert_category(p_id, p_fields, p_row_hlc);
  perform public.web_upsert_subcategory(p_sub_id, p_sub_fields, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_id, 'sub_id', p_sub_id, 'created', true);
end;
$$;

create or replace function public.web_tag_contents(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v jsonb;
begin
  if not public.web_personal_alive('tags', p_id) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  v := public.web_tag_inventory(v_uid, p_id);
  return jsonb_build_object('id', p_id, 'records', jsonb_array_length(v -> 'tx_items'));
end;
$$;

create or replace function public.web_remove_tag(p_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_inv jsonb;
  v_entity text;
  v_id uuid;
  v_row jsonb;
  v_tags jsonb;
begin
  if public.web_personal_existing('tags', p_id) is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  perform 1 from public.tx_items t where t.user_id = v_uid and p_id = any (t.tag_refs) and not t.deleted order by t.sync_id for update;
  perform 1 from public.inbox_drafts t where t.user_id = v_uid and p_id = any (t.tag_refs) and not t.deleted order by t.sync_id for update;
  perform 1 from public.scheduled_payments t where t.user_id = v_uid and p_id = any (t.tag_refs) and not t.deleted order by t.sync_id for update;
  perform 1 from public.favorite_payments t where t.user_id = v_uid and p_id = any (t.tag_refs) and not t.deleted order by t.sync_id for update;
  perform 1 from public.budgets t where t.user_id = v_uid and p_id = any (t.tag_refs) and not t.deleted order by t.sync_id for update;
  v_inv := public.web_tag_inventory(v_uid, p_id);
  foreach v_entity in array array['tx_items', 'inbox_drafts', 'scheduled_payments', 'favorite_payments', 'budgets'] loop
    for v_id in select x.value::uuid from jsonb_array_elements_text(v_inv -> v_entity) x loop
      v_row := public.web_category_row(v_entity, v_id);
      v_tags := public.web_category_list(v_row -> 'tag_refs', array[p_id], null);
      perform public.web_category_apply(v_entity, v_id, 'upsert',
        case when v_entity = 'budgets' then public.web_category_budget(v_row, v_row -> 'subcategory_ids', v_tags)
             else jsonb_build_object('tag_refs', jsonb_build_object('tag_refs', v_tags)) end, p_row_hlc);
    end loop;
  end loop;
  perform public.web_personal_apply('tags', p_id, 'tombstone', null, p_row_hlc);
  return jsonb_build_object('op', 'tombstone', 'sync_id', p_id, 'records', jsonb_array_length(v_inv -> 'tx_items'));
end;
$$;

-- ═══ 4 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_category_system_sub(text, boolean, boolean) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_protected_sub(uuid, uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_letters(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_inventory(uuid, text, uuid, boolean) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_row(text, uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_apply(text, uuid, text, jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_list(jsonb, uuid[], uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_category_budget(jsonb, jsonb, jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_tag_inventory(uuid, uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;

revoke execute on function public.web_category_contents(text, uuid) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_remove_category(text, uuid, text, uuid, text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_create_category(uuid, jsonb, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_tag_contents(uuid) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_remove_tag(uuid, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_category_contents(text, uuid) to yala_web;
grant execute on function public.web_remove_category(text, uuid, text, uuid, text, text) to yala_web;
grant execute on function public.web_create_category(uuid, jsonb, uuid, jsonb, text) to yala_web;
grant execute on function public.web_tag_contents(uuid) to yala_web;
grant execute on function public.web_remove_tag(uuid, text) to yala_web;

-- ═══ 5 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_category_contents(text,uuid)', 'public.web_remove_category(text,uuid,text,uuid,text,text)',
    'public.web_create_category(uuid,jsonb,uuid,jsonb,text)', 'public.web_tag_contents(uuid)', 'public.web_remove_tag(uuid,text)',
    'public.web_upsert_category(uuid,jsonb,text)', 'public.web_upsert_subcategory(uuid,jsonb,text)', 'public.web_upsert_tag(uuid,jsonb,text)'];
  c_helpers constant text[] := array[
    'public.web_personal_entities()', 'public.web_category_system_sub(text,boolean,boolean)', 'public.web_category_letters(text)', 'public.web_category_protected_sub(uuid,uuid)',
    'public.web_category_inventory(uuid,text,uuid,boolean)', 'public.web_category_list(jsonb,uuid[],uuid)',
    'public.web_category_row(text,uuid)', 'public.web_category_apply(text,uuid,text,jsonb,text)',
    'public.web_category_budget(jsonb,jsonb,jsonb)', 'public.web_tag_inventory(uuid,uuid)'];
  v_sig text;
  v_role text;
  v_tbl text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_08 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef or v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web9_08 verify: % no es SECURITY DEFINER con search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_08 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_08 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_helpers loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if to_regprocedure(v_sig) is null or has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_08 verify: % falta o la puede ejecutar %', v_sig, v_role;
      end if;
    end loop;
  end loop;
  if not (array['tx_items', 'favorite_payments', 'merchant_memory', 'cashflow_lines'] <@ public.web_personal_entities()) then
    raise exception 'web9_08 verify: a web_personal_entities() le faltan tablas';
  end if;
  if public.web_category_letters('Vacaciones 🇵🇪👨‍👩‍👧') <> 13 or public.web_category_letters('Cafe' || U&'\0301') <> 4 then
    raise exception 'web9_08 verify: web_category_letters no cuenta letras';
  end if;
  -- Ni la web ni el conector ganan permisos de tabla con esto.
  foreach v_tbl in array array['categories', 'subcategories', 'tags', 'tx_items', 'inbox_drafts', 'scheduled_payments', 'favorite_payments',
                               'budgets', 'merchant_memory', 'cashflow_lines'] loop
    foreach v_role in array array['yala_web', 'yala_mcp_reader'] loop
      if has_table_privilege(v_role, 'public.' || v_tbl, 'INSERT') or has_table_privilege(v_role, 'public.' || v_tbl, 'UPDATE')
         or has_table_privilege(v_role, 'public.' || v_tbl, 'DELETE') then
        raise exception 'web9_08 verify: % tiene permisos que no debe en %', v_role, v_tbl;
      end if;
    end loop;
  end loop;
  raise notice 'web9_08 OK · eliminar categorías y etiquetas: cinco funciones, solo para yala_web';
end $verify$;
