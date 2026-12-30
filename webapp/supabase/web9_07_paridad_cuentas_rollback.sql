-- web9_07_paridad_cuentas_rollback (2026-12-29) — marcha atrás de web9_07_paridad_cuentas.sql.
--
-- Borra las funciones de web9_07. No toca ninguna fila: lo que ya se corrigió, movió, borró o convirtió desde la web queda
-- como si lo hubiera hecho un iPhone. La web sigue en pie: al editar una cuenta dejan de salir «Tu saldo», «Eliminar cuenta»
-- y el cambio de moneda. No toca web6_01, web7_01 ni web7_05. Idempotente.

drop function if exists public.web_account_contents(uuid);
drop function if exists public.web_correct_balance(uuid, text, uuid, text, jsonb, jsonb, text);
drop function if exists public.web_remove_account(uuid, uuid, text, jsonb, text);
drop function if exists public.web_change_account_currency(uuid, text, text, jsonb, text);

drop function if exists public.web_account_budgets(uuid, jsonb, uuid, uuid, text);
drop function if exists public.web_account_rewrite(uuid, jsonb, text, uuid, jsonb, text);
drop function if exists public.web_account_units(jsonb);
drop function if exists public.web_account_for_write(uuid, uuid, uuid, text);
drop function if exists public.web_account_inventory(uuid, uuid, boolean);
drop function if exists public.web_account_derived_line(text);
drop function if exists public.web_account_pair_key(text);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and (p.proname like 'web\_account\_%'
                or p.proname in ('web_correct_balance', 'web_remove_account', 'web_change_account_currency'))) then
    raise exception 'web9_07_rollback verify: queda algo de web9_07';
  end if;
  raise notice 'web9_07_rollback OK';
end $verify$;
