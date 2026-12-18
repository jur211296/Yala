-- Marcha atrás de web7_04_notificaciones_escritura. Deja a la web sin alertas: ni las lee ni las escribe.
--
-- Qué deshace: quita el EXECUTE de `yala_web` en las tres funciones de alertas, las borra junto con sus tres internas y
-- saca `notification_items` de `web_personal_entities()`, dejando el resto de la lista como esté (con o sin los favoritos
-- de web7_01). No toca web6_01 ni web7_01, ni `yala_mcp_reader`. Lo ya escrito por la web se queda: son filas normales,
-- con su HLC y su `server_seq`, que los iPhone ya bajaron. Sin las funciones, las rutas de alertas de la web responden
-- `escritura_apagada` y la hoja lo dice.
-- Idempotente: `drop function if exists`, revoke dentro de un bloque que mira si la función existe, y la lista se
-- reescribe solo si todavía trae la tabla.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'public.web_list_notification_items()',
    'public.web_upsert_notification_item(uuid,jsonb,text)',
    'public.web_delete_notification_item(uuid,text)']
  loop
    if to_regprocedure(v_sig) is not null and exists (select 1 from pg_roles where rolname = 'yala_web') then
      execute format('revoke execute on function %s from yala_web', v_sig);
    end if;
  end loop;
end $$;

drop function if exists public.web_list_notification_items();
drop function if exists public.web_upsert_notification_item(uuid, jsonb, text);
drop function if exists public.web_delete_notification_item(uuid, text);
drop function if exists public.web_notification_text_ok(jsonb, integer);
drop function if exists public.web_notification_int_ok(jsonb, integer, integer);
drop function if exists public.web_notification_weekdays_ok(jsonb);

-- La lista sin `notification_items`. Solo si web6_01 sigue puesta: si ya se quitó, no se resucita.
do $$
declare
  v_list text[];
begin
  if to_regprocedure('public.web_personal_entities()') is not null then
    v_list := public.web_personal_entities();
    if 'notification_items' = any (v_list) then
      execute format(
        'create or replace function public.web_personal_entities() returns text[] language sql immutable '
        'set search_path = public as $body$ select %L::text[] $body$', array_remove(v_list, 'notification_items'));
      revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;
    end if;
  end if;
end $$;

do $verify$
begin
  if exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
               and p.proname in ('web_list_notification_items', 'web_upsert_notification_item', 'web_delete_notification_item',
                                 'web_notification_text_ok', 'web_notification_int_ok', 'web_notification_weekdays_ok')) then
    raise exception 'web7_04_rollback verify: quedó alguna función de web7_04';
  end if;
  if to_regprocedure('public.web_personal_entities()') is not null
     and 'notification_items' = any (public.web_personal_entities()) then
    raise exception 'web7_04_rollback verify: web_personal_entities() sigue con notification_items';
  end if;
  raise notice 'web7_04_rollback OK · la web ya no lee ni escribe alertas';
end $verify$;
