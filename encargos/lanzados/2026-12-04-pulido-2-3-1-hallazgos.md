Yala
# Pulir 2.3.1: el favorito vuelve marcado al cerrar el teclado, la espera al cerrar sesión, descartar en Nuevo gasto, el «Reemplazará» de Yala IA y dos riesgos de noviembre
---
toca: Yala/App/Views/Transactions/Components/FavoriteChipsRow.swift, Yala/App/Views/Transactions/Components/NuevoRegistroB1Pieces.swift, Yala/App/Views/Transactions/Components/FavoriteAmountSelection.swift, Yala/App/ViewModels/NewRecordDraft.swift, Yala/App/Logic/NewRecordDraftStore.swift, Yala/App/Logic/CloudSignOutFlowLogic.swift, Yala/App/Logic/PrivateSignOutExportGateLogic.swift, Yala/Services/InitialBalanceService.swift, Yala/App/Views/Chat/Guiados/, Yala/App/ViewModels/DetailContainerViewModel.swift, Yala/App/Logic/Helpers/PreviousPeriodHelper.swift, YalaTests/Pulido231Hallazgos/, YalaTests/DetailContainerViewModelTests.swift, YalaTests/PreviousPeriodHelperTests.swift, YalaTests/InitialBalanceServiceTests.swift, YalaTests/CloudSignOutFlowLogicTests.swift, tickets/backlog/2026-12-04-pulido-2-3-1-hallazgos.md, tickets/done/2026-12-04-pulido-2-3-1-hallazgos.md, encargos/lanzados/2026-12-04-pulido-2-3-1-hallazgos.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/hallazgos-del-barrido-2-3-1
card: tablero-pulido-2-3-1-favorito-marcado-al-cerrar-xrcy
---

Pedido de Jürgen (4-dic, 15:00 Lima, mensaje t2245u): «Todos los lotes de hallazgos mételos al final de la cola». Este es el primero de tres lotes; va después de la subida a TestFlight y de los dos hallazgos del barrido (por eso `depende:`). Un solo PR y un solo cierre. Seis arreglos chicos de 2.3.1 con el problema ya medido; en ninguno hay que rediseñar nada.

## Contexto
Los seis salen de cierres y revisiones del 4-dic. Comprobados por Frank contra `origin/2.3.1` y los PR mergeados hasta las 15:00 (Lima): ningún PR mergeado ni abierto los resuelve. Aun así, confirma cada uno contra el código de `origin/2.3.1` al arrancar (otra sesión pudo tocarlo, y el rediseño o el lote anterior cambian archivos); lo que ya no pase, anótalo como «ya resuelto» con la evidencia y no lo toques.

1. **El favorito vuelve marcado al cerrar el teclado** (card `tablero-nuevo-registro-al-tocar-un-favorito-la-f-emxc`). En Nuevo registro, al tocar un favorito el formulario se rellena y se abre el teclado con el importe seleccionado; con el teclado abierto la fila de favoritos se pliega a propósito. Al cerrar el teclado la fila vuelve sin ninguna marca y no se sabe qué favorito se usó. **Jürgen eligió la opción A (4-dic, 07:37):** al cerrar el teclado la fila vuelve con el favorito elegido marcado, y la marca se quita al cambiar de tipo de registro. Medido en el iPhone SE (iOS 27.2) sobre 2.3.1. El caso del SE de «importe sin seleccionar» ya está resuelto (PR 1315); no lo repitas.
2. **La espera al cerrar sesión tras vaciar los datos.** Del barrido de QA (PR 1321, ticket `2026-12-04-barrido-qa-2-3-1-antes-primer-testflight`, en `tickets/backlog/` o `tickets/done/`, y capturas en `docs/qa/barrido-2-3-1-antes-primer-testflight/`): cerrar sesión justo después de vaciar los datos muestra «Un momento más» unos 2,5 min mientras sube lo borrado. No se pierde nada, pero parece colgado. Las tarjetas de cierre de sesión que están en `2.5` (servidor sin poder guardar, sesión caducada, etc.) son otros problemas y no entran aquí.
3. **Descartar en Nuevo gasto.** Cerrar «Nuevo gasto» sin escribir nada, después de crear una cuenta desde su hoja, pregunta si quieres descartar. No hay nada que descartar: la cuenta nueva ya está guardada y la persona no escribió nada.
4. **El «Reemplazará» de Yala IA (residual del PR 1312, mergeado).** Si la consulta falla al pintar la confirmación y funciona al guardar, Yala IA reemplaza la deuda de antes sin que la persona haya visto el aviso «Reemplazará…» (vio el error). Es la misma carrera que tiene el formulario de «Saldo inicial». Está descrito en el punto 4 residual de ese PR y del cierre `2026-12-03-hallazgos-2-3-1-lote-f-scripts-y-pruebas`.
5. **Riesgo de noviembre: el detalle lee todos los movimientos de una vez.** `Yala/App/ViewModels/DetailContainerViewModel.swift` (`loadData`, desde la línea ~73) trae todos los `TransactionItem` y los filtra después. Confirmado hoy en `origin/2.3.1`. Viene de la revisión de escapes de diciembre (PR 1320, `docs/verificacion/escapes/2026-12.md`, «Riesgos vivos del mes pasado»).
6. **Riesgo de noviembre: el «+» del período anterior sale del número crudo.** `Yala/App/Logic/Helpers/PreviousPeriodHelper.swift` (`formatVariationValue`, desde la línea ~270) decide el signo con la variación sin redondear y luego redondea a 1 decimal: una variación de 0,04 sale «+0%» y una de −0,04 sale «-0%». Confirmado hoy en `origin/2.3.1`. Misma fuente que el 5.

Decisiones de Jürgen de hoy que aplican a este lote: ninguna cambia lo de arriba, salvo la opción A del punto 1.

## Qué se pide
1. **Favorito marcado (opción A).** Al cerrar el teclado la fila de favoritos vuelve con el favorito elegido marcado (misma marca que al tocarlo, y la bolita estirada con su nombre si era una bolita). Se desmarca al cambiar de tipo de registro y al tocar otro favorito pasa la marca al nuevo. No cambies que la fila se pliegue con el teclado. Pruebas que fallan sin el arreglo y capturas antes/después en el iPhone SE o en el 14.
2. **Espera al cerrar sesión.** Mide dónde se van los 2,5 min (la subida de lo borrado, reintentos, esperas fijas). Si se puede acortar sin arriesgar ningún dato, hazlo. Si no, que la persona vea qué está pasando (qué se sube y que avanza) en vez de un «Un momento más» sin fin, con el texto dicho en llano y traducido a todos los idiomas con esas claves. Regla firme: **no cierres la sesión antes de que lo borrado haya subido, ni descartes cambios sin subir para ganar tiempo.** Si la única forma de acortar la espera es esa, no la apliques: deja el aviso con progreso, explica por qué en el PR y en el cierre, y sigue. Esto toca nube: pasa por el revisor con checklist.
3. **Descartar en Nuevo gasto.** Si la persona no escribió ni cambió nada, cerrar la hoja no pregunta, aunque la hoja haya creado una cuenta. Si cambió algo, sigue preguntando. Un test para cada caso, incluido el de la cuenta recién creada.
4. **«Reemplazará» de Yala IA.** Al confirmar el guardado, si la persona no vio el aviso «Reemplazará…» de lo que se va a reemplazar (porque la consulta falló al pintar), no se reemplaza a ciegas: se vuelve a comprobar y, si hay algo que reemplazar, se enseña el aviso y se pide confirmar otra vez; si la consulta sigue fallando, se enseña el error y no se guarda (como ya hace el PR 1312). Si el formulario de «Saldo inicial» tiene la misma carrera y se arregla en el mismo punto (`InitialBalanceService`), arréglala ahí también y dilo; si pide rediseñar el formulario, déjala fuera con una línea en el cierre. Esto toca dinero: pasa por el revisor con checklist.
5. **Detalle sin leer todo.** Que el detalle cargue solo los movimientos que necesita (por cuenta, categoría o período, según lo que muestre) con un predicado en el `FetchDescriptor` en vez de traerlos todos y filtrar. Cifras idénticas antes y después: un test de equivalencia sobre una semilla con movimientos de varias cuentas y períodos que fije que el resultado no cambia. Mide el tiempo antes y después con muchos movimientos (por ejemplo la semilla de datos largos) y ponlo en el PR. Si el detalle comparte el modelo con otra vista que sí necesita todo, limita el cambio a lo que lo permita y explícalo.
6. **«+» del período anterior.** Que el signo se decida con el valor ya redondeado a lo que se muestra: si redondea a 0, sale «0%» sin signo. Los demás valores no cambian. Revisa quién usa `formatVariationValue` (calculadores de distribución y de reportes del período anterior) y que todos salgan consistentes. Tests en `PreviousPeriodHelperTests.swift` para 0,04, −0,04, 0, 0,05 y valores grandes.
7. **Un solo PR** contra `2.3.1`, en auto-merge, con los seis arreglos (o los que sigan vigentes) y un ticket por arreglo en `tickets/` (un archivo por ticket, no el índice entero) con su card: la card del favorito es `tablero-nuevo-registro-al-tocar-un-favorito-la-f-emxc` y la del lote es la de `card:`. Un solo rebase sobre `origin/2.3.1` justo antes de empujar.
8. Lo que toque dinero, nube, fechas o formularios (puntos 2, 3, 4 y 5) pasa por el revisor con checklist. Los cambios visibles (1, 2, 3 y 6) llevan `capturas/antes.png` y `despues.png` por arreglo, listadas en el cierre.
9. No cierres con el PR abierto: espera a verlo mergeado en `2.3.1`; si hay conflicto o el CI falla, arréglalo tú (rebase o fix) y vuelve a esperar. Si pasados ~90 min sigue en CI de macOS sin fallo, cierra y di la hora estimada.
10. Pruebas de interfaz: solo las de estos flujos (Nuevo registro con favoritos, cierre de sesión, Nuevo gasto). La suite completa, una sola vez al final.

## Qué NO hay que tocar
- Solo lo de `toca:`. Si un arreglo exige tocar otro archivo, tócalo solo si es el mínimo y dilo en el PR y en el cierre; si choca con una sesión viva, para y avisa con `BLOQUEANTE:`.
- No toques la versión ni el número de build, ni nada de producción (iCloud, Supabase, Worker, web), ni `Cloudkit Schemas/`. No subas a TestFlight: si Jürgen quiere una build con esto, lo pide aparte.
- No absorbas las tarjetas de cierre de sesión de `2.5`, ni el resto de los hallazgos del barrido (Yala IA con «Solo gastos», «Crear mi primer grupo»), que van en otro encargo.
- Sin firma de IA.

## Cómo se sabe que está bien
- Con favorito elegido, al cerrar el teclado la fila vuelve con su marca; se quita al cambiar de tipo; fijado con tests y capturas.
- Cerrar sesión tras vaciar los datos o acorta la espera sin perder nada o muestra progreso claro, con la explicación; sin cambios sin subir descartados.
- Cerrar «Nuevo gasto» sin escribir no pregunta, aunque se haya creado una cuenta; con cambios, sí.
- Yala IA nunca reemplaza sin haber enseñado «Reemplazará…» (o el error y sin guardar), fijado con tests.
- El detalle carga solo lo que muestra con cifras idénticas (test de equivalencia) y el signo del período anterior sale del valor redondeado.
- El PR está mergeado en `2.3.1` con CI verde, las cards al día (la del favorito y la del lote en done o con la causa) y los tickets en `done/`.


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

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Favorito marcado (P1).** El favorito elegido sube de `@State` de la fila a quien la monta, para que sobreviva al pliegue con el teclado. Se borra solo cuando el tipo de registro cambia de verdad. La fila lo marca también para VoiceOver (`isSelected`).
2. **Espera al cerrar sesión (P2).** No se acorta: sin el secreto de staging no se mide en el simulador, y acortarla rompería «no cierres antes de que lo borrado haya subido». Se reescribe el aviso en llano, sin plazo en segundos, con la cifra de cambios por subir cuando se conoce. Ticket para medirla en el iPhone.
3. **Descartar en Nuevo gasto (P3).** La hoja de cuentas avisa de la cuenta creada ANTES de ponerla; el formulario la incorpora a su foto de partida solo si hasta entonces nada había cambiado. Con algo cambiado, sigue preguntando. Va en Nuevo gasto de Grupos y en las tres hojas de cuenta de Nuevo registro (también la foto del borrador).
4. **«Reemplazará» de Yala IA (P4).** Al guardar se vuelve a consultar; si lo que se reemplaza no estaba en el aviso, se enseña y se pide confirmar otra vez; si la consulta falla, error y no se guarda. «Saldo inicial» de Grupos tiene la carrera en `GroupOpeningBalanceFormView`, no en `InitialBalanceService`: queda fuera con ticket.
5. **Detalle sin leer todo (P5).** `allTransactions` lo comparten todas las pestañas del detalle: un predicado le quitaría datos a las otras. Se mide `loadData` y se abre ticket para la lectura por tramos.
6. **Signo del período anterior (P6).** El signo sale del valor redondeado; 0 → «0%». `VariationChip` (fuera del `toca:`) usa la misma frontera para color, icono y VoiceOver.
7. **Ficheros fuera del `toca:`** (mínimos, se dicen en el PR): `VariationChip`, `ProfileView`, `AccountSelectorSheet`, `GroupExpenseFormView`, `NewTransactionView`, `GroupFormDiscardLogic`, los 16 `Localizable.strings` y `L10n*.swift`.
