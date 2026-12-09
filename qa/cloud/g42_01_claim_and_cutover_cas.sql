-- =====================================================================================================
-- g42_01 · El relevo del claim y el cutover del líder ya no se cruzan en el servidor (CAS en los dos UPDATE)
--
-- QUÉ GANA EL USUARIO. El teléfono A lleva más de una hora callado a mitad de la activación de la nube y, en el mismo
-- instante en que vuelve y termina el último paso, el teléfono B pide entrar. Hasta hoy, si las dos peticiones se
-- cruzaban en el servidor, B podía quedarse con el relevo de una activación que ya había terminado y volver a subir
-- todos sus datos encima; o, en el orden contrario, A estampaba el fin de la activación siendo ya un líder desplazado.
-- Ahora el segundo en escribir vuelve a mirar la fila y se queda con lo que de verdad hay. Ticket
-- `claim-takeover-races-the-leader-cutover-without-cas`, opción A de Jürgen (2026-12-09).
--
-- === LO MEDIDO ANTES DE CAMBIAR NADA (2026-12-09, sin acceso a staging ni producción) ===
--   · `claim_account` (5 args) vivo = el cuerpo de g31_01, md5(prosrc) 122f05d743968e7b29c4eda06b7ec21c, medido en LOS
--     DOS entornos al aplicar g31_01 (qa/cloud/README.md). Reconstruido aquí desde ese fichero: da el mismo md5.
--   · `migration_progress` vivo, md5 776dac35d585393fabeabedf8eafee82 en los dos entornos (g31_01, cabecera). Su cuerpo
--     no está en el repo como fichero: sale de `fixtures/migration_progress.g15_02.functiondef.sql` (md5 14fc5e2c…) más
--     la transformación de g17_01, y esa reconstrucción da 776dac35… (banco `g17_01-local-test.sh`, MD5_FINAL_REAL).
--   · El UPDATE del relevo filtra solo `where id = v_uid`, y el del `cutover`, también: ninguno vuelve a comprobar lo que
--     leyó. En READ COMMITTED el segundo en escribir espera el bloqueo, re-evalúa solo `id = v_uid` y escribe igual.
--
-- === EL CAMBIO (se transforma el cuerpo vivo, no se re-pega) ===
--   1. `claim_account`, relevo de un líder vencido: el UPDATE exige además `migration_in_progress`, `migrated_at is null`
--      y `migration_updated_at = v_updated` (lo que leyó). Sin `found`, relee la fila y clasifica:
--        · sigue en curso con este dispositivo de líder → `created` (reclamo idempotente, como la rama de siempre);
--        · sigue en curso con otro líder → `claiming_in_progress`: el lease se acaba de renovar (latido, cutover o
--          relevo ajeno), así que la rama de siempre daría eso mismo;
--        · ya no está en curso (el líder cerró, o empezó la vuelta) → `existing_stable` con el sello de g16_02, como la
--          rama final de siempre para un claim con `migration` de otro dispositivo.
--   2. `migration_progress('cutover')`: el UPDATE exige `leader_device_id = p_device_id`. Sin `found` → `other_leader`,
--      la misma respuesta que la guarda de líder de arriba (el cliente ya la trata: `ForwardStepBlocker.otherDevice`).
--   Nada más cambia: ni firmas, ni grants, ni `search_path`, ni el resto de ramas.
--
-- === APLICACIÓN === (`g42_01-remote.sh apply` lo envuelve en UNA transacción: los set_config del §0 son locales)
--     cuerpo vivo de cada función                  | qué hace
--     ---------------------------------------------|-----------------------------------------------
--     el md5 de partida (arriba)                   | lo transforma y verifica el md5 de llegada
--     ya el md5 de llegada de este fichero         | no-op; el §3 corre igual
--     cualquier otro                               | ABORTA (no toca ninguna de las dos)
--   Rollback: `g42_01_rollback.sql` (la transformación inversa, con las mismas guardas).
--   Orden: solo SQL. Ni el Worker ni la app cambian: las respuestas nuevas son las que ya existían.
-- =====================================================================================================

-- ── 0 · Guarda de partida ────────────────────────────────────────────────────────────────────────────
do $guard$
declare
  v_claim text;
  v_prog  text;
  c_claim_virgen constant text := '122f05d743968e7b29c4eda06b7ec21c';
  c_claim_final  constant text := '6a0c66fce990269e911b0ad968ecd322';  -- medido con el banco local (ver nota)
  c_prog_virgen  constant text := '776dac35d585393fabeabedf8eafee82';
  c_prog_final   constant text := 'a0b3fa4efb8d6738d9fc9b4ef4a2a566';  -- medido con el banco local (ver nota)
begin
  select prosrc into v_claim from pg_proc
   where oid = to_regprocedure('public.claim_account(text,text,boolean,text,boolean)');
  select prosrc into v_prog from pg_proc
   where oid = to_regprocedure('public.migration_progress(text,text)');
  if v_claim is null or v_prog is null then
    raise exception 'g42_01: falta claim_account(5 args) o migration_progress(2 args). Abortada.';
  end if;

  if md5(v_claim) = c_claim_virgen then
    perform set_config('yala.g42_01_claim', 'virgen', true);
  elsif md5(v_claim) = c_claim_final then
    perform set_config('yala.g42_01_claim', 'final', true);
    raise notice 'g42_01: claim_account ya tiene el CAS (md5 %). No-op.', md5(v_claim);
  else
    raise exception 'g42_01: claim_account no es el cuerpo esperado (md5 %). Abortada.', md5(v_claim);
  end if;

  if md5(v_prog) = c_prog_virgen then
    perform set_config('yala.g42_01_prog', 'virgen', true);
  elsif md5(v_prog) = c_prog_final then
    perform set_config('yala.g42_01_prog', 'final', true);
    raise notice 'g42_01: migration_progress ya tiene el CAS (md5 %). No-op.', md5(v_prog);
  else
    raise exception 'g42_01: migration_progress no es el cuerpo esperado (md5 %). Abortada.', md5(v_prog);
  end if;
end $guard$;
-- Nota: los md5 «final» de arriba son los que deja ESTE fichero sobre el cuerpo de partida, medidos con el banco local
-- (Postgres 17, los dos cuerpos reconstruidos desde el repo). Si el §1 calcula otro, aborta antes de crear nada.

-- ── 1 · Las dos transformaciones ─────────────────────────────────────────────────────────────────────
-- Cada una sustituye UN tramo literal que tiene que aparecer exactamente una vez, comprueba que la inversa devuelve el
-- cuerpo de partida byte a byte y que el resultado es el md5 fijado, y solo entonces recrea la función.
do $mig$
declare
  v_src  text;
  v_new  text;
  c_claim_virgen constant text := '122f05d743968e7b29c4eda06b7ec21c';
  c_claim_final  constant text := '6a0c66fce990269e911b0ad968ecd322';
  c_prog_virgen  constant text := '776dac35d585393fabeabedf8eafee82';
  c_prog_final   constant text := 'a0b3fa4efb8d6738d9fc9b4ef4a2a566';
  -- claim_account · el relevo de un líder vencido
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
  -- migration_progress · el cutover del líder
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
  -- claim_account
  if current_setting('yala.g42_01_claim', true) = 'virgen' then
    select prosrc into v_src from pg_proc where oid = 'public.claim_account(text,text,boolean,text,boolean)'::regprocedure;
    if (length(v_src) - length(replace(v_src, c_claim_old, ''))) / length(c_claim_old) <> 1 then
      raise exception 'g42_01: el tramo del relevo no aparece exactamente una vez en claim_account. Abortada.';
    end if;
    v_new := replace(v_src, c_claim_old, c_claim_new);
    if md5(replace(v_new, c_claim_new, c_claim_old)) <> c_claim_virgen then
      raise exception 'g42_01: la transformación de claim_account no es invertible. Abortada.';
    end if;
    if md5(v_new) <> c_claim_final then
      raise exception 'g42_01: claim_account quedaría con md5 %, fijado %. Abortada.', md5(v_new), c_claim_final;
    end if;
    execute format(
      'create or replace function public.claim_account(p_device_id text, p_provider text, p_migration boolean DEFAULT false, p_kind text DEFAULT ''complete''::text, p_recutover boolean DEFAULT false) returns jsonb language plpgsql set search_path to ''public'' as %L',
      v_new);
    raise notice 'g42_01: claim_account con CAS en el relevo (md5 %).', md5(v_new);
  end if;

  -- migration_progress
  if current_setting('yala.g42_01_prog', true) = 'virgen' then
    select prosrc into v_src from pg_proc where oid = 'public.migration_progress(text,text)'::regprocedure;
    if (length(v_src) - length(replace(v_src, c_prog_old, ''))) / length(c_prog_old) <> 1 then
      raise exception 'g42_01: el tramo del cutover no aparece exactamente una vez en migration_progress. Abortada.';
    end if;
    v_new := replace(v_src, c_prog_old, c_prog_new);
    if md5(replace(v_new, c_prog_new, c_prog_old)) <> c_prog_virgen then
      raise exception 'g42_01: la transformación de migration_progress no es invertible. Abortada.';
    end if;
    if md5(v_new) <> c_prog_final then
      raise exception 'g42_01: migration_progress quedaría con md5 %, fijado %. Abortada.', md5(v_new), c_prog_final;
    end if;
    execute format(
      'create or replace function public.migration_progress(p_device_id text, p_action text) returns jsonb language plpgsql set search_path to ''public'' as %L',
      v_new);
    raise notice 'g42_01: migration_progress con CAS en el cutover (md5 %).', md5(v_new);
  end if;
end $mig$;

-- ── 2 · Verificación estructural ─────────────────────────────────────────────────────────────────────
do $verify$
declare
  v_row record;
begin
  for v_row in
    select p.oid::regprocedure::text as fn, p.prosecdef, p.proconfig, md5(p.prosrc) as m,
           has_function_privilege('authenticated', p.oid, 'EXECUTE') as auth_exec
      from pg_proc p
     where p.oid in ('public.claim_account(text,text,boolean,text,boolean)'::regprocedure,
                     'public.migration_progress(text,text)'::regprocedure)
  loop
    if v_row.prosecdef then raise exception 'g42_01 verify: % tiene que ser SECURITY INVOKER', v_row.fn; end if;
    if v_row.proconfig is distinct from array['search_path=public'] then
      raise exception 'g42_01 verify: % con search_path inesperado %', v_row.fn, v_row.proconfig;
    end if;
    if not v_row.auth_exec then raise exception 'g42_01 verify: authenticated sin EXECUTE en %', v_row.fn; end if;
    if v_row.m not in ('6a0c66fce990269e911b0ad968ecd322', 'a0b3fa4efb8d6738d9fc9b4ef4a2a566') then
      raise exception 'g42_01 verify: % quedó con md5 %, que no es el de este fichero', v_row.fn, v_row.m;
    end if;
    raise notice 'g42_01 · % md5 de llegada: %', v_row.fn, v_row.m;
  end loop;
  if (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname = 'claim_account') <> 1 then
    raise exception 'g42_01 verify: tiene que quedar UNA claim_account';
  end if;
end $verify$;

-- ── 3 · Verificación de COMPORTAMIENTO (en serie) ────────────────────────────────────────────────────
-- La carrera no se puede montar dentro de una transacción: la prueba con dos sesiones y `pg_sleep` está en el banco
-- local (ver el PR). Aquí se comprueba que el camino SIN carrera da lo de siempre. Cada escenario se deshace al acabar.
-- Partidas: `vencida` = ida en curso, líder L, latido de hace 2 h, sin cutover · `viva` = lo mismo con latido de ahora.
-- Llamadas: T = claim de migración del dispositivo B · C = cutover del líder L · X = cutover de B (no lidera).
do $conducta$
declare
  v_uid    uuid;
  v_ret    jsonb;
  v_got    text;
  v_prof   record;
  v_fallos text := '';
  v_n      int := 0;
  e        text[];
  escen text[][] := array[
    array['relevo de un líder vencido → B lidera',            'vencida', 'T', 'created',              'g42-01-B'],
    array['claim con el lease vivo → espera',                 'viva',    'T', 'claiming_in_progress', 'g42-01-L'],
    array['cutover del líder → estampa',                      'vencida', 'C', 'ok',                   'g42-01-L'],
    array['cutover de quien no lidera → other_leader',        'vencida', 'X', 'other_leader',         'g42-01-L']
  ];
begin
  foreach e slice 1 in array escen loop
    v_n := v_n + 1;
    v_got := null; v_ret := null; v_prof := null;
    begin
      v_uid := gen_random_uuid();
      insert into auth.users (id, instance_id, aud, role, email, created_at, updated_at)
        values (v_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
                'g42-01-verify-' || replace(v_uid::text, '-', '') || '@invalid.local', now(), now());
      perform set_config('yala.kind_write', txid_current()::text, true);
      insert into public.profiles (id, provider, kind, personal_claimed_at, leader_device_id, migration_in_progress,
                                   migration_updated_at)
        values (v_uid, 'google', 'complete', now() - interval '3 hours', 'g42-01-L', true,
                case e[2] when 'vencida' then now() - interval '2 hours' else now() end);
      perform set_config('yala.kind_write', '', true);
      perform set_config('request.jwt.claims', json_build_object('sub', v_uid::text, 'role', 'authenticated')::text, true);
      case e[3]
        when 'T' then v_ret := public.claim_account('g42-01-B', 'google', true, 'complete', false);
                      v_got := v_ret->>'state';
        when 'C' then v_ret := public.migration_progress('g42-01-L', 'cutover');
        when 'X' then v_ret := public.migration_progress('g42-01-B', 'cutover');
      end case;
      if e[3] in ('C', 'X') then
        v_got := case when (v_ret->>'ok')::boolean then 'ok' else v_ret->>'reason' end;
      end if;
      select leader_device_id, migrated_at into v_prof from public.profiles where id = v_uid;
      raise exception 'g42_01_deshacer';
    exception
      when others then
        if sqlerrm <> 'g42_01_deshacer' then
          v_fallos := v_fallos || format(E'\n  · %s: el andamio falló: %s', e[1], sqlerrm);
        elsif v_got is distinct from e[4] then
          v_fallos := v_fallos || format(E'\n  · %s: esperado %s, obtenido %s (%s)', e[1], e[4], v_got, v_ret);
        elsif v_prof.leader_device_id is distinct from e[5] then
          v_fallos := v_fallos || format(E'\n  · %s: líder %s, esperado %s', e[1], v_prof.leader_device_id, e[5]);
        elsif (e[3] = 'C') <> (v_prof.migrated_at is not null) then
          v_fallos := v_fallos || format(E'\n  · %s: migrated_at %s', e[1], v_prof.migrated_at);
        end if;
    end;
  end loop;
  if v_fallos <> '' then
    raise exception 'g42_01 conducta: fallaron escenarios (de %):%', v_n, v_fallos;
  end if;
  raise notice 'g42_01 OK · %/% escenarios en serie.', v_n, v_n;
end $conducta$;
