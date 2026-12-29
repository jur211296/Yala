Yala
# Arreglar «Deshacer importación» con fechas recortadas y Grupos que no carga en la web
---
card: YAL-834
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/Services/ImportUndoService.swift, Yala/Services/CloudSync/EntityApplyMap.swift, YalaTests/DeshacerImportacionNube/, webapp/supabase/web9_05_grupos_lectura_web.sql, webapp/supabase/web9_05_grupos_lectura_web_rollback.sql, webapp/test/grupos-lectura-web/, gateway/src/web/groupsReader.ts, gateway/test/gruposLecturaWeb/, tickets/backlog/deshacer-importacion-no-encuentra-lo-que-ya-paso-por-la-nube.md, tickets/done/deshacer-importacion-no-encuentra-lo-que-ya-paso-por-la-nube.md, tickets/backlog/2026-12-29-web-grupos-staging-503.md, tickets/done/2026-12-29-web-grupos-staging-503.md
---

## Contexto

Escrito el 2026-12-29 a las 13:30 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4.

Jürgen preguntó el 29-dic-2026 a las 13:18 (hora de Lima) si teníamos estos dos hallazgos y pidió encolarlos: «Deshacer importación: podría no borrar lo que ya se subió a la nube» y «Grupos: no cargó en la web de pruebas y aún no se sabe por qué». Van juntos en esta sesión.

Cards: la principal es YAL-834 («Deshacer importación» puede no encontrar los movimientos ya subidos a la nube). La de Grupos es YAL-836 («Hacer que Grupos cargue en Yala web»), relacionada con la principal. Al cerrar, cierra las dos con `tablero cerrar`.

### 1. «Deshacer importación» y la fecha recortada

Salió al arreglar la Live Activity que no se cerraba al unir o guardar un pendiente (YAL-833, PR #1771, ya en `origin/2.4`). Hallazgo h-304459bbb1 de la bandeja de Frank. Ticket: `tickets/backlog/deshacer-importacion-no-encuentra-lo-que-ya-paso-por-la-nube.md`. Leído en el código, sin reproducir.

Lo que dice el ticket: `ImportUndoService.performUndo` reconoce cada movimiento por su `createdAt` exacto. En Modo Nube, el cambio propio vuelve a bajar con esa fecha recortada a milisegundos y `TransactionItem` la aplica tal cual (`EntityApplyMap`, `Apply.dateReq(\.createdAt)`), así que ningún movimiento ya sincronizado coincidiría y deshacer no borraría nada. En el modo iCloud no pasa por ahí.

Leído en `origin/2.4` antes de escribir esto (pistas, no conclusiones):

- `Yala/Services/ImportUndoService.swift` (~255-270): busca los candidatos en la ventana `createdAt >= windowStart && createdAt <= windowEnd` y luego compara `createdAt` exacto, con fecha e importe o solo con el instante de creación.
- `Yala/Services/CloudSync/EntityApplyMap.swift`: el PR #1771 agregó `Apply.dateReqKeepingLocalPrecision` (línea ~144) y lo usa para `created_at` de `InboxDraft` (~327). El `created_at` de `TransactionItem` (~243) sigue con `Apply.dateReq(\.createdAt)`.
- El ticket propone como candidato usar `Apply.dateReqKeepingLocalPrecision` también en `TransactionItem`, y tolerar el milisegundo para los movimientos que ya perdieron la fecha exacta antes del arreglo o que bajaron en otro teléfono.

### 2. Grupos no carga en la web de staging

Ticket: `tickets/backlog/2026-12-29-web-grupos-staging-503.md`. En la web de staging, `GET /api/grupos` devolvió 503 `{"error":"grupos_no_disponible","motivo":"upstream"}` cuatro veces de cuatro, con las dos cuentas de prueba. Las otras lecturas probadas con la misma sesión responden bien.

Diagnóstico de Dan del 29-dic:

- El gateway, `WebGroupsReader.snapshot`, devuelve `{ok:false, error:"upstream"}`, y eso sale de `gateway/src/web/groupsReader.ts` cuando falla la lectura de `group_members` o alguna RPC `groups_pull_rows_*`.
- Verificado en staging: `yala_web` y `yala_mcp_reader` sí pueden leer `group_members` y ejecutar `groups_pull_rows_group_members` y `groups_pull_rows_split_shares`. NO pueden ejecutar `groups_pull_rows_split_groups`, `groups_pull_rows_split_expenses` ni `groups_pull_rows_split_settlements`.
- En producción esos permisos están igual, así que probablemente también falla. Inferido, sin probar.

Leído en `origin/2.4` antes de escribir esto (pistas, no conclusiones): `webapp/supabase/web3_01_grupos_lectura.sql` dio EXECUTE de las cinco `groups_pull_rows_*` a `yala_mcp_reader`, y su comentario (líneas ~52-53) avisa de que si una migración futura hace DROP + CREATE de una de ellas, pierde ese EXECUTE y Grupos de la web responde 503. En `qa/cloud/`, `g14_01`, `g37_01` (split_groups), `g29_01`, `g43_01` y `prestamos_2_4_loan_columns` (split_expenses y split_settlements) hacen DROP + CREATE y vuelven a dar EXECUTE solo a `authenticated`. `group_members` y `split_shares` solo se redefinen con CREATE OR REPLACE.

## Qué se pide

1. **«Deshacer importación».** Reprodúcelo primero con un test que use el motor de sincronización real: importar, subir, bajar el eco y deshacer. Encuentra la causa raíz y corrígela, también para los movimientos que ya perdieron la fecha exacta. Comprueba que no borra movimientos ajenos nacidos casi a la vez dentro de la ventana del import. Los tests nuevos van en `YalaTests/DeshacerImportacionNube/`.
2. **Grupos en la web.** Confirma la causa raíz leyendo el código del lector (`gateway/src/web/groupsReader.ts`) y las migraciones, sin adivinar. Si el arreglo es SQL: un archivo nuevo `webapp/supabase/web9_05_grupos_lectura_web.sql` con su rollback `webapp/supabase/web9_05_grupos_lectura_web_rollback.sql` y su prueba en `webapp/test/grupos-lectura-web/`. Antes de escribirlo, confirma que ese nombre sigue libre en `origin/2.4` y en los PR abiertos (web9_01 a web9_04 ya están reservados); si está tomado, usa el siguiente libre. **No apliques el SQL** en staging ni en producción: lo aplica Dan después, cuando el PR ya esté en 2.4. Si hace falta cambiar `gateway/`, hazlo; el deploy del gateway lo hace Dan después, y lo dices en «Despliegue» del PR. Si puedes, deja una comprobación que evite que una migración futura vuelva a quitar estos permisos sin avisar.
3. **Tickets.** Al cerrar, mueve los dos tickets de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución.
4. **Pruebas en dispositivo.** Tienes permiso para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (nunca el iPhone personal de Jürgen). Tope: 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, sigue con un simulador. Compila una vez y corre las pruebas filtradas sin recompilar; la suite completa, una sola vez antes del PR.
5. **Entrega.** Arranca ya sobre la rama base `origin/2.4`. No esperes CI ni a otro PR. Si al abrir tu PR choca con archivos de otra rama, actualiza tu rama sobre la base una sola vez antes de abrirlo. Abre un solo PR hacia `2.4` con `Part of YAL-834` y `Part of YAL-836` en el cuerpo y actívale el auto-merge. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.
6. **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto, pregunta; no lo saltes ni lo asumas.
7. **Cierre.** El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», y la sesión termina con `/cerrar-total`. Al cerrar, apaga los simuladores que usó y borra el DerivedData de su worktree.

## Qué NO hay que tocar

El arreglo de las Live Activities del PR #1771, salvo lo que haga falta en `EntityApplyMap.swift` para los movimientos. El diseño de las pantallas de importar y de Grupos. Los permisos de escritura de Grupos y los del iPhone (`authenticated`). No apliques SQL en ninguna base ni despliegues el gateway ni la web.

## Cómo se sabe que está bien

Con los datos en la nube, importar, subir, bajar el eco y deshacer borra los movimientos importados y deja los demás, y hay un test que reproducía el fallo y ahora pasa. En la web de staging, cuando Dan aplique el SQL si hace falta, `GET /api/grupos` responde 200 con las dos cuentas de prueba y Grupos carga; la prueba del SQL lo comprueba en una base local, incluido el rollback. Los dos tickets quedan en `tickets/done/` y el PR a 2.4 queda abierto.

## Paso 0

- **¿Basta con conservar la fecha al bajar?** No: lo importado antes del arreglo ya la perdió. Se conserva y, además, se reconoce lo recortado por el milisegundo más la fecha o el importe. Ante la duda, el movimiento se queda.
- **¿La conservan todos los movimientos?** No. Las patas de Grupos, los ajustes, las transferencias y los intereses toman la de la nube, porque de dos copias cada teléfono elige por ella cuál se queda.
- **¿SQL o gateway para Grupos?** Solo SQL: el código del gateway está bien, faltan tres permisos. No hay que desplegar nada.
- **¿Cómo evitar que se repita?** Una prueba que corre en cada PR lee las migraciones. No se reescriben las ya aplicadas.
