-- web7_04_notificaciones_escritura (2026-12-18, paridad de Yala web con iOS, parte 8 de 9 — staging primero)
--
-- QUÉ GANA LA PERSONA. Desde la web ve sus alertas y recordatorios (los de Ajustes → Notificaciones de la app), los
-- enciende o apaga, les cambia la hora, los días, el texto y lo que dice cada reporte, y crea, edita y borra los suyos
-- («Personalizado»). El iPhone los baja en su siguiente `/sync/pull`, como si los hubiera cambiado otro iPhone.
--
-- QUÉ HACE. Sobre web6_01 (el permiso de escritura personal de la web), sin tocar sus 17 funciones:
--   1. `web_personal_entities()` suma `notification_items` a la lista que tenga hoy (con o sin los favoritos de web7_01):
--      se lee la lista actual y se añade la tabla, así que el orden en que se apliquen web7_01 y web7_04 no importa. Es la
--      ÚNICA función de web6_01 que se redefine; la marcha atrás quita solo `notification_items` y deja lo demás.
--   2. Tres funciones SECURITY DEFINER, una por operación, con `web_personal_write_guard()` lo primero:
--        · `web_list_notification_items()`: las alertas vivas de la persona, en el orden de la app (`sort_order`). Lectura
--          por función porque `yala_mcp_reader` (y por herencia `yala_web`) no tiene SELECT en `notification_items`
--          (mcp0_01), y ese rol es el del conector de Claude: no se le dan permisos nuevos.
--        · `web_upsert_notification_item(p_sync_id, p_fields, p_row_hlc)`: crea un recordatorio propio o edita una
--          alerta. Valida el dominio de `NotificationItem` y escribe por `web_personal_apply` → `apply_delta`.
--        · `web_delete_notification_item(p_sync_id, p_row_hlc)`: tombstone, solo de los recordatorios propios.
--   3. `yala_web` recibe EXECUTE de esas tres y nada más. `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguna.
--      Las tres internas de validación, nadie. Ningún permiso de tabla. El bloque final lo comprueba y aborta si no.
--
-- EL DOMINIO (`Yala/Models/NotificationItem.swift`, `EntityEmissionMap.notificationItem`):
--   · Los tipos los crea la app («semillas»: `endOfDay`, `lunchTime`, `dailyReport`, `weeklyReport`, `monthlyReport`,
--     `scheduledPayments`, `groups`; el iPhone los funde por tipo, `LineageTwinKey.notificationFusion`). La web solo CREA
--     `custom`; crear una semilla dejaría dos «Fin del día» → `yala_not_allowed`.
--   · `type_raw` es inmutable (la guardia de `EntityEmissionMap`: si cambiara, las columnas de reporte quedarían viejas)
--     → tocarlo al editar es `yala_not_allowed`. `created_at`, igual: solo al crear.
--   · Lo que cada tipo deja cambiar, como la app (`NotificationType`):
--       nombre, ícono y color          → solo `custom` (1 a 30 caracteres; SF Symbol; #RRGGBB);
--       texto                          → `endOfDay`, `lunchTime` y `custom` (1 a 100);
--       días (`weekdays_raw`)          → `dailyReport` y `custom` (null = todos; si no, 1 a 6 días distintos, «1»..«7»);
--       qué dice el reporte y qué día  → los tres reportes, las dos columnas JUNTAS (el almacén de la app es un solo
--                                        `configurationData`); semanal: `sunday`|`monday`; mensual: `lastDay`|`firstDay`;
--       hora y minuto                  → todos menos `groups`, que va por eventos y no tiene horario;
--       encendido (`is_active`)        → todos;
--       orden (`sort_order`)           → todos, 0 a 100000.
--     Fuera de eso, `yala_not_allowed`. Un valor que no es de su forma, `yala_bad_request`.
--   · Al crear: `custom`, nombre, texto, hora, minuto y `created_at`.
--   · Borrar: solo `custom` (`NotificationType.isDeletable`).
--   `notification_items` no tiene grupos de coherencia en el manifest (v18): cada columna viaja sola.
--
-- LO QUE NO HACE. El iPhone programa sus avisos locales; esto solo cambia la fila. Un cambio de hora que baja del
-- servidor lo aplica el iPhone cuando reprograma sus avisos, no al instante (ver el ticket de la parte 8).
--
-- ERRORES: los de web6_01 (P0001 con `yala_*` en `message`; el Worker los traduce).
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web6_01: primero staging, después producción. Si alguna vez se vuelve a aplicar
-- web6_01 o la marcha atrás de web7_01, su `create or replace` deja `web_personal_entities()` sin `notification_items`:
-- hay que volver a aplicar este fichero. Guarda: exige `web_personal_write_guard()`, `web_personal_apply(...)` y
-- `web_personal_entities()` (web6_01), `notification_items` y el rol `yala_web`. Idempotente.
-- Marcha atrás: web7_04_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_personal_write_guard()') is null
     or to_regprocedure('public.web_personal_apply(text,uuid,text,jsonb,text)') is null
     or to_regprocedure('public.web_personal_entities()') is null then
    raise exception 'web7_04: falta web6_01 (web_personal_write_guard / web_personal_apply / web_personal_entities). No se toca.';
  end if;
  if to_regclass('public.notification_items') is null then
    raise exception 'web7_04: falta public.notification_items. No se toca.';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'notification_items' and column_name = 'weekdays_raw') then
    raise exception 'web7_04: falta notification_items.weekdays_raw. No se toca.';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web7_04: falta el rol yala_web (web3_02). No se toca.';
  end if;
end $$;

-- ═══ 1 · Las tablas que la web escribe: las de hoy y las alertas ═══════════════════════════════════════════════════

do $$
declare
  v_list text[] := public.web_personal_entities();
begin
  if not ('notification_items' = any (v_list)) then
    v_list := v_list || 'notification_items'::text;
  end if;
  execute format(
    'create or replace function public.web_personal_entities() returns text[] language sql immutable '
    'set search_path = public as $body$ select %L::text[] $body$', v_list);
end $$;

revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- ═══ 2 · Lo común de las alertas (internas: sin EXECUTE para nadie) ═════════════════════════════════════════════════

-- web_notification_text_ok(p_val, p_max): un texto de 1 a `p_max` caracteres, sin espacios en los bordes ni controles.
create or replace function public.web_notification_text_ok(p_val jsonb, p_max integer)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(p_val is not null and jsonb_typeof(p_val) = 'string'
     and btrim(p_val #>> '{}') <> '' and btrim(p_val #>> '{}') = (p_val #>> '{}')
     and char_length(p_val #>> '{}') <= p_max and (p_val #>> '{}') !~ '[[:cntrl:]]', false)
$$;

-- web_notification_int_ok(p_val, p_min, p_max): un entero JSON entre `p_min` y `p_max`.
create or replace function public.web_notification_int_ok(p_val jsonb, p_min integer, p_max integer)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(p_val is not null and jsonb_typeof(p_val) = 'number' and (p_val #>> '{}') ~ '^[0-9]{1,6}$'
     and (p_val #>> '{}')::integer between p_min and p_max, false)
$$;

-- web_notification_weekdays_ok(p_val): null (todos los días) o de 1 a 6 días distintos, «1» (domingo) a «7» (sábado).
create or replace function public.web_notification_weekdays_ok(p_val jsonb)
returns boolean
language sql
immutable
set search_path = public
as $$
  select p_val is null or jsonb_typeof(p_val) = 'null'
      or (jsonb_typeof(p_val) = 'array'
          and jsonb_array_length(p_val) between 1 and 6
          and not exists (select 1 from jsonb_array_elements(p_val) d
                           where jsonb_typeof(d) <> 'string' or (d #>> '{}') !~ '^[1-7]$')
          and (select count(distinct d) from jsonb_array_elements_text(p_val) d) = jsonb_array_length(p_val))
$$;

-- ═══ 3 · Las operaciones ══════════════════════════════════════════════════════════════════════════════════════════

-- web_list_notification_items(): las alertas vivas de la persona, por `sort_order` y fecha de creación, como la lista de
-- la app. La fila entera sin `user_id` ni relojes: el Worker escoge las columnas.
create or replace function public.web_list_notification_items()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
begin
  return coalesce((
    select jsonb_agg(to_jsonb(n) - 'user_id' - 'field_hlcs' order by n.sort_order nulls last, n.created_at, n.sync_id)
      from public.notification_items n
     where n.user_id = v_uid and n.deleted = false), '[]'::jsonb);
end;
$$;

-- web_upsert_notification_item(p_sync_id, p_fields, p_row_hlc): crear un recordatorio propio o editar una alerta.
create or replace function public.web_upsert_notification_item(p_sync_id uuid, p_fields jsonb, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  c_text_types constant text[] := array['endOfDay', 'lunchTime', 'custom'];
  c_days_types constant text[] := array['dailyReport', 'custom'];
  c_report_types constant text[] := array['dailyReport', 'weeklyReport', 'monthlyReport'];
  v_existing jsonb;
  v_type text;
  v_report jsonb;
  v_day jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('notification_items', p_sync_id);
  if jsonb_typeof(p_fields) is distinct from 'object' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- El tipo: al crear, solo `custom` y con lo que la app exige; al editar, el de la fila y sin tocarlo.
  if v_existing is null then
    if coalesce(public.web_personal_field(p_fields, 'type_raw') #>> '{}', '') <> 'custom' then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    v_type := 'custom';
    if not public.web_personal_touches(p_fields, array['name'])
       or not public.web_personal_touches(p_fields, array['text'])
       or not public.web_personal_touches(p_fields, array['hour'])
       or not public.web_personal_touches(p_fields, array['minute'])
       or not public.web_personal_has_value(p_fields, 'created_at') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  else
    if public.web_personal_touches(p_fields, array['type_raw', 'created_at']) then
      raise exception 'yala_not_allowed' using errcode = 'P0001';
    end if;
    v_type := coalesce(v_existing ->> 'type_raw', 'custom');
  end if;

  -- Qué deja cambiar cada tipo (`NotificationType` de la app).
  if (v_type <> 'custom' and public.web_personal_touches(p_fields, array['name', 'icon_name', 'color_hex']))
     or (not (v_type = any (c_text_types)) and public.web_personal_touches(p_fields, array['text']))
     or (not (v_type = any (c_days_types)) and public.web_personal_touches(p_fields, array['weekdays_raw']))
     or (not (v_type = any (c_report_types))
         and public.web_personal_touches(p_fields, array['report_data_type', 'report_day_preference']))
     or (v_type = 'groups' and public.web_personal_touches(p_fields, array['hour', 'minute'])) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;

  -- La forma de cada valor.
  v_report := public.web_personal_field(p_fields, 'report_data_type');
  v_day := public.web_personal_field(p_fields, 'report_day_preference');
  if (public.web_personal_touches(p_fields, array['name'])
        and not public.web_notification_text_ok(public.web_personal_field(p_fields, 'name'), 30))
     or (public.web_personal_touches(p_fields, array['text'])
         and not public.web_notification_text_ok(public.web_personal_field(p_fields, 'text'), 100))
     or (public.web_personal_touches(p_fields, array['hour'])
         and not public.web_notification_int_ok(public.web_personal_field(p_fields, 'hour'), 0, 23))
     or (public.web_personal_touches(p_fields, array['minute'])
         and not public.web_notification_int_ok(public.web_personal_field(p_fields, 'minute'), 0, 59))
     or (public.web_personal_touches(p_fields, array['sort_order'])
         and not public.web_notification_int_ok(public.web_personal_field(p_fields, 'sort_order'), 0, 100000))
     or (public.web_personal_touches(p_fields, array['is_active'])
         and jsonb_typeof(public.web_personal_field(p_fields, 'is_active')) is distinct from 'boolean')
     or (public.web_personal_touches(p_fields, array['icon_name'])
         and coalesce(public.web_personal_field(p_fields, 'icon_name') #>> '{}', '') !~ '^[a-z0-9]+(\.[a-z0-9]+){0,4}$')
     or (public.web_personal_touches(p_fields, array['color_hex'])
         and coalesce(public.web_personal_field(p_fields, 'color_hex') #>> '{}', '') !~ '^#[0-9A-Fa-f]{6}$')
     or (public.web_personal_touches(p_fields, array['weekdays_raw'])
         and not public.web_notification_weekdays_ok(public.web_personal_field(p_fields, 'weekdays_raw')))
     or (public.web_personal_touches(p_fields, array['created_at'])
         and coalesce(public.web_personal_field(p_fields, 'created_at') #>> '{}', '')
             !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,3})?Z$') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- El reporte: las dos columnas juntas, con valor, y el día que tiene sentido para su período.
  if public.web_personal_touches(p_fields, array['report_data_type', 'report_day_preference'])
     and (jsonb_typeof(v_report) is distinct from 'string' or jsonb_typeof(v_day) is distinct from 'string'
          or (v_report #>> '{}') not in ('balance', 'expenses', 'income', 'topCategory')
          or (v_type = 'weeklyReport' and (v_day #>> '{}') not in ('sunday', 'monday'))
          or (v_type = 'monthlyReport' and (v_day #>> '{}') not in ('lastDay', 'firstDay'))
          or (v_type = 'dailyReport' and (v_day #>> '{}') not in ('sunday', 'monday', 'lastDay', 'firstDay'))) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  return public.web_personal_apply('notification_items', p_sync_id, 'upsert', p_fields, p_row_hlc)
         || jsonb_build_object('created', v_existing is null);
end;
$$;

-- web_delete_notification_item(p_sync_id, p_row_hlc). Solo los recordatorios propios: las alertas de la app se apagan.
create or replace function public.web_delete_notification_item(p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing jsonb;
begin
  perform public.web_personal_write_guard();
  v_existing := public.web_personal_existing('notification_items', p_sync_id);
  if v_existing is null then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if coalesce(v_existing ->> 'type_raw', '') <> 'custom' then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  return public.web_personal_apply('notification_items', p_sync_id, 'tombstone', null, p_row_hlc);
end;
$$;

-- ═══ 4 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_notification_text_ok(jsonb, integer) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_notification_int_ok(jsonb, integer, integer) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_notification_weekdays_ok(jsonb) from public, anon, authenticated, yala_mcp_reader, yala_web;

revoke execute on function public.web_list_notification_items() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_upsert_notification_item(uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_notification_item(uuid, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_list_notification_items() to yala_web;
grant execute on function public.web_upsert_notification_item(uuid, jsonb, text) to yala_web;
grant execute on function public.web_delete_notification_item(uuid, text) to yala_web;

-- ═══ 5 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
    'public.web_list_notification_items()',
    'public.web_upsert_notification_item(uuid,jsonb,text)',
    'public.web_delete_notification_item(uuid,text)'];
  c_internas constant text[] := array[
    'public.web_personal_entities()',
    'public.web_notification_text_ok(jsonb,integer)',
    'public.web_notification_int_ok(jsonb,integer,integer)',
    'public.web_notification_weekdays_ok(jsonb)'];
  v_sig text;
  v_role text;
  v_priv text;
  v_secdef boolean;
  v_config text[];
begin
  if not ('notification_items' = any (public.web_personal_entities())) then
    raise exception 'web7_04 verify: web_personal_entities() no incluye notification_items';
  end if;
  if not ('tx_items' = any (public.web_personal_entities())) then
    raise exception 'web7_04 verify: web_personal_entities() perdió las tablas de web6_01';
  end if;
  foreach v_sig in array c_internas loop
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_04 verify: % puede ejecutar la interna %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web7_04 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef then
      raise exception 'web7_04 verify: % no es SECURITY DEFINER', v_sig;
    end if;
    if v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web7_04 verify: % sin search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web7_04 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_04 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  -- Ni la web ni el conector escriben `notification_items` a pelo.
  foreach v_priv in array array['INSERT', 'UPDATE', 'DELETE'] loop
    if has_table_privilege('yala_web', 'public.notification_items', v_priv)
       or has_table_privilege('yala_mcp_reader', 'public.notification_items', v_priv) then
      raise exception 'web7_04 verify: yala_web o yala_mcp_reader tiene % en notification_items', v_priv;
    end if;
  end loop;
  if has_any_column_privilege('yala_web', 'public.notification_items', 'INSERT')
     or has_any_column_privilege('yala_web', 'public.notification_items', 'UPDATE') then
    raise exception 'web7_04 verify: yala_web tiene permiso de columna en notification_items';
  end if;

  raise notice 'web7_04 OK · 3 funciones de alertas, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
