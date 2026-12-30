-- web9_23_paridad_pagos_grupo (2026-12-30, YAL-872 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web: un pago planificado que se comparte con un grupo (suma solo tu parte), uno con un nombre
-- largo y la foto propia como logo de un pago.
--
-- QUÉ HACE. Tres funciones SECURITY DEFINER, solo para `yala_web`, y un permiso de Storage:
--   · `web_save_payment(p_sync_id, p_fields, p_row_hlc)`: lo de `web_upsert_scheduled_payment` (web6_01) y además `group_zone_id`,
--     de un grupo del que eres miembro activo. Uno compartido es un gasto, con el reparto completo y tu parte entre 0 y el total; en
--     él la cuenta es opcional. El nombre llega a 2000 caracteres (la app no tiene tope).
--   · `web_delete_shared_payment(p_sync_id, p_row_hlc)`: elimina uno compartido con sus pendientes de la Bandeja.
--   · `web_note_shared_payment(p_payment, p_drafts, p_row_hlc)`: con el gasto ya apuntado en el grupo, mueve la próxima fecha y
--     quita el pendiente que lo pedía. Compara lo leído, como web9_01: si el iPhone se adelantó, `yala_conflict`.
--   · Storage: `yala_web` sube fotos a su carpeta de `scheduled-payment-logos`, como la app. Solo crea: no reemplaza.
--   Todo pasa por `web_personal_apply` → `apply_delta`: mismos relojes, `server_seq` y unidades que el iPhone.
--
-- `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguna. Ningún permiso de tabla personal nuevo. El bloque final lo
-- comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*`, como web6_01): `yala_not_authorized`, `yala_account_reverting`, `yala_bad_request`,
-- `yala_not_found`, `yala_not_allowed` (venta, préstamo compartido, grupo ajeno) y `yala_conflict`.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web9_01 y web9_18: primero staging, después producción, antes de desplegar la web. No
-- redefine nada de otra parte. Idempotente. Sin ella, la web sigue: lo que la necesita contesta «aún no está disponible».
-- Marcha atrás: web9_23_paridad_pagos_grupo_rollback.sql.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array['web_personal_write_guard()', 'web_personal_apply(text,uuid,text,jsonb,text)', 'web_personal_row(text,uuid)',
      'web_personal_existing(text,uuid)', 'web_personal_check_tx(jsonb,jsonb)', 'web_personal_field(jsonb,text)', 'web_personal_touches(jsonb,text[])',
      'web_personal_name_ok(jsonb,integer)', 'web_personal_currency_ok(jsonb)', 'web_personal_ref_ok(text,jsonb)', 'web_personal_refs_ok(text,jsonb)',
      'web_inbox_move_payment(jsonb,jsonb,text)', 'is_group_writer(text)'] loop
    if to_regprocedure('public.' || v_sig) is null then
      raise exception 'web9_23: falta % (web6_01, web9_01 o Grupos). No se toca.', v_sig;
    end if;
  end loop;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_23: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Guardar un pago, también compartido ═════════════════════════════════════════════════════════════════════════

create or replace function public.web_save_payment(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_total numeric;
  v_part numeric;
begin
  perform public.web_personal_write_guard();
  v_old := public.web_personal_existing('scheduled_payments', p_sync_id);
  if public.web_personal_touches(p_fields, array['sale_person_zone_id']) or v_old ->> 'sale_person_zone_id' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_fields) is distinct from 'object'
     or ((v_old is null or public.web_personal_touches(p_fields, array['name']))
         and not public.web_personal_name_ok(public.web_personal_field(p_fields, 'name'), 2000))
     or not public.web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))
     or not public.web_personal_ref_ok('accounts', public.web_personal_field(p_fields, 'account_ref'))
     or not public.web_personal_ref_ok('subcategories', public.web_personal_field(p_fields, 'subcategory_ref'))
     or not public.web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs'))
     or exists (select 1 from jsonb_each(p_fields) u where jsonb_typeof(u.value) <> 'object') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Cómo queda la fila: lo guardado con lo que llega encima.
  select coalesce(v_old, '{}'::jsonb) || coalesce(jsonb_object_agg(c.key, c.value), '{}'::jsonb) into v_new
    from jsonb_each(p_fields) u, jsonb_each(u.value) c;
  if v_new ->> 'currency_code' is null or v_new ->> 'amount' is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  if v_new ->> 'group_zone_id' is null then
    if v_new ->> 'account_ref' is null or v_new ->> 'split_total_amount' is not null then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  else
    if not public.is_group_writer(v_new ->> 'group_zone_id') or v_new ->> 'loan_principal' is not null or v_new ->> 'sale_total' is not null then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    if coalesce(v_new ->> 'split_total_amount', '') !~ '^[0-9]{1,13}(\.[0-9]{1,8})?$' or v_new ->> 'amount' !~ '^[0-9]{1,13}(\.[0-9]{1,8})?$' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_total := (v_new ->> 'split_total_amount')::numeric;
    v_part := (v_new ->> 'amount')::numeric;
    if v_total <= 0 or v_part > v_total
       or coalesce(v_new ->> 'transaction_type', '') <> 'expense'
       or not (coalesce(v_new ->> 'split_type', '') = any (array['equal', 'percentage', 'exact', 'shares']))
       or coalesce(v_new ->> 'split_participant_ids_raw', '') !~* '^[0-9a-f-]{36}(,[0-9a-f-]{36})*$'
       or (v_new ->> 'split_type' <> 'equal' and coalesce(v_new ->> 'split_values_raw', '') = '') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end if;
  return public.web_personal_apply('scheduled_payments', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_old is null);
end;
$$;

-- ═══ 2 · Eliminar uno compartido ═══════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_delete_shared_payment(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_row jsonb := public.web_personal_existing('scheduled_payments', p_sync_id);
  v_draft uuid;
begin
  if v_row is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_row ->> 'group_zone_id' is null or v_row ->> 'sale_person_zone_id' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  for v_draft in select d.sync_id from public.inbox_drafts d
                  where d.user_id = v_uid and not d.deleted and d.source_scheduled_payment_ref = p_sync_id
                    and d.source_type_raw = 'groupScheduledExpense' and coalesce(d.status_raw, 'pending') = 'pending'
                    and coalesce(d.join_record_raw, '') = '' loop
    perform public.web_personal_apply('inbox_drafts', v_draft, 'tombstone', null, p_row_hlc);
  end loop;
  return public.web_personal_apply('scheduled_payments', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- ═══ 3 · El gasto ya está en el grupo ══════════════════════════════════════════════════════════════════════════════

-- `p_payment` = {"id", "expect", "set"} como en `web_inbox_move_payment`; `p_drafts`, los pendientes de esa fecha.
create or replace function public.web_note_shared_payment(p_payment jsonb, p_drafts uuid[], p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_row jsonb;
  v_draft uuid;
  v_d jsonb;
begin
  perform public.web_personal_write_guard();
  if coalesce(p_payment ->> 'id', '') !~* '^[0-9a-f-]{36}$' or coalesce(cardinality(p_drafts), 0) > 20 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_id := (p_payment ->> 'id')::uuid;
  v_row := public.web_personal_existing('scheduled_payments', v_id);
  if v_row is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if v_row ->> 'group_zone_id' is null or v_row ->> 'sale_person_zone_id' is not null then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  perform public.web_inbox_move_payment(jsonb_build_object('source_scheduled_payment_ref', v_id), p_payment, p_row_hlc);
  foreach v_draft in array coalesce(p_drafts, array[]::uuid[]) loop
    v_d := public.web_personal_row('inbox_drafts', v_draft);
    -- Uno que el iPhone ya quitó, o unido a otro aviso (dentro lleva una compra por revisar), se deja como está.
    continue when v_d is null or coalesce((v_d ->> 'deleted')::boolean, false) or coalesce(v_d ->> 'status_raw', 'pending') <> 'pending'
      or coalesce(v_d ->> 'join_record_raw', '') <> '';
    if (v_d ->> 'source_scheduled_payment_ref')::uuid is distinct from v_id or v_d ->> 'source_type_raw' is distinct from 'groupScheduledExpense' then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    perform public.web_personal_apply('inbox_drafts', v_draft, 'tombstone', null, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'sync_id', v_id, 'noop', false);
end;
$$;

-- ═══ 4 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

do $grants$
declare
  v_sig text;
begin
  foreach v_sig in array array['web_save_payment(uuid,jsonb,text)', 'web_delete_shared_payment(uuid,text)',
      'web_note_shared_payment(jsonb,uuid[],text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
  end loop;
end $grants$;

-- La foto propia de un pago: `<tu id>/<uuid>.jpg`, y nada más. El tope de tamaño y el tipo los pone el bucket (g32_01).
do $storage$
begin
  if to_regclass('storage.objects') is null
     or not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects'
                     and policyname = 'web_scheduled_payment_logos_select_own') then
    raise notice 'web9_23: sin el bucket de logos o sin web9_18; la web no sube fotos';
    return;
  end if;
  grant insert on storage.objects to yala_web;
  drop policy if exists "web_scheduled_payment_logos_insert_own" on storage.objects;
  create policy "web_scheduled_payment_logos_insert_own" on storage.objects for insert to yala_web
    with check (bucket_id = 'scheduled-payment-logos'
                and name ~ ('^' || (select auth.uid())::text || '/[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}[.]jpg$'));
exception when insufficient_privilege then
  raise warning 'web9_23: sin permiso sobre storage (%). La web no podrá subir la foto de un logo', sqlerrm;
end $storage$;

-- ═══ 5 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_sig text;
  v_role text;
  v_ok boolean;
begin
  foreach v_sig in array array['public.web_save_payment(uuid,jsonb,text)', 'public.web_delete_shared_payment(uuid,text)',
      'public.web_note_shared_payment(jsonb,uuid[],text)'] loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_ok, false) then
      raise exception 'web9_23 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_23 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_23 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  foreach v_sig in array array['tx_items', 'scheduled_payments', 'inbox_drafts'] loop
    if has_table_privilege('yala_web', 'public.' || v_sig, 'INSERT, UPDATE, DELETE') then
      raise exception 'web9_23 verify: yala_web escribe directo en %', v_sig;
    end if;
  end loop;
  raise notice 'web9_23 OK · pagos compartidos y foto del logo';
end $verify$;
