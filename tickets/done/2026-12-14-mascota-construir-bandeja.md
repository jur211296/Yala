---
id: 2026-12-14-mascota-construir-bandeja
status: done
priority: medium
area: inbox
created: 2026-12-14
updated: 2026-12-15
card: YAL-457
source: "Pieza 11 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Encabezado compacto, opción B, decidida por Jürgen el 14-dic-2026."
---

# Mascota Yala IA en la Bandeja: encabezado compacto y el (i) del título

Card: [YAL-457](https://linear.app/yala-pe/issue/YAL-457). Construcción completa: `tickets/backlog/2026-12-14-mascota-yala-construir.md`.

## Qué cambia para quien usa la app

- El título grande «Bandeja de Entrada» se queda, con un (i) al lado que lleva a Yala IA dentro. Tocarlo explica qué
  llega a la Bandeja. Sale siempre, también con «Mostrar ayudas» apagado. Con la mascota apagada, el «?» de siempre.
- Fuera «Toca ✓ para elegir varios a la vez» y el chip «N pendientes» (la cuenta ya va en la pestaña Pendientes).
- Arriba a la derecha, «Seleccionar» con texto en lugar del ✓.
- «Guardar los N listos» baja a una barra fija abajo, como «Guardar» en Nuevo registro. Solo sale con dos o más
  borradores listos; con la Bandeja al día no hay barra.
- El texto «Aquí llega lo que Yala apuntó por ti…» sale las tres primeras veces que se abre la Bandeja en este
  dispositivo. Después vive detrás del (i).
- Bandeja al día: Yala IA en reposo en el sitio del icono de la bandeja. El texto no cambia.
- El banner de los borradores de grupo (finalizar un gasto de grupo) lleva la Gota en su (i).
- «Marcar todo como leído» sigue en Avisos, bajo las pestañas.

## Qué se hizo

- `InboxView`: encabezado B. El título con su (i) es la primera fila del encabezado (`BandejaTituloConInfo`), la barra
  queda compacta. «Seleccionar» con texto (`inbox_select`), «Guardar los N listos» en una `.safeAreaBar` abajo
  (`BandejaBarraGuardarListos`, mismo id `inbox_save_ready`, misma condición de dos listos de antes). Fuera el chip
  «N pendientes» y la pista del ✓. El texto explicativo sale las tres primeras aperturas (`BandejaEncabezadoLogica`).
- El (i) del título: `InfoAyudaEtiqueta` y su globo `HintPopoverContent(conMascota: muestraMascota(en: .ayuda))`, sin
  depender de `showWidgetHints`. VoiceOver lo lee «Qué es la Bandeja».
- Bandeja al día: `BandejaVaciaConMascota`, Gota en reposo con `.vaciosErroresCarga`; apagada, el `YalaEmptyState` de siempre.
- `GroupDraftFinalizationScaffold`: el (i) del banner pasa a `MascotaInfoCirculo` con `.ayuda`; el aviso amarillo se queda.
- Tabla `MascotaBandeja` en los 16 idiomas y `L10n+MascotaBandeja.swift` (una clave: `info.etiqueta`).
- Pruebas: `YalaTests/MascotaBandeja/MascotaBandejaTests` (10 casos: lógica, textos y cableado) y
  `YalaUITests/MascotaBandeja/MascotaBandejaUITests` (3 casos: el (i) existe con «Mostrar ayudas» apagado y abre su
  globo; «Seleccionar» con texto y «Guardar» abajo, fuera en selección; al día con la Gota y sin barra).

## Medidas y capturas

- Primer registro: **480 → 300 pt** (meta ~294). Las tres primeras veces, con el texto, ~352 pt.
- Capturas reales (iPhone 17 Pro, iOS 27.2, Yala Dev) en claro, oscuro, texto grande y con la mascota apagada:
  `~/Claude/entregas/2026-12-15-mascota-construir-bandeja/evidencia/` (`antes-*` con la app de 2.4, `despues-*`).
- Artifact público con el antes y el después: https://claude.ai/artifact/PYYUUzVebyCqfJsvpZExGV

## Decidido sin consultar

- **El título con su (i) va en la primera fila del encabezado, no en `ToolbarItem(placement: .largeTitle)`.** Ahí se
  veía bien, pero el (i) no existía para VoiceOver ni para XCUITest (medido en iOS 27.2: la barra solo exponía
  «Cerrar» y «Seleccionar», también con `.accessibilityElement(children: .contain)`). Se ve igual y la barra queda
  compacta con el `navigationTitle` de siempre; plegada no enseña título inline.
- Etiqueta y título del globo: «Qué es la Bandeja».
- El contador de las tres aperturas va por dispositivo (`UserDefaults`) y no lo reinicia `-uitest-reset`.
- Las claves viejas `inbox.pendingBadge` e `inbox.bulkHint` se quedan en los catálogos (`InboxPluralsTests` las lee).

## Saltado o asumido sin preguntar

- Sin prueba en el iPhone 14: Device MCP estaba ocupado espejando el iPhone de otra sesión. Todo es del simulador.
- `InfoConMascota` (pieza compartida del (i) con mascota) aún no estaba en `origin/2.4`: patrón en línea, como las piezas anteriores.
- Fuera del toca, anotadas: `YalaUITests/BandejaIAAviso/BandejaIAAvisoUITests.swift` (esperaba `inbox_explainer`,
  que desaparece tras tres aperturas; ahora espera `inbox_filter_pending`) y el nuevo
  `YalaUITests/MascotaBandeja/MascotaBandejaUITests.swift`. Y `qa/coverage/` de tres áreas.
- Sin cambio de esquema ni datos de iCloud.

## Lección

Lo que se pone en `ToolbarItem(placement: .largeTitle)` se pinta, pero no llega al árbol de accesibilidad (iOS 27.2):
axe tampoco lo veía. Comprobarlo con un XCUITest antes de dar por buena una pieza de la barra ahorró enviar un (i) que
VoiceOver no habría encontrado.
