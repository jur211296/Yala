# Guardar en la nube la unión entre gastos y devoluciones
---
card: YAL-919
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/devoluciones-e-presupuesto
toca: qa/cloud/devoluciones_2_4_refund_bag.sql, qa/cloud/devoluciones_2_4_refund_bag_rollback.sql, capability_manifest.json, gateway/src/sync/manifest.ts, gateway/src/sync/canon.ts, supabase-staging.ddl, qa/cloud/README.md, gateway/test/devoluciones-e-nube/, tickets/backlog/2026-12-30-devoluciones-e-nube.md, tickets/done/2026-12-30-devoluciones-e-nube.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 2 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-presupuesto` («Corregir el presupuesto para que reste las devoluciones»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Primera mitad de la pieza 1 del ticket. Prepara en Supabase y en el gateway un solo campo nuevo, opcional, en `tx_items`: `refund_bag_id` (en Swift será `refundBagID`), con el mismo tipo y patrón que `transferPairID`/`transfer_pair_id`. El gasto y sus devoluciones lo comparten.
2. Escribe un SQL aditivo, idempotente y con rollback, siguiendo `qa/cloud/g44_01_budget_limit_rule.sql`. Incluye los permisos de lectura que necesiten el rol del conector y el de la web, sin ampliar permisos más allá de esta columna. Revísalo en una base local temporal, aplicando y revirtiendo.
3. Añade la columna a `capability_manifest.json` con la siguiente versión libre (hoy v19; la prevista es v20). Comprueba `origin/2.4`, los PR abiertos y la cola por si otra sesión ya usó esa versión. Ajusta el gateway solo si hace falta.
4. En el PR, deja escrito el contrato para las siguientes sesiones: nombre, tipo y versión de sincronización.
5. Comprueba que un cliente anterior sigue sincronizando sin la columna y que editar con él no borra el campo.

## Reglas comunes

- Si agregas textos visibles, van en los 16 idiomas. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `gateway/test/devoluciones-e-nube/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-nube.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-nube.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Toca SQL de Supabase y el manifiesto del gateway. Después del merge, el SQL y el despliegue del gateway se le pasan a Dan. Orden de despliegue: SQL, gateway, app y web. Anótalo en «Despliegue» del PR y en el cierre.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- No cambies el modelo del iPhone ni la web: son otras sesiones.

## Cómo se sabe que está bien

El SQL se aplica y se revierte en una base local; las pruebas del manifiesto del gateway pasan; un cliente de la versión anterior y uno de la nueva sincronizan con el mismo Merkle, y editar desde el anterior conserva la unión.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-presupuesto`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-919` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas por la sesión en modo semi: ninguna es vital. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: una columna, su SQL y sus pruebas.
Por qué: el gateway deriva todo del manifiesto y no necesita código.

**D2 · ¿Qué versión del manifiesto?** → La 20.
Por qué: `origin/2.4`, los siete PR abiertos y todas las ramas del remoto siguen en la 19; ningún encargo pendiente la nombra.

**D3 · ¿Qué hago con las pruebas del iPhone que exigen que la app hable la misma versión que el manifiesto?** → Una lista
corta y temporal, `ManifestAheadOfThisBuild`, con la columna que el servidor ya trae y la app todavía no.
Por qué: sin ella el CI queda en rojo, y el modelo del iPhone es de la sesión 3. La app declara la v19, así que no cambia.
Alternativa descartada: enseñar ya la columna a la app; invade la sesión siguiente. Son dos ficheros de `YalaTests` fuera del
`toca:` que ningún PR abierto toca.

**D4 · ¿Permisos nuevos para el conector y la web?** → No hacen falta: heredan la lectura de la tabla. El SQL lo comprueba y,
si faltara, da SELECT solo de esta columna.
Alternativa descartada: un `grant` de tabla; daría más de lo pedido.

**D5 · ¿Índice en la columna?** → No.
Por qué: nadie filtra por ella en el servidor todavía; quien lo haga, lo mide y lo añade.

**D6 · ¿Uso los commits de la sesión anterior?** → No: arregla los presupuestos y aquí no se usa nada suyo.
