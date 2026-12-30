-- web9_27_paridad_grupos_administrar (2026-12-30) — YAL-878: configurar, administrar, entrar y empezar un grupo con lo que ya se
-- debía, desde Yala web.
--
-- QUÉ GANA LA PERSONA. En la web cambia «Menos pagos», «una sola moneda», el reparto por defecto y el presupuesto del grupo; lo
-- elimina si es suyo y no quedan deudas; se lo deja a otra persona y sale; nombra o quita administradores; pone, cambia y quita
-- saldos iniciales; acepta una invitación y ve los grupos en los que espera respuesta.
--
-- QUÉ HACE.
--   · `web_update_group` (web7_02): la misma, con cuatro ajustes más. «Una sola moneda» y la moneda son solo del dueño, y la
--     moneda solo se cambia con «una sola moneda» encendido, como en el iPhone.
--   · `web_delete_group`: `is_hidden_for_all`, como `GroupService.softDelete`. Solo el dueño y sin deudas de NADIE, contadas de
--     persona a persona (`GroupRoundingResidueLogic`: el céntimo que sobra de un reparto no es una deuda).
--   · `web_transfer_group_and_leave`: el grupo pasa a un miembro activo con cuenta y quien lo creó sale. Todo o nada.
--   · `web_set_group_member_role`: delega en `set_member_role` (g22_01).
--   · `web_save_opening_balance` y `web_delete_opening_balance`: uno por pareja y moneda. Quién puede y el bloqueo por un pago
--     confirmado los decide `opening_balance_guard` (g27_01), que corre también aquí.
--   · `web_join_group`: delega en `join_group` y deja la aceptación de los cuatro puntos de Grupos (`record_groups_consent`).
--   · `web_my_group_requests`: los grupos en los que esperas aprobación o te dijeron que no. Solo TUS filas: nombre, ícono y color,
--     que ya viste en la invitación; ni miembros ni gastos.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, ANTES de desplegar el gateway y la web. Sin ella la web no se rompe: lo
-- nuevo responde que todavía no se puede desde la web y lo demás sigue igual. Exige web7_02, g22_01, g27_01 y g13_01.
-- Idempotente. Marcha atrás: web9_27_paridad_grupos_administrar_rollback.sql. No abre transacción propia.

do $$
declare
  v_sig text;
begin
  foreach v_sig in array array[
    'public.web_group_caller_guard()',
    'public.web_group_write_guard(text)',
    'public.web_group_active_member(text,text)',
    'public.web_group_caller_ref(text,text)',
    'public.web_group_apply_or_conflict(text,text,uuid,text,jsonb,jsonb,text,text)',
    'public.web_update_group(text,jsonb,jsonb,text,text)',
    'public.set_member_role(text,text,text)',
    'public.opening_balance_guard()',
    'public.leave_group(text)',
    'public.server_hlc()',
    'public.join_group(text,text,text,text)',
    'public.record_groups_consent(integer,timestamptz,text)'] loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_27: falta %. No se toca.', v_sig;
    end if;
  end loop;
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'split_groups' and column_name = 'budget_limit_amount') then
    raise exception 'web9_27: falta split_groups.budget_limit_amount (g14_01). No se toca.';
  end if;
end $$;

-- ═══ 1 · Los ajustes del grupo ═══════════════════════════════════════════════════════════════════════════════════════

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
  c_units constant text[] := array['name', 'icon_name', 'color_hex', 'currency_code', 'is_archived', 'simplify_debts',
                                   'show_debts_in_single_currency', 'default_split_type', 'budget_limit_amount'];
  v_owner uuid;
  v_single boolean;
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
       or (v_unit in ('is_archived', 'simplify_debts', 'show_debts_in_single_currency') and jsonb_typeof(v_val) is distinct from 'boolean')
       or (v_unit = 'default_split_type' and coalesce(v_val #>> '{}', '') not in ('equal', 'exact', 'percentage', 'shares'))
       or (v_unit = 'budget_limit_amount'
           and (coalesce(jsonb_typeof(v_val), '') not in ('null', 'number', 'string')
                or (jsonb_typeof(v_val) <> 'null' and not coalesce((v_val #>> '{}') ~ '^[0-9]{1,14}([.][0-9]{1,4})?$' and (v_val #>> '{}')::numeric > 0, false)))) then
      raise exception 'yala_bad_request' using errcode = 'P0001';
    end if;
  end loop;
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || p_group_id, 0));
  -- Archivado, solo se desarchiva (como `GroupSettingsView`, que con el grupo archivado no deja editar nada más).
  if exists (select 1 from public.split_groups g where g.group_id = p_group_id and coalesce(g.is_archived, false))
     and exists (select 1 from jsonb_object_keys(p_field_hlcs) k where k <> 'is_archived') then
    raise exception 'yala_group_archived' using errcode = 'P0001';
  end if;
  -- «Una sola moneda» y la moneda son del dueño, y la moneda solo se cambia con ese ajuste encendido (`GroupSettingsView`).
  select g.owner_user_id, coalesce(g.show_debts_in_single_currency, false) into v_owner, v_single
    from public.split_groups g where g.group_id = p_group_id;
  if (p_field_hlcs ? 'currency_code' or p_field_hlcs ? 'show_debts_in_single_currency') and v_owner is distinct from (select auth.uid()) then
    raise exception 'yala_owner_only' using errcode = 'P0001';
  end if;
  if p_field_hlcs ? 'currency_code'
     and not coalesce((p_fields -> 'show_debts_in_single_currency' ->> 'show_debts_in_single_currency')::boolean, v_single) then
    raise exception 'yala_single_currency_off' using errcode = 'P0001';
  end if;
  return public.web_group_apply_or_conflict('split_groups', p_group_id, null, 'upsert', p_fields, p_field_hlcs, p_key, p_row_hlc);
end;
$$;

-- ═══ 2 · Eliminar, dejar el grupo a otra persona y administradores ═══════════════════════════════════════════════════

-- ¿Queda alguna deuda en el grupo? El saldo de cada quien por moneda, sumado de las partes y los pagos confirmados: el descuadre
-- entre el importe de un gasto y sus partes no llega aquí. Un importe que no se puede leer aborta: se cuenta como con deuda.
create or replace function public.web_group_has_debts(p_group_id text, p_key text)
returns boolean
language sql
stable
security definer
set search_path = public, extensions
as $$
  with deudas as (
    select s.member_key as de, e.paid_by_member_key as a, e.currency_code as moneda,
           extensions.pgp_sym_decrypt(s.amount, p_key)::numeric as importe
      from public.split_shares s
      join public.split_expenses e on e.group_id = s.group_id and e.sync_id = s.expense_id
     where s.group_id = p_group_id and s.deleted = false and e.deleted = false
       and coalesce(e.is_settled, false) = false and s.member_key is distinct from e.paid_by_member_key
    union all
    select st.to_member_key, st.from_member_key, st.currency_code, extensions.pgp_sym_decrypt(st.amount, p_key)::numeric
      from public.split_settlements st
     where st.group_id = p_group_id and st.deleted = false and st.is_confirmed is true
  ), saldos as (
    select de as quien, moneda, -importe as saldo from deudas where importe > 0.01
    union all
    select a, moneda, importe from deudas where importe > 0.01
  )
  select exists (select 1 from saldos group by quien, moneda having abs(sum(saldo)) > 0.01)
$$;

create or replace function public.web_delete_group(p_group_id text, p_key text, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.web_group_caller_guard();
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || coalesce(p_group_id, ''), 0));
  if not public.is_group_admin(p_group_id)
     or not exists (select 1 from public.split_groups g
                     where g.group_id = p_group_id and g.deleted = false and g.owner_user_id = (select auth.uid())) then
    raise exception 'yala_owner_only' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.split_groups g where g.group_id = p_group_id and g.is_hidden_for_all is true) then
    return jsonb_build_object('op', 'upsert', 'already', true);
  end if;
  if public.web_group_has_debts(p_group_id, p_key) then
    raise exception 'yala_group_has_debts' using errcode = 'P0001';
  end if;
  return public.web_group_apply_or_conflict('split_groups', p_group_id, null, 'upsert',
           jsonb_build_object('is_hidden_for_all', jsonb_build_object('is_hidden_for_all', true)),
           jsonb_build_object('is_hidden_for_all', p_row_hlc), p_key, p_row_hlc)
         || jsonb_build_object('already', false);
end;
$$;

-- El grupo pasa a `p_member_key` y quien lo creó sale. Las mismas escrituras que `transfer_group_ownership` (g10_01), con la
-- persona elegida en vez de la primera de la lista, y después `leave_group`.
create or replace function public.web_transfer_group_and_leave(p_group_id text, p_member_key text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_hlc text;
  v_new record;
begin
  perform public.web_group_caller_guard();
  perform pg_advisory_xact_lock(hashtextextended('split_groups|' || coalesce(p_group_id, ''), 0));
  perform 1 from public.split_groups g
    where g.group_id = p_group_id and g.deleted = false and g.owner_user_id = (select auth.uid()) for update;
  if not found or not public.is_group_writer(p_group_id) then
    raise exception 'yala_owner_only' using errcode = 'P0001';
  end if;
  select m.member_key, m.user_id, m.role into v_new from public.group_members m
    where m.group_id = p_group_id and m.member_key = p_member_key and m.deleted = false and m.status = 'active'
    for update;
  if not found then
    raise exception 'yala_member_not_found' using errcode = 'P0001';
  end if;
  if v_new.user_id is null or v_new.user_id = (select auth.uid()) then
    raise exception 'yala_member_not_eligible' using errcode = 'P0001';
  end if;
  v_hlc := public.server_hlc();
  if v_new.role is distinct from 'admin' then
    update public.group_members set role = 'admin', hlc = v_hlc, updated_at = now(),
           field_hlcs = jsonb_set(coalesce(field_hlcs, '{}'::jsonb), '{membership}', to_jsonb(v_hlc))
     where group_id = p_group_id and member_key = p_member_key;
  end if;
  update public.split_groups set owner_user_id = v_new.user_id, hlc = v_hlc, updated_at = now(),
         field_hlcs = jsonb_set(coalesce(field_hlcs, '{}'::jsonb), '{meta}', to_jsonb(v_hlc))
   where group_id = p_group_id;
  return public.leave_group(p_group_id);
end;
$$;

create or replace function public.web_set_group_member_role(p_group_id text, p_member_key text, p_role text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.web_group_write_guard(p_group_id);
  return public.set_member_role(p_group_id, p_member_key, p_role);
end;
$$;

-- ═══ 3 · Saldos iniciales ════════════════════════════════════════════════════════════════════════════════════════════

-- ¿Tiene alguna de esas personas (referencia de la app) un pago confirmado en el grupo? Entonces su saldo inicial no se toca.
create or replace function public.web_group_paid_between(p_group_id text, p_refs text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.split_settlements st
                  where st.group_id = p_group_id and st.deleted = false and st.is_confirmed is true
                    and (st.from_member_key = any (p_refs) or st.to_member_key = any (p_refs)))
$$;

-- Pone un saldo inicial (`p_edit` falso) o cambia el que hay. `p_share`: la única cuota, la de quien debe. `p_replaces`: los de la
-- misma pareja y moneda que la persona aceptó reemplazar; si hay otro que no está ahí, `yala_opening_pair_taken`. Uno bloqueado por
-- un pago confirmado no se reemplaza: al poner otro, va aparte (`setOpeningBalance`).
create or replace function public.web_save_opening_balance(
  p_group_id text,
  p_expense_id uuid,
  p_edit boolean,
  p_fields jsonb,
  p_field_hlcs jsonb,
  p_share jsonb,
  p_replaces uuid[],
  p_key text,
  p_row_hlc text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  c_units constant text[] := array['gmoney', 'expense_description', 'date', 'created_at', 'paid_by_member_key', 'split_type',
                                   'is_settled', 'is_opening_balance', 'last_edited_by_member_key', 'edited_at'];
  v_amount numeric;
  v_currency text;
  v_creditor text := p_fields -> 'paid_by_member_key' ->> 'paid_by_member_key';
  v_gshare jsonb := p_share -> 'fields' -> 'gshare';
  v_debtor text := p_share -> 'fields' -> 'gshare' ->> 'member_key';
  v_sid uuid := (p_share ->> 'sync_id')::uuid;
  v_replaces uuid[] := coalesce(p_replaces, array[]::uuid[]);
  v_other record;
  v_old uuid;
begin
  perform public.web_group_write_guard(p_group_id);
  perform pg_advisory_xact_lock(hashtextextended('opening_balance|' || p_group_id, 0));
  v_amount := (p_fields -> 'gmoney' ->> 'amount')::numeric;
  v_currency := p_fields -> 'gmoney' ->> 'currency_code';
  if p_expense_id is null or p_edit is null or v_sid is null
     or jsonb_typeof(p_fields) is distinct from 'object' or jsonb_typeof(p_field_hlcs) is distinct from 'object'
     or not (p_field_hlcs ?& array['gmoney', 'expense_description', 'date', 'paid_by_member_key', 'split_type', 'is_opening_balance', 'last_edited_by_member_key'])
     or exists (select 1 from jsonb_object_keys(p_field_hlcs) k where not (k = any (c_units)))
     or exists (select 1 from jsonb_object_keys(p_fields) k where not (k = any (c_units)) or not (p_field_hlcs ? k))
     or v_amount is null or v_amount <= 0 or coalesce(v_currency, '') !~ '^[A-Z]{3}$'
     or (p_fields -> 'is_opening_balance' ->> 'is_opening_balance')::boolean is distinct from true
     or coalesce((p_fields -> 'is_settled' ->> 'is_settled')::boolean, false)
     or p_fields -> 'split_type' ->> 'split_type' is distinct from 'exact'
     or length(btrim(coalesce(p_fields -> 'expense_description' ->> 'expense_description', ''))) not between 1 and 120
     or coalesce((p_fields -> 'date' ->> 'date')::timestamptz > now() + interval '1 day', true)
     or not public.web_group_caller_ref(p_group_id, p_fields -> 'last_edited_by_member_key' ->> 'last_edited_by_member_key')
     or v_debtor is null or v_creditor is null or v_debtor = v_creditor
     or not public.web_group_active_member(p_group_id, v_creditor) or not public.web_group_active_member(p_group_id, v_debtor)
     or (v_gshare ->> 'expense_id')::uuid is distinct from p_expense_id or (v_gshare ->> 'amount')::numeric is distinct from v_amount then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  if p_edit then
    if not exists (select 1 from public.split_expenses e where e.group_id = p_group_id and e.sync_id = p_expense_id
                    and e.deleted = false and e.is_opening_balance is true) then
      raise exception 'yala_not_found' using errcode = 'P0001';
    end if;
    -- La pareja de antes la mira el trigger; la nueva, aquí.
    if public.web_group_paid_between(p_group_id, array[v_debtor, v_creditor]) then
      raise exception 'yala_opening_balance_locked' using errcode = 'P0001';
    end if;
  elsif exists (select 1 from public.split_expenses e where e.sync_id = p_expense_id) then
    if exists (select 1 from public.split_expenses e where e.sync_id = p_expense_id and e.group_id = p_group_id
                and e.is_opening_balance is true) then
      return jsonb_build_object('op', 'upsert', 'already', true);
    end if;
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.split_shares s where s.sync_id = v_sid
              and (s.group_id <> p_group_id or s.expense_id is distinct from p_expense_id)) then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;

  if not public.web_group_paid_between(p_group_id, array[v_debtor, v_creditor]) then
    for v_other in
      select e.sync_id from public.split_expenses e
       where e.group_id = p_group_id and e.deleted = false and e.is_opening_balance is true and e.sync_id <> p_expense_id
         and e.currency_code = v_currency
         and exists (select 1 from public.split_shares s where s.group_id = p_group_id and s.expense_id = e.sync_id and s.deleted = false
                      and ((e.paid_by_member_key = v_creditor and s.member_key = v_debtor)
                        or (e.paid_by_member_key = v_debtor and s.member_key = v_creditor)))
       order by e.sync_id
    loop
      if not (v_other.sync_id = any (v_replaces)) then
        raise exception 'yala_opening_pair_taken' using errcode = 'P0001';
      end if;
      perform public.web_delete_opening_balance(p_group_id, v_other.sync_id, p_row_hlc);
    end loop;
  end if;

  for v_old in select s.sync_id from public.split_shares s
                where s.group_id = p_group_id and s.expense_id = p_expense_id and s.deleted = false and s.sync_id <> v_sid order by s.sync_id loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, v_old, 'tombstone', null, null, null, p_row_hlc);
  end loop;
  perform public.web_group_apply_or_conflict('split_expenses', p_group_id, p_expense_id, 'upsert', p_fields, p_field_hlcs, p_key, p_row_hlc);
  perform public.web_group_apply_or_conflict('split_shares', p_group_id, v_sid, 'upsert', p_share -> 'fields', p_share -> 'field_hlcs', p_key, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'already', false);
end;
$$;

create or replace function public.web_delete_opening_balance(p_group_id text, p_expense_id uuid, p_row_hlc text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old uuid;
begin
  perform public.web_group_write_guard(p_group_id);
  if not exists (select 1 from public.split_expenses e where e.group_id = p_group_id and e.sync_id = p_expense_id
                  and e.deleted = false and e.is_opening_balance is true) then
    raise exception 'yala_not_found' using errcode = 'P0001';
  end if;
  -- El gasto primero: el trigger juzga su bloqueo con la pareja todavía entera.
  perform public.web_group_apply_or_conflict('split_expenses', p_group_id, p_expense_id, 'tombstone', null, null, null, p_row_hlc);
  for v_old in select s.sync_id from public.split_shares s
                where s.group_id = p_group_id and s.expense_id = p_expense_id and s.deleted = false order by s.sync_id loop
    perform public.web_group_apply_or_conflict('split_shares', p_group_id, v_old, 'tombstone', null, null, null, p_row_hlc);
  end loop;
  return jsonb_build_object('op', 'tombstone', 'noop', false);
end;
$$;

-- ═══ 4 · Entrar con una invitación ═══════════════════════════════════════════════════════════════════════════════════

-- `p_consent_version`: la versión del texto de Grupos que la persona aceptó en la hoja (`GroupsConsentText.version`). Sin ella no se
-- entra, como en el iPhone.
create or replace function public.web_join_group(p_token text, p_display_name text, p_consent_version integer, p_key text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_r jsonb;
begin
  perform public.web_group_caller_guard();
  if p_token is null or p_token !~ '^[0-9a-f]{32}$' then
    raise exception 'yala_invalid_invite' using errcode = 'P0001';
  end if;
  -- Un grupo eliminado desde la app o desde aquí solo está oculto: `join_group` lo daría por vivo.
  if exists (select 1 from public.group_invites i join public.split_groups g on g.group_id = i.group_id
              where i.token = p_token and i.revoked = false and g.is_hidden_for_all is true) then
    raise exception 'yala_group_deleted' using errcode = 'P0001';
  end if;
  v_r := public.join_group(p_token, p_display_name, p_key, null);
  perform public.record_groups_consent(p_consent_version, now(), 'web-join');
  return v_r;
end;
$$;

create or replace function public.web_my_group_requests(p_key text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions
as $$
begin
  perform public.web_group_caller_guard();
  return coalesce((
    select jsonb_agg(jsonb_build_object('group_id', x.group_id, 'name', x.name, 'icon_name', x.icon_name, 'color_hex', x.color_hex,
                                        'status', x.status, 'updated_at', x.updated_at) order by x.updated_at desc)
      from (select g.group_id, extensions.pgp_sym_decrypt(g.name, p_key) as name, g.icon_name, g.color_hex, m.status, m.updated_at
              from public.group_members m join public.split_groups g on g.group_id = m.group_id
             where m.user_id = (select auth.uid()) and m.deleted = false and m.status in ('pendingApproval', 'rejected')
               and g.deleted = false and coalesce(g.is_hidden_for_all, false) = false
             order by m.updated_at desc limit 50) x), '[]'::jsonb);
end;
$$;

-- ═══ 5 · Permisos y verificación ═════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_group_has_debts(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_group_paid_between(text, text[]) from public, anon, authenticated, yala_mcp_reader, yala_web;

do $grants$
declare
  v_sig text;
  v_f regprocedure;
  v_role text;
begin
  foreach v_sig in array array[
    'web_update_group(text,jsonb,jsonb,text,text)', 'web_delete_group(text,text,text)', 'web_transfer_group_and_leave(text,text)',
    'web_set_group_member_role(text,text,text)', 'web_save_opening_balance(text,uuid,boolean,jsonb,jsonb,jsonb,uuid[],text,text)',
    'web_delete_opening_balance(text,uuid,text)', 'web_join_group(text,text,integer,text)', 'web_my_group_requests(text)'] loop
    execute 'revoke execute on function public.' || v_sig || ' from public, anon, authenticated, yala_mcp_reader';
    execute 'grant execute on function public.' || v_sig || ' to yala_web';
    v_f := ('public.' || v_sig)::regprocedure;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_f, 'EXECUTE') then
        raise exception 'web9_27 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
    if not has_function_privilege('yala_web', v_f, 'EXECUTE')
       or not exists (select 1 from pg_proc p where p.oid = v_f and p.prosecdef and array_to_string(p.proconfig, '|') like '%search_path=public%') then
      raise exception 'web9_27 verify: % sin permiso para yala_web, sin SECURITY DEFINER o sin search_path', v_sig;
    end if;
  end loop;
  foreach v_sig in array array['web_group_has_debts(text,text)', 'web_group_paid_between(text,text[])', 'set_member_role(text,text,text)',
    'join_group(text,text,text,text)', 'record_groups_consent(integer,timestamptz,text)', 'transfer_group_ownership(text)'] loop
    if to_regprocedure('public.' || v_sig) is not null and has_function_privilege('yala_web', 'public.' || v_sig, 'EXECUTE') then
      raise exception 'web9_27 verify: yala_web ejecuta el interno %', v_sig;
    end if;
  end loop;
  raise notice 'web9_27 OK · ajustes, eliminar, dejar el grupo, administradores, saldos iniciales, entrar y solicitudes';
end $grants$;
