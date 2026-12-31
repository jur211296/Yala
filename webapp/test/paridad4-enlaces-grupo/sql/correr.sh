#!/bin/bash
# Prueba de comportamiento de web9_33 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad4-enlaces-grupo/sql/correr.sh
# El molde entero de Grupos (`supabase-groups-staging.ddl`), web9_33 dos veces, `casos.sql`, la marcha atrás dos veces y otra vez
# web9_33. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_33: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55532}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -r "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -qE "ERROR|FALLO" "$TMP/ap.txt"; then echo "FALLO: $2"; grep -E "ERROR|LINE|FALLO" "$TMP/ap.txt" | head -5; exit 1; fi; }
SQL="$S/web9_33_paridad_enlaces_de_grupo.sql"; RB="$S/web9_33_paridad_enlaces_de_grupo_rollback.sql"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
  cat <<'SQL'
create role service_role nologin; create role supabase_admin nologin; create role yala_push nologin;
alter table auth.users add column email text;
create or replace function auth.uid() returns uuid language sql stable as $$ select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid $$;
create function auth.role() returns text language sql stable as $$ select auth.jwt() ->> 'role' $$;
create schema extensions; create extension pgcrypto with schema extensions;
SQL
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin el molde de Grupos"; exit 1; fi
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" > "$TMP/ap.txt" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; grep ERROR "$TMP/ap.txt"; exit 1; }
aplicar "$SQL" "web9_33 no se aplica"
aplicar "$SQL" "web9_33 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_33: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
[ "$($P -At -c "select count(*) from pg_proc where proname = 'list_group_invites'")" = 0 ] || { echo "FALLO: la marcha atrás deja la función"; exit 1; }
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_33 no se vuelve a aplicar"
echo "web9_33 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
