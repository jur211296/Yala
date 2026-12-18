-- Imitación mínima de Supabase para probar web6_01 en local.
create role anon nologin; create role authenticated nologin; create role authenticator nologin;
create role supabase_auth_admin nologin; create role yala_mcp_reader nologin; create role yala_web nologin inherit;
grant yala_mcp_reader to yala_web;
create schema auth;
create table auth.users (id uuid primary key);
create table auth.sessions (id uuid primary key, oauth_client_id uuid);
create function auth.jwt() returns jsonb language sql stable as $$ select nullif(current_setting('request.jwt.claims', true), '')::jsonb $$;
create function auth.uid() returns uuid language sql stable as $$ select (auth.jwt() ->> 'sub')::uuid $$;
grant usage on schema public to anon, authenticated, yala_mcp_reader, yala_web;
create table public.profiles (id uuid primary key, kind text not null default 'groups_only', reverse_frozen_at timestamptz);
create function public.yala_is_web_reader() returns boolean language sql stable security definer set search_path = public, auth as $$
  select coalesce(auth.jwt() ->> 'client_id', '') = '03e0f13b-818f-4a93-8e69-701ea6343fda' $$;
revoke all on function public.yala_is_web_reader() from public; grant execute on function public.yala_is_web_reader() to yala_mcp_reader;
create sequence public.seq;
-- (aquí correr.sh inserta las nueve tablas personales, sacadas de supabase-staging.ddl)
grant select on public.tx_items, public.inbox_drafts, public.accounts, public.categories, public.subcategories, public.tags,
  public.budgets, public.scheduled_payments, public.savings_goals to yala_mcp_reader;
grant select, insert, update on public.tx_items to authenticated;
-- apply_delta de imitación: LWW por unidad con HLC, tombstone de fila, noop si llega viejo. SECURITY INVOKER.
create function public.apply_delta(p_entity text, p_sync_id uuid, p_op text, p_fields jsonb, p_field_hlcs jsonb, p_row_hlc text, p_schema_version integer)
returns jsonb language plpgsql as $$
declare v_row jsonb; v_flat jsonb := '{}'; v_fh jsonb; u text; v jsonb; v_win boolean := false; c text; v_set text := '';
begin
  if p_entity <> all (array['tx_items','inbox_drafts','accounts','categories','subcategories','tags','budgets','scheduled_payments','savings_goals']) then raise exception 'entidad'; end if;
  execute format('select to_jsonb(t) from public.%I t where user_id = $1 and sync_id = $2', p_entity) into v_row using auth.uid(), p_sync_id;
  if p_op = 'tombstone' then
    if v_row is null or (v_row->>'hlc') collate "C" >= p_row_hlc collate "C" then return '{"noop":true}'; end if;
    execute format('update public.%I set deleted = true, deleted_hlc = $3, server_seq = nextval(''public.seq'') where user_id = $1 and sync_id = $2', p_entity) using auth.uid(), p_sync_id, p_row_hlc;
    return '{"noop":false,"op":"tombstone"}';
  end if;
  v_fh := coalesce(v_row->'field_hlcs', '{}');
  for u, v in select key, value from jsonb_each(p_fields) loop
    if v_row is null or coalesce(v_fh->>u, '') collate "C" < (p_field_hlcs->>u) collate "C" then
      v_flat := v_flat || v; v_fh := v_fh || jsonb_build_object(u, p_field_hlcs->>u); v_win := true;
    end if;
  end loop;
  if not v_win then return '{"noop":true}'; end if;
  if v_row is null then
    execute format('insert into public.%I select * from jsonb_populate_record(null::public.%I, $1)', p_entity, p_entity)
      using v_flat || jsonb_build_object('user_id', auth.uid(), 'sync_id', p_sync_id, 'hlc', p_row_hlc, 'field_hlcs', v_fh, 'deleted', false, 'server_seq', nextval('public.seq'), 'schema_version', 1, 'updated_at', now());
  else
    for c in select jsonb_object_keys(v_flat) loop v_set := v_set || format('%I = r.%I, ', c, c); end loop;
    execute format('update public.%I t set %s field_hlcs = $3, hlc = greatest(t.hlc collate "C", $4), server_seq = nextval(''public.seq'') from jsonb_populate_record(null::public.%I, $5) r where t.user_id = $1 and t.sync_id = $2', p_entity, v_set, p_entity)
      using auth.uid(), p_sync_id, v_fh, p_row_hlc, v_flat;
  end if;
  return '{"noop":false,"op":"upsert"}';
end $$;
grant execute on function public.apply_delta(text,uuid,text,jsonb,jsonb,text,integer) to authenticated;
revoke execute on function public.apply_delta(text,uuid,text,jsonb,jsonb,text,integer) from public;
