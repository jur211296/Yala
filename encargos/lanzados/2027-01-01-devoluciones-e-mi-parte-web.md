# Mostrar «Mi parte» de los gastos con devoluciones en la web
---
card: YAL-931
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-ingreso-web
toca: webapp/src/client/app/Registros.tsx, webapp/src/client/app/FilaRegistro.tsx, webapp/src/client/app/registros/MenuDeFila.tsx, webapp/src/client/app/registros/EditarVarios.tsx, webapp/src/client/app/registros/acciones.ts, webapp/src/client/app/registros/MiParteGasto.tsx, webapp/src/client/app/registros/exportar.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/escrituraMovimientos.ts, webapp/src/client/i18n/areas/devoluciones-e-detalle.ts, webapp/test/devoluciones-e-mi-parte-web/, tickets/backlog/2026-12-30-devoluciones-e-mi-parte-web.md, tickets/done/2026-12-30-devoluciones-e-mi-parte-web.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 14 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-ingreso-web` («Marcar devoluciones de gastos desde un ingreso en la web»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 11. En el detalle del gasto de la web, muestra «Mi parte» con el total, lo devuelto y lo que te queda, y la lista de devoluciones. En la lista de registros, el gasto muestra «Mi parte» y la devolución muestra el nombre del gasto.
2. Permite quitar una devolución desde la propia devolución, eliminar el gasto solo o con sus devoluciones, y eliminar una devolución, con las mismas reglas del iPhone. La edición múltiple y el deshacer conservan la unión.
3. La exportación de la web conserva o refleja la unión igual que el iPhone.
4. Comprueba la paridad final de cifras entre iPhone y web en categorías, presupuestos, Estadísticas y Panel, y corrige lo que falte en estas lecturas.

## Reglas comunes

- Textos nuevos en los 16 idiomas, en el archivo propio de `webapp/src/client/i18n/areas/` declarado. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `webapp/test/devoluciones-e-mi-parte-web/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-mi-parte-web.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-mi-parte-web.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Si cambias SQL, el gateway o el conector, anótalo: el despliegue o el SQL se le pasa a Dan después del merge. La web sale a producción con la 2.4.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad3-panel-cifra, arreglo-pr-1804-conflicto-1, paridad3-cuotas-compras. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- No agregues al gasto un menú para añadir devoluciones desde el gasto.

## Cómo se sabe que está bien

Con S/ 100 pagados y S/ 85 devueltos, la web muestra total, devuelto y «Mi parte» S/ 15, y todas sus cifras coinciden con el iPhone. Quitar y eliminar dejan los saldos correctos. Pruebas y capturas en escritorio y celular.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-ingreso-web`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-931` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en la sesión (lanzada, semi): ninguna es vital. Se discuten en el PR.

**D1 · ¿Dónde se calcula «Mi parte» de la fila y del detalle?** → En el Worker, con el mismo ajuste que Estadísticas (`loadGroupAdjustment(...).refundsOnly`), en `lecturas/uniones.ts` (nuevo). Alternativa descartada: calcularlo en la página, que no tiene las devoluciones de otros meses ni las tasas.

**D2 · ¿Qué filas llevan la marca?** → Todas las que arma `buscar_movimientos` para la web: Registros, ⌘K, repetidos, últimos registros y la ficha de una cuenta. Así un registro se ve igual en todas.

**D3 · Un gasto de grupo con devoluciones** → Se ve como siempre, igual que en el iPhone: su «Mi parte» es la del grupo. Su devolución sí nombra el gasto.

**D4 · ¿Cómo se abre la lista de devoluciones?** → Dentro del propio detalle, con «volver», tanto en el panel de escritorio como en la hoja del celular. Alternativa descartada: otra hoja encima, que en escritorio taparía la lista de Registros. Cada devolución abre su detalle y desde ahí «Del gasto» vuelve.

**D5 · «Eliminar también las devoluciones» con los 5 s de «Deshacer»** → La página esconde también esas devoluciones mientras espera y manda la elección a la nube al vencer. Deshacer es no mandar: la unión nunca se tocó.

**D6 · ¿Y si no se puede saber cuántas devoluciones hay?** → Si la nube no tiene web9_35, se elimina como hoy. Si falló la conexión, se dice y no se elimina: nadie debe perder la pregunta por un corte.

**D7 · «Quitar repetidos»** → No pregunta; sus devoluciones pasan a «Reembolsos», como en el iPhone.

**D8 · Exportar** → Columna `refund_id` al final, con su casilla «Devolución de un gasto», igual que el iPhone (#1859). Importar desde la web no la lee todavía: el encargo pide la exportación; queda anotado.

**D9 · ¿Tocar lo que está fuera del `toca:`?** → Lo imprescindible: la lectura nueva, `csv.ts` y `HojaExportar.tsx` (columna), `useBorrado.ts`, `api.ts`, `Elegir.tsx` y `Busqueda.tsx` (la pregunta al eliminar), `registro.ts` y las lecturas de cuentas. Se declara en el PR.
