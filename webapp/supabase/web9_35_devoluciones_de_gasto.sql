-- web9_35_devoluciones_de_gasto (2027-01-01, YAL-929 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web, como en el iPhone: un ingreso puede ser la devolución de un gasto. Pagas S/ 100, te devuelven 85 y tu
-- gasto es 15. Se une al crearlo, al editarlo o al guardarlo desde la Bandeja, se quita del gasto, y al eliminar el gasto se elige qué pasa
-- con sus devoluciones.
--
-- CÓMO SE GUARDA. El gasto y sus devoluciones llevan el mismo `tx_items.refund_bag_id` (devoluciones_2_4). Los importes no se tocan nunca:
-- «mi parte» se calcula al leer. Las reglas son las de `DevolucionesService` y `BolsaDelGastoLogic` del iPhone.
--
-- QUÉ AÑADE. Cinco funciones SECURITY DEFINER, solo para `yala_web`, cada una en UNA transacción:
--   · `web_link_refund(p_sync_id, p_fields, p_expense_id, p_row_hlc)`: crea o edita el ingreso y lo une al gasto, con su categoría.
--   · `web_unlink_refund(p_sync_id, p_fields, p_row_hlc)`: «Quitar de este gasto». Pasa a ingreso en «Reembolsos», o en la subcategoría que
--     traiga `p_fields`.
--   · `web_approve_refund_draft(…)`: lo mismo que `web_approve_linked_draft` (web9_01), con el ingreso ya unido a su gasto.
--   · `web_delete_with_refunds(p_ids, p_refunds, p_row_hlc)`: elimina los elegidos y, con `p_refunds`, también sus devoluciones.
--   · `web_refund_contents(p_ids)`: qué devoluciones se quedarían sin su gasto, y cuáles siguen a uno que no está elegido. Solo lee.
--
-- QUÉ CAMBIA DE web6_01. Dos funciones, y la marcha atrás las deja como estaban:
--   · `web_personal_apply`, el núcleo por el que escribe la web: tras escribir un registro con unión, `web_refund_after` deja la unión bien
--     (misma transacción). Gasto eliminado o pasado a ingreso: sus devoluciones van a «Reembolsos». Gasto con otra categoría: lo siguen.
--     Devolución pasada a gasto: sale de la unión. Así vale también al eliminar una cuenta, un pago o varios registros. Un registro sin
--     unión se escribe igual que antes.
--   · `web_personal_check_tx`: nadie escribe `refund_bag_id` a mano (`yala_not_allowed`).
--   ⚠️ Volver a aplicar web6_01 quita las dos: después hay que volver a aplicar esta. Si alguna ya no es la de web6_01 ni la de aquí, no se toca.
--
-- QUÉ NO PUEDE SER gasto ni devolución (`yala_not_allowed`): una transferencia, un ajuste, lo de un grupo, el cobro de una venta «Me están
-- devolviendo» y el ingreso aprobado desde un pago de grupo (puede ser un préstamo).
--
-- ERRORES (P0001 con `yala_*`, como web6_01): `yala_not_authorized`, `yala_account_reverting`, `yala_bad_request`, `yala_not_found`,
-- `yala_not_allowed`, `yala_conflict`. Un registro de otra persona es `yala_not_found`.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de devoluciones_2_4, web6_01, web9_01 y web9_09: primero staging, después producción. Idempotente.
-- Sin ella, la web sigue: solo unir, quitar y elegir qué pasa con las devoluciones contestan `escritura_apagada`.
-- Marcha atrás: web9_35_devoluciones_de_gasto_rollback.sql.

do $$
declare
  v_sig text;
  v_src text;
begin
  foreach v_sig in array array['web_personal_write_guard()', 'web_personal_apply(text,uuid,text,jsonb,text)', 'web_personal_row(text,uuid)',
      'web_personal_existing(text,uuid)', 'web_personal_check_tx(jsonb,jsonb)', 'web_personal_touches(jsonb,text[])',
      'web_approve_linked_draft(uuid,uuid,jsonb,jsonb,jsonb,text)', 'web_record_class(public.tx_items)', 'web_delete_records(uuid[],text)'] loop
    if to_regprocedure('public.' || v_sig) is null then
      raise exception 'web9_35: falta % (web6_01, web9_01 o web9_09). No se toca.', v_sig;
    end if;
  end loop;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_35: falta el rol yala_web (web3_02). No se toca.';
  end if;
  if not exists (select 1 from pg_attribute a where a.attrelid = to_regclass('public.tx_items') and a.attname = 'refund_bag_id' and not a.attisdropped) then
    raise exception 'web9_35: falta tx_items.refund_bag_id (devoluciones_2_4). No se toca.';
  end if;
  if (select count(*) from pg_attribute a where a.attrelid = to_regclass('public.scheduled_payments') and not a.attisdropped
        and a.attname in ('sale_total', 'sale_counts_as')) <> 2 then
    raise exception 'web9_35: faltan las columnas de ventas (ventas_cuotas_2_4). No se toca.';
  end if;
  select p.prosrc into v_src from pg_proc p where p.oid = to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)');
  if md5(v_src) <> 'd1b12f96f6c6040ceaba5b288fae2dd9' and position('web_refund_after' in v_src) = 0 then
    raise exception 'web9_35: web_personal_apply no es la de web6_01. No se toca.';
  end if;
  select p.prosrc into v_src from pg_proc p where p.oid = to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)');
  if md5(v_src) <> '69ce04e79ef939210d6177a1a8527e1c' and position('refund_bag_id' in v_src) = 0 then
    raise exception 'web9_35: web_personal_check_tx no es la de web6_01. No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (sin EXECUTE para nadie) ══════════════════════════════════════════════════════════════════════════

-- «Reembolsos» de la persona: `{"id", "category", "name"}`, o `null` si la borró o la renombró. Se busca por su nombre en los idiomas de la app
-- (`webapp/test/devoluciones-e-web-sql/` comprueba que coincidan); entre varias, la sembrada por Yala.
create or replace function public.web_refund_home(p_uid uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object('id', s.sync_id, 'category', c.sync_id, 'name', s.name)
    from public.subcategories s
    join public.categories c on c.user_id = s.user_id and c.sync_id = s.category_ref and not c.deleted and coalesce(c.is_income, false)
   where s.user_id = p_uid and not s.deleted and not coalesce(s.is_system, false)
     and s.name = any (array['Reembolsos', 'Refunds', 'Rückerstattungen', 'Remboursements', 'Rimborsi', 'Terugbetalingen', 'Zwroty', '返金', '退款'])
   order by coalesce(s.is_default_seed, false) desc, s.sync_id
   limit 1
$$;

-- El gasto que manda en una unión (`BolsaDelGastoLogic.gastoQueManda`): el más antiguo; a igual fecha, el mayor. `null` si no llegó.
create or replace function public.web_refund_expense(p_uid uuid, p_bag text)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select t.sync_id from public.tx_items t
   where t.user_id = p_uid and t.refund_bag_id = p_bag and p_bag <> '' and not t.deleted and t.amount < 0 and t.balance_adjustment_type is null
   order by t.date asc nulls last, t.amount asc, upper(t.sync_id::text) collate "C" asc
   limit 1
$$;

-- Las devoluciones de un gasto. Vacío si `p_tx` no es el gasto de su unión.
create or replace function public.web_refund_rows(p_uid uuid, p_tx uuid)
returns uuid[]
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(array_agg(r.sync_id order by r.sync_id), '{}')
    from public.tx_items g
    join public.tx_items r on r.user_id = g.user_id and r.refund_bag_id = g.refund_bag_id
   where g.user_id = p_uid and g.sync_id = p_tx and g.sync_id = public.web_refund_expense(p_uid, g.refund_bag_id)
     and not r.deleted and r.amount > 0 and r.balance_adjustment_type is null
$$;

-- ¿Un registro corriente? (`DevolucionesService.esCorriente`).
create or replace function public.web_refund_ordinary(p_tx public.tx_items)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_tx.balance_adjustment_type is null and p_tx.transfer_pair_id is null and public.web_record_class(p_tx) = 'own'
     and not exists (select 1 from public.scheduled_payments s where s.user_id = p_tx.user_id and s.sync_id = p_tx.scheduled_payment_ref
                       and not s.deleted and s.sale_total is not null and s.sale_counts_as = 'repayment')
     and not exists (select 1 from public.inbox_drafts d where d.user_id = p_tx.user_id and d.approved_transaction_ref = p_tx.sync_id
                       and not d.deleted and d.split_settlement_id is not null)
$$;

-- La devolución con su candado puesto, si sigue viva y en esa unión; si no, `null`. La lista se leyó antes de esperar el candado: otra
-- pestaña pudo eliminarla (escribirla la reviviría) o pasarla a otro gasto.
create or replace function public.web_refund_still(p_id uuid, p_bag text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_row('tx_items', p_id);
begin
  return case when not coalesce((v_row ->> 'deleted')::boolean, false) and v_row ->> 'refund_bag_id' = p_bag then v_row end;
end;
$$;

-- Estas devoluciones dejan su gasto: ingreso en «Reembolsos». Sin ella quedan sin categoría, que en positivo también es ingreso.
create or replace function public.web_refund_release(p_uid uuid, p_bag text, p_ids uuid[], p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_home jsonb;
  v_id uuid;
begin
  if cardinality(p_ids) = 0 then
    return;
  end if;
  v_home := public.web_refund_home(p_uid);
  foreach v_id in array p_ids loop
    continue when public.web_refund_still(v_id, p_bag) is null;
    perform public.web_personal_apply('tx_items', v_id, 'upsert', jsonb_build_object(
      'refund_bag_id', jsonb_build_object('refund_bag_id', null),
      'subcategory_ref', jsonb_build_object('subcategory_ref', v_home -> 'id'),
      'category_ref', jsonb_build_object('category_ref', v_home -> 'category')), p_row_hlc);
  end loop;
end;
$$;

-- Después de escribir un registro que ya tenía unión. `p_before`: cómo estaba; `p_refunds`: sus devoluciones, si era el gasto.
create or replace function public.web_refund_after(p_before jsonb, p_refunds uuid[], p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := (p_before ->> 'user_id')::uuid;
  v_old numeric := (p_before ->> 'amount')::numeric;
  v_bag text := p_before ->> 'refund_bag_id';
  v_now public.tx_items;
  v_expense public.tx_items;
  v_row jsonb;
  v_id uuid;
begin
  select * into v_now from public.tx_items t where t.user_id = v_uid and t.sync_id = (p_before ->> 'sync_id')::uuid;
  if v_now.deleted then
    perform public.web_refund_release(v_uid, v_bag, p_refunds, p_row_hlc);
    return;
  end if;
  if (v_old < 0 and v_now.amount > 0) or (v_old > 0 and v_now.amount < 0) then
    perform public.web_refund_release(v_uid, v_bag, p_refunds, p_row_hlc);
    if v_now.refund_bag_id = v_bag then
      perform public.web_personal_apply('tx_items', v_now.sync_id, 'upsert', '{"refund_bag_id":{"refund_bag_id":null}}'::jsonb, p_row_hlc);
    end if;
    return;
  end if;
  if v_now.category_ref is distinct from (p_before ->> 'category_ref')::uuid
     or v_now.subcategory_ref is distinct from (p_before ->> 'subcategory_ref')::uuid then
    foreach v_id in array p_refunds loop
      v_row := public.web_refund_still(v_id, v_bag);
      continue when v_row is null or ((v_row ->> 'category_ref')::uuid is not distinct from v_now.category_ref
                                      and (v_row ->> 'subcategory_ref')::uuid is not distinct from v_now.subcategory_ref);
      perform public.web_personal_apply('tx_items', v_id, 'upsert', jsonb_build_object(
        'subcategory_ref', jsonb_build_object('subcategory_ref', v_now.subcategory_ref),
        'category_ref', jsonb_build_object('category_ref', v_now.category_ref)), p_row_hlc);
    end loop;
    -- Una devolución que sigue unida lleva la categoría de su gasto, aunque le escriban otra: al deshacer una edición de varios, el gasto
    -- pudo quedarse como está.
    if v_now.amount > 0 and v_now.refund_bag_id = v_bag then
      select * into v_expense from public.tx_items t where t.user_id = v_uid and t.sync_id = public.web_refund_expense(v_uid, v_bag);
      if found and (v_expense.category_ref is distinct from v_now.category_ref or v_expense.subcategory_ref is distinct from v_now.subcategory_ref) then
        perform public.web_personal_apply('tx_items', v_now.sync_id, 'upsert', jsonb_build_object(
          'subcategory_ref', jsonb_build_object('subcategory_ref', v_expense.subcategory_ref),
          'category_ref', jsonb_build_object('category_ref', v_expense.category_ref)), p_row_hlc);
      end if;
    end if;
  end if;
end;
$$;

-- Une `p_sync_id` a `p_expense_id` (`DevolucionesService.unir`), creándolo o editándolo con `p_fields`. La categoría es siempre la del gasto.
create or replace function public.web_refund_join(p_uid uuid, p_sync_id uuid, p_fields jsonb, p_expense_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_expense public.tx_items;
  v_tx public.tx_items;
  v_old jsonb;
  v_bag text;
  v_fields jsonb := coalesce(nullif(p_fields, 'null'::jsonb), '{}'::jsonb);
  v_noop boolean := true;
begin
  if p_sync_id is null or p_expense_id is null or p_sync_id = p_expense_id or jsonb_typeof(v_fields) <> 'object' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Con el candado del gasto: dos devoluciones a la vez no estrenan dos uniones.
  perform public.web_personal_row('tx_items', p_expense_id);
  v_old := public.web_personal_existing('tx_items', p_sync_id);
  select * into v_expense from public.tx_items t where t.user_id = p_uid and t.sync_id = p_expense_id and not t.deleted;
  if not found then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_expense.amount is null or v_expense.amount >= 0 or not public.web_refund_ordinary(v_expense) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  v_fields := v_fields - 'category_ref' - 'subcategory_ref';
  if v_old is null or v_fields <> '{}'::jsonb then
    perform public.web_personal_check_tx(v_fields, v_old);
  end if;

  -- Un segundo gasto en la misma unión no manda: una devolución nueva iría al otro. Estrena la suya.
  v_bag := v_expense.refund_bag_id;
  if coalesce(v_bag, '') = '' or public.web_refund_expense(p_uid, v_bag) is distinct from p_expense_id then
    v_bag := upper(gen_random_uuid()::text);
    perform public.web_personal_apply('tx_items', p_expense_id, 'upsert', jsonb_build_object('refund_bag_id', jsonb_build_object('refund_bag_id', v_bag)), p_row_hlc);
    v_noop := false;
  end if;

  if v_old is null or v_old ->> 'refund_bag_id' is distinct from v_bag then
    v_fields := v_fields || jsonb_build_object('refund_bag_id', jsonb_build_object('refund_bag_id', v_bag));
  end if;
  if v_old is null or (v_old ->> 'category_ref')::uuid is distinct from v_expense.category_ref then
    v_fields := v_fields || jsonb_build_object('category_ref', jsonb_build_object('category_ref', v_expense.category_ref));
  end if;
  if v_old is null or (v_old ->> 'subcategory_ref')::uuid is distinct from v_expense.subcategory_ref then
    v_fields := v_fields || jsonb_build_object('subcategory_ref', jsonb_build_object('subcategory_ref', v_expense.subcategory_ref));
  end if;
  if v_fields <> '{}'::jsonb then
    perform public.web_personal_apply('tx_items', p_sync_id, 'upsert', v_fields, p_row_hlc);
    v_noop := false;
  end if;

  select * into v_tx from public.tx_items t where t.user_id = p_uid and t.sync_id = p_sync_id;
  -- Era un segundo gasto de esta misma unión: al pasar a ingreso salió de ella (`web_refund_after`).
  if v_tx.refund_bag_id is null then
    perform public.web_personal_apply('tx_items', p_sync_id, 'upsert', jsonb_build_object('refund_bag_id', jsonb_build_object('refund_bag_id', v_bag)), p_row_hlc);
  end if;
  -- Como quedó: dinero que entró, y corriente.
  if v_tx.amount is null or v_tx.amount <= 0 or not public.web_refund_ordinary(v_tx) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', v_noop, 'created', v_old is null, 'expense_id', p_expense_id);
end;
$$;

-- ═══ 2 · Lo que cambia de web6_01 ═══════════════════════════════════════════════════════════════════════════════════

-- La de web6_01, con el paso de la unión antes y después de escribir.
create or replace function public.web_personal_apply(p_entity text, p_sync_id uuid, p_op text, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_row(p_entity, p_sync_id);
  v_hlc text := public.web_personal_hlc_lift(p_row_hlc, public.web_personal_hlc_floor(v_row));
  v_units text[];
  v_fh jsonb := '{}'::jsonb;
  v_unit text;
  v_r jsonb;
  -- web9_35: si es el gasto de una unión, sus devoluciones, leídas antes de escribir.
  v_joined boolean := p_entity = 'tx_items' and coalesce(v_row ->> 'refund_bag_id', '') <> '' and not coalesce((v_row ->> 'deleted')::boolean, false);
  v_refunds uuid[];
begin
  if v_joined then
    v_refunds := public.web_refund_rows((v_row ->> 'user_id')::uuid, p_sync_id);
  end if;
  if p_op = 'upsert' then
    v_units := public.web_personal_check_fields(p_entity, p_fields);
    foreach v_unit in array v_units loop
      v_fh := v_fh || jsonb_build_object(v_unit, v_hlc);
    end loop;
    v_r := public.apply_delta(p_entity, p_sync_id, 'upsert', p_fields, v_fh, v_hlc, 1);
  elsif p_op = 'tombstone' then
    v_r := public.apply_delta(p_entity, p_sync_id, 'tombstone', '{}'::jsonb, '{}'::jsonb, v_hlc, 1);
  else
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if coalesce((v_r ->> 'noop')::boolean, false) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  if v_joined then
    perform public.web_refund_after(v_row, v_refunds, p_row_hlc);
  end if;
  return jsonb_build_object('op', p_op, 'sync_id', p_sync_id, 'hlc', v_hlc, 'noop', false);
end;
$$;

-- La de web6_01, con `refund_bag_id` entre lo que no se escribe por aquí.
create or replace function public.web_personal_check_tx(p_fields jsonb, p_existing jsonb)
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_account jsonb := public.web_personal_field(p_fields, 'account_ref');
begin
  if public.web_personal_touches(p_fields, array['split_expense_id', 'split_group_zone_id', 'split_settlement_id',
       'split_lines_raw', 'subcategory_from_group_id', 'transfer_pair_id', 'balance_adjustment_type', 'refund_bag_id']) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if p_existing is not null then
    if p_existing ->> 'split_expense_id' is not null or p_existing ->> 'split_settlement_id' is not null
       or p_existing ->> 'split_group_zone_id' is not null then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    if p_existing ->> 'transfer_pair_id' is not null
       and public.web_personal_touches(p_fields, array['amount', 'account_ref', 'currency_code']) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
  elsif not public.web_personal_has_value(p_fields, 'amount')
        or not public.web_personal_has_value(p_fields, 'currency_code')
        or jsonb_typeof(public.web_personal_field(p_fields, 'date')) is distinct from 'string'
        or not public.web_personal_has_value(p_fields, 'account_ref') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if v_account is not null then
    if jsonb_typeof(v_account) = 'null' or not public.web_personal_ref_ok('accounts', v_account)
       or exists (select 1 from public.accounts a where a.user_id = (select auth.uid())
                    and a.sync_id = (v_account #>> '{}')::uuid and coalesce(a.is_archived, false)) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end if;
  if not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'preferred_currency_code'))
     or not public.web_personal_ref_ok('categories', public.web_personal_field(p_fields, 'category_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_ref_ok('scheduled_payments', public.web_personal_field(p_fields, 'scheduled_payment_ref'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
end;
$$;

-- ═══ 3 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

-- `p_fields` como en `web_upsert_tx_item`, o `null` para unir un ingreso que ya está guardado.
create or replace function public.web_link_refund(p_sync_id uuid, p_fields jsonb, p_expense_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
begin
  return public.web_refund_join(v_uid, p_sync_id, p_fields, p_expense_id, p_row_hlc);
end;
$$;

-- El gasto conserva su unión aunque se quede sin devoluciones: otro teléfono sin conexión pudo sumarle una.
create or replace function public.web_unlink_refund(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_old jsonb := public.web_personal_existing('tx_items', p_sync_id);
  v_fields jsonb := coalesce(nullif(p_fields, 'null'::jsonb), '{}'::jsonb);
  v_home jsonb;
begin
  if v_old is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if jsonb_typeof(v_fields) <> 'object' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if v_fields <> '{}'::jsonb then
    perform public.web_personal_check_tx(v_fields, v_old);
  end if;
  if coalesce(v_old ->> 'refund_bag_id', '') <> '' then
    if coalesce((v_old ->> 'amount')::numeric, 0) <= 0 then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    if not public.web_personal_touches(v_fields, array['subcategory_ref']) then
      v_home := public.web_refund_home(v_uid);
      v_fields := v_fields || jsonb_build_object('subcategory_ref', jsonb_build_object('subcategory_ref', v_home -> 'id'),
                                                 'category_ref', jsonb_build_object('category_ref', v_home -> 'category'));
    end if;
    v_fields := v_fields || '{"refund_bag_id":{"refund_bag_id":null}}'::jsonb;
  end if;
  if v_fields = '{}'::jsonb then
    return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', true);
  end if;
  return public.web_personal_apply('tx_items', p_sync_id, 'upsert', v_fields, p_row_hlc);
end;
$$;

-- Vale para un pendiente suelto, uno unido y uno de un pago planificado. `p_cols` y `p_payment`, como en `web_approve_linked_draft`.
create or replace function public.web_approve_refund_draft(
  p_draft_id uuid, p_tx_id uuid, p_tx_fields jsonb, p_expense_id uuid, p_cols jsonb, p_payment jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_r jsonb := public.web_approve_linked_draft(p_draft_id, p_tx_id, p_tx_fields, p_cols, p_payment, p_row_hlc);
begin
  perform public.web_refund_join(v_uid, p_tx_id, null, p_expense_id, p_row_hlc);
  return v_r || jsonb_build_object('expense_id', p_expense_id);
end;
$$;

-- Con `p_refunds` en falso, las devoluciones que se quedan sin su gasto pasan a «Reembolsos» (`web_refund_after`).
create or replace function public.web_delete_with_refunds(p_ids uuid[], p_refunds boolean, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_refund record;
  v_n integer := 0;
  v_r jsonb;
begin
  if p_ids is null or cardinality(p_ids) not between 1 and 1000 or p_refunds is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if p_refunds then
    -- Solo las de los gastos que de verdad se van: uno de grupo se queda, y las suyas con él.
    for v_refund in
      select r.id, t.refund_bag_id as bag
        from public.tx_items t cross join lateral unnest(public.web_refund_rows(v_uid, t.sync_id)) r(id)
       where t.user_id = v_uid and t.sync_id = any (p_ids) and not t.deleted and t.amount < 0 and t.refund_bag_id is not null
         and public.web_record_class(t) = 'own' and not (r.id = any (p_ids))
       order by r.id loop
      continue when public.web_refund_still(v_refund.id, v_refund.bag) is null;
      perform public.web_personal_apply('tx_items', v_refund.id, 'tombstone', null, p_row_hlc);
      v_n := v_n + 1;
    end loop;
  end if;
  v_r := public.web_delete_records(p_ids, p_row_hlc);
  return v_r || jsonb_build_object('refunds', v_n, 'deleted', (v_r ->> 'deleted')::integer + v_n);
end;
$$;

-- `loose`: cuántas devoluciones se quedarían sin su gasto al eliminar `p_ids`. `follows`: las elegidas cuyo gasto está y no se eligió; su
-- categoría es la de él. `home`: el nombre de «Reembolsos», o `null`.
create or replace function public.web_refund_contents(p_ids uuid[])
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_loose integer;
  v_follows jsonb;
begin
  if p_ids is null or cardinality(p_ids) not between 1 and 1000 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  with bags as materialized (
    select b.bag, public.web_refund_expense(v_uid, b.bag) as expense from (
      select distinct t.refund_bag_id as bag from public.tx_items t
       where t.user_id = v_uid and t.sync_id = any (p_ids) and not t.deleted and t.refund_bag_id <> '') b
  ), refunds as (
    select r.sync_id, b.expense, r.sync_id = any (p_ids) as asked, b.expense = any (p_ids) as expense_asked
      from bags b join public.tx_items r on r.user_id = v_uid and r.refund_bag_id = b.bag
     where b.expense is not null and not r.deleted and r.amount > 0 and r.balance_adjustment_type is null
  )
  select count(*) filter (where x.expense_asked and not x.asked and public.web_record_class(g) = 'own'),
         coalesce(jsonb_agg(x.sync_id order by x.sync_id) filter (where x.asked and not x.expense_asked), '[]'::jsonb)
    into v_loose, v_follows
    from refunds x join public.tx_items g on g.user_id = v_uid and g.sync_id = x.expense;
  return jsonb_build_object('loose', v_loose, 'follows', v_follows, 'home', public.web_refund_home(v_uid) -> 'name');
end;
$$;

-- ═══ 4 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

do $grants$
declare
  v_sig text;
begin
  foreach v_sig in array array['web_refund_home(uuid)', 'web_refund_expense(uuid,text)', 'web_refund_rows(uuid,uuid)',
      'web_refund_ordinary(public.tx_items)', 'web_refund_still(uuid,text)', 'web_refund_release(uuid,text,uuid[],text)', 'web_refund_after(jsonb,uuid[],text)',
      'web_refund_join(uuid,uuid,jsonb,uuid,text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader, yala_web';
  end loop;
  foreach v_sig in array array['web_link_refund(uuid,jsonb,uuid,text)', 'web_unlink_refund(uuid,jsonb,text)',
      'web_approve_refund_draft(uuid,uuid,jsonb,uuid,jsonb,jsonb,text)', 'web_delete_with_refunds(uuid[],boolean,text)',
      'web_refund_contents(uuid[])'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
  end loop;
end $grants$;

-- ═══ 5 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_sig text;
  v_role text;
  v_ok boolean;
begin
  foreach v_sig in array array['web_link_refund(uuid,jsonb,uuid,text)', 'web_unlink_refund(uuid,jsonb,text)',
      'web_approve_refund_draft(uuid,uuid,jsonb,uuid,jsonb,jsonb,text)', 'web_delete_with_refunds(uuid[],boolean,text)',
      'web_refund_contents(uuid[])', 'web_refund_home(uuid)', 'web_refund_expense(uuid,text)', 'web_refund_rows(uuid,uuid)',
      'web_refund_ordinary(public.tx_items)', 'web_refund_still(uuid,text)', 'web_refund_release(uuid,text,uuid[],text)', 'web_refund_after(jsonb,uuid[],text)',
      'web_refund_join(uuid,uuid,jsonb,uuid,text)', 'web_personal_apply(text,uuid,text,jsonb,text)', 'web_personal_check_tx(jsonb,jsonb)'] loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure('public.' || v_sig);
    if not coalesce(v_ok, false) then
      raise exception 'web9_35 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if has_function_privilege('yala_web', 'public.' || v_sig, 'EXECUTE') is distinct from
       (v_sig ~ '^web_(link_refund|unlink_refund|approve_refund_draft|delete_with_refunds|refund_contents)\(') then
      raise exception 'web9_35 verify: el permiso de yala_web en % no es el esperado', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, 'public.' || v_sig, 'EXECUTE') then
        raise exception 'web9_35 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  if has_table_privilege('yala_web', 'public.tx_items', 'INSERT, UPDATE, DELETE') then
    raise exception 'web9_35 verify: yala_web escribe directo en tx_items';
  end if;
  raise notice 'web9_35 OK · devoluciones de un gasto: cinco funciones, solo para yala_web';
end $verify$;
