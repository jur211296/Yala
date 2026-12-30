-- web9_20_permiso_yala_ia_rollback (2026-12-30) — marcha atrás de web9_20_permiso_yala_ia.sql.
--
-- Borra su función. No toca ninguna fila: el permiso guardado se queda y la web lo sigue leyendo y respetando; al darlo o quitarlo dice
-- que todavía no se puede guardar. Idempotente.

drop function if exists public.web_set_ai_preferences(jsonb, text);

do $verify$
begin
  if to_regprocedure('public.web_set_ai_preferences(jsonb,text)') is not null then
    raise exception 'web9_20_rollback verify: queda algo de web9_20';
  end if;
  raise notice 'web9_20_rollback OK';
end $verify$;
