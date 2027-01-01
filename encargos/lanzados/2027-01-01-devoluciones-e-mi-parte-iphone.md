# Mostrar «Mi parte» en los gastos con devoluciones del iPhone
---
card: YAL-927
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-bandeja-iphone
toca: Yala/App/Views/Records/TransactionDetailSheet.swift, Yala/App/Views/Records/Devoluciones/MiParteGastoView.swift, Yala/App/Views/Records/Components/RecordRowView.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/Utils/L10n+UXAudit22Decidido02B.swift, YalaTests/DevolucionesEMiParte/, Yala/Utils/L10n+DevolucionesEMiParteIphone.swift, tickets/backlog/2026-12-30-devoluciones-e-mi-parte-iphone.md, tickets/done/2026-12-30-devoluciones-e-mi-parte-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 10 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-bandeja-iphone` («Marcar devoluciones al revisar ingresos de la Bandeja en el iPhone»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 8. En el detalle de un gasto que tiene devoluciones, muestra el indicador «Mi parte»: el total pagado, lo devuelto y lo que te queda a ti. Usa como molde `groupBreakdown`. Tocar lo devuelto abre la lista de devoluciones, como en la maqueta E.
2. Desde la devolución se puede quitar de ese gasto («Quitar de este gasto»): queda como ingreso en «Reembolsos» y el saldo no cambia.
3. En `RecordRowView.swift`, el gasto muestra «Mi parte S/ …» y la devolución muestra «Devolución de gasto • <nombre del gasto>».
4. La opción actual «Mi parte» del menú «···» de Nuevo registro pasa a llamarse «Calcular mi parte», como en la web, sin cambiar lo que hace.
5. Un gasto sin devoluciones se ve igual que hoy.

## Reglas comunes

- Textos en los 16 idiomas, en un archivo nuevo y propio `Yala/Resources/<idioma>.lproj/DevolucionesEMiParteIphone.strings` y su acceso `Yala/Utils/L10n+DevolucionesEMiParteIphone.swift`, con el patrón de `Cuotas24.strings`. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEMiParte/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-mi-parte-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-mi-parte-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión no debería necesitar SQL ni cambios en el gateway. Si aun así toca el gateway o SQL de Supabase, anótalo en «Despliegue» del PR y en el cierre: el despliegue o el SQL se le pasa a Dan después del merge.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad4-importar-columnas, paridad4-registros. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- No agregues al gasto un menú nuevo ni acciones para añadir devoluciones desde el gasto.

## Cómo se sabe que está bien

Con S/ 100 y devoluciones por S/ 85, el detalle muestra total S/ 100, devuelto S/ 85 y «Mi parte» S/ 15; quitar una devolución recalcula sin cambiar saldos. Un gasto sin devoluciones no cambia. Pruebas y capturas en claro, oscuro y con texto grande.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-bandeja-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-927` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno). Se discuten en el PR. Ninguna es vital.

**D1 · ¿De dónde sale la cifra?** → Las reglas que ya usan Estadísticas y Panel (`BolsaDelGastoLogic`, `refundInExpenseCurrency`). La pantalla no calcula por su cuenta.

**D2 · ¿Cómo se entera la fila?** → Solo una fila con unión (`refundBagID`) consulta la suya. Un gasto sin unión pinta el mismo código que hoy, y vale en todas las pantallas que usan la fila.

**D3 · ¿Dónde va la tarjeta?** → Entre el importe y los detalles, como en la maqueta: a media altura se ve sin desplazar.

**D4 · ¿«Quitar de este gasto» pregunta?** → Sí. Cambia la categoría de un registro; la pregunta dice que queda en «Reembolsos» y que el saldo no cambia. La maqueta no preguntaba.

**D5 · ¿Qué dice el detalle de una devolución?** → Tipo «Devolución» y categoría «Devolución de gasto», como la maqueta. Sin necesidad ni «Recurrente».

**D6 · Devolución cuyo gasto aún no llegó por la nube** → Se ve como hoy. No se inventa un nombre.

**D7 · Navegar entre gasto y devolución** → En los dos sentidos. La devolución abierta desde su gasto nombra el gasto sin abrirlo otra vez, para no apilar hojas sin fin.

**D8 · «Calcular mi parte»** → Reusa el título que ya tiene la calculadora (`split.title`), traducido en los 16 idiomas.

**D9 · Mes en la nota** → Entre paréntesis, «(diciembre de 2026)»: en varios idiomas el mes se declina.
