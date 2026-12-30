#!/bin/bash
# Prueba de comportamiento de web9_10 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-registros-acciones/sql/correr.sh
# Junta la imitación de Supabase de `test/escritura-personal/sql` con el molde de Grupos (`supabase-groups-staging.ddl`), aplica
# web3_01, web3_02, web6_01, web9_09 y web9_10 (dos veces), corre `casos.sql`, la marcha atrás dos veces y vuelve a aplicar.
# Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_10: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55510}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|group_bridge_prefs|user_preferences) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
  # Lo que pide el molde de Grupos y la imitación personal no trae.
  cat <<'EOF'
create role service_role nologin; create role supabase_admin nologin; create role yala_push nologin;
create schema extensions; create extension pgcrypto with schema extensions;
create function auth.role() returns text language sql stable as $$ select auth.jwt() ->> 'role' $$;
create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as $$ select jsonb_build_object('imitacion', 'yala_mcp_reader') $$;
EOF
} > "$TMP/base.sql"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "FALLO: $2"; grep -E "ERROR|LINE|DETAIL" "$TMP/ap.txt" | head -5; exit 1; fi; }
aplicar "$TMP/base.sql" "la imitación no monta"
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" > "$TMP/ddl" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; tail -5 "$TMP/ddl"; exit 1; }
SQL="$S/web9_10_paridad_registros_acciones.sql"; RB="$S/web9_10_paridad_registros_acciones_rollback.sql"
for f in web3_01_grupos_lectura web3_02_grupos_escritura web6_01_escritura_personal; do aplicar "$S/$f.sql" "$f no se aplica"; done
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web9_09"; exit 1; fi
aplicar "$S/web9_09_paridad_registros.sql" "web9_09 no se aplica"
aplicar "$SQL" "web9_10 no se aplica"
aplicar "$SQL" "web9_10 no es idempotente"
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$S/web9_09_paridad_registros_rollback.sql" "tras la marcha atrás de web9_10, la de web9_09 falla"
aplicar "$S/web9_09_paridad_registros.sql" "web9_09 no se vuelve a aplicar"
aplicar "$SQL" "web9_10 no se vuelve a aplicar"
echo "web9_10 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
