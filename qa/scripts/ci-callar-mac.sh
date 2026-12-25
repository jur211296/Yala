#!/usr/bin/env bash
# Apaga en el runner de GitHub los servicios de macOS que gastan máquina mientras corren los unit (2026-12-24, YAL-738).
#
#   bash qa/scripts/ci-callar-mac.sh
#
# POR QUÉ. Spotlight indexa lo que se compila, y `spindump` y ReportCrash cargan los símbolos de la app cada vez que algo
# tarda (350 MB en un Mac de 7,5 GB). Medido con la suite entera y el simulador aligerado: 32 min frente a 39 y 45, y el
# Mac de los 32 fue el que más tardó en compilar (29 min frente a 24 y 27). En el PR, 37 frente a 41. Una corrida de cada.
#
# SOLO EN EL CI: apaga servicios del sistema. Fuera de GitHub Actions no hace nada. Un fallo no rompe el job: solo tarda más.
# LO QUE SE PIERDE: un cierre inesperado ya no deja su informe `.ips` en el runner; el nombre de la prueba y el error salen
# igual en el registro. Si hace falta el informe, quita el paso en la rama que lo investigue.
set -uo pipefail
[ "${GITHUB_ACTIONS:-}" = true ] && [ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] || { echo "ci-callar-mac: fuera del runner de GitHub no toco nada"; exit 0; }

apaga() { # dominio, sudo o nada, servicios…
  local dominio="$1" como="$2" s; shift 2
  for s in "$@"; do
    $como launchctl disable "$dominio/$s" 2>/dev/null
    # `bootout` falla si no estaba cargado: es lo normal en varios.
    $como launchctl bootout "$dominio/$s" 2>/dev/null
  done
}
sudo mdutil -a -i off > /dev/null 2>&1 || echo "ci-callar-mac: Spotlight sigue encendido"
apaga system sudo com.apple.metadata.mds com.apple.spindump com.apple.ReportCrash com.apple.ReportCrash.Root com.apple.tailspind
apaga "gui/$(id -u)" "" com.apple.ReportCrash com.apple.spindump_agent com.apple.photoanalysisd com.apple.mediaanalysisd com.apple.helpd
echo "ci-callar-mac: Spotlight, spindump y ReportCrash apagados"
exit 0
