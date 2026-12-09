-- =====================================================================================================
-- g42_01 · ROLLBACK · quita el CAS del relevo de `claim_account` y del cutover de `migration_progress`
--
-- La transformación inversa de `g42_01_claim_and_cutover_cas.sql`, con los MISMOS tramos literales (copiados de su §1:
-- si se cambia uno, se cambia en los dos ficheros). Cada función, por separado:
--     md5 de llegada de g42_01 → vuelve al de partida y lo verifica
--     md5 de partida            → no-op
--     cualquier otro            → ABORTA sin tocar ninguna de las dos
-- Se aplica en una transacción (`g42_01-remote.sh <entorno> rollback`).
-- =====================================================================================================

do $rollback$
declare
  v_claim text;
  v_prog  text;
  v_new   text;
  c_claim_virgen constant text := '122f05d743968e7b29c4eda06b7ec21c';
  c_claim_final  constant text := '6a0c66fce990269e911b0ad968ecd322';
  c_prog_virgen  constant text := '776dac35d585393fabeabedf8eafee82';
  c_prog_final   constant text := 'a0b3fa4efb8d6738d9fc9b4ef4a2a566';
  c_claim_old constant text := $o$
        set leader_device_id = p_device_id, migration_updated_at = now()
        where id = v_uid;
      return jsonb_build_object('state', 'created', 'has_personal_writes', exists (select 1 from public.sync_seq_counters where user_id = v_uid), 'kind', v_kind);  -- takeover: this device now leads
    end if;$o$;
  c_claim_new constant text := $n$
        set leader_device_id = p_device_id, migration_updated_at = now()
        where id = v_uid
          and migration_in_progress
          and migrated_at is null
          and migration_updated_at = v_updated;
      if found then
        return jsonb_build_object('state', 'created', 'has_personal_writes', exists (select 1 from public.sync_seq_counters where user_id = v_uid), 'kind', v_kind);  -- takeover: this device now leads
      end if;
      -- g42_01: alguien escribió la fila entre la lectura y este UPDATE (el cutover del líder, su latido, su `complete`,
      -- otro relevo o una vuelta). Se relee y se clasifica con lo que hay, nunca con lo que se leyó.
      select migration_in_progress, leader_device_id, migrated_at, reverse_in_progress, provider, migration_updated_at, kind
        into v_mip, v_leader, v_migrated, v_reverse, v_provider, v_updated, v_kind
        from public.profiles where id = v_uid;
      if v_mip and v_leader = p_device_id then
        return jsonb_build_object('state', 'created', 'has_personal_writes', exists (select 1 from public.sync_seq_counters where user_id = v_uid), 'kind', v_kind);  -- reclamo idempotente
      elsif v_mip then
        return jsonb_build_object('state', 'claiming_in_progress', 'kind', v_kind);  -- el lease se acaba de renovar
      end if;
      -- La migración ya no está en curso: este teléfono entra en la cuenta, como en la rama final (sello de g16_02).
      if v_leader is distinct from p_device_id then
        update public.profiles set personal_adopted_at = now()
          where id = v_uid and personal_adopted_at is null;
      end if;
      return jsonb_build_object(
        'state', 'existing_stable',
        'kind', v_kind,
        'profile', jsonb_build_object(
          'migrated_at', v_migrated,
          'migration_in_progress', v_mip,
          'reverse_in_progress', v_reverse,
          'provider', v_provider
        )
      );
    end if;$n$;
  c_prog_old constant text := $o$
      set migrated_at = coalesce(migrated_at, now()), migration_updated_at = now()
      where id = v_uid;
    return jsonb_build_object('ok', true);$o$;
  c_prog_new constant text := $n$
      set migrated_at = coalesce(migrated_at, now()), migration_updated_at = now()
      where id = v_uid
        and leader_device_id = p_device_id;
    -- g42_01: un relevo que se escribió entre la guarda de líder y este UPDATE gana; este teléfono ya no lidera.
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'other_leader');
    end if;
    return jsonb_build_object('ok', true);$n$;
begin
  select prosrc into v_claim from pg_proc
   where oid = to_regprocedure('public.claim_account(text,text,boolean,text,boolean)');
  select prosrc into v_prog from pg_proc
   where oid = to_regprocedure('public.migration_progress(text,text)');
  if v_claim is null or v_prog is null then
    raise exception 'g42_01 rollback: falta claim_account(5 args) o migration_progress(2 args). Abortado.';
  end if;
  if md5(v_claim) not in (c_claim_virgen, c_claim_final) then
    raise exception 'g42_01 rollback: claim_account con md5 %, ni el de g42_01 ni el de partida. Abortado.', md5(v_claim);
  end if;
  if md5(v_prog) not in (c_prog_virgen, c_prog_final) then
    raise exception 'g42_01 rollback: migration_progress con md5 %, ni el de g42_01 ni el de partida. Abortado.', md5(v_prog);
  end if;

  if md5(v_claim) = c_claim_final then
    v_new := replace(v_claim, c_claim_new, c_claim_old);
    if md5(v_new) <> c_claim_virgen then
      raise exception 'g42_01 rollback: claim_account no vuelve al cuerpo de partida (md5 %). Abortado.', md5(v_new);
    end if;
    execute format(
      'create or replace function public.claim_account(p_device_id text, p_provider text, p_migration boolean DEFAULT false, p_kind text DEFAULT ''complete''::text, p_recutover boolean DEFAULT false) returns jsonb language plpgsql set search_path to ''public'' as %L',
      v_new);
    raise notice 'g42_01 rollback: claim_account vuelve a g31_01 (md5 %).', md5(v_new);
  else
    raise notice 'g42_01 rollback: claim_account ya estaba sin el CAS. No-op.';
  end if;

  if md5(v_prog) = c_prog_final then
    v_new := replace(v_prog, c_prog_new, c_prog_old);
    if md5(v_new) <> c_prog_virgen then
      raise exception 'g42_01 rollback: migration_progress no vuelve al cuerpo de partida (md5 %). Abortado.', md5(v_new);
    end if;
    execute format(
      'create or replace function public.migration_progress(p_device_id text, p_action text) returns jsonb language plpgsql set search_path to ''public'' as %L',
      v_new);
    raise notice 'g42_01 rollback: migration_progress vuelve a g17_01 (md5 %).', md5(v_new);
  else
    raise notice 'g42_01 rollback: migration_progress ya estaba sin el CAS. No-op.';
  end if;
end $rollback$;
