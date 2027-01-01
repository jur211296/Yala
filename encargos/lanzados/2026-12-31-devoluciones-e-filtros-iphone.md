# Agregar filtros completos al buscador de gastos en el iPhone
---
card: YAL-924
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-buscador-iphone
toca: Yala/App/Views/Records/Devoluciones/ElegirGastoView.swift, Yala/App/Views/Records/Devoluciones/FiltrosElegirGastoView.swift, Yala/App/Logic/Devoluciones/ElegirGastoLogic.swift, Yala/App/Logic/Devoluciones/PeriodoElegirGastoLogic.swift, Yala/App/Views/Filters/FilterChipView.swift, Yala/App/Views/ExportWizard/FilterComponents.swift, Yala/App/Views/Records/RecordsFiltersView.swift, YalaTests/DevolucionesEFiltros/, Yala/Utils/L10n+DevolucionesEFiltrosIphone.swift, tickets/backlog/2026-12-30-devoluciones-e-filtros-iphone.md, tickets/done/2026-12-30-devoluciones-e-filtros-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 7 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-buscador-iphone` («Crear en el iPhone el buscador de gastos para devoluciones»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 5. Agrega al buscador filtros que se combinan con el texto y entre sí:
   - período: hoy, 7 días, 30 días, este mes, cualquier mes suelto y un rango entre dos fechas;
   - cuenta o tarjeta;
   - categoría y subcategoría;
   - necesidad;
   - monto: rango, mayor que, menor que y «Cerca de» (±10 %), como en la maqueta.
2. Usa todo lo que muestre la maqueta E. Los filtros activos quedan a la vista y se quitan con su X o con «Limpiar todo».
3. Reusa `FilterChipView.swift`, `FilterComponents.swift` (`AmountFilterView`) y `RecordsFiltersView.swift` sin cambiar lo que ya hacen en otras pantallas. El buscador tiene su propio estado.
4. Revisa cómo quedó el PR https://github.com/jur211296/Yala/pull/1804, que toca esos filtros, y conserva sus cambios.

## Reglas comunes

- Textos en los 16 idiomas, en un archivo nuevo y propio `Yala/Resources/<idioma>.lproj/DevolucionesEFiltrosIphone.strings` y su acceso `Yala/Utils/L10n+DevolucionesEFiltrosIphone.swift`, con el patrón de `Cuotas24.strings`. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEFiltros/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-filtros-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-filtros-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión no debería necesitar SQL ni cambios en el gateway. Si aun así toca el gateway o SQL de Supabase, anótalo en «Despliegue» del PR y en el cierre: el despliegue o el SQL se le pasa a Dan después del merge.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad4-registros, arreglo-pr-1804-conflicto-1. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- Los filtros guardados de Registros y del Panel.

## Cómo se sabe que está bien

«delivery» con octubre y «Cerca de S/ 100.00» encuentra el gasto de octubre. Abrir, filtrar y cerrar no cambia los filtros de Registros ni del Panel y no guarda nada. Pruebas de combinaciones y capturas sin textos encimados.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-buscador-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-924` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Ninguna es vital. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: la lógica de los filtros, una hoja y las fichas del buscador.

**D2 · ¿Sobre qué se construye?** → Sobre la rama del buscador (PR 1851), que aún no está en `2.4`. En el rebase final queda solo lo de esta sesión.

**D3 · ¿Se aplican al tocar o con «Aplicar»?** → Al tocar, con «Ver 12 gastos» al pie, como la maqueta. Alternativa descartada: «Aplicar», como en Registros, porque aquí no hay nada que guardar.

**D4 · ¿Sirve `AmountFilterView` tal cual?** → No: no tiene «Cerca de», cinco opciones no caben en su selector, y un campo vacío lo toma como 0. Se reusan sus nombres y su lectura de montos (`AmountFilterTextLogic`), y las opciones van en fichas, como la maqueta.

**D5 · ¿En qué moneda se compara el monto?** → En la del registro, y solo los gastos de esa moneda: la regla de toda la app. Es la del ingreso; con gastos en varias, se elige en la hoja. Alternativa descartada: convertir, porque los gastos viejos pueden no tener el importe convertido.

**D6 · ¿Qué opciones se ofrecen?** → Las que tienen algún gasto, también cuentas archivadas. Una tarjeta con varias monedas sale una vez.

**D7 · La maqueta nombra además Etiquetas, Moneda, Nota y «Ocultar».** → Entran Etiquetas y Moneda, si hay. Nota ya la busca el campo de texto. «Ocultar» queda fuera: se busca un gasto concreto y duplicaría cada filtro. Se dice en el cierre.

**D8 · ¿Categoría y subcategoría?** → Elegir una categoría la toma entera, también lo que no tiene subcategoría; debajo salen sus subcategorías para quedarse con algunas.
