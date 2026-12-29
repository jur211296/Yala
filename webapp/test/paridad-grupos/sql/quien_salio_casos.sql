-- Casos de web9_04 (editar un gasto con quien ya salió, GRU-04). Los corre `test/paridad/sql/grupos_gestion.sh` detrás de los
-- de web8_03, con su andamiaje y su gasto: Ana y Dani a 30 cada uno. Beto y Caro ya no están en el grupo y nunca
-- estuvieron en este gasto. Cada fallo sale como «FALLO …».
\pset tuples_only on
\pset format unaligned

-- Editar mandando también quién pagó (el gateway lo omite si no cambia).
create function prueba.editar_pagador(p_paga text, p_partes jsonb) returns jsonb language plpgsql as $$
declare
  v_h text := prueba.h();
begin
  return public.web_update_group_expense(prueba.r('G'), prueba.r('E')::uuid,
    jsonb_build_object('gmoney', jsonb_build_object('amount', 60, 'currency_code', 'PEN'),
                       'paid_by_member_key', jsonb_build_object('paid_by_member_key', prueba.r('ref' || p_paga)),
                       'last_edited_by_member_key', jsonb_build_object('last_edited_by_member_key', prueba.r('refA'))),
    (select jsonb_object_agg(u, v_h) from unnest(array['gmoney','paid_by_member_key','last_edited_by_member_key']) u),
    (select jsonb_agg(jsonb_build_object('sync_id', p ->> 'id',
              'fields', jsonb_build_object('gshare', jsonb_build_object('expense_id', prueba.r('E'), 'member_key', prueba.r('ref' || (p ->> 'k')), 'amount', (p ->> 'a')::numeric)),
              'field_hlcs', jsonb_build_object('gshare', v_h))) from jsonb_array_elements(p_partes) p),
    prueba.r('K'), v_h);
end $$;
grant execute on function prueba.editar_pagador(text, jsonb) to yala_web;
create function prueba.paga() returns text language sql stable security definer set search_path = public as $$
  select e.paid_by_member_key from public.split_expenses e where e.sync_id = prueba.r('E')::uuid
$$;
grant execute on function prueba.paga() to yala_web;

-- Dani paga y después sale del grupo.
set role yala_web;
select prueba.como(prueba.r('A'));
select prueba.editar_pagador('D', '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":30}]');
reset role;
update public.group_members set status = 'left' where group_id = prueba.r('G') and member_key = prueba.r('D');

set role yala_web;
select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":30}]');
select prueba.ok(prueba.cuotas() = 'A7=30 D8=30', 'quien salió conserva su parte: ' || prueba.cuotas());
select prueba.editar_pagador('D', '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":20},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":40}]');
select prueba.ok(prueba.cuotas() = 'A7=20 D8=40' and prueba.paga() = prueba.r('refD'), 'y sigue siendo quien pagó: ' || prueba.cuotas());

select prueba.falla($$select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c3-4222-8333-444455556661","k":"B","a":30}]')$$,
                    'yala_bad_request', 'quien salió y no estaba en el gasto no entra');
select prueba.falla($$select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c3-4222-8333-444455556662","k":"C","a":30}]')$$,
                    'yala_bad_request', 'a quien quitaron y no estaba en el gasto, tampoco');
select prueba.falla($$select prueba.editar_pagador('B', '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":60}]')$$,
                    'yala_bad_request', 'ni paga quien salió y no estaba en el gasto');
select prueba.falla(format($$select public.web_update_group_expense(%L, %L, %L, %L, %L, %L, %L)$$, prueba.r('G'), prueba.r('E'),
                    jsonb_build_object('gmoney', '{"amount":60,"currency_code":"PEN"}'::jsonb, 'last_edited_by_member_key', jsonb_build_object('last_edited_by_member_key', prueba.r('refA'))),
                    jsonb_build_object('gmoney', prueba.h(), 'last_edited_by_member_key', prueba.h()),
                    jsonb_build_array(jsonb_build_object('sync_id', '0f8e2c1a-00c3-4222-8333-444455556663', 'fields',
                      jsonb_build_object('gshare', jsonb_build_object('expense_id', prueba.r('E'), 'amount', 60)))), prueba.r('K'), prueba.h()),
                    'yala_bad_request', 'una cuota sin miembro no vale');
select prueba.ok(prueba.cuotas() = 'A7=20 D8=40', 'lo rechazado no deja nada: ' || prueba.cuotas());

-- Sin cuota pero como pagador sigue en el gasto; fuera de las dos cosas, ya no vuelve.
select prueba.editar_pagador('D', '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":60}]');
select prueba.editar_pagador('D', '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":30}]');
select prueba.ok(prueba.cuotas() = 'A7=30 D8=30', 'quien pagó puede volver a tener parte: ' || prueba.cuotas());
select prueba.editar_pagador('A', '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":60}]');
select prueba.falla($$select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":30}]')$$,
                    'yala_bad_request', 'quien salió y ya no está en el gasto no vuelve');

-- Para la marcha atrás: Dani, fuera del grupo, vuelve a tener parte.
reset role;
update public.group_members set status = 'active' where group_id = prueba.r('G') and member_key = prueba.r('D');
set role yala_web;
select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":30},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":30}]');
reset role;
update public.group_members set status = 'left' where group_id = prueba.r('G') and member_key = prueba.r('D');
\echo 'casos web9_04: verdes'
