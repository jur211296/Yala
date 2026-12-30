-- web9_24_paridad_cuentas_orden_diseno_rollback (2026-12-30) — marcha atrás de web9_24_paridad_cuentas_orden_diseno.sql.
--
-- Borra sus funciones. No toca ninguna fila: el orden, las cuentas elegidas y los diseños se quedan y el iPhone los sigue respetando.
-- La web los lee igual; al cambiarlos dice que todavía no está disponible. Idempotente.

drop function if exists public.web_set_accounts_order(text, text);
drop function if exists public.web_set_account_money(uuid, boolean, text);
drop function if exists public.web_set_account_design(uuid, jsonb, text);
drop function if exists public.web_account_pref_start(uuid, text, text);
drop function if exists public.web_card_design_ok(jsonb);

do $verify$
begin
  if to_regprocedure('public.web_set_accounts_order(text,text)') is not null
     or to_regprocedure('public.web_set_account_money(uuid,boolean,text)') is not null
     or to_regprocedure('public.web_set_account_design(uuid,jsonb,text)') is not null
     or to_regprocedure('public.web_account_pref_start(uuid,text,text)') is not null
     or to_regprocedure('public.web_card_design_ok(jsonb)') is not null then
    raise exception 'web9_24_rollback verify: queda algo de web9_24';
  end if;
  raise notice 'web9_24_rollback OK';
end $verify$;
