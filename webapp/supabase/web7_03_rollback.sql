-- web7_03_rollback (2026-12-18) — marcha atrás de web7_03_preferencias_escritura.sql.
--
-- Quita el EXECUTE de `yala_web` y borra las tres funciones de web7_03. No toca web6_01, web7_01 ni `apply_pref`, ni
-- ninguna fila de `user_preferences`: lo que la web ya guardó se queda, como si lo hubiera escrito otro iPhone.
-- Idempotente: correrla dos veces, o sin web7_03 aplicada, no falla. Sin web7_03, `/api/preferencias/guardar` responde
-- 409 `escritura_apagada` y la web vuelve a enseñar las preferencias en solo lectura.

do $$
begin
  if to_regprocedure('public.web_apply_pref(text,jsonb,text)') is not null
     and exists (select 1 from pg_roles where rolname = 'yala_web') then
    revoke execute on function public.web_apply_pref(text, jsonb, text) from yala_web;
  end if;
end $$;

drop function if exists public.web_apply_pref(text, jsonb, text);
drop function if exists public.web_pref_value_ok(text, text);
drop function if exists public.web_pref_keys();

do $verify$
begin
  if to_regprocedure('public.web_apply_pref(text,jsonb,text)') is not null
     or to_regprocedure('public.web_pref_value_ok(text,text)') is not null
     or to_regprocedure('public.web_pref_keys()') is not null then
    raise exception 'web7_03_rollback verify: queda alguna función de web7_03';
  end if;
  raise notice 'web7_03_rollback OK · sin web_apply_pref; user_preferences intacta';
end $verify$;
