-- web9_12_paridad_pagos (2026-12-30, YAL-851 — staging primero)
--
-- QUÉ GANA LA PERSONA. Crea en Yala web un pago que vence hoy y su pendiente aparece al momento en la Bandeja, sin esperar a que
-- se abra el iPhone. Lo mismo al deshacer un salto de una fecha que ya llegó.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`:
--   · `web_new_payment_draft(p_sync_id, p_payment_id, p_cols, p_row_hlc)`: crea el pendiente de un pago planificado, como
--     `ScheduledPaymentDraftService.createDraft` de la app. Si el pago ya tiene uno pendiente no crea otro: contesta `noop`.
--
-- LO QUE NO SE PUEDE: un pago de Grupos, de una venta a una persona de un grupo o en pausa (`yala_not_allowed`); un importe con
-- el signo contrario al del pago, otra fuente que la de un pago o una columna fuera de la lista (`yala_bad_request`).
--
-- `yala_web` recibe EXECUTE de esa función y nada más. Ningún permiso de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web9_01: primero staging, después producción, antes de desplegar la web. Idempotente. Sin
-- ella la web sigue en pie: el pago se guarda igual y su pendiente lo crea el iPhone al abrirse. Marcha atrás:
-- web9_12_paridad_pagos_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_12: falta web6_01 (web_personal_*). No se toca.';
  end if;
  if to_regprocedure('public.web_inbox_write(uuid,jsonb,text)') is null
     or to_regprocedure('public.web_inbox_check(jsonb,text[])') is null then
    raise exception 'web9_12: falta web9_01 (web_inbox_*). No se toca.';
  end if;
end $$;

create or replace function public.web_new_payment_draft(p_sync_id uuid, p_payment_id uuid, p_cols jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_pay jsonb;
begin
  if p_sync_id is null or p_payment_id is null or public.web_personal_row('inbox_drafts', p_sync_id) is not null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- Con su candado: dos pestañas que guardan a la vez no dejan dos pendientes.
  v_pay := public.web_personal_row('scheduled_payments', p_payment_id);
  if v_pay is null or coalesce((v_pay ->> 'deleted')::boolean, false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_pay ->> 'group_zone_id' is not null or v_pay ->> 'sale_person_zone_id' is not null
     or not coalesce((v_pay ->> 'is_active')::boolean, true) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform public.web_inbox_check(p_cols, array['note', 'amount', 'date', 'account_ref', 'subcategory_ref', 'tag_refs',
    'source_type_raw', 'evidence', 'confidence_amount', 'confidence_date', 'confidence_merchant', 'confidence_subcategory',
    'needs_user_input']);
  if not (p_cols ?& array['note', 'amount', 'date', 'source_type_raw'])
     or coalesce(p_cols ->> 'source_type_raw', '') not in ('scheduledPayment', 'subscription')
     or jsonb_typeof(p_cols -> 'date') <> 'string'
     or coalesce((p_cols ->> 'amount')::numeric, 0) = 0
     or ((p_cols ->> 'amount')::numeric > 0) is distinct from (coalesce(v_pay ->> 'transaction_type', 'expense') = 'income') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.inbox_drafts d
              where d.user_id = v_uid and not d.deleted and d.status_raw = 'pending' and d.source_scheduled_payment_ref = p_payment_id) then
    return jsonb_build_object('op', 'upsert', 'noop', true, 'reason', 'exists');
  end if;
  perform public.web_inbox_write(p_sync_id, p_cols || jsonb_build_object(
    'status_raw', 'pending', 'source_scheduled_payment_ref', p_payment_id, 'created_at', public.web_personal_now()), p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'sync_id', p_sync_id, 'noop', false);
end;
$$;

revoke execute on function public.web_new_payment_draft(uuid, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_new_payment_draft(uuid, uuid, jsonb, text) to yala_web;

-- ═══ Verificación: aborta si algo no es lo esperado ═══════════════════════════════════════════════════════════════════
do $verify$
declare
  c_sig constant text := 'public.web_new_payment_draft(uuid,uuid,jsonb,text)';
  v_role text;
  v_secdef boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_secdef from pg_proc p where p.oid = to_regprocedure(c_sig);
  if not coalesce(v_secdef, false) then
    raise exception 'web9_12 verify: % falta o no es SECURITY DEFINER con search_path fijo', c_sig;
  end if;
  if not has_function_privilege('yala_web', c_sig, 'EXECUTE') then
    raise exception 'web9_12 verify: yala_web no puede ejecutar %', c_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, c_sig, 'EXECUTE') then
      raise exception 'web9_12 verify: % puede ejecutar %', v_role, c_sig;
    end if;
  end loop;
  raise notice 'web9_12 OK · el pendiente de un pago: una función, solo para yala_web';
end $verify$;
