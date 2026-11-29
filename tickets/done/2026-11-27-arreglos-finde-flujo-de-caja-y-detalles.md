---
id: 2026-11-27-arreglos-finde-flujo-de-caja-y-detalles
status: done
priority: medium
area: "cash-flow-plan, statistics, accounts, l10n, accessibility"
created: 2026-11-27
updated: 2026-11-28
card: tablero-texto-al-maximo-en-el-iphone-se-el-d
source: "Arreglos 2.3 (2 de 3), decisión de Jürgen del 27-nov-2026"
---

# Arreglos 2.3 (2 de 3): Flujo de caja con textos y texto grande al día, y detalles menores de la build 7

Lote de cinco cards del backlog de 2.3 (Flujo de caja y detalles del barrido antes de la build 7).

## Hecho

1. **«Ingresos/Gastos no considerados» del mes en curso** (`CashFlowOthersRowLogic` en `CashFlowMonthDetailView.swift`): la
   cifra sigue siendo lo real y, si falta algo, debajo «Faltan S/ X». Lo real más lo que falta es el total de la sección.
   Mes pasado: lo real; mes que viene: lo esperado (sin cambios). Sin «≈»: esa marca es de la tasa aproximada.
2. **«Te faltó recibir»** (`CashFlowDetailLineRow.incomeLabel`, gemelo de `expenseLabel`): un ingreso por debajo en un mes
   cerrado habla en pasado. `cashFlowPlan.cellDetailPendingIncome` no tiene usos en el código: no se tocó.
3. **Rótulo de «Ver proyectado»**: fuentes nuevas `.detectedIncome` y `.rhythmAndDetectedIncome` en
   `ProjectedFlowCalculator.Source`; `ProjectedFlowBuilder` las elige sin plan cuando hay ingresos fijos detectados. Con
   plan manda el plan.
4. **Texto al máximo en el SE**: la hoja del detalle de línea ya no fija el ancho en su forma apilada (era lo que la
   sacaba de pantalla); total de sección y de categoría bajan a su línea; la cifra de «Ver proyectado» baja bajo su
   rótulo; las etiquetas de la gráfica de Tendencias se topan al tamaño por defecto, que es el que mide el eje.
5. **Detalles de la build 7**: Editar cuenta › Tu saldo con el formato de la app (`S/ -1,626.50`); espacio duro entre
   «S/» y la cifra en «el jueves es tu día más caro».

Textos nuevos en los 16 idiomas.

## Saltado (fuera de `toca:`)

- «Presupuestos» con guion en el Panel del SE: vive en `PanelSmallWidgetHeader.swift`.
- «En favoritos» al guardar desde un favorito: lo decide `NewTransactionView.swift`.

## Pruebas

- `YalaTests/ArreglosFinde23Flujo/ArreglosFinde23FlujoTests` (fila, rótulo, fuente, 16 idiomas) y
  `FlujoConsumidoresParidadTests` ajustado al nuevo rótulo.
- `YalaUITests/ArreglosFinde23Flujo/ArreglosFinde23FlujoUITests`: la hoja de la línea dentro de la pantalla con texto al
  máximo. Rojo con la base sin el arreglo, verde con él.
- Capturas antes/después en el iPhone SE (`ArreglosFinde23CapturasUITests`, a mano).
