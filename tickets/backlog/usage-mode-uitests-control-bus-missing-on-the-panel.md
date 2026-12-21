---
id: usage-mode-uitests-control-bus-missing-on-the-panel
status: backlog
area: "pruebas, panel, solo grupos"
created: 2026-12-20
updated: 2026-12-20
card: YAL-640
source: "gate de YAL-638 (candados Pro web), medido en la Max el 2026-12-20"
---

# `UsageModeUITests`: el control «Bus» no sale en el Panel y caen dos casos

Medido el 2026-12-20 hacia las 19:30 de Lima (00:30 UTC del 21) en la Max, simulador iPhone 17 Pro, iOS 27.2, scheme
`Yala Dev`:

- `test_withRecords_keepEverything_bringsTheDataBack` (línea 96) y
  `test_startFresh_confirmsTwice_asksOnlyForTheMainAccount_andErasesTheRecords` (línea 128) caen en el control
  «el Panel no enseñó los registros sembrados»: `app.staticTexts["Bus"]` no aparece en 15 s. Antes de ningún gesto.
- `test_withoutRecords_comesBackWithoutAsking` pasa.
- **Es de la base:** igual en `origin/2.4` limpio (`5eb431ebc`, worktree aparte, `build-for-testing` +
  `test-without-building`), dos corridas en el árbol del encargo y una en la base, siempre los mismos dos. El centinela
  dijo que la corrida estuvo sola.

Sin aislar. El «Bus» lo pone `-uitest-seed-today-record` (`Yala/Seed/DevSeedTodayRecord.swift`, card 30pv) «hace un
minuto sin salir de hoy»; mirar primero si «Últimos registros» sale en el Panel con la semilla `minimal` en 2.4
(Primeros pasos progresivo, `PrimerosPasosPanelGate`, o el rediseño de Primeros pasos y del paywall que entró el
20-dic) y si la hora (UTC ya en el día siguiente) cambia algo.
