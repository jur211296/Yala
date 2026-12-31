-- Un teléfono v20 y uno v19 (el anterior) sobre las mismas filas. Los corre correr.sh.
create function pg_temp.es(p_que text, p_hay text, p_esperado text) returns void language plpgsql as $$
begin
  if p_hay is distinct from p_esperado then raise exception 'FALLO: % → «%», se esperaba «%»', p_que, p_hay, p_esperado; end if;
end $$;
-- Lo que manda el Worker: cada columna suelta es su propia unidad; `money` viaja entero.
create function pg_temp.sube(p_id text, p_campos jsonb, p_hlc text) returns text language sql as $$
  select public.apply_delta('tx_items', p_id::uuid, 'upsert', p_campos,
    (select jsonb_object_agg(k, p_hlc) from jsonb_object_keys(p_campos) k), p_hlc, 1) ->> 'noop' $$;
create function pg_temp.union_de(p_id text) returns text language sql as $$
  select refund_bag_id from public.tx_items where sync_id = p_id::uuid $$;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
grant usage on schema auth to authenticated;
grant usage on sequence public.seq to authenticated;
set role authenticated;

select pg_temp.es('una fila de antes queda sin unión', pg_temp.union_de('00000000-0000-0000-0000-0000000000f0'), null);

-- v20 une un gasto de 100 con dos devoluciones.
select pg_temp.es('v20 crea el gasto', pg_temp.sube('00000000-0000-0000-0000-0000000000b1',
  '{"note":{"note":"Cena"},"money":{"amount":"-100.0000","currency_code":"PEN"},"refund_bag_id":{"refund_bag_id":"9A0B1C2D-0000-4000-8000-00000000BA60"}}',
  '2026-12-31T10:00:00.000Z-0000-aa'), 'false');
select pg_temp.es('v20 crea la primera devolución', pg_temp.sube('00000000-0000-0000-0000-0000000000b2',
  '{"note":{"note":"Yape Ana"},"refund_bag_id":{"refund_bag_id":"9A0B1C2D-0000-4000-8000-00000000BA60"}}', '2026-12-31T10:01:00.000Z-0000-aa'), 'false');
select pg_temp.es('v20 crea la segunda devolución', pg_temp.sube('00000000-0000-0000-0000-0000000000b3',
  '{"note":{"note":"Yape Luis"},"refund_bag_id":{"refund_bag_id":"9A0B1C2D-0000-4000-8000-00000000BA60"}}', '2026-12-31T10:02:00.000Z-0000-aa'), 'false');
select pg_temp.es('los tres comparten la unión, con sus mayúsculas',
  (select count(*)::text from public.tx_items where refund_bag_id = '9A0B1C2D-0000-4000-8000-00000000BA60'), '3');

-- v19 edita el nombre y el dinero del gasto y de una devolución: no menciona la columna y la unión sigue.
select pg_temp.es('v19 edita el gasto', pg_temp.sube('00000000-0000-0000-0000-0000000000b1',
  '{"note":{"note":"Cena con amigos"},"money":{"amount":"-120.0000","currency_code":"PEN"}}', '2026-12-31T11:00:00.000Z-0000-bb'), 'false');
select pg_temp.es('la edición de v19 entró', (select note || ' ' || amount from public.tx_items where sync_id = '00000000-0000-0000-0000-0000000000b1'),
  'Cena con amigos -120.0000');
select pg_temp.es('la unión del gasto sigue', pg_temp.union_de('00000000-0000-0000-0000-0000000000b1'), '9A0B1C2D-0000-4000-8000-00000000BA60');
select pg_temp.es('el reloj de la unión sigue siendo el de v20',
  (select field_hlcs ->> 'refund_bag_id' from public.tx_items where sync_id = '00000000-0000-0000-0000-0000000000b1'), '2026-12-31T10:00:00.000Z-0000-aa');
select pg_temp.es('v19 edita una devolución', pg_temp.sube('00000000-0000-0000-0000-0000000000b2', '{"note":{"note":"Ana"}}', '2026-12-31T11:01:00.000Z-0000-bb'), 'false');
select pg_temp.es('la unión de la devolución sigue', pg_temp.union_de('00000000-0000-0000-0000-0000000000b2'), '9A0B1C2D-0000-4000-8000-00000000BA60');

-- v19 crea un registro: sin unión.
select pg_temp.es('v19 crea un registro', pg_temp.sube('00000000-0000-0000-0000-0000000000b4', '{"note":{"note":"Taxi"}}', '2026-12-31T11:02:00.000Z-0000-bb'), 'false');
select pg_temp.es('el registro de v19 no tiene unión', pg_temp.union_de('00000000-0000-0000-0000-0000000000b4'), null);

-- v20 quita una devolución: null explícito, y solo si es posterior. Las demás no se mueven.
select pg_temp.es('un null viejo no gana', pg_temp.sube('00000000-0000-0000-0000-0000000000b3', '{"refund_bag_id":{"refund_bag_id":null}}', '2026-12-31T09:00:00.000Z-0000-aa'), 'true');
select pg_temp.es('quitar de este gasto', pg_temp.sube('00000000-0000-0000-0000-0000000000b3', '{"refund_bag_id":{"refund_bag_id":null}}', '2026-12-31T12:00:00.000Z-0000-aa'), 'false');
select pg_temp.es('la devolución quitada queda sin unión', pg_temp.union_de('00000000-0000-0000-0000-0000000000b3'), null);
select pg_temp.es('las otras dos siguen unidas',
  (select count(*)::text from public.tx_items where refund_bag_id = '9A0B1C2D-0000-4000-8000-00000000BA60'), '2');
reset role;

-- El conector y la web leen la columna y no la escriben.
set role yala_mcp_reader;
select pg_temp.es('el conector lee la unión', (select count(refund_bag_id)::text from public.tx_items), '2');
reset role;
set role yala_web;
select pg_temp.es('la web lee la unión', (select count(refund_bag_id)::text from public.tx_items), '2');
reset role;
select pg_temp.es('ni el conector ni la web la escriben', (select string_agg(has_column_privilege(r, 'public.tx_items', 'refund_bag_id', p)::text, ',')
  from unnest(array['yala_mcp_reader', 'yala_web']) r, unnest(array['INSERT', 'UPDATE']) p), 'false,false,false,false');
select pg_temp.es('anon no la lee', has_column_privilege('anon', 'public.tx_items', 'refund_bag_id', 'SELECT')::text, 'false');
select 'CASOS VERDES';
