-- Con los permisos bien: quien es miembro lee su grupo entero y descifrado, y nadie lee lo que no es suyo.
\pset tuples_only on
set role yala_web;
select prueba.sesion('00000000-0000-0000-0000-000000000001', true);
select prueba.espera('Ana lee G1', prueba.filas('G1'), '2 Viaje Ana,Bruno 90.0000 45.0000 10.0000');
select prueba.espera('Ana no lee G2', prueba.filas('G2'), '0');
select prueba.sesion('00000000-0000-0000-0000-000000000002', true);
select prueba.espera('Bruno lee G1', prueba.filas('G1'), '2 Viaje Ana,Bruno 90.0000 45.0000 10.0000');
-- El token de la web de antes de web3_02, y el del conector de IA: comparten rol y solo el primero lee.
set role yala_mcp_reader;
select prueba.sesion('00000000-0000-0000-0000-000000000001', true);
select prueba.espera('Ana lee G1 con el rol lector', prueba.filas('G1'), '2 Viaje Ana,Bruno 90.0000 45.0000 10.0000');
select prueba.sesion('00000000-0000-0000-0000-000000000001', false);
select prueba.espera('El conector no lee G1', prueba.filas('G1'), '0');
-- El iPhone, igual que siempre.
set role authenticated;
select prueba.espera('El iPhone lee G1', prueba.filas('G1'), '2 Viaje Ana,Bruno 90.0000 45.0000 10.0000');
reset role;
-- Leer no trae escribir.
do $$
declare
  t text; r text;
begin
  foreach t in array array['split_groups', 'group_members', 'split_expenses', 'split_shares', 'split_settlements'] loop
    foreach r in array array['yala_web', 'yala_mcp_reader'] loop
      if has_table_privilege(r, 'public.' || t, 'INSERT, UPDATE, DELETE') or has_any_column_privilege(r, 'public.' || t, 'INSERT, UPDATE') then
        raise exception 'FALLO: % puede escribir en %', r, t;
      end if;
    end loop;
  end loop;
end $$;
select 'lee: verde';
