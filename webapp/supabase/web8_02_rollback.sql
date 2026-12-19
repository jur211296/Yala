-- web8_02_rollback (2026-12-18) — marcha atrás de web8_02_cuotas_adelanto.sql.
--
-- Quita el EXECUTE de `yala_web`, borra `web_adelantar_cuotas` y, SOLO si ninguna fila tiene valor, la columna
-- `tx_items.installment_prepaid_count`. Con filas que ya llevan un adelanto la columna se queda (borrarla perdería el
-- adelanto de esas compras en todos los dispositivos de Modo Nube) y se avisa con un NOTICE.
--
-- Antes de quitar la columna, el Worker tiene que volver a `manifest_version: 18`: un Worker v19 sin la columna da 502
-- en el Merkle de cada teléfono v19. Idempotente: correrla dos veces, o sin web8_02 aplicada, no falla.

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'yala_web')
     and to_regprocedure('public.web_adelantar_cuotas(uuid,integer,text)') is not null then
    revoke execute on function public.web_adelantar_cuotas(uuid, integer, text) from yala_web;
  end if;
end $$;

drop function if exists public.web_adelantar_cuotas(uuid, integer, text);

do $$
begin
  if exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = 'tx_items' and column_name = 'installment_prepaid_count') then
    if exists (select 1 from public.tx_items where installment_prepaid_count is not null) then
      raise notice 'web8_02_rollback · tx_items.installment_prepaid_count tiene filas con valor: la columna se queda';
    else
      set local lock_timeout = '5s';
      alter table public.tx_items drop column installment_prepaid_count;
    end if;
  end if;
end $$;

do $verify$
begin
  if to_regprocedure('public.web_adelantar_cuotas(uuid,integer,text)') is not null then
    raise exception 'web8_02_rollback verify: web_adelantar_cuotas sigue ahí';
  end if;
  raise notice 'web8_02_rollback OK · sin adelantar cuotas desde la web';
end $verify$;
