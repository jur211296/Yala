-- web7_05_onboarding_web (2026-12-18, paridad de Yala web con iOS, parte 9 de 9 — staging primero)
--
-- QUÉ GANA LA PERSONA. Alguien que nunca usó Yala en el iPhone entra en la web con Apple o Google y, en vez de «primero
-- activa la nube en el iPhone», crea su cuenta ahí mismo: elige su divisa principal, su primera cuenta (o varias) con
-- su saldo inicial y las categorías de siempre, y entra al Panel listo para apuntar. Si después abre Yala en el iPhone
-- con la misma cuenta, el teléfono ENTRA en ella (la re-entrada de siempre): nunca siembra encima.
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`:
--   1. `web_activate_cloud_account(p_device_id, p_provider)`: activa la cuenta en la nube. Exige el token de la web
--      (`auth.uid()`, `yala_is_web_reader()`, rol `yala_web`) y delega en `public.claim_account` con
--      `kind = 'complete'`, sin migración y sin re-cutover: la misma alta «nacida en la nube» que hace el iPhone.
--      · Sin fila → la crea completa. Fila ligera de Grupos → la promueve (rama de `claim_account`). Ya completa →
--        `existing_stable` (o `created` si es el mismo dispositivo): idempotente, no toca nada.
--      · Cuenta congelada por la vuelta a iCloud (`reverse_frozen_at`) o que volvió a iCloud (`reverted_at`):
--        `yala_account_reverting` ANTES de llamar. Volver a la nube con ella es «Pasar a tu cuenta de Yala» del iPhone.
--      · El dispositivo es `web:<id>` (lo pone el Worker); el proveedor, `apple`, `google` o `email` (staging).
--   2. `web_onboarding_state()`: `{kind, pendiente}`. `pendiente` = la cuenta es completa, la activó la web
--      (`leader_device_id` `web:…`), ningún teléfono entró en ella, no hay ida ni vuelta en curso y está VIRGEN (sin
--      categorías propias, cuentas ni registros vivos). El Worker la pregunta al entrar: quien activó y cerró el
--      navegador antes de terminar vuelve al alta, no a un Panel vacío. Una cuenta nacida en un iPhone nunca es
--      `pendiente` (su líder no es `web:`), aunque su primera subida aún no haya llegado.
--   3. `web_onboarding_seed(p_rows, p_row_hlc)`: termina el alta en UNA transacción, solo si `pendiente` (si no,
--      `{state: 'ya_hecho'}` sin tocar nada: un reintento con la respuesta perdida no siembra dos veces).
--      · `categories` y `subcategories`: la semilla de iOS (`CategorySeed.swift`), con `is_default_seed = true`
--        como la escribe el teléfono. Columnas en lista blanca; nada de `is_system`. Cada subcategoría cuelga de una
--        categoría de este mismo paquete.
--      · `accounts`: de 1 a 5, por `web_upsert_account` (web6_01), con todas sus reglas.
--      · `opening`: el saldo inicial, el registro de ajuste de la app (`balance_adjustment_type = 'initial_balance'`,
--        `InitialBalanceService.setInitialBalance`), que web6_01 no deja escribir: uno como mucho por cuenta, de una
--        cuenta de este paquete, en su divisa, distinto de cero, con las reglas de `web_personal_check_tx`.
--      Todo por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone.
--   La divisa principal NO va aquí: el Worker la guarda antes por `web_apply_pref('defaultCurrencyCode')` (web7_03).
--
-- `yala_web` recibe EXECUTE de las tres y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. La
-- interna (`web_onboarding_virgin`), nadie. Ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01): `yala_not_authorized` (token que no es de la web, proveedor
-- o dispositivo inválidos), `yala_account_reverting`, `yala_conflict` (otro dispositivo está migrando la cuenta),
-- `yala_bad_request` (paquete inválido).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01 y web7_03: primero staging, después producción. No redefine nada de
-- otra parte ni `claim_account`. Guarda: exige `claim_account` de cinco argumentos (g31_01), `web_personal_write_guard`
-- y `web_personal_apply` (web6_01), `yala_is_web_reader` (web3_01) y el rol `yala_web`. Idempotente.
-- Marcha atrás: web7_05_rollback.sql.

do $$
begin
  if to_regprocedure('public.claim_account(text,text,boolean,text,boolean)') is null then
    raise exception 'web7_05: falta public.claim_account de cinco argumentos (g31_01). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_upsert_account(uuid,jsonb,text)') is null then
    raise exception 'web7_05: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.yala_is_web_reader()') is null then
    raise exception 'web7_05: falta public.yala_is_web_reader() (web3_01). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web7_05: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Lo común (interno) ════════════════════════════════════════════════════════════════════════════════════════

-- ¿La cuenta de `p_uid` está como recién nacida? Sin categorías propias, cuentas ni registros VIVOS. Las categorías de
-- sistema de Grupos no cuentan (el iPhone las crea solas y no se eligen al apuntar).
create or replace function public.web_onboarding_virgin(p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select not exists (select 1 from public.categories c where c.user_id = p_uid and not c.deleted and not coalesce(c.is_system, false))
     and not exists (select 1 from public.accounts a where a.user_id = p_uid and not a.deleted)
     and not exists (select 1 from public.tx_items t where t.user_id = p_uid and not t.deleted)
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════

-- web_activate_cloud_account(p_device_id, p_provider): la alta en la nube desde la web. Devuelve `{state, kind}`.
create or replace function public.web_activate_cloud_account(p_device_id text, p_provider text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
  v_frozen timestamptz;
  v_reverted timestamptz;
  v_r jsonb;
begin
  if v_uid is null or not public.yala_is_web_reader()
     or coalesce((select auth.jwt()) ->> 'role', '') <> 'yala_web' then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  if p_device_id is null or p_device_id !~ '^web:[A-Za-z0-9_-]{6,64}$'
     or p_provider is null or p_provider not in ('apple', 'google', 'email') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  select p.reverse_frozen_at, p.reverted_at into v_frozen, v_reverted from public.profiles p where p.id = v_uid;
  if v_frozen is not null or v_reverted is not null then
    raise exception 'yala_account_reverting' using errcode = 'P0001';
  end if;
  v_r := public.claim_account(p_device_id => p_device_id, p_provider => p_provider, p_migration => false,
                              p_kind => 'complete', p_recutover => false);
  if v_r ->> 'state' = 'claiming_in_progress' then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return jsonb_build_object('state', v_r ->> 'state', 'kind', coalesce(v_r ->> 'kind', 'complete'));
end;
$$;

-- web_onboarding_state(): `{kind, pendiente}` de la persona del token. `kind` = 'none' si no tiene fila.
create or replace function public.web_onboarding_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
  v_p public.profiles%rowtype;
begin
  if v_uid is null or not public.yala_is_web_reader()
     or coalesce((select auth.jwt()) ->> 'role', '') <> 'yala_web' then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  select * into v_p from public.profiles p where p.id = v_uid;
  if not found then
    return jsonb_build_object('kind', 'none', 'pendiente', false);
  end if;
  return jsonb_build_object(
    'kind', v_p.kind,
    'pendiente', v_p.kind = 'complete'
      and coalesce(v_p.leader_device_id, '') like 'web:%'
      and v_p.personal_adopted_at is null
      and v_p.migrated_at is null
      and not coalesce(v_p.migration_in_progress, false)
      and not coalesce(v_p.reverse_in_progress, false)
      and v_p.reverse_frozen_at is null
      and public.web_onboarding_virgin(v_uid));
end;
$$;

-- web_onboarding_seed(p_rows, p_row_hlc): la semilla, las cuentas y sus saldos iniciales, de una vez.
--   p_rows = {categories: [{id, fields}], subcategories: [{id, fields}], accounts: [{id, fields}], opening: [{id, fields}]}
--   `fields` anidado por unidad, como el resto de web6_01. Devuelve `{state, categories, subcategories, accounts, opening}`.
create or replace function public.web_onboarding_seed(p_rows jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  c_cat_cols constant text[] := array['name', 'color_hex', 'is_income', 'is_default_seed', 'is_visible', 'sort_order', 'icon_name'];
  c_sub_cols constant text[] := array['name', 'color_hex', 'is_default_seed', 'is_visible', 'sort_order', 'nature_raw_value',
                                      'icon_name', 'category_ref'];
  c_tx_cols constant text[] := array['date', 'local_day', 'amount', 'amount_in_preferred_currency', 'preferred_currency_code',
                                     'exchange_rate', 'is_exchange_rate_provisional', 'currency_code', 'note', 'category_ref',
                                     'subcategory_ref', 'account_ref', 'created_at'];
  v_state jsonb;
  v_item jsonb;
  v_id uuid;
  v_fields jsonb;
  v_cats uuid[] := array[]::uuid[];
  v_accounts uuid[] := array[]::uuid[];
  v_opened uuid[] := array[]::uuid[];
  v_acc uuid;
  v_cur text;
  v_n_sub int := 0;
  v_n_open int := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended('web7_05|seed|' || v_uid::text, 0));
  v_state := public.web_onboarding_state();
  if not coalesce((v_state ->> 'pendiente')::boolean, false) then
    return jsonb_build_object('state', 'ya_hecho');
  end if;
  if jsonb_typeof(p_rows) is distinct from 'object'
     or jsonb_typeof(p_rows -> 'categories') is distinct from 'array'
     or jsonb_typeof(p_rows -> 'subcategories') is distinct from 'array'
     or jsonb_typeof(p_rows -> 'accounts') is distinct from 'array'
     or jsonb_typeof(p_rows -> 'opening') is distinct from 'array'
     or jsonb_array_length(p_rows -> 'categories') not between 1 and 30
     or jsonb_array_length(p_rows -> 'subcategories') > 200
     or jsonb_array_length(p_rows -> 'accounts') not between 1 and 5
     or jsonb_array_length(p_rows -> 'opening') > jsonb_array_length(p_rows -> 'accounts')
     or length(p_rows::text) > 262144 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Una fila del paquete: `{id, fields}` con id uuid y `fields` objeto cuyas columnas están todas en `p_cols`.
  -- (Se comprueba en línea para no abrir otra función con EXECUTE.)
  for v_item in select value from jsonb_array_elements(p_rows -> 'categories') loop
    v_id := public.web_onboarding_row_id(v_item);
    v_fields := v_item -> 'fields';
    if not public.web_onboarding_cols_ok(v_fields, c_cat_cols)
       or not public.web_personal_name_ok(public.web_personal_field(v_fields, 'name'), 80)
       or v_id = any (v_cats) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_existing('categories', v_id);
    perform public.web_personal_apply('categories', v_id, 'upsert', v_fields, p_row_hlc);
    v_cats := array_append(v_cats, v_id);
  end loop;

  for v_item in select value from jsonb_array_elements(p_rows -> 'subcategories') loop
    v_id := public.web_onboarding_row_id(v_item);
    v_fields := v_item -> 'fields';
    if not public.web_onboarding_cols_ok(v_fields, c_sub_cols)
       or not public.web_personal_name_ok(public.web_personal_field(v_fields, 'name'), 80)
       or jsonb_typeof(public.web_personal_field(v_fields, 'category_ref')) is distinct from 'string'
       or (public.web_personal_field(v_fields, 'category_ref') #>> '{}')
          !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or not ((public.web_personal_field(v_fields, 'category_ref') #>> '{}')::uuid = any (v_cats)) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_existing('subcategories', v_id);
    perform public.web_personal_apply('subcategories', v_id, 'upsert', v_fields, p_row_hlc);
    v_n_sub := v_n_sub + 1;
  end loop;

  for v_item in select value from jsonb_array_elements(p_rows -> 'accounts') loop
    v_id := public.web_onboarding_row_id(v_item);
    if v_id = any (v_accounts) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_upsert_account(v_id, v_item -> 'fields', p_row_hlc);
    v_accounts := array_append(v_accounts, v_id);
  end loop;

  for v_item in select value from jsonb_array_elements(p_rows -> 'opening') loop
    v_id := public.web_onboarding_row_id(v_item);
    v_fields := v_item -> 'fields';
    if not public.web_onboarding_cols_ok(v_fields, c_tx_cols)
       or jsonb_typeof(public.web_personal_field(v_fields, 'account_ref')) is distinct from 'string'
       or (public.web_personal_field(v_fields, 'account_ref') #>> '{}')
          !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_acc := (public.web_personal_field(v_fields, 'account_ref') #>> '{}')::uuid;
    select a.currency_code into v_cur from public.accounts a where a.user_id = v_uid and a.sync_id = v_acc and not a.deleted;
    if not (v_acc = any (v_accounts)) or v_acc = any (v_opened)
       or v_cur is null or upper(v_cur) is distinct from upper(public.web_personal_field(v_fields, 'currency_code') #>> '{}')
       or coalesce((public.web_personal_field(v_fields, 'amount') #>> '{}')::numeric, 0) = 0 then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_existing('tx_items', v_id);
    perform public.web_personal_check_tx(v_fields, null);
    perform public.web_personal_apply('tx_items', v_id, 'upsert',
              v_fields || jsonb_build_object('balance_adjustment_type',
                                             jsonb_build_object('balance_adjustment_type', 'initial_balance')),
              p_row_hlc);
    v_opened := array_append(v_opened, v_acc);
    v_n_open := v_n_open + 1;
  end loop;

  return jsonb_build_object('state', 'creada', 'categories', cardinality(v_cats), 'subcategories', v_n_sub,
                            'accounts', cardinality(v_accounts), 'opening', v_n_open);
end;
$$;

-- Internas del paquete (sin EXECUTE para nadie; se crean después porque plpgsql resuelve al ejecutar).
create or replace function public.web_onboarding_row_id(p_item jsonb)
returns uuid
language plpgsql
immutable
set search_path = public
as $$
begin
  if jsonb_typeof(p_item) is distinct from 'object' or jsonb_typeof(p_item -> 'id') is distinct from 'string'
     or (p_item ->> 'id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     or jsonb_typeof(p_item -> 'fields') is distinct from 'object' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return (p_item ->> 'id')::uuid;
end;
$$;

-- ¿Todas las columnas de `p_fields` (anidado por unidad) están en `p_cols`?
create or replace function public.web_onboarding_cols_ok(p_fields jsonb, p_cols text[])
returns boolean
language sql
immutable
set search_path = public
as $$
  select jsonb_typeof(p_fields) = 'object' and p_fields <> '{}'::jsonb
     and not exists (
       select 1 from jsonb_each(p_fields) u
        where jsonb_typeof(u.value) is distinct from 'object'
           or exists (select 1 from jsonb_object_keys(u.value) k where not (k = any (p_cols))))
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_onboarding_virgin(uuid) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_onboarding_row_id(jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_onboarding_cols_ok(jsonb, text[]) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_activate_cloud_account(text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_onboarding_state() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_onboarding_seed(jsonb, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_activate_cloud_account(text, text) to yala_web;
grant execute on function public.web_onboarding_state() to yala_web;
grant execute on function public.web_onboarding_seed(jsonb, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_publicas constant text[] := array['public.web_activate_cloud_account(text,text)', 'public.web_onboarding_state()',
                                      'public.web_onboarding_seed(jsonb,text)'];
  c_internas constant text[] := array['public.web_onboarding_virgin(uuid)', 'public.web_onboarding_row_id(jsonb)',
                                      'public.web_onboarding_cols_ok(jsonb,text[])'];
  v_sig text;
  v_role text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array c_publicas loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web7_05 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef then
      raise exception 'web7_05 verify: % no es SECURITY DEFINER', v_sig;
    end if;
    if v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web7_05 verify: % sin search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web7_05 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_05 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array c_internas loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web7_05 verify: falta %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_05 verify: % puede ejecutar la interna %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  -- La lista blanca de columnas dice que no a lo que no es suyo.
  if public.web_onboarding_cols_ok('{"is_system": {"is_system": true}}'::jsonb, array['name'])
     or public.web_onboarding_cols_ok('{}'::jsonb, array['name'])
     or not public.web_onboarding_cols_ok('{"name": {"name": "Otros"}}'::jsonb, array['name']) then
    raise exception 'web7_05 verify: la lista blanca de columnas no es la esperada';
  end if;

  -- Ni la web ni el conector ganan permisos de tabla con esto.
  if has_table_privilege('yala_web', 'public.profiles', 'INSERT') or has_table_privilege('yala_web', 'public.profiles', 'UPDATE')
     or has_table_privilege('yala_web', 'public.tx_items', 'INSERT') or has_table_privilege('yala_web', 'public.categories', 'INSERT') then
    raise exception 'web7_05 verify: yala_web tiene permisos de tabla que no debe';
  end if;

  raise notice 'web7_05 OK · alta desde la web: activar, estado y semilla, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
