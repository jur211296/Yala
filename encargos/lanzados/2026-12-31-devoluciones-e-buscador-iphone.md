# Crear en el iPhone el buscador de gastos para devoluciones
---
card: YAL-923
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-calculo-web
toca: Yala/App/Views/Records/Devoluciones/ElegirGastoView.swift, Yala/App/Logic/Devoluciones/ElegirGastoLogic.swift, Yala/App/Logic/RecordsListSearchLogic.swift, Yala/App/Views/Records/Components/RecordRowView.swift, YalaTests/DevolucionesEBuscador/, Yala/Utils/L10n+DevolucionesEBuscadorIphone.swift, tickets/backlog/2026-12-30-devoluciones-e-buscador-iphone.md, tickets/done/2026-12-30-devoluciones-e-buscador-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 6 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-calculo-web` («Calcular igual «Mi parte» en la web y en el servidor»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 4. Crea el buscador a pantalla completa `Yala/App/Views/Records/Devoluciones/ElegirGastoView.swift` y su lógica `Yala/App/Logic/Devoluciones/ElegirGastoLogic.swift`. Tiene que ser un buscador completo, no uno básico.
2. Muestra todo el historial por mes y día, cargando por tramos como `GlobalSearchView.swift`. Busca por nombre, nota y monto con `RecordsListSearchLogic.swift`, y usa `RecordRowView.swift`. Debe encontrar un registro de hoy o de hace meses.
3. Sin texto ni filtros, arriba salen hasta 3 gastos recientes de ese monto o más, sin marcar ninguno.
4. Un toque elige el gasto y devuelve la selección a quien abrió el buscador. No guarda nada. Añade el estado sin resultados y prepara el lugar de los filtros, que hace la siguiente sesión.
5. No ofrece transferencias, préstamos, gastos de grupo ni ajustes de saldo.
6. Revisa cómo quedaron los filtros y la búsqueda del PR https://github.com/jur211296/Yala/pull/1804 y respeta lo que ya haya entrado.

## Reglas comunes

- Textos en los 16 idiomas, en un archivo nuevo y propio `Yala/Resources/<idioma>.lproj/DevolucionesEBuscadorIphone.strings` y su acceso `Yala/Utils/L10n+DevolucionesEBuscadorIphone.swift`, con el patrón de `Cuotas24.strings`. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEBuscador/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-buscador-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-buscador-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión no debería necesitar SQL ni cambios en el gateway. Si aun así toca el gateway o SQL de Supabase, anótalo en «Despliegue» del PR y en el cierre: el despliegue o el SQL se le pasa a Dan después del merge.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad4-registros, arreglo-pr-1804-conflicto-1. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- No cambies el comportamiento de Buscar ni de Registros.

## Cómo se sabe que está bien

Las pruebas encuentran gastos de hoy y de meses anteriores por nombre, nota y monto, excluyen los registros que no corresponden y no guardan nada. Capturas del buscador, con y sin resultados, en claro y oscuro, sin textos encimados.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-calculo-web`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-923` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Traer los commits de las sesiones 3 a 5 (PR 1846-1848, en cola)?** → No; esta rama nace de `origin/2.4`. Se mergearon antes de cerrar y la rama se adelantó: lo que se ofrece coincide con lo que acepta `DevolucionesService`.
Por qué: el buscador solo lee gastos y devuelve uno; no usa `refundBagID` ni el cálculo. Descartado: apilar y cargar con sus rojos.

**D2 · ¿Qué se ofrece?** → Registros con importe negativo que la app cuenta como gasto, sin tipo de ajuste, sin par de transferencia, sin ningún dato de grupo y fuera de la cuenta de sistema «Grupos».
Por qué: un préstamo con una persona es un pago de grupo. La cuota de un préstamo del banco sí sale: es un gasto corriente que alguien puede devolverte a medias. Una devolución (positiva) no sale.

**D3 · ¿Cómo busca?** → Cada palabra tiene que aparecer en nombre/nota, categoría, subcategoría, cuenta, necesidad, etiqueta o monto, con la regla de `RecordsListSearchLogic` sin cambiarla. «delivery visa» encuentra, como en la maqueta.
Descartado: cambiar `RecordsListSearchLogic`, que mueve también Buscar.

**D4 · ¿Qué es «reciente» en las sugerencias?** → Últimos 30 días, como la maqueta; nunca con fecha futura. En otra moneda se compara por el importe en la moneda principal; si no está guardado, se convierte al abrir, solo en lo reciente.

**D5 · ¿`RecordRowView`?** → Se usa tal cual. Otra rama lo tiene declarado y aquí no hace falta tocarlo.

**D6 · ¿Cómo se ve sin botón que lo abra?** → El botón llega en la sesión 8. Aquí se prueba por lógica y se captura con un gancho temporal que no se commitea.
