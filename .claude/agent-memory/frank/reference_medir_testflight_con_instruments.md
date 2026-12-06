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

- **Trazas largas, no** (medido el 2026-12-05 de noche, verificación de tirones): con «todos los procesos», una de 70 s
  con Animation Hitches + Thermal State + Activity Monitor guardó solo los primeros ~28 s, y una de 120 s se colgó al
  guardar (xctrace al 0 % de CPU minutos enteros). Tramos de < 30 s con Animation Hitches solo salen enteros (~470 MB
  por 20 s; guardar tarda ~1 min). El calor y la CPU, aparte: Activity Monitor + Thermal State aguanta 5 min.
- **Instruments trabado en el iPhone** tras cortar un xctrace colgado: las trazas siguientes salen vacías («Data
  Providers emitted errors: Logging») o se cuelgan. Lo destraba matar el `DTServiceHub` del TELÉFONO, sin reiniciarlo:
  `devicectl device info processes | grep DTServiceHub` y `devicectl device process signal --pid <pid> --signal
  SIGKILL`. Reiniciar el iPhone 14 no es opción de noche: tras el reinicio solo Jürgen lo desbloquea.
- xctrace no escribe sobre una `.trace` que ya existe («Specify append-run option»): sale con 2,6 MB y sin datos.
- Un toque que llega mientras la lista aún se desliza solo la frena (iOS): en un guion por coordenadas, espera ~1,5 s
  tras el último desplazamiento antes de tocar «Cerrar» o un chip. Si no, la ruta sigue en otra pantalla sin avisar.
- En una HOJA (Bandeja, Ajustes), desplazar hacia arriba al llegar al tope la arrastra y la cierra; el «Cerrar» por
  coordenadas cae entonces en el botón del Panel que la abre (Bandeja (38,85), avatar (354,69)) y la reabre. Dos pasadas
  perdidas el 5-dic. En hojas: solo hacia abajo y cerrar con su botón; y revisa el vídeo antes de fiarte de un tramo.
- Guiones listos para repetir una pasada antes/después por tramos: `docs/rendimiento-2-3-1/verificacion/scripts/`.
- **Pilas de un congelamiento en TestFlight** (medido el 6-dic-2026 con 2.3.1 (2)): `xctrace symbolicate --dsym` dice
  «No dSYMs relevant» aunque el UUID del binario de la traza coincide con el del dSYM del archivo. Funciona exportar
  `time-profile` (las muestras van en `tagged-backtrace`, no `backtrace`), quedarse con el hilo principal de Yala dentro
  de cada congelamiento y `atos -l <load-addr>`: `scripts/pilas.py <trace> <marcas> <evento> <DWARF>`.
- Un antes/después de un solo pase engaña: Distribución dio 252 ms en la pasada buena del «antes» y 822/932 en las
  otras dos. Haz dos pasadas del «después» y compara con el rango del «antes», no con un número.

Ver [[medir-calor-con-cable-y-por-incrementos]], [[conducir-el-iphone-real-con-device-mcp]].
