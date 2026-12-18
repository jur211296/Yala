-- Marcha atrás de web6_01_escritura_personal. Deja a la web otra vez sin escritura directa en las tablas personales.
--
-- Qué deshace: quita el EXECUTE de `yala_web` en las 17 operaciones y borra las 17 y sus funciones internas. No toca el
-- rol `yala_web`, el hook de token ni Grupos (web3_02), ni `yala_mcp_reader`: eso tiene su propia marcha atrás.
-- Lo ya escrito por la web se queda: son filas normales, con su HLC y su `server_seq`, que los iPhone ya bajaron.
-- Antes de aplicarla, apagar la escritura en la web (que sus rutas respondan `escritura_apagada`): con las funciones
-- borradas, PostgREST respondería 404 y la web lo leería como `upstream` (503).
-- Idempotente: `drop function if exists` y revoke dentro de un bloque que mira si la función existe.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'public.web_upsert_tx_item(uuid,jsonb,text)',
    'public.web_delete_tx_item(uuid,text)',
    'public.web_create_transfer(uuid,uuid,jsonb,uuid,jsonb,text)',
    'public.web_update_inbox_draft(uuid,jsonb,text)',
    'public.web_approve_inbox_draft(uuid,uuid,jsonb,text)',
    'public.web_discard_inbox_draft(uuid,text)',
    'public.web_upsert_account(uuid,jsonb,text)',
    'public.web_archive_account(uuid,boolean,text)',
    'public.web_upsert_category(uuid,jsonb,text)',
    'public.web_upsert_subcategory(uuid,jsonb,text)',
    'public.web_upsert_tag(uuid,jsonb,text)',
    'public.web_upsert_budget(uuid,jsonb,text)',
    'public.web_delete_budget(uuid,text)',
    'public.web_upsert_savings_goal(uuid,jsonb,text)',
    'public.web_delete_savings_goal(uuid,text)',
    'public.web_upsert_scheduled_payment(uuid,jsonb,text)',
    'public.web_delete_scheduled_payment(uuid,text)']
  loop
    if to_regprocedure(v_sig) is not null and exists (select 1 from pg_roles where rolname = 'yala_web') then
      execute format('revoke execute on function %s from yala_web', v_sig);
    end if;
  end loop;
end $$;

-- Las 17 operaciones.
drop function if exists public.web_upsert_tx_item(uuid, jsonb, text);
drop function if exists public.web_delete_tx_item(uuid, text);
drop function if exists public.web_create_transfer(uuid, uuid, jsonb, uuid, jsonb, text);
drop function if exists public.web_update_inbox_draft(uuid, jsonb, text);
drop function if exists public.web_approve_inbox_draft(uuid, uuid, jsonb, text);
drop function if exists public.web_discard_inbox_draft(uuid, text);
drop function if exists public.web_upsert_account(uuid, jsonb, text);
drop function if exists public.web_archive_account(uuid, boolean, text);
drop function if exists public.web_upsert_category(uuid, jsonb, text);
drop function if exists public.web_upsert_subcategory(uuid, jsonb, text);
drop function if exists public.web_upsert_tag(uuid, jsonb, text);
drop function if exists public.web_upsert_budget(uuid, jsonb, text);
drop function if exists public.web_delete_budget(uuid, text);
drop function if exists public.web_upsert_savings_goal(uuid, jsonb, text);
drop function if exists public.web_delete_savings_goal(uuid, text);
drop function if exists public.web_upsert_scheduled_payment(uuid, jsonb, text);
drop function if exists public.web_delete_scheduled_payment(uuid, text);

-- Las internas, después de las que las usan.
drop function if exists public.web_personal_pending_draft(uuid);
drop function if exists public.web_personal_check_tx(jsonb, jsonb);
drop function if exists public.web_personal_existing(text, uuid);
drop function if exists public.web_personal_apply(text, uuid, text, jsonb, text);
drop function if exists public.web_personal_check_fields(text, jsonb);
drop function if exists public.web_personal_refs_ok(text, jsonb);
drop function if exists public.web_personal_ref_ok(text, jsonb);
drop function if exists public.web_personal_alive(text, uuid);
drop function if exists public.web_personal_row(text, uuid);
drop function if exists public.web_personal_write_guard();
drop function if exists public.web_personal_hlc_lift(text, text);
drop function if exists public.web_personal_hlc_floor(jsonb);
drop function if exists public.web_personal_has_value(jsonb, text);
drop function if exists public.web_personal_touches(jsonb, text[]);
drop function if exists public.web_personal_field(jsonb, text);
drop function if exists public.web_personal_currency_ok(jsonb);
drop function if exists public.web_personal_name_ok(jsonb, integer);
drop function if exists public.web_personal_now();
drop function if exists public.web_personal_is_c1(text);
drop function if exists public.web_personal_entities();

do $verify$
begin
  if exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
               and (p.proname like 'web\_personal\_%' or p.proname in ('web_upsert_tx_item', 'web_delete_tx_item',
                    'web_create_transfer', 'web_update_inbox_draft', 'web_approve_inbox_draft', 'web_discard_inbox_draft',
                    'web_upsert_account', 'web_archive_account', 'web_upsert_category', 'web_upsert_subcategory',
                    'web_upsert_tag', 'web_upsert_budget', 'web_delete_budget', 'web_upsert_savings_goal',
                    'web_delete_savings_goal', 'web_upsert_scheduled_payment', 'web_delete_scheduled_payment'))) then
    raise exception 'web6_01_rollback verify: quedó alguna función de web6_01';
  end if;
  raise notice 'web6_01_rollback OK · sin escritura directa personal para la web';
end $verify$;
