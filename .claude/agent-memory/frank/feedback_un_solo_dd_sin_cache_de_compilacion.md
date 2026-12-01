---
name: un-solo-dd-sin-cache-de-compilacion
description: DerivedData propio en el scratchpad: uno solo, con COMPILATION_CACHE_ENABLE_CACHING=NO, y borrado entero antes de cerrar; tres llenaron la Mini (1-dic)
metadata:
  type: feedback
---

Al compilar con `-derivedDataPath` en el scratchpad: **un solo DerivedData**, siempre con
`COMPILATION_CACHE_ENABLE_CACHING=NO`, borrar `CompilationCache.noindex` entre builds y el `dd` entero antes de cerrar.

**Why:** el 1-dic-2026 tres DerivedData míos (base del «antes», scheme Yala y Yala Dev) sumaron ~37 GB de caché de
compilación y dejaron la Mini a 0 bytes a las 10:19: ningún comando arrancaba (ni para borrar) y la suite unitaria
murió con exit 74. Jürgen tuvo que borrar a mano; la flota lo pidió como norma operativa.

**How to apply:** antes de un `xcodebuild` con DerivedData propio, `df -h /`; reutiliza el mismo `dd` para los dos
schemes; para el «antes» con `git archive`, compila en el mismo `dd` o bórralo al acabar. Va junto a
[[el-antes-del-iphone-con-git-archive]] y [[borrar-en-disco-lo-hace-el-bot]].
