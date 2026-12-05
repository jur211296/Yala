---
id: 2026-12-03-dos-xcuitest-rojos-en-2-3-1-tras-el-mas-unico
status: done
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


## Hecho (lote nocturno A, 5-dic)

Las dos tienen la misma causa raíz: el «+» único del lote L01 (29d3607771). La primera era un bug de producto; la
segunda, una prueba mal reescrita en ese mismo lote.

- **Esqueleto del Panel (bug de producto, arreglado en la app).** Con el «+» flotando siempre, la salida «Crea tu
  primera cuenta» se montaba también bajo el esqueleto «con forma de datos». En pantalla no se veía (el esqueleto deja
  el contenido transparente), pero estaba en el árbol de accesibilidad: VoiceOver le ofrecía «Crea tu primera cuenta» a
  quien ya tenía datos mientras el Panel cargaba. Ahora, con ese esqueleto, no hay «+» ni salida (como en 2.3). El
  esqueleto de primera vez la conserva (`PanelView.hidesFABForDataSkeleton`).
- **Presupuestos (la prueba).** L01 quitó el «+» flotante de Presupuestos y cambió varias pruebas de
  `budgets_create_button` a `budgets_create_fab`, un identificador que ya no existe en la app. Esta prueba vuelve a
  `budgets_create_button`, la píldora «Nuevo presupuesto» bajo el hero.
- **El mismo patrón, fuera del `toca:`, sin tocar**: `AccountCardPickersUITests.swift:151`,
  `CursorDelMontoUITests.swift:86` y el conductor de vídeos `TutorialVideoRecordingUITests.swift:464` y `:473` también
  buscan `budgets_create_fab` y caerán igual. Arreglo: cambiar ese identificador por `budgets_create_button`.
  `TopPrimaryActionUITests.swift:37` lo nombra a propósito (comprueba que el flotante NO vuelve).

Verde los dos casos el 5-dic (Mini, iPhone 17 Pro con iOS 27.2), solos en el simulador con la cola. Evidencia del árbol
de accesibilidad del esqueleto: `~/Claude/entregas/2026-12-05-lote-nocturno-a-bandeja-pagos-permiso-ia-panel/evidencia/`.
