#!/bin/bash
# Prueba de comportamiento de web9_30 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad3-salud-financiera/sql/correr.sh
# Sobre la imitación de `test/escritura-personal/sql`, con web6_01, web7_01, la pieza de web7_05 y web9_07, de la que depende. Aplica
# web9_30 dos veces, `casos.sql`, la marcha atrás dos veces y vuelve a aplicar. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_30: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55530}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments']/"
} > "$TMP/base.sql"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "$2"; grep -E "ERROR|LINE" "$TMP/ap.txt" | head -3; exit 1; fi; }
aplicar "$TMP/base.sql" "la imitación no monta"
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
SQL="$S/web9_30_paridad_sin_cuenta.sql"; RB="$S/web9_30_paridad_sin_cuenta_rollback.sql"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1 || ! grep -q "falta web9_07" "$TMP/ap.txt"; then echo "FALLO: se aplica sin web9_07"; exit 1; fi
aplicar "$S/web7_01_favoritos_escritura.sql" "web7_01 no se aplica"
awk '/^create or replace function public.web_onboarding_cols_ok/,/^\$\$;/' "$S/web7_05_onboarding_web.sql" > "$TMP/cols.sql"
aplicar "$TMP/cols.sql" "web_onboarding_cols_ok no se aplica"
aplicar "$S/web9_07_paridad_cuentas.sql" "web9_07 no se aplica"
aplicar "$SQL" "web9_30 no se aplica"
aplicar "$SQL" "web9_30 no es idempotente"
aplicar "$D/casos.sql" "FALLO en los casos"
grep -q "TODO VERDE" "$TMP/ap.txt" || { tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_30 no se vuelve a aplicar"
aplicar "$RB" "la marcha atrás falla"
aplicar "$S/web9_07_paridad_cuentas_rollback.sql" "la marcha atrás de web9_07 no convive"
echo "web9_30 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
