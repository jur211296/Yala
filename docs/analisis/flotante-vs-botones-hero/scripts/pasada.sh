#!/bin/bash
# Una pasada: instala la variante, la abre con Instruments (Time Profiler + Hitches + Thermal State) y corre los
# cuatro escenarios. Uso: pasada.sh <variante A|B> <n> <scratch>
V=$1; N=$2; S=$3; U=00008110-001A35A6267A401E
D=$(cd "$(dirname "$0")" && pwd); OUT=$S/trazas; mkdir -p $OUT; NOM=$V$N
ts(){ TZ=America/Lima date '+%H:%M:%S'; }
echo "[$(ts)] $NOM: instalando app-$V"
xcrun devicectl device process terminate --device $U --pid $(xcrun devicectl device info processes --device $U 2>/dev/null | awk '/Yala Dev.app\/Yala/ {print $1; exit}') >/dev/null 2>&1
xcrun devicectl device install app --device $U $S/app-$V.app > $OUT/$NOM.install.log 2>&1 || { echo "INSTALL FALLÓ"; tail -5 $OUT/$NOM.install.log; exit 1; }
xcrun xctrace record --device $U --output $OUT/$NOM.trace --time-limit 20m --template "Time Profiler" \
  --instrument "Hitches" --instrument "Thermal State" \
  --launch -- com.jurgenschmidt.yala.dev -uitest -uitest-skip-onboarding -defaultPeriod last30Days > $OUT/$NOM.xctrace.log 2>&1 &
XP=$!
ok=0; for i in $(seq 1 120); do grep -q "Ctrl-C to stop" $OUT/$NOM.xctrace.log && { ok=1; break; }; kill -0 $XP 2>/dev/null || break; sleep 1; done
[ $ok = 1 ] || { echo "[$(ts)] ABORTADA"; cat $OUT/$NOM.xctrace.log; kill $XP 2>/dev/null; exit 1; }
echo "[$(ts)] grabando; 40 s de arranque (el cálculo del Panel con 16 k)"; sleep 40
bash $D/escenarios.sh $OUT/$NOM.csv
echo "[$(ts)] escenarios hechos"; sleep 3
kill -INT $XP; wait $XP; echo "[$(ts)] traza cerrada"; tail -2 $OUT/$NOM.xctrace.log
