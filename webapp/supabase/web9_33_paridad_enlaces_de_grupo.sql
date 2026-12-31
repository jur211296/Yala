-- web9_33_paridad_enlaces_de_grupo (2026-12-31) — YAL-892 (GRU-23): ver desde el iPhone los enlaces de invitación que siguen vivos.
--
-- QUÉ GANA LA PERSONA. En Miembros, quien administra el grupo ve qué enlaces sirven todavía, cuándo caducan y cuántas veces se
-- usaron, y revoca el que no quiere que siga circulando. En Yala web ya se puede.
--
-- QUÉ HACE. `list_group_invites`: los enlaces sin revocar, sin caducar y con usos, solo para un administrador activo del grupo. Es la
-- misma lectura que `web_list_group_invites` (web7_02), que solo puede llamar la web. Lee; no escribe nada. Revocar ya existe
-- (`revoke_invite`) y no cambia. El token viaja porque es lo que se comparte y lo que se revoca, y solo a quien ya puede crear enlaces.
--
-- PRODUCCIÓN. La aplica Dan: staging, después producción, y DESPUÉS despliega el gateway (que la admite en `/groups/rpc`). Sin ella la
-- app no se rompe: la sección de enlaces no sale y Miembros queda como hoy. Idempotente. Marcha atrás:
-- web9_33_paridad_enlaces_de_grupo_rollback.sql. No abre transacción propia.

do $$
begin
  if to_regprocedure('public.is_group_admin(text)') is null or to_regclass('public.group_invites') is null then
    raise exception 'web9_33: falta el molde de Grupos (is_group_admin, group_invites). No se toca.';
  end if;
end $$;

create or replace function public.list_group_invites(p_group_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if (select auth.uid()) is null or p_group_id is null or not public.is_group_admin(p_group_id) then
    raise exception 'yala_not_authorized' using errcode = 'P0001';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('token', i.token, 'created_at', i.created_at, 'expires_at', i.expires_at,
                                        'uses', i.uses, 'max_uses', i.max_uses) order by i.created_at desc)
      from (select * from public.group_invites g
             where g.group_id = p_group_id and g.revoked = false
               and (g.expires_at is null or g.expires_at > now())
               and (g.max_uses is null or g.uses < g.max_uses)
             order by g.created_at desc
             limit 50) i), '[]'::jsonb);
end;
$$;

revoke all on function public.list_group_invites(text) from public, anon;
grant execute on function public.list_group_invites(text) to authenticated;
