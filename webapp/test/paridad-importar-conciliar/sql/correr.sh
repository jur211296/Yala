#!/bin/bash
# Prueba de comportamiento de web9_03 contra un Postgres EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad-importar-conciliar/sql/correr.sh
# Reusa la imitación de Supabase de web6_01, con `merchant_memory` de `supabase-staging.ddl`. Aplica web6_01 y web7_01, web9_03
# dos veces, corre `casos.sql`, la marcha atrás dos veces y otra vez web9_03. Termina con «TODO VERDE» o el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; W6="$REPO/webapp/test/escritura-personal/sql"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_03: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55493}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$W6/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments|merchant_memory) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$W6/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments','merchant_memory']/"
} > "$TMP/base.sql"
$P -f "$TMP/base.sql" >/dev/null
SQL="$REPO/webapp/supabase/web9_03_paridad_importar_conciliar.sql"; RB="$REPO/webapp/supabase/web9_03_paridad_importar_conciliar_rollback.sql"
correr() { local s; s="$($P -f "$1" 2>&1)" || { echo "$s" | grep -E "ERROR|FALLO" | head -3; echo "falló: $1"; exit 1; }; }
correr "$REPO/webapp/supabase/web6_01_escritura_personal.sql"
correr "$REPO/webapp/supabase/web7_01_favoritos_escritura.sql"
correr "$SQL"; correr "$SQL"
correr "$D/casos.sql"
correr "$RB"; correr "$RB"
$P -c "select t_ok(not ('merchant_memory' = any (public.web_personal_entities())) and 'favorite_payments' = any (public.web_personal_entities()), 'la marcha atrás deja las demás tablas');" >/dev/null
correr "$SQL"
echo "web9_03 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
