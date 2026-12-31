-- web9_29_paridad_panel_cifra_rollback (2026-12-30) — marcha atrás de web9_29_paridad_panel_cifra.sql.
--
-- Borra su función. No toca ninguna fila: lo elegido se queda y el iPhone y la web lo siguen respetando; al cambiarlo, la web dice que
-- todavía no está disponible. Idempotente.

drop function if exists public.web_set_panel_pref(text, text, text);

do $verify$
begin
  if to_regprocedure('public.web_set_panel_pref(text,text,text)') is not null then
    raise exception 'web9_29_rollback verify: queda algo de web9_29';
  end if;
  raise notice 'web9_29_rollback OK';
end $verify$;
