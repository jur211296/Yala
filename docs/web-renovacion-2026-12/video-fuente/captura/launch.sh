#!/bin/bash
# launch.sh <es|en> <light|dark> <seed> [flags...]  → relanza Yala Dev con datos de ejemplo
U=${YALA_SIM_UDID:-$(xcrun simctl list devices available | grep -m1 "iPhone 17 Pro (" | grep -oE '[0-9A-F-]{36}')}
L=$1; T=$2; SEED=$3; shift 3
[ "$L" = es ] && LOC=es_PE || LOC=en_US
[ "$T" = light ] && TH=1 || TH=2
xcrun simctl terminate $U com.jurgenschmidt.yala.dev >/dev/null 2>&1
xcrun simctl launch $U com.jurgenschmidt.yala.dev -uitest -uitest-reset -uitest-skip-onboarding -uitest-pro -uitest-seed $SEED "$@" -userTheme $TH -AppleLanguages "($L)" -AppleLocale $LOC >/dev/null
# espera a uitest_ready
for i in $(seq 1 40); do
  axe describe-ui --udid $U 2>/dev/null | grep -q uitest_ready && break; sleep 0.5
done
sleep ${WAIT:-3}
