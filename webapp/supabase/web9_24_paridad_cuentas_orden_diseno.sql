-- web9_24_paridad_cuentas_orden_diseno (2026-12-30, YAL-869, cuentas y tarjetas — staging primero)
--
-- QUÉ GANA LA PERSONA. En la web ordena sus cuentas, elige cuáles suman en «Tu dinero hoy» y cambia el diseño de sus tarjetas. Su
-- iPhone lo recibe.
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`, sobre tres preferencias que la app ya sincroniza por `apply_pref`:
--   1. `web_set_accounts_order(p_names, p_hlc)`: `accountsSortOrderNames`, los nombres separados por «|», como `AppPreferences`.
--   2. `web_set_account_money(p_account, p_counts, p_hlc)`: `panelMoneyAccountOverrides`, «ID:1,ID:0». Cambia SOLO esa cuenta;
--      `null` la quita y vuelve a mandar su tipo (`PanelMoneyScopeLogic.setting`).
--   3. `web_set_account_design(p_account, p_design, p_hlc)`: `accountCardDesigns`, el JSON por cuenta de `CardDesignLogic`. Cambia
--      SOLO esa cuenta y conserva lo demás tal cual; `null` la devuelve a su diseño original. Los dígitos son 4 o ninguno: el
--      número de la tarjeta nunca entra aquí.
--   Las dos últimas leen y escriben con la fila de la persona bloqueada: dos pestañas a la vez no se pisan.
--   Van aparte de `web_pref_keys()` a propósito, como web9_18 y web9_22: el orden entre las migraciones da igual.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: lee el orden, las
-- cuentas y los diseños del iPhone, y al cambiarlos dice que todavía no está disponible. Exige web3_02 y web6_01. No redefine nada
-- de nadie. Idempotente. Marcha atrás: web9_24_paridad_cuentas_orden_diseno_rollback.sql.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_24: falta web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_existing(text,uuid)') is null then
    raise exception 'web9_24: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_24: falta apply_pref. No se toca.';
  end if;
end $$;

-- ═══ 1 · El orden ═════════════════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_set_accounts_order(p_names text, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  -- Vacío no: la app no aplica una lista vacía. Un nombre vacío en medio tampoco lo entendería.
  if p_names is null or p_names = '' or length(p_names) > 40000 or p_names ~ '[[:cntrl:]]'
     or p_names ~ '(^\||\|\||\|$)'
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref('accountsSortOrderNames', p_names, p_hlc);
end;
$$;

-- ═══ 2 · Lo que comparten las dos por cuenta ══════════════════════════════════════════════════════════════════════════

-- web_account_pref_start(p_account, p_key, p_hlc): comprueba y bloquea; devuelve lo guardado. Interna.
create or replace function public.web_account_pref_start(p_account uuid, p_key text, p_hlc text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_row jsonb;
begin
  if p_account is null
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- El candado va en el perfil, que siempre está: la preferencia puede no tener fila todavía.
  perform 1 from public.profiles p where p.id = v_uid for update;
  v_row := public.web_personal_existing('accounts', p_account);
  if v_row is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  -- Las de Grupos se eligen en «Tu dinero hoy», como en la app; su tarjeta no se diseña.
  if p_key = 'accountCardDesigns' and coalesce((v_row ->> 'is_system_account')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return coalesce((select u.value from public.user_preferences u where u.user_id = v_uid and u.key = p_key), '');
end;
$$;

-- ═══ 3 · Qué cuentas suman en «Tu dinero hoy» ═════════════════════════════════════════════════════════════════════════

create or replace function public.web_set_account_money(p_account uuid, p_counts boolean, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old text := public.web_account_pref_start(p_account, 'panelMoneyAccountOverrides', p_hlc);
  v_id text := upper(p_account::text);
  v_new text;
begin
  -- Lo que no se entiende se queda fuera, como al leerlo la app. En orden, para que lo mismo dé siempre el mismo texto.
  select coalesce(string_agg(x.id || ':' || x.v, ',' order by x.id), '') into v_new
    from (
      select distinct on (upper(split_part(e, ':', 1))) upper(split_part(e, ':', 1)) as id, split_part(e, ':', 2) as v
        from unnest(string_to_array(v_old, ',')) with ordinality as t(e, n)
       where e ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}:[01]$' and upper(split_part(e, ':', 1)) <> v_id
       order by upper(split_part(e, ':', 1)), n desc
    ) x;
  if p_counts is not null then
    select string_agg(e, ',' order by e) into v_new
      from unnest(array_append(string_to_array(v_new, ','), v_id || ':' || case when p_counts then '1' else '0' end)) as t(e)
     where e <> '';
  end if;
  return public.apply_pref('panelMoneyAccountOverrides', v_new, p_hlc);
end;
$$;

-- ═══ 4 · El diseño de una tarjeta ═════════════════════════════════════════════════════════════════════════════════════

-- web_card_design_ok(p_design): ¿lo entiende `CardDesign` de la app? Pura; interna.
create or replace function public.web_card_design_ok(p_design jsonb)
returns boolean
language plpgsql
immutable
set search_path = public
as $$
declare
  v_k text;
begin
  if jsonb_typeof(p_design) is distinct from 'object' then
    return false;
  end if;
  for v_k in select jsonb_object_keys(p_design) loop
    if v_k not in ('t', 'c', 'p', 'i', 'ch', 'd') then
      return false;
    end if;
  end loop;
  return coalesce(jsonb_typeof(p_design -> 't') = 'string' and (p_design ->> 't') ~ '^[A-Za-z0-9]{1,24}$', false)
     and coalesce(jsonb_typeof(p_design -> 'ch') = 'boolean', false)
     and (not (p_design ? 'c') or (jsonb_typeof(p_design -> 'c') = 'string' and (p_design ->> 'c') ~ '^#[0-9A-F]{6}$'))
     and (not (p_design ? 'p') or (jsonb_typeof(p_design -> 'p') = 'string'
            and (p_design ->> 'p') in ('none', 'grid', 'waves', 'lines', 'dots', 'topographic', 'diamonds')))
     and (not (p_design ? 'i') or (jsonb_typeof(p_design -> 'i') = 'string' and length(p_design ->> 'i') <= 60
            and (p_design ->> 'i') ~ '^[a-z0-9]+(\.[a-z0-9]+)*$'))
     and (not (p_design ? 'd') or (jsonb_typeof(p_design -> 'd') = 'string' and (p_design ->> 'd') ~ '^[0-9]{4}$'));
end;
$$;

create or replace function public.web_set_account_design(p_account uuid, p_design jsonb, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old text;
  v_all jsonb := '{}'::jsonb;
  v_k text;
begin
  if p_design is not null and jsonb_typeof(p_design) <> 'null' and not public.web_card_design_ok(p_design) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_old := public.web_account_pref_start(p_account, 'accountCardDesigns', p_hlc);
  begin
    if v_old <> '' then
      v_all := v_old::jsonb;
    end if;
  exception when others then
    v_all := '{}'::jsonb; -- La app tampoco lo entiende: todas van con su diseño original.
  end;
  if jsonb_typeof(v_all) <> 'object' then
    v_all := '{}'::jsonb;
  end if;
  -- La app escribe el id en mayúsculas; si hubiera otra forma del mismo, se queda una.
  for v_k in select k from jsonb_object_keys(v_all) k where upper(k) = upper(p_account::text) loop
    v_all := v_all - v_k;
  end loop;
  if p_design is not null and jsonb_typeof(p_design) <> 'null' then
    v_all := v_all || jsonb_build_object(upper(p_account::text), p_design);
  end if;
  return public.apply_pref('accountCardDesigns', case when v_all = '{}'::jsonb then '' else v_all::text end, p_hlc);
end;
$$;

-- ═══ 5 · Permisos ═════════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_set_accounts_order(text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_set_account_money(uuid, boolean, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_set_account_design(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_account_pref_start(uuid, text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_card_design_ok(jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;
grant execute on function public.web_set_accounts_order(text, text) to yala_web;
grant execute on function public.web_set_account_money(uuid, boolean, text) to yala_web;
grant execute on function public.web_set_account_design(uuid, jsonb, text) to yala_web;

-- ═══ 6 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_sig text;
  v_role text;
  v_ok boolean;
begin
  foreach v_sig in array array['public.web_set_accounts_order(text,text)', 'public.web_set_account_money(uuid,boolean,text)',
                               'public.web_set_account_design(uuid,jsonb,text)'] loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_ok, false) or not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_24 verify: % falta, no es SECURITY DEFINER o yala_web no puede ejecutarla', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_24 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array array['public.web_account_pref_start(uuid,text,text)', 'public.web_card_design_ok(jsonb)'] loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_24 verify: % puede ejecutar la interna %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  if not public.web_card_design_ok('{"t":"aurora","ch":true,"d":"1256"}'::jsonb)
     or public.web_card_design_ok('{"t":"aurora","ch":true,"d":"4111111111111111"}'::jsonb) then
    raise exception 'web9_24 verify: la validación del diseño no es la esperada';
  end if;
  raise notice 'web9_24 OK · orden, «Tu dinero hoy» y diseño de tarjeta, solo para yala_web';
end $verify$;
