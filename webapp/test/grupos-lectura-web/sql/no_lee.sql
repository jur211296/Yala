-- El fallo de YAL-836, con los permisos que se midieron en staging: la web lee los miembros y los repartos, y las otras tres
-- funciones responden 42501. El iPhone no lo nota.
\pset tuples_only on
set role yala_web;
select prueba.sesion('00000000-0000-0000-0000-000000000001', true);
do $$
declare
  t text; n int; falla text[] := '{}';
begin
  foreach t in array array['split_groups', 'group_members', 'split_expenses', 'split_shares', 'split_settlements'] loop
    begin
      execute format('select count(*) from public.groups_pull_rows_%s(%L, 0, 1000, %L)', t, 'G1', 'llave-de-prueba') into n;
    exception when insufficient_privilege then
      falla := falla || t;
    end;
  end loop;
  if falla <> array['split_groups', 'split_expenses', 'split_settlements'] then
    raise exception 'FALLO: sin permiso en %, se esperaban tres', falla;
  end if;
end $$;
set role authenticated;
select prueba.espera('El iPhone lee G1', prueba.filas('G1'), '2 Viaje Ana,Bruno 90.0000 45.0000 10.0000');
select 'no lee: verde';
