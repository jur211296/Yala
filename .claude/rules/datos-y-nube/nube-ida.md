---
description: Pasar a la nube: cutover, subida del snapshot, claim, techos de espera, «Migrar» y «Activar la nube», y el faro de iCloud.
paths:
  - "Yala/Services/CloudSync/*Migration*"
  - "Yala/Services/CloudSync/*Claim*"
  - "Yala/Services/CloudSync/*Cutover*"
  - "Yala/Services/CloudSync/*Beacon*"
  - "YalaTests/CloudSync/*Migration*"
  - "YalaTests/CloudSync/*Claim*"
  - "YalaTests/CloudSync/*Forward*"
  - "Yala/Services/CloudSync/AccountKindService.swift"
  - "Yala/Services/CloudSync/CanonicalTime.swift"
  - "Yala/Services/CloudSync/CloudAuthService.swift"
  - "Yala/Services/CloudSync/CloudIdentityDiscovery.swift"
  - "Yala/Services/CloudSync/CloudSessionRetirement.swift"
  - "Yala/Services/CloudSync/CloudSyncRuntime.swift"
  - "Yala/Services/CloudSync/GroupsAccountAssociation.swift"
  - "Yala/Services/CloudSync/HLC.swift"
  - "Yala/Services/CloudSync/SyncPushClient.swift"
  - "YalaTests/CloudSync/CloudIdentityDiscoveryTests.swift"
  - "YalaTests/CloudSync/CloudProgressStepsLogicTests.swift"
  - "YalaTests/CloudSync/*Ceiling*"
---
# Datos y nube · La ida a la nube

- **Un terminal de fallo DENTRO del cutover tiene que devolver el modo a `.icloud` como PRIMER efecto, o es peor que el limbo que arregla.** `failedRollback` «pelado» deja `.cloud` persistido, y `MigrationRunner.resetAfterRollback` (el botón «Reintentar» de la UI) journalea `notStarted` — **fase estable** — y además hacía `setPendingEffects([])`, tirando el efecto que iba a reparar el modo. Resultado: motor + mirror sin gate. ⇒ el abort emite `[.persistICloudMode, .deleteCutoverCloudKitMarkers, .rollback]` **en ese orden** (`.persistICloudMode` es el ÚNICO que no puede lanzar — `UserDefaults` puro — así que la mitad peligrosa se deshace antes de que corra nada que falle; el borrado sí relanza a propósito y queda journaled-pendiente). Hasta el 2026-09-25 el segundo era `.deleteCloudKitMarker`, que borra TODOS; desde el relevo del marcador (regla «Y el adopt que entra sin marcador deja el suyo») el aborto deja los relevados y la reversa sigue borrándolos todos. Y `resetAfterRollback` **drena los pendientes ANTES de limpiar el journal**. Corolario para efectos nuevos de cierre: ordénalos por «qué pasa si el siguiente lanza», no por afinidad temática. El cuarteto de la reversa (§h.4) tiene el orden INVERSO y por eso conserva el mismo bug-class (residual documentado, ticket aparte).

- **`isMarkerExported()` es necesaria-no-suficiente y su espera necesita TOPE: no hay API de cuota de iCloud.** iOS no expone espacio disponible; la única señal real de «iCloud lleno» es el `CKError.quotaExceeded` **post-hoc**, y `iCloudSyncService.isRetriable` la clasifica como no-retriable pero el copy la degrada a «Sin conexión o iCloud no está disponible» (brecha E7-06, viva). ⇒ toda espera por un export del mirror lleva tope, y el tope va **por TIEMPO journaleado, no por intentos**: la cadencia del runner es boot + cada foreground + tap (`MigrationForegroundRekick`), no un timer, así que un contador castiga a quien abre la app muchas veces y premia a quien no la abre. `ICloudCutoverGateLogic` clasifica el atasco (`definitive` = CloudKit ya dictó que no entra → 900 s · `unknown` = aún no se sabe → 259 200 s) con **fail-open**: la ambigüedad nunca aborta una migración. El canario del atasco se emite en **cada** observación, no solo al agotar el presupuesto — así un fallo SISTÉMICO (p. ej. un record type sin desplegar a CloudKit Production) se ve en el dashboard mucho antes de que ningún device degrade. **Y `ICloudCutoverGateLogic` hospeda desde el 2026-09-21 un segundo clasificador que NO es fail-open** (`ReversePreMountBlocker.stallCause`, siempre `.definitive`): ahí lo que clasifica no es una ambigüedad sino un desenlace. Nació siendo «la palabra del servidor» y el 2026-09-22 dos de sus cinco motivos dejaron de serlo (`localFailure`, `unknownVerdict` — ver más abajo), así que el criterio se dice en positivo: **¿esperar lo arregla?** **Y desde el 2026-09-25 mira solo los marcadores del CUTOVER** (`!CloudMigrationMarker.isRelay`): uno RELEVADO por un adoptador que llegó por el espejo ya está exportado por definición y contestaría por el del líder. Se separan por el prefijo de `writerDeviceID`, no por el `deviceID` del teléfono, que cae a un UUID nuevo si `identifierForVendor` es nil.

- **La subida del snapshot de la IDA también tiene techo y salida, con dos relojes (2026-09-22).** Ticket
  `snapshot-upload-has-no-ceiling-and-no-way-out`, decisiones de Jürgen: 15 min ACUMULADOS bajo un motivo que esperar
  no arregla, 72 h sin confirmar una sola página con cualquier causa, texto por motivo en la tarjeta de fallo y
  «Cancelar la activación» con confirmación. Hasta ese día `uploadingSnapshot` cortaba sin evento ante cualquier
  fallo y la barra se quedaba al 55 % para siempre. Seis cosas que no se tocan sin romperlo:
  (1) **avanzar es `pageConfirmed`**, y reinicia LOS relojes en el mismo save que el cursor: una página confirmada
  prueba que la sesión, la cuenta y la lectura local funcionaron. Sin ese reinicio, un corpus grande que sube despacio
  agotaría el techo mientras avanza;
  (2) **el reloj por causa es `CauseStallClock`, compartido con el techo previo al montaje de la vuelta**: causa
  distinta empieza de cero, misma causa suma, observación sin causa PAUSA. No lo copies a una tercera etapa: llámalo.
  **Y desde el 2026-09-23 son TRES relojes, como en la vuelta** (ticket
  `snapshot-upload-alternating-definitive-causes-never-reach-the-short-ceiling`, schema **12 → 13**:
  `snapshotStallDefinitiveAt` + `snapshotStallDefinitiveAccruedSeconds`). Los 15 min los decide el de «CUALQUIER motivo
  definitivo» (`CauseStallClock.observeAnyDefinitive`, el MISMO helper que usa la vuelta: una sola clave, suma entre
  motivos, la red lo pausa); el de causa ya solo elige el copy. Hasta ese día un fallo local al leer —salta ANTES del
  push— y el 409 del push se turnaban pasada a pasada, el de causa no pasaba de cero con el re-kick de 30 s y la salida
  se iba a las 72 h. Las dos consecuencias decididas en la vuelta valen igual aquí, fijadas con test: un hueco SIN
  observaciones entre dos motivos distintos cuenta (`snapshotDefinitiveClock_anUnobservedGapBetweenTwoCauses_counts`),
  y una fila v12 parada a mitad de la subida sale como mucho un plazo corto después
  (`snapshotDefinitiveClock_aRowFromBeforeV13_leavesOneShortCeilingLater`). El canario `cloudSnapshotUploadWaiting` NO
  cambia: su segundo segmento sigue siendo el tramo de causa, que es el que deja ver la alternancia en la flota;
  (3) **los motivos definitivos los tipa el uploader** (`SnapshotStepOutcome.blocked`): el 401 que no es de attest
  (`sessionExpired`), el 403 y el 409 de congelado (`accountUnavailable`) y un `fetch`/`save` local que lanza
  (`localFailure`). La DERIVA del HLC (`ClockDriftError`/`CanonicalTimeError`) va como `.transient`, a propósito: el
  reloj puede corregirse solo y el texto de «este dispositivo no pudo preparar tus datos» no sería verdad para ella.
  **La sesión caducada es definitiva en la ida y no en la vuelta**, pero SOLO con la sesión borrada por el SDK
  (`canRenewSession == false`, leído después del push): aquí la tarjeta no ofrece «Iniciar sesión», y con la sesión
  borrada la salida (fallo → «Reintentar» → «Migrar») es la que vuelve a pedirla. **Un 401 con la sesión todavía
  guardada va al LARGO**, y lo cazaron las tres lentes de la review: su caso principal es el reloj del teléfono
  atrasado, que el SDK cura solo al renovar; tratado como definitivo sacaba de la subida a los 15 min y el reintento
  reusaba el mismo JWT rechazado sin pedir nada. En `/sync/push` el `accountUnavailable` real es el 409
  `yala_account_reverting` (la ruta no emite 403 hoy);
  (4) **la salida es `failedRollback` con `[.rollback]`**, la misma de `verifying` al agotar sus reintentos. Antes del
  cutover el teléfono está intacto y `.rollback` no toca la red. Lo ya subido se queda en el backend (no hay RPC de
  abort de la ida) y el siguiente intento lo re-sube por LWW;
  (5) **el motivo lo elige el techo que VENCIÓ** (`MigrationRunner.snapshotExitReason`, con el predicado en
  `MigrationPolicy.snapshotCauseCeilingReached`): las 72 h salen con `stalled` aunque la pasada traiga un 403 recién
  visto. **Desde el 2026-09-23 el texto específico se mide contra el reloj de CAUSA y la salida contra el de lo
  definitivo**: con uno solo que agotó el plazo, los dos vencen en la misma observación y sale su texto; con motivos
  mezclados sale **`mixedCauses`**, un motivo propio (decisión de Jürgen del 23), y **no `stalled`**: el texto de
  `stalled` dice «lleva días sin avanzar», así que solo vale para las 72 h. Lo cazaron dos lentes: en la vuelta el
  genérico no afirma plazo y el molde no lo traía. **Si copias este reloj a otra etapa, mira qué dice su genérico.**
  El canario `cloudSnapshotUploadAborted` gana el valor `mixedCauses` y `stalled` sigue siendo solo el techo largo. `snapshotExitReasonRaw` sobrevive a `failedRollback` —lo lee `StorageFailureCopyLogic`— y solo lo limpian
  `resetAfterRollback`, que es la salida de esa fase (la normalización de un journal ilegible que también lo limpiaba se
  retiró el 2026-09-25: esa fila ya no se toca);
  (6) **los seis `snapshotStall*` solo existen dentro de la fase**: `handle` los limpia al ENTRAR y al SALIR
  (`clearSnapshotStallCeiling()`), así que la vuelta desde `verifying` por mismatch no hereda el reloj.
  «Cancelar» va a `notStarted` sin efectos, que es el mismo estado al que ya llega «Reintentar»: deja la sesión de la
  nube puesta. Los otros tres pasos de la ida con el mismo agujero (22 %, 35 % y 80 %) se cerraron el mismo día: regla
  siguiente.

- **Y los otros tres pasos de la ida también: claim, identidad y `cutover(.pending)` (2026-09-22).** Los del 22, 35 y
  80 %. Ticket `forward-migration-steps-have-no-ceiling-and-no-exit`, decisiones de Jürgen: 15 min / 72 h por
  paso, «Cancelar la activación» con la misma confirmación, texto por motivo, y cerrar la trampa del claim sin respuesta.
  Hasta ese día los tres cortaban sin evento y la barra se quedaba quieta para siempre. Siete cosas que no se tocan sin
  romperlo:
  (1) **aquí avanzar es CAMBIAR DE PASO**, y el único sitio que lo sabe es `handle`: borra los cuatro `forwardStepStall*`
  en cada cambio de `ForwardStepPhase` (`clearForwardStepStallCeiling()`). No hay campo de paso que lo compare después, a
  propósito: esa limpieza es la única que impide que la identidad herede el sello del claim y salga con cero segundos de
  parada real, y un segundo cinturón haría superviviente a su mutante;
  (2) **el reloj por causa es `CauseStallClock`, el mismo de la subida y de la vuelta**, y el motivo que se journalea
  (`forwardStepExitReasonRaw`, aparte del de la subida) lo elige el techo que VENCIÓ (`forwardStepExitReason`, con el
  predicado en `MigrationPolicy.forwardStepCauseCeilingReached`);
  (3) **definitivos, y quién los produce**: la sesión BORRADA por el SDK en el claim o el cutover (`canRenewSession`
  leído DESPUÉS de la llamada: en el claim lo pregunta el runner con `executor.canRenewSession()`, en el cutover el
  ejecutor), el 403 del claim (`accountUnavailable`), el `rejected` del cutover (`refused`), su `other_leader`
  (`otherDevice`: otro dispositivo tomó el relevo del lease y desde `.pending` no se vuelve a liderar) y la base local en
  la identidad (`localFailure`: el `save()`, o desde 2026-09-23 el backfill o un inventario de la captura que no se deja
  leer). La red y el 401 con la sesión guardada van al LARGO. `confirmCutoverServer` dejó de ser un
  `Bool` (`CutoverServerOutcome`): su `false` único metía los cinco casos en el mismo saco;
  (4) **en el claim, techo y «Cancelar» con las DOS intenciones, pero la salida del ADOPT deja marca** (desde
  2026-09-23, ticket `adopt-claim-stays-parked-with-no-ceiling`; hasta ese día solo con «Migrar», porque la salida del
  adopt era un callejón: la pantalla solo ofrecía «Migrar», que la puerta de identidad para con esa cuenta, y el texto
  decía «tus datos siguen en este dispositivo» en un teléfono recién instalado). La marca es
  `MigrationState.adoptClaimExitRaw` (schema 11), escrita en el MISMO save de la salida —techo o cancelación— cuando
  `AdoptClaimScope.isAdoptClaim` (claim + intención `adoptIfExisting`, que incluye la fila sin intención). **Sobrevive a
  `failedRollback`, a «Reintentar» y a `notStarted` a propósito** —es lo que hace que la tarjeta de `.idle` ofrezca
  «Activar la nube en este dispositivo» sin marcador (`offersAdoptReentry`)— y la borra `handle` al ENTRAR en
  `claimingMigration` (otro intento empezó y manda su desenlace) y al llegar a `icloudActive`. **Va atada a UNA cuenta**,
  `adoptClaimAccountHash`, que `handle` apunta al ENTRAR en el claim (no en el self-hold: la sesión puede estar ya
  borrada): la tarjeta de adopt no pasa por la puerta de «Migrar», así que con otra sesión no se ofrece, y tras firmar
  otra cuenta en el chooser `continueToClaim` para sin claim (`AdoptClaimScope.blocksReentry`). Sin atarla, la sesión de
  Grupos de otra cuenta adoptaba esa y le subía lo local (lo cazó la lente de consumidores). La intención se lee ANTES
  del `handle`, porque el cierre del intento la borra en ese mismo save. El texto de la tarjeta de fallo
  (`StorageFailureCopyLogic`, el adopt primero), el cuerpo del diálogo (`isAdoptClaim`) y el aviso del 22 %
  (`AdoptClaimScope.notice`) son del adopt. **El aviso lee lo que vio el último claim** (`lastClaimDefinitiveCause`, en
  memoria), no el reloj de causa: el reloj PAUSA sin borrar la causa, y un aviso leído de él seguía diciendo «tu sesión ya
  no es válida» con la sesión recuperada y la red caída. Tampoco `lastClaimBlocker`, cuyo `.sessionExpired` incluye el
  401 con la sesión guardada. El
  alcance de «Cancelar» vive en `ForwardCancelScope.offersCancel(_:)`, que consultan el controller (el botón) y el runner
  (`journalMigrationCancel`, el ÚNICO sitio que journalea una cancelación). El seguidor (`waitingForLeader`) entró el
  2026-09-23: regla «Y la espera del seguidor también», en `nube-adopt-y-relevo.md`;
  (5) **el «sí» de Cancelar vale para la PASADA**: se honra en la próxima fase que lo ofrece y se retira en la primera que
  no (verificación, cutover confirmado). Con el botón al 22 %, retirarlo al salir de la subida —como hacía #212— perdía un
  «sí» dado con el claim en vuelo y la pasada seguía hasta el cutover. El controller, además, cancela donde la pasada se
  aparca si esa fase lo ofrece: un «sí» dado sobre la subida puede acabar cancelando al 80 %, y es lo que se pidió;
  (6) **la marca del claim sin respuesta** (`CloudClaimActionStore.recordMigrationClaimAttempt`): un claim de «Migrar» que
  llega al servidor y pierde la respuesta deja la cuenta `complete` sin el sello `.proceedMigration`, y con techo o
  «Cancelar» al 22 % el reintento se paraba en la puerta con un «ya tiene datos» falso. La escribe `performClaim` ANTES
  del POST y solo con `marksMigrationAttempt` (el runner lo pasa con la intención journaleada; el seguidor y el adopt no
  marcan); la borra la respuesta de cualquier claim de esa cuenta. La puerta la recibe APARTE del sello
  (`hasUnansweredMigrationClaim`) porque la trata distinto: **no se salta la red de «Empezar desde cero»**, que el sello
  sí se salta (su residual escrito); fundirlas con un `||` en el controller le quitaría esa diferencia. Deja pasar un poco
  más que el sello —un `claiming_in_progress` perdido seguido del abandono de otro dispositivo acaba en un relevo—, de la
  misma clase que ya tiene cualquier «Migrar»;
  (7) **salida a `failedRollback` con `[.rollback]`, «Cancelar» a `notStarted` sin efectos**, desde los tres; desde
  `cutover(.serverConfirmed)` los dos eventos son `.invalid`. En `.pending` una respuesta perdida puede dejar `migrated_at`
  estampado: el cliente no lo lee y el reintento del mismo líder converge (claim `created`, `cutover` idempotente), y la
  precondición del canal iCloud sigue yendo antes que el techo en cada pasada. `MigrationState` schema 9 → 10. Que la
  identidad cuyo `save()` falla dejara sucio el contexto y su salida no llegara a disco se descartó el 2026-10-02
  midiendo (`a-failed-snapshot-enqueue-save-leaves-the-journal-unsaved`): ese `save()` no puede fallar por sus filas
  —sin restricciones ni validación, y SwiftData resuelve sin lanzar el conflicto con el importador del espejo—, y lo
  que sí lo tumba (disco, E/S) tumba también el del journal, que vive en el mismo store sync-meta. **Si añades una
  restricción, una relación obligatoria o una validación a un modelo que escriban la identidad, la subida o el adopt,
  ese cierre se reabre.**

- **«Migrar a la nube» nunca adopta, y hacen falta las dos capas que lo impiden (2026-09-16).** Ticket `settings-migrate-to-cloud-adopts-silently-instead-of-migrating`. Adoptar no es «no subir»: `runAdoptOrphanReconcile` sube a la cuenta toda fila local que el backend no conoce, así que con la cuenta de otra persona es una FUSIÓN que llega a todos sus dispositivos. **Capa 1, la comprobación** (`StorageMigrationIdentityGateLogic`, cableada en `CloudMigrationController.continueToClaim` y adelantada al toque con sesión viva en `preflightMigrationIdentity`): corre con el runner en `authenticating`, que no es durable, y si para vuelve por `.signInFailed` sin claim. **Sola no basta**: `/account/exists` da `groups_only` a la cuenta que volvió a iCloud y el claim le contesta `existing_stable`. **Capa 2, la intención** (`ForwardClaimIntent.migrateOnly`): con ella `driveClaim` devuelve `existing_stable` y `claiming_in_progress` a `notStarted` (`claimRefusedExistingAccount`, sin efectos: esas ramas de `claim_account` no escriben). Tampoco se sigue a otro líder (Jürgen, 2026-09-16): seguirle acaba en un adopt y relevarle sube lo local encima de lo suyo, y con otro iCloud eso mezcla dos corpus. Seis cosas que no se tocan sin romperlo: (1) **la intención que decide es la JOURNALEADA** (`MigrationState.forwardClaimIntentRaw`, en el save de `authenticating → claimingMigration`), no la de memoria: un claim aparcado por la red se retoma tras relanzar con un runner nuevo, y la review midió que esa ventana no es «una petición»; (2) **la cuenta `complete` que reclamó ESTE dispositivo sigue** (sello `.proceedMigration` de `CloudClaimActionStore`): la cuenta que crea un intento ya es `complete`, y sin la excepción «Reintentar» tras un rollback quedaba bloqueado para siempre, aunque el servidor le da `created` al mismo líder. Y el `complete` del líder cambia ese sello por `.routeReturningUser` (`.runLeaderReconcileFromFrozenCloudKit`): sin eso, una migración TERMINADA seguía abriendo la comprobación; (3) **el sello del claim devuelto se deshace antes de journalear la vuelta** (`MigrationWorkExecutor.discardLastClaimStamp`, que repone el anterior), o el Welcome leería `.routeReturningUser` de una cuenta que nadie adoptó; (4) **la sesión que abrió el intento se cierra ANTES de `submit(.signInFailed)`**, que espera quiescencia hasta 120 s: una sesión viva en un iPhone con sesión privada la registra como cuenta de grupos el arranque siguiente (`GroupsAssociationRegistrar`, salvo en un teléfono sellado), sea completa o no; y un `submit(.signInSucceeded)` que no llega al claim también es una parada, con aviso y cierre; (5) **toda entrada que lleve al claim de la ida fija la intención antes** (`setForwardClaimIntent`): el adopt del Welcome, la tarjeta del marcador y el panel DEBUG ponen `.adoptIfExisting`, porque ahí una cuenta con datos es lo esperado, y una entrada nueva sin ella heredaría la del intento anterior (ninguna de las tres lee el sello de «Empezar desde cero»: ver residuales); (6) **en un teléfono que empezó desde cero, `nil` no deja seguir con una sesión que no abrió el intento** (`deviceSealedForFreshStart`, ticket `fresh-start-keeps-a-groups-session-that-migrate-promotes`): «Empezar desde cero» RETIRA la sesión desde el 2026-09-17 (`CloudSessionRetirement`), pero el retiro es asíncrono y una REINSTALACIÓN no deja sello, así que la sesión viva todavía puede ser la de la persona anterior. Solo retira un `.proceed` —promover y crear cuenta nueva— y va DESPUÉS de la excepción de «Reintentar». `preflightMigrationIdentity` pasa `false`, `continueToClaim` el `openedSession` de verdad, y el sello se lee de `UserDefaults.standard`, como lo leen la asociación y el bridge. **Y el `nil` necesita que nadie fabrique un `true`**: con el sello, `GroupsAccountAssociation.associate` solo apunta una sesión abierta por el propio sign-in (`sessionOpenedByThisSignIn`), porque el cinturón de `GroupsSignInView` reusa la sesión viva cuando una unión por invitación vuelve pidiendo sesión con la sesión aún guardada (hoy, un 401 del gateway; hasta el 2026-09-17 también el token que no se renovaba sin red), y apuntarla le daba a la puerta el `true` de la persona anterior (lo cazaron las dos lentes de la review). `clear()` tampoco toca el iCloud-KV con el sello: es la salida a la que manda el aviso. Lo fijan `StorageMigrationIdentityGateLogicTests`, `MigrationRunnerTests` §10c y los cuerpos enteros de `MigrationIdentityGateWiringTests`. Residuales con ticket: el seguidor de un líder con otro corpus (`adopt-uploads-a-foreign-corpus-without-a-lineage-check`), el segundo dispositivo del mismo iCloud antes de la marca (`settings-migrate-blocks-a-second-device-before-its-marker`: desde el 2026-10-09 sigue parado, pero con `migration_in_progress` de `/account/exists` y el faro de la cuenta el motivo es `migrationInProgressOnAnotherDevice` —«otro de tus dispositivos…»—, también en el `claiming_in_progress` del claim; el líder que reinstala a mitad sigue sin salida, `reinstall-mid-migration-has-no-exit-from-the-identity-gate`), los residuales que deja el retiro de la sesión anterior (`previous-person-cloud-session-survives-fresh-start-and-reinstall`, cerrado el 2026-09-17: el sello `.proceedMigration` de un intento previo y el Apple ID del teléfono al volver a firmar), la sesión del intento tras un relanzamiento (`migrate-attempt-session-survives-a-relaunch-mid-attempt`) y los pendientes del origen que tira el techo del claim (`migration-activation-ceiling-drops-origin-pending-effects`).

- **«¿Nació la cuenta en la nube?» lo dice el SERVIDOR, no el dispositivo (2026-11-04).** Ticket
  `reverse-hidden-on-a-born-cloud-second-device`, opción A de Jürgen. `GET /account/exists` emite `migrated` (`migrated_at`
  null → `false`; con fecha → `true`; otra cosa se omite) y el cliente lo guarda sellado por `sub` en `AccountOriginStore`
  al descubrir la identidad y al refrescar el tipo. `CloudMigrationController.readIsBornCloud` es la marca local del alta
  **o** ese `false` junto a `reverted: false` (`ReverseEligibility.accountBornCloud`), y lo leen la elegibilidad de la vuelta
  y la pregunta de qué sumaría. Tres cosas que no se tocan sin reabrirlo: (1) **solo `migrated: false` y `reverted: false`
  LEÍDOS abren**; ausente, ilegible u otra cuenta siguen exigiendo el mapa, porque abrirle la vuelta a un migrado sin mapa
  resucita lo borrado. Y con la cuenta vuelta o volviendo a iCloud (`reverted_at` o `reverse_in_progress`) la zona tiene
  el corpus de la propia cuenta, que la pregunta de qué sumaría leería como ajeno y «Empezar sin ellos» borraría (lo cazó
  la review); (2) **es fiable porque la
  vuelta a iCloud CONSERVA `migrated_at`** (g15_02): si una migración SQL empezara a borrarlo, esto falla abierto;
  (3) **una respuesta sin el campo no borra lo sabido** (gateway anterior). Lo fijan
  `MigrationWorkExecutorTests.reverseEligibility_serverBornCloudOpensTheSecondDevice` y
  `CloudIdentityDiscoveryTests.migratedSeGuardaAlDescubrir`.

- **Volver a pasar a la nube con la cuenta que volvió a iCloud REEMPLAZA su copia congelada, y solo lo pide «Migrar» (2026-11-16).**
  Opción A de Jürgen (card «2.3 · Poder volver a la nube con la misma cuenta»). Tras `reverse_complete` la cuenta queda
  `groups_only` + `reverted_at` + congelada, con su copia vieja viva. El claim de «Migrar» manda `recutover: true`
  (`MigrationWorkExecutor.performClaim`, ligado a `marksMigrationAttempt`) y `claim_account` (g31_01, `p_recutover`) pone la
  cuenta `complete`, sin congelar, sin `migrated_at`, con este teléfono de líder, y deja BORRADAS (no DELETE) sus filas
  personales con `deleted_hlc` = HLC de la fila con el nodo al máximo: un teléfono rezagado baja el borrado y la subida de la
  ida, con HLC nuevo, reinstala lo que el teléfono trae. Tres cosas que no se tocan sin reabrirlo: (1) **la entrada de un
  teléfono nuevo por la bienvenida NO lo manda**: también reclama con `migration`, y vaciaría la copia desde un teléfono
  vacío; (2) **el Worker solo pasa `p_recutover` cuando es `true`**: así una base sin g31_01 (o tras su rollback) sigue
  resolviendo la firma de cuatro argumentos; orden de despliegue SQL → Worker → app; (3) **el cliente reusa su sync-meta de
  la época nube** (cursor, relojes): funciona porque el borrado mueve el `server_seq` de TODA fila viva por encima del cursor
  viejo. Si el re-cutover dejara alguna fila viva sin tocar, el cursor viejo no la vería. Lo fija el banco del SQL
  (`qa/cloud/g31_01-remote.sh <entorno> probe`, 8 escenarios) y `Nube23MediaRecutoverTests`.

- **Grupos no elige «loop propio o piggyback» con la fase de RELLENO (2026-11-04).** Antes de `MigrationPhaseStore.configure`
  la lectura es `.notStarted` sin journal, y el candado del motor la toma por estable. En `.cloud` y sin journal,
  `GroupsLoopRestartLogic.loopMode` da `decideAfterJournal`: `startIfEligible` espera a `journalDidConnect` y vuelve a
  decidir. Un consumidor nuevo de `CloudSyncRuntime.canRunDomain()` que decida algo duradero antes del paso 11 del arranque
  mira `isJournalConnected` primero. Ticket `can-run-domain-reads-the-filler-phase-before-the-journal-connects`.

- **«Activar la nube» devuelve lo que tiró si sale antes del claim (2026-09-27).** Ticket
  `migration-activation-drops-pending-effects-it-never-restores`. `userActivated` REEMPLAZA los pendientes de la fase de
  origen, y el que mordía es el `.completeReverseServer` de una vuelta a iCloud cerrada sin red: es lo único que llama a
  `reverse_complete`. Molde de la vuelta, con `ForwardOriginPendingEffects.step` como único sitio que decide. Cuatro cosas que
  no se tocan sin reabrirlo: (1) **guarda solo el toque que ENTRA desde fuera** de {`dryRun`, `consent`, `authenticating`,
  `claimingMigration`}; `dryRun → consent` no pisa lo guardado, y **el `.adoptBackendAccount` no se guarda** (`effectsToSave`): la activación nueva lo sustituye, y guardado, «Cancelar» lo reponía y ejecutaba el adopt recién cancelado; (2) **repone en toda vuelta a `notStarted` sin
  `claimResult`**, también la normalización del `resume` (sin evento), y **descarta** con el claim contestado o a
  `failedRollback` (ahí un `.adoptBackendAccount` guardado se ejecutaría en un terminal de fallo); el self-hold del claim no
  toca nada, que es la trampa que mordió a la vuelta en `reverseClaimLeader`; (3) **comparte el campo del journal de la
  vuelta** (`reverseOriginPendingEffectsData`): las dos ventanas son excluyentes por fase y los cierres que lo limpian sirven
  a las dos. Una tercera ventana que lo use tiene que probar que no se solapa; (4) **lo que el llamador hace tras una salida
  que repone va DENTRO del `mutate`**: `handle` drena lo repuesto en el acto, y si lanza (sin red) lo de después no corre.
  Así se anota `lastForwardClaimRefusal`; sin eso, «Migrar» volvía al inicio sin su aviso. Lo fijan
  `ForwardOriginPendingEffectsTests` y la sección «Activar la nube» de `MigrationRunnerTests`.

- **`existing_stable` ya no llega al reintento del MISMO dispositivo sobre una cuenta vacía (2026-09-24).** Ticket
  `claim-promotion-lost-response-blocks-the-retry`, migración `qa/cloud/g16_01_…`. Un claim sin `migration` del mismo
  `device_id` que creó o promocionó una cuenta `complete`, sin migración ni vuelta en curso y **sin fila en
  `sync_seq_counters`**, contesta `created`: es el reintento tras una respuesta perdida, y antes «Activar Yala completo»
  bloqueaba con «ya tienes finanzas personales» y el alta del Welcome adoptaba una cuenta vacía. Tres cosas que no se
  tocan sin romperlo: (1) **el contador es la señal y no las 16 tablas**: lo estampa `stamp_server_seq` en las 17 del
  canal personal (preferencias incluidas) y sobrevive a los borrados; una tabla personal nueva sin ese trigger rompería
  el cursor del pull ANTES que esto; (2) **el RPC es SECURITY INVOKER y lee el contador por RLS** (`seq_select`): una
  policy que se lo escondiera haría fallar la rama ABIERTA —una cuenta con datos leída como vacía—; la sonda de la
  migración lo ejerce con el rol `authenticated` y el golden g3_02 por el wire; (3) **otro dispositivo sigue recibiendo
  `existing_stable` aunque la cuenta esté vacía**: su alta puede estar en curso, sin nada escrito todavía; (4) **y si
  otro dispositivo ya ENTRÓ, el reintento tampoco repite** (`qa/cloud/g16_02_…`, ticket
  `claim-replay-can-seed-beside-a-phone-that-adopted-silently`): el adopt no sube nada hasta que el usuario crea algo, así
  que el contador no lo ve; lo ve `profiles.personal_adopted_at`, que estampa el claim **con `migration`** de un
  dispositivo que no es el líder al recibir `existing_stable`. Solo con `migration`, porque es el claim con el que se
  ENTRA —toda entrada acaba en `performClaim`, «Soy nuevo → nube» incluida—; un claim sin ella que choca y se queda fuera
  («Activar Yala completo» desde otro teléfono) no sella, o bloquearía a los dos sobre una cuenta vacía. Si algún día un
  camino nuevo entra en la cuenta personal SIN pasar por el claim del adopt, o el cliente empieza a mandar `migration`
  en un claim que no entra, este sello deja de decir la verdad. Cliente sin
  cambios: `.seeded` ya lleva al commit en los dos llamadores, y el `device_id` es `identifierForVendor` (con él `nil`
  sale un UUID por llamada y el reintento vuelve a bloquear, el lado seguro). Residual aceptado: un kill DESPUÉS de que el
  motor suba algo —preferencias o lo puenteado— sigue bloqueando: nadie ha medido que re-ejecutar el commit local (persistir [P] otra vez) sea idempotente, y bloquear no escribe nada.

- **El faro de iCloud-KV (`CloudBeacon`) solo se limpia con PRUEBA de que su cuenta no existe, y «el backend dice que no existe» NO es esa prueba (paso 6 del rediseño de sesiones, 2026-09-10).** El faro vive en el iCloud-KV del Apple ID: limpiarlo es irreversible y viaja a todos sus dispositivos. `BeaconOrphanLogic` acepta dos pruebas y ninguna más: (1) el hash del faro es el de la identidad que acaba de firmar; (2) faro de Apple y sesión de Apple — Sign in with Apple solo firma con el Apple ID del teléfono, que es el mismo cuyo KV guarda el faro (el KV es por bundle: Yala y Yala Dev NO lo comparten, medido en los dos `.entitlements`). **La (2) es la que cubre el fresh start**: el hash es del uuid de Supabase y, al borrarse `auth.users`, volver a firmar da OTRO uuid, así que la (1) sola no dispara nunca. **Google con otro hash no es prueba** (puede ser otra cuenta de Google de la misma persona, y la del faro seguir viva): «simplificar» a «limpia ante cualquier `exists == false`» le quita el encaminamiento a una cuenta que existe. La limpieza vive en el motor de [I] (`CloudIdentityDiscovery`) para que la haga toda puerta, con tres condiciones de cableado y un test cada una en `CloudIdentityDiscoveryTests`: el método de sesión lo pasa el caller que acaba de firmar cuando lo sabe (el Welcome; Grupos cae al Keychain) y nunca con un `?? "apple"`; el `userID` se relee DESPUÉS del `await`; y el faro no puede haber cambiado mientras se preguntaba. **Residuales, escritos para que nadie los dé por cerrados:** si el faro nuevo de otro dispositivo aún no ha llegado a éste, se puede borrar igual (el iCloud-KV no tiene compare-and-delete); y hasta el 2026-10-25 el bundle `.dev` hablaba con DOS backends —Debug-Dev con staging, Release-Dev con producción—, así que un móvil de desarrollo que alternara builds podía limpiar el faro de una cuenta del otro entorno. Desde ese día Release-Dev compila con `DEV_BUILD` y va a staging, como Debug-Dev (card `xel3`): el bundle `.dev` habla con un solo backend. El rastro de producción (`CloudBeacon orphan CLEARED proof=…`) solo se escribe si el faro de verdad se apagó. **Desde el 2026-11-06 la (2) tiene una excepción: la sesión de Apple abierta por la WEB** («Otra cuenta de Apple», `CloudAuthService.signInWithAppleOnTheWeb`, ticket `cloud-sign-in-cannot-choose-another-apple-id`) puede ser otro Apple ID, así que no prueba nada sobre el faro de este: deja la marca `cloudauth.appleOnTheWeb` y el descubrimiento lee por defecto `storedProviderProvingThisDevicesAppleID`, que con ella devuelve `nil`. Un lector nuevo del proveedor para decidir sobre el faro usa ese, no `storedProvider()`. Y un camino nuevo de inicio de sesión retira la marca (`clearAppleOnTheWebMark`), o una sesión nativa posterior perdería la prueba.

- **La pantalla de la ida y la vuelta pinta pasos con su cifra, y la cifra solo INFORMA (2026-10-23).** Ticket
  `cloud-progress-shows-real-steps-and-counts`, opción B de Jürgen. Cuatro cosas que no se tocan sin reabrirlo:
  (1) **nada decide con `MigrationSnapshotUploader.progress`**: cuenta filas confirmadas por trozo (`SyncPushClient.push`
  con `onChunkConfirmed`, que no purga nada) y se recalcula desde el cursor en cada página; lo que avanza el journal sigue
  siendo `pageConfirmed`. Cuenta TODAS las filas de las 16 tablas, no solo movimientos: con pocos movimientos lo que más
  sube pueden ser tipos de cambio, y una cifra de movimientos se quedaba quieta minutos;
  (2) **la espera a que iCloud termine de importar NO se acorta**: guardar durante el import tumba la app (regla de la
  quiescencia) y la foto con el import a medias sube un corpus incompleto. Se ve («Esperar a iCloud», tanto en la pre-espera
  del controller como en la del runner, `isAwaitingImportQuiescence`) y se mide (`cloudMigrationImportWaited`);
  (3) **el paso del marcador mira su export dentro de la pasada** (`markerExportInPassWaitSeconds`, 1 s hasta 30 s) antes de
  sondear el canal y aparcar; el gate sigue siendo `isMarkerExported()`. Y la pantalla re-empuja cada 5 s solo en las fases
  que esperan una observación LOCAL de iCloud (`CloudProgressStepsLogic.screenRekickSeconds`): no subas ahí una fase que
  llame a la red en cada pasada;
  (4) **la línea de tiempo es `cloudMigrationStep`** (`CloudMigrationTimelineLogic.label`): sus nombres viajan al
  dashboard, renombrar uno parte la serie. Lo fijan `CloudProgressStepsLogicTests`, los `progress_*` de
  `MigrationSnapshotUploaderTests`, los `markerWritten_*`/`quiescenceWait_*` de `MigrationRunnerTests` (con mutante) y
  `CloudProgressStepsUITests` (seam `-uitest-cloud-progress`).

- **La subida de la ida funde las tasas duplicadas ANTES del baseline del historial (2026-11-05, card i9wh).** Medido en el
  iPhone de pruebas: 3234 `ExchangeRate` para 383 días (cada instalación siembra su año antes del import de iCloud y el
  espejo junta las copias) eran casi todos los «3333 elementos» de «Activar la nube», 459 s de 505.
  `MigrationSnapshotUploader.fuseDuplicateExchangeRates` corre con el cursor `nil`, antes de `fastForwardHistoryBaseline`:
  así sus borrados quedan detrás del baseline y el drain no los manda como tombstones de filas que el backend nunca
  conoció. **Moverla detrás del baseline los sube** (mutante en `MigrationSnapshotUploaderTests#duplicateRates_*`).
  Superviviente el menor `syncID` (la regla de «Fundir duplicados que llegan de dos dispositivos»), tasas fundidas de la
  más vieja a la más nueva, sin `rollback` si el guardado falla (`.localFailure`). La causa de fondo sigue abierta:
  `exchange-rates-duplicate-per-day-across-installs`.
