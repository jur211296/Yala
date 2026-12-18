-- web7_05_rollback (2026-12-18) — marcha atrás de web7_05_onboarding_web.sql.
--
-- Quita el EXECUTE de `yala_web` y borra las seis funciones de web7_05. No toca `claim_account`, web6_01 ni web7_03, ni
-- ninguna fila: las cuentas que ya nacieron en la web siguen completas y con lo que sembraron, como si las hubiera creado
-- un iPhone. Idempotente: correrla dos veces, o sin web7_05 aplicada, no falla. Sin web7_05, `/api/onboarding/*` responde
-- 409 `escritura_apagada` y la página vuelve a decir «activa la nube en el iPhone».

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'yala_web') then
    if to_regprocedure('public.web_activate_cloud_account(text,text)') is not null then
      revoke execute on function public.web_activate_cloud_account(text, text) from yala_web;
    end if;
    if to_regprocedure('public.web_onboarding_state()') is not null then
      revoke execute on function public.web_onboarding_state() from yala_web;
    end if;
    if to_regprocedure('public.web_onboarding_seed(jsonb,text)') is not null then
      revoke execute on function public.web_onboarding_seed(jsonb, text) from yala_web;
    end if;
  end if;
end $$;

drop function if exists public.web_onboarding_seed(jsonb, text);
drop function if exists public.web_onboarding_state();
drop function if exists public.web_activate_cloud_account(text, text);
drop function if exists public.web_onboarding_cols_ok(jsonb, text[]);
drop function if exists public.web_onboarding_row_id(jsonb);
drop function if exists public.web_onboarding_virgin(uuid);

do $verify$
begin
  if to_regprocedure('public.web_activate_cloud_account(text,text)') is not null
     or to_regprocedure('public.web_onboarding_state()') is not null
     or to_regprocedure('public.web_onboarding_seed(jsonb,text)') is not null
     or to_regprocedure('public.web_onboarding_virgin(uuid)') is not null
     or to_regprocedure('public.web_onboarding_row_id(jsonb)') is not null
     or to_regprocedure('public.web_onboarding_cols_ok(jsonb,text[])') is not null then
    raise exception 'web7_05_rollback verify: queda alguna función de web7_05';
  end if;
  if to_regprocedure('public.claim_account(text,text,boolean,text,boolean)') is null then
    raise exception 'web7_05_rollback verify: claim_account desapareció (no es de web7_05)';
  end if;
  raise notice 'web7_05_rollback OK · sin el alta desde la web; claim_account y las filas, intactas';
end $verify$;
