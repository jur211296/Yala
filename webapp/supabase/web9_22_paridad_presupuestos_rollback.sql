-- web9_22_paridad_presupuestos_rollback (2026-12-30) — marcha atrás de web9_22_paridad_presupuestos.sql.
--
-- Borra su función. No toca ninguna fila: lo encendido o apagado se queda y el iPhone lo sigue respetando; al cambiarlo en la web, dice que
-- se hace en el iPhone. Idempotente.

drop function if exists public.web_set_budget_alerts(boolean, text);

do $verify$
begin
  if to_regprocedure('public.web_set_budget_alerts(boolean,text)') is not null then
    raise exception 'web9_22_rollback verify: queda algo de web9_22';
  end if;
  raise notice 'web9_22_rollback OK';
end $verify$;
