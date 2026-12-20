---
id: 2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa
status: backlog
priority: low
area: pro-paywall
created: 2026-12-19
updated: 2026-12-19
source: hallazgo del lote nocturno «planificados, ×100 y curva de ventas» (19-dic-2026)
---
# `VolverAProSandboxTests` cae en la suite completa y pasa sola

Medido el 19-dic-2026 en la Max (iPhone 17 Pro, iOS 27.2, scheme `Yala`):

- Suite `YalaTests` entera: 19.754 casos, 3 rojos, los tres en `VolverAProSandboxTests`
  (`VolverAProSandboxTests.swift:65`, `:66` y `:82`: `eligible == false`, `proHistory(...) == .returning` y
  `== .refunded`).
- La misma suite sola, sobre el mismo binario (`test-without-building`): 3 de 3 verdes.

Inferido, sin medir: la suite abre su `SKTestSession` con `timeRate = .monthlyRenewalEveryThirtySeconds` y lee
`Transaction.all`; acompañada, otra suite del proceso que usa StoreKit, o el reloj de la máquina cargada, le cambia lo
que ve. El lote que lo encontró no toca nada de Pro ni de StoreKit.

Qué hacer: aislarla (su propio estado de StoreKit por caso, o esperar la transacción vencida en vez de suponer el
tiempo) o llevarla a `qa/cuarentena.json` con dueño y fecha.
