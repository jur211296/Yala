-- web9_30_paridad_sin_cuenta (2026-12-30, YAL-893 — staging primero)
--
-- QUÉ GANA LA PERSONA. En Yala web, como en el iPhone: si al eliminar una cuenta quedaron registros sin cuenta, que no suman en
-- el saldo ni en los gastos, el Panel avisa y se eligen a qué cuenta pasan.
--
-- QUÉ HACE. Dos funciones SECURITY DEFINER, solo para `yala_web`:
--   · `web_orphan_records()`: los registros sin cuenta y su `huella`. Solo lee.
--   · `web_adopt_orphans(p_to, p_huella, p_conv, p_row_hlc)`: los pasa todos a `p_to`, en una sola transacción, con las reglas de
--     `OrphanedRecordsService.move`: lo que está en otra moneda se convierte (lo calcula el Worker, `p_conv`, como en web9_07);
--     una transferencia pasa tal cual; la que quedaría entera dentro de la cuenta se quita con su pareja; y un saldo inicial
--     entra como un ajuste. Lo escribe `web_account_rewrite` de web9_07: las mismas reglas que al eliminar una cuenta.
--
-- CUÁLES SON. Los que no apuntan a ninguna cuenta y los que apuntan a una ELIMINADA. Si la cuenta todavía no ha llegado a la nube (el
-- iPhone está subiendo), no cuentan: moverlos los sacaría de la suya. Los de un grupo tampoco: qué parte es la que salió de una
-- cuenta tuya solo lo sabe el iPhone (`GroupLegKindLogic`), y mover la otra contaría el gasto dos veces.
--
-- LA HUELLA. Si algo cambió desde que la persona los vio, `yala_conflict` y no se toca nada.
--
-- `yala_web` recibe EXECUTE de esas dos y nada más; `public`, `anon`, `authenticated` y `yala_mcp_reader`, ninguno. Ningún permiso
-- de tabla nuevo. El bloque final lo comprueba y aborta si no.
--
-- ERRORES (P0001 con `yala_*` en `message`, como web6_01): `yala_not_authorized`, `yala_account_reverting`, `yala_bad_request`,
-- `yala_not_allowed`, `yala_conflict`.
--
-- PRODUCCIÓN. La aplica Dan DESPUÉS de web9_07: primero staging, después producción, antes de desplegar la web. No redefine nada de
-- otra parte. Idempotente. Sin ella el Panel avisa igual y, al querer moverlos, dice que todavía no se puede. Marcha atrás:
-- web9_30_paridad_sin_cuenta_rollback.sql.

do $$
begin
  if to_regprocedure('public.web_account_rewrite(uuid,jsonb,text,uuid,jsonb,text)') is null
     or to_regprocedure('public.web_account_pair_key(text)') is null
     or to_regprocedure('public.web_account_derived_line(text)') is null then
    raise exception 'web9_30: falta web9_07 (web_account_*). No se toca.';
  end if;
end $$;

-- ═══ 1 · Los registros sin cuenta (sin EXECUTE para nadie) ═══════════════════════════════════════════════════════════

-- Con `p_lock`, bloquea esas filas y sus parejas hasta el final de la transacción.
create or replace function public.web_orphan_inventory(p_uid uuid, p_lock boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_ids uuid[];
  v_tx jsonb;
  v_huella text;
begin
  select coalesce(array_agg(t.sync_id order by t.sync_id), '{}') into v_ids
    from public.tx_items t
   where t.user_id = p_uid and not t.deleted
     and (t.account_ref is null
          or exists (select 1 from public.accounts a where a.user_id = p_uid and a.sync_id = t.account_ref and a.deleted))
     and t.split_expense_id is null and t.split_settlement_id is null and t.split_group_zone_id is null
     and not public.web_account_derived_line(t.split_lines_raw);

  if p_lock then
    perform 1 from public.tx_items t
     where t.user_id = p_uid and not t.deleted
       and (t.sync_id = any (v_ids)
            or public.web_account_pair_key(t.transfer_pair_id) in (
                 select public.web_account_pair_key(m.transfer_pair_id) from public.tx_items m
                  where m.user_id = p_uid and m.sync_id = any (v_ids) and m.transfer_pair_id is not null))
     order by t.sync_id for update;
  end if;

  -- La otra pata, solo si la pareja es de dos filas exactas: `partner` si vive en una cuenta; `inside` si también está aquí.
  with mine as (
    select t.*, public.web_account_pair_key(t.transfer_pair_id) as pair
      from public.tx_items t where t.user_id = p_uid and t.sync_id = any (v_ids) and not t.deleted
  ), legs as (
    select public.web_account_pair_key(t.transfer_pair_id) as pair, t.sync_id, t.account_ref, t.server_seq,
           count(*) over (partition by public.web_account_pair_key(t.transfer_pair_id)) as n,
           exists (select 1 from public.accounts a where a.user_id = p_uid and a.sync_id = t.account_ref and not a.deleted) as con_cuenta
      from public.tx_items t
     where t.user_id = p_uid and not t.deleted and t.transfer_pair_id is not null
       and public.web_account_pair_key(t.transfer_pair_id) in (select m.pair from mine m where m.pair is not null)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', m.sync_id, 'date', m.date, 'local_day', m.local_day, 'amount', m.amount, 'note', m.note,
           'currency', upper(coalesce(m.currency_code, 'USD')), 'type', m.balance_adjustment_type,
           'subcategory', m.subcategory_ref, 'category', m.category_ref,
           'blocked', case when m.balance_adjustment_type = 'transfer' or m.transfer_pair_id is not null then 'transfer' end,
           'group', false,
           'partner', case when l.con_cuenta then l.sync_id end, 'partner_account', case when l.con_cuenta then l.account_ref end,
           'inside', coalesce(l.sync_id = any (v_ids), false),
           'split_type', m.split_type, 'split_total', m.split_total_amount, 'split_mine', m.split_my_value,
           'seq', m.server_seq, 'partner_seq', l.server_seq) order by m.date desc nulls last, m.sync_id), '[]'::jsonb),
         md5(coalesce(string_agg(m.sync_id::text || ':' || m.server_seq || ':' || coalesce(l.server_seq::text, ''), ',' order by m.sync_id), ''))
    into v_tx, v_huella
    from mine m
    left join legs l on l.pair = m.pair and l.n = 2 and l.sync_id <> m.sync_id;

  return jsonb_build_object('tx', v_tx, 'huella', v_huella);
end;
$$;

-- ═══ 2 · Las operaciones (EXECUTE solo para `yala_web`) ═══════════════════════════════════════════════════════════════

create or replace function public.web_orphan_records()
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  return public.web_orphan_inventory(public.web_personal_write_guard(), false);
end;
$$;

create or replace function public.web_adopt_orphans(p_to uuid, p_huella text, p_conv jsonb, p_row_hlc text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_uid uuid := public.web_personal_write_guard();
  v_to jsonb;
  v_inv jsonb;
  v_target text;
  v_out jsonb;
  v_inside integer := 0;
  e jsonb;
begin
  if p_to is null or p_huella is null then
    raise exception 'yala_bad_request' using errcode = 'P0001';
  end if;
  -- El candado de la cuenta, antes de leer: quien la esté eliminando en otra pestaña termina primero.
  v_to := public.web_personal_row('accounts', p_to);
  if v_to is null or (v_to ->> 'deleted')::boolean or coalesce((v_to ->> 'is_archived')::boolean, false)
     or coalesce((v_to ->> 'is_system_account')::boolean, false) then
    raise exception 'yala_not_allowed' using errcode = 'P0001';
  end if;
  v_inv := public.web_orphan_inventory(v_uid, true);
  if v_inv ->> 'huella' is distinct from p_huella or jsonb_array_length(v_inv -> 'tx') = 0 then
    raise exception 'yala_conflict' using errcode = 'P0001';
  end if;

  -- Una transferencia con las dos patas aquí acabaría entera en la cuenta: no mueve dinero, y se quita. Cada pata, en su vuelta.
  for e in select value from jsonb_array_elements(v_inv -> 'tx') loop
    if (e ->> 'inside')::boolean then
      perform public.web_personal_apply('tx_items', (e ->> 'id')::uuid, 'tombstone', null, p_row_hlc);
      v_inside := v_inside + 1;
    end if;
  end loop;

  -- Con el origen en la moneda de destino, una transferencia en otra no lo para: pasa tal cual (`OrphanedRecordsLogic.moveOutcome`).
  v_target := upper(coalesce(v_to ->> 'currency_code', 'USD'));
  v_out := public.web_account_rewrite(v_uid, jsonb_build_object(
      'account', jsonb_build_object('id', null, 'currency', v_target),
      'tx', (select coalesce(jsonb_agg(x.value), '[]'::jsonb) from jsonb_array_elements(v_inv -> 'tx') x where not (x.value ->> 'inside')::boolean),
      'drafts', '[]'::jsonb, 'scheduled', '[]'::jsonb, 'favorites', '[]'::jsonb),
    v_target, p_to, p_conv, p_row_hlc);
  return jsonb_build_object('op', 'upsert', 'noop', false, 'moved', v_out -> 'moved', 'converted', v_out -> 'converted',
    'collapsed', (v_out ->> 'collapsed')::integer + v_inside);
end;
$$;

-- ═══ 3 · Permisos ══════════════════════════════════════════════════════════════════════════════════════════════════

revoke execute on function public.web_orphan_inventory(uuid, boolean) from public, anon, authenticated, yala_mcp_reader, yala_web;
revoke execute on function public.web_orphan_records() from public, anon, authenticated, yala_mcp_reader;
revoke execute on function public.web_adopt_orphans(uuid, text, jsonb, text) from public, anon, authenticated, yala_mcp_reader;
grant execute on function public.web_orphan_records() to yala_web;
grant execute on function public.web_adopt_orphans(uuid, text, jsonb, text) to yala_web;

-- ═══ 4 · Verificación: aborta si algo no es lo esperado ══════════════════════════════════════════════════════════════
do $verify$
declare
  v_sig text;
  v_role text;
  v_secdef boolean;
  v_config text[];
begin
  foreach v_sig in array array['public.web_orphan_records()', 'public.web_adopt_orphans(uuid,text,jsonb,text)', 'public.web_orphan_inventory(uuid,boolean)'] loop
    if to_regprocedure(v_sig) is null then
      raise exception 'web9_30 verify: falta %', v_sig;
    end if;
    select p.prosecdef, p.proconfig into v_secdef, v_config from pg_proc p where p.oid = to_regprocedure(v_sig);
    if not v_secdef or v_config is null or not ('search_path=public' = any (v_config)) then
      raise exception 'web9_30 verify: % no es SECURITY DEFINER con search_path=public', v_sig;
    end if;
    foreach v_role in array array['anon', 'authenticated', 'yala_mcp_reader'] loop
      if has_function_privilege(v_role, v_sig, 'EXECUTE') then
        raise exception 'web9_30 verify: % puede ejecutar %', v_role, v_sig;
      end if;
    end loop;
    if has_function_privilege('yala_web', v_sig, 'EXECUTE') <> (v_sig <> 'public.web_orphan_inventory(uuid,boolean)') then
      raise exception 'web9_30 verify: el permiso de yala_web en % no es el esperado', v_sig;
    end if;
  end loop;
  foreach v_role in array array['yala_web', 'yala_mcp_reader'] loop
    if has_table_privilege(v_role, 'public.tx_items', 'INSERT') or has_table_privilege(v_role, 'public.tx_items', 'UPDATE')
       or has_table_privilege(v_role, 'public.tx_items', 'DELETE') then
      raise exception 'web9_30 verify: % tiene permisos que no debe en tx_items', v_role;
    end if;
  end loop;
  raise notice 'web9_30 OK · ver y mover los registros sin cuenta: dos funciones, solo para yala_web';
end $verify$;
