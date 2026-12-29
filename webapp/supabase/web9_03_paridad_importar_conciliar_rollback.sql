-- web9_03_paridad_importar_conciliar_rollback (2026-12-29) — marcha atrás de web9_03_paridad_importar_conciliar.sql.
--
-- Borra las cuatro funciones y saca `merchant_memory` de `web_personal_entities()` sin tocar las demás tablas de la lista. No
-- toca ninguna fila: los ajustes importados y los comercios aprendidos siguen ahí, como si los hubiera puesto un iPhone.
-- Idempotente. Sin web9_03, la web deja fuera los ajustes de un archivo y lo dice, y concilia sin aprender nombres.

drop function if exists public.web_import_special_ready();
drop function if exists public.web_import_special(uuid, text, jsonb, text);
drop function if exists public.web_merchant_memory();
drop function if exists public.web_learn_merchants(jsonb, text);

do $$
begin
  if to_regprocedure('public.web_personal_entities()') is not null and 'merchant_memory' = any (public.web_personal_entities()) then
    execute format(
      'create or replace function public.web_personal_entities() returns text[] language sql immutable set search_path = public as $f$ select %L::text[] $f$',
      array_remove(public.web_personal_entities(), 'merchant_memory'));
  end if;
end $$;

do $verify$
begin
  if to_regprocedure('public.web_import_special_ready()') is not null
     or to_regprocedure('public.web_import_special(uuid,text,jsonb,text)') is not null
     or to_regprocedure('public.web_merchant_memory()') is not null
     or to_regprocedure('public.web_learn_merchants(jsonb,text)') is not null then
    raise exception 'web9_03_rollback verify: queda alguna función';
  end if;
  raise notice 'web9_03_rollback OK · sin ajustes al importar ni memoria de comercios desde la web';
end $verify$;
