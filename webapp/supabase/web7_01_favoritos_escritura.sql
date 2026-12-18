-- web7_01_favoritos_escritura (2026-12-18, paridad de Yala web con iOS, parte 3 de 9 — staging primero)
--
-- QUÉ GANA LA PERSONA. En la web ve sus favoritos (las plantillas de sus gastos, ingresos y transferencias de siempre),
-- los usa para apuntar en un toque y los crea, edita, ordena y borra; el iPhone los baja en su siguiente `/sync/pull`.
--
-- QUÉ HACE. Sobre web6_01 (el permiso de escritura personal de la web), sin tocar sus 17 funciones:
--   1. `web_personal_entities()` suma `favorite_payments`: así el núcleo de web6_01 (fila con candado, reloj subido por
--      encima de la fila, forma de `p_fields` contra el manifest y `apply_delta`) sirve también para favoritos. Es la
--      ÚNICA función de web6_01 que se redefine; la marcha atrás la deja con sus nueve tablas.
--   2. Tres funciones SECURITY DEFINER, una por operación, con `web_personal_write_guard()` lo primero:
--        · `web_list_favorite_payments()`: los favoritos vivos de la persona, en el orden de la app. Lectura por función
--          porque `yala_mcp_reader` (y por herencia `yala_web`) no tiene SELECT en `favorite_payments` (mcp0_01), y ese
--          rol es el del conector de Claude: no se le dan permisos nuevos.
--        · `web_upsert_favorite_payment(p_sync_id, p_fields, p_row_hlc)`: crea o edita. Valida el dominio de
--          `FavoritePayment` y escribe por `web_personal_apply` → `apply_delta`.
--        · `web_delete_favorite_payment(p_sync_id, p_row_hlc)`: tombstone.
--   3. `yala_web` recibe EXECUTE de esas tres y nada más. `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguna.
--      Ningún permiso de tabla. El bloque final lo comprueba y aborta si algo no es así.
--
-- EL DOMINIO (`Yala/Models/FavoritePayment.swift`, `EntityEmissionMap.favoritePayment`):
--   · nombre obligatorio al crear (hasta 120); tipo `expense`, `income` o `transfer` obligatorio al crear;
--   · monto opcional y positivo; divisa ISO; naturaleza (`need_override`) de las cuatro de la app o null;
--   · cuenta (`account_ref`), destino (`destination_account_ref`), subcategoría y etiquetas: a filas vivas de la persona;
--     el destino no puede ser la misma cuenta que el origen;
--   · nota hasta 500; orden (`display_order`) entero entre 0 y 100000.
--   `favorite_payments` no tiene grupos de coherencia en el manifest (v18): cada columna viaja sola.
--
-- ERRORES: los de web6_01 (P0001 con `yala_*` en `message`; el Worker los traduce).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01: primero staging, después producción. Si alguna vez se vuelve a aplicar
-- web6_01, su `create or replace` deja `web_personal_entities()` sin favoritos: hay que volver a aplicar este fichero.
-- Guarda: exige `web_personal_write_guard()` y `web_personal_apply(...)` (web6_01) y `favorite_payments` con
-- `destination_account_ref` (g24_01). Idempotente. Marcha atrás: web7_01_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null then
    raise exception 'web7_01: falta web6_01 (web_personal_write_guard / web_personal_apply). No se toca.';
  end if;
  if to_regclass('public.favorite_payments') is null then
    raise exception 'web7_01: falta public.favorite_payments. No se toca.';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'favorite_payments' and column_name = 'destination_account_ref') then
    raise exception 'web7_01: falta favorite_payments.destination_account_ref (g24_01). No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web7_01: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Las tablas que la web escribe: las nueve de web6_01 y los favoritos ═══════════════════════════════════════

create or replace function public.web_personal_entities()
returns text[]
language sql
immutable
set search_path = public
as $$
  select array['tx_items', 'inbox_drafts', 'accounts', 'categories', 'subcategories', 'tags', 'budgets',
               'savings_goals', 'scheduled_payments', 'favorite_payments']::text[]
$$;

revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- ═══ 2 · Las operaciones ══════════════════════════════════════════════════════════════════════════════════════════

-- web_list_favorite_payments(): los favoritos vivos de la persona, por `display_order` y fecha de creación, como la
-- lista de la app. La fila entera sin `user_id` ni relojes: el Worker escoge las columnas.
create or replace function public.web_list_favorite_payments()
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
    select jsonb_agg(to_jsonb(f) - 'user_id' - 'field_hlcs' order by f.display_order, f.created_at, f.sync_id)
      from public.favorite_payments f
     where f.user_id = v_uid and f.deleted = false), '[]'::jsonb);
end;
$$;

-- web_upsert_favorite_payment(p_sync_id, p_fields, p_row_hlc): al crear, nombre y tipo. Las referencias, a filas vivas.
create or replace function public.web_upsert_favorite_payment(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
  v_type jsonb;
  v_amount jsonb;
  v_need jsonb;
  v_note jsonb;
  v_order jsonb;
  v_origin text;
  v_dest text;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('favorite_payments', p_sync_id);
  v_type := public.web_personal_field(p_fields, 'transaction_type');
  v_amount := public.web_personal_field(p_fields, 'amount');
  v_need := public.web_personal_field(p_fields, 'need_override');
  v_note := public.web_personal_field(p_fields, 'note');
  v_order := public.web_personal_field(p_fields, 'display_order');
  -- El origen y el destino como quedarían: lo que llega o, si no llega, lo que ya tenía la fila.
  v_origin := case when public.web_personal_touches(p_fields, array['account_ref'])
                   then public.web_personal_field(p_fields, 'account_ref') #>> '{}' else v_existing ->> 'account_ref' end;
  v_dest := case when public.web_personal_touches(p_fields, array['destination_account_ref'])
                 then public.web_personal_field(p_fields, 'destination_account_ref') #>> '{}' else v_existing ->> 'destination_account_ref' end;
  if ((v_existing is null or public.web_personal_touches(p_fields, array['name']))
        and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 120))
     or ((v_existing is null or v_type is not null)
         and coalesce(v_type #>> '{}', '') not in ('expense', 'income', 'transfer'))
     or (public.web_personal_has_value(p_fields, 'amount') and (v_amount #>> '{}')::numeric <= 0)
     or (public.web_personal_has_value(p_fields, 'need_override')
         and (jsonb_typeof(v_need) <> 'string'
              or (v_need #>> '{}') not in ('esencial', 'prioritaria', 'opcional', 'sin_clasificacion')))
     or (public.web_personal_has_value(p_fields, 'note')
         and (jsonb_typeof(v_note) <> 'string' or length(v_note #>> '{}') > 500))
     or (v_order is not null
         and (jsonb_typeof(v_order) <> 'number' or (v_order #>> '{}') !~ '^[0-9]{1,6}$' or (v_order #>> '{}')::integer > 100000))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or not public.web_personal_ref_ok('accounts', public.web_personal_field(p_fields, 'account_ref'))
     or not public.web_personal_ref_ok('accounts', public.web_personal_field(p_fields, 'destination_account_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs'))
     or (v_origin is not null and v_dest is not null and lower(v_origin) = lower(v_dest)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('favorite_payments', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_delete_favorite_payment(p_sync_id, p_row_hlc). Los registros hechos con él no cambian: no lo referencian.
create or replace function public.web_delete_favorite_payment(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_personal_write_guard();
  if public.web_personal_existing('favorite_payments', p_sync_id) is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('favorite_payments', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_list_favorite_payments() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_favorite_payment(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_favorite_payment(uuid, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_list_favorite_payments() to yala_web;
grant execute on function public.web_upsert_favorite_payment(uuid, jsonb, text) to yala_web;
grant execute on function public.web_delete_favorite_payment(uuid, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_list_favorite_payments()',
    'public.web_upsert_favorite_payment(uuid,jsonb,text)',
    'public.web_delete_favorite_payment(uuid,text)'];
  v_sig text;
  v_role text;
  v_priv text;
  v_secdef boolean;
  v_config text[];
begin
  if not ('favorite_payments' = any (public.web_personal_entities())) then
    raise exception 'web7_01 verify: web_personal_entities() no incluye favorite_payments';
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
    if has_function_privilege(v_role, 'public.web_personal_entities()', 'EXECUTE') then
      raise exception 'web7_01 verify: % puede ejecutar la interna web_personal_entities()', v_role;
    end if;
  end loop;

  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web7_01 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef then
      raise exception 'web7_01 verify: % no es SECURITY DEFINER', v_sig;
    end if;
    if v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web7_01 verify: % sin search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web7_01 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_01 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  -- Ni la web ni el conector escriben `favorite_payments` a pelo.
  foreach v_priv in array array['INSERT', 'UPDATE', 'DELETE'] loop
    if has_table_privilege('yala_web', 'public.favorite_payments', v_priv)
       or has_table_privilege('yala_mcp_reader', 'public.favorite_payments', v_priv) then
      raise exception 'web7_01 verify: yala_web o yala_mcp_reader tiene % en favorite_payments', v_priv;
    end if;
  end loop;
  if has_any_column_privilege('yala_web', 'public.favorite_payments', 'INSERT')
     or has_any_column_privilege('yala_web', 'public.favorite_payments', 'UPDATE') then
    raise exception 'web7_01 verify: yala_web tiene permiso de columna en favorite_payments';
  end if;

  raise notice 'web7_01 OK · 3 funciones de favoritos, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
