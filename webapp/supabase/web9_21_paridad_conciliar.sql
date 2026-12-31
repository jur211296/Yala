-- web9_21_paridad_conciliar (2026-12-30, YAL-868 — staging primero)
--
-- QUÉ GANA LA PERSONA. Al conciliar una cuenta en Yala web puede dejar en la Bandeja lo que falta («A la Bandeja») y revisarlo
-- después, también lo que aún no tiene categoría, como en el iPhone.
--
-- QUÉ HACE. Dos funciones SECURITY DEFINER, solo para `yala_web`:
--   · `web_statement_draft_ready()`: `{"ready": true}`. La web ofrece el botón solo si existe.
--   · `web_new_statement_draft(p_sync_id, p_cols, p_row_hlc)`: crea un pendiente con origen `bankStatement`, en una cuenta. El id lo
--     pone la página: repetir un envío no lo duplica (`noop`), ni devuelve a pendiente uno que ya se guardó o se descartó.
--
-- LO QUE NO SE PUEDE: otro origen, un pendiente sin cuenta, sin fecha o con importe cero, ni una columna fuera de la lista
-- (`yala_bad_request`); un id que ya es de un pendiente de otro origen (`yala_conflict`).
--
-- `yala_web` recibe EXECUTE de esas dos funciones y nada más. Ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web9_01: primero staging, después producción, antes de desplegar la web. Idempotente. Sin
-- ella la web sigue en pie: no sale «A la Bandeja» y lo demás de conciliar funciona. Marcha atrás:
-- web9_21_paridad_conciliar_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_21: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_inbox_write(uuid,jsonb,text)') is null
     or to_regprocedure('public.web_inbox_check(jsonb,text[])') is null then
    raise exception 'web9_21: falta web9_01 (web_inbox_*). No se toca.';
  end if;
end $$;

create or replace function public.web_statement_draft_ready()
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

create or replace function public.web_new_statement_draft(p_sync_id uuid, p_cols jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.web_personal_write_guard();
  if p_sync_id is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_row := public.web_personal_row('inbox_drafts', p_sync_id);
  if v_row is not null then
    if v_row ->> 'source_type_raw' is distinct from 'bankStatement' then
      raise exception 'yala_conflict' using errcode = 'P0001';
    end if;
    -- Un envío repetido: ya está, aunque entretanto se guardara o se descartara.
    return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', true, 'reason', 'exists');
  end if;
  perform public.web_inbox_check(p_cols, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref', 'tag_refs',
    'source_type_raw', 'evidence', 'confidence_amount', 'confidence_date', 'confidence_merchant', 'confidence_subcategory',
    'needs_user_input']);
  if not (p_cols ?& array['note', 'amount', 'date', 'account_ref', 'source_type_raw'])
     or p_cols ->> 'source_type_raw' is distinct from 'bankStatement'
     or jsonb_typeof(p_cols -> 'date') <> 'string'
     or jsonb_typeof(p_cols -> 'account_ref') <> 'string'
     or coalesce((p_cols ->> 'amount')::numeric, 0) = 0 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform public.web_inbox_write(p_sync_id, p_cols || jsonb_build_object('status_raw', 'pending', 'created_at', public.web_personal_now()), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false);
end;
$$;

revoke execute on function public.web_statement_draft_ready() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_new_statement_draft(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_statement_draft_ready() to yala_web;
grant execute on function public.web_new_statement_draft(uuid, jsonb, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ═══════════════════════════════════════════════════════════════════
do $verify$
declare
  v_sig text;
  v_role text;
  v_secdef boolean;
begin
  foreach v_sig in array array['public.web_statement_draft_ready()', 'public.web_new_statement_draft(uuid,jsonb,text)'] loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_secdef from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_secdef, false) then
      raise exception 'web9_21 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_21 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_21 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  raise notice 'web9_21 OK · la Bandeja desde el estado de cuenta: dos funciones, solo para yala_web';
end $verify$;
