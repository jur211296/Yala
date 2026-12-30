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
-- La fila entera, como dueño: el rol de la web no lee todas las tablas.
create function public.t_r(p_t text, p_id text) returns jsonb language plpgsql security definer as $$
declare v jsonb; begin execute format('select to_jsonb(t) from public.%I t where sync_id = $1', p_t) into v using p_id::uuid; return v; end $$;
grant execute on function public.t_expect(text, text), public.t_ok(boolean, text), public.t_r(text, text) to public;

\set U '11111111-1111-1111-1111-111111111111'
\set V '22222222-2222-2222-2222-222222222222'
\set H0 '2026-12-17T09:00:00.000Z-0000-0000000000000001'
\set H '2026-12-29T17:00:00.000Z-0000-0eb0000000000001'
\set COMIDA 'cccccccc-0000-0000-0000-000000000001'
\set OCIO 'cccccccc-0000-0000-0000-000000000002'
\set OTROS 'cccccccc-0000-0000-0000-000000000003'
\set GRUPOS 'cccccccc-0000-0000-0000-000000000004'
\set SUELDO 'cccccccc-0000-0000-0000-000000000005'
\set VACIA 'cccccccc-0000-0000-0000-000000000006'
\set CAFE 'dddddddd-0000-0000-0000-000000000001'
\set REST 'dddddddd-0000-0000-0000-000000000002'
\set CINE 'dddddddd-0000-0000-0000-000000000003'
\set AJUSTE 'dddddddd-0000-0000-0000-000000000004'
\set TUPARTE 'dddddddd-0000-0000-0000-000000000005'
\set NOMINA 'dddddddd-0000-0000-0000-000000000006'
\set LUZ 'dddddddd-0000-0000-0000-000000000007'
\set SOLA 'dddddddd-0000-0000-0000-000000000008'
\set MIA 'dddddddd-0000-0000-0000-000000000009'
\set OCULTA 'dddddddd-0000-0000-0000-00000000000a'
insert into auth.users values (:'U'), (:'V');
insert into public.profiles values (:'U', 'complete', null), (:'V', 'complete', null);
insert into public.categories (user_id, sync_id, name, is_income, is_system, is_visible, color_hex, hlc) values
 (:'U', :'COMIDA', 'Comida', false, false, true, '#FF9500', :'H0'), (:'U', :'OCIO', 'Ocio', false, false, true, '#0EA5E9', :'H0'),
 (:'U', :'OTROS', 'Otros', false, false, true, '#888888', :'H0'), (:'U', :'GRUPOS', 'Grupos', false, true, true, '#888888', :'H0'),
 (:'U', :'SUELDO', 'Ingresos', true, false, true, '#22C55E', :'H0'), (:'U', :'VACIA', 'Vacía', false, null, true, '#22C55E', :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, is_default_seed, is_system, is_visible, hlc) values
 (:'U', :'CAFE', 'Café', :'COMIDA', true, false, true, :'H0'), (:'U', :'REST', 'Restaurantes', :'COMIDA', true, false, true, :'H0'),
 (:'U', :'CINE', 'Cine', :'OCIO', true, false, true, :'H0'), (:'U', :'AJUSTE', 'Balance adjustments', :'OTROS', true, false, true, :'H0'),
 (:'U', :'TUPARTE', 'Tu parte', :'GRUPOS', true, true, true, :'H0'), (:'U', :'NOMINA', 'Nómina', :'SUELDO', true, false, true, :'H0'),
 (:'U', :'LUZ', 'Luz', :'OTROS', true, false, true, :'H0'), (:'U', :'SOLA', 'Sola', :'VACIA', false, null, true, :'H0'),
 (:'U', :'MIA', 'Transferencia entre cuentas', :'OCIO', false, false, true, :'H0'), (:'U', :'OCULTA', 'Escondida', :'OCIO', false, false, false, :'H0'),
 (:'U', 'dddddddd-0000-0000-0000-0000000000a1', 'A', :'OCIO', false, false, true, :'H0'), (:'U', 'dddddddd-0000-0000-0000-0000000000b1', 'B', :'OCIO', false, false, true, :'H0');
insert into public.tags (user_id, sync_id, name, hlc) values (:'U', 'eeeeeeee-0000-0000-0000-000000000001', 'Viaje', :'H0'), (:'U', 'eeeeeeee-0000-0000-0000-000000000002', 'Trabajo', :'H0'),
 (:'U', 'eeeeeeee-0000-0000-0000-000000000003', 'Una etiqueta de antes con muchas letras', :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, category_ref, subcategory_ref, tag_refs, split_expense_id, transfer_pair_id, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000001', -10, 'PEN', '2026-12-10T05:00:00Z', :'COMIDA', :'CAFE', array['eeeeeeee-0000-0000-0000-000000000001', 'eeeeeeee-0000-0000-0000-000000000002']::uuid[], null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000002', -20, 'PEN', '2026-12-10T05:00:00Z', null, :'REST', array['eeeeeeee-0000-0000-0000-000000000001']::uuid[], null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000003', -30, 'PEN', '2026-12-10T05:00:00Z', :'COMIDA', null, null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000004', -40, 'PEN', '2026-12-10T05:00:00Z', :'OTROS', :'LUZ', null, 'G1', null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000005', -50, 'PEN', '2026-12-10T05:00:00Z', :'OTROS', :'LUZ', null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000006', -60, 'PEN', '2026-12-10T05:00:00Z', :'OCIO', :'MIA', null, null, null, :'H0'),
 (:'U', 'bbbbbbbb-0000-0000-0000-000000000007', -70, 'PEN', '2026-12-10T05:00:00Z', :'OCIO', 'dddddddd-0000-0000-0000-0000000000a1', null, null, null, :'H0');
insert into public.scheduled_payments (user_id, sync_id, name, amount, currency_code, subcategory_ref, tag_refs, hlc) values
 (:'U', '99999999-0000-0000-0000-000000000001', 'Menú', 15, 'PEN', :'CAFE', array['eeeeeeee-0000-0000-0000-000000000001']::uuid[], :'H0'),
 (:'U', '99999999-0000-0000-0000-000000000002', 'Recibo', 80, 'PEN', :'LUZ', null, :'H0');
insert into public.favorite_payments (user_id, sync_id, name, amount, subcategory_ref, tag_refs, hlc) values (:'U', '88888888-0000-0000-0000-000000000001', 'Cafecito', 7, :'CAFE', array['eeeeeeee-0000-0000-0000-000000000001']::uuid[], :'H0');
insert into public.inbox_drafts (user_id, sync_id, amount, status_raw, subcategory_ref, tag_refs, hlc) values
 (:'U', 'ffffffff-0000-0000-0000-000000000001', -5, 'pending', :'REST', array['eeeeeeee-0000-0000-0000-000000000001']::uuid[], :'H0'), (:'U', 'ffffffff-0000-0000-0000-000000000002', -5, 'approved', :'REST', null, :'H0');
insert into public.merchant_memory (user_id, sync_id, merchant_canonical, subcategory_ref, hlc) values (:'U', '66666666-0000-0000-0000-000000000001', 'starbucks', :'CAFE', :'H0');
insert into public.cashflow_lines (user_id, sync_id, name, is_enabled, category_ref, subcategory_ref, plan_ref, hlc) values
 (:'U', '55555555-0000-0000-0000-000000000001', 'Café', true, :'COMIDA', :'CAFE', '44444444-0000-0000-0000-000000000001', :'H0'),
 (:'U', '55555555-0000-0000-0000-000000000002', 'Comida', true, :'COMIDA', null, '44444444-0000-0000-0000-000000000001', :'H0'),
 (:'U', '55555555-0000-0000-0000-000000000003', 'Cine', true, :'OCIO', :'CINE', '44444444-0000-0000-0000-000000000001', :'H0');
insert into public.budgets (user_id, sync_id, name, currency_code, limit_amount, natures, subcategory_ids, account_ids, tag_refs, category_id, hlc) values
 (:'U', '77777777-0000-0000-0000-000000000001', 'Comer', 'PEN', 800, array['esencial'], array[:'CAFE', :'REST']::uuid[], array['aaaaaaaa-0000-0000-0000-000000000001']::uuid[], array['eeeeeeee-0000-0000-0000-000000000001']::uuid[], :'COMIDA', :'H0'),
 (:'U', '77777777-0000-0000-0000-000000000002', 'Luz y cine', 'PEN', 100, null, array[:'LUZ', :'CINE']::uuid[], null, null, null, :'H0');

\set web '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'
\set otra '{"sub":"22222222-2222-2222-2222-222222222222","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'

-- 1 · Quién puede.
select set_config('request.jwt.claims', :'web', false);
set role yala_mcp_reader;
select t_expect($$select web_category_contents('category', 'cccccccc-0000-0000-0000-000000000001')$$, 'permission denied%');
reset role; set role yala_web;
select t_expect($$select web_category_inventory('11111111-1111-1111-1111-111111111111', 'category', 'cccccccc-0000-0000-0000-000000000001', false)$$, 'permission denied%');
select t_expect($$select web_personal_apply('merchant_memory', '66666666-0000-0000-0000-000000000001', 'tombstone', null, 'x')$$, 'permission denied%');
select set_config('request.jwt.claims', :'otra', false);
select t_expect(format('select web_category_contents(%L, %L)', 'category', :'COMIDA'), 'yala_not_found');
select t_expect(format('select web_remove_category(%L, %L, %L, null, null, %L)', 'category', :'VACIA', 'empty', :'H'), 'yala_not_found');
select t_expect(format('select web_remove_tag(%L, %L)', 'eeeeeeee-0000-0000-0000-000000000001', :'H'), 'yala_not_found');
select set_config('request.jwt.claims', :'web', false);

-- 2 · Lo que cuelga: los registros con la categoría o con una de sus subcategorías, sin repetir.
select t_ok((select (c ->> 'records')::int = 3 and (c ->> 'scheduled')::int = 1 and (c ->> 'favorites')::int = 1 and (c ->> 'drafts')::int = 1
  and (c ->> 'budgets')::int = 1 and (c ->> 'budgets_only')::int = 1 and not (c ->> 'protected')::boolean from web_category_contents('category', :'COMIDA') c), 'Comida: 3 registros y lo demás');
select t_ok((select (c ->> 'records')::int = 2 and (c ->> 'only_move')::boolean and (c ->> 'budgets_only')::int = 0 from web_category_contents('subcategory', :'LUZ') c), 'Luz: 2, y uno es de Grupos');

-- 3 · Lo de sistema: «Grupos», y la que guarda los ajustes de saldo, en cualquier idioma. Una tuya con ese nombre es normal.
select t_ok((web_category_contents('category', :'GRUPOS') ->> 'protected')::boolean, 'Grupos es de sistema');
select t_ok((web_category_contents('category', :'OTROS') ->> 'protected')::boolean, 'Otros guarda los ajustes de saldo');
select t_ok((web_category_contents('subcategory', :'AJUSTE') ->> 'protected')::boolean, 'Balance adjustments');
select t_ok((web_category_contents('subcategory', :'TUPARTE') ->> 'protected')::boolean, 'la de los grupos');
select t_ok(not (web_category_contents('subcategory', :'MIA') ->> 'protected')::boolean, 'una tuya que se llama igual');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'OTROS', 'move', :'CINE', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, null, null, %L)', 'category', :'GRUPOS', 'empty', :'H'), 'yala_not_allowed');
select t_expect(format('select web_upsert_category(%L, %L, %L)', :'GRUPOS', '{"name":{"name":"Mis grupos"}}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_upsert_category(%L, %L, %L)', :'GRUPOS', '{"is_visible":{"is_visible":false}}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_upsert_subcategory(%L, %L, %L)', :'TUPARTE', '{"color_hex":{"color_hex":"#000000"}}', :'H'), 'yala_not_allowed');
select t_expect(format('select web_upsert_subcategory(%L, %L, %L)', 'dddddddd-0000-0000-0000-0000000000c1', format('{"name":{"name":"X"},"category_ref":{"category_ref":"%s"}}', :'GRUPOS'), :'H'), 'yala_not_allowed');
select t_ok((web_upsert_category(:'COMIDA', '{"color_hex":{"color_hex":"#22C55E"}}', :'H') ->> 'created') = 'false', 'una normal se edita');
select t_ok((web_upsert_subcategory(:'CAFE', '{"color_hex":{"color_hex":"#22C55E"}}', :'H') ->> 'created') = 'false', 'y su subcategoría');

-- Renombrarla en la web le quitaría la protección; el color sí. Y si un iPhone ya la renombró, se la reconoce por lo que guarda.
select t_expect(format('select web_upsert_subcategory(%L, %L, %L)', :'AJUSTE', '{"name":{"name":"Ajustes"}}', :'H'), 'yala_not_allowed');
select t_ok((web_upsert_subcategory(:'AJUSTE', '{"color_hex":{"color_hex":"#888888"}}', :'H') ->> 'created') = 'false', 'su color sí');
reset role;
update public.subcategories set name = 'Mis ajustes' where sync_id = :'AJUSTE';
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, category_ref, subcategory_ref, balance_adjustment_type, hlc) values
 (:'U', 'bbbbbbbb-0000-0000-0000-0000000000f1', 700, 'PEN', '2026-12-01T05:00:00Z', :'OTROS', :'AJUSTE', 'initial_balance', :'H0');
set role yala_web;
select t_ok((web_category_contents('subcategory', :'AJUSTE') ->> 'protected')::boolean and (web_category_contents('category', :'OTROS') ->> 'protected')::boolean, 'renombrada en un iPhone sigue protegida');

-- 4 · Destinos que no valen: el mismo sitio, de la propia categoría, de ingreso, oculta, de sistema, que no existe.
select t_expect(format('select web_remove_category(%L, %L, %L, null, null, %L)', 'category', :'COMIDA', 'empty', :'H'), 'yala_conflict');
select t_expect(format('select web_remove_category(%L, %L, %L, null, %L, %L)', 'category', :'COMIDA', 'delete', 'x', :'H'), 'yala_bad_request');
select t_expect(format('select web_remove_category(%L, %L, %L, null, null, %L)', 'category', :'COMIDA', 'move', :'H'), 'yala_bad_request');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'COMIDA', 'move', :'REST', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'subcategory', :'CAFE', 'move', :'CAFE', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'COMIDA', 'move', :'NOMINA', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'COMIDA', 'move', :'OCULTA', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'COMIDA', 'move', :'AJUSTE', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'COMIDA', 'move', :'TUPARTE', :'H'), 'yala_not_allowed');
select t_expect(format('select web_remove_category(%L, %L, %L, %L, null, %L)', 'category', :'COMIDA', 'move', 'dddddddd-0000-0000-0000-0000000000ff', :'H'), 'yala_not_found');
select t_ok(not (t_r('categories', :'COMIDA') ->> 'deleted')::boolean and t_r('tx_items', 'bbbbbbbb-0000-0000-0000-000000000001') ->> 'subcategory_ref' = :'CAFE', 'nada cambió');

-- 5 · Etiquetas: 20 letras, contadas como en la app; y eliminar una la quita de todo sin borrar nada.
select t_expect(format('select web_upsert_tag(%L, %L, %L)', 'eeeeeeee-0000-0000-0000-000000000009', '{"name":{"name":"Vacaciones familiares en Cusco 2026"}}', :'H'), 'yala_bad_request');
select t_ok((web_upsert_tag('eeeeeeee-0000-0000-0000-000000000009', '{"name":{"name":"Vacaciones en Cuscoo"}}', :'H') ->> 'created')::boolean, 'veinte justas');
select t_ok((web_upsert_tag('eeeeeeee-0000-0000-0000-000000000009', '{"name":{"name":"🇵🇪🇵🇪🇵🇪🇵🇪🇵🇪🇵🇪 Viaje a Cusco"}}', :'H') ->> 'created') = 'false', 'veinte con banderas');
select t_ok((web_upsert_tag('eeeeeeee-0000-0000-0000-000000000003', '{"is_active":{"is_active":false}}', :'H') ->> 'created') = 'false', 'una larga de antes se desactiva sin tocar el nombre');
select t_ok((web_tag_contents('eeeeeeee-0000-0000-0000-000000000001') ->> 'records')::int = 2, 'dos registros la llevan');
select t_ok((web_remove_tag('eeeeeeee-0000-0000-0000-000000000001', :'H') ->> 'records')::int = 2, 'eliminar la etiqueta');
select t_ok((t_r('tags', 'eeeeeeee-0000-0000-0000-000000000001') ->> 'deleted')::boolean, 'la etiqueta ya no está');
select t_ok(t_r('tx_items', 'bbbbbbbb-0000-0000-0000-000000000001') -> 'tag_refs' = '["eeeeeeee-0000-0000-0000-000000000002"]'::jsonb
  and not (t_r('tx_items', 'bbbbbbbb-0000-0000-0000-000000000001') ->> 'deleted')::boolean, 'el registro se queda, con su otra etiqueta');
select t_ok(jsonb_typeof(t_r('tx_items', 'bbbbbbbb-0000-0000-0000-000000000002') -> 'tag_refs') = 'null', 'sin etiquetas');
select t_ok(jsonb_typeof(t_r('scheduled_payments', '99999999-0000-0000-0000-000000000001') -> 'tag_refs') = 'null'
  and jsonb_typeof(t_r('favorite_payments', '88888888-0000-0000-0000-000000000001') -> 'tag_refs') = 'null'
  and jsonb_typeof(t_r('inbox_drafts', 'ffffffff-0000-0000-0000-000000000001') -> 'tag_refs') = 'null', 'ni en pagos, favoritos y pendientes');
select t_ok((select jsonb_typeof(b -> 'tag_refs') = 'null' and jsonb_array_length(b -> 'subcategory_ids') = 2 and (b ->> 'limit_amount')::numeric = 800 and jsonb_array_length(b -> 'account_ids') = 1
  from t_r('budgets', '77777777-0000-0000-0000-000000000001') b), 'el presupuesto pierde la etiqueta y conserva lo demás');
select t_expect(format('select web_remove_tag(%L, %L)', 'eeeeeeee-0000-0000-0000-000000000001', :'H'), 'yala_not_found');

-- 6 · Mover una categoría: viaja todo y se elimina con sus subcategorías.
select t_ok((web_remove_category('category', :'COMIDA', 'move', :'CINE', null, :'H') ->> 'records')::int = 3, 'mover Comida a Ocio › Cine');
select t_ok((select bool_and(t_r('tx_items', x) ->> 'subcategory_ref' = :'CINE' and t_r('tx_items', x) ->> 'category_ref' = :'OCIO')
  from unnest(array['bbbbbbbb-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000002', 'bbbbbbbb-0000-0000-0000-000000000003']) x), 'los tres registros');
select t_ok(t_r('scheduled_payments', '99999999-0000-0000-0000-000000000001') ->> 'subcategory_ref' = :'CINE' and t_r('favorite_payments', '88888888-0000-0000-0000-000000000001') ->> 'subcategory_ref' = :'CINE'
  and t_r('merchant_memory', '66666666-0000-0000-0000-000000000001') ->> 'subcategory_ref' = :'CINE' and t_r('inbox_drafts', 'ffffffff-0000-0000-0000-000000000001') ->> 'subcategory_ref' = :'CINE', 'pago, favorito, comercio y pendiente');
select t_ok(t_r('inbox_drafts', 'ffffffff-0000-0000-0000-000000000002') ->> 'subcategory_ref' is null, 'el aprobado se queda sin ella');
select t_ok((select b -> 'subcategory_ids' = jsonb_build_array(:'CINE') and b ->> 'category_id' is null and (b ->> 'limit_amount')::numeric = 800 from t_r('budgets', '77777777-0000-0000-0000-000000000001') b), 'el presupuesto sigue a sus registros');
select t_ok((select l ->> 'subcategory_ref' = :'CINE' and l ->> 'category_ref' = :'OCIO' and not (l ->> 'is_enabled')::boolean from t_r('cashflow_lines', '55555555-0000-0000-0000-000000000001') l), 'la línea de Café se apaga: Cine ya tenía la suya');
select t_ok((select l ->> 'subcategory_ref' is null and l ->> 'category_ref' = :'OCIO' and (l ->> 'is_enabled')::boolean from t_r('cashflow_lines', '55555555-0000-0000-0000-000000000002') l), 'la de la categoría entera sigue encendida');
select t_ok((t_r('categories', :'COMIDA') ->> 'deleted')::boolean and (t_r('subcategories', :'CAFE') ->> 'deleted')::boolean and (t_r('subcategories', :'REST') ->> 'deleted')::boolean, 'Comida y sus dos subcategorías');
select t_ok((t_r('tx_items', 'bbbbbbbb-0000-0000-0000-000000000001') ->> 'amount')::numeric = -10, 'el importe no cambia');

-- 7 · Una subcategoría: los de Grupos no se borran; al mover viajan solo los registros; borrar pide la huella que se vio.
select t_expect(format('select web_remove_category(%L, %L, %L, null, %L, %L)', 'subcategory', :'LUZ', 'delete', web_category_contents('subcategory', :'LUZ') ->> 'huella', :'H'), 'yala_not_allowed');
select t_ok((web_remove_category('subcategory', :'LUZ', 'move', :'MIA', null, :'H') ->> 'records')::int = 2, 'mover Luz, con su gasto de grupo');
select t_ok(t_r('scheduled_payments', '99999999-0000-0000-0000-000000000002') ->> 'subcategory_ref' is null, 'su pago se queda sin subcategoría, como en la app');
select t_ok(t_r('budgets', '77777777-0000-0000-0000-000000000002') -> 'subcategory_ids' = jsonb_build_array(:'CINE'), 'el presupuesto deja de contarla');
select t_ok(not (t_r('categories', :'OTROS') ->> 'deleted')::boolean, 'su categoría se queda');
select t_expect(format('select web_remove_category(%L, %L, %L, null, %L, %L)', 'subcategory', :'CINE', 'delete', 'otra', :'H'), 'yala_conflict');
select t_ok((web_remove_category('subcategory', :'CINE', 'delete', null, web_category_contents('subcategory', :'CINE') ->> 'huella', :'H') ->> 'records')::int = 3, 'borrar los registros de Cine');
select t_ok((t_r('tx_items', 'bbbbbbbb-0000-0000-0000-000000000003') ->> 'deleted')::boolean, 'borrados');
select t_ok((select l ->> 'subcategory_ref' is null and l ->> 'category_ref' = :'OCIO' from t_r('cashflow_lines', '55555555-0000-0000-0000-000000000003') l), 'su línea del flujo pierde la subcategoría');

-- 8 · Vacía: se va con su subcategoría.
select t_ok((web_remove_category('category', :'VACIA', 'empty', null, null, :'H') ->> 'records')::int = 0, 'eliminar la vacía');
select t_ok((t_r('subcategories', :'SOLA') ->> 'deleted')::boolean, 'y su subcategoría');

-- 9 · Una categoría nueva, con su primera subcategoría; si la segunda no vale, no queda ninguna.
\set M 'cccccccc-0000-0000-0000-0000000000d1'
\set P 'dddddddd-0000-0000-0000-0000000000d1'
select t_expect(format('select web_create_category(%L, %L, %L, %L, %L)', :'M', '{"name":{"name":"Mascotas"}}', :'P', format('{"name":{"name":" "},"category_ref":{"category_ref":"%s"}}', :'M'), :'H'), 'yala_bad_request');
select t_ok(t_r('categories', :'M') is null, 'sin subcategoría no hay categoría');
select t_expect(format('select web_create_category(%L, %L, %L, %L, %L)', :'M', '{"name":{"name":"Mascotas"}}', :'P', format('{"name":{"name":"Comida"},"category_ref":{"category_ref":"%s"}}', :'OCIO'), :'H'), 'yala_bad_request');
select t_ok((web_create_category(:'M', '{"name":{"name":"Mascotas"},"is_income":{"is_income":false}}', :'P', format('{"name":{"name":"Veterinario"},"category_ref":{"category_ref":"%s"}}', :'M')::jsonb, :'H') ->> 'created')::boolean, 'Mascotas con Veterinario');
select t_ok(t_r('subcategories', :'P') ->> 'category_ref' = :'M', 'cuelga de ella');
select t_expect(format('select web_create_category(%L, %L, %L, %L, %L)', :'M', '{"name":{"name":"Otra"}}', :'P', format('{"name":{"name":"X"},"category_ref":{"category_ref":"%s"}}', :'M'), :'H'), 'yala_conflict');
reset role;

-- 10 · Con la vuelta a iCloud en curso no se escribe nada.
update public.profiles set reverse_frozen_at = now() where id = :'U';
set role yala_web;
select t_expect(format('select web_remove_tag(%L, %L)', 'eeeeeeee-0000-0000-0000-000000000002', :'H'), 'yala_account_reverting');
reset role;
update public.profiles set reverse_frozen_at = null;

-- 11 · Muchos registros: 20.000 con una etiqueta y en una subcategoría, más de los que caben en la tabla de candados.
insert into public.tags (user_id, sync_id, name, hlc) values (:'U', 'eeeeeeee-0000-0000-0000-0000000000f0', 'Mil', :'H0');
insert into public.subcategories (user_id, sync_id, name, category_ref, is_default_seed, is_visible, hlc) values (:'U', 'dddddddd-0000-0000-0000-0000000000f0', 'Mil', :'OCIO', false, true, :'H0');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, category_ref, subcategory_ref, tag_refs, hlc)
 select :'U', gen_random_uuid(), -1, 'PEN', '2026-12-13T05:00:00Z', :'OCIO', 'dddddddd-0000-0000-0000-0000000000f0', array['eeeeeeee-0000-0000-0000-0000000000f0']::uuid[], :'H0' from generate_series(1, 20000);
set role yala_web;
select t_ok((web_remove_tag('eeeeeeee-0000-0000-0000-0000000000f0', :'H') ->> 'records')::int = 20000, '20.000 con la etiqueta');
select t_ok((web_remove_category('subcategory', 'dddddddd-0000-0000-0000-0000000000f0', 'move', :'MIA', null, :'H') ->> 'records')::int = 20000, '20.000 a otra subcategoría');
reset role;
select 'TODO VERDE' as resultado;
