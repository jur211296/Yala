---
name: no-edites-un-script-que-esta-corriendo
description: bash lee el script a trozos mientras corre; editarlo con un build de 18 min en marcha lo rompió al final («unexpected EOF») aunque el build salió bien.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "No edites un script que está corriendo"
---

No edites un `.sh` mientras una corrida suya sigue viva; edita una copia o espera a que acabe.

**Why:** el 2026-12-11 (pruebas-rapidas.sh, Mini) afiné el script con su `compilar` en frío en marcha. bash
lee el fichero por offsets a medida que avanza: al volver del `xcodebuild` de 18 min leyó el tramo
desplazado y murió con `unexpected EOF while looking for matching "` (exit 2). El build había salido bien
y la huella ya estaba escrita, pero el exit 2 parecía un fallo y casi repito 18 min de compilación.

**How to apply:** con un script largo en segundo plano, cambios a una copia del scratchpad o después.
Si ya pasó, mira el log del comando de dentro antes de creer el exit del script.
