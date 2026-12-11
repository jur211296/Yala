-- =====================================================================================================
-- metas_2_4 · metas de ahorro atadas a tus cuentas (manifest v17, `SyncCapability.metasSince`)
--
-- QUÉ GANA EL USUARIO. Desde 2.4 una meta de ahorro (nombre, objetivo, fecha, cuánto apartar al mes y de qué cuentas
-- sale) viaja entre sus teléfonos en Modo Nube, igual que ya viaja por iCloud (`CD_SavingsGoal`). También viajan la
-- TREA y el vencimiento de una cuenta de ahorros y la marca que dice a qué meta va un registro («Usar» de una meta).
-- Sin esto, el otro teléfono en la nube no ve la meta y cuenta en el presupuesto un gasto que salió de ella.
--
-- QUÉ ES. Es la PRIMERA tabla personal nueva desde el lanzamiento, y por eso pide más que unas columnas:
--   §1  `savings_goals` con la forma de las otras 16 (PK (user_id, sync_id), server_seq, field_hlcs, tombstone), su
--       índice, `stamp_server_seq`, `cap_future_hlc`, RLS con las 4 políticas y los grants (sin DELETE).
--   §2  tres columnas NULLABLE nuevas, sin default ni CHECK (molde cuotas_2_4):
--         accounts.annual_yield_rate      numeric(18,8)  ← `Account.annualYieldRate` (TREA como fracción)
--         accounts.term_deposit_maturity  timestamptz    ← `Account.termDepositMaturity`
--         tx_items.meta_ref               text           ← `TransactionItem.metaRef` («uso:<id>», «interes»…)
--   §3  `apply_delta` y `claim_account` tienen la lista CERRADA de las 16 tablas (`c_tables` y `c_personal`; su cuerpo
--       no vive en el repo, ver g31_01). Se añade `savings_goals` al final de las dos, reescribiendo la función desde
--       `pg_get_functiondef` con UNA sustitución comprobada: sin ella `apply_delta` rechaza todo push de una meta, y el
--       re-cutover de g31_01 dejaría vivas las metas de la copia congelada.
--   §4  comprobaciones: aborta la transacción entera si algo no es lo esperado.
--
-- LO QUE NO HACE FALTA, Y POR QUÉ.
--   · `delete_personal_account` (g12_01): borra `auth.users` al final y `savings_goals.user_id` cascada desde ahí. Su
--     JSON de respuesta no trae el conteo de metas; nadie lo lee por tabla (inferido del cliente: solo mira `ok`).
--   · `yala_mcp_reader` (conector de IA): no se le da lectura aquí; el §4 solo informa.
--   · El Worker: poda la tabla por `since` de la ENTIDAD (`entitiesFor`, manifest v17). Un teléfono v16 no la pide.
--
-- === EL ORDEN DE DESPLIEGUE (lo hace Dan; NO lo aplica la sesión que lo escribió) ===
--   1. Esta migración (staging → producción).
--   2. El Worker con `manifest_version: 17`. Al revés, el pull y el Merkle de un teléfono v17 pedirían
--      `savings_goals` a PostgREST sin la tabla → 502 en cada ciclo de cada teléfono que hable v17.
--   3. La app. Con un Worker v16 declara 16: no emite, no sube ni hashea metas ni las tres columnas, las apunta y las
--      reemite al llegar la v17 (`AccountLinkReemit`). Puede salir antes que 1-2.
--
-- === IDEMPOTENTE ===  `if not exists` en todo; el §3 no toca una función que ya trae `savings_goals`.
--
-- Marcha atrás: `metas_2_4_rollback.sql` (solo sin metas ni valores en las columnas nuevas).
-- Script: `bash qa/cloud/metas_2_4-remote.sh <staging|production> <state|apply|rollback>`.
-- =====================================================================================================

begin;

set local lock_timeout = '5s';

-- §1 · la tabla
create table if not exists public.savings_goals (
  user_id uuid not null references auth.users(id) on delete cascade,
  sync_id uuid not null,
  name text,
  target_amount numeric(18,4),
  target_date timestamptz,
  monthly_amount numeric(18,4),
  currency_code text,
  account_ids_raw text,
  initial_allocations_raw text,
  movements_raw text,
  color_hex text,
  icon_name text,
  sort_order integer,
  completed_at timestamptz,
  is_archived boolean,
  created_at timestamptz,
  field_hlcs jsonb,
  hlc text not null,
  deleted boolean not null default false,
  deleted_hlc text,
  server_seq bigint not null,
  schema_version integer not null default 1,
  updated_at timestamptz not null default now(),
  primary key (user_id, sync_id)
);

create index if not exists savings_goals_user_seq_idx on public.savings_goals (user_id, server_seq);

do $$
begin
  if not exists (select 1 from pg_trigger where tgrelid = 'public.savings_goals'::regclass and tgname = 'stamp_server_seq') then
    create trigger stamp_server_seq before insert or update on public.savings_goals
      for each row execute function public.stamp_server_seq();
  end if;
  if not exists (select 1 from pg_trigger where tgrelid = 'public.savings_goals'::regclass and tgname = 'cap_future_hlc') then
    create trigger cap_future_hlc before insert or update on public.savings_goals
      for each row execute function public.cap_future_hlc();
  end if;
end;
$$;

alter table public.savings_goals enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'savings_goals' and cmd = 'SELECT') then
    create policy savings_goals_select_own on public.savings_goals for select using ((select auth.uid()) = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'savings_goals' and cmd = 'INSERT') then
    create policy savings_goals_insert_own on public.savings_goals for insert with check ((select auth.uid()) = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'savings_goals' and cmd = 'UPDATE') then
    create policy savings_goals_update_own on public.savings_goals for update
      using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'savings_goals' and cmd = 'DELETE') then
    create policy savings_goals_delete_own on public.savings_goals for delete using ((select auth.uid()) = user_id);
  end if;
end;
$$;

grant select, insert, update on public.savings_goals to authenticated;
revoke delete on public.savings_goals from authenticated, anon;

comment on table public.savings_goals is
  'Metas de ahorro atadas a cuentas (Metas 2.4, manifest v17). Tombstone = UPDATE deleted=true. metas_2_4, 2026-12-10.';

-- §2 · las columnas
alter table public.accounts add column if not exists annual_yield_rate numeric(18,8);
alter table public.accounts add column if not exists term_deposit_maturity timestamptz;
alter table public.tx_items add column if not exists meta_ref text;

comment on column public.accounts.annual_yield_rate is
  'TREA de una cuenta de ahorros como fracción. NULL = sin TREA. metas_2_4, 2026-12-10.';
comment on column public.tx_items.meta_ref is
  'A qué meta va un registro: «uso:<uuid>» (Usar de una meta) o «interes». NULL = ninguna. metas_2_4, 2026-12-10.';

-- §3 · la lista cerrada de apply_delta y de claim_account
do $$
declare
  c_old constant text := '''tags'',''tx_items''];';
  c_new constant text := '''tags'',''tx_items'',''savings_goals''];';
  r record;
  v_def text;
  v_hits int;
begin
  for r in
    select p.oid, p.proname from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname in ('apply_delta', 'claim_account')
  loop
    v_def := pg_get_functiondef(r.oid);
    if position('''savings_goals''' in v_def) > 0 then
      raise notice 'metas_2_4 · % ya trae savings_goals: no se toca', r.proname;
      continue;
    end if;
    v_hits := (length(v_def) - length(replace(v_def, c_old, ''))) / length(c_old);
    if v_hits <> 1 then
      raise exception 'metas_2_4: % tiene % listas que acaban en ''tags'',''tx_items''] (se esperaba 1); revisa su cuerpo a mano',
        r.proname, v_hits;
    end if;
    execute replace(v_def, c_old, c_new);
    raise notice 'metas_2_4 · % ahora acepta savings_goals', r.proname;
  end loop;
end;
$$;

-- §4 · comprobaciones
do $$
declare
  r record;
  v_type text;
  v_nullable text;
begin
  for r in
    select * from (values
      ('accounts', 'annual_yield_rate', 'numeric'),
      ('accounts', 'term_deposit_maturity', 'timestamp with time zone'),
      ('tx_items', 'meta_ref', 'text'),
      ('savings_goals', 'target_amount', 'numeric'),
      ('savings_goals', 'sort_order', 'integer'),
      ('savings_goals', 'is_archived', 'boolean'),
      ('savings_goals', 'created_at', 'timestamp with time zone')
    ) as t(tbl, col, typ)
  loop
    select data_type, is_nullable into v_type, v_nullable
      from information_schema.columns
     where table_schema = 'public' and table_name = r.tbl and column_name = r.col;
    if v_type is distinct from r.typ then
      raise exception 'metas_2_4: %.% existe con tipo % (se esperaba %)', r.tbl, r.col, v_type, r.typ;
    end if;
    if v_nullable <> 'YES' then
      raise exception 'metas_2_4: %.% no es nullable', r.tbl, r.col;
    end if;
    if not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'SELECT')
       or not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'INSERT')
       or not has_column_privilege('authenticated', 'public.' || r.tbl, r.col, 'UPDATE') then
      raise exception 'metas_2_4: authenticated no hereda SELECT/INSERT/UPDATE en %.%', r.tbl, r.col;
    end if;
  end loop;
  if has_table_privilege('authenticated', 'public.savings_goals', 'DELETE') then
    raise exception 'metas_2_4: authenticated no debe poder borrar filas de savings_goals (tombstone = UPDATE)';
  end if;
  if (select count(*) from pg_policies where schemaname = 'public' and tablename = 'savings_goals') <> 4 then
    raise exception 'metas_2_4: savings_goals tiene que tener exactamente 4 políticas';
  end if;
  if (select count(*) from pg_trigger where tgrelid = 'public.savings_goals'::regclass
        and tgname in ('stamp_server_seq', 'cap_future_hlc')) <> 2 then
    raise exception 'metas_2_4: faltan los triggers stamp_server_seq / cap_future_hlc en savings_goals';
  end if;
  if (select prosrc from pg_proc where pronamespace = 'public'::regnamespace and proname = 'apply_delta') not like '%''savings_goals''%' then
    raise exception 'metas_2_4: apply_delta sigue sin aceptar savings_goals';
  end if;
  if exists (select 1 from pg_roles where rolname = 'yala_mcp_reader') then
    raise notice 'metas_2_4 · yala_mcp_reader lee savings_goals: %',
      has_table_privilege('yala_mcp_reader', 'public.savings_goals', 'SELECT');
  end if;
  raise notice 'metas_2_4 OK · savings_goals con RLS, triggers y grants; 2 columnas en accounts y 1 en tx_items; apply_delta y claim_account la aceptan';
end;
$$;

commit;
