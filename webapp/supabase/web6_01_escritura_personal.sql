-- web6_01_escritura_personal (2026-12-17, escritura directa de Yala web, parte 1 de 9 — staging primero)
--
-- DECISIÓN. Jürgen, 17-dic (17:30 y 17:32): la versión oficial de Yala web registra, crea, edita y borra directo en la
-- nube, sin pasar por la Bandeja del iPhone; la cola de borradores fue una solución de beta. Esto es el permiso de base:
-- las funciones cerradas por las que la web escribe en las tablas PERSONALES. Las rutas que las usan llegan en las
-- partes 2 a 5 (el Worker ya trae el cliente: `webapp/src/worker/escrituraPersonal.ts`).
--
-- QUÉ HACE.
--   1. `web_personal_write_guard()`: quién puede escribir. Token de la web (`yala_is_web_reader`) con el rol `yala_web`,
--      cuenta con la nube COMPLETA (`profiles.kind = 'complete'`) y backend NO congelado: con `reverse_frozen_at`
--      estampado (vuelta a iCloud) todo se rechaza con `yala_account_reverting`, igual que el 409 de `/sync/push`.
--   2. 17 funciones SECURITY DEFINER, una por operación (lista en `c_rpcs` de la verificación, al final). Validan los
--      parámetros y las reglas del dominio y escriben SIEMPRE por `public.apply_delta`, la misma función que usa el
--      iPhone por `/sync/push`: mismos relojes (HLC c1, acotado por `cap_future_hlc()`), mismo `server_seq` (el iPhone
--      lo baja en su siguiente `/sync/pull`) y mismas unidades de coherencia (`money`, `tx_split`, `budget`, `split`).
--   3. `yala_web` recibe EXECUTE de esas 17 y nada más: ningún INSERT, UPDATE ni DELETE de tabla. `yala_mcp_reader`
--      (el conector de Claude), `anon`, `authenticated` y `public` no pueden ejecutar ninguna. El bloque final lo comprueba
--      y aborta si algo no es así.
--
-- POR QUÉ FUNCIONES CERRADAS Y NO `apply_delta` A PELO. `apply_delta` es SECURITY INVOKER y no conoce el dominio: con
-- EXECUTE la web podría escribir un grupo de coherencia a medias, borrar una pata de una transferencia o tocar un
-- registro que es de Grupos (el puente). Y el rol `yala_web` no puede usar `auth.uid()` fuera de una función del dueño
-- (medido en staging el 14-nov para `apply_group_delta`: «permission denied for schema auth»; ver web3_02). Dentro de una
-- función SECURITY DEFINER la RLS NO actúa: por eso cada función filtra por `auth.uid()` y comprueba todo antes.
--
-- EL RELOJ. La web manda su HLC c1 (`p_row_hlc`, nodo propio de la web). Si la fila ya tiene un reloj igual o mayor
-- (un iPhone con la hora adelantada, acotada a +60 s), el HLC se sube justo por encima del de la fila
-- (`web_personal_hlc_lift`): una edición hecha DESPUÉS de leer la fila tiene que ganarle, o `apply_delta` la dejaría en
-- `noop`. Todas las unidades que toca una operación llevan el mismo HLC.
--
-- LO QUE NO HACE (queda para las partes siguientes, o para el iPhone):
--   · Registros y borradores que son de Grupos (`split_expense_id`, `split_settlement_id`, `split_group_zone_id`,
--     `split_lines_raw`, `subcategory_from_group_id`, `join_record_raw`): los escribe el puente del iPhone → `yala_not_allowed`.
--   · Borradores de un pago programado (`source_scheduled_payment_ref`): aprobar o descartar uno mueve la ocurrencia del
--     pago (`DraftService.dismissScheduledOccurrence`), que esta parte no replica → `yala_not_allowed`.
--   · Pagos programados de Grupos (`group_zone_id`, `sale_person_zone_id`) → `yala_not_allowed`.
--   · La memoria de comercios que aprende el iPhone al aprobar (`merchant_memory`) y las notificaciones.
--
-- ERRORES (todos con errcode P0001; PostgREST responde 400 con el texto en `message`; el Worker los traduce):
--   yala_not_authorized · yala_account_reverting · yala_bad_request · yala_not_found · yala_not_allowed · yala_conflict
--
-- PRODUCCIÓN. La aplica Dan: primero staging, después producción, ANTES de encender la escritura directa en la web.
-- Guarda: exige `apply_delta(text,uuid,text,jsonb,jsonb,text,integer)`, `yala_is_web_reader()` (web3_01), el rol
-- `yala_web` (web3_02) y `savings_goals` (metas_2_4). Idempotente: `create or replace` y grants repetibles.
-- Marcha atrás: web6_01_rollback.sql. Con `apply_migration` del MCP va tal cual (no abre transacción propia).

do $$
begin
  if to_regprocedure('public.apply_delta(text,uuid,text,jsonb,jsonb,text,integer)') is null then
    raise exception 'web6_01: no está public.apply_delta(text,uuid,text,jsonb,jsonb,text,integer). No se toca.';
  end if;
  if to_regprocedure('public.yala_is_web_reader()') is null then
    raise exception 'web6_01: falta public.yala_is_web_reader() (web3_01). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web6_01: falta el rol yala_web (web3_02). No se toca.';
  end if;
  if to_regclass('public.savings_goals') is null then
    raise exception 'web6_01: falta public.savings_goals (metas_2_4). No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (sin EXECUTE para nadie: solo las llaman las funciones de la sección 2, del mismo dueño) ═══════════

-- Las tablas personales que la web puede escribir. Cualquier otra entidad, `yala_bad_request`.
create or replace function public.web_personal_entities()
returns text[]
language sql
immutable
set search_path = public
as $$
  select array['tx_items', 'inbox_drafts', 'accounts', 'categories', 'subcategories', 'tags', 'budgets',
               'savings_goals', 'scheduled_payments']::text[]
$$;

-- ¿Es un HLC c1? `<instante de 24>-<contador 4 hex>-<nodo 16 hex>`, el mismo patrón que `hlc_cap_value` (hlc01).
create or replace function public.web_personal_is_c1(p_hlc text)
returns boolean
language sql
immutable
set search_path = public
as $$
  select p_hlc is not null
     and p_hlc ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$'
$$;

-- Quién llama. Devuelve su id. Mismo criterio que `web_group_write_guard` (web3_02) más la cuenta completa y el freeze.
create or replace function public.web_personal_write_guard()
returns uuid
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
  v_kind text;
  v_frozen timestamptz;
begin
  if v_uid is null or not public.yala_is_web_reader()
     or coalesce((select auth.jwt()) ->> 'role', '') <> 'yala_web' then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  select p.kind, p.reverse_frozen_at into v_kind, v_frozen from public.profiles p where p.id = v_uid;
  if not found or v_kind is distinct from 'complete' then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  -- Vuelta a iCloud en curso o hecha: el backend dejó de ser la fuente de verdad (§h.1). Como `/sync/push`, 409.
  if v_frozen is not null then
    raise exception 'yala_account_reverting' using errcode = 'P0001';
  end if;
  return v_uid;
end;
$$;

-- La fila de la persona, entera, en jsonb (o null). Con su candado de transacción: dos escrituras de la web sobre la
-- misma fila van en fila india.
create or replace function public.web_personal_row(p_entity text, p_sync_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row jsonb;
begin
  if p_entity is null or not (p_entity = any (public.web_personal_entities())) or p_sync_id is null or v_uid is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('web6|' || p_entity || '|' || v_uid::text || '|' || p_sync_id::text, 0));
  execute format('select to_jsonb(t) from public.%I t where t.user_id = $1 and t.sync_id = $2', p_entity)
     into v_row using v_uid, p_sync_id;
  return v_row;
end;
$$;

-- ¿Existe esa fila de la persona y no está borrada? Para validar referencias (cuenta, categoría, etiqueta…).
create or replace function public.web_personal_alive(p_entity text, p_sync_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_ok boolean;
begin
  if p_sync_id is null or not (p_entity = any (public.web_personal_entities())) then
    return false;
  end if;
  execute format('select exists (select 1 from public.%I t where t.user_id = $1 and t.sync_id = $2 and t.deleted = false)', p_entity)
     into v_ok using (select auth.uid()), p_sync_id;
  return coalesce(v_ok, false);
end;
$$;

-- El reloj más alto que ya tiene la fila: `hlc`, `deleted_hlc` y cada unidad de `field_hlcs`. Orden binario ("C"), el
-- mismo que usan los RPC del canal.
create or replace function public.web_personal_hlc_floor(p_row jsonb)
returns text
language sql
immutable
set search_path = public
as $$
  select max(v collate "C") from (
    select p_row ->> 'hlc' as v
    union all select p_row ->> 'deleted_hlc'
    union all select e.value from jsonb_each_text(
      case when jsonb_typeof(p_row -> 'field_hlcs') = 'object' then p_row -> 'field_hlcs' else '{}'::jsonb end) e
  ) s
  where v is not null and v <> ''
$$;

-- El HLC con el que escribe la web: el suyo si ya es mayor que el de la fila; si no, justo encima del de la fila (mismo
-- instante, contador + 1, nodo de la web). El contador desbordado pasa al milisegundo siguiente.
create or replace function public.web_personal_hlc_lift(p_hlc text, p_floor text)
returns text
language plpgsql
immutable
set search_path = public
as $$
declare
  v_node text;
  v_ctr integer;
  v_ts timestamptz;
  v_instant text;
begin
  if not public.web_personal_is_c1(p_hlc) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if not public.web_personal_is_c1(p_floor) or p_hlc collate "C" > p_floor collate "C" then
    return p_hlc;
  end if;
  v_node := substr(p_hlc, 31, 16);
  v_instant := substr(p_floor, 1, 24);
  v_ctr := ('x' || lpad(substr(p_floor, 26, 4), 8, '0'))::bit(32)::integer + 1;
  if v_ctr > 65535 then
    v_ts := (replace(substr(p_floor, 1, 23), 'T', ' ') || '+00')::timestamptz + interval '1 millisecond';
    v_instant := to_char(v_ts at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"');
    v_ctr := 0;
  end if;
  return v_instant || '-' || lpad(to_hex(v_ctr), 4, '0') || '-' || v_node;
end;
$$;

-- Forma de `p_fields` (anidado por unidad, como lo espera `apply_delta`) contra el manifest (capability_manifest.json
-- v18): un grupo de coherencia viaja ENTERO y solo con sus columnas; una unidad suelta es `{columna: valor}` con su propio
-- nombre y no puede ser columna de un grupo; ninguna columna del servidor; cada columna existe en la tabla; un número es
-- un decimal finito y razonable (sin NaN ni infinitos, que rompían el Merkle de la cuenta: lote L23). Devuelve las
-- unidades, para su `field_hlcs`. Es el invariante de emisión que en `/sync/push` vive solo en el gateway: aquí lo
-- cumple la base, porque la web no pasa por el gateway. Si el manifest cambia un grupo, cambia `c_groups` aquí también.
create or replace function public.web_personal_check_fields(p_entity text, p_fields jsonb)
returns text[]
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  c_groups constant jsonb := '{
    "tx_items": {
      "money": ["amount", "amount_in_preferred_currency", "exchange_rate", "preferred_currency_code", "is_exchange_rate_provisional"],
      "tx_split": ["split_divisor", "split_my_value", "split_total_amount", "split_type"]
    },
    "budgets": {
      "budget": ["limit_amount", "currency_code", "natures", "subcategory_ids", "account_ids", "tag_refs"]
    },
    "scheduled_payments": {
      "split": ["amount", "split_type", "split_total_amount", "split_participant_ids_raw", "split_values_raw"]
    }
  }'::jsonb;
  c_server constant text[] := array['user_id', 'sync_id', 'server_seq', 'hlc', 'field_hlcs', 'deleted', 'deleted_hlc',
                                    'schema_version', 'updated_at'];
  v_groups jsonb;
  v_unit text;
  v_val jsonb;
  v_col text;
  v_type text;
  v_raw text;
  v_units text[] := array[]::text[];
begin
  if not (p_entity = any (public.web_personal_entities()))
     or jsonb_typeof(p_fields) is distinct from 'object' or p_fields = '{}'::jsonb
     or length(p_fields::text) > 32768 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_groups := coalesce(c_groups -> p_entity, '{}'::jsonb);
  for v_unit, v_val in select e.key, e.value from jsonb_each(p_fields) e loop
    if jsonb_typeof(v_val) is distinct from 'object' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    if v_groups ? v_unit then
      if (select array_agg(k order by k) from jsonb_object_keys(v_val) k)
         is distinct from (select array_agg(c order by c) from jsonb_array_elements_text(v_groups -> v_unit) c) then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
    else
      if (select count(*) from jsonb_object_keys(v_val)) <> 1 or not (v_val ? v_unit)
         or exists (select 1 from jsonb_each(v_groups) g, jsonb_array_elements_text(g.value) c where c = v_unit) then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
    end if;
    for v_col in select jsonb_object_keys(v_val) loop
      if v_col = any (c_server) then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      v_type := null;
      select format_type(a.atttypid, a.atttypmod) into v_type
        from pg_attribute a
       where a.attrelid = to_regclass('public.' || p_entity) and a.attname = v_col and a.attnum > 0 and not a.attisdropped;
      if v_type is null then
        raise exception 'yala_bad_request' using errcode = 'P0001';
      end if;
      if v_type like 'numeric%' and jsonb_typeof(v_val -> v_col) is distinct from 'null' then
        v_raw := v_val ->> v_col;
        if jsonb_typeof(v_val -> v_col) not in ('number', 'string') or v_raw !~ '^-?[0-9]{1,13}(\.[0-9]{1,8})?$' then
          raise exception 'yala_bad_request' using errcode = 'P0001';
        end if;
      end if;
    end loop;
    v_units := array_append(v_units, v_unit);
  end loop;
  return v_units;
end;
$$;

-- El valor de una columna en `p_fields` anidado (la busca en cualquier unidad). `null` (SQL) si no viene.
create or replace function public.web_personal_field(p_fields jsonb, p_col text)
returns jsonb
language sql
immutable
set search_path = public
as $$
  select e.value -> p_col from jsonb_each(coalesce(p_fields, '{}'::jsonb)) e
   where jsonb_typeof(e.value) = 'object' and e.value ? p_col
   limit 1
$$;

-- ¿Trae `p_fields` alguna de estas columnas?
create or replace function public.web_personal_touches(p_fields jsonb, p_cols text[])
returns boolean
language sql
immutable
set search_path = public
as $$
  select exists (select 1 from jsonb_each(coalesce(p_fields, '{}'::jsonb)) e, jsonb_object_keys(e.value) k
                  where jsonb_typeof(e.value) = 'object' and k = any (p_cols))
$$;

-- ¿Viene esa columna con un valor (no ausente ni null)?
create or replace function public.web_personal_has_value(p_fields jsonb, p_col text)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(jsonb_typeof(public.web_personal_field(p_fields, p_col)), 'null') <> 'null'
$$;

-- Una referencia (uuid en texto) a una fila viva de la persona. `null` vale (sin referencia); una que no es uuid, no.
create or replace function public.web_personal_ref_ok(p_entity text, p_ref jsonb)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if p_ref is null or jsonb_typeof(p_ref) = 'null' then
    return true;
  end if;
  if jsonb_typeof(p_ref) <> 'string'
     or (p_ref #>> '{}') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return public.web_personal_alive(p_entity, (p_ref #>> '{}')::uuid);
end;
$$;

-- Una lista de referencias (uuid[] en jsonb). `null` o `[]` valen.
create or replace function public.web_personal_refs_ok(p_entity text, p_refs jsonb)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v jsonb;
begin
  if p_refs is null or jsonb_typeof(p_refs) = 'null' then
    return true;
  end if;
  if jsonb_typeof(p_refs) <> 'array' or jsonb_array_length(p_refs) > 200 then
    return false;
  end if;
  for v in select value from jsonb_array_elements(p_refs) loop
    if jsonb_typeof(v) = 'null' or not public.web_personal_ref_ok(p_entity, v) then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

-- ¿Una divisa ISO de tres letras (o ausente)?
create or replace function public.web_personal_currency_ok(p_val jsonb)
returns boolean
language sql
immutable
set search_path = public
as $$
  select p_val is null or jsonb_typeof(p_val) = 'null'
      or (jsonb_typeof(p_val) = 'string' and (p_val #>> '{}') ~ '^[A-Z]{3}$')
$$;

-- ¿Un texto no vacío de hasta `p_max` caracteres?
create or replace function public.web_personal_name_ok(p_val jsonb, p_max integer)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(jsonb_typeof(p_val) = 'string' and length(btrim(p_val #>> '{}')) between 1 and p_max, false)
$$;

-- El núcleo: escribe por `apply_delta` con el HLC subido por encima de la fila y `field_hlcs` de todas las unidades
-- tocadas. `noop` no debería pasar nunca con el HLC subido: si pasa, `yala_conflict` y se deshace la transacción entera.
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
begin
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
  return jsonb_build_object('op', p_op, 'sync_id', p_sync_id, 'hlc', v_hlc, 'noop', false);
end;
$$;

-- Lo común de un upsert: la fila no puede estar borrada (un borrado no se resucita desde la web) y, si no existe, se
-- crea. Devuelve la fila actual (null si es nueva).
create or replace function public.web_personal_existing(p_entity text, p_sync_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb := public.web_personal_row(p_entity, p_sync_id);
begin
  if v_row is not null and coalesce((v_row ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return v_row;
end;
$$;

-- Un registro: las reglas que comparten crear, editar, transferir y aprobar un borrador.
--   · Las columnas del puente de Grupos y las de la transferencia no se escriben por aquí.
--   · Un registro de Grupos no se edita; una pata de transferencia no cambia su importe, su cuenta ni su divisa (la
--     pareja se descuadraría): eso es borrar y volver a crear.
--   · Al crear: importe, divisa, fecha y cuenta. Cuenta viva y no archivada. Las referencias, a filas vivas.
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
       'split_lines_raw', 'subcategory_from_group_id', 'transfer_pair_id', 'balance_adjustment_type']) then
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

-- Un borrador que la web puede tocar: de la persona, vivo, pendiente, y ni de Grupos ni de un pago programado.
create or replace function public.web_personal_pending_draft(p_sync_id uuid)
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
  if v_row ->> 'split_expense_id' is not null or v_row ->> 'split_settlement_id' is not null
     or v_row ->> 'split_group_zone_id' is not null or v_row ->> 'source_scheduled_payment_ref' is not null
     or v_row ->> 'join_record_raw' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return v_row;
end;
$$;

-- El instante de ahora en el formato de las fechas del canal (`iso8601_ms_utc`).
create or replace function public.web_personal_now()
returns text
language sql
volatile
set search_path = public
as $$
  select to_char(clock_timestamp() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════

-- ─── Registros ───

-- web_upsert_tx_item(p_sync_id, p_fields, p_row_hlc): crear o editar un registro. `p_fields` anidado por unidad
-- (`money` y `tx_split`, enteros). Devuelve `{op, sync_id, hlc, noop, created}`.
create or replace function public.web_upsert_tx_item(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('tx_items', p_sync_id);
  perform public.web_personal_check_tx(p_fields, v_existing);
  return public.web_personal_apply('tx_items', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_delete_tx_item(p_sync_id, p_row_hlc): borrar un registro. Si es una pata de transferencia, se borran las dos en
-- la misma transacción. Devuelve `{op, noop, deleted}`.
create or replace function public.web_delete_tx_item(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid;
  v_row jsonb;
  v_leg uuid;
  v_n integer := 1;
begin
  v_uid := public.web_personal_write_guard();
  v_row := public.web_personal_row('tx_items', p_sync_id);
  if v_row is null or coalesce((v_row ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_row ->> 'split_expense_id' is not null or v_row ->> 'split_settlement_id' is not null
     or v_row ->> 'split_group_zone_id' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_sync_id, 'tombstone', null, p_row_hlc);
  if v_row ->> 'transfer_pair_id' is not null and v_row ->> 'balance_adjustment_type' = 'transfer' then
    for v_leg in
      select t.sync_id from public.tx_items t
       where t.user_id = v_uid and t.transfer_pair_id = v_row ->> 'transfer_pair_id' and t.sync_id <> p_sync_id
         and t.deleted = false and t.balance_adjustment_type = 'transfer'
    loop
      perform public.web_personal_apply('tx_items', v_leg, 'tombstone', null, p_row_hlc);
      v_n := v_n + 1;
    end loop;
  end if;
  return jsonb_build_object('op', 'tombstone', 'noop', false, 'deleted', v_n);
end;
$$;

-- web_create_transfer(p_pair_id, p_out_id, p_out_fields, p_in_id, p_in_fields, p_row_hlc): una transferencia, las dos
-- patas en una sola transacción, con el mismo `transfer_pair_id` (uuid en MAYÚSCULAS, como `UUID().uuidString` del
-- iPhone) y `balance_adjustment_type = 'transfer'`, que pone esta función. La que sale, en negativo; la que entra, en
-- positivo; cuentas distintas. Reenviar la misma transferencia es `noop` con `reason: exists`.
create or replace function public.web_create_transfer(
  p_pair_id uuid,
  p_out_id uuid,
  p_out_fields jsonb,
  p_in_id uuid,
  p_in_fields jsonb,
  p_row_hlc text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_pair text := upper(p_pair_id::text);
  v_out jsonb;
  v_in jsonb;
  v_extra jsonb;
begin
  perform public.web_personal_write_guard();
  if p_pair_id is null or p_out_id is null or p_in_id is null or p_out_id = p_in_id then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_out := public.web_personal_row('tx_items', p_out_id);
  v_in := public.web_personal_row('tx_items', p_in_id);
  if v_out is not null or v_in is not null then
    if v_out ->> 'transfer_pair_id' = v_pair and v_in ->> 'transfer_pair_id' = v_pair then
      return jsonb_build_object('op', 'upsert', 'noop', true, 'reason', 'exists');
    end if;
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.tx_items t where t.user_id = (select auth.uid()) and t.transfer_pair_id = v_pair) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_check_tx(p_out_fields, null);
  perform public.web_personal_check_tx(p_in_fields, null);
  if (public.web_personal_field(p_out_fields, 'amount') #>> '{}')::numeric >= 0
     or (public.web_personal_field(p_in_fields, 'amount') #>> '{}')::numeric <= 0
     or lower(public.web_personal_field(p_out_fields, 'account_ref') #>> '{}')
        = lower(public.web_personal_field(p_in_fields, 'account_ref') #>> '{}') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_extra := jsonb_build_object('transfer_pair_id', jsonb_build_object('transfer_pair_id', v_pair),
                                'balance_adjustment_type', jsonb_build_object('balance_adjustment_type', 'transfer'));
  perform public.web_personal_apply('tx_items', p_out_id, 'upsert', p_out_fields || v_extra, p_row_hlc);
  perform public.web_personal_apply('tx_items', p_in_id, 'upsert', p_in_fields || v_extra, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'pair_id', v_pair, 'legs', 2);
end;
$$;

-- ─── Bandeja ───

-- web_update_inbox_draft(p_sync_id, p_fields, p_row_hlc): editar un borrador pendiente. Solo lo que la persona corrige
-- en la Bandeja y sus copias para pintar; la base pone `updated_at_domain`.
create or replace function public.web_update_inbox_draft(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  c_allowed constant text[] := array['note', 'amount', 'date', 'account_ref', 'subcategory_ref', 'tag_refs',
    'needs_user_input', 'newly_created_tag_names', 'opt_in_personal_only', 'cached_account_name',
    'cached_subcategory_name', 'cached_category_color_hex', 'cached_subcategory_icon', 'cached_currency_code'];
begin
  perform public.web_personal_write_guard();
  perform public.web_personal_pending_draft(p_sync_id);
  if jsonb_typeof(p_fields) is distinct from 'object'
     or exists (select 1 from jsonb_each(p_fields) e, jsonb_object_keys(e.value) k
                 where jsonb_typeof(e.value) = 'object' and not (k = any (c_allowed))) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if not public.web_personal_ref_ok('accounts', public.web_personal_field(p_fields, 'account_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs'))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'cached_currency_code')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('inbox_drafts', p_sync_id, 'upsert',
           p_fields || jsonb_build_object('updated_at_domain', jsonb_build_object('updated_at_domain', public.web_personal_now())),
           p_row_hlc);
end;
$$;

-- web_approve_inbox_draft(p_draft_id, p_tx_id, p_tx_fields, p_row_hlc): aprobar un borrador. Crea el registro
-- (`p_tx_fields`, mismas reglas que crear uno) y marca el borrador `approved` con su `approved_transaction_ref`, todo en
-- la misma transacción. Como `DraftService` del iPhone (`status = .approved`, `approvedTransaction`, `updatedAt`).
create or replace function public.web_approve_inbox_draft(p_draft_id uuid, p_tx_id uuid, p_tx_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  perform public.web_personal_pending_draft(p_draft_id);
  if p_tx_id is null or public.web_personal_row('tx_items', p_tx_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_check_tx(p_tx_fields, null);
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert', p_tx_fields, p_row_hlc);
  perform public.web_personal_apply('inbox_drafts', p_draft_id, 'upsert', jsonb_build_object(
    'status_raw', jsonb_build_object('status_raw', 'approved'),
    'approved_transaction_ref', jsonb_build_object('approved_transaction_ref', p_tx_id),
    'updated_at_domain', jsonb_build_object('updated_at_domain', public.web_personal_now())), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'draft_id', p_draft_id, 'tx_id', p_tx_id);
end;
$$;

-- web_discard_inbox_draft(p_sync_id, p_row_hlc): descartar un borrador. Queda `rejected` (pasa a Archivados), como
-- `DraftService.reject` del iPhone. No se borra.
create or replace function public.web_discard_inbox_draft(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  perform public.web_personal_pending_draft(p_sync_id);
  return public.web_personal_apply('inbox_drafts', p_sync_id, 'upsert', jsonb_build_object(
    'status_raw', jsonb_build_object('status_raw', 'rejected'),
    'updated_at_domain', jsonb_build_object('updated_at_domain', public.web_personal_now())), p_row_hlc);
end;
$$;

-- ─── Cuentas ───

-- web_upsert_account(p_sync_id, p_fields, p_row_hlc): crear o editar una cuenta. La cuenta del sistema no se toca, y
-- nadie se hace cuenta del sistema. Al crear: nombre y divisa. La cuenta madre, viva y distinta de sí misma.
create or replace function public.web_upsert_account(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
  v_parent jsonb := public.web_personal_field(p_fields, 'parent_account_id');
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('accounts', p_sync_id);
  if public.web_personal_touches(p_fields, array['is_system_account'])
     or coalesce((v_existing ->> 'is_system_account')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if (v_existing is null and not public.web_personal_has_value(p_fields, 'currency_code'))
     or ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
         and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 120))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or (public.web_personal_has_value(p_fields, 'parent_account_id')
         and (lower(v_parent #>> '{}') = p_sync_id::text or not public.web_personal_ref_ok('accounts', v_parent))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('accounts', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_archive_account(p_sync_id, p_archived, p_row_hlc): archivar (o sacar del archivo) una cuenta. No se borra: sus
-- registros siguen apuntando a ella.
create or replace function public.web_archive_account(p_sync_id uuid, p_archived boolean, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_personal_existing('accounts', p_sync_id);
  if v_row is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if p_archived is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if coalesce((v_row ->> 'is_system_account')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('accounts', p_sync_id, 'upsert',
           jsonb_build_object('is_archived', jsonb_build_object('is_archived', p_archived)), p_row_hlc);
end;
$$;

-- ─── Categorías, subcategorías y etiquetas ───

-- web_upsert_category(p_sync_id, p_fields, p_row_hlc): las marcas de sistema y de semilla no se escriben.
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
  if public.web_personal_touches(p_fields, array['is_system', 'is_default_seed']) then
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

-- web_upsert_subcategory(p_sync_id, p_fields, p_row_hlc): cuelga siempre de una categoría viva.
create or replace function public.web_upsert_subcategory(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
  v_cat jsonb := public.web_personal_field(p_fields, 'category_ref');
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('subcategories', p_sync_id);
  if public.web_personal_touches(p_fields, array['is_system', 'is_default_seed']) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 80))
     or (v_existing is null and not public.web_personal_has_value(p_fields, 'category_ref'))
     or (v_cat is not null and (jsonb_typeof(v_cat) = 'null' or not public.web_personal_ref_ok('categories', v_cat))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('subcategories', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_upsert_tag(p_sync_id, p_fields, p_row_hlc).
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
     and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 60) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('tags', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- ─── Presupuestos ───

-- web_upsert_budget(p_sync_id, p_fields, p_row_hlc): al crear, nombre y la unidad `budget` entera con un límite
-- positivo. Las listas del filtro, a filas vivas.
create or replace function public.web_upsert_budget(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
  v_limit jsonb := public.web_personal_field(p_fields, 'limit_amount');
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('budgets', p_sync_id);
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 120))
     or (v_existing is null and not (coalesce(p_fields, '{}'::jsonb) ? 'budget'))
     or (v_limit is not null and (jsonb_typeof(v_limit) = 'null' or (v_limit #>> '{}')::numeric <= 0))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or not public.web_personal_ref_ok('categories', public.web_personal_field(p_fields, 'category_id'))
     or not public.web_personal_refs_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ids'))
     or not public.web_personal_refs_ok('accounts', public.web_personal_field(p_fields, 'account_ids'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('budgets', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_delete_budget(p_sync_id, p_row_hlc).
create or replace function public.web_delete_budget(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  if public.web_personal_existing('budgets', p_sync_id) is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('budgets', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- ─── Metas de ahorro ───

-- web_upsert_savings_goal(p_sync_id, p_fields, p_row_hlc): nombre al crear; objetivo y cuota mensual, no negativos.
create or replace function public.web_upsert_savings_goal(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('savings_goals', p_sync_id);
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 120))
     or (public.web_personal_has_value(p_fields, 'target_amount')
         and (public.web_personal_field(p_fields, 'target_amount') #>> '{}')::numeric < 0)
     or (public.web_personal_has_value(p_fields, 'monthly_amount')
         and (public.web_personal_field(p_fields, 'monthly_amount') #>> '{}')::numeric < 0)
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('savings_goals', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_delete_savings_goal(p_sync_id, p_row_hlc).
create or replace function public.web_delete_savings_goal(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  if public.web_personal_existing('savings_goals', p_sync_id) is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('savings_goals', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- ─── Pagos programados ───

-- web_upsert_scheduled_payment(p_sync_id, p_fields, p_row_hlc): un pago de Grupos (`group_zone_id`) o una venta a una
-- persona del grupo no se tocan desde aquí. Al crear: nombre, la unidad `split` entera (trae el importe), divisa y
-- cuenta viva.
create or replace function public.web_upsert_scheduled_payment(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('scheduled_payments', p_sync_id);
  if public.web_personal_touches(p_fields, array['group_zone_id', 'sale_person_zone_id'])
     or v_existing ->> 'group_zone_id' is not null or v_existing ->> 'sale_person_zone_id' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 120))
     or (v_existing is null and (not (coalesce(p_fields, '{}'::jsonb) ? 'split')
                                 or not public.web_personal_has_value(p_fields, 'currency_code')
                                 or not public.web_personal_has_value(p_fields, 'account_ref')))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or not public.web_personal_ref_ok('accounts', public.web_personal_field(p_fields, 'account_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs')) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('scheduled_payments', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_delete_scheduled_payment(p_sync_id, p_row_hlc).
create or replace function public.web_delete_scheduled_payment(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  v_row := public.web_personal_existing('scheduled_payments', p_sync_id);
  if v_row is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_row ->> 'group_zone_id' is not null or v_row ->> 'sale_person_zone_id' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('scheduled_payments', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

-- Lo común: nadie lo ejecuta desde fuera (lo llaman las funciones de arriba, del mismo dueño).
revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_is_c1(text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_write_guard() from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_row(text, uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_alive(text, uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_hlc_floor(jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_hlc_lift(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_check_fields(text, jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_field(jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_touches(jsonb, text[]) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_has_value(jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_ref_ok(text, jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_refs_ok(text, jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_currency_ok(jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_name_ok(jsonb, integer) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_apply(text, uuid, text, jsonb, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_existing(text, uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_check_tx(jsonb, jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_pending_draft(uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_personal_now() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- Las 17 operaciones: solo `yala_web`.
revoke execute on function public.web_upsert_tx_item(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_tx_item(uuid, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_create_transfer(uuid, uuid, jsonb, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_update_inbox_draft(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_approve_inbox_draft(uuid, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_discard_inbox_draft(uuid, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_account(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_archive_account(uuid, boolean, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_category(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_subcategory(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_tag(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_budget(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_budget(uuid, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_savings_goal(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_savings_goal(uuid, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_scheduled_payment(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_scheduled_payment(uuid, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_upsert_tx_item(uuid, jsonb, text) to yala_web;
grant execute on function public.web_delete_tx_item(uuid, text) to yala_web;
grant execute on function public.web_create_transfer(uuid, uuid, jsonb, uuid, jsonb, text) to yala_web;
grant execute on function public.web_update_inbox_draft(uuid, jsonb, text) to yala_web;
grant execute on function public.web_approve_inbox_draft(uuid, uuid, jsonb, text) to yala_web;
grant execute on function public.web_discard_inbox_draft(uuid, text) to yala_web;
grant execute on function public.web_upsert_account(uuid, jsonb, text) to yala_web;
grant execute on function public.web_archive_account(uuid, boolean, text) to yala_web;
grant execute on function public.web_upsert_category(uuid, jsonb, text) to yala_web;
grant execute on function public.web_upsert_subcategory(uuid, jsonb, text) to yala_web;
grant execute on function public.web_upsert_tag(uuid, jsonb, text) to yala_web;
grant execute on function public.web_upsert_budget(uuid, jsonb, text) to yala_web;
grant execute on function public.web_delete_budget(uuid, text) to yala_web;
grant execute on function public.web_upsert_savings_goal(uuid, jsonb, text) to yala_web;
grant execute on function public.web_delete_savings_goal(uuid, text) to yala_web;
grant execute on function public.web_upsert_scheduled_payment(uuid, jsonb, text) to yala_web;
grant execute on function public.web_delete_scheduled_payment(uuid, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_upsert_tx_item(uuid,jsonb,text)',
    'public.web_delete_tx_item(uuid,text)',
    'public.web_create_transfer(uuid,uuid,jsonb,uuid,jsonb,text)',
    'public.web_update_inbox_draft(uuid,jsonb,text)',
    'public.web_approve_inbox_draft(uuid,uuid,jsonb,text)',
    'public.web_discard_inbox_draft(uuid,text)',
    'public.web_upsert_account(uuid,jsonb,text)',
    'public.web_archive_account(uuid,boolean,text)',
    'public.web_upsert_category(uuid,jsonb,text)',
    'public.web_upsert_subcategory(uuid,jsonb,text)',
    'public.web_upsert_tag(uuid,jsonb,text)',
    'public.web_upsert_budget(uuid,jsonb,text)',
    'public.web_delete_budget(uuid,text)',
    'public.web_upsert_savings_goal(uuid,jsonb,text)',
    'public.web_delete_savings_goal(uuid,text)',
    'public.web_upsert_scheduled_payment(uuid,jsonb,text)',
    'public.web_delete_scheduled_payment(uuid,text)'];
  c_helpers constant text[] := array[
    'public.web_personal_write_guard()', 'public.web_personal_row(text,uuid)', 'public.web_personal_alive(text,uuid)',
    'public.web_personal_check_fields(text,jsonb)', 'public.web_personal_apply(text,uuid,text,jsonb,text)',
    'public.web_personal_existing(text,uuid)', 'public.web_personal_check_tx(jsonb,jsonb)',
    'public.web_personal_pending_draft(uuid)', 'public.web_personal_ref_ok(text,jsonb)',
    'public.web_personal_refs_ok(text,jsonb)'];
  c_tables constant text[] := array['accounts', 'budgets', 'cashflow_lines', 'cashflow_overrides', 'cashflow_plans',
    'categories', 'exchange_rates', 'favorite_payments', 'group_bridge_prefs', 'inbox_drafts', 'merchant_memory',
    'notification_items', 'savings_goals', 'scheduled_payments', 'subcategories', 'tags', 'tx_items', 'user_preferences'];
  v_sig text;
  v_role text;
  v_tbl text;
  v_priv text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web6_01 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef then
      raise exception 'web6_01 verify: % no es SECURITY DEFINER', v_sig;
    end if;
    if v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web6_01 verify: % sin search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web6_01 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web6_01 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  foreach v_sig in array c_helpers loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web6_01 verify: % puede ejecutar la interna %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  -- `yala_web` no escribe ninguna tabla personal a pelo, ni por tabla ni por columna, y el conector sigue de solo lectura.
  foreach v_tbl in array c_tables loop
    if to_regclass('public.' || v_tbl) is null then
      continue;
    end if;
    foreach v_priv in array array['INSERT', 'UPDATE', 'DELETE'] loop
      if has_table_privilege('yala_web', 'public.' || v_tbl, v_priv) then
        raise exception 'web6_01 verify: yala_web tiene % en %', v_priv, v_tbl;
      end if;
      if has_table_privilege('yala_mcp_reader', 'public.' || v_tbl, v_priv) then
        raise exception 'web6_01 verify: yala_mcp_reader tiene % en %', v_priv, v_tbl;
      end if;
    end loop;
    if has_any_column_privilege('yala_web', 'public.' || v_tbl, 'INSERT')
       or has_any_column_privilege('yala_web', 'public.' || v_tbl, 'UPDATE') then
      raise exception 'web6_01 verify: yala_web tiene permiso de columna en %', v_tbl;
    end if;
  end loop;
  -- `apply_delta` directo: solo informa. Si `yala_web` la hereda de PUBLIC no gana nada (es SECURITY INVOKER, y el rol no
  -- tiene USAGE en `auth` ni permisos de escritura en las tablas), y este fichero no toca sus grants.
  if has_function_privilege('yala_web', 'public.apply_delta(text,uuid,text,jsonb,jsonb,text,integer)', 'EXECUTE') then
    raise notice 'web6_01 · yala_web hereda EXECUTE de apply_delta (por PUBLIC); sin permisos de tabla no escribe nada';
  end if;

  raise notice 'web6_01 OK · 17 funciones de escritura personal, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
