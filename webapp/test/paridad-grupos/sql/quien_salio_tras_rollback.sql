-- Tras la marcha atrás de web9_04 vuelve la regla de web8_03: la edición con quien ya salió se rechaza y no cambia nada. Es
-- también lo que pasa si el gateway nuevo sale antes que esta función.
set role yala_web;
select prueba.como(prueba.r('A'));
select prueba.falla($$select prueba.editar('A', 60, '[{"id":"0f8e2c1a-00c2-4222-8333-444455556667","k":"A","a":20},{"id":"0f8e2c1a-00c2-4222-8333-444455556668","k":"D","a":40}]')$$,
                    'yala_bad_request', 'sin web9_04, quien salió no se admite');
select prueba.ok(prueba.cuotas() = 'A7=30 D8=30', 'y el gasto sigue igual: ' || prueba.cuotas());
reset role;
