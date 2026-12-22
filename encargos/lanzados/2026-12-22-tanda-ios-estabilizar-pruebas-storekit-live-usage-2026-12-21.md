Yala
# iOS 2.4: estabilizar tres pruebas inestables o rotas en CI (StoreKit, Live Activities y UsageMode)
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-658
pruebas-pesadas: si
toca: YalaTests/VolverAPro/VolverAProSandboxTests.swift, YalaUITests/LiveActivities24/LiveActivities24UITests.swift, YalaUITests/Flows/UsageModeUITests.swift, qa/cuarentena.json, tickets/backlog/2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa.md, tickets/done/2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa.md, tickets/backlog/usage-mode-uitests-control-bus-missing-on-the-panel.md, tickets/done/usage-mode-uitests-control-bus-missing-on-the-panel.md
release: no

## Contexto
Lote nocturno de estabilización de pruebas de 2.4 (disjunto de todos los demás lotes):
1. **YAL-658 — VolverAProSandboxTests cae en la suite completa de unitarias** (3 casos en VolverAProSandboxTests.swift:50, :63, :82 pasan solos y fallan en la suite completa por estado compartido de SKTestSession). Ticket: tickets/backlog/2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa.md.
2. **YAL-659 — LiveActivities24UITests.test_scheduledPayment_editFromTheCard_opensThatPaymentsEditor falla al arrancar en simulador** con -uitest-live-edit-tap Netflix (uitest_ready ausente, 130 s / runner crash).
3. **YAL-640 — UsageModeUITests: el control «Bus» no sale en el Panel y caen dos casos** (test_withRecords_keepEverything_bringsTheDataBack y test_startFresh_confirmsTwice en origin/2.4 limpio). Ticket: tickets/backlog/usage-mode-uitests-control-bus-missing-on-the-panel.md.

Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

## Qué hay que hacer
1. **YAL-658 (VolverAProSandboxTests.swift):**
   - Leer el ticket 2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa.md.
   - Aislar el estado de SKTestSession (limpieza estricta en setUp/tearDown, serialización o reset de transacciones) y verificar corriendo junto con otras suites unitarias. Si el fallo es un bug irremediable de StoreKit sandbox en paralelo, documentarlo y mover el caso a qa/cuarentena.json con dueño y fecha.
2. **YAL-659 (LiveActivities24UITests.swift):**
   - Correr test_scheduledPayment_editFromTheCard_opensThatPaymentsEditor sobre 2.4 limpio; diagnosticar por qué se cuelga el arranque con -uitest-live-edit-tap Netflix y estabilizar la sincronización/semilla (o llevar a qa/cuarentena.json con dueño, fecha y evidencia exacta si es cuelgue del runner).
3. **YAL-640 (UsageModeUITests.swift):**
   - Leer tickets/backlog/usage-mode-uitests-control-bus-missing-on-the-panel.md.
   - Verificar por qué «Últimos registros» / «Bus» (-uitest-seed-today-record) no aparece en el Panel en 2.4 (cambios de Primeros pasos progresivo, rediseño del Panel o zona horaria UTC) y corregir la prueba o su semilla para que ambos casos pasen de forma determinista.
4. Mover a tickets/done/ los tickets que queden resueltos.

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Compilar una sola vez (build-for-testing) y correr pruebas filtradas sin recompilar (test-without-building).
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- No modificar lógica de producción fuera de lo estrictamente necesario si alguna prueba descubre un bug real (si hay un bug de producto real, documentarlo en vez de ampliar el toca:).
- No tocar gateway/, webapp/ ni las demás suites de pruebas.

## Cómo se sabe que está bien
- Cada una de las tres pruebas queda estable y en verde en corridas repetidas, o en qa/cuarentena.json con evidencia medida, dueño y fecha si es limitación del runner/sandbox.
- Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.


## Paso 0 — decisiones

> Resueltas en autónomo (nocturno, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Tamaño?** → Un solo PR con las tres pruebas.
Por qué: son tres ficheros de prueba y dos tickets. Alternativa descartada: un PR por prueba, tres CI para lo mismo.

**D2 · ¿Arreglar o llevar a cuarentena?** → Primero reproducir y arreglar la prueba; cuarentena solo si el fallo es del runner o del sandbox y hay evidencia medida.
Por qué: la cuarentena caduca a los 14 días y no arregla nada. Alternativa descartada: cuarentena directa de las tres.

**D3 · ¿Se toca código de la app?** → No, salvo que la prueba destape un bug real; en ese caso se documenta en un ticket.
Por qué: lo pide el encargo y su `toca:` solo trae pruebas. Alternativa descartada: cambiar los ganchos `-uitest-*`.

**D4 · ¿Dónde se mide?** → En la Mini, un simulador (iPhone 17 Pro, iOS 27.2), una compilación y corridas filtradas.
Por qué: es el permiso del encargo para esta máquina. Las nocturnas del CI no sirven: sus tandas de interfaz mueren calentando el runner.
