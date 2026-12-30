#!/usr/bin/env bash
# Lanza Yala Dev en el iPhone 14 de QA sobre el almacén de pruebas (-uitest), sin nube.
# Uso: lanzar.sh [con|sin] [argumentos extra…]   (con|sin = animaciones nuevas)
# El modo local y el corte de la nube van por argumentos: el teléfono recuerda el modo «nube» de otras sesiones y, sin
# esto, sale «Descargando tus datos…» y el motor queda en condiciones de arrancar. Los argumentos no se guardan.
set -euo pipefail
UDID=00008110-001A35A6267A401E
FIN=(--terminate-existing); [[ -n ${REANUDAR:-} ]] && FIN=()   # REANUDAR=1: vuelve a la app abierta sin relanzarla
MOV=(-uitest-movimiento); [[ ${1:-con} == sin ]] && MOV=(); [[ $# -gt 0 ]] && shift
xcrun devicectl device process launch ${FIN[@]+"${FIN[@]}"} --device "$UDID" com.jurgenschmidt.yala.dev -- \
  -uitest -uitest-skip-onboarding -uitest-pro -tabBarConfiguration fabrica ${MOV[@]+"${MOV[@]}"} \
  -cloudSync.storageMode icloud -cloudSync.migration.relaunchRequested NO -cloudSync.debug.remoteFlagsForceOff YES "$@" 2>&1 | tail -1
