-- web9_18_paridad_ajustes_rollback (2026-12-30) — marcha atrás de web9_18_paridad_ajustes.sql.
--
-- Borra sus dos funciones y los permisos de `yala_web` sobre las fotos de los logos. No toca ninguna fila: lo elegido se queda y una
-- cuenta eliminada no vuelve. La web sigue en pie: las secundarias y eliminar la cuenta dicen que no están disponibles. Idempotente.

drop function if exists public.web_set_secondary_currencies(text, text);
drop function if exists public.web_delete_account(text);

do $storage$
begin
  if to_regclass('storage.objects') is null then return; end if;
  drop policy if exists "web_scheduled_payment_logos_select_own" on storage.objects;
  drop policy if exists "web_scheduled_payment_logos_delete_own" on storage.objects;
  revoke select, delete on storage.objects from yala_web;
  revoke select on storage.buckets from yala_web;
  revoke usage on schema storage from yala_web;
exception when insufficient_privilege then
  raise warning 'web9_18_rollback: sin permiso sobre storage (%)', sqlerrm;
end $storage$;

do $verify$
begin
  if to_regprocedure('public.web_set_secondary_currencies(text,text)') is not null
     or to_regprocedure('public.web_delete_account(text)') is not null then
    raise exception 'web9_18_rollback verify: queda algo de web9_18';
  end if;
  raise notice 'web9_18_rollback OK';
end $verify$;
