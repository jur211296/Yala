---
name: pgrep-en-una-espera-se-encuentra-a-si-misma
description: Un `until ! pgrep -f "patrón"` lanzado en segundo plano casa con su propia línea de comando y no termina nunca.
metadata:
  type: feedback
  indice: entorno
  titulo: "pgrep en una espera se encuentra a sí misma"
---

Una espera `until ! pgrep -f "build-for-testing.*dd-despues"; do sleep 3; done` en segundo plano no acaba: el `zsh -c`
que la corre lleva el patrón en su argv y `pgrep -f` lo encuentra. El 29-nov dejó cuatro esperas colgadas ~40 min
mientras creía que una compilación seguía en marcha (no había ningún `xcodebuild`).

**Why:** la tarea «espera a X» parecía X tardando; se perdió tiempo de sesión sin aviso.

**How to apply:** espera por una señal que el propio comando no contenga — una línea en el fichero de salida
(`until grep -q "build exit" out`), el PID con `wait`/`kill -0`, o el patrón con corchetes (`'[b]uild-for-testing'`).
Si una espera de compilación pasa de lo esperado, mira `pgrep -fl xcodebuild` antes de seguir esperando.
