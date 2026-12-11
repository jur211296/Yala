-- metas_2_4 · marcha atrás de las metas de ahorro (`savings_goals`), la TREA y el vencimiento de `accounts` y la
-- marca de meta de `tx_items`.
--
-- Solo mientras NINGUNA fila tenga datos: borrarlos quitaría las metas en los teléfonos de la nube. Con datos, aborta
-- sin tocar nada.
-- Antes, vuelve al Worker anterior (`npx wrangler rollback <id>`): el Worker con `manifest_version: 17` pide la tabla en
-- el pull y en el Merkle y daría 502 sin ella.

begin;

lock table public.accounts in access exclusive mode;
lock table public.tx_items in access exclusive mode;

do $$
declare
  v_goals bigint := 0;
  v_acc bigint := 0;
  v_tx bigint := 0;
begin
  if to_regclass('public.savings_goals') is not null then
    execute 'lock table public.savings_goals in access exclusive mode';
    execute 'select count(*) from public.savings_goals' into v_goals;
  end if;
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'accounts'
             and column_name = 'annual_yield_rate') then
    execute 'select count(*) from public.accounts where annual_yield_rate is not null or term_deposit_maturity is not null'
      into v_acc;
  end if;
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tx_items'
             and column_name = 'meta_ref') then
    execute 'select count(*) from public.tx_items where meta_ref is not null' into v_tx;
  end if;
  if v_goals > 0 or v_acc > 0 or v_tx > 0 then
    raise exception 'metas_2_4_rollback: % meta(s), % cuenta(s) con TREA y % registro(s) con meta; no se borra nada',
      v_goals, v_acc, v_tx;
  end if;
end;
$$;

-- Las dos funciones vuelven a su lista de 16 (la sustitución inversa del §3 de la migración).
do $$
declare
  c_old constant text := '''tags'',''tx_items'',''savings_goals''];';
  c_new constant text := '''tags'',''tx_items''];';
  r record;
  v_def text;
begin
  for r in
    select p.oid, p.proname from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname in ('apply_delta', 'claim_account')
  loop
    v_def := pg_get_functiondef(r.oid);
    if position(c_old in v_def) = 0 then
      continue;
    end if;
    execute replace(v_def, c_old, c_new);
  end loop;
end;
$$;

drop table if exists public.savings_goals;
alter table public.accounts drop column if exists annual_yield_rate;
alter table public.accounts drop column if exists term_deposit_maturity;
alter table public.tx_items drop column if exists meta_ref;

commit;
