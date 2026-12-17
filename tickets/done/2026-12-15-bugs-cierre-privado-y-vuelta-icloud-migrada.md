---
id: 2026-12-15-bugs-cierre-privado-y-vuelta-icloud-migrada
status: done
priority: high
area: "session-sign-out, cloud-reverse"
owner: frank
cards: [YAL-53, YAL-26]
created: 2026-12-16
updated: 2026-12-16
source: "encargo lanzado 2026-12-16 (bugs-cierre-privado-y-vuelta-icloud-migrada)"
---

# Bugs de cuenta: el cierre privado que no termina y la vuelta a iCloud de una cuenta migrada

Dos cards en un encargo:

- **YAL-53** (https://linear.app/yala-pe/issue/YAL-53) — dos pruebas de la celda C del cierre privado se quedan en
  «Quitando tus datos…». Ticket: `private-cell-c-sign-out-uitests-hang-on-the-progress-screen`.
- **YAL-26** (https://linear.app/yala-pe/issue/YAL-26) — la vuelta a iCloud de una cuenta migrada suma sin preguntar lo
  que otro dispositivo escribió después de la migración. Opción A de Jürgen (14-dic): preguntar solo si hay registros
  ajenos, con texto propio, y volver a preguntar antes de montar si la vuelta se retomó días después. Ticket:
  `reverse-of-a-migrated-account-sums-records-written-after-the-migration`.

## Hecho cuando

- Las dos pruebas de la celda C pasan 3 de 3 en el simulador, o están en cuarentena con la causa medida.
- La vuelta de una cuenta migrada pregunta solo con registros ajenos, con su texto, y re-pregunta si se retomó días
  después; pruebas nuevas en `YalaTests/VueltaCuentaMigrada/`.

## Hecho el 2026-12-16

**YAL-26, hecho.** Una cuenta migrada que vuelve a iCloud pregunta solo si iCloud tiene registros que este teléfono
no conoce (la sonda cuenta lo que no tiene metadatos locales del espejo), con su texto propio en
`VueltaCuentaMigrada.strings` (16 idiomas). Si la vuelta se retoma más de 24 h después, o aparecieron más registros
ajenos que los aceptados (o la lectura de iCloud llegó a su tope), vuelve a preguntar antes de montar, y la vuelta
espera la respuesta. «Empezar sin ellos» pide una segunda confirmación que dice que no queda copia. Pruebas nuevas en
`YalaTests/VueltaCuentaMigrada/`; `VueltaAICloudCasosMedidosTests.cuentaMigrada_pregunta` fija la conducta nueva.
Ticket: `tickets/done/reverse-of-a-migrated-account-sums-records-written-after-the-migration.md`.

**YAL-53, en cuarentena.** Reproducido 1/1: el log de la app se corta en `CloudSignOut started path=private` mientras
XCTest hace ~88.000 lecturas de accesibilidad. Causa sin aislar. Las dos pruebas van a `qa/cuarentena.json` hasta el
2026-12-30 (dueño frank); el ticket sigue en backlog con lo medido y el siguiente paso, y hay continuación lista para
lanzar (card YAL-488).

Capturas: `~/Claude/entregas/Yala--bugs-cierre-privado-y-vuelta-icloud-migrada/evidencia/` (es-419 y en, claro y
oscuro). Informe: https://claude.ai/artifact/XJs2kn3YyunpnHa8Amm5hx

**Decidido sin consultar:** re-preguntar a partir de 24 h (el encargo decía «días después» sin cifra); la cuarentena va
en este PR y no en uno propio, porque el encargo la pide aquí; ampliaciones puntuales fuera del `toca:`
(`MigrationRunner.swift`, `UITestHooks.swift`, `StorageSettingsView.swift`, `.claude/rules/swiftdata-cloudkit.md`,
`qa/cuarentena.json`, `qa/coverage/cloud-migration-ui.json`), anotadas en el PR.
