---
description: La vuelta de la nube a iCloud: historial, techos y salidas de cada fase, sesión caducada a medias y lo que se suma.
paths:
  - "Yala/Services/CloudSync/*Migration*"
  - "YalaTests/CloudSync/*Reverse*"
  - "YalaTests/CloudSync/*Migration*"
  - "Yala/Services/CloudSync/CKIdentityCapture.swift"
  - "Yala/Services/CloudSync/CloudAccountClient.swift"
  - "Yala/Services/CloudSync/CloudSyncEngine.swift"
  - "Yala/Services/CloudSync/CloudSyncFlags.swift"
  - "Yala/Services/CloudSync/CloudSyncRuntime.swift"
  - "Yala/Services/CloudSync/ICloudCutoverGateLogic.swift"
  - "Yala/Services/CloudSync/ICloudPersonalCorpusProbe.swift"
  - "Yala/Services/CloudSync/MirrorHistoryProbe.swift"
  - "Yala/Services/CloudSync/SyncCursor.swift"
  - "Yala/Services/CloudSync/SyncIdentity.swift"
  - "Yala/Services/CloudSync/SyncPullClient.swift"
  - "Yala/Services/CloudSync/SyncPushClient.swift"
  - "Yala/Services/CloudSync/SyncUnitClock.swift"
---
# Datos y nube · La vuelta a iCloud

- **La vuelta a iCloud necesita el historial ENTERO desde donde lo dejó el espejo: en modo nube no se purga (2026-11-17).** Ticket `reverse-on-the-iphone-left-the-local-store-empty`, medido en el iPhone 14. El espejo guarda su posición en el historial (`ANSCKMETADATAENTRY`, `NSCloudKitMirroringDelegateLastHistoryTokenKey`) y al remontarse en la vuelta exporta desde ahí: es lo que «repite» la época en la nube (I11-2). La purga del motor (`purgeHistoryOnce`) se llevó lo que el espejo, apagado, nunca leyó (posición 825, solo quedaba la 834); al remontar, su exportación falló con 134301 y su «reset» borró las 8.842 filas del store (autor `NSCloudKitMirroringDelegate.reset`). La vuelta se cerró «drenada» con el teléfono vacío y salió «Datos no disponibles»; el relanzamiento siguiente bajó de iCloud lo que había ANTES de la nube. Tres cosas que no se tocan sin reabrirlo: (1) **`CloudSyncFlags.historyPurgeEnabled` es `false`**: el spike S2 que la encendió midió purgar con el espejo ENCENDIDO, no días con él apagado. Volver a purgar exige no pasar de la posición del espejo (`MirrorHistoryProbe` sabe leerla); (2) **quien ya purgó no ve la vuelta** (`ReverseEligibility.mirrorHistoryExpired`, y `startReverse` lo repite): montar el espejo lo vaciaría. Una posición ilegible tampoco la concede (`mirrorHistoryUnreadable`). La recuperación de esos teléfonos está sin diseñar (ticket `reverse-blocked-after-history-purge-needs-a-recovery-path`); el canario `cloudReverseMirrorHistoryExpired` los cuenta; (3) **un reset del espejo no exporta sus borrados**: iCloud conserva lo suyo y lo devuelve al relanzar. Lo que se pierde es lo que solo estaba en local (la época en la nube), y el backend congelado lo sigue teniendo. Lo fija `YalaTests/VueltaICloudStoreVacio/MirrorHistoryProbeTests` (con el token real del iPhone).

- **La espera de `reverseUpload` también lleva techo, y mide el tiempo SIN AVANZAR, no el total (2026-09-16).** Ticket `reverse-upload-has-no-ceiling-and-no-exit`, decisiones de Jürgen: 15 min si CloudKit ya dijo que no entra, 72 h si no se sabe (desde el 2026-09-23 son 15 min ACUMULADOS bajo motivos definitivos y 72 h sin avanzar con cualquiera, punto 2), y «Cancelar y seguir en la nube» disponible durante toda la espera. Las dos salidas **de esta espera** vuelven al ORIGEN (`done`/`notStarted`) en modo nube con `[.rearmMirrorOff, .reverseRollback]` en ese orden —**las dos de las fases previas al montaje salen SIN efectos y con el `reverse_abort` fuera del journal**, regla propia más abajo, así que `ReverseExitPending` y el aviso de pantalla que usa su predicado no las ven—: lo local, que no puede lanzar, antes que el `reverse_abort` de red. Cinco cosas que no se tocan sin romperlo: (1) **el muestreo cuenta TODAS las filas vivas** (`MigrationWorkExecutor.collectReverseUploadPairs`), con testigo scratch las que no tienen `SyncIdentity`: lo creado en el teléfono por una cuenta nacida en la nube no tiene testigo (solo lo crean `backfillIdentities` y el pull de filas nuevas), y emparejar solo con testigo daba cero pares y una vuelta «drenada» al instante sin nada en iCloud; (2) **el reloj es el del último avance** (`reverseUploadProgressAt`) y avanzar es bajar de la cifra más baja vista (`reverseUploadLowestPending`); lo escrito durante la espera sube la cifra y borrar la baja, así que un borrado cuenta como avance (sesgo hacia esperar, a propósito); el tiempo con Yala cerrada también cuenta —el espejo no sube— y tras 72 h la salida llega en la primera observación al abrir (D16, aceptado). **Desde el 2026-09-23 son TRES relojes, el molde de las fases previas al montaje** (ticket `reverse-upload-ceiling-charges-a-wait-to-whoever-stops-it-last`, schema 14 → 15, cinco campos `reverseUploadCause*`/`reverseUploadDefinitive*` y `clearReverseUploadCeiling()` para los siete `reverseUpload*`): el de avance gobierna las 72 h con CUALQUIER motivo; el de «cualquier motivo definitivo» (`CauseStallClock.observeAnyDefinitive`) acumula desde el último avance lo que la espera lleva bajo `icloudFull`, `icloudUnusable` o `localFailure`, sean el mismo o se turnen, y gobierna los 15 min; el de causa solo elige el TEXTO (`MigrationRunner.reverseUploadExitReason`: el específico si UN motivo agotó solo el plazo, si no `stalled`, cuyo texto no afirma días ni motivo). `icloudOff` y `unknown` **pausan** los dos acumulados —son la «red» de esta espera—, y **un avance los reinicia**. Hasta ese día el corto se medía contra el de avance: tres horas sin cuenta y el `notAuthenticated` que CloudKit suelta justo al entrar sacaban de la vuelta en esa misma pasada, sin un reintento. Queda una salvedad de la familia entera, con ticket (`stall-clock-charges-a-closed-app-gap-to-a-one-off-cause`): un tramo abierto sigue contando con la app cerrada, y aquí la señal de CloudKit vive en memoria, así que la primera pasada tras relanzar lo cierra con esas horas. El canario pasa a `stalled|<tramo de avance>|<tramo de causa>|<motivo>`, con `-` sin motivo definitivo; (3) **se vuelve a la fase origen, no a `reverseFailedRollback`**: ahí el motor no arranca hasta un toque y el techo salta con la persona ausente; y como esa fase queda con `.reverseRollback` pendiente si no hay red, `submit(.reverseActivated)` DRENA esa salida antes de empezar otra vuelta —`handle` reemplaza los pendientes, y borrar el abort dejaba la vuelta nueva al 30 % contra la nube congelada—. **Solo esa** (`ReverseExitPending`): un `.runLeaderReconcileFromFrozenCloudKit` en `done` o un `.adoptBackendAccount` en `notStarted` se reemplazan como siempre, porque el reconcile de un líder al que otro dispositivo le quitó la lease lanza mientras el otro lidera (desde el 2026-09-24 espera sin subir y se une o vuelve a liderar cuando el otro cierra o suelta: regla del líder desplazado después del cutover) y drenarlo bloquearía esta vuelta mientras tanto; el aviso de la pantalla usa el mismo predicado; (4) **del canal iCloud, solo la palabra VIGENTE de CloudKit acorta**: `lastExportError` no se limpia con un éxito, así que `ReverseUploadBlockerLogic` exige que `iCloudSyncService.lastExportErrorAt` sea posterior a `lastSuccessfulExportDate`. **Y una muestra que no se deja leer (`.unreadable`) acorta siempre, sin preguntar al canal** (2026-10-06, ticket `reverse-upload-unreadable-sample-waits-the-long-ceiling`, decisión A de Jürgen): el runner le pone `ReverseUploadBlocker.localFailure` —`.definitive`, techo corto, el de la ida— por encima de cualquier señal de iCloud; si no, `icloudOff`/`unknown` pausaban su reloj y la persona esperaba 72 h leyendo «subiendo», y un `icloudFull` vigente salía a los 15 min culpando a iCloud. Si agota SOLA el plazo sale con `ReverseAbortReason.localFailure` y texto propio (turnándose con un motivo de iCloud, o con las 72 h vencidas, `stalled`); la tarjeta dice `reverseLocalFailure`, y `ReverseUploadSample.pending` es opcional para que la espera que EMPIEZA ilegible no pierda el motivo. Precio aceptado, el de la familia: una pasada ilegible suelta abre el tramo corto y la app cerrada lo cuenta (`stall-clock-charges-a-closed-app-gap-to-a-one-off-cause`); (5) **sin token de iCloud la causa es `unknown`** y el aviso es condicional: el token mide Drive. Es MÁS permisiva que la ida, no igual —allí `noAccountWithFootprint` sí acorta sin error de CloudKit—. La excepción al «post-montaje HOLD, nunca rollback» de la máquina es solo esta espera: un `fatalError` post-montaje sigue holdeando. Residuales con ticket: `reverse-cancel-pushes-what-the-mirror-imported-during-the-wait`, `cloud-engine-can-start-with-a-reverse-abort-pending`, `reverse-upload-failed-rows-need-a-device-measurement` (los `failed` por fila; el caso estructural se cerró el 2026-09-26), `reverse-exit-on-a-reverted-account-rejects-the-retry`, `reverse-abort-rejected-leaves-a-frozen-cloud-saying-up-to-date`, `reverse-exit-leaves-a-partial-copy-in-icloud`, `reverse-upload-ceiling-trusts-a-clock-set-back-during-the-wait` (el re-sellado de un sello futuro también cree un reloj atrasado ahora) y `reverse-upload-sample-walks-every-row-twice-on-the-main-thread`.

- **El claim de la reversa tampoco puede quedarse sin salida: todo `.rejected` vuelve al origen (2026-09-16).** Ticket `reverse-claim-rejection-has-no-way-out-in-the-client`. `reverseClaimLeader` es TRANSITORIA: con ella journaleada el motor de la nube no arranca (`CloudSyncRuntime.canRunDomain`; el bucle que ya corría no re-mira la fase, así que el daño es de entre arranques) y los BGTasks se difieren, así que una fase que no sale deja el teléfono sin sincronizar tras relanzar, no solo una barra al 15 %. Cuatro cosas que no se tocan sin romperlo: (1) **la salida va SIN efectos de la máquina** (`reverseClaimRejected(returnTo:)`, gemela de `reverseOtherLeader`, `reversePreMountStalled` y `reversePreMountCancelled`): los rechazos de `reverse_claim` salen del RPC antes de cualquier UPDATE (medido en el cuerpo vivo de producción, md5 `14fc5e2c…`), y un `.reverseRollback` sin red se quedaría pendiente en la fase estable con el motor parado; (2) **pero SÍ repone los pendientes del origen** que `reverseActivated` reemplazó (`MigrationState.reverseOriginPendingEffectsData`, decidido por `ReverseOriginPendingEffects.restoresOnReturn`: toda vuelta al origen antes de que el servidor conceda la reserva, también declinar o un kill en la confirmación). Lo cazaron dos lentes de review por separado: el `.runLeaderReconcileFromFrozenCloudKit` de un líder es lo ÚNICO que manda `complete`, y sin reponerlo `migration_in_progress` se quedaba puesto en el backend para siempre —antes lo curaba el takeover de la reversa a los 60 min—, con otro dispositivo esperando al líder sin fin. Si el pendiente repuesto lanza, la salida ya está journaleada y se anota igual; (3) **un motivo desconocido es PERMANENTE** (`ReverseAbortReason.forClaimRejection`): solo `migration_in_progress` es pasajero, y leer lo desconocido como «reintenta» es el 15 % eterno con otro nombre; `.transient` y `.sessionExpired` sí siguen retomables **hasta el techo largo de la etapa, 72 h** (regla propia más abajo); (4) **la alerta compara `MigrationRunner.lastReverseClaimExit` antes y después de llamar al runner** (`CloudMigrationController.announceReverseClaimExit`, en `startReverse` y en `resume`), porque la nota journaleada (`reverseAbortReasonRaw`, el mismo campo de la espera) no distingue un rechazo de ahora de uno anterior; sale con el toque, con «Retomar» y con un re-kick, y solo se ve con la pantalla de Almacenamiento delante. Nota y alerta salen de `L10n.Storage.ReverseAbort.note(for:)`, en pasado a propósito: la nota dura días. Residuales con ticket: una respuesta perdida de un claim fresco en una cuenta ya revertida deja la reserva de este dispositivo puesta y el reintento en `not_complete` (`reverse-exit-on-a-reverted-account-rejects-the-retry`, que también recoge un `not_complete` que tapa la vuelta en curso de otro dispositivo), la sesión caducada en las fases previas al montaje se cerró el 2026-09-17 (`reverse-before-mount-stays-stuck-with-an-expired-session`, regla propia más abajo), el toque se pierde en silencio si hay un resume en vuelo (`reverse-tap-is-lost-while-a-resume-is-running`), y un pendiente repuesto que falla (líder desplazado mientras el otro lidera; desde el 2026-09-24 ya no para siempre) deja el motor sin arrancar esa sesión si hubo un arranque con la vuelta a medias (`reverse-claim-exit-with-a-restored-failing-effect-keeps-the-engine-off`): se aceptó porque lo repuesto es lo que el teléfono ya tenía antes del toque.

- **Y una sesión que caduca ANTES de montar el espejo tampoco puede dejar la barra muda (2026-09-17).** Ticket
  `reverse-before-mount-stays-stuck-with-an-expired-session`. Las cuatro fases previas al montaje —`reverseClaimLeader`,
  `reverseDrainAll`, `reverseVerify`, `reverseFreezeBackend`— leían la sesión caducada como un corte retomable sin
  evento, y ninguna es estable: con ellas journaleadas el motor de la nube no corre y el aviso de «vuelve a entrar» de
  Ajustes (`syncNeedsSignIn`) **no puede salir**, porque ese exige el runtime en `.stoppedUntilSignIn` y lo que se pinta
  es la tarjeta de progreso. Cinco cosas que no se tocan sin romperlo: (1) **lo que separa «caducada» de «sin red» es
  `canRenewSession`, y hay que ponerlo en los dos pasos que piden el token a mano** (`performReverseClaim`,
  `freezeBackendForReverse`); en el drain y el verify ya lo hacen `SyncPushClient`/`SyncPullClient` desde el 2026-09-16,
  y repetirlo ahí sería el pre-filtro tapando al criterio. `/account/migration` no exige App Attest, así que su 401 es
  siempre el JWT: no hay segundo 401 que separar, a diferencia de `/sync/*`. (2) **`reverseVerify` no gasta `verifyNetworkRetries` ni degrada** —hasta el 2026-09-21 cortaba SIN evento; desde el techo de la etapa emite `reversePreMountStalled`, que bajo presupuesto holdea en la misma fase y sin efectos—:
  con el trato de red gastaba `verifyNetworkRetries` y al tope degradaba a `reverseFailedRollback` **con
  `.reverseRollback` pendiente**, un efecto que con la sesión caducada lanza en cada resume — la fase de fallo se
  quedaba con su abort sin ejecutar. (3) **El hecho vive en memoria** (`MigrationRunner.lastReverseSessionExpiry`, molde
  de `lastReverseUploadSample`), y lo repone el resume del arranque y el re-kick de 30 s de la pantalla, que para las
  cuatro fases deciden `.resume`. Journalearlo obligaría a borrarlo en cada paso con éxito: un testigo que sobrevive a
  lo que describe. (4) **Un escritor y UN borrador**: `noteReverseSessionExpiry` pone, `drive()` borra al empezar cada
  pasada. Repartir el borrado por cada outcome que avanza o corta por red deja líneas que se cumplen solas —desde un
  claim aceptado toda continuación pasa por otro escritor—, así que quitarlas no cambia nada observable y **ningún test
  puede cazarlas**: fue un mutante superviviente. (5) **El canario va por `canaryOnce` con la fase en la clave**: el
  re-kick choca con el mismo hecho cada medio minuto. La IDA **no cambia** —`driveVerify` agrupa el caso nuevo con la
  red, que es su trato de siempre— y eso es una decisión con test (`forwardVerify_sessionExpired_spendsNetworkRetry`) y
  residual propio (`forward-verify-reads-an-expired-session-as-network`); `.accountUnavailable` (403) sigue leyéndose como red **en la verificación de la IDA, en el claim y en el congelado** —la subida del snapshot lo tipa desde el 2026-09-22— (`/account/migration` no devuelve 403 y `CloudAccountClient` manda a `.transient` todo lo que no sea 200/401); **en el drenaje y el verify de la VUELTA sale TIPADO desde el 2026-09-21** (`.blocked(.accountUnavailable)`), porque es lo que elige el techo corto de la etapa. Sigue sin ofrecer «Iniciar sesión»: no es una sesión que renovar.

- **Y las cuatro fases previas al montaje también tienen techo y salida, con efectos CERO (2026-09-21).** Ticket
  `reverse-before-mount-has-no-way-to-abandon-the-return`. Hasta ese día `reverseClaimLeader`, `reverseDrainAll`,
  `reverseVerify` y `reverseFreezeBackend` podían quedarse paradas para siempre, y ninguna es estable: el teléfono deja
  de sincronizar, no solo se queda la barra al 15/30/50/62 %. Nueve cosas que no se tocan sin romperlo:
  (1) **Son TRES relojes: el de fase y el de lo definitivo deciden la salida, y el de causa el copy** (`MigrationState`, SIETE campos aditivos,
  schema **6 → 8 → 12**: `reversePreMountProgressAt` + `reversePreMountPhaseRaw` para el de FASE;
  `reversePreMountCauseRaw` + `reversePreMountCauseAt` + `reversePreMountCauseAccruedSeconds` para el de CAUSA, que
  entró el 2026-09-22 con `reverse-pre-mount-ceiling-charges-a-stall-to-whoever-stops-it-last`; y
  `reversePreMountDefinitiveAt` + `reversePreMountDefinitiveAccruedSeconds` para el de «CUALQUIER motivo definitivo»,
  que entró el 2026-09-23 con `alternating-definitive-causes-never-reach-the-short-ceiling`; una fila vieja los lee
  `nil` y el presupuesto le empieza a contar desde que este build la mira). El de FASE mide el tiempo desde el último
  CAMBIO DE FASE —aquí no hay cifra que baje, así que avanzar es pasar de fase— y gobierna el techo LARGO. El de lo
  DEFINITIVO mide el tiempo ACUMULADO bajo motivos que esperar no arregla, **sean el mismo o se turnen**, y gobierna el
  CORTO. **Se sale con el primero de los dos que venza.** El de CAUSA ya no decide la salida: decide el COPY (1-bis).
  **Hasta el 2026-09-23 el corto se medía contra el de CAUSA**, y dos motivos turnándose —un 403 y un store que falla a
  ratos, alcanzable en el drenaje desde `verify-reads-a-failed-local-fetch-as-an-empty-outbox`— lo reiniciaban en cada
  observación: con el re-kick de 30 s no pasaba nunca de cero y la salida se iba al largo, 72 h. El de lo definitivo es
  `CauseStallClock` con una sola clave para todo lo definitivo, así que **conserva el criterio del de causa por la
  pausa**: la red no trae motivo, las horas de red no las acumula nadie, y un `localFailure` aislado tras ellas empieza
  en cero. Lo que SÍ suma entre motivos es el tiempo bajo otro motivo definitivo, y es a propósito — **incluido un hueco
  SIN observaciones** entre dos motivos distintos (un 403, la app cerrada, un fallo local al volver): es la regla que el
  de causa ya aplicaba a un solo motivo, y está fijada con test
  (`reversePreMountDefinitiveClock_anUnobservedGapBetweenTwoCauses_counts`). La máquina no mira el de causa: todo lo
  que acumula un motivo lo acumula también el de lo definitivo —salvo una fila v11 parada a mitad de fase, que trae el
  de causa lleno y el nuevo vacío y sale como mucho un plazo corto después—, así que como término de salida sobraba. **El mismo agujero en la subida del snapshot se cerró el mismo día con el
  mismo reloj** (`snapshot-upload-alternating-definitive-causes-never-reach-the-short-ceiling`; regla de la subida,
  punto 2), y los dos llaman a `CauseStallClock.observeAnyDefinitive`; la espera de subida de la vuelta, también, desde `reverse-upload-ceiling-charges-a-wait-to-whoever-stops-it-last`. En la ida sin cifra se midió y no es alcanzable
  de forma sostenida.
  Cuatro cosas del reloj de causa, y las cuatro son la decisión: **(a)** la clave es el `rawValue` del blocker y no su
  `abortReason` —`accountUnavailable` y `refused` comparten copy, y fundirlos sumaría dos causas como si fueran una; hoy
  eso decide el copy y el canario, no la salida—;
  **(b)** una observación SIN motivo lo **PAUSA**, no lo borra: la pantalla de Almacenamiento re-kickea cada 30 s, así
  que con una racha consecutiva bastaba un timeout de red cada quince minutos para que los 900 s no llegaran nunca y
  el desenlace pasara de 15 min a 72 h (lo cazaron dos lentes de review); un hueco no prueba que el motivo se fuera,
  solo que no se pudo preguntar, así que no cuenta ni a favor ni en contra (ojo: habla de un hueco en el que se
  OBSERVÓ red; uno sin ninguna observación deja el tramo abierto y sí cuenta); **(c)** un cambio de CAUSA sí tira lo
  acumulado del motivo anterior; **(d)** un sello del tramo abierto en el FUTURO se re-ancla conservando lo acumulado.
  Los siete campos se limpian SIEMPRE juntos, con `MigrationState.clearReversePreMountCeiling()`, en cinco sitios: una
  vuelta nueva los limpia en el cruce a `reverseClaimLeader` —o la primera observación daría un `stalled` de días—,
  los tres cierres de intento y el reset tras rollback (la normalización de un journal ilegible se retiró el 2026-09-25).
  **Y el cambio de fase
  los limpia en `handle`, no solo la observación al ver otra fase**: `reverseVerify` vuelve a `reverseDrainAll` por
  mismatch, y sin esa limpieza la segunda visita al drenaje heredaba el sello de la primera y el techo saltaba con
  cero segundos de parada real (lo cazó una review).
  (1-bis) **El motivo que se journalea al salir lo elige el techo que VENCIÓ, no la última observación**
  (`MigrationRunner.reversePreMountExitReason`, y el predicado del techo corto vive en UN solo sitio,
  `MigrationPolicy.reversePreMountCauseCeilingReached`, porque lo consultan la máquina y el runner). Con dos relojes,
  la vuelta puede salir por el de FASE en una pasada que casualmente traiga un motivo recién visto: journalear ese
  blocker le diría «tu cuenta en la nube no lo permitió», con el correo de soporte, a quien llevaba tres días sin red.
  Si el 403 es real no se pierde nada — la persona reintenta y a los 15 min sale con el motivo bueno. **Desde el
  2026-09-23 el texto específico se mide contra el reloj de CAUSA y la salida contra el de lo definitivo**: si el corto
  venció con motivos mezclados, ninguno de los textos específicos es verdad entero y sale `preMountStalled`; si un
  motivo solo agotó el plazo, los dos relojes vencen en la misma observación y sale su texto. Límite aceptado: la clave
  del de causa es el `rawValue`, así que `accountUnavailable` y `refused` turnándose salen con el genérico aunque los dos
  digan lo mismo — no miente, y cambiar la clave le cambiaría el significado al tramo del canario.
  (2) **Solo acorta lo que no se arregla esperando** (`ReversePreMountBlocker`: el 403 `accountUnavailable` del drenaje
  y del verify, el `other_leader` y el `rejected` del congelado; desde el 2026-09-22 también `localFailure` —un `fetch`
  de SwiftData que lanzó— y `unknownVerdict` —un veredicto con un motivo que este build no
  sabe leer—, ticket `reverse-verify-network-bucket-hides-a-definitive-server-no`): 900 s. **`localFailure` nació
  acotado a la verificación y ese mismo día dejó de estarlo**: `verify-reads-a-failed-local-fetch-as-an-empty-outbox`
  lo añadió al **DRENAJE** (`reverseDrainOnce`, cuando el `fetch` del outbox lanza) y a las dos lecturas que
  `verify()` hace antes de preguntarle nada al Merkle. ⇒ **la fase `drain` pasó de tener UN motivo definitivo a
  tener DOS**, y con la regla «causa distinta ⇒ el reloj corto empieza de cero» eso las hace mutuamente
  cancelatorias: una cuenta suspendida **y** un store que falla a ratos alternan `accountUnavailable`/`localFailure`
  en cada observación, el reloj corto se re-sellaba siempre y los 900 s no vencían nunca — la salida se iba al reloj de
  FASE, 72 h. `reverseVerify` ya tenía tres motivos y por tanto ya era alcanzable ahí. **Cerrado el 2026-09-23** con el
  reloj de lo definitivo (punto 1): `alternating-definitive-causes-never-reach-the-short-ceiling`. **Hasta ese día la regla
  decía «solo la palabra del SERVIDOR» y dejó de ser cierta**: los dos nuevos no son una respuesta de nadie. Los dos
  salen con `preMountStalled` y NO con `preMountRefused`, porque ese copy acusa a la cuenta en la nube y da el correo
  de soporte — y ahí no habló ninguna cuenta; lo cazaron dos lentes de la review. El canario de la espera renombró su
  prefijo de `server_` a `stop_` por lo mismo, así que la serie `cloudReversePreMountWaiting` cambia de valores con ese
  build. **Y esos 900 s son del reloj de lo DEFINITIVO desde el 2026-09-23** (del de CAUSA entre el 22 y el 23) —parada
  ACUMULADA bajo motivos definitivos, no parada de la fase—, que es lo que cerró
  `reverse-pre-mount-ceiling-charges-a-stall-to-whoever-stops-it-last`: hasta ese día un `localFailure` aislado tras
  horas de espera por red se cobraba las horas y sacaba en el acto, sin un reintento. La red y la sesión caducada van al largo, 259 200 s —
  esa segunda mitad es la que cubre «una cuenta a la que ya no se puede entrar». Es lo CONTRARIO del fail-open de
  `ReverseUploadBlockerLogic` —allí la ambigüedad no era una respuesta— y por eso los dos clasificadores conviven en el
  mismo fichero. Los tres motivos **llegaban colapsados en `.transient`** hasta este ticket: sin separarlos no hay techo
  corto posible, y esa es la razón de que el congelado fuera la única de las cuatro sin ninguna salida.
  (3) **La salida va SIN un solo efecto de máquina**, y las dos mitades son decisiones: sin `.rearmMirrorOff` porque
  pre-montaje el espejo nunca se re-encendió, y sin `.reverseRollback` porque ese efecto LANZA con el token ausente, con
  la sesión caducada y con cualquier `.transient` —el 403 incluido—, y un efecto que lanza no se consume:
  `MigrationBootDecision.decide` devuelve `.resume` mientras haya pendientes ⇒ relanzaría en cada arranque. Ese es el
  criterio 3 del ticket.
  (4) **El `reverse_abort` lo intenta el RUNNER, una vez, best-effort y DESPUÉS de journalear la salida.** Si el proceso
  muere en medio, «en el origen con la reserva puesta» se cura solo y «en una fase pre-montaje sin reserva» no. Cuesta
  poco: el re-claim del MISMO dispositivo es idempotente-ok y no mira la edad del lease
  (`gateway/test/account.goldens.test.ts`, golden 14); para los demás dispositivos, 60 min. **Y se intenta también
  cuando el paso que journalea LANZA** (`leaveReversePreMount`): la salida se salva antes de drenar los pendientes que
  `handle` repone, así que un reconcile que falla siempre dejaba el aviso al servidor sin intentar NUNCA — no es un
  efecto journaleado y la fase ya no vuelve a pasar por ahí.
  (5) **Salir de `reverseClaimLeader` repone los pendientes del origen** (`ReverseOriginPendingEffects.restoresOnReturn`
  decide por FASE, no por evento), así que «la salida no deja efectos» es cierto de la MÁQUINA, no del journal. **Y el
  brazo que los DESCARTA exige salir de la fase** (`next != .reverseClaimLeader`): el techo le dio a esa fase su primer
  self-hold, y sin ese término un claim sin cobertura tiraba el `.runLeaderReconcileFromFrozenCloudKit` del líder —lo
  único que manda `complete`— y el rechazo posterior reponía una lista vacía.
  (6) **El botón es UNO para las cinco fases que lo ofrecen** (`MigrationRunner.cancelReverse`, `canCancelReverse`), y
  el cuerpo de su confirmación se elige con un predicado POSITIVO (`isBeforeReverseMount`): «¿no es la espera de la
  subida?» falla abierto y le daría «no hay que relanzar» a una fase post-montaje. **Y firmar para continuar RETIRA un
  «Cancelar» apuntado** (`signInToResumeReverse`): hasta este ticket los dos botones no podían coexistir, y con el
  nuevo en esas cuatro fases un «sí» que la pre-espera no dejó pasar abandonaba, en silencio y sin nota, la vuelta que
  la persona acababa de rescatar.
  (7) **El copy no reusa los textos del claim**: `preMountRefused` y `preMountOtherDevice` existen porque los del claim
  dicen «no pudimos EMPEZAR» y aquí la reserva ya existía. El mismo argumento vale para los dos; aplicarlo a uno solo
  fue un hallazgo de review.
  (8) **El canario va por observación** (`cloudReversePreMountWaiting`, `canaryOnce`) además del de la salida
  (`cloudReversePreMountAborted`): sin él, un 403 sistémico en toda la flota sería invisible 15 min o 72 h, que es
  justo lo que tarda en dejar de serlo por sí solo. Su detalle es `<fase>|<tramo de fase>|<tramo de causa>|<causa>`
  desde el 2026-09-22, con `-` en el tramo de causa cuando la observación no trae motivo: **publicar un solo reloj
  dejaba ciega la mitad del mecanismo** en las dos direcciones —solo el de fase leería «tres horas de avería local»
  por un fallo de doce segundos; solo el de causa dejaría un teléfono con dos motivos alternándose 72 h publicando
  `lt_15m` y, con el dedupe por proceso, la flota vería UN evento diciendo que no pasa nada—. La serie cambió de
  valores dos días seguidos (21 y 22 de septiembre). **El 23 NO cambió**, aunque el corto pasó a medirse contra el
  reloj de lo definitivo: el tercer segmento sigue siendo el tramo de CAUSA, que es el que deja reconocer la alternancia
  en la flota (fase creciendo, causa siempre en `lt_15m`), y cambiarle el significado por tercera vez rompería la serie.
  (9) **La red PURA del verify entró al techo el 2026-09-21, y la salida AVISA en el momento** (ticket
  `reverse-pre-mount-ceiling-has-no-alert-and-leaves-network-verify-out`: los dos residuales que este dejó, los dos
  decididos por Jürgen). Eran las dos mitades que faltaban. `reverseVerify` + red era la única de las OCHO
  combinaciones fase × causa fuera del techo —gastaba `verifyNetworkRetries` y al octavo degradaba a
  `reverseFailedRollback` con `.reverseRollback` pendiente: salida tenía, pero la peor de las dos—, y el techo
  escribía `reverseAbortReasonRaw` sin dejar nada en memoria, así que la barra desaparecía muda y la nota que
  quedaba no se distinguía de la de un intento de días atrás. Tres cosas nuevas que no se tocan sin romperlo:
  **(a)** `driveReverseVerify` manda `.networkTimeout` a `observeReversePreMountStall(blocker: nil)` ⇒ techo LARGO,
  como la red del drenaje y la del congelado. En la VUELTA el único contador S9 vivo pasa a ser el del mismatch, y
  por eso `reverseVerifyOutcome(.networkTimeout)` **dejó de ser un par legal** desde `reverseVerify` (`.invalid`):
  dejar la rama viva sin emisor es código muerto que afirma lo contrario del ticket. **La IDA no cambia**
  —`driveVerify` es otra función y sigue agrupando red, sesión y `blocked`—, y eso es una decisión con test en las
  dos capas (`forwardVerify_networkTimeout_…` en el runner y en la máquina).
  **(b)** El testigo `MigrationRunner.lastReversePreMountExit` (`ReversePreMountExit`, molde de `ReverseClaimExit` y
  de `ForwardClaimRefusal`), que escribe `reportReversePreMountExit` y **solo al DEJAR la etapa**: bajo presupuesto
  no hay salida, así que el re-kick de 30 s no repite alerta mientras la vuelta sigue esperando. La `sequence` es lo
  que distingue una salida de ahora de la nota journaleada, igual que en el claim.
  **(c)** `CloudMigrationController.announceReversePreMountExit`, en `startReverse` y en `resume` —el toque,
  «Retomar» y el re-kick—, con la foto ANTES de llamar al runner. **Pasa el motivo por
  `ReverseUploadWaitingCopyLogic.abortNote`**, y ese término es la única diferencia con el helper del claim: aquí la
  salida puede ser la que pidió la persona («Cancelar y seguir en la nube» vive también en estas cuatro fases) y
  `L10n.Storage.ReverseAbort.note(for:)` agrupa `cancelled` con `stalled` ⇒ sin el filtro, cancelar a propósito
  sacaba una alerta de error. El testigo se queda FACTUAL y quién lo enseña lo decide un solo sitio.

- **La salida de la espera de la vuelta a iCloud deja el teléfono como la copia de la nube: lo que bajó el espejo no sube (2026-12-14).**
  Lote L21, tickets `reverse-cancel-pushes-what-the-mirror-imported-during-the-wait` y
  `reverse-mount-can-reimport-a-late-leader-identity`. Entre el montaje del espejo y el relanzamiento que sigue a una salida
  de `reverseUpload` (techo o «Cancelar»), el espejo importa de la zona —filas de otro corpus del Apple ID, valores viejos,
  filas que la persona borró en la nube y, con un líder desplazado que exportó tarde, otra identidad para filas que la nube
  conoce— y la reconciliación funde duplicados contra eso. El primer drain tras relanzar lo subía todo con HLC fresco a la
  nube, que era la copia limpia. Cinco cosas que no se tocan sin reabrirlo:
  (1) **la marca es `SyncCursor.reverseExitWindowOpen`, y se enciende en el MISMO save que journalea la salida**
  (`MigrationRunner.journalReverseUploadStep`; el journal y el cursor comparten contexto y store sync-meta). Encendida en
  otro save, un kill entre los dos dejaba la salida journaleada sin ventana y el motor la subía. La ventana es «lo
  posterior al cursor»: el último drain fue el previo al montaje, y en la espera nada drena;
  (2) **con la marca y el espejo aún montado en ESTE proceso, el drain no consume nada** (`mountAttachesMirror`, devuelve
  `false`): lo que el espejo importara hasta relanzar caería detrás del token nuevo, fuera de la ventana;
  (3) **no se traduce lo firmado por el espejo (`mirrorAuthorPrefix`) ni por la reconciliación
  (`CloudSyncEngine.reverseReconcileAuthor`, que firma `healDuplicates`)**, y las filas que esas transacciones INSERTARON o
  RE-IDENTIFICARON salen del store con el autor del motor (`reverseExitWindowPlan`). La re-identificada sale porque, dejada,
  el re-pull crearía al lado la fila con la identidad de la nube (el duplicado del caso 3). Una edición de la persona sobre
  una fila que sale tampoco sube: saldría como una fila a medias. Lo demás de la persona sube como siempre;
  (4) **al cerrar la ventana el cursor del pull vuelve a 0**, en el mismo save que apaga la marca: el apply SIEMPRE aplica
  (no compara con `SyncUnitClock`), así que el re-pull devuelve la versión de la nube de cada fila —valores, borrados,
  resurrecciones, referencias—. Con la traducción cortada la marca sigue: el drain siguiente continúa la ventana;
  (5) **fuera de una salida no cambia nada**: ni la ida ni el adopt ven la marca, y la reconciliación se traduce como
  cualquier autor. Se apoya, como el cierre privado y el linaje del relevo, en que el espejo firme todas sus importaciones
  (sin medir en device). Las filas ajenas que salen siguen en iCloud. Lo fija `YalaTests/VolverAICloudSinRestos/`
  (con el control sin la marca, que reproduce el bug) y `MigrationRunnerTests.reverseUploadExit_opensTheEngineExitWindow_inTheSameSave`.

- **La vuelta a iCloud de un teléfono nacido en la nube pregunta antes qué sumaría (2026-10-15; cuenta migrada, 2026-12-16).** Ticket
  `reverse-to-icloud-merges-prior-icloud-data-without-asking`, decisión A de Jürgen. «La cuenta nunca tuvo zona» no es
  «el iCloud del teléfono está vacío»: la zona es del Apple ID y el espejo baja lo que haya, de otra cuenta incluido.
  Cuatro cosas que no se tocan sin reabrirlo:
  (1) **«ajeno» es lo que el espejo bajaría como fila NUEVA**: registros de la zona del espejo de las entidades personales
  (menos tipos de cambio) cuyo `recordName` no está en `ANSCKRECORDMETADATA` del store local
  (`CKIdentityCapture.mirroredRecordNames`). La sonda del Welcome (`ICloudPersonalCorpus`) NO vale aquí: deja fuera los
  gastos de grupo y las cuentas de sistema, que eran lo único que había en el QA;
  (2) **sin respuesta no se empieza** (`ReverseICloudPriorDataLogic.gate`): `.failed` es `.cannotCheck` y `.noAccount` es
  `.needsICloud`, nunca `.proceed` — sin iCloud la vuelta esperaría a que la persona lo abra y el espejo sumaría entonces;
  (3) **«Empezar sin ellos» borra registro a registro, nunca la zona**: con metadatos locales del espejo, remontar sobre
  una zona borrada podría purgar el store local. Por eso **el conjunto de lo conocido se lee ESTRICTO**
  (`SQLITE_DONE`; una lectura cortada es `.unreadable`, nunca un conjunto parcial). Las comprobaciones de la vuelta van
  ANTES del borrado, y **la vuelta solo empieza con el borrado terminado** (`startReverseDiscardingICloudPriorData`);
  (4) **al SUMAR, las filas de grupo ajenas se suman**: no se borran de iCloud, porque pueden ser de otro dispositivo con
  ese Apple ID que sí tiene el grupo (su salida en la Bandeja: `prior-icloud-group-records-summed-without-their-group`).
  «Empezar sin ellos» sí se las lleva con lo demás, y el aviso lo dice.
  **Una cuenta migrada también pregunta desde el 2026-12-16** (card YAL-26, opción A de Jürgen del 14-dic): su zona era
  su corpus, pero otro dispositivo con el mismo Apple ID pudo escribir en ella después de la migración. Pregunta SOLO si
  la sonda encuentra registros que este teléfono no conoce, con texto propio (`VueltaCuentaMigrada.strings`,
  `ReverseICloudPriorDataLogic.Origin`). Y **la vuelta vuelve a preguntar justo antes de montar el espejo** si la
  respuesta tiene más de 24 h o la sonda cuenta más de lo aceptado (`beforeMount`, cableado en
  `MigrationRunner.reversePriorDataBeforeMount`): una vuelta retomada días después no suma lo nuevo sin preguntar.
  Mientras espera, la fase previa al montaje sigue con su techo. Lo fijan `ReverseICloudPriorDataTests`,
  `VueltaCuentaMigradaTests` y `ReverseICloudPriorDataUITests` (seams `-uitest-born-cloud-storage`,
  `-uitest-reverse-prior-icloud`, `-uitest-reverse-reask`).
