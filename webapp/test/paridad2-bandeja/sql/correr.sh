#!/bin/bash
# Prueba de comportamiento de web9_11 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-bandeja/sql/correr.sh
# Reutiliza la imitación de Supabase de `test/escritura-personal/sql`; aplica web5_01, web6_01 y web9_01, web9_11 dos veces, corre
# `casos.sql`, la marcha atrás dos veces y vuelve a aplicar. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_11: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55510}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
  # Las tablas de Grupos, con sus columnas cifradas como están en la nube (bytea), y quién es miembro activo.
  awk '/^create table public.(group_members|split_expenses|split_settlements) /,/^\);/' "$REPO/supabase-groups-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq bigint not null/server_seq bigint not null default nextval('public.seq')/"
  awk '/^create function public.is_group_writer/,/^\$\$;/' "$REPO/supabase-groups-staging.ddl"
} > "$TMP/base.sql"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "$2"; grep -E "ERROR|LINE" "$TMP/ap.txt" | head -3; exit 1; fi; }
aplicar "$TMP/base.sql" "la imitación no monta"
SQL="$S/web9_11_paridad_bandeja_grupos.sql"; RB="$S/web9_11_paridad_bandeja_grupos_rollback.sql"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web6_01"; exit 1; fi
# `auth.uid()` como el de Supabase, que lee la sesión sin llamar a otra función de `auth` (dentro de una vista se expande).
$P -c "create or replace function auth.uid() returns uuid language sql stable as \$\$ select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid \$\$" >/dev/null
$P -c "revoke select on public.inbox_drafts from yala_mcp_reader" >/dev/null
aplicar "$S/web5_01_bandeja_columnas.sql" "web5_01 no se aplica"
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
aplicar "$S/web9_01_paridad_bandeja.sql" "web9_01 no se aplica"
aplicar "$SQL" "web9_11 no se aplica"
aplicar "$SQL" "web9_11 no es idempotente"
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
grep "TIEMPO" "$TMP/salida.txt" || true
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_11 no se vuelve a aplicar"
echo "web9_11 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
