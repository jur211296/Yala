#!/bin/bash
# Prueba de comportamiento de web7_02 (gestionar Grupos desde la web, YAL-586) contra un Postgres 17 EFÍMERO y local
# (no toca Supabase).
#   bash webapp/test/paridad/sql/grupos_gestion.sh
# Monta una imitación mínima de Supabase (roles, `auth.uid()`/`auth.jwt()` leídos de `request.jwt.*`, pgcrypto), carga el
# molde offline de Grupos (`supabase-groups-staging.ddl`) y web3_01 + web3_02 (con un hook de token de imitación, porque
# web3_02 exige uno), aplica web7_02 dos veces, corre `grupos_gestion_casos.sql` como `yala_web`, aplica la marcha atrás
# dos veces (web3_02 sigue entera) y vuelve a aplicar web7_02.
# Termina con «TODO VERDE» o con el primer «FALLO». Requiere `initdb`/`pg_ctl`/`psql` (Homebrew postgresql@17).
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; SQLD="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web7_02: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55439}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
# Corre un fichero y para si psql falla o si su salida trae un ERROR o un FALLO. Va por fichero y no por tubería: con
# `pipefail`, `psql … | grep ERROR && exit 1` no sale nunca, porque la tubería devuelve el 3 de psql y el `&&` no corre.
corre() {
  local out="$TMP/salida"
  if ! $P -f "$1" >"$out" 2>&1 || grep -qE "ERROR|FALLO" "$out"; then
    echo "FALLO: $2"; cat "$out"; exit 1
  fi
  cat "$out" >"$TMP/ultima"
}

cat > "$TMP/imitacion.sql" <<'EOF'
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
EOF
$P -f "$TMP/imitacion.sql" >/dev/null
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" >"$TMP/ddl" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; cat "$TMP/ddl"; exit 1; }
$P -c "create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as
       \$\$ select jsonb_build_object('imitacion', 'yala_mcp_reader') \$\$;" >/dev/null
for f in web3_01_grupos_lectura.sql web3_02_grupos_escritura.sql; do
  corre "$SQLD/$f" "$f no se aplica"
done

SQL="$SQLD/web7_02_grupos_gestion.sql"; RB="$SQLD/web7_02_rollback.sql"
for i in 1 2; do
  corre "$SQL" "web7_02 (vuelta $i)"; grep -q "web7_02 OK" "$TMP/ultima" || { echo "FALLO: web7_02 (vuelta $i) sin su OK"; exit 1; }
done
corre "$D/grupos_gestion_casos.sql" "casos"; grep -q "casos web7_02: verdes" "$TMP/ultima" || { echo "FALLO: los casos no llegaron al final"; exit 1; }
# web8_03: editar conserva la cuota de cada persona. Encima de web7_02, y su marcha atrás la deja como estaba.
S3="$SQLD/web8_03_editar_gasto_conserva_cuotas.sql"; R3="$SQLD/web8_03_rollback.sql"
for i in 1 2; do
  corre "$S3" "web8_03 (vuelta $i)"; grep -q "web8_03 OK" "$TMP/ultima" || { echo "FALLO: web8_03 (vuelta $i) sin su OK"; exit 1; }
done
corre "$D/grupos_edicion_cuotas_casos.sql" "casos web8_03"; grep -q "casos web8_03: verdes" "$TMP/ultima" || { echo "FALLO: los casos de web8_03 no llegaron al final"; exit 1; }
# web9_04: editar un gasto con quien ya salió. Encima de web8_03, y su marcha atrás la deja como estaba.
S4="$SQLD/web9_04_editar_gasto_con_quien_salio.sql"; R4="$SQLD/web9_04_editar_gasto_con_quien_salio_rollback.sql"
for i in 1 2; do
  corre "$S4" "web9_04 (vuelta $i)"; grep -q "web9_04 OK" "$TMP/ultima" || { echo "FALLO: web9_04 (vuelta $i) sin su OK"; exit 1; }
done
corre "$REPO/webapp/test/paridad-grupos/sql/quien_salio_casos.sql" "casos web9_04"; grep -q "casos web9_04: verdes" "$TMP/ultima" || { echo "FALLO: los casos de web9_04 no llegaron al final"; exit 1; }
for i in 1 2; do
  corre "$R4" "marcha atrás de web9_04 (vuelta $i)"; grep -q "web9_04_rollback OK" "$TMP/ultima" || { echo "FALLO: la marcha atrás de web9_04 (vuelta $i) sin su OK"; exit 1; }
done
corre "$REPO/webapp/test/paridad-grupos/sql/quien_salio_tras_rollback.sql" "tras la marcha atrás de web9_04"
for i in 1 2; do
  corre "$R3" "marcha atrás de web8_03 (vuelta $i)"; grep -q "web8_03_rollback OK" "$TMP/ultima" || { echo "FALLO: la marcha atrás de web8_03 (vuelta $i) sin su OK"; exit 1; }
done
for i in 1 2; do
  corre "$RB" "marcha atrás (vuelta $i)"; grep -q "web7_02_rollback OK" "$TMP/ultima" || { echo "FALLO: la marcha atrás (vuelta $i) sin su OK"; exit 1; }
done
# web3_02 sigue entera tras la marcha atrás.
$P -tA -c "select count(*) from pg_proc where proname in ('web_add_group_expense','web_add_group_settlement','web_group_write_guard')" \
  | grep -qx 3 || { echo "FALLO: la marcha atrás de web7_02 tocó web3_02"; exit 1; }
corre "$SQL" "web7_02 tras la marcha atrás"; grep -q "web7_02 OK" "$TMP/ultima" || { echo "FALLO: web7_02 no se reaplica"; exit 1; }
echo "web7_02: TODO VERDE"
