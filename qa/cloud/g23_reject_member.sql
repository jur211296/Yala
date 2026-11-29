-- =====================================================================================================
-- g23 · Grupos de la nube: `reject_member` — rechazar una solicitud SOLO si sigue pendiente (2026-11-28)
--
-- QUÉ GANA EL USUARIO. «Rechazar» una solicitud ya no puede expulsar a alguien que otro admin aprobó desde otro
-- teléfono. Hasta hoy la app rechazaba con `remove_member`, que deja `rejected` a un pendiente pero `removed` a un
-- activo: con el estado viejo en un teléfono —aprobado en el iPad, aún pendiente en el iPhone—, el rechazo del iPhone
-- expulsaba a la persona. Desde `set_member_role` (g22_01) un grupo puede tener varios admins, así que «aprobado en
-- otro aparato» ya no es solo el mismo admin con dos teléfonos (ticket
-- `cloud-group-reject-can-expel-a-member-approved-on-another-device`, lote «Cuenta y gateway 2.3»).
--
-- `public.reject_member(p_group_id text, p_member_key text) returns jsonb`, NUEVA. SECURITY DEFINER con
-- `search_path = public` (molde de `remove_member` / `set_member_role`). Reglas, en este orden:
--   1. sin `auth.uid()`, o quien llama no es admin ACTIVO del grupo (`is_group_admin`) → `yala_not_authorized`;
--   2. candado: las filas de los admins activos y la del objetivo, en UNA sentencia ordenada por `member_key`, y la
--      regla 1 otra vez (el mismo candado que `remove_member` y `set_member_role`, así ninguna de las tres puede cruzar
--      sus bloqueos con otra: todas piden sus filas de `group_members` en una sola sentencia ordenada);
--   3. el objetivo es la fila viva (`deleted = false`) de ese grupo y ese `member_key`; si no → `yala_member_not_found`;
--   4. si NO está `pendingApproval` → devuelve su estado sin escribir nada: `{group_id, member_key, status, changed:
--      false}`. Es el caso del bug: si otro admin ya la aprobó, `status = 'active'` y la persona sigue dentro. Un
--      reintento tras una respuesta perdida cae aquí con `status = 'rejected'`;
--   5. si está pendiente → `status = 'rejected'`, `role = 'member'` (como `remove_member` desde g22_01: un rechazado no
--      conserva un rol de admin), `hlc = server_hlc()`, `updated_at` y `field_hlcs.membership`, y devuelve
--      `{group_id, member_key, status: 'rejected', changed: true}`.
-- `server_seq` lo pone el trigger `stamp_group_seq`; el HLC lo acota `cap_future_hlc` (hlc01). Errores: constantes
-- `yala_*` con errcode P0001, sin interpolar ningún input (el gateway los pasa tal cual como 400 `yala_rpc_error`).
-- La forma de la respuesta es la de `remove_member` más `changed`: la app la decodifica con el mismo tipo.
--
-- QUÉ NO TOCA. Ninguna tabla ni columna, ningún otro RPC (`remove_member` sigue igual: lo usa «Expulsar»), ninguna
-- columna † (no llama a pgcrypto ⇒ el gateway NO le inyecta `p_key`). Sin push: el aviso a la persona lo manda el
-- Worker, y solo con `changed: true`.
--
-- IDEMPOTENTE. `create or replace` + grants. Marcha atrás: `g23_reject_member_rollback.sql` (borra la función).
--
-- Orden de despliegue: este SQL → el Worker con `reject_member` en su allowlist → la app que lo llama. Al revés, el
-- Worker devolvería 404 `unknown rpc` (sin SQL, PostgREST 404 → 502 `yala_unavailable`) y la app enseñaría el error
-- genérico al rechazar; nada se escribe a medias.
-- =====================================================================================================

create or replace function public.reject_member(p_group_id text, p_member_key text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid    uuid := (select auth.uid());
  v_hlc    text;
  v_target record;
begin
  if v_uid is null then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;

  -- 1. Quien llama: admin ACTIVO. Quien no lo es sale aquí, sin bloquear nada de un grupo ajeno.
  if not is_group_admin(p_group_id) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;

  -- 2. Candado de remove_member / set_member_role (admins activos + objetivo, una sentencia ordenada) y la regla 1
  --    otra vez: es otra sentencia y ve lo que confirmó quien tenía el candado antes.
  perform 1 from group_members
    where group_id = p_group_id and deleted = false
      and ((status = 'active' and role = 'admin') or member_key = p_member_key)
    order by member_key
    for update;
  if not is_group_admin(p_group_id) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;

  -- 3. El objetivo, vivo, en cualquier estado: la regla 4 decide con él.
  select * into v_target from group_members
    where group_id = p_group_id and member_key = p_member_key and deleted = false
    for update;
  if v_target.member_key is null then
    raise exception 'yala_member_not_found' using errcode = 'P0001';
  end if;

  -- 4. Ya no está pendiente (otro admin la aprobó, ya estaba rechazada, salió…): nada que escribir, y se dice.
  if v_target.status is distinct from 'pendingApproval' then
    return jsonb_build_object('group_id', p_group_id, 'member_key', p_member_key,
                              'status', v_target.status, 'changed', false);
  end if;

  -- 5. La escritura: rechazada y sin rol de admin, en la unidad `membership`.
  v_hlc := server_hlc();
  update group_members set
    status     = 'rejected',
    role       = 'member',
    hlc        = v_hlc,
    updated_at = now(),
    field_hlcs = jsonb_set(coalesce(field_hlcs, '{}'::jsonb), '{membership}', to_jsonb(v_hlc))
    where group_id = p_group_id and member_key = p_member_key;

  return jsonb_build_object('group_id', p_group_id, 'member_key', p_member_key,
                            'status', 'rejected', 'changed', true);
end $$;

-- Grants de EXECUTE: molde de los RPCs de grupos (revocar de public/anon, otorgar solo a authenticated).
revoke all on function public.reject_member(text, text) from public, anon;
grant execute on function public.reject_member(text, text) to authenticated;

-- Comprobación: aborta la transacción entera si algo no quedó como se espera.
do $$
begin
  if not has_function_privilege('authenticated', 'public.reject_member(text, text)', 'EXECUTE') then
    raise exception 'g23: authenticated no puede ejecutar reject_member';
  end if;
  if has_function_privilege('anon', 'public.reject_member(text, text)', 'EXECUTE') then
    raise exception 'g23: anon puede ejecutar reject_member';
  end if;
  raise notice 'g23 OK · reject_member creada; solo rechaza a quien sigue pendiente';
end;
$$;
