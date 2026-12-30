-- web9_11_paridad_bandeja_grupos_rollback (2026-12-29) — marcha atrás de web9_11_paridad_bandeja_grupos.sql.
--
-- Borra la vista `inbox_group_drafts` y las funciones de web9_11. No toca ninguna fila: lo que ya se guardó desde la web queda
-- como si lo hubiera hecho un iPhone. La web sigue en pie: los pendientes de grupo vuelven a salir solo para leer y dejan de
-- ofrecerse Transferencia y «Compartido». No toca web6_01, web9_01 ni Grupos. Idempotente.

drop view if exists public.inbox_group_drafts;

do $$
declare
  v_sig text;
begin
  for v_sig in select p.oid::regprocedure::text from pg_proc p
                where p.pronamespace = 'public'::regnamespace and p.proname = any (array[
                  'web_draft_group_options', 'web_draft_group_account', 'web_draft_group_link', 'web_draft_group_classify',
                  'web_draft_group_settle', 'web_draft_group_change', 'web_draft_to_transfer', 'web_draft_to_group',
                  'web_draft_group_kind', 'web_draft_group_pending', 'web_draft_group_uuid', 'web_draft_group_legs', 'web_draft_group_expense',
                  'web_draft_group_real', 'web_draft_group_fields', 'web_draft_group_loan', 'web_draft_group_retire',
                  'web_draft_group_currency', 'web_draft_group_target', 'web_draft_group_linkable']) loop
    execute 'drop function ' || v_sig;
  end loop;
end $$;

do $verify$
begin
  if to_regclass('public.inbox_group_drafts') is not null
     or exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
                 and p.proname like 'web\_draft\_%') then
    raise exception 'web9_11_rollback verify: queda algo de web9_11';
  end if;
  raise notice 'web9_11_rollback OK';
end $verify$;
