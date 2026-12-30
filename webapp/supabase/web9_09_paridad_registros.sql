-- web9_09_paridad_registros (2026-12-29, YAL-849 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web, como en el iPhone: elige varios registros y los borra o los cambia de una vez, con
-- «Deshacer»; edita el monto y las cuentas de una transferencia; y clasifica un gasto de grupo.
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`:
--   · `web_records_contents(p_ids)`: los registros elegidos (hasta 1.000) y la otra pata de cada transferencia, con lo que
--     hace falta para decidir y para devolverlos después. Cada fila lleva su `seq` (`server_seq`). Solo lee.
--   · `web_edit_records(p_edits, p_undo, p_row_hlc)`: aplica `[{id, seq, fields}]` en UNA transacción, todo o nada. Si una
--     fila cambió desde que se leyó (`seq`), `yala_conflict`. Con `p_undo` («Deshacer») no falla: se salta lo que cambió
--     después, con su pareja, como `RecordBulkEditUndo` de la app, y deja volver a una cuenta archivada.
--   · `web_delete_records(p_ids, p_row_hlc)`: borra hasta 1.000 con las parejas de las transferencias. Lo de un grupo y lo
--     que ya no está se salta y se cuenta: el borrado se confirmó unos segundos antes.
--
-- LO QUE NO SE PUEDE, aunque se pida (`yala_not_allowed`), las reglas de `BridgedEditPolicy` y `RecordBulkActionLogic`:
--   · De un gasto de grupo, nada que no sea la categoría, las etiquetas y, si lo pagaste tú, la cuenta en la misma moneda.
--     De un pago de grupo, un préstamo o una línea que escribe el puente, nada. Con tu parte partida en líneas, la
--     categoría tampoco.
--   · De una transferencia, la categoría. Su importe, sus cuentas y sus monedas sí, si la pareja queda bien al terminar:
--     dos patas, una en negativo y otra en positivo, en cuentas distintas y, en la misma moneda, por el mismo importe.
--   · Las columnas que no están en `web_record_columns()` (las del puente, la pareja, las cuotas…).
--
-- Escriben por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone, que lo baja en
-- su siguiente `/sync/pull`. No redefine nada de otra parte: `web_personal_check_tx` sigue igual para lo demás.
--
-- `yala_web` recibe EXECUTE de esas tres y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. Ningún
-- permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01): `yala_not_authorized`, `yala_account_reverting`,
-- `yala_bad_request`, `yala_not_found`, `yala_not_allowed`, `yala_conflict`.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01: primero staging, después producción, antes de desplegar la web. Idempotente.
-- Sin ella la web sigue en pie: editar y borrar de uno en uno va como hoy; editar o borrar varios, el monto y las cuentas de
-- una transferencia y clasificar un gasto de grupo dicen que todavía no se puede. Marcha atrás:
-- web9_09_paridad_registros_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_ref_ok(text,jsonb)') is null
     or to_regprocedure('public.web_personal_refs_ok(text,jsonb)') is null
     or to_regprocedure('public.web_personal_currency_ok(jsonb)') is null
     or to_regprocedure('public.web_personal_field(jsonb,text)') is null then
    raise exception 'web9_09: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if (select count(*) from information_schema.columns
       where table_schema = 'public' and table_name = 'tx_items' and column_name in ('split_lines_raw', 'need_override', 'installment_count')) <> 3 then
    raise exception 'web9_09: faltan columnas de tx_items (g28_01, cuotas_2_4). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_09: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (sin EXECUTE para nadie) ══════════════════════════════════════════════════════════════════════════

-- Lo que la web puede cambiar de un registro que ya existe.
create or replace function public.web_record_columns()
returns text[]
language sql
immutable
set search_path = public
as $$
  select array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'exchange_rate', 'preferred_currency_code',
               'is_exchange_rate_provisional', 'currency_code', 'note', 'category_ref', 'subcategory_ref', 'account_ref',
               'tag_refs', 'need_override', 'split_divisor', 'split_my_value', 'split_total_amount', 'split_type']::text[]
$$;

-- La clave de una pareja de transferencia: sin espacios y en mayúsculas, como `AccountRemovalService.pairKey`.
create or replace function public.web_record_pair_key(p_raw text)
returns text
language sql
immutable
set search_path = public
as $$
  select nullif(upper(btrim(p_raw)), '')
$$;

-- Qué guarda `split_lines_raw`: `leg`, una pata que escribe el puente (lleva `of` y no `l`: una línea de tu parte o una pata
-- de una venta); `recipe`, tu parte partida en líneas (`l` con algo dentro); `null`, nada que mande. Un texto que no se
-- entiende no manda, como en la app.
create or replace function public.web_record_lines_kind(p_raw text)
returns text
language plpgsql
immutable
set search_path = public
as $$
declare
  v jsonb;
begin
  if coalesce(p_raw, '') = '' then
    return null;
  end if;
  v := p_raw::jsonb;
  if jsonb_typeof(v) <> 'object' then
    return null;
  end if;
  if jsonb_typeof(v -> 'l') = 'array' then
    return case when jsonb_array_length(v -> 'l') > 0 then 'recipe' end;
  end if;
  return case when jsonb_typeof(v -> 'of') = 'string' then 'leg' end;
exception when others then
  return null;
end;
$$;

-- Qué deja hacer un registro (`BridgedEditPolicy.classify`): `own`, tuyo; `paid`, un gasto de grupo que pagaste desde una
-- cuenta tuya; `share`, tu parte de uno que pagó otro; `locked`, lo que manda el grupo entero.
create or replace function public.web_record_class(p_tx public.tx_items)
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_system boolean;
begin
  if public.web_record_lines_kind(p_tx.split_lines_raw) = 'leg' or p_tx.split_settlement_id is not null then
    return 'locked';
  end if;
  if p_tx.split_expense_id is null then
    -- Una zona sin gasto no es de nadie que se sepa: web6_01 tampoco la toca.
    return case when p_tx.split_group_zone_id is null then 'own' else 'locked' end;
  end if;
  if p_tx.balance_adjustment_type is not null then
    return 'locked';
  end if;
  select coalesce(a.is_system_account, false) into v_system
    from public.accounts a where a.user_id = p_tx.user_id and a.sync_id = p_tx.account_ref and not a.deleted;
  if not found then
    return 'locked';
  end if;
  if not v_system then
    return 'paid';
  end if;
  return case when exists (select 1 from public.subcategories s where s.user_id = p_tx.user_id and s.sync_id = p_tx.subcategory_ref
                             and coalesce(s.is_system, false)) then 'locked' else 'share' end;
end;
$$;

-- Los ids pedidos y las otras patas de sus transferencias, bloqueados y en orden (dos pestañas no se traban).
create or replace function public.web_records_lock(p_uid uuid, p_ids uuid[])
returns uuid[]
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_ids uuid[];
begin
  select array_agg(x.sync_id order by x.sync_id) into v_ids from (
    select t.sync_id from public.tx_items t
     where t.user_id = p_uid and not t.deleted
       and (t.sync_id = any (p_ids)
            or (t.balance_adjustment_type = 'transfer' and public.web_record_pair_key(t.transfer_pair_id) in (
                  select public.web_record_pair_key(m.transfer_pair_id) from public.tx_items m
                   where m.user_id = p_uid and m.sync_id = any (p_ids) and not m.deleted
                     and m.balance_adjustment_type = 'transfer' and m.transfer_pair_id is not null)))
  ) x;
  perform 1 from public.tx_items t where t.user_id = p_uid and t.sync_id = any (coalesce(v_ids, '{}')) order by t.sync_id for update;
  return coalesce(v_ids, '{}');
end;
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

create or replace function public.web_records_contents(p_ids uuid[])
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_rows jsonb;
begin
  if p_ids is null or cardinality(p_ids) not between 1 and 1000 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  with mine as (
    select t.sync_id, case when t.balance_adjustment_type = 'transfer' then public.web_record_pair_key(t.transfer_pair_id) end as pair
      from public.tx_items t where t.user_id = v_uid and t.sync_id = any (p_ids) and not t.deleted
  ), todas as (
    select t.*, (m.sync_id is not null) as asked from public.tx_items t left join mine m on m.sync_id = t.sync_id
     where t.user_id = v_uid and not t.deleted
       and (m.sync_id is not null
            or (t.balance_adjustment_type = 'transfer' and t.transfer_pair_id is not null
                and public.web_record_pair_key(t.transfer_pair_id) in (select pair from mine where pair is not null)))
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', x.sync_id, 'seq', x.server_seq, 'asked', x.asked,
           'date', x.date, 'local_day', x.local_day, 'amount', x.amount,
           'amount_in_preferred_currency', x.amount_in_preferred_currency, 'exchange_rate', x.exchange_rate,
           'preferred_currency_code', x.preferred_currency_code, 'is_exchange_rate_provisional', x.is_exchange_rate_provisional,
           'currency_code', x.currency_code, 'note', x.note, 'category_ref', x.category_ref, 'subcategory_ref', x.subcategory_ref,
           'account_ref', x.account_ref, 'tag_refs', x.tag_refs, 'need_override', x.need_override,
           'split_divisor', x.split_divisor, 'split_my_value', x.split_my_value, 'split_total_amount', x.split_total_amount,
           'split_type', x.split_type,
           'type', x.balance_adjustment_type, 'pair', public.web_record_pair_key(x.transfer_pair_id),
           'class', public.web_record_class(r), 'recipe', coalesce(public.web_record_lines_kind(x.split_lines_raw) = 'recipe', false))
         order by x.date desc nulls last, x.sync_id), '[]'::jsonb)
    into v_rows
    from todas x join public.tx_items r on r.user_id = x.user_id and r.sync_id = x.sync_id;
  return jsonb_build_object('rows', v_rows);
end;
$$;

create or replace function public.web_edit_records(p_edits jsonb, p_undo boolean, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  c_group constant text[] := array['category_ref', 'subcategory_ref', 'tag_refs'];
  v_uid uuid := public.web_personal_write_guard();
  v_undo boolean := coalesce(p_undo, false);
  v_ids uuid[];
  v_locked uuid[];
  v_skip uuid[] := '{}';
  v_done uuid[] := '{}';
  v_pairs text[] := '{}';
  v_tx public.tx_items;
  v_acc public.accounts;
  v_cols text[];
  v_class text;
  v_fields jsonb;
  v_val jsonb;
  v_pair text;
  v_ok boolean;
  e jsonb;
begin
  if jsonb_typeof(p_edits) is distinct from 'array' or jsonb_array_length(p_edits) not between 1 and 2000 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  for e in select value from jsonb_array_elements(p_edits) loop
    if jsonb_typeof(e) is distinct from 'object' or jsonb_typeof(e -> 'fields') is distinct from 'object'
       or jsonb_typeof(e -> 'seq') is distinct from 'number'
       or coalesce(e ->> 'id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;
  select array_agg((x.value ->> 'id')::uuid) into v_ids from jsonb_array_elements(p_edits) x;
  if (select count(distinct i) from unnest(v_ids) i) <> cardinality(v_ids) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_locked := public.web_records_lock(v_uid, v_ids);

  -- ¿Sigue cada una como se leyó?
  for e in select value from jsonb_array_elements(p_edits) loop
    select * into v_tx from public.tx_items t where t.user_id = v_uid and t.sync_id = (e ->> 'id')::uuid and not t.deleted;
    if found and v_tx.server_seq = (e ->> 'seq')::numeric then
      continue;
    end if;
    if not v_undo then
      raise exception '%', case when v_tx.sync_id is null then 'yala_not_found' else 'yala_conflict' end using errcode = 'P0001';
    end if;
    v_skip := v_skip || (e ->> 'id')::uuid;
    -- La otra pata tampoco vuelve: media transferencia deshecha descuadra las dos cuentas.
    if v_tx.balance_adjustment_type = 'transfer' then
      v_skip := v_skip || array(select t.sync_id from public.tx_items t where t.user_id = v_uid and t.sync_id = any (v_locked)
                                   and public.web_record_pair_key(t.transfer_pair_id) = public.web_record_pair_key(v_tx.transfer_pair_id));
    end if;
  end loop;

  for e in select value from jsonb_array_elements(p_edits) loop
    if (e ->> 'id')::uuid = any (v_skip) then
      continue;
    end if;
    select * into v_tx from public.tx_items t where t.user_id = v_uid and t.sync_id = (e ->> 'id')::uuid;
    v_fields := e -> 'fields';
    select coalesce(array_agg(k), '{}') into v_cols from jsonb_each(v_fields) f, jsonb_object_keys(f.value) k where jsonb_typeof(f.value) = 'object';
    if cardinality(v_cols) = 0 then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    if not (v_cols <@ public.web_record_columns()) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;

    v_class := public.web_record_class(v_tx);
    if v_class = 'locked'
       or (v_class = 'paid' and not (v_cols <@ (c_group || 'account_ref'::text)))
       or (v_class = 'share' and not (v_cols <@ c_group))
       or (v_cols && array['category_ref', 'subcategory_ref']
           and (v_tx.balance_adjustment_type = 'transfer' or public.web_record_lines_kind(v_tx.split_lines_raw) = 'recipe')) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;

    if 'account_ref' = any (v_cols) then
      v_val := public.web_personal_field(v_fields, 'account_ref');
      if jsonb_typeof(v_val) is distinct from 'string' or not public.web_personal_ref_ok('accounts', v_val) then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      select * into v_acc from public.accounts a where a.user_id = v_uid and a.sync_id = (v_val #>> '{}')::uuid;
      if v_acc.sync_id is distinct from v_tx.account_ref then
        if coalesce(v_acc.is_system_account, false) or (coalesce(v_acc.is_archived, false) and not v_undo) then
          raise exception 'yala_bad_request' using errcode = 'P0001';
        end if;
        -- El puente exige la moneda del gasto: en otra, el iPhone borraría el registro y lo devolvería como borrador.
        if v_class = 'paid' and upper(coalesce(v_acc.currency_code, '')) <> upper(coalesce(v_tx.currency_code, '')) then
          raise exception 'yala_not_allowed' using errcode = 'P0001';
        end if;
      end if;
    end if;
    -- Una fecha, un importe o una moneda no se vacían, y la moneda no cambia sin su importe.
    if ('date' = any (v_cols) and jsonb_typeof(public.web_personal_field(v_fields, 'date')) is distinct from 'string')
       or ('amount' = any (v_cols) and coalesce(jsonb_typeof(public.web_personal_field(v_fields, 'amount')), 'null') = 'null')
       or ('currency_code' = any (v_cols) and (not ('amount' = any (v_cols))
             or jsonb_typeof(public.web_personal_field(v_fields, 'currency_code')) is distinct from 'string'))
       or not public.web_personal_currency_ok(public.web_personal_field(v_fields, 'currency_code'))
       or not public.web_personal_currency_ok(public.web_personal_field(v_fields, 'preferred_currency_code'))
       or not public.web_personal_ref_ok('categories', public.web_personal_field(v_fields, 'category_ref'))
       or not public.web_personal_ref_ok('subcategories', public.web_personal_field(v_fields, 'subcategory_ref'))
       or not public.web_personal_refs_ok('tags', public.web_personal_field(v_fields, 'tag_refs'))
       or coalesce(public.web_personal_field(v_fields, 'need_override') #>> '{}', 'esencial')
            not in ('esencial', 'prioritaria', 'opcional', 'sin_clasificacion') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;

    perform public.web_personal_apply('tx_items', v_tx.sync_id, 'upsert', v_fields, p_row_hlc);
    v_done := v_done || v_tx.sync_id;
    if v_tx.balance_adjustment_type = 'transfer' and v_cols && array['amount', 'account_ref', 'currency_code', 'date'] then
      v_pairs := v_pairs || coalesce(public.web_record_pair_key(v_tx.transfer_pair_id), '');
    end if;
  end loop;

  -- Cada transferencia que cambió de dinero, de cuenta o de día queda entera y cuadrada.
  for v_pair in select distinct p from unnest(v_pairs) p loop
    select count(*) = 2 and count(*) filter (where t.amount < 0) = 1 and count(*) filter (where t.amount > 0) = 1
           and count(distinct t.account_ref) = 2 and count(distinct t.date) = 1
           and (count(distinct upper(t.currency_code)) = 2 or sum(t.amount) = 0)
      into v_ok
      from public.tx_items t
     where t.user_id = v_uid and t.sync_id = any (v_locked) and not t.deleted and t.balance_adjustment_type = 'transfer'
       and public.web_record_pair_key(t.transfer_pair_id) = v_pair;
    if not coalesce(v_ok, false) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;

  return jsonb_build_object('op', 'upsert', 'noop', false, 'changed', cardinality(v_done),
    'skipped', cardinality(v_ids) - cardinality(v_done),
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', t.sync_id, 'seq', t.server_seq)), '[]'::jsonb)
               from public.tx_items t where t.user_id = v_uid and t.sync_id = any (v_done)));
end;
$$;

create or replace function public.web_delete_records(p_ids uuid[], p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_tx public.tx_items;
  v_n integer := 0;
  v_group integer := 0;
begin
  if p_ids is null or cardinality(p_ids) not between 1 and 1000 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  for v_tx in select t.* from public.tx_items t where t.user_id = v_uid and t.sync_id = any (public.web_records_lock(v_uid, p_ids)) order by t.sync_id loop
    if v_tx.deleted then
      continue;
    end if;
    if public.web_record_class(v_tx) <> 'own' then
      v_group := v_group + 1;
      continue;
    end if;
    perform public.web_personal_apply('tx_items', v_tx.sync_id, 'tombstone', null, p_row_hlc);
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('op', 'tombstone', 'noop', v_n = 0, 'deleted', v_n, 'group', v_group);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_record_columns() from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_record_pair_key(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_record_lines_kind(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_record_class(public.tx_items) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_records_lock(uuid, uuid[]) from public, anon, authenticated, yala_mcp_reader, yala_web;

revoke execute on function public.web_records_contents(uuid[]) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_edit_records(jsonb, boolean, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_records(uuid[], text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_records_contents(uuid[]) to yala_web;
grant execute on function public.web_edit_records(jsonb, boolean, text) to yala_web;
grant execute on function public.web_delete_records(uuid[], text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_records_contents(uuid[])', 'public.web_edit_records(jsonb,boolean,text)', 'public.web_delete_records(uuid[],text)'];
  c_helpers constant text[] := array[
    'public.web_record_columns()', 'public.web_record_pair_key(text)', 'public.web_record_lines_kind(text)',
    'public.web_record_class(public.tx_items)', 'public.web_records_lock(uuid,uuid[])'];
  v_sig text;
  v_role text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_09 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef or v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web9_09 verify: % no es SECURITY DEFINER con search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_09 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_09 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_helpers loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if to_regprocedure(v_sig) is null or has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_09 verify: % falta o la puede ejecutar %', v_sig, v_role;
      end if;
    end loop;
  end loop;
  foreach v_role in array array['yala_web', 'yala_mcp_reader'] loop
    if has_table_privilege(v_role, 'public.tx_items', 'INSERT') or has_table_privilege(v_role, 'public.tx_items', 'UPDATE')
       or has_table_privilege(v_role, 'public.tx_items', 'DELETE') then
      raise exception 'web9_09 verify: % tiene permisos que no debe en tx_items', v_role;
    end if;
  end loop;
  raise notice 'web9_09 OK · leer, editar y borrar varios registros: tres funciones, solo para yala_web';
end $verify$;
