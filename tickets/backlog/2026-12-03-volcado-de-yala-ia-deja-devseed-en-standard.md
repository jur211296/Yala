---
id: 2026-12-03-volcado-de-yala-ia-deja-devseed-en-standard
status: backlog
priority: low
area: testing
created: 2026-12-03
updated: 2026-12-03
source: revisor con checklist del lote D de «Solo gastos» (PR #1292), fuera de la checklist
---

# El volcado del banco de Yala IA deja `devSeedDataExecuted` en `UserDefaults.standard`

`SoloGastosYalaIABankDumpTests` (y su molde `YalaIABankDumpTests`) siembran con `DevSeedService`, que escribe
`devSeedDataExecuted = true` en `UserDefaults.standard` (`Yala/Seed/DevSeedService.swift:243` y `:255`). El volcado
restaura su propio centinela en `defer`, pero no esa clave.

**Por qué es bajo:** las dos suites solo corren a mano, con su variable de entorno; en el gate y el CI se saltan.

**Qué lo arreglaría:** guardar y restaurar `devSeedDataExecuted` en el `defer` del volcado, como ya se hace con el
centinela (`testing.md`: un test no deja escrito `UserDefaults.standard`).
