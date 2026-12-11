---
name: only-testing-en-zsh-no-se-parte
description: El Bash de las sesiones es zsh — una lista de -only-testing en una variable no se parte y xcodebuild corre 0 tests con TEST SUCCEEDED
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: -only-testing en zsh no se parte
---

En el Bash de las sesiones (zsh), `xcodebuild … test $ARGS` con varias líneas `-only-testing:` en `$ARGS` pasa UNA sola
cadena: no casa ningún filtro y sale `Executed 0 tests` con `** TEST SUCCEEDED **` (11-dic-2026, dos corridas del gate
del arreglo ×100 dieron «verde» así). La forma `${=ARGS}` / `${(f)…}` la bloquea el chequeo de seguridad de Claude Code.

**Why:** un verde con cero tests es el peor falso positivo del gate; solo lo delata la línea `Test run with N tests in M
suites`, que no sale.

**How to apply:** pasar la lista por fichero y `xargs`
(`suites-de-fichero.py … > args.txt; xargs bash qa/scripts/sim-lock.sh -- xcodebuild … < args.txt`), y comprobar
siempre `Test run with N tests in M suites` antes de dar verde. Relacionado: [[gate-en-serie-tambien-contra-ti]].
