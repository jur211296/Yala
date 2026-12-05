---
name: medir-release-en-el-iphone-con-semilla
description: Cómo medir con Instruments en el iPhone 14 una build optimizada con semilla sin tocar los datos reales de Yala Dev, y qué falla por el camino (xctrace, simbolización, devicectl y sus argumentos, la barra, capturas)
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Medir Release en el iPhone con semilla"
---

Medido el 2026-11-11 (lote de Estadísticas con diez años, Mini, iPhone 14 por cable, iOS 27.2):

- **La semilla y el almacén de pruebas solo existen con `DEBUG`.** Truco que funcionó: copia aparte del código
  (`git archive HEAD` o `rsync` del worktree a la scratchpad) con `DEBUG` añadido SOLO en la línea de `Release-Dev` del
  `project.pbxproj` (`SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG DEV_BUILD $(inherited)"`). Pasarlo por línea de
  comandos lo aplica también a los paquetes SPM y `IssueReporting` no compila. Copia `Secrets.xcconfig` a mano.
- **Se lanza con `-uitest -uitest-skip-onboarding -uitest-seed pesado` y SIN `-uitest-reset`** (Device MCP `launch_app`):
  siembra en `YalaModel-UITest`, aparte de los datos reales; el reset borraría preferencias del aparato. Sin `-uitest`
  abre el almacén real (sale la bienvenida): no lo toques. Instalar encima (`devicectl device install app`) conserva lo
  sembrado. El período vuelve a «Este mes» en cada lanzamiento.
- **xctrace**: `--attach <pid>` (de `devicectl device info processes`); por nombre («Yala Dev») a veces no lo encuentra,
  y justo después de otra grabación da «Cannot find process» unos segundos: reintenta. En el simulador xctrace no se
  engancha (sandbox): ahí, `sample`. La tabla útil es `potential-hangs` + `time-profile` (`tagged-backtrace`, no
  `backtrace`). `--all-processes` no se deja simbolizar con el dSYM.
- **`save_screenshot` con `overwrite` pide aprobación en Device MCP** y caduca a los 2 min: usa un nombre nuevo.
  Las notificaciones (Slack) salen en las capturas: mira antes de guardar. El OCR de `tap_text` falla a ratos
  (`CRImageReaderError`): usa refs de `list_elements` o ids.

- **Optimizar las pruebas por línea de comandos tampoco vale** (28-nov, lote 9): `xcodebuild … SWIFT_OPTIMIZATION_LEVEL=-O
  build-for-testing` llega a los paquetes SPM y el compilador revienta en `IssueReporting` (`SwiftTesting.swift`, IRGen).
  Con el iPhone ocupado, se midió en el simulador en Debug y se calibró con las cifras del aparato del lote anterior.

- **Plantilla SwiftUI (actualizaciones por vista), medido el 2026-12-05 en la Max**: solo registra si Instruments LANZA
  la app (`xctrace record --template SwiftUI --device <udid> --launch -- com.jurgenschmidt.yala.dev -uitest …`);
  adjuntada a la app ya abierta y en el simulador, las tablas salen vacías. La tabla `swiftui-updates` pesa ~4 GB por
  30 s: léela con `iterparse` y atribuye por el primer tipo de Yala de la columna `view-hierarchy`.
- **Fluidez: la tabla buena es `hitches`, no contar superficies** (`displayed-surfaces-interval`): una pausa del
  contenido entre gestos, o el final lento de un arrastre (iOS no pinta si nada cambia), sale como «cuadro perdido».
  `--attach <pid>` del JSON de `devicectl … launch` dio «Cannot find process»; `--all-processes` sí graba.
- **Sin símbolos del sistema si la versión no casa**: en la Max hay `iOS DeviceSupport` de 27.2 y el teléfono está en
  27.2.1; el perfil de tiempo sale en direcciones. Para atribuir, la plantilla SwiftUI.
- **Argumentos de lanzamiento con `devicectl`: van detrás de `--`** (5-dic-2026): `devicectl device process launch
  --console --terminate-existing --device <udid> com.jurgenschmidt.yala.dev -- -uitest -uitest-seed-volumen`. Sin el
  `--`, `devicectl` se come `-uitest` como opción suya y sale con exit 64 («Missing value for '-t'»). `--console` deja
  los `print` de las sondas en el log, con el pid de la app viva. Para montar una página que la barra no trae (en el
  iPhone solo se montan las pestañas de la barra): `-tabBarConfiguration '"{\"activeTabs\":[\"panel\",\"planning\",\"records\"]}"'`.
- **El Yala Dev del iPhone 14 está en iCloud, no en la nube** (medido el 5-dic-2026): el ciclo de 60 s de la nube no
  corre ahí. Para medir algo del ciclo, la cuenta en la nube solo está en el TestFlight (sin sondas); medirlo con sondas
  pide pasar ese Yala Dev a la nube de staging antes.

Relacionado: [[conducir-el-iphone-real-con-device-mcp]], [[medir-un-cuelgue-de-tipos-con-sample]].
- **Medir la entrada a una pantalla, 5-dic en la Mini (tirones 2.3.1 · 5)**: `--attach` falló con el PID correcto, tanto
  por nombre como por PID («Cannot find process»). Lo que funcionó:
  - `--launch` durante 45 s y, a los ~22 s, tocar con Device MCP (Más → Pagos planificados).
  - Saber qué bloqueo es la entrada mirando las funciones de Yala en su ventana de `time-profile`, filtrando el hilo
    principal y `tagged-backtrace`. Los scripts están en `~/Claude/entregas/tirones-2-3-1-arranque-y-pagos/evidencia/scripts/`.
  - La primera traza tras instalar sale con «dylibs overlap»: repítela.
  - La copia de perfilado con su DerivedData ocupa ~6,5 GB. Con la Mini justa de disco, bórrala en cuanto tengas la
    evidencia.
