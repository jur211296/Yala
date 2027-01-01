---
id: 2026-12-30-devoluciones-e-calculo-iphone
status: done
priority: high
area: "transactions, reports"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 2 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Calcular «Mi parte» de un gasto con devoluciones en el iPhone

Sesión 4 de 15 de la cadena de devoluciones (YAL-921), sobre la unión de `2026-12-30-devoluciones-e-modelo-iphone`
(YAL-920). La persona aún no ve nada: falta la pantalla para unir. Con una unión puesta, todas las cifras de gasto del
iPhone cuentan solo «mi parte».

## Lo que hereda la siguiente sesión

- **La regla**: `.claude/rules/ingreso-gasto.md`, «Un gasto con devoluciones cuenta «mi parte», en su fecha».
- **Los casos para TypeScript**: `YalaTests/DevolucionesECalculo/casos-mi-parte.json`. Una devolución con `tasa` llegó en
  otra moneda y se convierte con el cambio de ese día; sin `tasa`, va en la moneda del gasto.
- **Para las pantallas**: `DevolucionesService`. `resumen(de:)` da total, devuelto, «mi parte» y cuánto sobra;
  `resumen(de:sumando:)`, lo mismo antes de guardar, para el aviso «de más». `enlazar`, `quitarUnion`, `eliminar(_:alcance:)`
  y `eliminarDevolucion` guardan y refrescan los widgets.
- **Falta en la sesión de borrar y cambiar la categoría (11)**: varias rutas borran un gasto o le cambian la
  categoría sin pasar por `TransactionService`: Registros, el editor, `SavedRecordNotice`, `ScheduledPaymentPayNow`,
  `SubcategoryTransferViewModel`, `AccountRemovalService` e `ImportUndoService`. Tienen que llamar a `DevolucionesService.soltarDevoluciones` o a
  `llevarCategoria`, o la devolución queda restando sin su gasto. Hoy no pasa: nada crea uniones todavía.

## Resolución

Terminado el 2026-12-31. S/ 100 con devoluciones de 30, 30 y 25 cuenta 100, 70, 40 y 15 en Panel, Estadísticas, categorías,
presupuestos, widget, avisos y en lo gastado de la cuenta, en la fecha del gasto. Los ingresos no se mueven y los saldos
siguen al dinero real. Un gasto sin devoluciones da las cifras de antes.

Dos cosas que el encargo no pedía y hacían falta para no dar dos cifras del mismo gasto: lo gastado por cuenta («Solo
gastos» y la ficha de la cuenta) también cuenta «mi parte», y el Flujo de caja explica la diferencia con el saldo en una
línea propia, «Devoluciones de tus gastos».

Nada que desplegar. Sin probar en un iPhone: no hay pantalla con la que unir.
