# Conservar las devoluciones al editar, eliminar y exportar registros
---
card: YAL-928
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-mi-parte-iphone
toca: Yala/App/Services/RecordPendingDeletion.swift, Yala/App/Services/RecordBulkEditUndo.swift, Yala/App/Views/Records/BulkEditSheet.swift, Yala/Utils/TransactionsExportService.swift, Yala/Utils/TransactionCSVImportService.swift, Yala/Services/AccountRemovalService.swift, Yala/Services/OrphanedRecordsService.swift, Yala/Services/DevolucionesService.swift, Yala/App/Views/Records/TransactionDetailSheet.swift, YalaTests/DevolucionesEEdicion/, Yala/Utils/L10n+DevolucionesEEditarEliminarIphone.swift, tickets/backlog/2026-12-30-devoluciones-e-editar-eliminar-iphone.md, tickets/done/2026-12-30-devoluciones-e-editar-eliminar-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 11 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-mi-parte-iphone` («Mostrar «Mi parte» en los gastos con devoluciones del iPhone»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

## Diseño

Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas). Usa **Mobbin** como referencia y cita las referencias en el PR. La fuente de verdad es la **maqueta E** de `docs/propuestas/2026-12-30-devoluciones-de-gasto/` (`index.html`, `propuesta-e.js`, capturas `e1` a `e10`) y el artifact https://claude.ai/artifact/EfMbN5DDncrDLMPZbifAB7. Las propuestas A, B y C de esa misma carpeta están descartadas.

## Qué se pide

1. Pieza 9. Eliminar un gasto con devoluciones pregunta, como en la maqueta E: eliminar solo el gasto (sus devoluciones quedan como ingreso en «Reembolsos») o eliminar todo. Eliminar una devolución devuelve ese monto al gasto. Deshacer restaura lo eliminado.
2. La edición múltiple y su deshacer respetan la unión; si cambia la categoría del gasto, sus devoluciones la siguen.
3. La exportación y la importación CSV conservan la unión sin duplicar dinero; los archivos anteriores se siguen importando.
4. Eliminar una cuenta y limpiar registros huérfanos no borra dinero ni deja saldos incorrectos. Una unión cuyo gasto aún no llegó por la nube se conserva.

## Reglas comunes

- Textos en los 16 idiomas, en un archivo nuevo y propio `Yala/Resources/<idioma>.lproj/DevolucionesEEditarEliminarIphone.strings` y su acceso `Yala/Utils/L10n+DevolucionesEEditarEliminarIphone.swift`, con el patrón de `Cuotas24.strings`. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEEdicion/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-editar-eliminar-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-editar-eliminar-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión no debería necesitar SQL ni cambios en el gateway. Si aun así toca el gateway o SQL de Supabase, anótalo en «Despliegue» del PR y en el cierre: el despliegue o el SQL se le pasa a Dan después del merge.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad4-registros. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- Los grupos y su forma de repartir gastos.

## Cómo se sabe que está bien

Eliminar el gasto de las dos formas, eliminar una devolución, quitarla y deshacer dejan saldos y «Mi parte» correctos. Exportar e importar conserva la unión. Pruebas automáticas para cada caso.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-mi-parte-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-928` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno). Se discuten en el PR. Ninguna es vital.

- **D1 · ¿Qué pasa con las devoluciones mientras corre «Deshacer»?** → Con «Eliminar solo el gasto» pasan a «Reembolsos» en el acto; «Deshacer» las vuelve a unir con su categoría. Si esperaran, durante esos segundos restarían solas de la categoría del gasto.
- **D2 · ¿Dónde se pregunta?** → Donde se elimina un gasto a mano: menú de la fila, detalle, editor, Buscar y selección de varios. Con varios, solo si hay devoluciones que no están elegidas también.
- **D3 · ¿Y los borrados que no preguntan** (deshacer un guardado, una importación, un pago, «Esto leí», Apple Pay, eliminar una cuenta)? → Las devoluciones quedan como ingreso en «Reembolsos»: su dinero sí llegó.
- **D4 · Edición múltiple** → La categoría nueva llega a las devoluciones de los gastos elegidos. Una devolución elegida sin su gasto conserva la del gasto, y la hoja lo avisa.
- **D5 · CSV** → Una columna nueva al final, `refund_id`. Un archivo sin ella se importa como antes. Importar dos veces el mismo archivo no mezcla las dos copias en una misma unión.
- **D6 · Unión sin gasto a la vista** → Se conserva: el gasto puede estar por llegar de la nube. La limpieza de huérfanos no la toca.
- **D7 · Web** → Su exportación e importación no conocen `refund_id` todavía; queda anotado en el PR, fuera de esta sesión.
- **D8 · ¿Y si la app se cierra durante «Deshacer»?** → El gasto sigue ahí, como hoy, pero sus devoluciones se quedan en «Reembolsos». El saldo es correcto y se pueden volver a unir. Riesgo aceptado: guardar la unión en disco para una ventana de 5 segundos no compensa.
