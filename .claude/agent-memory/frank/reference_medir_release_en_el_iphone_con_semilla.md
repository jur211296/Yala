---
name: medir-release-en-el-iphone-con-semilla
description: Cómo medir con Instruments en el iPhone 14 una build optimizada con semilla sin tocar los datos reales de Yala Dev, y qué falla por el camino (xctrace, devicectl y sus argumentos, la barra, capturas)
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

- **Argumentos de lanzamiento con `devicectl`: van detrás de `--`** (5-dic-2026): `devicectl device process launch
  --console --terminate-existing --device <udid> com.jurgenschmidt.yala.dev -- -uitest -uitest-seed-volumen`. Sin el
  `--`, `devicectl` se come `-uitest` como opción suya y sale con exit 64 («Missing value for '-t'»). `--console` deja
  los `print` de las sondas en el log, con el pid de la app viva. Para montar una página que la barra no trae (en el
  iPhone solo se montan las pestañas de la barra): `-tabBarConfiguration '"{\"activeTabs\":[\"panel\",\"planning\",\"records\"]}"'`.
- **El Yala Dev del iPhone 14 está en iCloud, no en la nube** (medido el 5-dic-2026): el ciclo de 60 s de la nube no
  corre ahí. Para medir algo del ciclo, la cuenta en la nube solo está en el TestFlight (sin sondas); medirlo con sondas
  pide pasar ese Yala Dev a la nube de staging antes.

Relacionado: [[conducir-el-iphone-real-con-device-mcp]], [[medir-un-cuelgue-de-tipos-con-sample]].
