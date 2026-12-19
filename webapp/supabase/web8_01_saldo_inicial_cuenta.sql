-- web8_01_saldo_inicial_cuenta (2026-12-18, YAL-596 — staging primero)
--
-- QUÉ GANA LA PERSONA. Al crear una cuenta en Yala web pone su saldo inicial ahí mismo, como en la app. Hasta aquí la hoja
-- de Nueva cuenta decía «el saldo inicial se pone, por ahora, desde el iPhone»: en la app es un registro de ajuste
-- (`balance_adjustment_type = 'initial_balance'`, `InitialBalanceService.setInitialBalance`) y `web_personal_check_tx`
-- (web6_01) no deja escribir esa columna desde la web.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`:
--   `web_set_initial_balance(p_account_id, p_tx_id, p_fields, p_row_hlc)` escribe el saldo inicial de UNA cuenta con las
--   reglas del alta de la web (`opening` de `web_onboarding_seed`, web7_05):
--   · columnas en la lista blanca de un registro (nada de Grupos, transferencias ni `balance_adjustment_type`: ese lo
--     pone la función), y `account_ref` = `p_account_id`;
--   · la cuenta es de la persona, está viva, no archivada y no es la del sistema (Grupos); el registro va en SU divisa y
--     el monto no es cero; y las reglas de siempre de `web_personal_check_tx`;
--   · una cuenta tiene como mucho UN saldo inicial vivo: si ya tiene otro, `yala_conflict` (cambiarlo es del iPhone).
--   · Reintentar con el mismo `p_tx_id` no duplica: si ese registro ya es el saldo inicial de esa cuenta, `ya_estaba`.
--   Escribe por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone.
--   Devuelve `{state: 'creado' | 'ya_estaba', sync_id}`.
--
-- `yala_web` recibe EXECUTE de esta y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. Ningún
-- permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01): `yala_not_authorized`, `yala_account_reverting`,
-- `yala_bad_request` (paquete inválido, divisa distinta, monto cero), `yala_not_found` (cuenta que no es suya o borrada),
-- `yala_not_allowed` (archivada o del sistema), `yala_conflict` (ya tiene saldo inicial, o el id es de otro registro).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01 y web7_05: primero staging, después producción. No redefine nada de otra
-- parte. Guarda: exige `web_personal_*` (web6_01), `web_onboarding_cols_ok` (web7_05) y el rol `yala_web`. Idempotente.
-- Sin ella, la web crea la cuenta igual y dice que el saldo inicial no se guardó. Marcha atrás: web8_01_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_row(text,uuid)') is null
     or to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)') is null
     or to_regprocedure('public.web_personal_field(jsonb,text)') is null then
    raise exception 'web8_01: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_onboarding_cols_ok(jsonb,text[])') is null then
    raise exception 'web8_01: falta web7_05 (web_onboarding_cols_ok). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web8_01: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · La función ═══════════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_set_initial_balance(p_account_id uuid, p_tx_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  c_tx_cols constant text[] := array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'preferred_currency_code',
                                     'exchange_rate', 'is_exchange_rate_provisional', 'currency_code', 'note', 'category_ref',
                                     'subcategory_ref', 'account_ref', 'created_at'];
  v_ref jsonb;
  v_cur text;
  v_archived boolean;
  v_system boolean;
  v_row jsonb;
begin
  if p_account_id is null or p_tx_id is null or not public.web_onboarding_cols_ok(p_fields, c_tx_cols) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_ref := public.web_personal_field(p_fields, 'account_ref');
  if jsonb_typeof(v_ref) is distinct from 'string' or lower(v_ref #>> '{}') is distinct from p_account_id::text then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Dos peticiones a la vez sobre la misma cuenta van en fila india: no salen dos saldos iniciales.
  perform pg_advisory_xact_lock(hashtextextended('web8_01|saldo|' || v_uid::text || '|' || p_account_id::text, 0));

  select a.currency_code, coalesce(a.is_archived, false), coalesce(a.is_system_account, false)
    into v_cur, v_archived, v_system
    from public.accounts a
   where a.user_id = v_uid and a.sync_id = p_account_id and not a.deleted;
  if not found then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_archived or v_system then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if v_cur is null or upper(v_cur) is distinct from upper(public.web_personal_field(p_fields, 'currency_code') #>> '{}')
     or coalesce((public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric, 0) = 0 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- El mismo id otra vez: si ya es el saldo inicial de esta cuenta, el reintento no hace nada.
  v_row := public.web_personal_row('tx_items', p_tx_id);
  if v_row is not null then
    if not coalesce((v_row ->> 'deleted')::boolean, false)
       and v_row ->> 'balance_adjustment_type' = 'initial_balance'
       and lower(v_row ->> 'account_ref') = p_account_id::text then
      return jsonb_build_object('state', 'ya_estaba', 'sync_id', p_tx_id);
    end if;
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  -- Uno como mucho por cuenta, como `InitialBalanceService`.
  if exists (select 1 from public.tx_items t
              where t.user_id = v_uid and lower(t.account_ref::text) = p_account_id::text
                and t.balance_adjustment_type = 'initial_balance' and not t.deleted) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  perform public.web_personal_check_tx(p_fields, null);
  perform public.web_personal_apply('tx_items', p_tx_id, 'upsert',
            p_fields || jsonb_build_object('balance_adjustment_type',
                                           jsonb_build_object('balance_adjustment_type', 'initial_balance')),
            p_row_hlc);
  return jsonb_build_object('state', 'creado', 'sync_id', p_tx_id);
end;
$$;

-- ═══ 2 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_set_initial_balance(uuid, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_initial_balance(uuid, uuid, jsonb, text) to yala_web;

-- ═══ 3 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_sig constant text := 'public.web_set_initial_balance(uuid,uuid,jsonb,text)';
  v_role text;
  v_secdef boolean;
  v_config text[];
begin
  if to_regprocedure(c_sig) is null then
    raise exception 'web8_01 verify: falta %', c_sig;
  end if;
  select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(c_sig);
  if not v_secdef then
    raise exception 'web8_01 verify: % no es SECURITY DEFINER', c_sig;
  end if;
  if v_config is null or not ('search_path=public' = any (v_config)) then
    raise exception 'web8_01 verify: % sin search_path=public', c_sig;
  end if;
  if not has_function_privilege('yala_web', c_sig, 'EXECUTE') then
    raise exception 'web8_01 verify: yala_web no puede ejecutar %', c_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, c_sig, 'EXECUTE') then
      raise exception 'web8_01 verify: % puede ejecutar %', v_role, c_sig;
    end if;
  end loop;

  -- Ni la web ni el conector ganan permisos de tabla con esto.
  if has_table_privilege('yala_web', 'public.tx_items', 'INSERT') or has_table_privilege('yala_web', 'public.tx_items', 'UPDATE') then
    raise exception 'web8_01 verify: yala_web tiene permisos de tabla que no debe';
  end if;

  raise notice 'web8_01 OK · saldo inicial desde la web: una función, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
