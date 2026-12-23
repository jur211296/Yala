---
id: 2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa
status: done
priority: low
area: pro-paywall
created: 2026-12-19
updated: 2026-12-22
card: YAL-658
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

## Resuelto (2026-12-22)

La hipótesis de otra suite o del reloj no se confirmó. Medido en la Mini (iPhone 17 Pro, iOS 27.2) con una sonda
temporal de 360 ciclos, la mitad con el hilo principal ocupado:

- **La señal llega tarde.** Tras comprar, `Transaction.all` salía vacío en 9 de 60 lecturas únicas; tras reembolsar,
  aún sin revocar en 33 de 60 (hasta 0,1 s en reposo y 0,7 s con el hilo ocupado).
- **A veces queda una compra del caso anterior.** En 4 de 180 arranques con el hilo ocupado, `Transaction.all` traía
  una que la sesión nueva no lista. No se va en 8 s; se va con un segundo `clearTransactions()`.

La prueba espera ahora cada señal, con techo de 30 s, y no empieza hasta que la sesión está vacía y con derecho a la
prueba. Comprobado: 360 ejecuciones seguidas sin un fallo, la mitad con carga, y la suite completa. El
`eligible == false` de la línea 65 no se reprodujo aquí; se espera igual.
