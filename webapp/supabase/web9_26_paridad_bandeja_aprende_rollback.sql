-- web9_26_paridad_bandeja_aprende_rollback (2026-12-30) — marcha atrás de web9_26_paridad_bandeja_aprende.sql.
--
-- Borra la función. No toca ninguna fila: lo aprendido se queda, como si lo hubiera puesto un iPhone. Idempotente. Sin ella, la
-- web guarda los pendientes igual y no aprende.

drop function if exists public.web_learn_choice(uuid, text, text, uuid, text);

do $verify$
begin
  if to_regprocedure('public.web_learn_choice(uuid,text,text,uuid,text)') is not null then
    raise exception 'web9_26_rollback verify: queda la función';
  end if;
  raise notice 'web9_26_rollback OK · la Bandeja de la web ya no aprende';
end $verify$;
