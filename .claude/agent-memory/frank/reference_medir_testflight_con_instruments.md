---
name: medir-testflight-con-instruments
description: Cómo medir la build de TestFlight (sin get-task-allow) con Instruments en todos los procesos, y la semilla de volumen que cabe en el iPhone real
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Medir TestFlight con Instruments"
---

Medido el 2026-12-05 en la Max con el iPhone 14 (iOS 27.2.1), sesión de tirones de 2.3.1:

- `xctrace record --attach <pid>` NO engancha a la build de TestFlight («Cannot find process»), pero
  `--all-processes` SÍ: Animation Hitches da `hitches`, `displayed-surfaces-per-second` (cps), `potential-hangs` y
  `time-profile`; Activity Monitor da CPU por proceso, despertares y estado térmico. Filtra por pid.
- Simbolizar: el dSYM está en el archive de la subida (en la Mini, `~/Claude/entregas/<fecha>-subida-testflight-*/
  *.xcarchive/dSYMs/Yala.app.dSYM`). `xctrace symbolicate` a veces dice «No dSYMs relevant»: entonces `atos -l
  <load-addr del binario Yala en la traza>`. Guarda el dSYM de CADA build propia aparte: recompilar lo pisa.
- Una traza de 20 s de Animation Hitches pesa ~300-570 MB; `xctrace export` de la tabla `time-profile` tarda segundos.
- Yala Dev: `-uitest-seed rendimiento` revienta el vigilante de arranque (20 s); usa `-uitest -uitest-seed-volumen`
  (siembra tras activarse). El almacén `-UITest` vive en el App Group y sobrevive a desinstalar (allí estaba el de 16 k
  de las sesiones de eficiencia); `-uitest-reset` con miles de filas también pasa de 20 s. Para vaciarlo:
  `devicectl device copy to --domain-type appGroupDataContainer --domain-identifier group.com.jurgenschmidt.yala.dev`
  de un fichero vacío sobre `Library/Application Support/YalaModel-UITest.store` (y `-wal`, `-shm`).
- Release-Dev necesita `DEBUG` (semilla y `CloudSyncDebugView`): ponlo SOLO en el target (línea del pbxproj), no por
  línea de comandos: global rompe `xctest-dynamic-overlay` y `swift-crypto`. Revierte el pbxproj antes de commitear.
- Antes/después comparable (medido el 2026-12-05, encargo de Registros): la PRIMERA traza tras instalar una build se
  corta a ~1 s («Device disconnected»); repítela. Conduce con un guion de `device-mcp-cli tap -x -y` con marcas de hora,
  no con `tap_text`: el OCR mete ~0,5 s de trabajo de accesibilidad en el hilo de la app y ensucia la medida. Para
  congelamientos basta Time Profiler con `--all-processes` (`potential-hangs` + tramo más largo del hilo principal).

Ver [[medir-calor-con-cable-y-por-incrementos]], [[conducir-el-iphone-real-con-device-mcp]].
