---
id: 2026-11-29-resumen-aproximados-y-estabilidad
status: done
priority: medium
area: estadisticas
created: 2026-11-29
updated: 2026-11-29
source: encargo del 29-nov-2026 (cuatro pendientes de 2.3)
---
# «≈» en el Resumen y en Planificación, cursor del monto, «Dividir una boleta» estable y ciclo de la nube sin recarga del Panel

Cuatro arreglos independientes, un commit cada uno.

1. **«≈» en el Resumen y en Planificación.** Con una tasa aproximada, el total de gastos hormiga, lo que falta pagar y
   lo que queda de un presupuesto («Para decidir hoy») llevan «≈»; en Planificación, lo gastado de cada presupuesto.
   Con tasas exactas, ninguna marca. El ritmo de los hormiga sigue sin «≈» (decisión 31).
   Card `tablero-en-el-resumen-total-de-gastos-hormiga-lo-x5b0`.
2. **Cursor del monto en los demás campos.** La coma de miles no hace retroceder el cursor en transferencias, Bandeja,
   favoritos, Grupos, liquidaciones, presupuestos, pagos planificados, edición en bloque y la calculadora de partes.
   Card `tablero-el-cursor-del-monto-retrocede-con-la-com-ajas`.
3. **«Dividir una boleta» inestable.** La prueba cuenta las tarjetas de grupo cuando el árbol ya se asentó.
   Card `tablero-prueba-inestable-dividir-una-boleta-cuen-jkbg`.
4. **Un ciclo de la nube recarga el Panel entero.** El corte del hero solo salta con algo que pudo borrar lo que tiene
   en la mano. Card `tablero-un-ciclo-de-la-nube-a-mitad-del-calculo-g4a6`.

## Hecho (29-nov-2026)

1. «≈» con `ApproximateMarkThreshold`: total hormiga (`AntExpensesSummary.approximateMagnitude`), lo que falta pagar
   (`Commitments.pending*Approximate`), cifras de un presupuesto en «Para decidir hoy» (`BudgetAtRisk.marksApproximate`,
   contra la cifra que se enseña) y lo gastado en Planificación (`BudgetsViewModel.approximateSpentBudgetIDs`). El ritmo
   de los hormiga sigue sin marca. Pruebas: `YalaTests/ResumenAproximadosYEstabilidad/ResumenAproximadosTests` (caso
   aproximado y exacto por cifra; mutante en rojo).
2. Cursor: pieza común `AmountInputHelper.reformatKeepingCaret` en los doce campos del encargo. Además, leer el cursor con
   un índice del texto de antes cerraba la app («String index is out of bounds»): la pieza compara antes con el final.
   Pruebas: `CursorDelMontoEnLosDemasCamposTests` y `YalaUITests/ResumenAproximadosYEstabilidad/CursorDelMontoUITests`.
   Pendiente fuera del encargo: cuenta (saldo inicial y otro campo), saldo de una línea, asistente de cuenta, tasa,
   pago marcado, reparto de grupo, línea de reparto y dos del flujo de caja; y la copia de Nuevo registro tiene la misma
   lectura del cursor sin la guarda.
3. «Dividir una boleta»: la prueba cuenta las tarjetas cuando el conteo se asienta; 5 de 5 seguidas.
4. Hero del Panel: `HeroStoreChangeWatch` corta solo con un guardado que borró movimientos o con avisos remotos del
   almacén sin guardado del proceso que los explique. `CorteDelHeroTests` con 20.000 movimientos, también en el iPhone 14
   (4 de 4); mutante del corte viejo en rojo.
