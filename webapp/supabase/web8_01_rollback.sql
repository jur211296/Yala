-- web8_01_rollback (2026-12-18) — marcha atrás de web8_01_saldo_inicial_cuenta.sql.
--
-- Quita el EXECUTE de `yala_web` y borra `web_set_initial_balance`. No toca ninguna fila: los saldos iniciales que ya se
-- pusieron desde la web siguen ahí, como si los hubiera puesto un iPhone. Idempotente: correrla dos veces, o sin web8_01
-- aplicada, no falla. Sin web8_01, la web crea la cuenta igual y avisa de que el saldo inicial no se guardó.

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'yala_web')
     and to_regprocedure('public.web_set_initial_balance(uuid,uuid,jsonb,text)') is not null then
    revoke execute on function public.web_set_initial_balance(uuid, uuid, jsonb, text) from yala_web;
  end if;
end $$;

drop function if exists public.web_set_initial_balance(uuid, uuid, jsonb, text);

do $verify$
begin
  if to_regprocedure('public.web_set_initial_balance(uuid,uuid,jsonb,text)') is not null then
    raise exception 'web8_01_rollback verify: web_set_initial_balance sigue ahí';
  end if;
  raise notice 'web8_01_rollback OK · sin saldo inicial desde la web';
end $verify$;
