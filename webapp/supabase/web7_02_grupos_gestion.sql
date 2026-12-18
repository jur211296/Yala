-- web7_02_grupos_gestion (2026-12-18, paridad de Yala web con iOS, parte 5 de 9 — staging primero)
--
-- QUÉ GANA LA PERSONA. Desde la web gestiona sus grupos como en el iPhone: crea un grupo, le cambia nombre, ícono,
-- color o divisa, lo archiva o desarchiva, sale de él, aprueba o quita miembros, revoca enlaces de invitación, cambia
-- su nombre en el grupo y edita o borra gastos y pagos que ya existen.
--
-- QUÉ HACE. Sobre web3_02 (el rol `yala_web` y sus tres operaciones de alta), sin tocar ninguna de sus funciones:
--   1. `web_group_caller_guard()`: quien llama tiene sesión y su token es de Yala web (`yala_is_web_reader`, web3_01).
--      Sin EXECUTE para nadie: solo la llaman las funciones de abajo (mismo dueño).
--   2. Once funciones SECURITY DEFINER, una por operación, cada una con su comprobación ANTES de escribir (dentro de una
--      función del dueño la RLS no actúa; web3_02 explica por qué no hay INSERT + RLS para el rol):
--        · Grupo:    `web_create_group`, `web_update_group` (nombre, ícono, color, divisa, archivar).
--        · Gastos:   `web_update_group_expense` (el gasto y TODAS sus cuotas, o nada), `web_delete_group_expense`.
--        · Pagos:    `web_delete_group_settlement`.
--        · Miembros: `web_approve_group_member`, `web_remove_group_member`, `web_leave_group`,
--                    `web_update_group_member_name`.
--        · Enlaces:  `web_list_group_invites`, `web_revoke_group_invite`.
--      Las de dominio delegan en las RPCs de la app (`create_group`, `approve_member`, `remove_member`, `leave_group`,
--      `revoke_invite`, `update_member_display_name`), que deciden quién puede igual que para el iPhone. Las de contenido
--      delegan en `apply_group_delta`, la misma función del push del iPhone (cifrado, relojes, triggers de saldo inicial
--      y de reloj futuro).
--   3. `yala_web` recibe EXECUTE de esas once y nada más. `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguna.
--      Ningún permiso de tabla. El bloque final lo comprueba y aborta si algo no es así.
--
-- LAS REGLAS DE LA APP QUE SE REPITEN AQUÍ (`GroupExpenseService`, `GroupSettingsView`):
--   · Editar un gasto borra sus cuotas vivas y crea otras (`updateExpense`): las nuevas son de miembros activos, ids
--     nuevos en TODOS los grupos (el iPhone busca por id) y suman el importe. El saldo inicial no se edita ni se borra
--     desde la web (en el iPhone lo hace el dueño o un admin con su propio flujo).
--   · Borrar un gasto se niega si hay un pago CONFIRMADO del grupo con fecha igual o posterior a la del gasto
--     (`deleteExpense`, A0-Bridge F8): `yala_expense_locked`.
--   · Cambiar el grupo (meta) es de admin (la política UPDATE de `split_groups`). Solo cinco columnas: nombre, ícono,
--     color, divisa y archivado.
--   · Un id de grupo nuevo tiene la forma de la app (`SplitGroupZone.zonePrefix` + UUID en mayúsculas).
--
-- CARRERAS. Un borrado o una edición que `apply_group_delta` descarta por reloj (otro teléfono escribió esa fila con un
-- reloj posterior) aborta toda la operación con `yala_conflict`: así nunca queda un gasto con cuotas viejas y nuevas. El
-- gateway lo devuelve como «vuelve a intentarlo».
--
-- ERRORES (P0001 con el código en `message`): `yala_not_authorized`, `yala_bad_request`, `yala_not_found`,
-- `yala_conflict`, `yala_expense_locked` y los de las RPCs de la app (`yala_member_not_found`, `yala_cannot_remove_owner`,
-- `yala_owner_cannot_leave`, `yala_invalid_invite`, `yala_bad_input`, `yala_group_exists`). El gateway los traduce.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web3_02: primero staging, después producción, y antes de desplegar el gateway
-- (que llama a estas funciones) y la web. Guarda: exige web3_02 y las RPCs de la app con sus firmas. Idempotente.
-- Marcha atrás: web7_02_rollback.sql.

do $$
declare
  v_sig text;
begin
  if not exists (select 1 from pg_roles where rolname = 'yala_web') then
    raise exception 'web7_02: falta el rol yala_web (web3_02). No se toca.';
  end if;
  foreach v_sig in array array[
    'public.yala_is_web_reader()',
    'public.web_group_write_guard(text)',
    'public.web_member_ref(text,text)',
    'public.web_group_active_member(text,text)',
    'public.is_group_writer(text)',
    'public.is_group_admin(text)',
    'public.create_group(text,text,text,text,text,text,text,text,boolean,boolean,boolean)',
    'public.approve_member(text,text)',
    'public.remove_member(text,text)',
    'public.leave_group(text)',
    'public.revoke_invite(text)',
    'public.update_member_display_name(text,text,text)',
    'public.apply_group_delta(text,text,uuid,text,jsonb,jsonb,text,text,integer)']
  loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web7_02: falta %. No se toca.', v_sig;
    end if;
  end loop;
end $$;

-- ═══ 1 · Quién llama ═══════════════════════════════════════════════════════════════════════════════════════════════

create or replace function public.web_group_caller_guard()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select auth.uid()) is null or not public.yala_is_web_reader() then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
end;
$$;
revoke execute on function public.web_group_caller_guard() from public, anon, authenticated, yala_mcp_reader, yala_web;

-- Una llamada a `apply_group_delta` que no escribió nada (reloj viejo, fila ajena) aborta la operación entera.
create or replace function public.web_group_apply_or_conflict(
  p_entity text, p_group_id text, p_sync_id uuid, p_op text, p_fields jsonb, p_field_hlcs jsonb, p_key text, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_r jsonb;
begin
  v_r := public.apply_group_delta(p_entity, p_group_id, p_sync_id, p_op, p_fields, p_field_hlcs, p_key, p_row_hlc, 1);
  if coalesce((v_r ->> 'noop')::boolean, false) then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;
  return v_r;
end;
$$;
revoke execute on function public.web_group_apply_or_conflict(text, text, uuid, text, jsonb, jsonb, text, text)
  from public, anon, authenticated, yala_mcp_reader, yala_web;

-- ═══ 2 · El grupo ══════════════════════════════════════════════════════════════════════════════════════════════════

-- web_create_group: un grupo nuevo con quien llama como dueño y admin (`create_group`). Como el alta de la app sin tocar
-- nada (`GroupFormView`): reparto «igual», «Menos pagos entre ustedes» ENCENDIDO (`GroupFormDefaults`, decisión 36 de la
-- revisión 2.3), una sola divisa y «miembros pueden invitar» apagados. Un reenvío del mismo id por su dueño es «ya estaba».
create or replace function public.web_create_group(
  p_group_id text,
  p_name text,
  p_currency_code text,
  p_icon_name text,
  p_color_hex text,
  p_display_name text,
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
     or coalesce(p_icon_name, '') !~ '^[a-z0-9.]{1,60}$'
     or coalesce(p_color_hex, '') !~ '^#[0-9A-Fa-f]{6}$' then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || p_group_id, 0));
  if exists (select 1 from public.split_groups g where g.group_id = p_group_id) then
    if exists (select 1 from public.split_groups g where g.group_id = p_group_id and g.owner_user_id = v_uid and g.deleted = false) then
      return jsonb_build_object('group_id', p_group_id, 'already', true);
    end if;
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  return public.create_group(p_group_id, p_name, p_currency_code, p_icon_name, p_color_hex, p_display_name, 'equal', p_key,
                             true, false, false)
         || jsonb_build_object('already', false);
end;
$$;

-- web_update_group: nombre, ícono, color, divisa o archivado. Solo un admin de un grupo vivo (archivado incluido: es
-- donde se desarchiva). `p_fields` va anidado por unidad, como lo arma el gateway (`nestFieldsByUnit`).
create or replace function public.web_update_group(
  p_group_id text,
  p_fields jsonb,
  p_field_hlcs jsonb,
  p_key text,
  p_row_hlc text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  c_units constant text[] := array['name', 'icon_name', 'color_hex', 'currency_code', 'is_archived'];
  v_unit text;
  v_val jsonb;
begin
  perform public.web_group_caller_guard();
  if p_group_id is null or not public.is_group_admin(p_group_id)
     or not exists (select 1 from public.split_groups g where g.group_id = p_group_id and g.deleted = false) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_fields) is distinct from 'object' or jsonb_typeof(p_field_hlcs) is distinct from 'object'
     or not exists (select 1 from jsonb_object_keys(p_field_hlcs))
     or exists (select 1 from jsonb_object_keys(p_field_hlcs) k where not (k = any (c_units)))
     or exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (c_units)) or not (p_field_hlcs ? k)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  for v_unit in select jsonb_object_keys(p_field_hlcs) loop
    v_val := p_fields -> v_unit -> v_unit;
    if (v_unit = 'name' and (jsonb_typeof(v_val) is distinct from 'string'
                             or length(btrim(v_val #>> '{}')) not between 1 and 120))
       or (v_unit = 'currency_code' and coalesce(v_val #>> '{}', '') !~ '^[A-Z]{3}$')
       or (v_unit = 'icon_name' and coalesce(v_val #>> '{}', '') !~ '^[a-z0-9.]{1,60}$')
       or (v_unit = 'color_hex' and coalesce(v_val #>> '{}', '') !~ '^#[0-9A-Fa-f]{6}$')
       or (v_unit = 'is_archived' and jsonb_typeof(v_val) is distinct from 'boolean') then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || p_group_id, 0));
  -- Archivado, solo se desarchiva (como `GroupSettingsView`, que con el grupo archivado no deja editar nada más).
  if exists (select 1 from public.split_groups g where g.group_id = p_group_id and coalesce(g.is_archived, false))
     and exists (select 1 from jsonb_object_keys(p_field_hlcs) k where k <> 'is_archived') then
    raise exception 'yala_group_archived' using errcode = 'P0001';
  end if;
  return public.web_group_apply_or_conflict('split_groups', p_group_id, null, 'upsert', p_fields, p_field_hlcs, p_key, p_row_hlc);
end;
$$;

-- ═══ 3 · Gastos y pagos ════════════════════════════════════════════════════════════════════════════════════════════

-- ¿Es `p_ref` la referencia (forma de la app, `web_member_ref`) de un miembro ACTIVO que es quien llama?
create or replace function public.web_group_caller_ref(p_group_id text, p_ref text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.group_members m
                 where m.group_id = p_group_id and m.deleted = false and m.status = 'active'
                   and m.user_id = (select auth.uid())
                   and public.web_member_ref(m.group_id, m.member_key) = p_ref)
$$;
revoke execute on function public.web_group_caller_ref(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;

-- web_update_group_expense: el gasto (importe y divisa, descripción, fecha, quién pagó, tipo de reparto, autor y hora de
-- la edición) y sus cuotas NUEVAS, que sustituyen a todas las vivas. Todo o nada.
create or replace function public.web_update_group_expense(
  p_group_id text,
  p_expense_id uuid,
  p_fields jsonb,
  p_field_hlcs jsonb,
  p_shares jsonb,
  p_key text,
  p_row_hlc text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  c_units constant text[] := array['gmoney', 'expense_description', 'date', 'paid_by_member_key', 'split_type',
                                   'last_edited_by_member_key', 'edited_at'];
  v_amount numeric;
  v_sum numeric := 0;
  v_share jsonb;
  v_sid uuid;
  v_gshare jsonb;
  v_seen text[] := array[]::text[];
  v_old uuid;
  v_dropped integer := 0;
begin
  perform public.web_group_write_guard(p_group_id);
  if p_expense_id is null or jsonb_typeof(p_fields) is distinct from 'object' or jsonb_typeof(p_field_hlcs) is distinct from 'object'
     or jsonb_typeof(p_shares) is distinct from 'array' or jsonb_array_length(p_shares) < 1 or jsonb_array_length(p_shares) > 50
     or not (p_field_hlcs ? 'gmoney') or not (p_field_hlcs ? 'last_edited_by_member_key')
     or exists (select 1 from jsonb_object_keys(p_field_hlcs) k where not (k = any (c_units)))
     or exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (c_units)) or not (p_field_hlcs ? k)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('split_expenses|' || p_expense_id::text, 0));
  if not exists (select 1 from public.split_expenses e
                 where e.group_id = p_group_id and e.sync_id = p_expense_id and e.deleted = false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.split_expenses e
             where e.group_id = p_group_id and e.sync_id = p_expense_id and coalesce(e.is_opening_balance, false)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  v_amount := (p_fields -> 'gmoney' ->> 'amount')::numeric;
  if v_amount is null or v_amount <= 0
     or coalesce(p_fields -> 'gmoney' ->> 'currency_code', '') !~ '^[A-Z]{3}$'
     or (p_field_hlcs ? 'paid_by_member_key'
         and not public.web_group_active_member(p_group_id, p_fields -> 'paid_by_member_key' ->> 'paid_by_member_key'))
     or (p_field_hlcs ? 'split_type'
         and coalesce(p_fields -> 'split_type' ->> 'split_type', '') not in ('equal', 'exact'))
     or (p_field_hlcs ? 'expense_description'
         and (jsonb_typeof(p_fields -> 'expense_description' -> 'expense_description') is distinct from 'string'
              or length(btrim(p_fields -> 'expense_description' ->> 'expense_description')) not between 1 and 120))
     or not public.web_group_caller_ref(p_group_id, p_fields -> 'last_edited_by_member_key' ->> 'last_edited_by_member_key') then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  for v_share in select value from jsonb_array_elements(p_shares) loop
    v_sid := (v_share ->> 'sync_id')::uuid;
    v_gshare := v_share -> 'fields' -> 'gshare';
    if v_sid is null or v_gshare is null
       or (v_gshare ->> 'expense_id')::uuid is distinct from p_expense_id
       or (v_gshare ->> 'member_key') = any (v_seen)
       or not public.web_group_active_member(p_group_id, v_gshare ->> 'member_key')
       or (v_gshare ->> 'amount')::numeric < 0
       or exists (select 1 from public.split_shares s where s.sync_id = v_sid) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
    v_seen := array_append(v_seen, v_gshare ->> 'member_key');
    v_sum := v_sum + (v_gshare ->> 'amount')::numeric;
  end loop;
  if abs(v_sum - v_amount) > 0.005 then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  -- Las cuotas vivas se borran primero (como `updateExpense`), después el gasto y las cuotas nuevas.
  for v_old in select s.sync_id from public.split_shares s
               where s.group_id = p_group_id and s.expense_id = p_expense_id and s.deleted = false loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, v_old, 'tombstone', null, null, p_key, p_row_hlc);
    v_dropped := v_dropped + 1;
  end loop;
  perform public.web_group_apply_or_conflict('split_expenses', p_group_id, p_expense_id, 'upsert', p_fields, p_field_hlcs, p_key, p_row_hlc);
  for v_share in select value from jsonb_array_elements(p_shares) loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, (v_share ->> 'sync_id')::uuid, 'upsert',
                                               v_share -> 'fields', v_share -> 'field_hlcs', p_key, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'upsert', 'noop', false, 'shares', jsonb_array_length(p_shares), 'dropped', v_dropped);
end;
$$;

-- web_delete_group_expense: el gasto y sus cuotas. No si es saldo inicial ni si un pago confirmado lo cierra.
create or replace function public.web_delete_group_expense(p_group_id text, p_expense_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_date timestamptz;
  v_old uuid;
  v_dropped integer := 0;
begin
  perform public.web_group_write_guard(p_group_id);
  if p_expense_id is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('split_expenses|' || p_expense_id::text, 0));
  select e.date into v_date from public.split_expenses e
   where e.group_id = p_group_id and e.sync_id = p_expense_id and e.deleted = false;
  if not found then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.split_expenses e
             where e.group_id = p_group_id and e.sync_id = p_expense_id and coalesce(e.is_opening_balance, false)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.split_settlements s
             where s.group_id = p_group_id and s.deleted = false and coalesce(s.is_confirmed, false)
               and (v_date is null or s.date >= v_date)) then
    raise exception 'yala_expense_locked' using errcode = 'P0001';
  end if;
  for v_old in select s.sync_id from public.split_shares s
               where s.group_id = p_group_id and s.expense_id = p_expense_id and s.deleted = false loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, v_old, 'tombstone', null, null, null, p_row_hlc);
    v_dropped := v_dropped + 1;
  end loop;
  perform public.web_group_apply_or_conflict('split_expenses', p_group_id, p_expense_id, 'tombstone', null, null, null, p_row_hlc);
  return jsonb_build_object('op', 'tombstone', 'noop', false, 'shares', v_dropped);
end;
$$;

-- web_delete_group_settlement: un pago del grupo (`deleteSettlement`: cualquier miembro activo).
create or replace function public.web_delete_group_settlement(p_group_id text, p_sync_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.web_group_write_guard(p_group_id);
  if p_sync_id is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('split_settlements|' || p_sync_id::text, 0));
  if not exists (select 1 from public.split_settlements s
                 where s.group_id = p_group_id and s.sync_id = p_sync_id and s.deleted = false) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  perform public.web_group_apply_or_conflict('split_settlements', p_group_id, p_sync_id, 'tombstone', null, null, null, p_row_hlc);
  return jsonb_build_object('op', 'tombstone', 'noop', false);
end;
$$;

-- ═══ 4 · Miembros y enlaces ════════════════════════════════════════════════════════════════════════════════════════
-- Las RPCs de la app deciden quién puede (admin para aprobar, quitar y revocar; el dueño no sale ni se le quita).

create or replace function public.web_approve_group_member(p_group_id text, p_member_key text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_group_caller_guard();
  return public.approve_member(p_group_id, p_member_key);
end;
$$;

create or replace function public.web_remove_group_member(p_group_id text, p_member_key text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_group_caller_guard();
  return public.remove_member(p_group_id, p_member_key);
end;
$$;

create or replace function public.web_leave_group(p_group_id text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_group_caller_guard();
  return public.leave_group(p_group_id);
end;
$$;

create or replace function public.web_update_group_member_name(p_group_id text, p_display_name text, p_key text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.web_group_caller_guard();
  return public.update_member_display_name(p_group_id, p_display_name, p_key);
end;
$$;

-- web_list_group_invites: los enlaces que siguen sirviendo (sin revocar, sin caducar, con usos), solo para un admin.
-- Lectura por función: ni `yala_mcp_reader` ni `yala_web` tienen SELECT en `group_invites`.
create or replace function public.web_list_group_invites(p_group_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.web_group_caller_guard();
  if p_group_id is null or not public.is_group_admin(p_group_id) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('token', i.token, 'created_at', i.created_at, 'expires_at', i.expires_at,
                                        'uses', i.uses, 'max_uses', i.max_uses) order by i.created_at desc)
      from (select * from public.group_invites i
             where i.group_id = p_group_id and i.revoked = false
               and (i.expires_at is null or i.expires_at > now())
               and (i.max_uses is null or i.uses < i.max_uses)
             order by i.created_at desc
             limit 50) i), '[]'::jsonb);
end;
$$;

-- web_revoke_group_invite: el enlace tiene que ser de ese grupo; `revoke_invite` decide (admin, sin oráculo).
create or replace function public.web_revoke_group_invite(p_group_id text, p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_group_caller_guard();
  if p_token is null or p_token !~ '^[0-9a-f]{32}$'
     or not exists (select 1 from public.group_invites i where i.token = p_token and i.group_id = p_group_id) then
    raise exception 'yala_invalid_invite' using errcode = 'P0001';
  end if;
  return public.revoke_invite(p_token);
end;
$$;

-- ═══ 5 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_create_group(text, text, text, text, text, text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_update_group(text, jsonb, jsonb, text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_update_group_expense(text, uuid, jsonb, jsonb, jsonb, text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_group_expense(text, uuid, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_delete_group_settlement(text, uuid, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_approve_group_member(text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_remove_group_member(text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_leave_group(text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_update_group_member_name(text, text, text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_list_group_invites(text) from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_revoke_group_invite(text, text) from public, anon, authenticated, yala_mcp_reader;

grant execute on function public.web_create_group(text, text, text, text, text, text, text) to yala_web;
grant execute on function public.web_update_group(text, jsonb, jsonb, text, text) to yala_web;
grant execute on function public.web_update_group_expense(text, uuid, jsonb, jsonb, jsonb, text, text) to yala_web;
grant execute on function public.web_delete_group_expense(text, uuid, text) to yala_web;
grant execute on function public.web_delete_group_settlement(text, uuid, text) to yala_web;
grant execute on function public.web_approve_group_member(text, text) to yala_web;
grant execute on function public.web_remove_group_member(text, text) to yala_web;
grant execute on function public.web_leave_group(text) to yala_web;
grant execute on function public.web_update_group_member_name(text, text, text) to yala_web;
grant execute on function public.web_list_group_invites(text) to yala_web;
grant execute on function public.web_revoke_group_invite(text, text) to yala_web;

-- ═══ 6 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  c_rpcs constant text[] := array[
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
    'public.web_revoke_group_invite(text,text)'];
  c_internas constant text[] := array[
    'public.web_group_caller_guard()',
    'public.web_group_apply_or_conflict(text,text,uuid,text,jsonb,jsonb,text,text)',
    'public.web_group_caller_ref(text,text)',
    'public.apply_group_delta(text,text,uuid,text,jsonb,jsonb,text,text,integer)',
    'public.create_group(text,text,text,text,text,text,text,text,boolean,boolean,boolean)',
    'public.approve_member(text,text)',
    'public.remove_member(text,text)',
    'public.leave_group(text)',
    'public.revoke_invite(text)',
    'public.update_member_display_name(text,text,text)'];
  c_tablas constant text[] := array['public.split_groups', 'public.group_members', 'public.split_expenses',
                                    'public.split_shares', 'public.split_settlements', 'public.group_invites'];
  v_sig text;
  v_role text;
  v_priv text;
  v_tabla text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array c_rpcs loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web7_02 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef then
      raise exception 'web7_02 verify: % no es SECURITY DEFINER', v_sig;
    end if;
    if v_config is null or not exists (select 1 from unnest(v_config) c where c like 'search_path=public%') then
      raise exception 'web7_02 verify: % sin search_path=public', v_sig;
    end if;
    if not has_function_privilege('yala_web', v_sig, 'EXECUTE') then
      raise exception 'web7_02 verify: yala_web no puede ejecutar %', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_02 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  -- Las internas y las RPCs de la app, nunca a pelo para la web ni para el conector.
  foreach v_sig in array c_internas loop
    foreach v_role in array array['yala_web', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web7_02 verify: % puede ejecutar la interna %', v_role, v_sig;
      end if;
    end loop;
  end loop;

  -- Ni la web ni el conector escriben las tablas de Grupos a pelo.
  foreach v_tabla in array c_tablas loop
    foreach v_priv in array array['INSERT', 'UPDATE', 'DELETE'] loop
      if has_table_privilege('yala_web', v_tabla, v_priv) or has_table_privilege('yala_mcp_reader', v_tabla, v_priv) then
        raise exception 'web7_02 verify: yala_web o yala_mcp_reader tiene % en %', v_priv, v_tabla;
      end if;
    end loop;
    if has_any_column_privilege('yala_web', v_tabla, 'UPDATE') or has_any_column_privilege('yala_web', v_tabla, 'INSERT') then
      raise exception 'web7_02 verify: yala_web tiene permiso de columna en %', v_tabla;
    end if;
  end loop;

  raise notice 'web7_02 OK · 11 funciones de gestión de Grupos, solo para yala_web; ningún permiso de tabla nuevo';
end $verify$;
