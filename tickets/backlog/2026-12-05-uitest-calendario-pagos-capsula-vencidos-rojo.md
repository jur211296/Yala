---
id: 2026-12-05-uitest-calendario-pagos-capsula-vencidos-rojo
status: backlog
priority: medium
area: "scheduled-payments, tests, dates"
created: 2026-12-05
updated: 2026-12-06
owner: frank
source: "gate del encargo «Tirones 2.3.1 · 1 — cascada de recálculos» (5-dic-2026)"
---

# `CalendarioPagosOpcionAUITests`: falta la cápsula de vencidos el día 5

Medido el 5-dic-2026 hacia las 06:40 (hora de Lima) en la Max (iPhone 17 Pro, iOS 27.2, scheme Yala Dev), dos veces:
en el árbol del encargo de la cascada de recálculos y en `origin/2.3.1` sin sus cambios (`e3b9b9fa9`). Falla igual en
las dos, así que no lo trae ese encargo:

    CalendarioPagosOpcionAUITests.swift:47: XCTAssertTrue failed - Con fechas vencidas falta su cápsula.

El caso siembra `minimal` como si hoy fuera el día 1 (`-uitest-scheduled-seed-day 1`) y da por hecho que desde el día 5
hay algo vencido (el primer pago vence el 3). Su cabecera ya dice que los días 3 y 4 «dependen de la hora»; sospecha sin
medir: el día 5 de madrugada también, por el corte del vencimiento (fin del día, zona horaria, o un margen de gracia),
o el seed cambió de fechas. Mirar a qué hora del día 5 pasa y si el pago del día 3 sigue en «por pagar».

**Sigue rojo el día 6** (gate del lote de estabilidad 2.3.1, 6-dic hacia las 09:31 de Lima, Max, iOS 27.2, Yala Dev): la
misma línea 47. Así que no es solo la madrugada del día 5: desde el día 5 no sale la cápsula de vencidos.

## Hecho cuando

El caso pasa a cualquier hora del día 5 en adelante, o su condición se ajusta a la regla real de «vencido», con la causa
escrita aquí.
