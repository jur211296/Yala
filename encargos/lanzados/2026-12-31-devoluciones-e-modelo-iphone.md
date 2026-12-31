# Guardar y sincronizar las devoluciones en el iPhone
---
card: YAL-920
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/devoluciones-e-nube
toca: Yala/Models/TransactionItem.swift, Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/AccountLinkReemit.swift, Cloudkit Schemas/yala-development.ckdb, Cloudkit Schemas/yala-production.ckdb, Cloudkit Schemas/yala_dev-development.ckdb, Cloudkit Schemas/yala_dev-production.ckdb, YalaTests/DevolucionesEModelo/, tickets/backlog/2026-12-30-devoluciones-e-modelo-iphone.md, tickets/done/2026-12-30-devoluciones-e-modelo-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 3 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-nube` («Guardar en la nube la unión entre gastos y devoluciones»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Segunda mitad de la pieza 1. Añade a `TransactionItem.swift` el campo opcional `refundBagID`, siguiendo el patrón de `transferPairID` y el contrato de la sesión anterior (`tx_items.refund_bag_id`). No enlaces por `syncID`, porque puede faltar en iCloud, y no reuses `metaRef`.
2. Sincronízalo por Modo Nube y por iCloud, con la versión del manifiesto que dejó la sesión anterior. Molde: el commit de sincronización v19 de las cuotas (a0cae3485).
3. Si la app se instala antes de que el backend conozca la columna, no debe perder el valor local ni rechazar registros: reemite cuando suba la versión.
4. Anota como paso de la release subir el esquema de iCloud a producción.

## Reglas comunes

- Si agregas textos visibles, van en los 16 idiomas. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEModelo/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-modelo-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-modelo-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión depende del SQL de Supabase y del gateway de la sesión «Guardar en la nube la unión entre gastos y devoluciones». Si cambias el gateway o necesitas SQL adicional, anótalo: el despliegue o el SQL se le pasa a Dan después del merge. Recuerda en el cierre la subida del esquema de iCloud como paso de la release.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- No añadas pantallas ni cambies cálculos todavía.

## Cómo se sabe que está bien

La unión sobrevive a guardar, sincronizar entre dos dispositivos, migrar y editar desde un cliente anterior; un registro antiguo sin el campo carga igual. Las pruebas nuevas y las de paridad del esquema de CloudKit pasan.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-nube`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-920` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas por la sesión en modo semi: ninguna es vital. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: un campo opcional, su sincronización y sus pruebas.

**D2 · ¿De dónde parto?** → De `origin/2.4` más los dos commits de `encargo/2026-12-31-devoluciones-e-nube` (#1843), que aún
no estaba mergeado. En el rebase final queda solo lo que falte.

**D3 · ¿Qué versión del manifiesto habla la app?** → La 20, la que dejó esa sesión. No se vuelve a subir.

**D4 · ¿Edito los `.ckdb` de Production?** → No, aunque estén en el `toca:`. Son una copia de lo que Production tiene de
verdad y nadie ha desplegado el campo. Va en los dos de desarrollo y en `pendingProductionDeploy`, que frena la subida a
TestFlight hasta que Dan lo despliegue.
Alternativa descartada: escribirlo ya en los cuatro; apagaría ese freno y una build podría perder registros en iCloud.

**D5 · ¿Ficheros fuera del `toca:`?** → Tres pruebas de `YalaTests/CloudSync/` (paridad de iCloud, paridad del manifiesto y
versión del cliente). Las tres fallan a propósito si la app aprende una columna y nadie las actualiza.

**D6 · ¿`refundBagID` cambia cómo se guarda la fecha de creación (`created_at`)?** → No. Ese recorte es para lo que la app
apunta sola y puede tener copias; una devolución la crea la persona.
