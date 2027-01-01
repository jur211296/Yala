-- web9_31_paridad_apariencia_rollback (2026-12-31) — marcha atrás de web9_31_paridad_apariencia.sql.
--
-- Borra su función. No toca ninguna fila: lo elegido se queda y el iPhone y la web lo siguen respetando; al cambiarlo, la web dice que
-- todavía no está disponible. Idempotente.

drop function if exists public.web_set_look_pref(text, text, text);

do $verify$
begin
  if to_regprocedure('public.web_set_look_pref(text,text,text)') is not null then
    raise exception 'web9_31_rollback verify: queda algo de web9_31';
  end if;
  raise notice 'web9_31_rollback OK';
end $verify$;
