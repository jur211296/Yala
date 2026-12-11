#!/usr/bin/env bash
# =====================================================================================================
# cuotas_2_4 · compras en cuotas (`tx_items.installment_*`) y préstamos del banco (`scheduled_payments.loan_*`), manifest v16, contra STAGING o PRODUCCIÓN, por la Management API de Supabase.
#
#   bash qa/cloud/cuotas_2_4-remote.sh <staging|production> state     → ¿existen las siete columnas? tipo y nullable
#   bash qa/cloud/cuotas_2_4-remote.sh <staging|production> apply     → aplica cuotas_2_4_columns.sql
#   bash qa/cloud/cuotas_2_4-remote.sh <staging|production> rollback  → aplica cuotas_2_4_rollback.sql
#
# La migración ya trae su `begin`/`commit` y aborta entera si algo no es lo esperado (§2).
# Credencial: ~/Secrets/yala-supabase-mgmt/pat (PAT de la Management API; entra como `postgres`).
# =====================================================================================================
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  staging)    REF=fostjbbwstyuunmmefuk ;;
  production) REF=kefvaiymtgytemwbltlz ;;
  *) echo "uso: $0 <staging|production> <state|apply|rollback>"; exit 2 ;;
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

state() {
  sql - <<'SQL' | jq -c '.'
select table_name, column_name, data_type, is_nullable from information_schema.columns
 where table_schema = 'public'
   and ((table_name = 'tx_items' and column_name like 'installment\_%')
     or (table_name = 'scheduled_payments' and column_name like 'loan\_%'))
 order by table_name, column_name
SQL
}

case "$ACTION" in
  state) state ;;
  apply) sql "$HERE/cuotas_2_4_columns.sql"; echo; state ;;
  rollback) sql "$HERE/cuotas_2_4_rollback.sql"; echo; state ;;
  *) echo "acción desconocida: $ACTION"; exit 2 ;;
esac
