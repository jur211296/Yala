#!/bin/bash
# Prueba de comportamiento de web9_05 (Grupos vuelve a cargar en la web, YAL-836) contra un Postgres EFÍMERO y local. No
# toca Supabase.
#   bash webapp/test/grupos-lectura-web/sql/correr.sh
# Monta la imitación de Supabase y el molde de Grupos, aplica web3_01 y web3_02 (la web lee) y después las migraciones reales
# que recrearon las funciones (g37_01, g43_01, prestamos_2_4): ahí se reproduce el fallo, con los permisos medidos en staging
# el 29-dic. Luego web9_05 dos veces, su marcha atrás dos veces y otra vez web9_05.
# Termina con «TODO VERDE» o con el primer «FALLO». Requiere `initdb`/`pg_ctl`/`psql` (Homebrew postgresql@17).
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; SQLD="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_05: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55495}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
corre() {  # $1 = fichero · $2 = qué es · $3 = lo que tiene que decir (opcional)
  if ! $P -f "$1" >"$TMP/salida" 2>&1 || grep -qE "ERROR|FALLO" "$TMP/salida"; then
    echo "FALLO: $2"; cat "$TMP/salida"; exit 1
  fi
  [ -z "${3:-}" ] || grep -q "$3" "$TMP/salida" || { echo "FALLO: $2 sin su «${3}»"; cat "$TMP/salida"; exit 1; }
}

cat > "$TMP/imitacion.sql" <<'SQL'
create role anon nologin; create role authenticated nologin; create role service_role nologin;
create role authenticator nologin; create role supabase_admin nologin; create role supabase_auth_admin nologin;
create role yala_push nologin; create role yala_mcp_reader nologin;
create schema auth; create schema extensions;
create table auth.users (id uuid primary key, email text);
create table auth.sessions (id uuid primary key, oauth_client_id uuid);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create function auth.jwt() returns jsonb language sql stable as
  $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
create function auth.role() returns text language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.role', true), '') $$;
create extension pgcrypto with schema extensions;
create table public.profiles (id uuid primary key);
SQL
corre "$TMP/imitacion.sql" "la imitación no monta"
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" >"$TMP/ddl" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; cat "$TMP/ddl"; exit 1; }
$P -c "create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as
       \$\$ select jsonb_build_object('imitacion', 'yala_mcp_reader') \$\$;" >/dev/null
for f in web3_01_grupos_lectura.sql web3_02_grupos_escritura.sql; do corre "$SQLD/$f" "$f no se aplica"; done
corre "$D/datos.sql" "los datos de prueba no entran"

lee() { corre "$D/lee.sql" "$1: la web tendría que leer" "lee: verde"; }
no_lee() { corre "$D/no_lee.sql" "$1: se esperaba el fallo reproducido" "no lee: verde"; }

lee "con web3_01"
for f in g37_01_group_is_person g43_01_group_activity_dates prestamos_2_4_loan_columns; do
  corre "$REPO/qa/cloud/$f.sql" "$f no se aplica"
done
no_lee "tras recrear las funciones"

SQL="$SQLD/web9_05_grupos_lectura_web.sql"; RB="$SQLD/web9_05_grupos_lectura_web_rollback.sql"
for i in 1 2; do corre "$SQL" "web9_05 (vuelta $i)" "web9_05 OK"; done
lee "con web9_05"
for i in 1 2; do corre "$RB" "marcha atrás (vuelta $i)" "web9_05_rollback OK"; done
no_lee "tras la marcha atrás"
corre "$SQL" "web9_05 tras la marcha atrás" "web9_05 OK"
lee "con web9_05 otra vez"
# Si una de las cinco pasara a saltarse las políticas, web9_05 no le da el permiso.
$P -c "alter function public.groups_pull_rows_split_groups(text, bigint, int, text) security definer" >/dev/null
if $P -f "$SQL" >"$TMP/salida" 2>&1 || ! grep -q "es SECURITY DEFINER" "$TMP/salida"; then
  echo "FALLO: web9_05 aceptó una función SECURITY DEFINER"; exit 1
fi
echo "web9_05: TODO VERDE"
