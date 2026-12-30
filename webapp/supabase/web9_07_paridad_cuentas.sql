-- web9_07_paridad_cuentas (2026-12-29, YAL-847 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web, como en el iPhone: escribe el saldo que ve en su banco y Yala lo corrige; elimina una
-- cuenta moviendo lo que tiene dentro a otra o borrándolo; y cambia la moneda de una cuenta convirtiendo su historial.
--
-- QUÉ HACE. Cuatro funciones SECURITY DEFINER, solo para `yala_web`:
--   · `web_account_contents(p_account_id)`: lo que cuelga de una cuenta (registros, pagos planificados, favoritos,
--     pendientes de la Bandeja, presupuestos) y su `huella`. Solo lee.
--   · `web_correct_balance(p_account_id, p_mode, p_tx_id, p_huella, p_fields, p_parts, p_row_hlc)`: corrige el saldo.
--     `adjustment` añade un registro de ajuste (`InitialBalanceService.createAdjustment`); `initial_balance` reemplaza la
--     fila del saldo inicial por otra (`setInitialBalance`) y mueve con ella sus partes en cuotas.
--   · `web_remove_account(p_account_id, p_to, p_huella, p_conv, p_row_hlc)`: elimina la cuenta. Con `p_to`, mueve todo a esa
--     cuenta (`AccountRemovalService.move`); sin él, borra los registros (`deleteRecords`) y deja lo demás sin cuenta.
--   · `web_change_account_currency(p_account_id, p_currency, p_huella, p_conv, p_row_hlc)`: cambia la moneda y convierte
--     (`AccountFormViewModel.confirmCurrencyConversion`).
--
-- LA HUELLA. Resume qué filas cuelgan de la cuenta y su `server_seq`. Quien escribe manda la que leyó; si algo cambió
-- desde entonces (el iPhone subió un registro), `yala_conflict` y no se toca nada: solo se borra o se convierte lo que la
-- persona vio. Cada operación es una sola transacción: o entra entera, o no entra.
--
-- LAS CONVERSIONES las calcula el Worker con las tasas de la persona y viajan en `p_conv`, un objeto por tabla:
--   { "tx_items": { id: {amount, amount_in_preferred_currency, exchange_rate, preferred_currency_code,
--     is_exchange_rate_provisional, split_total_amount?, split_my_value?} }, "inbox_drafts": { id: importe },
--     "scheduled_payments": { id: importe }, "favorite_payments": { id: importe | null } }
-- Tiene que traer exactamente lo que toca convertir: de más o de menos, `yala_bad_request`. Una transferencia o un registro
-- de Grupos no se convierte nunca: si la operación lo pide, `yala_not_allowed`, como en la app (`AccountRemovalLogic`,
-- `AccountCurrencyChangeLogic`).
--
-- Escriben por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone, que lo baja en
-- su siguiente `/sync/pull`.
--
-- `yala_web` recibe EXECUTE de esas cuatro y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. Ningún
-- permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01): `yala_not_authorized`, `yala_account_reverting`,
-- `yala_bad_request`, `yala_not_found`, `yala_not_allowed`, `yala_conflict`.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01, web7_01 y web7_05: primero staging, después producción, antes de desplegar
-- la web. No redefine nada de otra parte. Idempotente. Sin ella la web sigue en pie: al editar una cuenta no salen «Tu
-- saldo», «Eliminar cuenta» ni el cambio de moneda. Marcha atrás: web9_07_paridad_cuentas_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_row(text,uuid)') is null
     or to_regprocedure('public.web_personal_ref_ok(text,jsonb)') is null
     or to_regprocedure('public.web_personal_field(jsonb,text)') is null then
    raise exception 'web9_07: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_onboarding_cols_ok(jsonb,text[])') is null then
    raise exception 'web9_07: falta web7_05 (web_onboarding_cols_ok). No se toca.';
  end if;
  if not ('favorite_payments' = any (public.web_personal_entities())) then
    raise exception 'web9_07: falta web7_01 (favoritos). No se toca.';
  end if;
  if (select count(*) from information_schema.columns
       where table_schema = 'public' and table_name = 'tx_items'
         and column_name in ('meta_ref', 'installment_count', 'split_lines_raw')) <> 3 then
    raise exception 'web9_07: faltan columnas de tx_items (metas_2_4, cuotas_2_4, g28_01). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_07: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (sin EXECUTE para nadie) ══════════════════════════════════════════════════════════════════════════

-- La clave de una pareja de transferencia, como `AccountRemovalService.pairKey`: sin espacios y en mayúsculas.
create or replace function public.web_account_pair_key(p_raw text)
returns text
language sql
immutable
set search_path = public
as $$
  select nullif(upper(btrim(p_raw)), '')
$$;

-- ¿La línea es una entrada de tu parte de un gasto de grupo? (`GroupSplitLinesBridgeLogic.isDerivedMarker`): una marca lleva
-- `of` y no `l`; con `k = collected` es una pata cobrada de una venta y no cuenta. Un texto que no se entiende, no.
create or replace function public.web_account_derived_line(p_raw text)
returns boolean
language plpgsql
immutable
set search_path = public
as $$
declare
  v jsonb;
begin
  if coalesce(p_raw, '') = '' then
    return false;
  end if;
  v := p_raw::jsonb;
  return coalesce(jsonb_typeof(v) = 'object' and jsonb_typeof(v -> 'of') = 'string' and jsonb_typeof(v -> 'l') is null
                  and coalesce(v ->> 'k', '') <> 'collected', false);
exception when others then
  return false;
end;
$$;

-- Lo que cuelga de la cuenta. `null` si no existe o está borrada. Con `p_lock`, bloquea esas filas hasta el final de la
-- transacción: un `/sync/push` que llegue a la vez espera.
create or replace function public.web_account_inventory(p_uid uuid, p_account uuid, p_lock boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_acc jsonb;
  v_tx jsonb;
  v_drafts jsonb;
  v_sched jsonb;
  v_favs jsonb;
  v_budgets jsonb;
  v_huella text;
begin
  if p_lock then
    perform 1 from public.accounts a where a.user_id = p_uid and a.sync_id = p_account for update;
    perform 1 from public.tx_items t where t.user_id = p_uid and t.account_ref = p_account and not t.deleted order by t.sync_id for update;
    perform 1 from public.inbox_drafts d where d.user_id = p_uid and d.account_ref = p_account and not d.deleted order by d.sync_id for update;
    perform 1 from public.scheduled_payments s where s.user_id = p_uid and s.account_ref = p_account and not s.deleted order by s.sync_id for update;
    perform 1 from public.favorite_payments f where f.user_id = p_uid and p_account in (f.account_ref, f.destination_account_ref) and not f.deleted order by f.sync_id for update;
    perform 1 from public.budgets b where b.user_id = p_uid and p_account = any (b.account_ids) and not b.deleted order by b.sync_id for update;
  end if;

  select jsonb_build_object('id', a.sync_id, 'name', a.name, 'type', a.type, 'currency', upper(coalesce(a.currency_code, 'USD')),
                            'archived', coalesce(a.is_archived, false), 'system', coalesce(a.is_system_account, false),
                            'parent', a.parent_account_id)
    into v_acc
    from public.accounts a
   where a.user_id = p_uid and a.sync_id = p_account and not a.deleted;
  if v_acc is null then
    return null;
  end if;

  -- La otra pata de una transferencia, solo si la pareja es de dos filas exactas y la otra vive en otra cuenta.
  with mine as (
    select t.*, public.web_account_pair_key(t.transfer_pair_id) as pair
      from public.tx_items t
     where t.user_id = p_uid and t.account_ref = p_account and not t.deleted
  ), legs as (
    select public.web_account_pair_key(t.transfer_pair_id) as pair, t.sync_id, t.account_ref, t.amount, t.date, t.server_seq,
           count(*) over (partition by public.web_account_pair_key(t.transfer_pair_id)) as n
      from public.tx_items t
     where t.user_id = p_uid and not t.deleted and t.transfer_pair_id is not null
       and public.web_account_pair_key(t.transfer_pair_id) in (select m.pair from mine m where m.pair is not null)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', m.sync_id, 'date', m.date, 'local_day', m.local_day, 'amount', m.amount,
           'currency', upper(coalesce(m.currency_code, 'USD')), 'type', m.balance_adjustment_type,
           'blocked', case when m.split_settlement_id is not null then 'settlement'
                           when m.split_expense_id is not null then 'group'
                           when m.balance_adjustment_type = 'transfer' or m.transfer_pair_id is not null then 'transfer' end,
           'group', m.split_expense_id is not null or m.split_settlement_id is not null or public.web_account_derived_line(m.split_lines_raw),
           'partner', l.sync_id, 'partner_account', l.account_ref, 'partner_amount', l.amount, 'partner_date', l.date,
           'split_type', m.split_type, 'split_total', m.split_total_amount, 'split_mine', m.split_my_value,
           'installments', m.installment_count, 'created_at', m.created_at, 'meta_ref', m.meta_ref,
           'seq', m.server_seq, 'partner_seq', l.server_seq) order by m.sync_id), '[]'::jsonb)
    into v_tx
    from mine m
    left join legs l on l.pair = m.pair and l.n = 2 and l.sync_id <> m.sync_id and l.account_ref is distinct from p_account;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', d.sync_id, 'amount', d.amount, 'date', coalesce(d.date, d.created_at),
           'converts', d.amount is not null and d.split_expense_id is null and d.split_settlement_id is null
                       and d.split_group_zone_id is null
                       and coalesce(d.source_type_raw, '') not in ('groupExpense', 'groupSettlement', 'groupScheduledExpense'),
           'cached_currency', d.cached_currency_code, 'seq', d.server_seq) order by d.sync_id), '[]'::jsonb)
    into v_drafts
    from public.inbox_drafts d
   where d.user_id = p_uid and d.account_ref = p_account and not d.deleted and coalesce(d.status_raw, 'pending') = 'pending';

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', s.sync_id, 'name', s.name, 'amount', s.amount, 'currency', upper(coalesce(s.currency_code, 'USD')),
           'group', s.group_zone_id is not null, 'seq', s.server_seq) order by s.sync_id), '[]'::jsonb)
    into v_sched
    from public.scheduled_payments s
   where s.user_id = p_uid and s.account_ref = p_account and not s.deleted;

  -- `own`: sale de esta cuenta. Si no, solo lleva dinero A esta cuenta (un favorito de transferencia).
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', f.sync_id, 'name', f.name, 'amount', f.amount, 'currency', upper(f.currency_code),
           'own', f.account_ref is not distinct from p_account, 'to_here', f.destination_account_ref is not distinct from p_account,
           'origin', f.account_ref, 'destination', f.destination_account_ref,
           'order', f.display_order, 'seq', f.server_seq) order by f.display_order nulls last, f.sync_id), '[]'::jsonb)
    into v_favs
    from public.favorite_payments f
   where f.user_id = p_uid and p_account in (f.account_ref, f.destination_account_ref) and not f.deleted;

  -- `only`: sin esta cuenta su filtro se queda vacío, que significa «todas las cuentas».
  select coalesce(jsonb_agg(jsonb_build_object('id', b.sync_id, 'name', b.name, 'seq', b.server_seq,
           'only', not exists (select 1 from public.accounts a where a.user_id = p_uid and not a.deleted
                                and a.sync_id <> p_account and a.sync_id = any (b.account_ids))) order by b.sync_id), '[]'::jsonb)
    into v_budgets
    from public.budgets b
   where b.user_id = p_uid and p_account = any (b.account_ids) and not b.deleted;

  -- De la cuenta, lo que decide algo: cambiarle el nombre o el color no la invalida.
  select md5((v_acc - 'name' - 'type')::text || '|' || coalesce(string_agg(x.k, ',' order by x.k), '')) into v_huella
    from (
      select 't' || (e ->> 'id') || ':' || (e ->> 'seq') || ':' || coalesce(e ->> 'partner_seq', '') as k from jsonb_array_elements(v_tx) e
      union all select 'd' || (e ->> 'id') || ':' || (e ->> 'seq') from jsonb_array_elements(v_drafts) e
      union all select 's' || (e ->> 'id') || ':' || (e ->> 'seq') from jsonb_array_elements(v_sched) e
      union all select 'f' || (e ->> 'id') || ':' || (e ->> 'seq') from jsonb_array_elements(v_favs) e
      union all select 'b' || (e ->> 'id') || ':' || (e ->> 'seq') from jsonb_array_elements(v_budgets) e
    ) x;

  return jsonb_build_object('account', v_acc, 'tx', v_tx, 'drafts', v_drafts, 'scheduled', v_sched, 'favorites', v_favs,
                            'budgets', v_budgets, 'huella', v_huella);
end;
$$;

-- El inventario para escribir: con sus filas bloqueadas y la huella que la persona vio. La cuenta del sistema no se toca.
-- Con `p_to`, también espera a quien esté escribiendo en esa otra cuenta.
create or replace function public.web_account_for_write(p_uid uuid, p_account uuid, p_to uuid, p_huella text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_inv jsonb;
begin
  if p_account is null or p_huella is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Dos peticiones a la vez sobre la misma cuenta van en fila india, ANTES de leer qué tiene dentro: si no, mover a una
  -- cuenta mientras otra pestaña la elimina dejaría los registros en una cuenta borrada. Siempre en el mismo orden, para
  -- que dos mudanzas cruzadas no se bloqueen entre sí. El candado es el de `web_personal_row`.
  perform public.web_personal_row('accounts', least(p_account, coalesce(p_to, p_account)));
  perform public.web_personal_row('accounts', greatest(p_account, coalesce(p_to, p_account)));
  v_inv := public.web_account_inventory(p_uid, p_account, true);
  if v_inv is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if (v_inv -> 'account' ->> 'system')::boolean then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if v_inv ->> 'huella' is distinct from p_huella then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return v_inv;
end;
$$;

-- `{columna: valor}` → `{columna: {columna: valor}}`: cada columna suelta es su propia unidad.
create or replace function public.web_account_units(p_cols jsonb)
returns jsonb
language sql
immutable
set search_path = public
as $$
  select coalesce(jsonb_object_agg(e.key, jsonb_build_object(e.key, e.value)), '{}'::jsonb) from jsonb_each(p_cols) e
$$;

-- El corazón de mover y de cambiar la moneda: deja todo lo de la cuenta en la moneda `p_target` y, con `p_to`, en esa cuenta.
-- Exige que `p_conv` traiga exactamente las filas que hay que convertir.
create or replace function public.web_account_rewrite(p_uid uuid, p_inv jsonb, p_target text, p_to uuid, p_conv jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  c_money constant text[] := array['amount', 'amount_in_preferred_currency', 'exchange_rate', 'preferred_currency_code', 'is_exchange_rate_provisional'];
  v_account uuid := (p_inv -> 'account' ->> 'id')::uuid;
  v_source text := p_inv -> 'account' ->> 'currency';
  v_conv_tx jsonb := coalesce(p_conv -> 'tx_items', '{}'::jsonb);
  v_conv_d jsonb := coalesce(p_conv -> 'inbox_drafts', '{}'::jsonb);
  v_conv_s jsonb := coalesce(p_conv -> 'scheduled_payments', '{}'::jsonb);
  v_conv_f jsonb := coalesce(p_conv -> 'favorite_payments', '{}'::jsonb);
  e jsonb;
  c jsonb;
  v_row jsonb;
  v_cols jsonb;
  v_fields jsonb;
  v_converts boolean;
  v_origin uuid;
  v_dest uuid;
  v_ids uuid[];
  v_n_tx integer := 0;
  v_n_d integer := 0;
  v_n_s integer := 0;
  v_n_f integer := 0;
  v_moved integer := 0;
  v_collapsed integer := 0;
begin
  if (p_conv is not null and jsonb_typeof(p_conv) <> 'object')
     or exists (select 1 from jsonb_object_keys(coalesce(p_conv, '{}'::jsonb)) k
                 where k not in ('tx_items', 'inbox_drafts', 'scheduled_payments', 'favorite_payments'))
     or jsonb_typeof(v_conv_tx) <> 'object' or jsonb_typeof(v_conv_d) <> 'object'
     or jsonb_typeof(v_conv_s) <> 'object' or jsonb_typeof(v_conv_f) <> 'object' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Antes de escribir nada: una transferencia o un registro de Grupos que esto descuadraría lo para todo.
  if exists (select 1 from jsonb_array_elements(p_inv -> 'tx') x
              where x.value ->> 'blocked' is not null
                and (p_to is null
                     or (v_source <> p_target and x.value ->> 'currency' = v_source
                         and (x.value ->> 'partner_account')::uuid is distinct from p_to))) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;

  -- Registros.
  for e in select value from jsonb_array_elements(p_inv -> 'tx') loop
    if p_to is not null and (e ->> 'partner_account')::uuid = p_to then
      -- Una transferencia entre las dos cuentas: dentro de una sola no mueve dinero, y se quitan sus dos patas.
      perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'tombstone', null, p_row_hlc);
      perform public.web_personal_apply('tx_items', (e ->> 'partner')::uuid, 'tombstone', null, p_row_hlc);
      v_collapsed := v_collapsed + 1;
      continue;
    end if;
    v_converts := e ->> 'blocked' is null and e ->> 'currency' <> p_target;
    v_cols := '{}'::jsonb;
    v_fields := '{}'::jsonb;
    if v_converts then
      c := v_conv_tx -> (e ->> 'id');
      if jsonb_typeof(c) is distinct from 'object' or not (c ?& c_money)
         or exists (select 1 from jsonb_object_keys(c) k where not (k = any (c_money || array['split_total_amount', 'split_my_value'])))
         or not public.web_personal_currency_ok(c -> 'preferred_currency_code') then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      v_n_tx := v_n_tx + 1;
      v_cols := jsonb_build_object('currency_code', p_target);
      v_fields := jsonb_build_object('money', (select jsonb_object_agg(k, c -> k) from unnest(c_money) k));
      if c ?| array['split_total_amount', 'split_my_value'] then
        v_row := public.web_personal_row('tx_items', (e ->> 'id')::uuid);
        v_fields := v_fields || jsonb_build_object('tx_split', jsonb_build_object(
          'split_divisor', v_row -> 'split_divisor', 'split_type', v_row -> 'split_type',
          'split_total_amount', coalesce(c -> 'split_total_amount', v_row -> 'split_total_amount'),
          'split_my_value', coalesce(c -> 'split_my_value', v_row -> 'split_my_value')));
      end if;
    end if;
    if p_to is not null then
      v_cols := v_cols || jsonb_build_object('account_ref', p_to);
      -- La cuenta destino ya tiene su saldo inicial: el que llega entra como un ajuste.
      if e ->> 'type' = 'initial_balance' then
        v_cols := v_cols || jsonb_build_object('balance_adjustment_type', 'adjustment');
      end if;
      v_moved := v_moved + 1;
    end if;
    if v_cols <> '{}'::jsonb then
      perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'upsert', v_fields || public.web_account_units(v_cols), p_row_hlc);
    end if;
  end loop;

  -- Pendientes de la Bandeja: su importe está en la moneda de la cuenta.
  for e in select value from jsonb_array_elements(p_inv -> 'drafts') loop
    v_cols := '{}'::jsonb;
    -- El importe de uno de Grupos lo manda el grupo: no se convierte, y no puede acabar en una cuenta de otra moneda.
    if v_source <> p_target and p_to is not null and jsonb_typeof(e -> 'amount') <> 'null' and not (e ->> 'converts')::boolean then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    if v_source <> p_target and (e ->> 'converts')::boolean then
      if not (v_conv_d ? (e ->> 'id')) or jsonb_typeof(v_conv_d -> (e ->> 'id')) = 'null' then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      v_n_d := v_n_d + 1;
      v_cols := jsonb_build_object('amount', v_conv_d -> (e ->> 'id'));
      if e ->> 'cached_currency' is not null then
        v_cols := v_cols || jsonb_build_object('cached_currency_code', p_target);
      end if;
    end if;
    if p_to is not null then
      v_cols := v_cols || jsonb_build_object('account_ref', p_to);
    end if;
    if v_cols <> '{}'::jsonb then
      perform public.web_personal_apply('inbox_drafts', (e ->> 'id')::uuid, 'upsert', public.web_account_units(v_cols), p_row_hlc);
    end if;
  end loop;

  -- Pagos planificados. El importe de uno de grupo lo manda el grupo.
  for e in select value from jsonb_array_elements(p_inv -> 'scheduled') loop
    v_cols := '{}'::jsonb;
    v_fields := '{}'::jsonb;
    if e ->> 'currency' <> p_target then
      if (e ->> 'group')::boolean then
        if p_to is not null then
          raise exception 'yala_not_allowed' using errcode = 'P0001';
        end if;
      else
        if not (v_conv_s ? (e ->> 'id')) or jsonb_typeof(v_conv_s -> (e ->> 'id')) = 'null' then
          raise exception 'yala_bad_request' using errcode = 'P0001';
        end if;
        v_n_s := v_n_s + 1;
        v_row := public.web_personal_row('scheduled_payments', (e ->> 'id')::uuid);
        v_fields := jsonb_build_object('split', jsonb_build_object(
          'amount', v_conv_s -> (e ->> 'id'), 'split_type', v_row -> 'split_type', 'split_total_amount', v_row -> 'split_total_amount',
          'split_participant_ids_raw', v_row -> 'split_participant_ids_raw', 'split_values_raw', v_row -> 'split_values_raw'));
        v_cols := jsonb_build_object('currency_code', p_target);
      end if;
    end if;
    if p_to is not null then
      v_cols := v_cols || jsonb_build_object('account_ref', p_to);
    end if;
    if v_cols <> '{}'::jsonb then
      perform public.web_personal_apply('scheduled_payments', (e ->> 'id')::uuid, 'upsert', v_fields || public.web_account_units(v_cols), p_row_hlc);
    end if;
  end loop;

  -- Favoritos. Uno sin moneda se lee en la de la cuenta.
  for e in select value from jsonb_array_elements(p_inv -> 'favorites') loop
    v_cols := '{}'::jsonb;
    if (e ->> 'own')::boolean then
      if coalesce(e ->> 'currency', v_source) <> p_target then
        if not (v_conv_f ? (e ->> 'id'))
           or (jsonb_typeof(v_conv_f -> (e ->> 'id')) = 'null') <> (jsonb_typeof(e -> 'amount') = 'null') then
          raise exception 'yala_bad_request' using errcode = 'P0001';
        end if;
        v_n_f := v_n_f + 1;
        v_cols := jsonb_build_object('currency_code', p_target);
        if jsonb_typeof(e -> 'amount') <> 'null' then
          v_cols := v_cols || jsonb_build_object('amount', v_conv_f -> (e ->> 'id'));
        end if;
      elsif e ->> 'currency' is null then
        v_cols := jsonb_build_object('currency_code', p_target);
      end if;
    end if;
    if p_to is not null then
      v_origin := case when (e ->> 'own')::boolean then p_to else (e ->> 'origin')::uuid end;
      v_dest := case when (e ->> 'to_here')::boolean then p_to else (e ->> 'destination')::uuid end;
      -- «De esta a la destino» acabaría con las dos iguales: se queda sin destino, que el formulario señala.
      if v_dest = v_origin then
        v_dest := null;
      end if;
      if v_origin is distinct from (e ->> 'origin')::uuid then
        v_cols := v_cols || jsonb_build_object('account_ref', v_origin);
      end if;
      if v_dest is distinct from (e ->> 'destination')::uuid then
        v_cols := v_cols || jsonb_build_object('destination_account_ref', v_dest);
      end if;
    end if;
    if v_cols <> '{}'::jsonb then
      perform public.web_personal_apply('favorite_payments', (e ->> 'id')::uuid, 'upsert', public.web_account_units(v_cols), p_row_hlc);
    end if;
  end loop;

  -- Ni una conversión de más: sería de una fila que no toca convertir.
  if v_n_tx <> (select count(*) from jsonb_object_keys(v_conv_tx)) or v_n_d <> (select count(*) from jsonb_object_keys(v_conv_d))
     or v_n_s <> (select count(*) from jsonb_object_keys(v_conv_s)) or v_n_f <> (select count(*) from jsonb_object_keys(v_conv_f)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return jsonb_build_object('moved', v_moved, 'converted', v_n_tx, 'collapsed', v_collapsed, 'plans', v_n_s + v_n_f, 'drafts', v_n_d);
end;
$$;

-- El filtro de cuentas de los presupuestos que miraban `p_account`: la cambia por `p_to` o la quita. La unidad `budget`
-- viaja entera. Un filtro vacío va en `null`, como lo sube el iPhone.
create or replace function public.web_account_budgets(p_uid uuid, p_inv jsonb, p_account uuid, p_to uuid, p_row_hlc text)
returns void
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  e jsonb;
  v_row jsonb;
  v_ids jsonb;
begin
  for e in select value from jsonb_array_elements(p_inv -> 'budgets') loop
    v_row := public.web_personal_row('budgets', (e ->> 'id')::uuid);
    -- Solo quedan las cuentas que existen: una borrada de antes no vuelve a escribirse.
    select jsonb_agg(x.id order by x.id) into v_ids from (
      select distinct a.sync_id as id from public.accounts a
       where a.user_id = p_uid and not a.deleted and a.sync_id <> p_account
         and (a.sync_id = p_to or a.sync_id::text in (select jsonb_array_elements_text(v_row -> 'account_ids')))) x;
    perform public.web_personal_apply('budgets', (e ->> 'id')::uuid, 'upsert', jsonb_build_object('budget', jsonb_build_object(
      'limit_amount', v_row -> 'limit_amount', 'currency_code', v_row -> 'currency_code', 'natures', v_row -> 'natures',
      'subcategory_ids', v_row -> 'subcategory_ids', 'account_ids', coalesce(v_ids, 'null'::jsonb), 'tag_refs', v_row -> 'tag_refs')), p_row_hlc);
  end loop;
end;
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ══════════════════════════════════════════════════════════════

-- web_account_contents(p_account_id): lo que cuelga de la cuenta y su huella. Con el candado de quien puede escribir.
create or replace function public.web_account_contents(p_account_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_inv jsonb := public.web_account_inventory(v_uid, p_account_id, false);
begin
  if v_inv is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return v_inv;
end;
$$;

-- web_correct_balance: `p_mode` = 'adjustment' | 'initial_balance'. `p_fields`, el registro nuevo empaquetado; el tipo lo pone la
-- función. `p_parts` (solo con 'initial_balance'): las partes en cuotas del saldo inicial que cambian de fecha,
-- `[{"id", "fields": {date, local_day, money}}]`. Una cuenta archivada también se corrige, como en la app.
create or replace function public.web_correct_balance(
  p_account_id uuid, p_mode text, p_tx_id uuid, p_huella text, p_fields jsonb, p_parts jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  c_cols constant text[] := array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'preferred_currency_code',
                                  'exchange_rate', 'is_exchange_rate_provisional', 'currency_code', 'note', 'category_ref',
                                  'subcategory_ref', 'account_ref', 'created_at', 'meta_ref'];
  c_part_cols constant text[] := array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'preferred_currency_code',
                                       'exchange_rate', 'is_exchange_rate_provisional'];
  v_inv jsonb;
  e jsonb;
  v_part jsonb;
begin
  if p_mode is null or p_mode not in ('adjustment', 'initial_balance') or p_tx_id is null
     or not public.web_onboarding_cols_ok(p_fields, c_cols)
     or not public.web_personal_has_value(p_fields, 'amount') or not public.web_personal_has_value(p_fields, 'date')
     or lower(public.web_personal_field(p_fields, 'account_ref') #>> '{}') is distinct from p_account_id::text
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'preferred_currency_code'))
     or not public.web_personal_ref_ok('categories', public.web_personal_field(p_fields, 'category_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or (public.web_personal_has_value(p_fields, 'meta_ref')
         and (p_mode <> 'initial_balance' or (public.web_personal_field(p_fields, 'meta_ref') #>> '{}') not like 'saldoInicial:%'))
     or jsonb_typeof(coalesce(p_parts, '[]'::jsonb)) <> 'array'
     or (p_mode = 'adjustment' and jsonb_array_length(coalesce(p_parts, '[]'::jsonb)) > 0) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_inv := public.web_account_for_write(v_uid, p_account_id, null, p_huella);
  if upper(public.web_personal_field(p_fields, 'currency_code') #>> '{}') is distinct from v_inv -> 'account' ->> 'currency'
     or (p_mode = 'adjustment' and (public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric = 0) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if public.web_personal_row('tx_items', p_tx_id) is not null then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  if p_mode = 'initial_balance' then
    for e in select value from jsonb_array_elements(v_inv -> 'tx') where value ->> 'type' = 'initial_balance' loop
      perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'tombstone', null, p_row_hlc);
    end loop;
    for v_part in select value from jsonb_array_elements(coalesce(p_parts, '[]'::jsonb)) loop
      select value into e from jsonb_array_elements(v_inv -> 'tx')
       where value ->> 'id' = lower(v_part ->> 'id') and value ->> 'type' = 'adjustment' and jsonb_typeof(value -> 'installments') = 'number';
      -- El importe de una parte no cambia: solo su fecha, y con ella su valor en tu moneda.
      if not found or not public.web_onboarding_cols_ok(v_part -> 'fields', c_part_cols)
         or (public.web_personal_field(v_part -> 'fields', 'amount') #>> '{}')::numeric is distinct from (e ->> 'amount')::numeric then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'upsert', v_part -> 'fields', p_row_hlc);
    end loop;
  end if;
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert',
            p_fields || jsonb_build_object('balance_adjustment_type', jsonb_build_object('balance_adjustment_type', p_mode)), p_row_hlc);
  return jsonb_build_object('op', p_mode, 'sync_id', p_tx_id);
end;
$$;

-- web_remove_account: con `p_to`, mueve; sin él, borra los registros. Los de Grupos no se borran desde una cuenta: el
-- siguiente sync los devolvería.
create or replace function public.web_remove_account(p_account_id uuid, p_to uuid, p_huella text, p_conv jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_inv jsonb;
  v_to jsonb;
  e jsonb;
  v_cols jsonb;
  v_n integer := 0;
  v_out jsonb;
begin
  if p_to = p_account_id then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_inv := public.web_account_for_write(v_uid, p_account_id, p_to, p_huella);

  if p_to is not null then
    v_to := public.web_personal_row('accounts', p_to);
    if v_to is null or (v_to ->> 'deleted')::boolean or coalesce((v_to ->> 'is_archived')::boolean, false)
       or coalesce((v_to ->> 'is_system_account')::boolean, false) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    v_out := public.web_account_rewrite(v_uid, v_inv, upper(coalesce(v_to ->> 'currency_code', 'USD')), p_to, p_conv, p_row_hlc);
  else
    if coalesce(p_conv, '{}'::jsonb) <> '{}'::jsonb then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    for e in select value from jsonb_array_elements(v_inv -> 'tx') loop
      if (e ->> 'group')::boolean then
        raise exception 'yala_not_allowed' using errcode = 'P0001';
      end if;
      -- La otra pata, en otra cuenta, se queda como un registro normal: su saldo no cambia.
      if e ->> 'partner' is not null then
        perform public.web_personal_apply('tx_items', (e ->> 'partner')::uuid, 'upsert',
                  '{"transfer_pair_id":{"transfer_pair_id":null},"balance_adjustment_type":{"balance_adjustment_type":null}}'::jsonb, p_row_hlc);
      end if;
      perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'tombstone', null, p_row_hlc);
      v_n := v_n + 1;
    end loop;
    for e in select value from jsonb_array_elements(v_inv -> 'drafts') loop
      perform public.web_personal_apply('inbox_drafts', (e ->> 'id')::uuid, 'upsert', '{"account_ref":{"account_ref":null}}'::jsonb, p_row_hlc);
    end loop;
    for e in select value from jsonb_array_elements(v_inv -> 'scheduled') loop
      perform public.web_personal_apply('scheduled_payments', (e ->> 'id')::uuid, 'upsert', '{"account_ref":{"account_ref":null}}'::jsonb, p_row_hlc);
    end loop;
    for e in select value from jsonb_array_elements(v_inv -> 'favorites') loop
      v_cols := '{}'::jsonb;
      if (e ->> 'own')::boolean then
        v_cols := v_cols || '{"account_ref":null}'::jsonb;
      end if;
      if (e ->> 'to_here')::boolean then
        v_cols := v_cols || '{"destination_account_ref":null}'::jsonb;
      end if;
      perform public.web_personal_apply('favorite_payments', (e ->> 'id')::uuid, 'upsert', public.web_account_units(v_cols), p_row_hlc);
    end loop;
    v_out := jsonb_build_object('deleted', v_n);
  end if;

  perform public.web_account_budgets(v_uid, v_inv, p_account_id, p_to, p_row_hlc);
  -- Un registro que llegó mientras tanto no puede quedarse apuntando a una cuenta que ya no está.
  if exists (select 1 from public.tx_items t where t.user_id = v_uid and t.account_ref = p_account_id and not t.deleted) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('accounts', p_account_id, 'tombstone', null, p_row_hlc);
  return v_out || jsonb_build_object('op', 'tombstone', 'sync_id', p_account_id);
end;
$$;

-- web_change_account_currency: basta un registro que no se convierte (transferencia o Grupos) para no cambiar nada. Una línea
-- de una tarjeta no cambia de moneda, y la tarjeta no puede pasar a la de una de sus líneas.
create or replace function public.web_change_account_currency(p_account_id uuid, p_currency text, p_huella text, p_conv jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_inv jsonb;
  v_out jsonb;
begin
  if p_currency is null or p_currency !~ '^[A-Z]{3}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_inv := public.web_account_for_write(v_uid, p_account_id, null, p_huella);
  if v_inv -> 'account' ->> 'currency' = p_currency then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.accounts a where a.user_id = v_uid and not a.deleted
               and a.sync_id = (v_inv -> 'account' ->> 'parent')::uuid and not coalesce(a.is_archived, false)
               and a.parent_account_id is null and upper(a.currency_code) is distinct from v_inv -> 'account' ->> 'currency')
     or exists (select 1 from public.accounts a where a.user_id = v_uid and not a.deleted and not coalesce(a.is_archived, false)
                  and a.parent_account_id = p_account_id and upper(a.currency_code) = p_currency) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  v_out := public.web_account_rewrite(v_uid, v_inv, p_currency, null, p_conv, p_row_hlc);
  if exists (select 1 from public.tx_items t where t.user_id = v_uid and t.account_ref = p_account_id and not t.deleted
               and upper(coalesce(t.currency_code, 'USD')) <> p_currency) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('accounts', p_account_id, 'upsert',
            jsonb_build_object('currency_code', jsonb_build_object('currency_code', p_currency)), p_row_hlc);
  return v_out || jsonb_build_object('op', 'upsert', 'sync_id', p_account_id);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_account_pair_key(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_account_derived_line(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_account_inventory(uuid, uuid, boolean) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_account_for_write(uuid, uuid, uuid, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_account_units(jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_account_rewrite(uuid, jsonb, text, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_account_budgets(uuid, jsonb, uuid, uuid, text) from public, anon, authenticated, yala_mcp_reader, yala_web;

revoke execute on function public.web_account_contents(uuid) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_correct_balance(uuid, text, uuid, text, jsonb, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_remove_account(uuid, uuid, text, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_change_account_currency(uuid, text, text, jsonb, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_account_contents(uuid) to yala_web;
grant execute on function public.web_correct_balance(uuid, text, uuid, text, jsonb, jsonb, text) to yala_web;
grant execute on function public.web_remove_account(uuid, uuid, text, jsonb, text) to yala_web;
grant execute on function public.web_change_account_currency(uuid, text, text, jsonb, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_account_contents(uuid)',
    'public.web_correct_balance(uuid,text,uuid,text,jsonb,jsonb,text)',
    'public.web_remove_account(uuid,uuid,text,jsonb,text)',
    'public.web_change_account_currency(uuid,text,text,jsonb,text)'];
  c_helpers constant text[] := array[
    'public.web_account_pair_key(text)', 'public.web_account_derived_line(text)',
    'public.web_account_inventory(uuid,uuid,boolean)', 'public.web_account_for_write(uuid,uuid,uuid,text)',
    'public.web_account_units(jsonb)', 'public.web_account_rewrite(uuid,jsonb,text,uuid,jsonb,text)',
    'public.web_account_budgets(uuid,jsonb,uuid,uuid,text)'];
  v_sig text;
  v_role text;
  v_tbl text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_07 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef or v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web9_07 verify: % no es SECURITY DEFINER con search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_07 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_07 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_helpers loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if to_regprocedure(v_sig) is null or has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_07 verify: % falta o la puede ejecutar %', v_sig, v_role;
      end if;
    end loop;
  end loop;
  -- Ni la web ni el conector ganan permisos de tabla con esto.
  foreach v_tbl in array array['accounts', 'tx_items', 'inbox_drafts', 'scheduled_payments', 'favorite_payments', 'budgets'] loop
    foreach v_role in array array['yala_web', 'yala_mcp_reader'] loop
      if has_table_privilege(v_role, 'public.' || v_tbl, 'INSERT') or has_table_privilege(v_role, 'public.' || v_tbl, 'UPDATE')
         or has_table_privilege(v_role, 'public.' || v_tbl, 'DELETE') then
        raise exception 'web9_07 verify: % tiene permisos que no debe en %', v_role, v_tbl;
      end if;
    end loop;
  end loop;
  raise notice 'web9_07 OK · corregir el saldo, eliminar una cuenta y cambiar su moneda: cuatro funciones, solo para yala_web';
end $verify$;
