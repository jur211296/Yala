-- web9_32_paridad_avisos (2026-12-31, YAL-884, los avisos, las horas de silencio y qué enseña el Resumen — staging primero)
--
-- QUÉ GANA LA PERSONA. En Notificaciones de la web están los mismos interruptores que en el iPhone, con el general y las horas de
-- silencio, y en Ajustes elige qué enseña el Resumen de Estadísticas. Vale en la web y en su iPhone.
--
-- QUÉ HACE. Una función SECURITY DEFINER, solo para `yala_web`: `web_set_notice_pref(p_key, p_value, p_hlc)` guarda una de catorce
-- preferencias por `apply_pref`, el mismo LWW del iPhone:
--   · `avisos24.general`, `avisos24.silencio.encendido`, `avisos24.gastosPorRevisar`, `avisos24.tarjeta`, `avisos24.prestamos` y
--     `avisos24.presupuestoInteligente`: «true» o «false».
--   · `avisos24.silencio.horas`: de cuándo a cuándo, en minutos del día («1320-420» es de 22:00 a 7:00).
--   · `groupSettlementRemindersEnabled` («Deudas que esperan») y las seis `insightsShow…` que cambian el Resumen: «true» o «false».
-- «Presupuesto superado» ya tenía la suya (web9_22). Pagos, Grupos y «Si hoy no anotaste nada» son filas de `notification_items`
-- (web7_04). Va aparte de `web_pref_keys()` a propósito, como web9_31: el orden entre las migraciones da igual.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar la web. Sin ella la web no se rompe: enseña lo que suba el
-- iPhone y, al cambiarlo, dice que todavía no está disponible. Exige web3_02 y web6_01. No redefine nada de nadie. Idempotente.
-- Marcha atrás: web9_32_paridad_avisos_rollback.sql.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web9_32: falta web3_02 (el rol de la web). No se toca.';
  end if;
  if to_regprocedure('public.web_personal_write_guard()') is null then
    raise exception 'web9_32: falta web6_01 (escritura directa). No se toca.';
  end if;
  if to_regprocedure('public.apply_pref(text,text,text)') is null then
    raise exception 'web9_32: falta apply_pref. No se toca.';
  end if;
end $$;

create or replace function public.web_set_notice_pref(p_key text, p_value text, p_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_ok boolean;
begin
  perform public.web_personal_write_guard();
  v_ok := case
    when p_value is null then false
    when p_key = 'avisos24.silencio.horas' then
      case when p_value ~ '^[0-9]{1,4}-[0-9]{1,4}$' then split_part(p_value, '-', 1)::int < 1440 and split_part(p_value, '-', 2)::int < 1440 else false end
    when p_key in ('avisos24.general', 'avisos24.silencio.encendido', 'avisos24.gastosPorRevisar', 'avisos24.tarjeta', 'avisos24.prestamos',
                   'avisos24.presupuestoInteligente', 'groupSettlementRemindersEnabled', 'insightsShowQuickStats', 'insightsShowPendingPayments',
                   'insightsShowSubscriptions', 'insightsShowBudgetsAtRisk', 'insightsShowNature', 'insightsShowTexts') then p_value in ('true', 'false')
    else false
  end;
  if v_ok is distinct from true
     or p_hlc is null or p_hlc !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.apply_pref(p_key, p_value, p_hlc);
end;
$$;

revoke execute on function public.web_set_notice_pref(text, text, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_set_notice_pref(text, text, text) to yala_web;

-- Verificación: aborta si algo no es lo esperado.
do $verify$
declare
  v_sig constant text := 'public.web_set_notice_pref(text,text,text)';
  v_role text;
  v_ok boolean;
begin
  select p.prosecdef and p.proconfig::text like '%search_path=public%' into v_ok from pg_proc p where p.oid = to_regprocedure(v_sig);
  if not coalesce(v_ok, false) or not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
    raise exception 'web9_32 verify: % falta, no es SECURITY DEFINER o yala_web no puede ejecutarla', v_sig;
  end if;
  foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
    if has_function_privilege(v_role, v_sig, 'EXECUTE') then
      raise exception 'web9_32 verify: % puede ejecutar %', v_role, v_sig;
    end if;
  end loop;
  raise notice 'web9_32 OK · los avisos, el silencio y el Resumen, solo para yala_web';
end $verify$;
