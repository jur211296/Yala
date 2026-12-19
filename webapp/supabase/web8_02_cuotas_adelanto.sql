-- web8_02_cuotas_adelanto (2026-12-18, YAL-598 — staging primero)
--
-- QUÉ GANA LA PERSONA. Desde 2.4 una compra en cuotas con tarjeta se puede adelantar: «Adelantar cuotas» paga ya las
-- ÚLTIMAS N cuotas (prepago con reducción del plazo), el plan termina N meses antes y el interés de esas cuotas se ahorra.
-- El iPhone guarda cuántas van adelantadas en `TransactionItem.installmentPrepaidCount`. Por iCloud viaja en
-- `CD_installmentPrepaidCount`; en Modo Nube, sin esta columna, el otro dispositivo y la web verían el plan entero, sin
-- el adelanto.
--
-- QUÉ HACE.
--   §1 · La columna `tx_items.installment_prepaid_count integer`, NULLABLE y sin default: NULL (o 0) = sin adelanto,
--        como toda fila de antes. **Sin CHECK en la tabla**, por lo mismo que cuotas_2_4 y g41_01: un CHECK rechazaría la
--        fila ENTERA de un teléfono con un valor que este servidor no espera, y `apply_delta` escribe todas las columnas
--        de la fila de una vez. El rango (0…`installment_count`) lo valida la función de §2, que es la escritura de la
--        web, y el iPhone lo acota al leer (`CompraEnCuotasLogic.Terminos`), así que un valor fuera de rango no rompe
--        ningún cálculo.
--   §2 · `web_adelantar_cuotas(p_sync_id, p_prepaid_count, p_row_hlc)`, SECURITY DEFINER y solo para `yala_web`: fija
--        cuántas de las últimas cuotas van adelantadas (el TOTAL acumulado, no las que se suman ahora: reintentar con el
--        mismo número no adelanta dos veces).
--        · el registro es de la persona, está vivo, es una compra en cuotas (`installment_count` puesto), y no es de
--          Grupos, ni una pata de transferencia, ni un ajuste de saldo (el saldo inicial en cuotas no se adelanta);
--        · `p_prepaid_count` en 0…`installment_count`; 0 lo deja en NULL (deshacer el adelanto);
--        · el mismo valor que ya tiene: `ya_estaba`, sin escribir;
--        · escribe por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone.
--        Devuelve `{state: 'adelantado' | 'ya_estaba', sync_id, installment_prepaid_count}`.
--        Qué cuotas quedan por adelantar (la del pago ya facturado no se adelanta) lo calcula quien llama, con los días
--        de corte y de pago de la tarjeta, igual que el iPhone (`CompraEnCuotasLogic.pendientes`): la base solo
--        garantiza el rango.
--
-- LECTURA Y ESCRITURA GENÉRICAS. No hace falta tocarlas: la lectura de la web y del conector va por permisos de TABLA
-- (la columna los hereda; §3 lo comprueba), `web_personal_row` devuelve `to_jsonb(t)` entero y
-- `web_personal_check_fields` (web6_01) acepta cualquier columna que exista en la tabla. Por eso
-- `web_upsert_tx_item` ya acepta y devuelve la columna en cuanto exista. Quitar las cuotas desde la web tiene que
-- mandar también `installment_prepaid_count: null` (lo hace el iPhone en `CompraEnCuotasService.quitar`).
--
-- `yala_web` recibe EXECUTE de la función nueva y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`,
-- ninguno. Ningún permiso de tabla nuevo. El bloque §3 lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01): `yala_not_authorized`, `yala_account_reverting`,
-- `yala_bad_request` (número fuera de rango o nulo), `yala_not_found` (registro que no es suyo o borrado),
-- `yala_not_allowed` (no está en cuotas, es de Grupos, una transferencia o un ajuste de saldo), `yala_conflict` (otro
-- cambio llegó a la vez).
--
-- ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió):
--   1. Esta migración: staging, luego producción. Exige web6_01 (`web_personal_*`) y el rol `yala_web`.
--   2. El Worker del gateway con `manifest_version: 19` (staging, luego producción). Al revés, el Merkle del Worker
--      pediría a PostgREST una columna que la tabla no tiene → 502 en cada verificación de los teléfonos v19.
--   3. La app. Declara la versión que el Worker ANUNCIA (`SyncCapability`): con un Worker v18 no emite ni hashea la
--      columna (la apunta y la sube al llegar la v19), así que puede salir antes que 1-2.
--
-- IDEMPOTENTE: `add column if not exists` y `create or replace`; una columna ya creada con OTRO tipo aborta (§3).
-- Marcha atrás: web8_02_rollback.sql (la columna solo mientras ninguna fila tenga valor en ella).

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_row(text,uuid)') is null
     or to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)') is null then
    raise exception 'web8_02: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web8_02: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · La columna ═══════════════════════════════════════════════════════════════════════════════════════════════

set lock_timeout = '5s';

alter table public.tx_items add column if not exists installment_prepaid_count integer;

comment on column public.tx_items.installment_prepaid_count is
  'Compra en cuotas: cuántas de las ÚLTIMAS cuotas se adelantaron (acumulado, 0…installment_count). NULL = ninguna. web8_02, 2026-12-18.';

reset lock_timeout;

-- ═══ 2 · La función ═══════════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_adelantar_cuotas(p_sync_id uuid, p_prepaid_count integer, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
  v_count integer;
  v_now integer;
  v_new integer;
  v_fields jsonb;
begin
  perform public.web_personal_write_guard();
  if p_sync_id is null or p_prepaid_count is null or p_prepaid_count < 0 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- `web_personal_row` toma el candado de la fila: dos adelantos a la vez sobre la misma compra van en fila india.
  v_row := public.web_personal_row('tx_items', p_sync_id);
  if v_row is null or coalesce((v_row ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_row ->> 'split_expense_id' is not null or v_row ->> 'split_settlement_id' is not null
     or v_row ->> 'split_group_zone_id' is not null or v_row ->> 'transfer_pair_id' is not null
     or v_row ->> 'balance_adjustment_type' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  v_count := (v_row ->> 'installment_count')::integer;
  if v_count is null or v_count < 1 or v_row ->> 'installment_first_due_date' is null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if p_prepaid_count > v_count then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  v_now := coalesce((v_row ->> 'installment_prepaid_count')::integer, 0);
  v_new := nullif(p_prepaid_count, 0);
  if v_now = p_prepaid_count then
    return jsonb_build_object('state', 'ya_estaba', 'sync_id', p_sync_id, 'installment_prepaid_count', v_new);
  end if;

  v_fields := jsonb_build_object('installment_prepaid_count',
                                 jsonb_build_object('installment_prepaid_count', to_jsonb(v_new)));
  perform public.web_personal_check_tx(v_fields, v_row);
  perform public.web_personal_apply('tx_items', p_sync_id, 'upsert', v_fields, p_row_hlc);
  return jsonb_build_object('state', 'adelantado', 'sync_id', p_sync_id, 'installment_prepaid_count', v_new);
end;
$$;

revoke execute on function public.web_adelantar_cuotas(uuid, integer, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_adelantar_cuotas(uuid, integer, text) to yala_web;

-- ═══ 3 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════
do $verify$
declare
  c_sig constant text := 'public.web_adelantar_cuotas(uuid,integer,text)';
  v_type text;
  v_nullable text;
  v_default text;
  v_role text;
  v_secdef boolean;
  v_config text[];
begin
  -- La columna: entera, nullable, sin default y sin CHECK propio.
  select data_type, is_nullable, column_default into v_type, v_nullable, v_default
    from information_schema.columns
   where table_schema = 'public' and table_name = 'tx_items' and column_name = 'installment_prepaid_count';
  if v_type is distinct from 'integer' then
    raise exception 'web8_02 verify: tx_items.installment_prepaid_count existe con tipo % (se esperaba integer)', v_type;
  end if;
  if v_nullable <> 'YES' or v_default is not null then
    raise exception 'web8_02 verify: tx_items.installment_prepaid_count no es nullable o tiene default';
  end if;
  if exists (select 1 from pg_constraint c
              where c.conrelid = 'public.tx_items'::regclass and c.contype = 'c'
                and pg_get_constraintdef(c.oid) ilike '%installment_prepaid_count%') then
    raise exception 'web8_02 verify: hay un CHECK sobre installment_prepaid_count (rechazaría la fila entera de un teléfono)';
  end if;

  -- El canal del iPhone escribe y lee la columna con los permisos de tabla heredados.
  if not has_column_privilege('authenticated', 'public.tx_items', 'installment_prepaid_count', 'SELECT')
     or not has_column_privilege('authenticated', 'public.tx_items', 'installment_prepaid_count', 'INSERT')
     or not has_column_privilege('authenticated', 'public.tx_items', 'installment_prepaid_count', 'UPDATE') then
    raise exception 'web8_02 verify: authenticated no hereda SELECT/INSERT/UPDATE en tx_items.installment_prepaid_count';
  end if;
  raise notice 'web8_02 · yala_web lee tx_items.installment_prepaid_count: %',
    has_column_privilege('yala_web', 'public.tx_items', 'installment_prepaid_count', 'SELECT');
  if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise notice 'web8_02 · yala_mcp_reader lee tx_items.installment_prepaid_count: %',
      has_column_privilege('yala_mcp_reader', 'public.tx_items', 'installment_prepaid_count', 'SELECT');
  end if;

  -- La función: SECURITY DEFINER, search_path fijo, solo para yala_web.
  if to_regprocedure(c_sig) is null then
    raise exception 'web8_02 verify: falta %', c_sig;
  end if;
  select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(c_sig);
  if not v_secdef then
    raise exception 'web8_02 verify: % no es SECURITY DEFINER', c_sig;
  end if;
  if v_config is null or not ('search_path=public' = any (v_config)) then
    raise exception 'web8_02 verify: % sin search_path=public', c_sig;
  end if;
  if not has_function_privilege('yala_web', c_sig, 'EXECUTE') then
    raise exception 'web8_02 verify: yala_web no puede ejecutar %', c_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if exists (select 1 from pg_roles where rolname = v_role) and has_function_privilege(v_role, c_sig, 'EXECUTE') then
      raise exception 'web8_02 verify: % puede ejecutar %', v_role, c_sig;
    end if;
  end loop;

  -- La web no gana permisos de tabla con esto.
  if has_table_privilege('yala_web', 'public.tx_items', 'INSERT') or has_table_privilege('yala_web', 'public.tx_items', 'UPDATE') then
    raise exception 'web8_02 verify: yala_web tiene permisos de tabla que no debe';
  end if;

  raise notice 'web8_02 OK · tx_items.installment_prepaid_count (nullable, sin CHECK) y web_adelantar_cuotas solo para yala_web';
end $verify$;
