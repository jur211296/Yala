-- web9_26_paridad_bandeja_aprende (2026-12-30, YAL-877 — staging primero)
--
-- QUÉ GANA LA PERSONA. Al guardar un pendiente de la Bandeja en la web, Yala aprende la categoría de ese comercio. Si la
-- corriges, el iPhone propone la nueva la próxima vez, como cuando la corriges allí.
--
-- QUÉ HACE. Una función SECURITY DEFINER solo para `yala_web`, con `web_personal_write_guard()` lo primero, que escribe por
-- `web_personal_apply` → `apply_delta` (mismos relojes y `server_seq` que el iPhone):
--   · `web_learn_choice(p_id, p_nombre, p_crudo, p_subcategoria, p_row_hlc)`, como `MerchantMemoryService.updateMemory`:
--       - el comercio ya está con esa subcategoría: suma una aprobación;
--       - ya está con otra: suma una corrección y pasa a la elegida;
--       - no está: lo crea con el id `p_id`.
--     En los tres guarda cómo venía escrito si es nuevo. Devuelve `{"estado": "aprendido" | "corregido" | "creado"}`.
-- La de web9_03 (`web_learn_merchants`) no cambia: al conciliar nunca se corrige una subcategoría.
--
-- `yala_web` recibe EXECUTE de esta y nada más. Ningún permiso de tabla. El bloque final lo comprueba y aborta si no.
--
-- PRODUCCIÓN. La aplica Dan: primero staging, después producción. Guarda: exige web6_01 y web9_03. Idempotente. Sin ella, la web
-- guarda igual y no aprende. Marcha atrás: web9_26_paridad_bandeja_aprende_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_row(text,uuid)') is null
     or to_regprocedure('public.web_personal_alive(text,uuid)') is null
     or to_regprocedure('public.web_personal_now()') is null then
    raise exception 'web9_26: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_learn_merchants(jsonb,text)') is null
     or not ('merchant_memory' = any (public.web_personal_entities())) then
    raise exception 'web9_26: falta web9_03 (memoria de comercios). No se toca.';
  end if;
end $$;

create or replace function public.web_learn_choice(p_id uuid, p_nombre text, p_crudo text, p_subcategoria uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_nombre text := btrim(coalesce(p_nombre, ''));
  v_crudo text := btrim(coalesce(p_crudo, ''));
  v_fila public.merchant_memory%rowtype;
  v_igual boolean;
  v_ahora jsonb := jsonb_build_object('last_approved_at', jsonb_build_object('last_approved_at', public.web_personal_now()));
begin
  if p_id is null or p_subcategoria is null or length(v_nombre) not between 1 and 200 or length(v_crudo) not between 1 and 200
     or not public.web_personal_alive('subcategories', p_subcategoria) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- El mismo candado que web9_03: conciliar y guardar a la vez no dejan dos memorias del mismo comercio.
  perform pg_advisory_xact_lock(hashtextextended('web9_03|memoria|' || v_uid::text, 0));
  select * into v_fila from public.merchant_memory t
   where t.user_id = v_uid and t.deleted = false and t.merchant_canonical = v_nombre
   order by t.last_approved_at desc nulls last, t.sync_id
   limit 1;
  if not found then
    if public.web_personal_row('merchant_memory', p_id) is not null then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    perform public.web_personal_apply('merchant_memory', p_id, 'upsert',
      v_ahora || jsonb_build_object(
        'merchant_canonical', jsonb_build_object('merchant_canonical', v_nombre),
        'subcategory_ref', jsonb_build_object('subcategory_ref', p_subcategoria),
        'count_approved', jsonb_build_object('count_approved', 1),
        'count_corrected', jsonb_build_object('count_corrected', 0),
        'aliases', jsonb_build_object('aliases', jsonb_build_array(v_crudo))),
      p_row_hlc);
    return jsonb_build_object('estado', 'creado');
  end if;
  v_igual := lower(v_fila.subcategory_ref::text) is not distinct from lower(p_subcategoria::text);
  perform public.web_personal_apply('merchant_memory', v_fila.sync_id, 'upsert',
    v_ahora
    || case when v_igual then jsonb_build_object('count_approved', jsonb_build_object('count_approved', coalesce(v_fila.count_approved, 0) + 1))
            else jsonb_build_object(
              'count_corrected', jsonb_build_object('count_corrected', coalesce(v_fila.count_corrected, 0) + 1),
              'subcategory_ref', jsonb_build_object('subcategory_ref', p_subcategoria)) end
    || case when v_crudo = any (coalesce(v_fila.aliases, array[]::text[])) then '{}'::jsonb
            else jsonb_build_object('aliases', jsonb_build_object('aliases', to_jsonb(array_append(coalesce(v_fila.aliases, array[]::text[]), v_crudo)))) end,
    p_row_hlc);
  return jsonb_build_object('estado', case when v_igual then 'aprendido' else 'corregido' end);
end;
$$;

revoke execute on function public.web_learn_choice(uuid, text, text, uuid, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_learn_choice(uuid, text, text, uuid, text) to yala_web;

do $verify$
declare
  c_sig constant text := 'public.web_learn_choice(uuid,text,text,uuid,text)';
  v_role text;
  v_priv text;
  v_secdef boolean;
  v_config text[];
begin
  select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(c_sig);
  if v_secdef is not true or v_config is null or not ('search_path=public' = any (v_config)) then
    raise exception 'web9_26 verify: % no es SECURITY DEFINER con search_path=public', c_sig;
  end if;
  if not has_function_privilege('yala_web', c_sig, 'EXECUTE') then
    raise exception 'web9_26 verify: yala_web no puede ejecutar %', c_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, c_sig, 'EXECUTE') then
      raise exception 'web9_26 verify: % puede ejecutar %', v_role, c_sig;
    end if;
  end loop;
  foreach v_priv in array array['SELECT', 'INSERT', 'UPDATE', 'DELETE'] loop
    if has_table_privilege('yala_web', 'public.merchant_memory', v_priv) then
      raise exception 'web9_26 verify: yala_web tiene % en merchant_memory', v_priv;
    end if;
  end loop;
  raise notice 'web9_26 OK · la Bandeja de la web aprende y corrige la categoría de un comercio';
end $verify$;
