-- web9_30_paridad_sin_cuenta_rollback (2026-12-30) — marcha atrás de web9_30_paridad_sin_cuenta.sql.
--
-- Borra las funciones de web9_30. No toca ninguna fila: lo que ya se movió queda como si lo hubiera hecho un iPhone. La web sigue en
-- pie: el Panel avisa de los registros sin cuenta y, al querer moverlos, dice que todavía no se puede. Se corre ANTES que la de
-- web9_07, de la que depende. Idempotente.

drop function if exists public.web_adopt_orphans(uuid, text, jsonb, text);
drop function if exists public.web_orphan_records();
drop function if exists public.web_orphan_inventory(uuid, boolean);

do $verify$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and p.proname in ('web_adopt_orphans', 'web_orphan_records', 'web_orphan_inventory')) then
    raise exception 'web9_30_rollback verify: queda algo de web9_30';
  end if;
  raise notice 'web9_30_rollback OK';
end $verify$;
