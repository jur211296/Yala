Yala
# Que todo lo abierto entre a 2.3.1 con CI verde y que los esquemas de iCloud del repo coincidan con Development y Production
---
toca: Cloudkit Schemas/, YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift, docs/cloudkit-schema-diff-2.1.md, tickets/backlog/2026-12-04-todo-a-2-3-1.md, tickets/done/2026-12-04-todo-a-2-3-1.md, encargos/lanzados/2026-12-04-todo-lo-abierto-entra-a-2-3-1.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/arreglo-pr-1312-conflicto-1, Yala/arreglo-pr-1305-conflicto-2
card: tablero-todo-lo-abierto-entra-a-2-3-1-pr-en-rojo-e5ch
---

Pedido de Jürgen (4-dic, 10:55 Lima): «metemos una sesión que se asegure que todo en 2.3.1 entre, y luego una de TestFlight». Esta es la primera; la subida a TestFlight arranca solo cuando esta cierre. Excepción de destrabe diurno autorizada por Jürgen: bloquea la primera build de 2.3.1.

## Contexto
- A las 10:57 (Lima) hay 10 PR abiertos contra `2.3.1` (default del repo `jur211296/Yala`), todos con auto-merge: 1300 (legal nl/pl/ja/zh), 1304 (textos «Solo gastos», lote B), 1305 (limpieza técnica lote C, en conflicto), 1310 (recarga en caliente), 1312 (Yala IA y deuda anterior, lote F; en conflicto y con un check en rojo), 1315 (Sentry sin ciudad), 1318 (pagos planificados), 1319 (limpieza técnica dos), 1320 (revisión de escapes), 1323 (índices generados). Confirma la lista tú con `gh pr list --base 2.3.1 --state open`: puede haber cambiado.
- **Ya hay sesiones del vigía sobre dos de ellos y no se pisan.** `Yala/arreglo-pr-1312-conflicto-1` (viva desde las 10:50) arregla el conflicto y el rojo del PR 1312; `Yala/arreglo-pr-1305-conflicto-2` está en cola para el 1305. Esta sesión arranca cuando esas dos terminaron. Entonces no las repitas: verifica el resultado (`gh pr view`), y solo si un PR sigue en conflicto o en rojo real, lo arreglas tú. Antes de tocar la rama de cualquier PR corre `mirar` y confirma que ninguna otra sesión viva la tiene.
- **PR 1323 (índices sin choques):** su sesión ya cerró y el PR espera CI con auto-merge. No lo pises: si su CI sigue corriendo, espera; si queda en conflicto o en rojo real, lo arreglas tú siguiendo lo que diga su descripción. Cuando 1323 entre, `docs/TICKETS.md`, `qa/coverage-index.json` y los índices de memoria dejan de commitearse y se generan; los PR que aún editen el formato viejo chocarán: regenera con el generador nuevo en vez de resolver a mano.
- Cómo funciona el CI aquí: runners de macOS de GitHub, máximo 5 a la vez; cada CI cuesta de 1 a 2,5 h de cola. El ruleset de 2.3.1 exige `tests` y `coverage-index` y NO exige estar al día con la base (`strict=false`): un PR en `BLOCKED` con el CI corriendo no necesita rebase, y rebasarlo reinicia su CI. No hay merge queue. GitHub no ejecuta los merge drivers locales (`~/.claude/scripts/indices_merge.py`), por eso los PR quedan `DIRTY` aunque en local el merge salga limpio. El vigía de PR (`~/.claude/scripts/vigia_pr.py`) empuja la base a un solo PR en conflicto por pasada; no pelees con él.
- Jürgen ya desplegó hoy el campo nuevo de Compartido, `CD_TransactionItem.CD_subcategoryFromGroupID`, en Production de iCloud en los dos contenedores (yala y yala_dev); la migración `tx_items.subcategory_from_group_id` está aplicada en staging y producción, y el gateway v12 está desplegado en ambos. Los `.ckdb` de `Cloudkit Schemas/` están desfasados frente a Development real: este tiene además los índices `CD_joinRecordRaw`, `CD_brandLogoID` y `CD_systemRoleRaw` (este último solo en el contenedor yala) y el campo `CD_subcategoryFromGroupID`. `scripts/asc-preflight.sh` frena la subida mientras `PersonalCloudKitSchemaParityTests.pendingProductionDeploy` no esté vacío.

## Qué se pide
### Parte 1 · Que cada PR abierto entre
1. Tabla de partida (en un archivo de trabajo de tu worktree, no en el repo): por PR, `mergeStateStatus`, `mergeable`, auto-merge sí/no, checks requeridos y cuáles fallaron. Marca cada PR como: entra solo (CI corriendo o verde), conflicto, rojo, sin auto-merge.
2. **PR que solo espera CI:** no lo toques. Solo confirma que tiene auto-merge activado (`gh pr merge --auto --squash` o el método que use el repo, igual que los demás).
3. **Rojo:** separa falso de real. Mira `gh run view <id> --log-failed`; revisa `qa/cuarentena.json` y las cards de pruebas inestables conocidas (PanelVueltaSinRecalcularTests, la prueba de la foto del widget por etapas, un caso de GroupsSyncClientTests, y los fallos de arranque del runner). Repite UNA vez solo los jobs fallidos (`gh run rerun <id> --failed`). Si pasa, es falso: anótalo con el nombre de la prueba. Si vuelve a fallar la misma prueba, es real: arregla el mínimo en la rama del PR (sin abrir otro PR), con una prueba que fije el comportamiento, un solo rebase sobre `origin/2.3.1` justo antes de empujar, y build y simulador una vez después. Todo ticket nuevo lleva su card (créala con `tablero`).
4. **Conflicto:** rebase de la rama del PR sobre `origin/2.3.1` y resuelve. Para `docs/TICKETS.md` y `qa/coverage-index.json` usa el merge driver local o, si ya entró 1323, regenera con su generador. No reejecutes toda la suite por un conflicto de docs; corre solo lo que toca el conflicto. Empuja con `--force-with-lease`.
5. Cada PR termina mergeado por su auto-merge con CI verde. Tú no mergeas a mano ni saltas el ruleset ni bajas exigencias de checks. Un PR a la vez para el rebase de cada uno, escalonado, para no reiniciar muchos CI juntos.
6. Si un PR no puede entrar (rojo real que pide una decisión de producto, diseño, datos o privacidad; o choca con otro PR de forma que hay que elegir), déjalo fuera con una card «Espera decisión» a nombre de Jürgen con las opciones, y dilo en el cierre. No adivines.
7. **Tope de espera:** hasta 4 h desde que arrancas, con avance cada 3 min mientras esperas CI. Si pasado el tope un PR sigue con el CI corriendo o en cola de macOS (sin fallo), no es un fallo: lista su estado y a qué hora estimas que entra, y cierra.
8. Si el PR 1315 (`gateway/src/sentry.ts`) entra, el cierre dice si hay que volver a desplegar el Worker del gateway en staging y producción para que Sentry deje de recibir la ciudad. Averigua la versión desplegada (gateway v12) y su commit de `gateway/RUNBOOK.md` y de `wrangler deployments list`, solo lectura, y compara `gateway/` de `origin/2.3.1` contra ese commit. Dilo con «sí / no» y qué archivos cambiaron. NO despliegues el Worker: lo hace Dan o Jürgen.

### Parte 2 · Esquemas de iCloud del repo al día
Un solo PR propio (`encargo/2026-12-04-todo-lo-abierto-entra-a-2-3-1`), contra `2.3.1`, con auto-merge:
1. Sigue `docs/cloudkit-schema-diff-2.1.md` §3 a §6 (como se re-exportó `CD_creditLimit` el 23-nov y `CD_joinRecordRaw` el 25-nov con `cktool`). Exporta con `cktool` el esquema real de Development y de Production de los cuatro contenedores (yala, yala_dev, groups, groups_dev) y compáralos con los ocho `.ckdb` de `Cloudkit Schemas/`. Usa el acceso de `cktool` que ya existe en la Mini y no muestres ni copies ningún token. Si no hay acceso, `BLOQUEANTE:` para Jürgen, sin inventar credenciales.
2. Reemplaza los `.ckdb` por lo exportado. Antes de commitear revisa el diff: tienen que aparecer los índices `CD_joinRecordRaw`, `CD_brandLogoID` y `CD_systemRoleRaw` (este último solo en el contenedor yala) y el campo `CD_subcategoryFromGroupID` en `CD_TransactionItem` en los Development y en los Production (ya desplegado). Todo cambio que no sea ese y no sepas explicar, lístalo en el PR y en el cierre; no lo escondas.
3. Vacía `pendingProductionDeploy` en `PersonalCloudKitSchemaParityTests.swift` (queda `[:]`) y actualiza su comentario: `CD_creditLimit`, `CD_joinRecordRaw` y `CD_subcategoryFromGroupID` ya están en Production. Corre `PersonalCloudKitSchemaParityTests` completo y que pase, incluida `pendingProductionDeploy_isStillPending`.
4. Solo lectura sobre iCloud: no importes ni despliegues ningún esquema desde esta sesión. Comprueba con el mismo `awk` de `scripts/asc-preflight.sh` (sin editarlo) que ya no sale ningún campo pendiente.
5. Ticket en `tickets/` y su card (la card de este encargo es la de `card:`).

## Qué NO hay que tocar
- Solo lo de `toca:` y, en las ramas de los PR abiertos, lo mínimo para quitar el conflicto o el rojo real de ese PR. Nada de producción (ni iCloud, ni Supabase, ni Worker, ni web, ni conector).
- Los dos hallazgos bajos del barrido (Yala IA con «Solo gastos» y «Crear mi primer grupo» sin formulario) no entran aquí: van en un encargo posterior.
- No cambies la versión de la app ni subas nada a TestFlight: eso es del encargo siguiente.
- No reordenes ni retires nada de la cola del coordinador ni de otras sesiones. No toques los `.ckdb` sin commitear de `~/Yala`.

## Cómo se sabe que está bien
- Cada PR que estaba abierto contra 2.3.1 está mergeado con CI verde, o figura en el cierre con el motivo (card «Espera decisión», o «en cola de CI» con la hora estimada). Tabla final PR → estado → qué hiciste.
- Rojos falsos (con el nombre de la prueba) y reales (con el arreglo) por separado.
- Los ocho `.ckdb` coinciden con iCloud, `pendingProductionDeploy` está vacío y el PR de esquemas está mergeado.
- El cierre dice si hace falta redesplegar el Worker por el PR 1315.
- El cierre dice, en una línea, si `scripts/asc-preflight.sh` ya no tiene motivo para frenar por el campo de Compartido.

## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance (qué corre y cuánto lleva). Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Si creaste una clave o secreto en el Llavero, al cerrar va a 1Password (vault Yala); no lo dejes solo en el Llavero.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con `/cerrar-total` cuando el trabajo esté completo y mergeado (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. Enlázalo en «Qué salió».

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **PR abiertos al arrancar (11:27 Lima):** los 10 están `MERGEABLE`, con auto-merge (método merge) y el CI en cola o
   corriendo, sin rojos. Decisión: no se toca ninguno; se vigila hasta el tope de 4 h y solo se interviene si uno queda
   en conflicto o en rojo real.
2. **Origen de los `.ckdb`:** el export de `cktool` de hoy manda sobre el repo, también en lo que el encargo no
   anticipaba. Medido: Development y Production son idénticos byte a byte en los cuatro contenedores.
3. **Diferencias que el encargo no nombraba, y se aceptan:** (a) Grupos pierde `clientCapability`/`clientCapabilityAt`
   en los cuatro: nunca se desplegaron (despliegue cancelado en el plan de simplificación de Grupos) y ningún código los
   usa; (b) en Development, `CD_brandLogoID` y `CD_systemRoleRaw` pierden su índice y `CD_joinRecordRaw` lo gana: el
   repo los tenía al revés que iCloud. El test de paridad compara solo nombres y tipos, así que los índices no cambian
   su veredicto.
4. **`pendingProductionDeploy` queda `[:]`** y el comentario dice que los tres campos están en Production.
5. **Sin simulador para la parte 2 salvo la suite del test de paridad** (unit, sin XCUITest).
