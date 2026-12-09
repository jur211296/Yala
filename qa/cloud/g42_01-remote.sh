#!/usr/bin/env bash
# =====================================================================================================
# g42_01 · CAS en el relevo de `claim_account` y en el cutover de `migration_progress`, contra STAGING o PRODUCCIÓN,
# por la Management API de Supabase.
#
#   bash qa/cloud/g42_01-remote.sh <staging|production> state     → md5 de las dos funciones (partida, llegada u otro)
#   bash qa/cloud/g42_01-remote.sh <staging|production> probe     → el fichero entero en una transacción que se DESHACE
#                                                                    (un RAISE final la revierte: prueba sin dejar huella)
#   bash qa/cloud/g42_01-remote.sh <staging|production> apply     → aplica g42_01_claim_and_cutover_cas.sql
#   bash qa/cloud/g42_01-remote.sh <staging|production> rollback  → aplica g42_01_rollback.sql
#
# Orden: staging (state → probe → apply → state) y, con el visto bueno de Jürgen, producción igual. Solo SQL: ni el
# Worker ni la app cambian. Los ficheros no traen `begin`/`commit`: este script los envuelve en UNA transacción (las
# guardas del §0 se pasan el estado con `set_config(…, true)`, que vive lo que la transacción).
# Credencial: ~/Secrets/yala-supabase-mgmt/pat (PAT de la Management API; entra como `postgres`). Corre en la Mini.
# =====================================================================================================
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  staging)    REF=fostjbbwstyuunmmefuk ;;
  production) REF=kefvaiymtgytemwbltlz ;;
  *) echo "uso: $0 <staging|production> <state|probe|apply|rollback>"; exit 2 ;;
esac
ACTION="${2:-}"
PAT_FILE="${HOME}/Secrets/yala-supabase-mgmt/pat"
[ -f "$PAT_FILE" ] || { echo "falta $PAT_FILE"; exit 2; }
command -v jq >/dev/null || { echo "hace falta jq"; exit 2; }

sql() {  # $1 = fichero SQL o «-» (stdin) → respuesta JSON cruda de la API
  local body
  if [ "$1" = "-" ]; then body=$(jq -Rs '{query: .}'); else body=$(jq -Rs '{query: .}' <"$1"); fi
  curl -sS -X POST "https://api.supabase.com/v1/projects/$REF/database/query" \
    -H "Authorization: Bearer $(cat "$PAT_FILE")" -H "Content-Type: application/json" -d "$body"
}

# Partida: claim_account 122f05d7… (g31_01) · migration_progress 776dac35… (g17_01).
# Llegada: claim_account 6a0c66fc… · migration_progress a0b3fa4e….
state() {
  sql - <<'SQL' | jq -c '.'
select p.oid::regprocedure::text as fn, md5(p.prosrc) as md5,
       case md5(p.prosrc)
         when '122f05d743968e7b29c4eda06b7ec21c' then 'partida'
         when '776dac35d585393fabeabedf8eafee82' then 'partida'
         when '6a0c66fce990269e911b0ad968ecd322' then 'g42_01'
         when 'a0b3fa4efb8d6738d9fc9b4ef4a2a566' then 'g42_01'
         else 'OTRO: no aplicar' end as estado
  from pg_proc p
 where p.pronamespace = 'public'::regnamespace and p.proname in ('claim_account', 'migration_progress')
 order by 1
SQL
}

case "$ACTION" in
  state) state ;;
  probe) { echo "begin;"; echo "set local lock_timeout = '5s';"; cat "$HERE/g42_01_claim_and_cutover_cas.sql";
           echo "do \$x\$ begin raise exception 'g42_01_probe_ok (todo deshecho)'; end \$x\$;"; } | sql -; echo; state ;;
  apply) { echo "begin;"; echo "set local lock_timeout = '5s';"; cat "$HERE/g42_01_claim_and_cutover_cas.sql"; echo "commit;"; } | sql -; echo; state ;;
  rollback) { echo "begin;"; echo "set local lock_timeout = '5s';"; cat "$HERE/g42_01_rollback.sql"; echo "commit;"; } | sql -; echo; state ;;
  *) echo "acción desconocida: $ACTION"; exit 2 ;;
esac
