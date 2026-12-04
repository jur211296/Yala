#!/bin/bash
# Conductor de los cuatro escenarios del encargo, en el iPhone 14 (390x844), por coordenadas y sin consultar el árbol
# de accesibilidad dentro de las ventanas medidas. Mismo gesto que la pasada D del 26-nov: flick de 520 pt en 90 ms.
# Uso: escenarios.sh <log.csv>   (Yala Dev ya abierta en el Panel, arriba del todo)
U=00008110-001A35A6267A401E
CLI="/Applications/Device MCP.app/Contents/MacOS/device-mcp-cli"
LOG="$1"
ts(){ TZ=America/Lima date '+%H:%M:%S'; }
ms(){ python3 -c 'import time;print(int(time.time()*1000))'; }
tap(){ "$CLI" tap -x "$1" -y "$2" --device $U --no-launch </dev/null >/dev/null 2>&1; }
tapt(){ "$CLI" tap --text "$1" --device $U --no-launch </dev/null >/dev/null 2>&1; }
flick(){ "$CLI" swipe --from "195,$1" --to "195,$2" --duration-ms 90 --device $U --no-launch </dev/null >/dev/null 2>&1; }
drag(){ "$CLI" swipe --from "195,$1" --to "195,$2" --duration-ms 300 --no-momentum --device $U --no-launch </dev/null >/dev/null 2>&1; }
marca(){ echo "$1,$2,$3,$(ts),$(ms)" >> "$LOG"; }
abajo(){ for k in $(seq 1 $1); do flick 700 180; done; }
arriba(){ for k in $(seq 1 $1); do flick 180 700; done; }
TAB_PANEL="63 790"; TAB_REG="198 790"   # mismas x con y sin pestaña temporal
C_RESUMEN="102 396"; C_PRESU="102 714"; C_PAGOS="287 714"   # tarjetas de Más
echo "escenario,pantalla,evento,hora_lima,epoch_ms" > "$LOG"

# E1 · bajar rápido de arriba abajo en cada página principal (6 flicks abajo + 6 arriba)
e1(){ marca E1 "$1" inicio; abajo 6; arriba 6; marca E1 "$1" fin; sleep 1; }
tap $TAB_PANEL; sleep 2; e1 Panel
tap $TAB_REG; sleep 3; e1 Registros
tapt Más; sleep 1.5; tap $C_RESUMEN; sleep 4; e1 Est-Resumen
tapt Tendencias; sleep 3; e1 Est-Tendencias
tapt Distribución; sleep 3; e1 Est-Distribucion
tapt Resumen; sleep 2
tapt Más; sleep 1.5; tap $C_PRESU; sleep 3; e1 Presupuestos
tapt Más; sleep 1.5; tap $C_PAGOS; sleep 3; e1 Pagos

# E2 · cambiar de pestaña o de chip y bajar rápido de inmediato (la ventana empieza al soltar el toque)
for r in 1 2 3; do
  tap $TAB_PANEL; marca E2 Panel inicio; abajo 3; arriba 3; marca E2 Panel fin; sleep 0.5
  tap $TAB_REG; marca E2 Registros inicio; abajo 3; arriba 3; marca E2 Registros fin; sleep 0.5
done
tapt Más; sleep 1.5; tap $C_RESUMEN; sleep 4
for r in 1 2; do
  for chip in Tendencias Distribución Resumen; do
    tapt "$chip"; marca E2 "Chip-$chip" inicio; abajo 3; arriba 3; marca E2 "Chip-$chip" fin; sleep 0.5
  done
done

# E3 · entrar a una pantalla desde Más, salir y volver a entrar bajando (tres veces)
for r in 1 2 3; do
  tapt Más; sleep 1; tap $C_PAGOS; marca E3 Pagos inicio; abajo 4; arriba 4; marca E3 Pagos fin; sleep 0.5
  tapt Más; sleep 1; tap $C_RESUMEN; marca E3 Resumen inicio; abajo 4; arriba 4; marca E3 Resumen fin; sleep 0.5
done

# E4 · subir y bajar repetido pasando por el punto donde aparece o se va el flotante (arrastre de 250 pt sin inercia)
# El arrastre lento del Panel no puede empezar sobre la gráfica de saldo: la gráfica se queda el gesto (medido el
# 2-dic). Empieza en el hueco bajo «Tu salud financiera» (y=445) y sube 310 pt: cruza los umbrales 150/180.
e4(){ marca E4 "$1" inicio; for k in 1 2 3 4 5 6 7 8; do drag $2 $3; drag $3 $2; done; marca E4 "$1" fin; sleep 1; }
tap $TAB_PANEL; sleep 1.5; arriba 6; sleep 1.5; e4 Panel 445 135
tap $TAB_REG; sleep 1.5; arriba 4; sleep 1.5; e4 Registros 650 340
tap $TAB_PANEL; sleep 1
marca fin - fin
