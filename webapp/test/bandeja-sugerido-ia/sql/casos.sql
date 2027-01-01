-- Un teléfono v21 y uno v20 (el anterior) sobre los mismos pendientes, y quién lee la marca. Los corre correr.sh.
create function pg_temp.es(p_que text, p_hay text, p_esperado text) returns void language plpgsql as $$
begin
  if p_hay is distinct from p_esperado then raise exception 'FALLO: % → «%», se esperaba «%»', p_que, p_hay, p_esperado; end if;
end $$;
create function pg_temp.sube(p_id text, p_campos jsonb, p_hlc text) returns text language sql as $$
  select public.apply_delta('inbox_drafts', p_id::uuid, 'upsert', p_campos,
    (select jsonb_object_agg(k, p_hlc) from jsonb_object_keys(p_campos) k), p_hlc, 1) ->> 'noop' $$;
create function pg_temp.marca_de(p_id text) returns text language sql as $$
  select ai_suggestion_raw from public.inbox_drafts where sync_id = p_id::uuid $$;
create function pg_temp.lee(p_columna text) returns text language plpgsql as $$
declare v bigint;
begin
  execute format('select count(%I) from public.inbox_drafts', p_columna) into v;
  return v::text;
exception when insufficient_privilege then return 'sin permiso';
end $$;
create function pg_temp.escribe() returns text language plpgsql as $$
begin
  update public.inbox_drafts set ai_suggestion_raw = 'x:y';
  return 'escribió';
exception when insufficient_privilege then return 'sin permiso';
end $$;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
grant usage on schema auth to authenticated;
grant usage on sequence public.seq to authenticated;
set role authenticated;

select pg_temp.es('un pendiente de antes queda sin marca', pg_temp.marca_de('00000000-0000-0000-0000-0000000000f0'), null);
select pg_temp.es('v21 sube un pendiente con su marca', pg_temp.sube('00000000-0000-0000-0000-0000000000b1',
  '{"note":{"note":"Tambo"},"ai_suggestion_raw":{"ai_suggestion_raw":"A-1:S-1"}}', '2026-12-31T10:00:00.000Z-0000-aa'), 'false');
select pg_temp.es('la marca llega tal cual', pg_temp.marca_de('00000000-0000-0000-0000-0000000000b1'), 'A-1:S-1');
select pg_temp.es('v20 edita el nombre', pg_temp.sube('00000000-0000-0000-0000-0000000000b1',
  '{"note":{"note":"Tambo Pardo"}}', '2026-12-31T11:00:00.000Z-0000-bb'), 'false');
select pg_temp.es('la edición de v20 entró', (select note from public.inbox_drafts where sync_id = '00000000-0000-0000-0000-0000000000b1'), 'Tambo Pardo');
select pg_temp.es('y la marca sigue', pg_temp.marca_de('00000000-0000-0000-0000-0000000000b1'), 'A-1:S-1');
select pg_temp.es('v20 crea un pendiente', pg_temp.sube('00000000-0000-0000-0000-0000000000b2', '{"note":{"note":"Taxi"}}', '2026-12-31T11:01:00.000Z-0000-bb'), 'false');
select pg_temp.es('sin marca', pg_temp.marca_de('00000000-0000-0000-0000-0000000000b2'), null);
select pg_temp.es('la marca anterior de un pendiente sube sola', pg_temp.sube('00000000-0000-0000-0000-0000000000f0',
  '{"ai_suggestion_raw":{"ai_suggestion_raw":":S-2"}}', '2026-12-31T12:00:00.000Z-0000-aa'), 'false');
select pg_temp.es('sin tocar lo demás', (select note || ' ' || ai_suggestion_raw from public.inbox_drafts where sync_id = '00000000-0000-0000-0000-0000000000f0'), 'de antes :S-2');
reset role;

-- La web la lee y no la escribe; el conector y quien no ha entrado, ni la leen.
set role yala_web;
select pg_temp.es('la web lee la marca', pg_temp.lee('ai_suggestion_raw'), '2');
select pg_temp.es('la web no la escribe', pg_temp.escribe(), 'sin permiso');
reset role;
set role yala_mcp_reader;
select pg_temp.es('el conector no lee la marca', pg_temp.lee('ai_suggestion_raw'), 'sin permiso');
select pg_temp.es('el conector sigue leyendo lo suyo', pg_temp.lee('note'), '3');
reset role;
set role anon;
select pg_temp.es('sin entrar no se lee', pg_temp.lee('ai_suggestion_raw'), 'sin permiso');
reset role;
select 'CASOS VERDES';
