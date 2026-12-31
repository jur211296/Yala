-- Casos de web9_21. Los corre `correr.sh` sobre una base efímera, NUNCA sobre Supabase.
\set ON_ERROR_STOP on
create function public.t_expect(p_sql text, p_err text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    if sqlerrm like p_err then return; end if;
    raise exception 'FALLO: % → «%» (esperaba «%»)', p_sql, sqlerrm, p_err;
  end;
  raise exception 'FALLO: % no falló (esperaba «%»)', p_sql, p_err;
end $$;
create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end $$;
-- Leer la tabla entera desde el rol de la web, solo para comprobar.
create function public.t_d(p_id text) returns public.inbox_drafts language sql security definer as $$ select * from public.inbox_drafts where sync_id = p_id::uuid $$;
grant execute on function public.t_expect(text, text), public.t_ok(boolean, text), public.t_d(text) to public;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set H '2026-12-30T17:00:00.000Z-0000-0eb0000000000001'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, hlc) values
 (:'U', 'aaaaaaaa-0000-0000-0000-00000000000a', 'BCP', 'PEN', false, :'H0'),
 (:'V', 'aaaaaaaa-0000-0000-0000-00000000000b', 'De otra persona', 'PEN', false, :'H0');
insert into public.categories (user_id, sync_id, name, hlc) values (:'U', 'cccccccc-0000-0000-0000-000000000001', 'Comida', :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (:'U', 'dddddddd-0000-0000-0000-000000000001', 'Supermercado', 'cccccccc-0000-0000-0000-000000000001', :'H0');
insert into public.inbox_drafts (user_id, sync_id, note, amount, status_raw, source_type_raw, hlc) values (:'U', 'ffffffff-0000-0000-0000-000000000009', 'De un correo', -5, 'pending', 'emailAlert', :'H0');
\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set tambo '{"note":"Tambo","amount":"-22.0000","date":"2026-11-14T17:00:00.000Z","account_ref":"aaaaaaaa-0000-0000-0000-00000000000a","subcategory_ref":null,"tag_refs":[],"source_type_raw":"bankStatement","evidence":"TAMBO MIRAFLORES","confidence_amount":"1.0","confidence_date":"1.0","confidence_merchant":"1.0","confidence_subcategory":null,"needs_user_input":["subcategory"]}'
\set D1 'ffffffff-0000-0000-0000-000000000001'
\set D2 'ffffffff-0000-0000-0000-000000000002'
select set_config('request.jwt.claims', :'web', false);

-- 1 · Quién ejecuta.
set role yala_mcp_reader;
select t_expect($$select web_statement_draft_ready()$$, 'permission denied%');
select t_expect($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000001', '{}', 'x')$$, 'permission denied%');
reset role; set role yala_web;
select t_ok((web_statement_draft_ready() ->> 'ready') = 'true', 'la web sabe que está');

-- 2 · Lo que falta se queda en la Bandeja sin categoría (CTA-06).
select t_ok((web_new_statement_draft(:'D1', :'tambo', :'H') ->> 'noop') = 'false', 'se crea');
select t_ok((select status_raw = 'pending' and source_type_raw = 'bankStatement' and amount = -22 and note = 'Tambo' and evidence = 'TAMBO MIRAFLORES' and subcategory_ref is null and needs_user_input::text like '%subcategory%' and account_ref = 'aaaaaaaa-0000-0000-0000-00000000000a' and created_at is not null from t_d(:'D1')), 'como el del iPhone');
select t_ok((web_new_statement_draft(:'D1', :'tambo'::jsonb || '{"amount":"-99.0000"}', :'H') ->> 'reason') = 'exists', 'repetirlo no lo duplica');
select t_ok((select amount = -22 from t_d(:'D1')), 'ni lo cambia');

-- 3 · Una compra en cuotas, con su categoría y sus cuotas en la última línea.
select t_ok((web_new_statement_draft(:'D2', :'tambo'::jsonb || '{"note":"Oechsle","amount":"-1200.0000","subcategory_ref":"dddddddd-0000-0000-0000-000000000001","needs_user_input":[],"evidence":"OECHSLE CUOTA 03/06\ncuotas:6:0.35:2026-09-10"}', :'H') ->> 'noop') = 'false', 'la compra completa');
select t_ok((select evidence like '%cuotas:6:0.35:2026-09-10' and subcategory_ref is not null from t_d(:'D2')), 'con sus cuotas');

-- 4 · Lo que no se puede.
select t_expect(format($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000003', %L::jsonb || '{"source_type_raw":"emailAlert"}', 'x')$$, :'tambo'), '%yala_bad_request%');
select t_expect(format($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000003', %L::jsonb || '{"amount":"0"}', 'x')$$, :'tambo'), '%yala_bad_request%');
select t_expect(format($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000003', %L::jsonb || '{"account_ref":null}', 'x')$$, :'tambo'), '%yala_bad_request%');
select t_expect(format($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000003', %L::jsonb || '{"account_ref":"aaaaaaaa-0000-0000-0000-00000000000b"}', 'x')$$, :'tambo'), '%yala_bad_request%');
select t_expect(format($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000003', %L::jsonb || '{"status_raw":"approved"}', 'x')$$, :'tambo'), '%yala_bad_request%');
select t_expect(format($$select web_new_statement_draft('ffffffff-0000-0000-0000-000000000009', %L::jsonb, 'x')$$, :'tambo'), '%yala_conflict%');
select t_ok((select sync_id is null from t_d('ffffffff-0000-0000-0000-000000000003')), 'y no queda nada');
reset role;
select 'TODO VERDE';
