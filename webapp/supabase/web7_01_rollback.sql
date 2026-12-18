-- Marcha atrás de web7_01_favoritos_escritura. Deja a la web sin favoritos: ni los lee ni los escribe.
--
-- Qué deshace: quita el EXECUTE de `yala_web` en las tres funciones de favoritos, las borra y devuelve
-- `web_personal_entities()` a las nueve tablas de web6_01. No toca web6_01 ni sus 17 funciones, ni `yala_mcp_reader`.
-- Lo ya escrito por la web se queda: son filas normales, con su HLC y su `server_seq`, que los iPhone ya bajaron.
-- Sin las funciones, las rutas de favoritos de la web responden `escritura_apagada` y la hoja lo dice.
-- Idempotente: `drop function if exists`, revoke dentro de un bloque que mira si la función existe, y `create or replace`.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'public.web_list_favorite_payments()',
    'public.web_upsert_favorite_payment(uuid,jsonb,text)',
    'public.web_delete_favorite_payment(uuid,text)']
  loop
    if to_regprocedure(v_sig) is not null and exists (select 1 from pg_roles where rolname = 'yala_web') then
      execute format('revoke execute on function %s from yala_web', v_sig);
    end if;
  end loop;
end $$;

drop function if exists public.web_list_favorite_payments();
drop function if exists public.web_upsert_favorite_payment(uuid, jsonb, text);
drop function if exists public.web_delete_favorite_payment(uuid, text);

-- La lista de web6_01, tal cual. Solo si web6_01 sigue puesta: si ya se quitó, no se resucita.
do $$
begin
  if to_regprocedure('public.web_personal_entities()') is not null then
    execute $f$
      create or replace function public.web_personal_entities()
      returns text[]
      language sql
      immutable
      set search_path = public
      as $body$
        select array['tx_items', 'inbox_drafts', 'accounts', 'categories', 'subcategories', 'tags', 'budgets',
                     'savings_goals', 'scheduled_payments']::text[]
      $body$
    $f$;
    revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;
  end if;
end $$;

do $verify$
begin
  if exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
               and p.proname in ('web_list_favorite_payments', 'web_upsert_favorite_payment', 'web_delete_favorite_payment')) then
    raise exception 'web7_01_rollback verify: quedó alguna función de web7_01';
  end if;
  if to_regprocedure('public.web_personal_entities()') is not null
     and 'favorite_payments' = any (public.web_personal_entities()) then
    raise exception 'web7_01_rollback verify: web_personal_entities() sigue con favorite_payments';
  end if;
  raise notice 'web7_01_rollback OK · la web ya no lee ni escribe favoritos';
end $verify$;
