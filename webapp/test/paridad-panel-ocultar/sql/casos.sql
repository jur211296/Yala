-- web9_02 aplicada: los ejemplos de PANEL-01 y PANEL-15 en la base.
\set ON_ERROR_STOP on
\set WEB '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}'

-- PANEL-01: el iPhone tiene oculto Presupuestos; la web oculta también Pagos planificados y las dos quedan con su nombre.
insert into public.user_preferences (user_id, key, value, hlc) values
 ('11111111-1111-1111-1111-111111111111', 'panelPlanificacionHidden', 'presupuestos', '2026-12-29T09:00:00.000Z-0000-0000000000000001'),
 ('11111111-1111-1111-1111-111111111111', 'panelTendenciasOrder', 'tendencia_saldo,gasto_por_dia,flujo_efectivo', '2026-12-29T18:00:00.000Z-0000-0000000000000001');
select set_config('request.jwt.claims', :'WEB', false);
set role yala_web;
select t_ok((web_apply_pref('panelPlanificacionHidden', '"pagos_planificados,presupuestos"', '2026-12-29T12:00:00.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'Planificación con los nombres del iPhone');
select t_ok(t_v('panelPlanificacionHidden') = 'pagos_planificados,presupuestos', 'las dos ocultas, como las lee el iPhone');
select t_ok((web_apply_pref('panelPlanificacionHidden', '""', '2026-12-29T12:00:01.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'todo a la vista es ""');
select t_ok((web_apply_pref('panelPlanificacionOrder', '"budgets,scheduledPayments"', '2026-12-29T12:00:02.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'una página de antes sigue guardando');

-- PANEL-15: las tarjetas de Tendencias. Un cambio más nuevo del iPhone gana.
select t_ok((web_apply_pref('panelTendenciasHidden', '"gasto_por_dia"', '2026-12-29T12:00:03.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'ocultar una de Tendencias');
select t_ok(t_v('panelTendenciasHidden') = 'gasto_por_dia', 'queda guardada');
select t_ok(not (web_apply_pref('panelTendenciasOrder', '"flujo_efectivo"', '2026-12-29T12:00:04.000Z-0000-00000000000000aa') ->> 'applied')::boolean, 'pierde ante el iPhone');

-- Lo que no es de cada lista, no entra.
select t_expect($$select web_apply_pref('panelTendenciasHidden', '"presupuestos"', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('panelTendenciasHidden', '"tendencia_saldo,,gasto_por_dia"', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('panelPlanificacionHidden', '"tipo_cambio"', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_apply_pref('panelDistribucionHidden', '"categorias_torta"', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_bad_request');
select t_expect($$select web_pref_keys()$$, 'permission denied%');
select t_expect($$select web_pref_value_ok('decimalPlaces', '2')$$, 'permission denied%');
-- La cuenta que vuelve a iCloud y otro cliente siguen sin poder.
select set_config('request.jwt.claims', replace(:'WEB', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222'), false);
select t_expect($$select web_apply_pref('panelTendenciasHidden', '""', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_account_reverting');
select set_config('request.jwt.claims', replace(:'WEB', '03e0f13b', '00000000'), false);
select t_expect($$select web_apply_pref('panelTendenciasHidden', '""', '2026-12-29T13:00:00.000Z-0000-00000000000000aa')$$, 'yala_not_authorized');
reset role;
\echo TODO VERDE
