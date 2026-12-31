#!/bin/bash
# Prueba de comportamiento de web9_27 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad3-grupos-administrar/sql/correr.sh
# El molde entero de Grupos (`supabase-groups-staging.ddl`), g22_01 (`set_member_role`), lo que web9_27 exige, web9_27 dos veces,
# `casos.sql`, la marcha atrás dos veces y otra vez web9_27. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_27: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55527}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -r "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -qE "ERROR|FALLO" "$TMP/ap.txt"; then echo "FALLO: $2"; grep -E "ERROR|LINE|FALLO" "$TMP/ap.txt" | head -5; exit 1; fi; }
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
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" > "$TMP/ap.txt" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; grep ERROR "$TMP/ap.txt"; exit 1; }
$P -c "create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as \$\$ select jsonb_build_object('imitacion', 'yala_mcp_reader') \$\$" >/dev/null
SQL="$S/web9_27_paridad_grupos_administrar.sql"; RB="$S/web9_27_paridad_grupos_administrar_rollback.sql"
for f in web3_01_grupos_lectura web3_02_grupos_escritura web7_02_grupos_gestion; do aplicar "$S/$f.sql" "$f no se aplica"; done
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin g22_01"; exit 1; fi
aplicar "$REPO/qa/cloud/g22_01_set_member_role.sql" "g22_01 no se aplica"
definicion() { $P -At -c "select md5(pg_get_functiondef('public.web_update_group(text,jsonb,jsonb,text,text)'::regprocedure))"; }
ANTES="$(definicion)"
aplicar "$SQL" "web9_27 no se aplica"
aplicar "$SQL" "web9_27 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_27: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
[ "$(definicion)" = "$ANTES" ] || { echo "FALLO: la marcha atrás no deja web7_02 como estaba"; exit 1; }
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_27 no se vuelve a aplicar"
echo "web9_27 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
