-- web9_01_paridad_bandeja_rollback (2026-12-29) — marcha atrás de web9_01_paridad_bandeja.sql.
--
-- Borra la vista `inbox_draft_links` y las funciones de web9_01. No toca ninguna fila: lo que ya se guardó, unió, separó o
-- eliminó desde la web queda como si lo hubiera hecho un iPhone. La web sigue en pie: esos pendientes vuelven a salir solo
-- para leer y los botones nuevos se esconden. No toca web5_01 ni web6_01. Idempotente.

drop view if exists public.inbox_draft_links;

drop function if exists public.web_edit_linked_draft(uuid, jsonb, text);
drop function if exists public.web_approve_linked_draft(uuid, uuid, jsonb, jsonb, jsonb, text);
drop function if exists public.web_discard_linked_draft(uuid, timestamptz, jsonb, text);
drop function if exists public.web_return_draft(uuid, jsonb, jsonb, text);
drop function if exists public.web_delete_draft(uuid, text);
drop function if exists public.web_join_drafts(uuid, uuid, jsonb, jsonb, jsonb, text);
drop function if exists public.web_separate_draft(uuid, jsonb, jsonb, text);

drop function if exists public.web_inbox_move_payment(jsonb, jsonb, text);
drop function if exists public.web_inbox_check(jsonb, text[]);
drop function if exists public.web_inbox_write(uuid, jsonb, text);
drop function if exists public.web_inbox_tx_alive(jsonb);
drop function if exists public.web_inbox_archived(uuid);
drop function if exists public.web_inbox_pending(uuid);
drop function if exists public.web_inbox_is_group(jsonb);

drop function if exists public.yala_web_union_sin_texto(text);
drop function if exists public.yala_web_registro_de_union(text);
drop function if exists public.yala_web_moneda_del_importe(text);

do $verify$
begin
  if to_regclass('public.inbox_draft_links') is not null
     or exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'public' and (p.proname like 'web\_inbox\_%' or p.proname like '%\_linked\_draft'
                   or p.proname in ('web_return_draft', 'web_delete_draft', 'web_join_drafts', 'web_separate_draft'))) then
    raise exception 'web9_01_rollback verify: queda algo de web9_01';
  end if;
  raise notice 'web9_01_rollback OK';
end $verify$;
