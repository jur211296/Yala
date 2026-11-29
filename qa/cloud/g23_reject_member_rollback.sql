-- g23 · marcha atrás de `reject_member`: borra la función. No reescribe filas: los rechazos que ya hizo son el estado
-- real del grupo. Idempotente: sin la función no cambia nada.
--
-- ANTES, vuelve al Worker anterior o quita `reject_member` de su allowlist: con el Worker nuevo y sin la función,
-- PostgREST contesta 404 y el gateway lo colapsa a 502 `yala_unavailable`, que la app enseña como el error genérico
-- cada vez que un admin rechaza una solicitud. La app con `reject_member` no vuelve sola a `remove_member`.

drop function if exists public.reject_member(text, text);

do $$
begin
  if exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = 'reject_member'
  ) then
    raise exception 'g23_rollback: reject_member sigue existiendo';
  end if;
  raise notice 'g23_rollback OK · reject_member retirada';
end;
$$;
