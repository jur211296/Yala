# Calcular igual «Mi parte» en la web y en el servidor
---
card: YAL-922
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/devoluciones-e-calculo-iphone
toca: shared-core/src/data.ts, shared-core/src/egress.ts, shared-core/src/logic/types.ts, shared-core/src/logic/groups.ts, shared-core/src/logic/devoluciones.ts, shared-core/src/logic/stats.ts, shared-core/src/logic/summary.ts, shared-core/src/logic/budgets.ts, shared-core/src/toolCore.ts, shared-core/src/webCore.ts, webapp/src/worker/lecturas/registros.ts, mcp/test/devoluciones-e-calculo/, webapp/test/devoluciones-e-calculo/, tickets/backlog/2026-12-30-devoluciones-e-calculo-web.md, tickets/done/2026-12-30-devoluciones-e-calculo-web.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 5 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-calculo-iphone` («Calcular «Mi parte» de un gasto con devoluciones en el iPhone»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 3. Porta al núcleo compartido el cálculo de «Mi parte» del iPhone, ampliando `groupAdjustment` de `shared-core/src/logic/groups.ts`, con `stats.ts`, `summary.ts`, `budgets.ts` y `toolCore.ts`.
2. Lee `refund_bag_id` en `shared-core/src/data.ts` y sus tipos, respetando la lista cerrada de `egress.ts`. Busca las devoluciones de todo el historial, no solo del período visible.
3. Si el SQL todavía no está aplicado, la lectura debe seguir funcionando con los datos actuales.
4. Revisa las lecturas de `webapp/src/worker/lecturas/` (Panel, Estadísticas, presupuestos, categorías) y corrige las que no pasen por el ajuste compartido. Si hace falta un archivo adicional imprescindible, limítate a ese y explícalo en el PR.
5. Los saldos no leen la unión.

## Reglas comunes

- Si agregas textos visibles, van en los 16 idiomas. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `webapp/test/devoluciones-e-calculo/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-calculo-web.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-calculo-web.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Cambia `shared-core/`, que usan el gateway, el conector `mcp/` y la web. Anota en «Despliegue» del PR y en el cierre los despliegues de gateway, conector y web: se le pasan a Dan después del merge, después del SQL de la unión.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: arreglo-pr-1798-conflicto-1. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.

## Cómo se sabe que está bien

Los mismos casos numéricos de la sesión del cálculo del iPhone dan las mismas cifras en TypeScript, en la web y en las herramientas del conector; un gasto sin devoluciones conserva las cifras anteriores.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-calculo-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-922` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> D1 la contestó el bot dueño a una consulta. Las demás se resolvieron en la sesión y se discuten en el PR.

**D1 · ¿Se arreglan también las lecturas de la web que no pasan por el ajuste compartido?** → Sí, todas en este PR.
Por qué: el iPhone ya cuenta «mi parte» en la ficha de la cuenta y en el Flujo de caja, y la web tiene paridad completa. Alternativa descartada: dejarlas para otra sesión, que daría dos cifras del mismo gasto.

**D2 · ¿Cómo se encuentran las devoluciones de otro mes?** → Primero las uniones enteras por `refund_bag_id`, después las filas hermanas de los gastos de grupo.
Por qué: una devolución puede traer un gasto de grupo que no estaba en la lectura. Alternativa descartada: leer todo el historial siempre, más lento para quien no tiene devoluciones.

**D3 · ¿Qué pasa si la nube aún no tiene la columna?** → Es opcional: se repite la lectura sin ella y no se busca ninguna unión.
Por qué: la web puede publicarse antes o después del SQL. Alternativa descartada: exigir el orden del despliegue.

**D4 · ¿Con qué cambio se convierte una devolución en otra moneda?** → Con el del día en que llegó; esas tasas solo se piden si hacen falta.
Por qué: es la regla del iPhone. Alternativa descartada: el cambio del día del gasto.

**D5 · ¿Qué se hace con lo de grupos apagado en Estadísticas?** → La unión se lee entera igual.
Por qué: si no, la devolución de un gasto de grupo restaría sola en su mes. Alternativa descartada: dejarla suelta, que no es lo que hace el iPhone.

**D6 · ¿Se regenera el golden del conector?** → No: se cambia solo la columna pedida en las direcciones.
Por qué: así el diff prueba que ninguna respuesta cambió.
