-- Marcha atrás de web7_02_grupos_gestion. Deja a la web como estaba con web3_02: añade gastos y pagos e invita, y nada
-- más (ni crea, ni edita, ni borra, ni gestiona miembros).
--
-- Qué deshace: quita el EXECUTE de `yala_web` en las once funciones de web7_02 y las borra, con sus tres internas. No toca
-- web3_02 (el rol, el hook ni sus funciones), las RPCs de la app ni `yala_mcp_reader`. Lo ya escrito por la web se queda:
-- son filas normales, con su HLC y su `server_seq`, que los iPhone ya bajaron. Sin las funciones, las rutas nuevas de la
-- web responden `escritura_apagada` (el gateway lee el 404 de PostgREST) y la página lo dice.
-- Idempotente: revoke dentro de un bloque que mira si la función existe, y `drop function if exists`.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'public.web_create_group(text,text,text,text,text,text,text)',
    'public.web_update_group(text,jsonb,jsonb,text,text)',
    'public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)',
    'public.web_delete_group_expense(text,uuid,text)',
    'public.web_delete_group_settlement(text,uuid,text)',
    'public.web_approve_group_member(text,text)',
    'public.web_remove_group_member(text,text)',
    'public.web_leave_group(text)',
    'public.web_update_group_member_name(text,text,text)',
    'public.web_list_group_invites(text)',
    'public.web_revoke_group_invite(text,text)']
  loop
    if to_regprocedure(v_sig) is not null and exists (select 1 from pg_roles where rolname = 'yala_web') then
      execute format('revoke execute on function %s from yala_web', v_sig);
    end if;
  end loop;
end $$;

drop function if exists public.web_create_group(text, text, text, text, text, text, text);
drop function if exists public.web_update_group(text, jsonb, jsonb, text, text);
drop function if exists public.web_update_group_expense(text, uuid, jsonb, jsonb, jsonb, text, text);
drop function if exists public.web_delete_group_expense(text, uuid, text);
drop function if exists public.web_delete_group_settlement(text, uuid, text);
drop function if exists public.web_approve_group_member(text, text);
drop function if exists public.web_remove_group_member(text, text);
drop function if exists public.web_leave_group(text);
drop function if exists public.web_update_group_member_name(text, text, text);
drop function if exists public.web_list_group_invites(text);
drop function if exists public.web_revoke_group_invite(text, text);
-- Las internas, después de las que las usan.
drop function if exists public.web_group_caller_ref(text, text);
drop function if exists public.web_group_apply_or_conflict(text, text, uuid, text, jsonb, jsonb, text, text);
drop function if exists public.web_group_caller_guard();

do $verify$
begin
  if exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
               and p.proname in ('web_create_group', 'web_update_group', 'web_update_group_expense', 'web_delete_group_expense',
                                 'web_delete_group_settlement', 'web_approve_group_member', 'web_remove_group_member',
                                 'web_leave_group', 'web_update_group_member_name', 'web_list_group_invites',
                                 'web_revoke_group_invite', 'web_group_caller_ref', 'web_group_apply_or_conflict',
                                 'web_group_caller_guard')) then
    raise exception 'web7_02_rollback verify: quedó alguna función de web7_02';
  end if;
  if to_regprocedure('public.web_add_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)') is null
     and exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web7_02_rollback verify: web3_02 ya no está entero (falta web_add_group_expense)';
  end if;
  raise notice 'web7_02_rollback OK · la web vuelve a solo añadir en Grupos (web3_02)';
end $verify$;
