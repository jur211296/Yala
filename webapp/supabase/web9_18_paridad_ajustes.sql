-- web9_18_paridad_ajustes (2026-12-30, YAL-859, Ajustes: monedas secundarias y eliminar la cuenta — staging primero)
--
-- QUÉ GANA LA PERSONA. Puede elegir en la web sus monedas secundarias y eliminar su cuenta sin abrir el iPhone. Quien se dio de alta
-- en la web y no tiene iPhone no podía borrarla por sí mismo.
--
-- QUÉ HACE. Dos funciones SECURITY DEFINER, solo para `yala_web`:
--   1. `web_set_secondary_currencies(p_value, p_hlc)`: guarda `secondaryCurrencies` por `apply_pref`, el mismo LWW del iPhone. El
--      valor es el de la app: "" o una o dos monedas distintas separadas por una coma («USD,EUR»), sin la principal guardada.
--      Va aparte de `web_pref_keys()` a propósito: web9_15 la redefine, y así el orden entre las dos da igual.
--   2. `web_delete_account(p_key)`: elimina la cuenta de la persona del token. En UNA transacción y en el orden del iPhone
--      (`AccountDeletionService`): `groups_forget_user` (sale de sus grupos y su nombre pasa a «Usuario eliminado»; g25_01) y
--      `delete_personal_account` (todo lo personal y la identidad; g12_01). Si algo falla, no se borró nada. `p_key` es la llave
--      de los nombres de Grupos: solo la tiene el gateway, que es quien la llama.
--      · Vale también para una cuenta solo de Grupos, una sin terminar de crear o una que volvió a iCloud: por eso no usa
--        `web_personal_write_guard`, que exige la cuenta completa.
--      · Si un iPhone está llevando o trayendo los datos (`migration_in_progress` o `reverse_in_progress` con señal de hace menos
--        de 60 min, el plazo de `claim_account`), `yala_conflict`: borrar la nube a mitad de una vuelta a iCloud perdería datos.
--
-- LAS FOTOS de los logos propios (g32_01) viven en Storage, no en una tabla: el gateway las borra después con el token de la web.
-- El §3 le da a `yala_web` permiso para ver y borrar SOLO la carpeta de su dueño. Si la base no deja darlo, avisa y sigue: lo
-- demás funciona y lo único que quedaría son esas fotos.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar el gateway y la web. Sin ella la web no se rompe: la
-- moneda principal se cambia igual, y las secundarias y eliminar la cuenta dicen que todavía no están disponibles. Exige web3_01,
-- web3_02, web6_01, g12_01 y g25_01. No redefine nada de nadie. Idempotente.
-- Marcha atrás: web9_18_paridad_ajustes_rollback.sql.

do $$
begin
  if to_regprocedure('public.yala_is_web_reader()') is null
     or not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_18: falta web3_01 o web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_18: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_18: falta apply_pref. No se toca.';
  end if;
  if to_regprocedure('public.delete_personal_account()') is null
     or to_regprocedure('public.groups_forget_user(text)') is null then
    raise exception 'web9_18: falta delete_personal_account (g12_01) o groups_forget_user (g25_01). No se toca.';
  end if;
end $$;

-- ═══ 1 · Las monedas secundarias ══════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_set_secondary_currencies(p_value text, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_codes text[];
begin
  if p_value is null or p_value !~ '^([A-Z]{3}(,[A-Z]{3})?)?$'
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  v_codes := string_to_array(p_value, ',');
  if (cardinality(v_codes) = 2 and v_codes[1] = v_codes[2])
     or exists (select 1 from public.user_preferences u
                 where u.user_id = v_uid and u.key = 'defaultCurrencyCode' and u.value = any (v_codes)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref('secondaryCurrencies', p_value, p_hlc);
end;
$$;

-- ═══ 2 · Eliminar la cuenta ═══════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_delete_account(p_key text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
  v_groups jsonb;
  v_personal jsonb;
begin
  if v_uid is null or not public.yala_is_web_reader()
     or coalesce((select auth.jwt()) ->> 'role', '') <> 'yala_web' then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  -- Sin llave, el nombre anónimo quedaría vacío y los demás verían a alguien sin nombre.
  if coalesce(length(p_key), 0) = 0 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- La fila, con candado: un traspaso que empiece ahora espera, y después encuentra la cuenta borrada.
  perform 1 from public.profiles p where p.id = v_uid for update;
  if exists (select 1 from public.profiles p where p.id = v_uid
              and (coalesce(p.migration_in_progress, false) or coalesce(p.reverse_in_progress, false))
              and p.migration_updated_at > now() - interval '60 minutes') then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  v_groups := public.groups_forget_user(p_key);
  v_personal := public.delete_personal_account();
  -- Si la identidad sigue, la cuenta no se borró: se deshace todo en vez de decir que sí.
  if exists (select 1 from auth.users u where u.id = v_uid) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return jsonb_build_object('deleted', true, 'groups', v_groups, 'personal', v_personal);
end;
$$;

revoke execute on function public.web_set_secondary_currencies(text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_account(text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_secondary_currencies(text, text) to yala_web;
grant execute on function public.web_delete_account(text) to yala_web;

-- ═══ 3 · Las fotos de los logos propios: ver y borrar la carpeta de uno ═══════════════════════════════════════════════

do $storage$
begin
  if to_regclass('storage.objects') is null
     or not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects'
                     and policyname = 'scheduled_payment_logos_delete_own') then
    raise notice 'web9_18: sin el bucket de logos (g32_01); no hay fotos que borrar';
    return;
  end if;
  grant usage on schema storage to yala_web;
  grant select, delete on storage.objects to yala_web;
  grant select on storage.buckets to yala_web;
  drop policy if exists "web_scheduled_payment_logos_select_own" on storage.objects;
  drop policy if exists "web_scheduled_payment_logos_delete_own" on storage.objects;
  create policy "web_scheduled_payment_logos_select_own" on storage.objects for select to yala_web
    using (bucket_id = 'scheduled-payment-logos' and (storage.foldername(name))[1] = (select auth.uid())::text);
  create policy "web_scheduled_payment_logos_delete_own" on storage.objects for delete to yala_web
    using (bucket_id = 'scheduled-payment-logos' and (storage.foldername(name))[1] = (select auth.uid())::text);
exception when insufficient_privilege then
  raise warning 'web9_18: sin permiso sobre storage (%). Al eliminar la cuenta desde la web quedarán las fotos de sus logos', sqlerrm;
end $storage$;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_sig text;
  v_role text;
  v_ok boolean;
begin
  foreach v_sig in array array['public.web_set_secondary_currencies(text,text)', 'public.web_delete_account(text)'] loop
    select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not coalesce(v_ok, false) then
      raise exception 'web9_18 verify: % falta o no es SECURITY DEFINER con search_path fijo', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_18 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_18 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;
  -- Las de la app siguen siendo solo de la app: la web no las llama sueltas.
  foreach v_sig in array array['public.delete_personal_account()', 'public.groups_forget_user(text)'] loop
    if has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web9_18 verify: yala_web puede ejecutar % suelta', v_sig;
    end if;
  end loop;
  raise notice 'web9_18 OK · monedas secundarias y eliminar la cuenta, solo para yala_web';
end $verify$;
