# Corregir el presupuesto para que reste las devoluciones
---
card: YAL-915
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/ViewModels/BudgetsViewModel.swift, Yala/Services/WidgetDataCache.swift, YalaWidgets/Services/WidgetDataService.swift, Yala/Services/BudgetAlertService.swift, Yala/App/Logic/Calculators/FinancialScoreCalculator.swift, shared-core/src/logic/budgets.ts, webapp/src/worker/lecturas/presupuestos.ts, mcp/test/devoluciones-e-presupuesto/, webapp/test/devoluciones-e-presupuesto/, .claude/rules/ingreso-gasto.md, YalaTests/DevolucionesEPresupuesto/, tickets/backlog/2026-12-30-devoluciones-e-presupuesto.md, tickets/done/2026-12-30-devoluciones-e-presupuesto.md, tickets/backlog/implementar-devoluciones-de-gasto.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 1 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

Cadena completa:
1. `devoluciones-e-presupuesto`: Corregir el presupuesto para que reste las devoluciones
2. `devoluciones-e-nube`: Guardar en la nube la unión entre gastos y devoluciones
3. `devoluciones-e-modelo-iphone`: Guardar y sincronizar las devoluciones en el iPhone
4. `devoluciones-e-calculo-iphone`: Calcular «Mi parte» de un gasto con devoluciones en el iPhone
5. `devoluciones-e-calculo-web`: Calcular igual «Mi parte» en la web y en el servidor
6. `devoluciones-e-buscador-iphone`: Crear en el iPhone el buscador de gastos para devoluciones
7. `devoluciones-e-filtros-iphone`: Agregar filtros completos al buscador de gastos en el iPhone
8. `devoluciones-e-ingreso-iphone`: Marcar un ingreso del iPhone como devolución de un gasto
9. `devoluciones-e-bandeja-iphone`: Marcar devoluciones al revisar ingresos de la Bandeja en el iPhone
10. `devoluciones-e-mi-parte-iphone`: Mostrar «Mi parte» en los gastos con devoluciones del iPhone
11. `devoluciones-e-editar-eliminar-iphone`: Conservar las devoluciones al editar, eliminar y exportar registros
12. `devoluciones-e-web-sql`: Permitir que la web guarde las devoluciones de un gasto
13. `devoluciones-e-ingreso-web`: Marcar devoluciones de gastos desde un ingreso en la web
14. `devoluciones-e-mi-parte-web`: Mostrar «Mi parte» de los gastos con devoluciones en la web
15. `devoluciones-e-conector`: Leer y registrar devoluciones de gastos desde ChatGPT y Yala IA

## Qué se pide

1. Es la pieza 0 del ticket `tickets/backlog/implementar-devoluciones-de-gasto.md`. Hoy un registro positivo dentro de una categoría de gasto es una devolución: Estadísticas y Panel lo restan, pero el presupuesto toma el valor absoluto y lo suma. Con otros S/ 276 de gastos, un gasto de S/ 100 y S/ 85 devueltos, marca S/ 461 cuando debería marcar S/ 291.
2. Corrige `BudgetsViewModel.swift` (l. 732, 797 y 962 al 30-dic; vuelve a medir), `shared-core/src/logic/budgets.ts` (l. 207 y 215) y `webapp/src/worker/lecturas/presupuestos.ts` (l. 494-496). Comprueba y corrige donde haga falta el widget (`WidgetDataCache.swift`, `WidgetDataService.swift`), los avisos (`BudgetAlertService.swift`), `FinancialScoreCalculator.swift`, la web y el conector de ChatGPT, que reexporta el cálculo compartido en `mcp/src/logic/budgets.ts`. Usa la regla con signo de `.claude/rules/ingreso-gasto.md` y actualiza esa regla.
3. Conserva la conversión de monedas y la parte neta de los gastos de grupo. Si las devoluciones superan los gastos, el resultado no puede volver a sumar: sigue la regla con signo.
4. Reescribe `tickets/backlog/implementar-devoluciones-de-gasto.md` como plan aprobado de la propuesta E: Jürgen la eligió el 2026-12-30 a las 11:07 (Lima); A, B y C quedan descartadas. Quita la espera del voto y las alternativas de A, B y C, conserva las reglas de la E y anota la cadena de sesiones de este encargo. Deja ese ticket general en backlog para las siguientes sesiones.

## Reglas comunes

- Si agregas textos visibles, van en los 16 idiomas. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEPresupuesto/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-presupuesto.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-presupuesto.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Si cambia `shared-core/`, afecta a la web, al conector `mcp/` y al `gateway/`, que también usan ese núcleo. Anota en «Despliegue» del PR y en el cierre qué Workers hay que desplegar: el despliegue se le pasa a Dan después del merge. No necesitas SQL.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- En esta pieza no crees todavía la unión nueva entre ingresos y gastos.

## Cómo se sabe que está bien

Un gasto de S/ 100 y una devolución de S/ 85 cuentan S/ 15 en el presupuesto de la app, el widget, los avisos, la web y el conector de ChatGPT; el caso de S/ 461 pasa a S/ 291. Pruebas nuevas fallan si la devolución vuelve a sumar. Un presupuesto sin devoluciones da las mismas cifras que antes.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-915` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0

Decidido antes de tocar código (nada vital; todo es reversible):

1. **La regla.** Un movimiento de gasto suma su importe con el signo cambiado: −100 suma 100 y +85 (devolución) resta 85. Se escribe
   una vez en la app (`BudgetsViewModel.spentContribution`) y una en `shared-core` (`budgetExpenses`).
2. **Si devolvieron más de lo gastado, lo gastado sale negativo y se enseña así**, como ya hace Estadísticas. No se topa en 0. Las
   barras quedan vacías, sin ancho negativo.
3. **Las copias de la misma cifra también cambian**, aunque algunas no están en `toca:` (desglose, registros que cuentan, gráfica
   diaria, historia y propuesta de límite, predicción del cierre, «dónde más pesa» de la nota). Si no, la misma pantalla daría dos
   cifras. En los ficheros que otra sesión tiene abiertos, solo la línea de la suma.
4. **La marca «≈» sigue sumando magnitudes** en lo dudoso, y se compara con la cifra enseñada. Con devoluciones puede marcar de más,
   nunca de menos.
5. **Gastos de grupo y monedas, igual que hoy**: el importe ya neto de «mi parte» y la tasa de hoy; solo cambia el signo al sumar. Las
   patas de liquidación con importe positivo viven en categorías de ingreso y no entran en un presupuesto.
6. **Fuera de esta pieza:** la unión entre ingreso y gasto, la subcategoría «Devolución de gasto» y cualquier pantalla nueva.
