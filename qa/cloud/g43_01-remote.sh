#!/usr/bin/env bash
# =====================================================================================================
# g43_01 · las fechas del sistema de la actividad de Grupos (`split_expenses.edited_at`, `split_settlements.recorded_at`)
# contra STAGING o PRODUCCIÓN, por la Management API.
#
#   bash qa/cloud/g43_01-remote.sh <staging|production> state     → ¿existen las columnas? y los readers
#   bash qa/cloud/g43_01-remote.sh <staging|production> apply     → aplica g43_01_group_activity_dates.sql
#   bash qa/cloud/g43_01-remote.sh <staging|production> rollback  → aplica g43_01_rollback.sql
#
# Lo aplica Dan, no la sesión que lo escribió (notificaciones 2.4, parte 3). En producción, después de g37_01.
# La migración ya trae su `begin`/`commit` y aborta entera si algo no es lo esperado (§1 y §4).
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
select (select data_type || '/' || is_nullable from information_schema.columns where table_schema = 'public'
         and table_name = 'split_expenses' and column_name = 'edited_at') as edited_at,
       (select data_type || '/' || is_nullable from information_schema.columns where table_schema = 'public'
         and table_name = 'split_settlements' and column_name = 'recorded_at') as recorded_at,
       (select pg_get_function_result('public.groups_pull_rows_split_expenses(text, bigint, int, text)'::regprocedure)
         like '%edited_at timestamp with time zone)') as reader_gastos,
       (select pg_get_function_result('public.groups_pull_rows_split_settlements(text, bigint, int, text)'::regprocedure)
         like '%recorded_at timestamp with time zone)') as reader_liquidaciones,
       (select data_type from information_schema.columns where table_schema = 'public'
         and table_name = 'split_groups' and column_name = 'is_person') as g37_01_is_person
SQL
}

case "$ACTION" in
  state) state ;;
  apply) sql "$HERE/g43_01_group_activity_dates.sql"; echo; state ;;
  rollback) sql "$HERE/g43_01_rollback.sql"; echo; state ;;
  *) echo "acción desconocida: $ACTION"; exit 2 ;;
esac
