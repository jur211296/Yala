# Permitir que la web guarde las devoluciones de un gasto
---
card: YAL-929
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/devoluciones-e-editar-eliminar-iphone
toca: webapp/supabase/web9_30_devoluciones_de_gasto.sql, webapp/supabase/web9_30_devoluciones_de_gasto_rollback.sql, webapp/src/worker/escrituraMovimientos.ts, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/escrituraVarios.ts, webapp/src/worker/escrituraPersonal.ts, webapp/src/worker/rutasEscritura.ts, webapp/test/devoluciones-e-web-sql/, tickets/backlog/2026-12-30-devoluciones-e-web-sql.md, tickets/done/2026-12-30-devoluciones-e-web-sql.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 12 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-editar-eliminar-iphone` («Conservar las devoluciones al editar, eliminar y exportar registros»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Prepara la escritura de la web para las piezas 10 y 11. Revisa las funciones actuales de escritura personal de la web (`web_personal_check_tx`, `web_upsert_tx_item`, `web_delete_tx_item` y las de la Bandeja) en su versión más reciente.
2. Escribe un SQL propio con rollback para crear, editar, quitar y eliminar devoluciones enlazadas en la web, también al aprobar un ingreso de la Bandeja, cambiar la categoría del gasto y editar varios. Las operaciones sobre varios registros son atómicas. El nombre previsto es `web9_30_devoluciones_de_gasto.sql`: al arrancar, comprueba `origin/2.4`, los PR abiertos y la cola, y usa un número libre sin chocar con otra sesión.
3. Conecta la escritura del Worker de la web con esas funciones: enlazar, quitar, eliminar solo el gasto o todo, y seguir el cambio de categoría. Sin el SQL aplicado, la web sigue funcionando y solo esta función responde que aún no está activada.
4. Molde de pruebas: `webapp/test/paridad3-pagos-cuotas/sql/`, con base temporal y llamadas reales al Worker.

## Reglas comunes

- Si agregas textos visibles, van en los 16 idiomas. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `webapp/test/devoluciones-e-web-sql/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-web-sql.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-web-sql.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Toca SQL de Supabase y el Worker de la web. Después del merge, el SQL se le pasa a Dan, que lo aplica después del SQL de la unión y del gateway. La web sale a producción con la 2.4. Anótalo en «Despliegue» del PR y en el cierre.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad3-bandeja, paridad3-personas-grupos, paridad3-cuotas-compras. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- Las pantallas de la web: son las siguientes sesiones.

## Cómo se sabe que está bien

En una base local, la web crea, edita, quita y elimina devoluciones con las mismas reglas del iPhone; no puede tocar registros de otra persona; sin el SQL, el resto de la web funciona; el rollback funciona.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-editar-eliminar-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-929` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

---

## Paso 0 — decisiones

> Resueltas por la sesión en modo semi: ninguna es vital. Se discuten en el PR.

**D1 · ¿Qué número lleva el SQL?** → `web9_35`. El `web9_30` previsto ya es `paridad_sin_cuenta`; 31 y 32 están en PR abiertos, 33 y
34 en la base. Ninguna rama ni encargo nombra el 35.

**D2 · ¿Se copian las funciones de escritura o se cambia una pieza común?** → Se redefine `web_personal_apply`, el núcleo por el que pasan
casi todas las escrituras de la web, con un paso más para los registros con unión, y `web_personal_check_tx`, para que nadie escriba la
unión a mano. Por qué: así eliminar un gasto, cambiarle la categoría o pasarlo a ingreso suelta o lleva sus devoluciones también desde los
caminos que no se tocan aquí (cuentas, pagos, conciliador), y en la misma transacción. Alternativa descartada: redefinir una a una las
funciones que editan y borran; son seis copias que se separarían. El SQL se niega si las dos no son las de web6_01, y la marcha atrás las deja
idénticas.

**D3 · ¿Qué hace la web si se elimina un gasto sin decir qué pasa con sus devoluciones?** → Pasan a «Reembolsos», como los borrados del
iPhone que no preguntan. Con `devoluciones: "eliminar"` se van también; con `"soltar"`, se exige el SQL.

**D4 · ¿Cómo se pide la unión?** → Con `devolucion_de` en crear, editar y aprobar; `null` al editar la quita. Por qué: el registro y su unión
se guardan a la vez, sin una segunda petición que pueda fallar.

**D5 · ¿Qué gastos valen?** → Los corrientes, como en el iPhone: ni transferencias, ni ajustes, ni grupos, ni préstamos, ni cobros de una
venta «Me están devolviendo». Un ingreso aprobado desde un pago de grupo tampoco: desde la base no se sabe si era un préstamo.

**D6 · ¿Hace falta el trabajo de la sesión anterior (#1859)?** → No para construir: es Swift y sigue en auto-merge. Se leyeron sus reglas.

**D7 · La checklist no disparó ningún ítem. ¿Hay revisión?** → Sí, una independiente, porque cambia el núcleo con el que la web escribe dinero.
Encontró un fallo serio: con dos pestañas a la vez, una devolución ya eliminada podía volver. Arreglado y con prueba.
