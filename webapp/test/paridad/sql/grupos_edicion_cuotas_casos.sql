-- Casos de web8_03 (editar un gasto desde la web conserva la cuota de cada persona). Los corre `grupos_gestion.sh` detrás de
-- los de web7_02, con su mismo andamiaje y su grupo: quedan Ana y Dani. Cada fallo sale como «FALLO …».
\pset tuples_only on
\pset format unaligned

update prueba.v set v = '0f8e2c1a-cccc-4222-8333-444455556666' where k = 'E';
create function prueba.cuotas() returns text language sql stable security definer set search_path = public, extensions as $$
  select string_agg(case when s.member_key = prueba.r('refA') then 'A' when s.member_key = prueba.r('refD') then 'D' else '?' end
                    || right(s.sync_id::text, 1) || '=' || pgp_sym_decrypt(s.amount, prueba.r('K'))::numeric::float8, ' ' order by s.sync_id)
    from public.split_shares s where s.expense_id = prueba.r('E')::uuid and not s.deleted
$$;
grant execute on function prueba.cuotas() to yala_web;

set role yala_web;
select prueba.como(prueba.r('A'));
select public.web_add_group_expense(prueba.r('G'), prueba.r('E')::uuid,
  jsonb_build_object('gmoney', jsonb_build_object('amount', 90, 'currency_code', 'PEN'),
                     'expense_description', jsonb_build_object('expense_description', 'Taxi'),
                     'date', jsonb_build_object('date', '2026-12-20T20:00:00Z'),
                     'paid_by_member_key', jsonb_build_object('paid_by_member_key', prueba.r('refA')),
                     'split_type', jsonb_build_object('split_type', 'equal')),
  (select jsonb_object_agg(u, prueba.h()) from unnest(array['gmoney','expense_description','date','paid_by_member_key','split_type']) u),
  jsonb_build_array(
    jsonb_build_object('sync_id', '0f8e2c1a-00c1-4222-8333-444455556661', 'fields', jsonb_build_object('gshare',
      jsonb_build_object('expense_id', prueba.r('E'), 'member_key', prueba.r('refA'), 'amount', 45)), 'field_hlcs', jsonb_build_object('gshare', prueba.h())),
    jsonb_build_object('sync_id', '0f8e2c1a-00c1-4222-8333-444455556662', 'fields', jsonb_build_object('gshare',
      jsonb_build_object('expense_id', prueba.r('E'), 'member_key', prueba.r('refD'), 'amount', 45)), 'field_hlcs', jsonb_build_object('gshare', prueba.h()))),
  prueba.r('K'), prueba.h());

select prueba.editar('A', 100, '[{"id":"0f8e2c1a-00c1-4222-8333-444455556661","k":"A","a":70},{"id":"0f8e2c1a-00c1-4222-8333-444455556662","k":"D","a":30}]');
select prueba.ok(prueba.cuotas() = 'A1=70 D2=30', 'cada persona conserva su cuota, con el importe nuevo: ' || prueba.cuotas());
select prueba.editar('A', 100, '[{"id":"0f8e2c1a-00c1-4222-8333-444455556661","k":"A","a":100}]');
select prueba.ok(prueba.cuotas() = 'A1=100', 'quien sale pierde la suya: ' || prueba.cuotas());
select prueba.editar('A', 80, '[{"id":"0f8e2c1a-00c1-4222-8333-444455556661","k":"A","a":40},{"id":"0f8e2c1a-00c1-4222-8333-444455556662","k":"D","a":40}]');
select prueba.ok(prueba.cuotas() = 'A1=40 D2=40', 'quien vuelve recupera su fila: ' || prueba.cuotas());

select prueba.falla($$select prueba.editar('A', 80, '[{"id":"0f8e2c1a-00c1-4222-8333-444455556662","k":"A","a":80}]')$$,
                    'yala_bad_request', 'la cuota de otra persona no vale');
select prueba.falla($$select prueba.editar('A', 80, '[{"id":"0f8e2c1a-0021-4222-8333-444455556666","k":"A","a":80}]')$$,
                    'yala_bad_request', 'la cuota de otro gasto no vale');
select prueba.falla($$select prueba.editar('A', 80, '[{"id":"0f8e2c1a-00c1-4222-8333-444455556669","k":"A","a":40},{"id":"0f8e2c1a-00c1-4222-8333-444455556669","k":"D","a":40}]')$$,
                    'yala_bad_request', 'dos personas con el mismo id');
select prueba.falla($$select prueba.editar('A', 80, '[{"id":"0f8e2c1a-00c1-4222-8333-444455556661","k":"A","a":80}]', '2020-01-01T00:00:00.000Z-0000-aaaaaaaaaaaaaaaa')$$,
                    'yala_conflict', 'un reloj viejo aborta TODO');
select prueba.ok(prueba.cuotas() = 'A1=40 D2=40', 'lo rechazado no deja nada: ' || prueba.cuotas());

-- El gateway de antes manda ids nuevos: sigue valiendo.
select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":30}]');
select prueba.ok(prueba.cuotas() = 'A7=30 D8=30', 'ids nuevos, como antes: ' || prueba.cuotas());
reset role;
\echo 'casos web8_03: verdes'
