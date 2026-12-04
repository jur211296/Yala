---
id: 2026-11-27-finde-estadisticas-planificacion-prueba-pro-y-ajustes
status: done
priority: medium
area: "statistics, scheduled-payments, pro, settings"
created: 2026-11-28
updated: 2026-11-29
source: "encargo del fin de semana del 28-nov-2026 (lote 5 de 2.3), decisión de Jürgen del 27-nov"
---

# Lote 5 de 2.3: Estadísticas honesta con pocos datos, deshacer «Apuntar», aviso de fin de prueba y «Pagos que se repiten» en Ajustes

Cuatro cards del backlog de 2.3. Decisiones de producto ya tomadas por Jürgen (27 y 24 de la revisión 2.3); lo que
faltaba decidir se tomó con el default sensato y queda en el Paso 0 del encargo y en el PR.

## Hecho cuando

- Estadísticas no afirma de más con pocos datos (F2 + F1 + F4), en los 16 idiomas, con pruebas.
- «Apuntarlo ahora» se puede deshacer y «Ya no está pagado» pregunta, con pruebas de regresión del borrado.
- La prueba de Pro avisa antes de terminar desde cualquier compra, con prueba de la fecha y de la cancelación.
- Ajustes tiene la fila «Pagos que se repiten», con prueba de interfaz.

## Resolución (2026-11-29, lote 5 de 2.3)

Medido en origin/2.3 antes de tocar nada: «este Este mes» ya había salido (lote 07); lo demás seguía. El aviso de fin
de prueba existía solo para la oferta del final de Primeros pasos (Y23-18).

- **Estadísticas (F2 + F1 + F4).** `WeekdayDataSufficiency` (umbral de 4 semanas de historia desde el primer registro,
  textos de período corto y el día más caro con cuántas apariciones). `TrendInsightLogic`: sin anterior es «onset»,
  «vas en positivo» con el período en curso, la comparación estable se calla con racha y el bullet del día solo con la
  tarjeta a la vista. `VariationChip`: «Nueva» en filas y nada en cabeceras. Fila «inicio → hoy · %» bajo la gráfica de
  saldo de Tendencias, con `PanelTrendSummaryLogic.startEnd` y la marca «≈» del cierre.
- **Deshacer «Apuntar» y «Ya no está pagado» (D1 + D2).** `ScheduledPaymentPayNow.recordPaymentNowUndoable`,
  `undoRecordedPayment` y `deleteRecords`, con `RecordPendingDeletion`; `RecordedPaymentUndoLogic` decide si el pago
  vuelve a su fecha. La pregunta es una `.alert` de tres botones fijos.
- **Aviso de fin de prueba.** `StoreKitManager.scheduleTrialReminderAfterPurchase` tras cualquier compra que empieza la
  prueba; `ProTrialTimeline` lo dice con permiso de avisos.
- **Ajustes.** `ProfileDestination.recurringProposals` y `RecurringProposalsSettingsView(presentation: .pushed)`.

Pruebas: `YalaTests/Finde23ProductoDecidido/` (unitarias, verdes también con `TEST_RUNNER_TZ` en 00:MM y `Etc/GMT-12`) y
`YalaUITests/Finde23ProductoDecidido/` (10 casos). Batería unitaria entera verde; tanda de interfaz del gate, 108 casos
sin fallos. Revisor con checklist: 5 ítems, 2 hallazgos arreglados (marca «≈» del cierre en la fila de saldo; espera
del aviso antes de tocar en una prueba).
