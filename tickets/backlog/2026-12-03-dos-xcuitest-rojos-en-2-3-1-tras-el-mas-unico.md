---
id: 2026-12-03-dos-xcuitest-rojos-en-2-3-1-tras-el-mas-unico
status: backlog
priority: medium
area: pruebas de interfaz, Panel, Presupuestos
created: 2026-12-03
updated: 2026-12-05
source: gate del lote legal-y-privacidad-2-3-1 (hallazgo fuera de su alcance)
---
# Dos XCUITest en rojo en 2.3.1, sin relación con el lote que los encontró

## Qué se midió (3-dic, Mini, iPhone 17 Pro con iOS 27.2, `Yala Dev`)

Dos casos caen en `origin/2.3.1` (c106f7183) estando solos en el simulador (centinela 0). Se probaron dos veces:

- con el árbol del lote legal-y-privacidad;
- con los ficheros de app y de test de ese lote devueltos a la base.

En los dos casos, el mismo rojo y el mismo mensaje:

- `PulidoTextoGrandeLimpiezaOtraMoneda23UITests.test_4_presupuestos_temaClaro`, línea 205: «Sin «Nuevo presupuesto».». No encuentra `budgets_create_fab` en 10 s.
- `ArreglosFinde23TextosUITests.test_panelSkeleton_withDataLastTime_showsTheDataShape_withoutFirstAccountBlock`, línea 133: «El esqueleto enseña el bloque de «Crea tu primera cuenta» a quien ya tenía datos.». `fab_create_first_account` existe durante el esqueleto.

Ni el CI de PR ni la nocturna los vieron. El CI de PR no corre la interfaz, y no hay nocturna desde el 28-nov.

## Hipótesis (inferida, sin medir)

Los dos asertos miran un botón «+». El lote L01 (29d3607771, 2-dic, «un solo "+" en Panel, Registros y Estadísticas») está en 2.3.1 y es posterior a la última nocturna verde. Puede que el «+» de Presupuestos haya cambiado de identificador o de sitio. También puede que el «+» único deje `fab_create_first_account` en el árbol bajo el esqueleto.

Hay que decidir caso por caso si se arregla el test o la app. En el segundo caso, conviene mirar si se ve el bloque «Crea tu primera cuenta» a quien ya tenía datos: eso sería un bug de producto, no del test.

## Cómo reproducir

```bash
bash qa/scripts/sim-lock.sh -- xcodebuild -scheme "Yala Dev" -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test \
  -only-testing:YalaUITests/PulidoTextoGrandeLimpiezaOtraMoneda23UITests/test_4_presupuestos_temaClaro \
  -only-testing:YalaUITests/ArreglosFinde23TextosUITests/test_panelSkeleton_withDataLastTime_showsTheDataShape_withoutFirstAccountBlock
```

## Un tercer caso de la misma familia (5-dic, lote pulido-2-3-1-hallazgos)

`AccountCardPickersUITests.test_budgetOnTheCard_countsTheLineExpense`, línea 151: «No apareció «Nuevo presupuesto».».
Falla siempre: 2 de 2 con el árbol del lote, y 1 de 1 en `origin/2.3.1` (17e5f0c375) con los ficheros de Nuevo registro
del lote devueltos a la base. Centinela 0. Pasa por `app.abrirFormularioDeNuevoPresupuesto(desde: app.buttons["budgets_create_fab"])`,
el mismo botón que no encuentra el primer caso de este ticket: el arreglo de uno probablemente arregla los dos.
