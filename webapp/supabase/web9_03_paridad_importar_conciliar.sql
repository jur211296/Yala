-- web9_03_paridad_importar_conciliar (2026-12-29, YAL-822 — staging primero)
--
-- QUÉ GANA LA PERSONA.
--   · Un archivo exportado por Yala entra en la web con sus ajustes de saldo como ajustes y con las transferencias que
--     vienen sin pareja como transferencias, igual que en el iPhone: el saldo queda bien y no suman a ingresos ni a gastos.
--   · Al conciliar en la web, Yala recuerda cómo escribe el banco cada comercio, como en el iPhone.
--
-- QUÉ HACE. Sobre web6_01, cuatro funciones SECURITY DEFINER solo para `yala_web`, con `web_personal_write_guard()` lo
-- primero, que escriben por `web_personal_apply` → `apply_delta` (mismos relojes y `server_seq` que el iPhone):
--   · `web_import_special_ready()`: `{"ready": true}`. No lee ni escribe nada: le dice a la página que ya puede importar los
--     ajustes. Sin esta función, la web los deja fuera y lo explica.
--   · `web_import_special(p_sync_id, p_type, p_fields, p_row_hlc)`: CREA un registro de tipo `adjustment` o `transfer`
--     (sin pareja). No edita: el mismo id otra vez es `ya_estaba`; el id de otro registro, `yala_conflict`. El tipo lo pone la
--     función, porque `web_personal_check_tx` no deja escribirlo.
--   · `web_merchant_memory()`: los comercios que la persona ya enlazó (`nombre`, `subcategoria`). Por función, porque
--     `yala_mcp_reader` (el rol del conector de Claude, que `yala_web` hereda) no lee `merchant_memory` y así sigue.
--   · `web_learn_merchants(p_items, p_row_hlc)`: hasta 50 `{id, nombre, crudo, subcategoria}`. Como
--     `MerchantMemoryService.updateMemory(wasCorrection: false)`: si el comercio ya está, suma una aprobación y guarda el
--     alias nuevo sin cambiarle la subcategoría; si no está, lo crea. Devuelve `{aprendidos}`.
--
-- `web_personal_entities()` suma `merchant_memory` a las tablas que YA tenga (no reescribe la lista: otras partes la
-- redefinen). Si después se vuelve a aplicar web6_01, web7_01, web7_04 u otra que la redefina, hay que volver a aplicar esta.
--
-- `yala_web` recibe EXECUTE de esas cuatro y nada más. Ningún permiso de tabla. El bloque final lo comprueba y aborta si no.
--
-- PRODUCCIÓN. La aplica Dan: primero staging, después producción. Guarda: exige web6_01, `merchant_memory` y el rol
-- `yala_web`. Idempotente. Marcha atrás: web9_03_paridad_importar_conciliar_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_row(text,uuid)') is null
     or to_regprocedure('public.web_personal_check_tx(jsonb,jsonb)') is null
     or to_regprocedure('public.web_personal_alive(text,uuid)') is null
     or to_regprocedure('public.web_personal_entities()') is null then
    raise exception 'web9_03: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regclass('public.merchant_memory') is null then
    raise exception 'web9_03: falta public.merchant_memory. No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_03: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Las tablas que la web escribe: las que ya hubiera y la memoria de comercios ═════════════════════════════════

do $$
declare
  v_ahora text[] := public.web_personal_entities();
begin
  if not ('merchant_memory' = any (v_ahora)) then
    execute format(
      'create or replace function public.web_personal_entities() returns text[] language sql immutable set search_path = public as $f$ select %L::text[] $f$',
      array_append(v_ahora, 'merchant_memory'));
  end if;
end $$;

revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- ═══ 2 · Las operaciones ══════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_import_special_ready()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  return jsonb_build_object('ready', true);
end;
$$;

create or replace function public.web_import_special(p_sync_id uuid, p_type text, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  if p_sync_id is null or p_type is null or p_type not in ('adjustment', 'transfer') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_row := public.web_personal_row('tx_items', p_sync_id);
  if v_row is not null then
    -- Un lote reintentado: si ya es ese registro, no se hace nada.
    if not coalesce((v_row ->> 'deleted')::boolean, false) and v_row ->> 'balance_adjustment_type' = p_type then
      return jsonb_build_object('state', 'ya_estaba', 'sync_id', p_sync_id);
    end if;
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  perform public.web_personal_check_tx(p_fields, null);
  if coalesce((public.web_personal_field(p_fields, 'amount') #>> '{}')::numeric, 0) = 0 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_personal_apply('tx_items', p_sync_id, 'upsert',
            p_fields || jsonb_build_object('balance_adjustment_type', jsonb_build_object('balance_adjustment_type', p_type)),
            p_row_hlc);
  return jsonb_build_object('state', 'creado', 'sync_id', p_sync_id);
end;
$$;

create or replace function public.web_merchant_memory()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('nombre', m.merchant_canonical, 'subcategoria', m.subcategory_ref))
      from (select t.merchant_canonical, t.subcategory_ref
              from public.merchant_memory t
             where t.user_id = v_uid and t.deleted = false and t.merchant_canonical is not null and t.subcategory_ref is not null
             order by t.last_approved_at desc nulls last, t.sync_id
             limit 2000) m), '[]'::jsonb);
end;
$$;

create or replace function public.web_learn_merchants(p_items jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  c_uuid constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  v_item jsonb;
  v_nombre text;
  v_crudo text;
  v_id uuid;
  v_fila public.merchant_memory%rowtype;
  v_ahora text := public.web_personal_now();
  v_n integer := 0;
begin
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) not between 1 and 50 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Dos peticiones a la vez van en fila: no salen dos memorias del mismo comercio.
  perform pg_advisory_xact_lock(hashtextextended('web9_03|memoria|' || v_uid::text, 0));
  for v_item in select value from jsonb_array_elements(p_items) loop
    v_nombre := btrim(coalesce(v_item ->> 'nombre', ''));
    v_crudo := btrim(coalesce(v_item ->> 'crudo', ''));
    if jsonb_typeof(v_item) is distinct from 'object' or length(v_nombre) not between 1 and 200 or length(v_crudo) not between 1 and 200
       or coalesce(v_item ->> 'id', '') !~* c_uuid or coalesce(v_item ->> 'subcategoria', '') !~* c_uuid
       or not public.web_personal_alive('subcategories', (v_item ->> 'subcategoria')::uuid) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    select * into v_fila from public.merchant_memory t
     where t.user_id = v_uid and t.deleted = false and t.merchant_canonical = v_nombre
     order by t.last_approved_at desc nulls last, t.sync_id
     limit 1;
    if found then
      perform public.web_personal_apply('merchant_memory', v_fila.sync_id, 'upsert',
        jsonb_build_object(
          'count_approved', jsonb_build_object('count_approved', coalesce(v_fila.count_approved, 0) + 1),
          'last_approved_at', jsonb_build_object('last_approved_at', v_ahora))
        || case when v_crudo = any (coalesce(v_fila.aliases, array[]::text[])) then '{}'::jsonb
                else jsonb_build_object('aliases', jsonb_build_object('aliases', to_jsonb(array_append(coalesce(v_fila.aliases, array[]::text[]), v_crudo)))) end,
        p_row_hlc);
    else
      v_id := (v_item ->> 'id')::uuid;
      if public.web_personal_row('merchant_memory', v_id) is not null then
        raise exception 'yala_conflict' using errcode = 'P0001';
      end if;
      perform public.web_personal_apply('merchant_memory', v_id, 'upsert',
        jsonb_build_object(
          'merchant_canonical', jsonb_build_object('merchant_canonical', v_nombre),
          'subcategory_ref', jsonb_build_object('subcategory_ref', lower(v_item ->> 'subcategoria')),
          'count_approved', jsonb_build_object('count_approved', 1),
          'count_corrected', jsonb_build_object('count_corrected', 0),
          'last_approved_at', jsonb_build_object('last_approved_at', v_ahora),
          'aliases', jsonb_build_object('aliases', jsonb_build_array(v_crudo))),
        p_row_hlc);
    end if;
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('aprendidos', v_n);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_import_special_ready() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_import_special(uuid, text, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_merchant_memory() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_learn_merchants(jsonb, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_import_special_ready() to yala_web;
grant execute on function public.web_import_special(uuid, text, jsonb, text) to yala_web;
grant execute on function public.web_merchant_memory() to yala_web;
grant execute on function public.web_learn_merchants(jsonb, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_import_special_ready()',
    'public.web_import_special(uuid,text,jsonb,text)',
    'public.web_merchant_memory()',
    'public.web_learn_merchants(jsonb,text)'];
  v_sig text;
  v_role text;
  v_priv text;
  v_secdef boolean;
  v_config text[];
begin
  if not (array['merchant_memory', 'tx_items', 'subcategories'] <@ public.web_personal_entities()) then
    raise exception 'web9_03 verify: web_personal_entities() no quedó con merchant_memory y las de antes';
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
    if has_function_privilege(v_role, 'public.web_personal_entities()', 'EXECUTE') then
      raise exception 'web9_03 verify: % puede ejecutar la interna web_personal_entities()', v_role;
    end if;
  end loop;
  foreach v_sig in array c_rpcs loop
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if v_secdef is not true then
      raise exception 'web9_03 verify: % no existe o no es SECURITY DEFINER', v_sig;
    end if;
    if v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web9_03 verify: % sin search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_03 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_03 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  -- Ni la web ni el conector leen o escriben la memoria de comercios a pelo.
  foreach v_priv in array array['SELECT', 'INSERT', 'UPDATE', 'DELETE'] loop
    if has_table_privilege('yala_web', 'public.merchant_memory', v_priv)
       or has_table_privilege('yala_mcp_reader', 'public.merchant_memory', v_priv) then
      raise exception 'web9_03 verify: yala_web o yala_mcp_reader tiene % en merchant_memory', v_priv;
    end if;
  end loop;

  raise notice 'web9_03 OK · ajustes al importar y memoria de comercios al conciliar, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
