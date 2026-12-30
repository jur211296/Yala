#!/bin/bash
# Prueba de comportamiento de web9_13 contra un Postgres EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-mi-mes/sql/correr.sh
# Reutiliza la imitación de Supabase de `test/escritura-personal/sql`, con `user_preferences` y un `apply_pref` de imitación
# (gana el HLC mayor). Aplica las migraciones de las que depende, comprueba lo que la base de hoy rechaza, aplica web9_13 dos
# veces, corre `casos.sql`, la marcha atrás dos veces (que deja las funciones como en web9_06, letra por letra) y vuelve a aplicar.
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_13: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55513}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|user_preferences) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
  cat <<'SQL'
create function public.apply_pref(p_key text, p_value text, p_hlc text) returns jsonb language plpgsql as $$
begin
  insert into public.user_preferences as u (user_id, key, value, hlc) values (auth.uid(), p_key, p_value, p_hlc)
    on conflict (user_id, key) do update set value = excluded.value, hlc = excluded.hlc where u.hlc collate "C" < excluded.hlc collate "C";
  return jsonb_build_object('applied', found);
end $$;
revoke execute on function public.apply_pref(text, text, text) from public;
SQL
} > "$TMP/base.sql"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "$2"; grep ERROR "$TMP/ap.txt" | head -3; exit 1; fi; }
funciones() { $P -At -c "select pg_get_functiondef(oid) from pg_proc where proname in ('web_pref_keys', 'web_pref_value_ok', 'web_apply_pref') order by proname"; }
SQL="$REPO/webapp/supabase/web9_13_mi_mes.sql"; RB="$REPO/webapp/supabase/web9_13_mi_mes_rollback.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
# De web1_01, solo la lectura de la Bandeja: el resto pide `pg_cron`.
sed -n '/^-- 1 · /,/^-- 2 · /p' "$REPO/webapp/supabase/web1_01_bandeja_y_sesiones.sql" > "$TMP/web1_01.sql"
aplicar "$TMP/web1_01.sql" "la lectura de web1_01 no se aplica"
aplicar "$REPO/webapp/supabase/web5_01_bandeja_columnas.sql" "web5_01 no se aplica"
aplicar "$REPO/webapp/supabase/web6_01_escritura_personal.sql" "web6_01 no se aplica"
aplicar "$REPO/webapp/supabase/web7_03_preferencias_escritura.sql" "web7_03 no se aplica"
aplicar "$REPO/webapp/supabase/web9_02_paridad_panel.sql" "web9_02 no se aplica"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1 || ! grep -q "falta web9_06" "$TMP/ap.txt"; then echo "FALLO: web9_13 se aplica sin web9_06"; exit 1; fi
aplicar "$REPO/webapp/supabase/web9_06_paridad_compartido.sql" "web9_06 no se aplica"
funciones > "$TMP/antes.txt"
aplicar "$D/base_vieja.sql" "la base sin web9_13 no se comporta como la de hoy"
aplicar "$SQL" "web9_13 no se aplica"
aplicar "$SQL" "web9_13 no es idempotente"
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
funciones | diff "$TMP/antes.txt" - > /dev/null || { echo "FALLO: la marcha atrás no deja lo de web9_06"; exit 1; }
aplicar "$SQL" "web9_13 no se vuelve a aplicar"
echo "web9_13 · TODO VERDE ($(cat "$D/base_vieja.sql" "$D/casos.sql" | grep -cE '^select t_(ok|expect)') comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
