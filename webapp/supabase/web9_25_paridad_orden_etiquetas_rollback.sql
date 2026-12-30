-- web9_25_paridad_orden_etiquetas_rollback (2026-12-30) — marcha atrás de web9_25_paridad_orden_etiquetas.sql.
--
-- Borra su función. No toca ninguna fila: el orden guardado se queda y el iPhone lo sigue respetando. La web lo lee igual; al cambiarlo
-- dice que todavía no está disponible. Idempotente.

drop function if exists public.web_set_tags_order(text, text);

do $verify$
begin
  if to_regprocedure('public.web_set_tags_order(text,text)') is not null then
    raise exception 'web9_25_rollback verify: queda algo de web9_25';
  end if;
  raise notice 'web9_25_rollback OK';
end $verify$;
