---
name: script-de-fondo-sin-lecturas-de-stdin
description: Un script de gate en segundo plano con `grep $(ruta)` colgó 2 h cuando la ruta salió vacía; Jürgen lo mató. En scripts de fondo, `< /dev/null` y guardas de ruta vacía; en zsh, filtros como array y nada de `${(@f)…}`.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: Script de fondo sin lecturas de stdin
---

Un script de fondo no puede tener ningún comando que lea de la entrada estándar si algo sale vacío.

**Why:** el 2026-12-12 un `gate.sh` lanzado con `run_in_background` hizo `grep -E warning: $(grep -o <ruta-del-log> … | tail -1)`; la ruta salió vacía, el `grep` se quedó leyendo stdin y la sesión estuvo casi 2 h parada sin ningún `xcodebuild` vivo. Jürgen lo mató y pidió repetir «sin tubería colgada».

**How to apply:** en scripts de fondo, cada comando con `< /dev/null`, y `[ -n "$L" ] &&` antes de leer un log cuya ruta se extrae. Los filtros `-only-testing` en zsh van como array (`F+=(…)`); `$(cat fichero)` sin comillas llega como un solo argumento. Para leer líneas a un array, un script `bash` con `while read`, no `${(@f)…}` (el verificador de comandos lo bloquea). Ver [[gate-en-serie-tambien-contra-ti]].
