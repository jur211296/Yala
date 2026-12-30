-- web9_28_paridad_personas (2026-12-30) — YAL-880: añadir una persona sin crear un grupo, y corregir lo de un grupo archivado,
-- desde Yala web.
--
-- QUÉ GANA LA PERSONA. En «Personas» escribe un nombre y ya puede apuntar gastos con ella y mandarle una invitación. Y un gasto mal
-- escrito en un viaje archivado se corrige o se borra. Las dos cosas ya las hace el iPhone.
--
-- QUÉ HACE.
--   · `web_create_person`: delega en `create_person_group` (g38_01), que crea el grupo de dos con el sitio reservado para esa
--     persona. Solo quien entra por la web (`web_group_caller_guard`), solo en un grupo NUEVO y siempre suyo. Un reenvío del mismo
--     id por su dueño es «ya estaba»: no nace una segunda persona.
--   · `web_group_fix_guard`: la puerta de corregir, `web_group_write_guard` (web3_02) sin la condición de archivado. La usan editar
--     un gasto, borrar un gasto, borrar un pago y confirmarlo. Apuntar algo nuevo sigue con la de siempre: archivado no admite nada
--     nuevo. En esas cuatro funciones solo cambia esa línea; el resto queda como esté en la base.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar el gateway y la web. Exige g37_01 y g38_01 (la persona
-- en el servidor) y web7_02. Sin ella la web no se rompe: las dos cosas responden que todavía no se puede y lo demás sigue igual.
-- Idempotente. Marcha atrás: web9_28_paridad_personas_rollback.sql. No abre transacción propia.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'public.web_group_caller_guard()',
    'public.web_group_write_guard(text)',
    'public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)',
    'public.web_delete_group_expense(text,uuid,text)',
    'public.web_delete_group_settlement(text,uuid,text)',
    'public.web_confirm_group_settlement(text,uuid,text)',
    'public.create_person_group(text,text,text,text,text,text,text,text)'] loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_28: falta %. No se toca.', v_sig;
    end if;
  end loop;
end $$;

-- ═══ 1 · Añadir una persona ══════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_create_person(
  p_group_id text,
  p_name text,
  p_currency_code text,
  p_color_hex text,
  p_display_name text,
  p_person_member_key text,
  p_key text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid;
begin
  perform public.web_group_caller_guard();
  v_uid := (select auth.uid());
  if p_group_id is null
     or p_group_id !~ '^SplitGroup-[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$'
     or coalesce(p_currency_code, '') !~ '^[A-Z]{3}$'
     or coalesce(p_color_hex, '') !~ '^#[0-9A-Fa-f]{6}$'
     -- La clave del sitio reservado, como la acuña la app: un uuid en minúsculas que no es ninguna cuenta.
     or coalesce(p_person_member_key, '') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     or exists (select 1 from auth.users u where u.id::text = p_person_member_key) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || p_group_id, 0));
  if exists (select 1 from public.split_groups g where g.group_id = p_group_id) then
    if exists (select 1 from public.split_groups g
                where g.group_id = p_group_id and g.owner_user_id = v_uid and g.is_person and g.deleted = false) then
      return jsonb_build_object('group_id', p_group_id, 'already', true);
    end if;
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.create_person_group(p_group_id, p_name, p_currency_code, 'person.fill', p_color_hex, p_display_name, p_person_member_key, p_key)
         || jsonb_build_object('already', false);
end;
$$;

-- ═══ 2 · Corregir lo que ya tiene un grupo archivado ══════════════════════════════════════════════════════════════════

create or replace function public.web_group_fix_guard(p_group_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select auth.uid()) is null or not public.yala_is_web_reader()
     or p_group_id is null or not public.is_group_writer(p_group_id)
     or not exists (select 1 from public.split_groups g where g.group_id = p_group_id and g.deleted = false) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
end;
$$;
revoke execute on function public.web_group_fix_guard(text) from public, anon, authenticated, yala_mcp_reader, yala_web;

do $puerta$
declare
  c_antes constant text := 'perform public.web_group_write_guard(p_group_id);';
  c_ahora constant text := 'perform public.web_group_fix_guard(p_group_id);';
  v_sig text;
  v_def text;
begin
  foreach v_sig in array array[
    'public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)',
    'public.web_delete_group_expense(text,uuid,text)',
    'public.web_delete_group_settlement(text,uuid,text)',
    'public.web_confirm_group_settlement(text,uuid,text)'] loop
    v_def := pg_get_functiondef(v_sig::regprocedure);
    if position(c_ahora in v_def) = 0 then
      if (length(v_def) - length(replace(v_def, c_antes, ''))) / length(c_antes) <> 1 then
        raise exception 'web9_28: % no tiene la puerta esperada. No se toca.', v_sig;
      end if;
      execute replace(v_def, c_antes, c_ahora);
    end if;
  end loop;
end $puerta$;

do $grants$
declare
  v_sig constant text := 'public.web_create_person(text,text,text,text,text,text,text)';
  v_role text;
begin
  execute 'revoke execute on function ' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
  execute 'grant execute on function ' || v_sig || ' to yala_web';
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, v_sig, 'EXECUTE') then
      raise exception 'web9_28 verify: % puede ejecutar web_create_person', v_role;
    end if;
  end loop;
  if not has_function_privilege('yala_web', v_sig, 'EXECUTE')
     or not exists (select 1 from pg_proc p where p.oid = v_sig::regprocedure and p.prosecdef and array_to_string(p.proconfig, '|') like '%search_path=public%') then
    raise exception 'web9_28 verify: web_create_person sin permiso para yala_web, sin SECURITY DEFINER o sin search_path';
  end if;
  if has_function_privilege('yala_web', 'public.create_person_group(text,text,text,text,text,text,text,text)', 'EXECUTE') then
    raise exception 'web9_28 verify: yala_web ejecuta create_person_group sin pasar por la puerta';
  end if;
  raise notice 'web9_28 OK · añadir una persona y corregir en un grupo archivado';
end $grants$;
