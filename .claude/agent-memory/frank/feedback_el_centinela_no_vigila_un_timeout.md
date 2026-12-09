---
name: el-centinela-no-vigila-un-timeout
description: sim-libre.sh --vigilar necesita el PID del xcodebuild; envuelto en `timeout` vigila el timeout y sale 2 sin medir nada
metadata:
  type: feedback
  indice: entorno
  titulo: "El centinela no vigila un `timeout`"
---

Para vigilar la corrida de interfaz del gate, lanza `bash qa/scripts/sim-lock.sh -- xcodebuild … &` sin `timeout`
delante y pasa `$!` al centinela. Con `timeout 2400 bash sim-lock.sh -- …`, `$!` es el PID de `timeout` (no hace `exec`):
el centinela esperó 17 min «a que tu corrida tome el turno» y salió 2 («no vigiló NADA»), con la corrida verde.

**Why:** medido el 2026-11-29 en el gate del calendario opción A; el veredicto se salvó solo porque era la única sesión de
Yala en la Max.

**How to apply:** el tope de tiempo va en el `timeout` de la herramienta Bash, no en el comando. Relacionado:
[[gate-en-serie-tambien-contra-ti]].
