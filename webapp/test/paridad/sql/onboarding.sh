#!/bin/bash
# Prueba de comportamiento de web7_05 (alta desde la web, paridad 9/9) contra un Postgres 17 EFÍMERO y local (no toca
# Supabase).
#   bash webapp/test/paridad/sql/onboarding.sh
# Reusa la imitación de Supabase de web6_01 (`test/escritura-personal/sql/`), con `profiles` ampliada a las columnas que
# lee web7_05 y una `claim_account` de IMITACIÓN con la firma de g31_01 (crea, promueve la fila ligera de Grupos o
# contesta `existing_stable`): lo que se prueba es la envoltura de la web, no `claim_account`, que ya tiene sus pruebas
# en `qa/cloud/`. Aplica web6_01 y web7_05 dos veces, corre `onboarding_casos.sql`, aplica la marcha atrás dos veces y
# vuelve a aplicar web7_05. Termina con «TODO VERDE» o con el primer «FALLO». Requiere `initdb`/`pg_ctl`/`psql`.
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; W6="$REPO/webapp/test/escritura-personal/sql"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web7_05: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55443}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null 2>&1
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null 2>&1
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$W6/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$W6/imitacion_supabase.sql"
  cat <<'SQL'
-- web7_05: las columnas de `profiles` que lee, y `claim_account` de imitación (firma de g31_01, SECURITY INVOKER).
alter table public.profiles add column provider text, add column leader_device_id text,
  add column migration_in_progress boolean not null default false, add column reverse_in_progress boolean not null default false,
  add column migrated_at timestamptz, add column personal_adopted_at timestamptz, add column reverted_at timestamptz,
  add column personal_claimed_at timestamptz;
create function public.claim_account(p_device_id text, p_provider text, p_migration boolean default false,
  p_kind text default 'complete', p_recutover boolean default false)
returns jsonb language plpgsql set search_path to 'public' as $$
declare v_uid uuid := auth.uid(); v_row public.profiles%rowtype;
begin
  if v_uid is null then raise exception 'claim_account: no auth.uid()'; end if;
  insert into public.profiles (id, kind, provider, leader_device_id, personal_claimed_at)
    values (v_uid, p_kind, p_provider, p_device_id, now()) on conflict (id) do nothing;
  if found then return jsonb_build_object('state', 'created', 'kind', p_kind); end if;
  select * into v_row from public.profiles where id = v_uid;
  if v_row.migration_in_progress and v_row.leader_device_id is distinct from p_device_id then
    return jsonb_build_object('state', 'claiming_in_progress', 'kind', v_row.kind);
  end if;
  if v_row.personal_claimed_at is null then
    update public.profiles set kind = 'complete', personal_claimed_at = now(), provider = p_provider, leader_device_id = p_device_id where id = v_uid;
    return jsonb_build_object('state', 'created', 'kind', 'complete');
  end if;
  return jsonb_build_object('state', 'existing_stable', 'kind', v_row.kind);
end $$;
grant execute on function public.claim_account(text, text, boolean, text, boolean) to anon, authenticated;
SQL
} > "$TMP/base.sql"
$P -f "$TMP/base.sql" >/dev/null 2>&1
S="$REPO/webapp/supabase"; SQL="$S/web7_05_onboarding_web.sql"; RB="$S/web7_05_rollback.sql"
aplica() { $P -f "$1" 2>&1 | grep -E "ERROR" && { echo "web7_05: falló $(basename "$1")"; exit 1; } || true; }
aplica "$S/web6_01_escritura_personal.sql"; aplica "$SQL"; aplica "$SQL"
if ! $P -f "$D/onboarding_casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
aplica "$RB"; aplica "$RB"
$P -c "select t_ok(to_regprocedure('public.web_upsert_account(uuid,jsonb,text)') is not null, 'rollback no toca web6_01');
       select t_ok(to_regprocedure('public.claim_account(text,text,boolean,text,boolean)') is not null, 'rollback no toca claim_account');
       select t_ok((select count(*) from public.categories) > 0, 'rollback no borra lo sembrado');" 2>&1 | grep -E "ERROR" && exit 1
aplica "$SQL"
echo "web7_05 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/onboarding_casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
