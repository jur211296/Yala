#!/bin/bash
# Prueba de comportamiento de web7_04 (alertas y recordatorios, paridad 8/9) contra un Postgres 17 EFÍMERO y local (no
# toca Supabase).
#   bash webapp/test/paridad/sql/alertas.sh
# Reusa la imitación de Supabase de web6_01 (`test/escritura-personal/sql/`), con `favorite_payments` y
# `notification_items` de `supabase-staging.ddl` y su `apply_delta` de imitación abierto a esas tablas. Aplica web6_01,
# web7_01 y web7_04 dos veces, corre `alertas_casos.sql`, aplica la marcha atrás de web7_04 dos veces (web6_01 y los
# favoritos de web7_01 siguen) y vuelve a aplicar web7_04; por último, web7_04 ANTES que web7_01 (el orden no importa).
# Termina con «TODO VERDE» o con el primer «FALLO». Requiere `initdb`/`pg_ctl`/`psql` (Homebrew postgresql@17).
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; W6="$REPO/webapp/test/escritura-personal/sql"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web7_04: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55441}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null 2>&1
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null 2>&1
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres"
$P -d postgres -c "create database a" -c "create database b" >/dev/null 2>&1
base() {
  sed '/^-- (aquí correr.sh inserta/,$d' "$W6/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments|notification_items) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$W6/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments','notification_items']/"
}
base > "$TMP/base.sql"
S="$REPO/webapp/supabase"
W6SQL="$S/web6_01_escritura_personal.sql"; FAV="$S/web7_01_favoritos_escritura.sql"
SQL="$S/web7_04_notificaciones_escritura.sql"; RB="$S/web7_04_rollback.sql"
aplica() { $P -d "$1" -f "$2" 2>&1 | grep -E "ERROR" && { echo "web7_04: falló $(basename "$2") en $1"; exit 1; } || true; }

# A · el orden de siempre: web6_01, web7_01, web7_04.
$P -d a -f "$TMP/base.sql" >/dev/null 2>&1
aplica a "$W6SQL"; aplica a "$FAV"; aplica a "$SQL"; aplica a "$SQL"
if ! $P -d a -f "$D/alertas_casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
aplica a "$RB"; aplica a "$RB"
$P -d a -c "select t_ok(not ('notification_items' = any (public.web_personal_entities())), 'rollback quita las alertas');
            select t_ok('favorite_payments' = any (public.web_personal_entities()), 'rollback deja los favoritos de web7_01');
            select t_ok(to_regprocedure('public.web_list_favorite_payments()') is not null, 'rollback no toca web7_01');
            select t_ok(to_regprocedure('public.web_upsert_tag(uuid,jsonb,text)') is not null, 'rollback no toca web6_01');" 2>&1 | grep -E "ERROR" && exit 1
aplica a "$SQL"

# B · web7_04 antes que web7_01: las dos tablas quedan en la lista.
# Los roles son del clúster: la segunda base no los vuelve a crear.
sed -E 's/create role [a-z_]+ nologin( inherit)?;//g' "$TMP/base.sql" > "$TMP/base_b.sql"
$P -d b -f "$TMP/base_b.sql" >/dev/null 2>&1
aplica b "$W6SQL"; aplica b "$SQL"; aplica b "$FAV"
$P -d b -c "create function public.t_ok(p_cond boolean, p_msg text) returns void language plpgsql as \$\$ begin if not coalesce(p_cond, false) then raise exception 'FALLO: %', p_msg; end if; end \$\$;" >/dev/null 2>&1
# web7_01 reescribe la lista fija (sin alertas): por eso su cabecera pide volver a aplicar web7_04 después.
$P -d b -c "select t_ok(not ('notification_items' = any (public.web_personal_entities())), 'web7_01 después pisa la lista (documentado)');" 2>&1 | grep -E "ERROR" && exit 1
aplica b "$SQL"
$P -d b -c "select t_ok('notification_items' = any (public.web_personal_entities()) and 'favorite_payments' = any (public.web_personal_entities()), 'reaplicar web7_04 deja las dos');" 2>&1 | grep -E "ERROR" && exit 1
echo "web7_04 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/alertas_casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2, otra vez y en otro orden)"
