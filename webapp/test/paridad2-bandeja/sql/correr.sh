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
# Dos pestañas a la vez, con los candados tomados por una tercera hasta que las dos esperan: una entra y la otra ve lo que
# quedó. Con los candados en otro orden, Postgres aborta una con «deadlock detected».
U=11111111-1111-1111-1111-111111111111; H="'2026-12-17T09:00:00.000Z-0000-0000000000000001'"; BCP=aaaaaaaa-0000-0000-0000-000000000001; AHO=aaaaaaaa-0000-0000-0000-000000000002
cat > "$TMP/web.sql" <<'SQL'
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_web;
SQL
$P >/dev/null <<SQL
update public.profiles set reverse_frozen_at = null;
insert into public.split_expenses (group_id, sync_id, currency_code, split_type, deleted, hlc) values ('cusco', t_g('d1')::uuid, 'PEN', 'equal', false, $H);
insert into public.inbox_drafts (user_id, sync_id, note, amount, date, source_type_raw, needs_user_input, status_raw, split_expense_id, split_group_zone_id, account_ref, updated_at_domain, hlc) values
 ('$U', t_d('d1'), 'Taxi', -90, '2026-12-28T17:00:00Z', 'groupExpense', '{account}', 'pending', t_g('d1'), 'cusco', null, now(), $H),
 ('$U', t_d('d2'), 'Taxi', -90, '2026-12-28T17:00:00Z', 'groupExpense', '{account}', 'pending', t_g('d1'), 'cusco', null, now(), $H),
 ('$U', t_d('d3'), 'Cargo', -500, '2026-12-28T17:00:00Z', 'emailAlert', '{}', 'pending', null, null, '$BCP', now(), $H),
 ('$U', t_d('d4'), 'Abono', 500, '2026-12-28T17:00:00Z', 'emailAlert', '{}', 'pending', null, null, '$AHO', now(), $H);
SQL
dos() { # <candados> <una> <otra>
  $P -c "begin; $1; select pg_sleep(1.5); commit;" >/dev/null 2>&1 & local tres=$!; sleep 0.4
  $P -f "$TMP/web.sql" -c "$2" > "$TMP/a.txt" 2>&1 & local una=$!; sleep 0.2
  $P -f "$TMP/web.sql" -c "$3" > "$TMP/b.txt" 2>&1 & local otra=$!
  wait $tres; wait $una || true; wait $otra || true
  if grep -q deadlock "$TMP/a.txt" "$TMP/b.txt"; then echo "FALLO: interbloqueo"; exit 1; fi
  [ "$(cat "$TMP/a.txt" "$TMP/b.txt" | grep -c ERROR)" = 1 ] || { echo "FALLO: tenía que entrar una y solo una"; cat "$TMP/a.txt" "$TMP/b.txt"; exit 1; }
}
cuenta() { echo "select web_draft_group_account(t_d('$1'), gen_random_uuid(), t_tx('-90', '$BCP'), null, t_h())"; }
dos "select pg_advisory_xact_lock(hashtextextended('$U' || lower(t_g('d1')), 0))" "$(cuenta d1)" "$(cuenta d2)"
[ "$($P -At -c "select count(*) from public.tx_items where split_expense_id = t_g('d1') and not deleted")" = 1 ] || { echo "FALLO: el gasto quedó dos veces en la cuenta"; exit 1; }
pasa() { echo "select web_draft_to_transfer(t_d('$1'), '$2', gen_random_uuid(), gen_random_uuid(), t_tx('-500', '$BCP'), gen_random_uuid(), t_tx('500', '$AHO'), jsonb_build_object('account_ref', '$3'), jsonb_build_object('id', t_d('$4'), 'cols', jsonb_build_object('account_ref', '$5')), null, t_h())"; }
ANTES="$($P -At -c "select count(*) from public.tx_items where transfer_pair_id is not null")"
fila() { echo "select pg_advisory_xact_lock(hashtextextended('web6|inbox_drafts|$U|' || t_d('$1')::text, 0))"; }
dos "$(fila d3); $(fila d4)" "$(pasa d3 out $BCP d4 $AHO)" "$(pasa d4 in $AHO d3 $BCP)"
[ "$($P -At -c "select count(*) from public.tx_items where transfer_pair_id is not null")" = $((ANTES + 2)) ] || { echo "FALLO: la transferencia no quedó una sola vez"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_11 no se vuelve a aplicar"
echo "web9_11 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones y dos pestañas a la vez; aplicar ×2, marcha atrás ×2 y otra vez)"
