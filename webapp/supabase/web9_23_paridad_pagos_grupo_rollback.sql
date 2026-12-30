-- Marcha atrás de web9_23_paridad_pagos_grupo. No borra datos: lo ya guardado se queda y el iPhone lo sigue viendo. Idempotente.
drop function if exists public.web_save_payment(uuid, jsonb, text);
drop function if exists public.web_delete_shared_payment(uuid, text);
drop function if exists public.web_note_shared_payment(jsonb, uuid[], text);
do $$
begin
  if to_regclass('storage.objects') is null then
    return;
  end if;
  drop policy if exists "web_scheduled_payment_logos_insert_own" on storage.objects;
  revoke insert on storage.objects from yala_web;
exception when insufficient_privilege then
  raise warning 'web9_23 rollback: sin permiso sobre storage (%)', sqlerrm;
end $$;
