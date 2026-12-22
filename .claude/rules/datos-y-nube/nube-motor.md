---
description: Modo Nube: el par `.cloud` + `mirrorOffArmed`, el journal, el drain, el apply, el Merkle, los outbox y el coste en el hilo principal.
paths:
  - "Yala/Services/CloudSync/**"
  - "YalaTests/CloudSync/**"
  - "Yala/Utils/SwiftDataConfiguration.swift"
  - "Yala/Services/iCloudSyncService.swift"
  - "Yala/Services/ExchangeRateService.swift"
  - "Yala/Services/WidgetDataCache.swift"
---
# Datos y nube · El motor de sincronización

### Modo Nube · el par `.cloud` + `mirrorOffArmed`

- **El par que apaga el mirror NO se puede hacer atómico ni invertir: se enforcea en el CONSUMIDOR (C-1, commit `246a6939`).** `SwiftDataConfiguration.personalStoreDecision` monta el store personal mirror-OFF solo con el par COMPLETO (`storageMode == .cloud` **Y** `mirrorOffArmed`), y ese diseño es correcto: armar antes de que el `CloudMigrationMarker` exporte relanzaría con el mirror OFF y el marcador **jamás** llegaría a CloudKit (migración irrecuperable, SERIO-1). Tres salidas que parecen obvias y **están cerradas**: (1) **invertir el orden** deja la mitad `armado + .icloud`, y `CloudMigrationUIStateDeriver.derive` la lee como `needsRelaunch(.toCloud)` **sin mirar `storageMode`** ⇒ tras el relanzamiento el modo sigue `.icloud` ⇒ tarjeta «cierra y vuelve a abrir» **en bucle sin salida**; (2) **transaccionalidad**: `UserDefaults` no la tiene, dos `set` consecutivos nunca son atómicos; (3) **un tercer estado durable** («grant») convierte un estado sucio preexistente en uno *legal-looking*. ⇒ **El invariante real es operativo, no de escritura**: ningún estado durable puede tener `.cloud` + mirror-off SIN armar **en una fase journaleada ESTABLE**. Lo enforcea `MigrationRuntimeGate.canRun(phase:cloudWithMirrorOn:personalMountMismatch:)` (consumido por `CloudSyncRuntime.canRunDomain` a través de su variante `canRun(read:…)`, que con el journal ilegible no arranca — regla siguiente), con `StorageModePersistence.isCloudWithMirrorOn` como aserción y `writeCloudArmed` como escritor único del par. **Por qué importa y dónde muerde: `notStarted` ES fase estable** (device ADOPTADO, #30), así que un par a medio escribir —kill entre las dos keys del adopt (`runAdoptFlow`), o cierre de reversa a medias— dejaba pasar el gate con el mirror MONTADO ⇒ **motor de sync Y espejo de CloudKit escribiendo el mismo store**, sin ningún gate de fase que lo notara. En `.icloud` el predicado es `false` por construcción ⇒ inerte para el 99 % de usuarios de 2.x (pinneado en ambos valores del flag por `StorageModePersistenceTests`).

- **Un journal que no se deja leer NO es `notStarted`, y una lectura no escribe (2026-09-22).** Ticket
  `an-unreadable-migration-journal-reads-as-never-started`. Hasta ese día el `catch` del `fetch` de `MigrationState`
  devolvía `notStarted` en los DOS lectores (`MigrationPhaseStore`, `CloudMigrationController`), y `notStarted` es la fase
  estable más ancha: motor en marcha, BGTasks sin gate, remap emitido. El del controller además ponía a cero los seis
  motivos de la tarjeta —y `hasPendingReverseExit`, el freno de una vuelta nueva encima de una salida a medias—. Seis
  cosas que no se tocan sin romperlo:
  (1) **la lectura fallida es `JournaledPhaseRead.unreadable`, no un case de `MigrationPhase`**: ese enum se journalea con
  fixtures APPEND-ONLY y sus `switch` clasifican fases por las que la máquina PASA. Sin fila sigue siendo
  `.phase(.notStarted)`, que ahí sí es verdad;
  (2) **`MigrationPhaseStore.currentPhaseRead` devuelve la LECTURA**, y el nombre viejo (`currentPhase`) no existe a
  propósito: un getter de `MigrationPhase` al lado es la trampa puesta para el consumidor siguiente. Los siete deciden
  hacia el lado que no concede, cada uno con su variante `read:` pura — BGTasks con la disciplina TRANSITORIA
  (`BGTaskMigrationGate.decide(read:)`: el lector suspende y el escritor exige quiescencia, así que con quiescencia
  CORRE), motor parado (`MigrationRuntimeGate.canRun(read:)`), remap bloqueado, drenaje iKV sin drenar
  (`PrefsCutoverDrain.isLeaderPostRelaunchPhase(_ read:)`);
  (3) **la ventana de captura de identidad se APLAZA, no se decide** (`identityCaptureDerivationPending`): encenderla por
  las dudas contradice «no se enciende globalmente» y un prewarm la encendería en medio parque; dejarla apagada pierde la
  identidad de lo creado en la ventana, porque el flag vive en memoria y solo se deriva en `configure`. La primera lectura
  buena de `currentPhaseRead` hace la derivación, **y cada primer plano la provoca**
  (`deriveDeferredIdentityCaptureIfNeeded`, desde `AppBootstrapper.handleBecameActive`): en `.icloud` —casi toda la
  ventana— ni el motor ni el remap ni el drenaje llegan a leer la fase, y sin ese hook la lectura buena esperaba a un
  BGTask. El swap de persona suelta el pendiente;
  (4) **el controller tiene UN lector** (`readJournal()`) sobre una función pura (`MigrationJournalRead.read`) cuyo caso
  `.unreadable` no lleva valores: la rama ilegible solo marca `isJournalUnreadable` —rastro en la TRANSICIÓN, porque la
  pantalla lee cada segundo— y los seis motivos conservan el último valor leído. `readJournalDecisionInputs()` devuelve
  `nil` y `resumeIfNeeded`, `rekickIfParked` y `startRuntimeIfStable` no deciden nada, y `startMigration`/`startReverse`
  vuelven a leer antes de empezar (sus confirmaciones cuelgan de la RAÍZ de la pantalla y sobreviven al cambio de
  estado). **El re-kick de cada primer plano refresca** una pantalla que se quedó en `.journalUnreadable` y ya lee, **y
  arranca el motor si quedó `.idle` con la fase estable**: un arranque ilegible deja `CloudSyncRuntime` en `.idle`, que
  ni `handleBecameActive` re-evalúa ni el boot vuelve a mirar, así que un teléfono en la nube se quedaba sin sincronizar
  hasta relanzar, con «Todo sincronizado» en pantalla (lo cazaron dos lentes de la review). Solo `.idle`: `startShared`
  re-arranca todo lo que no sea `.running`, y un `.stoppedUntilRelaunch` no se toca;
  (5) **la pantalla tiene su estado, `CloudMigrationUIState.journalUnreadable`**: tarjeta honesta, ningún botón que mueva
  los datos y la sección de Grupos conservada (como `.failed`: puede durar). El relanzamiento de IDA sigue ganando porque
  no mira la fase (`needsForwardRelaunch`, un solo sitio para las dos derivaciones). `canCancelMigration` y
  `canCancelReverse` dan `false` mientras dure: `journaledPhase` es la última fase LEÍDA y sin ese término el `.onChange`
  no bajaría un diálogo abierto. **No cuenta como `isEngaged`** (`StorageRowGateLogic.isEngaged`, `switch` exhaustivo,
  el único sitio de ese término): con el `!= .idle` de antes abría la fila bajo el kill a quien nunca empezó y apagaba
  `abortIfCloudEntryClosed`. **El Welcome lo lee como «sin dato en este tick»** (`CloudWelcomeSignInFlow.phase` devuelve
  `nil` y la pantalla se queda como estaba): un `.error` ofrecía volver al chooser con el adopt quizá aparcado y un
  «Reintentar» que repetía el sign-in entero; el `claimBlocker` del runner sí gana;
  (6) **los cuatro `try?` de la pantalla, uno a uno**: la cola que no se cuenta ofrece firmar SIN cifra
  (`pendingUploadCount == nil`), el mapa que no se cuenta es `ReverseEligibility.mapUnreadable` (el born-cloud de este
  dispositivo sigue elegible: no necesita el mapa), «Ver qué migraría» no enseña ceros inventados
  (`MigrationDryRunPreview.unreadable`) y el marcador que no se cuenta se lee «no hay», que es el lado seguro por la regla
  de las dos capas de «Migrar». Lo fija `MigrationJournalUnreadableTests` (lógica pura con control positivo y el cuerpo
  entero de cada rama) y el XCUITest `StorageJournalUnreadableUITests` (seam `-uitest-migration-journal-unreadable`).
  **Y una fila que se lee pero no se ENTIENDE también es `.unreadable` (2026-09-25,
  `an-undecodable-migration-phase-reads-as-never-started`).** `readPhase()` y `readPendingEffects()` rellenan con
  `notStarted` y `[]` cuando un blob presente no decodifica —el único camino real es un DOWNGRADE desde un build con un
  case nuevo, que los fixtures APPEND-ONLY no pueden impedir—, y esos rellenos conceden. El testigo es UNO,
  `MigrationState.isJournalUndecodable` (fase, pendientes y pendientes del origen de la vuelta, más los dos raw cuyo
  relleno concede: `forwardClaimIntentRaw` → `.adoptIfExisting` y `reverseOriginRaw` → `.done`, con su `nil` legítimo
  fuera), y lo consultan los dos
  lectores y el runner. **El runner para y NO toca la fila**: hasta ese día la «normalización» M1 la reseteaba a
  `notStarted` sin pendientes en cada entrada, lo que borraba una migración en vuelo y hacía cosmético cualquier arreglo
  de los lectores (el primer `resume()` dejaba la fila en `notStarted` de verdad). El chequeo va en `runGuarded`, no en
  cada entrada: una entrada pública nueva lo hereda sin acordarse. La salida es actualizar Yala; el build que escribió la
  fila la retoma donde estaba. **Si añades un blob Codable al journal, entra en `isJournalUndecodable`.** Lo fijan
  `MigrationJournalUndecodableTests` y la §17 de `MigrationRunnerTests` (seis entradas × cinco campos, con control y un
  pendiente CONOCIDO sembrado: sin él la columna de la fase pasaba sola, porque el relleno `notStarted` ya cortaba).

- **Un guard que lee el controller de migración falla ABIERTO sin controller: lee también el journal (2026-09-26).** Ticket
  `apple-id-change-boot-check-runs-before-the-migration-guard-can-see`. `CloudMigrationController.shared` es `nil` antes del
  paso 14.6 del arranque, sin backend configurado (`configureShared` no lo crea nunca) y en la ventana del swap de persona,
  así que `(shared?.uiState ?? .idle) == .idle` concede justo ahí. La comprobación del cambio de Apple ID —que ofrece cerrar
  la sesión privada y borrar lo local— corría en el arranque delante del 14.6 y no tenía protección. Ahora corre detrás
  (14.65) y decide `AppleIDChangeCloseLogic.migrationAtRest`: controller, si existe, en `.idle` y sin `isWorking` **y** el
  journal derivado por la MISMA función que la pantalla (`CloudMigrationUIStateDeriver.derive(read:)` con
  `MigrationPhaseStore.currentPhaseRead` y los insumos de `refresh()`) en `.idle`; ilegible no concede. **`isWorking`
  cuenta porque `uiState` solo se repinta en `refresh()`**: un adopt o una ida recién arrancados siguen en `.idle` con el
  runner trabajando. Y **se re-evalúa tras cada `await`** antes de decidir: el `resumeIfNeeded` del 14.6 corre durante
  el viaje a CloudKit. **Un guard nuevo que proteja algo destructivo de una
  migración en vuelo no usa `?? .idle`**: pasa por esa función o lee el journal igual. Lo que el journal de fase no ve sin
  controller es el efecto del adopt pendiente (`notStarted` + `.adoptBackendAccount`): solo pesa sin backend configurado
  (no hay adopt) o en el swap. Lo fijan `AppleIDChangeMigrationAtRestTests` y los scans de `AppleIDChangeWiringTests`.
  **Desde el 2026-09-27 el mismo predicado para también el ESCRITOR del cierre privado** (ticket
  `private-sign-out-proceeds-with-a-migration-in-flight`): `CloudSessionSignOut.blockIfMigrationNotAtRest`, al empezar el
  cierre, al entrar en `finalizeSessionExit` (por donde retoman los cierres bloqueados) y pegado al arm sin `await`, en
  las tres celdas por archivos. **Solo-grupos incluida, y la primera versión la excluía**: nada impide migrar desde esa
  sesión (la fila y «Migrar a la nube» no miran la marca del eje). Las lecturas viven en UN sitio, `MigrationRestReading.live`, y la oferta lee por ahí; el motivo lo
  elige `CloudSignOutFlowLogic.migrationBlockReason`, que devuelve `nil` exactamente cuando la oferta del Apple ID dejaría
  cerrar (`.migrationInFlight` manda a «Dónde viven tus datos»; `.migrationUnreadable`, no, porque con `.journalUnreadable`
  esa fila no se enciende). **Desde el 2026-10-06 los dos lectores leen `migrationAllowsPrivateSessionClose`** (ticket
  `apple-id-change-check-stays-off-after-a-failed-migration`, decisión A): reposo, **o** una ida en `failedRollback` ya
  asentada (`migrationFailedAndSettled`: controller sin trabajar y en `nil`/`.failed(.migration)`, derivación del journal
  en `.failed(.migration)`, sin efectos pendientes, modo `.icloud`). Tres cosas que no se tocan sin reabrirlo:
  (1) **«sin pendientes» sale del MISMO fetch que la fase** (`MigrationPhaseStore.currentJournalRead`,
  `JournaledMigrationRead`; `MigrationRestReading.journalHasPendingEffects`): un `.rollback` o un `.persistICloudMode` sin
  ejecutar lo ejecuta el resume del arranque, y hasta entonces el fallo no está asentado. Ilegible cuenta como pendiente;
  (2) **`migrationAtRest` se queda ESTRICTO**, porque tiene un tercer lector que borra con otra lógica: el borrado pendiente
  del iCloud privado del arranque (`ContentView`, `lateWipeLaunch`, `waiverLapses`). Con el ancho, tras un fallo ese borrado
  se reanudaría solo y la renuncia de «Activar la nube sin borrar» caducaría con «Reintentar» a la vista. **Desde el
  2026-10-08 ese lector lee las DOS piezas por separado, del mismo `MigrationRestReading`** (ticket
  `late-icloud-wipe-stays-frozen-after-a-settled-failed-migration`, decisión B de Jürgen): la caducidad de la renuncia sigue
  con el estricto, y `lateWipeLaunch` recibe además `migrationFailedAndSettled`, con el que deja de congelar y vuelve a
  PREGUNTAR (nunca reanuda; con la renuncia puesta, `.holdForWaiver`). No le pases el ancho: fundiría los dos usos otra vez.
  **Un lector nuevo elige cuál de los dos pregunta**, no hereda el ancho por defecto;
  (3) **cerrar tras el fallo no deja estado incoherente por construcción**: el borrado del arranque se lleva el archivo
  sync-meta, y con él el journal, así que ni «Reintentar» ni el fallo viejo vuelven. Lo fijan
  `PrivateSignOutMigrationGuardTests`, `AppleIDChangeFailedMigrationCloseTests` y el XCUITest
  `SessionExitsPerCellUITests#test_privateCell_C_signOutAfterAFailedMigrationWithNothingPending_isNoLongerStoppedByIt`
  (seam `-uitest-migration-failed`, que finge la fila en los DOS fetch de producción).

- **El push-all del cierre de sesión también pasa por el candado del motor, y «pendiente» incluye el History (2026-09-25).**
  Ticket `sign-out-push-all-runs-a-sync-cycle-past-the-migration-gate`. `syncCycle` no mira `canRunDomain()`; su único
  llamador de producción es el push-all del cierre en la nube, y con el journal ilegible, una fase transitoria o el espejo
  montado corría drain + push + pull que el motor no podía correr. Tres cosas que no se tocan sin reabrirlo:
  (1) **el candado se consulta antes de CADA ciclo** (`CloudMigrationController.pushAllForSignOut`), no solo al entrar;
  (2) **cerrado, sin drain y sin red**, y decide `CloudSignOutFlowLogic.pushAllVerdictWithoutEngine`: sigue al borrado —que
  es la salida del estado: se lleva sesión, sync-meta y la fila del journal— solo sin filas vivas **y** sin ediciones
  personales en el History que ningún drain capturó (`CloudSyncEngine.hasUncapturedPersonalChanges`, SOLO LECTURA: no crea
  el cursor). Mirar solo el outbox borraba en silencio lo editado con el motor parado, que en `.reverseFailedRollback`
  pueden ser días. La ventana es la del drain siguiente —desde el 2026-09-26, con su respaldo de token roto
  (`HistoryTokenFallbackLogic`); hasta ese día un token roto era `nil`—, y un fetch que lanza es `nil` y bloquea;
  (3) **con pendientes bloquea con el motivo del candado** (`engineStoppedReason(read:)`, desde el 2026-09-25): su aviso
  nombra la salida real y no la conexión (`cloud-signout-with-the-engine-stopped-says-check-your-connection`). Y con el
  candado abierto, el paso 1 del cierre separa la subida que no llegó y la sesión caducada con el testigo del motor
  personal (`CloudSyncRuntime.stoppedByFailedUpload(for:)`, `cloud-signout-collapses-the-personal-push-all-reason-into-permanent`). Grupos no entra: su canal corre su propio loop justo
  con el candado personal cerrado. Lo fija `CloudSyncRuntimeTests` (`signOutPushAll_*`, `uncapturedProbe_*`).

- **Y con el motor abierto, el outbox a 0 tampoco prueba nada: se relee el History, y la purga ya no lo borra (2026-09-26).**
  Ticket `personal-sign-out-reads-an-unfinished-drain-as-nothing-pending`, gemelo personal de
  `groups-drain-failure-reads-as-nothing-pending`. El drain del ciclo no viaja en su outcome: uno que aborta hace
  `rollback()` y la edición queda solo en el History, y el cierre salía `.drained` hacia el borrado. Cinco cosas que no se
  tocan sin reabrirlo:
  (1) **tras el ciclo, `.drained` y el bloqueo por App Attest se releen con la sonda**
  (`CloudSignOutFlowLogic.personalVerdictAfterProbe`). El attest y, desde el 2026-09-28, la sesión caducada entran porque son
  los dos bloqueos que el paso 1 deja seguir perdiendo las filas del aviso, y una edición fuera del outbox no sale en él
  (molde `attestBlockAfterRecapture`).
  Con `true` o `nil` **se da otra vuelta** mientras quede tope. **Lo que separa «el drain abortó» de «algo escribió
  después del drain» es el testigo del ciclo desde el 2026-10-05** (`CloudSyncRuntime.stoppedWithUnfinishedCapture(for:)`:
  el drain del paso 1 devolvió `false` o cortó la traducción, `CloudSyncEngine.lastDrainCutTranslation`; ticket
  `personal-drain-that-always-aborts-blocks-cloud-sign-out-with-a-wait-a-moment-copy`). Con el drain sano, lo de fuera lo
  cura la vuelta siguiente y la última sale `.transient`. Con el drain atascado sale `.personalCaptureUnfinished` —texto
  sin plazo: cerrar y abrir, o actualizar—, y el attest y la sesión caducada **conservan su motivo** (también con el
  outbox vacío: el `.drained` se relee con el motivo del ciclo). Entonces el aviso de la pérdida cuenta y deja aceptar
  también los cambios del History (`PersonalLoss`, `PersonalLossAcceptance`, clave por cambio de
  `uncapturedPersonalChangeKeys`), y el recuento final, con la pérdida aceptada, los relee pegado al borrado
  (`residualUncapturedAllowsSignOut`). El push-all arrastra el testigo entre vueltas (`captureUnfinishedAfterLap`: un
  `.coalesced` conserva el de la última real) y, con él encendido, un `.blocked(_, .transient)` también se relee y da sus
  vueltas hasta el tope. El resto de bloqueos no pregunta;
  (2) **la purga del History no borra lo que el drain no consumió** (`purgeHistoryOnce`). Cortaba en `now` con la
  premisa «el drain ya consumió todo», falsa en tres casos medidos: un drain que aborta, una traducción cortada y lo
  escrito después del último drain del ciclo. Se lo llevaba antes de que ningún drain lo viera, el cambio no subía nunca
  y al cierre le borraba la prueba. Ahora el corte es el menor de `now`, el ancla (`SyncCursor.lastDrainedTxAt`) y el
  timestamp más viejo de lo que queda **por TOKEN** sin consumir: el drain ordena por token y la purga por timestamp, y
  con un reloj que retrocedió lo no consumido puede quedar por debajo del ancla. Sin ancla o sin token legible no purga.
  La transacción del token ya no se purga, así que el fetch por token deja de caducar en cada ciclo;
  (3) **la sonda lee la ventana del drain siguiente**: su respaldo de token roto (`HistoryTokenFallbackLogic`; sin él,
  con el token purgado por la regla vieja la sonda decía «no se sabe» para siempre en un teléfono quieto) y su paso 3-bis
  (mientras `historyTokenValidated` sea `false` suma lo posterior al ancla: un token de otro mount excluye lo nuevo sin
  lanzar);
  (4) **precio aceptado**: el ancla solo avanza con transacciones del store personal, así que el History de Grupos y de
  sync-meta espera a la siguiente — en uso normal, el tipo de cambio de cada día (`ExchangeRateService.updateTodayIfNeeded`).
  Y la frontera del slack del respaldo puede dar un «sí» de más hasta que el drain siguiente re-ancle el token;
  (5) **residuales con ticket**: la re-verificación del paso 4, tras el teardown, sigue contando solo el outbox cuando no
  hay pérdida aceptada (`cloud-sign-out-final-recount-misses-edits-left-only-in-history`). El gemelo de Grupos con el drain
  atascado se cerró el mismo día (regla «Y el drain tampoco», bullet del drain de Grupos). Un drain que
  aborta UNA vez con el attest o la sesión puede sacar el aviso de la pérdida y, aceptado, volver a sacarlo con las filas
  que el drain capturó después: avisa de más, no pierde nada. Lo fijan en `CloudSyncRuntimeTests`
  `personalVerdictAfterProbe_table`, los `signOutPushAll_*` de este ticket, los `purgeHistoryOnce_*` y los
  `uncapturedProbe_*`.

- **En el apply del pull, «no pude leer» NUNCA es «no hay nada» (2026-09-22).** La lectura LANZA y la página no
  se aplica. Ticket `apply-overwrites-a-pending-local-write-without-its-guards`. Todo lo que `applyPage` lee
  para no pisar datos lanza si el fetch falla, y el `catch` que ya existía hace rollback, devuelve `false` y el
  cursor no se mueve ⇒ `.transient` y reintento con el backoff del ciclo. Son: `buildPendingGuards` (un guard
  PARCIAL es peor que ninguno porque parece uno: deja que un remoto pise una escritura pendiente y el drain la
  lava bajo HLC fresco), `existingQuarantineRows` (vacío ⇒ cuarentenas duplicadas, y una versión vieja sin retirar; se lee si la
  página trae algo que cuarentenar O si el testigo `quarantinePendingCount` es > 0 — desde el 2026-10-08, así que con
  una fila pendiente una cuarentena ilegible para TODAS las páginas), la búsqueda de la fila (`find*`: «nil» haría un tombstone no-op con el cursor avanzado, o un
  born-remote DUPLICADO), `findSyncIdentity` y el reloj por unidad (`SyncUnitClockStore.upsertChecked`/
  `deleteChecked`: sin `.unique`, un `nil` inserta un SEGUNDO reloj que el reconciler de transferencias puede leer).
  Fuera de `applyPage`: `drainQuarantineOnce` no drena con el guard ilegible, y `deleteLiveRows` lanza ⇒
  `sweepZombies` hace rollback y devuelve `.transient` (antes «0 borradas» daba el barrido por hecho).
  **La trampa para el próximo llamador:** en `EntityApplyMap` conviven `find*` (lanza) y `fetch*` (`lenient`:
  convierte el fallo en `nil`). Quien DECIDE crear o borrar una fila usa `find*`; `fetch*` queda para leer una
  señal. El reloj por unidad del DRAIN dejó de ser tolerante el 2026-09-23 (regla «Y el drain tampoco», más abajo).
  Seams: `CloudSyncEngine._testThrowOnApplyRead` y `EntityApplyMap._testThrowOnFetchOf` (ESTÁTICO:
  resetéalo en `defer` y cuenta con que los tests corren con el paralelo apagado).

- **Un importe o una tasa no finitos que bajan por el pull van a CUARENTENA, no al `@Model` (2026-10-08).** Ticket
  `wire-decoder-accepts-non-finite-money`. Postgres sirve un `NaN` de un `NUMERIC` como el string `"NaN"` y
  `Double(String)` lo aceptaba; entraba, rompía los totales y no podía volver a subir (`Canonc1Codec` lo rechaza al
  emitir). Cinco cosas que no se tocan sin reabrirlo:
  (1) **`WireValueDecoder.double` devuelve `nil` para todo no finito**, con el criterio del emisor (`isFinite`), e
  `isNonFiniteNumber` dice que el `nil` fue por eso. `int` tampoco aborta ya con `nan`/`inf`/fuera de rango;
  (2) **el delta va ENTERO a `SyncQuarantine`**, no se aplica «sin la columna»: un born-remote nacía en 0 USD y una
  fila existente mezclaba dos versiones del grupo `money`. Qué es dinero lo dice el applier (`ColumnApplier.isMoney`,
  puesto por `Apply.moneyReq/moneyOpt`); **una columna de dinero nueva que no pase por esos dos factories se queda
  fuera**, y `NonFiniteMoneyApplyTests` lo caza contra las columnas `decimal_fixed` del manifest;
  (3) **una versión posterior de la fila la retira** (upsert o tombstone, mismo `syncID`, `serverSeq` menor), en el
  mismo save y moviendo el testigo. El pull trae solo la versión vigente de cada fila: lo de antes ya no es la fila, y
  conservarlo apagaría el Merkle de esa tabla (`quarantinedTables`) para siempre;
  (4) **`drainQuarantineOnce` lo SALTA**: la tabla está cableada, pero re-aplicarlo es justo lo que la cuarentena evita;
  (5) **Grupos no tiene cuarentena: salta el delta con rastro** (`groupsApplyNonFiniteMoney`); en la meta del grupo
  solo deja sin tocar `budget_limit_amount`, porque `nil` quitaría el presupuesto. Residuales: un gasto saltado cuyos
  repartos nuevos sí se aplican deja un saldo finito que no cierra; una fila de la cuenta A en cuarentena sobrevive al
  cierre de sesión y apaga el Merkle de esa tabla para la cuenta B. Canario `cloudSyncPullNonFiniteMoney`.

- **Y las refs colgadas tampoco (2026-09-23).** Ticket `dangling-ref-repair-is-lost-when-its-row-cannot-be-read`. El
  `SyncDanglingRef` es el ÚNICO sitio que guarda el UUID del destino de una ref singular (no tiene espejo CSV), así que
  toda lectura que decide sobre él es de las de arriba:
  - **Pase final**: `reresolveDangler` lee la fila y el destino con `find*`, y una lectura que lanza devuelve
    `DanglerOutcome.unreadable`, que CONSERVA el dangler. `.rowGone` es solo la ausencia leída de verdad; antes un
    fetch fallido se leía `.rowGone` y, con la base entera ilegible, se borraban todos los danglers de golpe. Un
    dangler ilegible no frena a los demás del pase: son independientes, y el pase se reintenta en cada ciclo. Deja
    rastro con `CloudSyncBreadcrumb.danglersUnreadable(count:)`, no con `applyPageFailed`: el pase guardó y el cursor
    no está atascado.
  - **Appliers**: `ColumnApplier.apply` es `throws`, y `resolveRef`, `clearDangler`/`registerDangler` y las lecturas
    M2M (`findTags`, `findAccounts`, `findSubcategories`) lanzan ⇒ se tira la página entera. No basta con «no pisar la
    ref»: el cursor avanzaría con el valor del wire sin aplicar ni apuntar. Los únicos llamadores de los appliers son
    `applyPage` y `drainQuarantineOnce`, los dos con rollback. **Un applier nuevo que lea algo usa una lectura que
    lanza**, y un llamador nuevo de los appliers tiene que envolverlos en un save con rollback.
  - La trampa que esto cierra, para no reabrirla: tragado el fetch del registro, la nota NUEVA no se escribía (fila sin
    ref y sin rastro del destino) o la VIEJA se quedaba viva, y al llegar su destino el pase final re-adjuntaba una
    relación que el wire ya había cambiado. Un `nil` tolerante ahí daría además un dangler DUPLICADO (no hay `.unique`).
  - **Intercambio aceptado**, el mismo de #216: una tabla que NUNCA se deja leer deja el pull en `.transient` (backoff,
    tope 300 s) en vez de avanzar degradado. Con los tags el CSV salvaba casi todo; ahora esa página espera.
  Lo fijan los casos con el seam y control positivo de `SyncApplyEngineTests` (entre ellos, las 18 ramas del pase y
  los 25 appliers que leen, uno a uno y con un scan de su zona: un `fetch*` tolerante compila limpio porque sigue vivo
  para `liveRowExists`), `CloudSyncWiredEntitiesTests` y `SyncQuarantineDrainTests`.

- **Y el drain tampoco (2026-09-23).** El reloj por unidad se LEE antes de escribir, el drain que falla deshace lo
  suyo, y quien decide algo leyendo el outbox pregunta si el drain terminó. Ticket
  `drain-duplicates-the-unit-clock-when-its-row-cannot-be-read`. El drain, `enqueueSnapshotRows` y `emitIdentityRemap`
  leían el `SyncUnitClock` con `row`, que convierte el fallo en `nil`: el upsert insertaba un SEGUNDO reloj para el
  mismo `syncID` (sin `.unique`) y el tombstone dejaba el viejo vivo. Cinco cosas que no se tocan sin romperlo:
  - **Leer antes de escribir, no escribir y deshacer.** Los tres pasan por `SyncUnitClockStore.prepareWrites`, que lee
    el reloj de cada `syncID` del lote y LANZA antes de la primera inserción; `PreparedWrites.apply` ya no lee ni lanza,
    y una segunda escritura del mismo `syncID` ve la primera sin volver a leer. Así da igual si el llamador hace
    rollback: `enqueueSnapshotRows` no lo hace y su contexto puede llevar ediciones del usuario.
  - **No hay `upsert`/`delete` que traguen el error**: se retiraron. Quien decide insertar o borrar un reloj usa
    `upsertChecked`/`deleteChecked` o el lote; `row` y `unitHLC` quedan para LEER una señal (el reconciler).
  - **El rollback del drain cubre los pasos 6-7 y nada más** (save del outbox y del cursor): desde el barrido del paso 2,
    que guarda todo lo pendiente, lo único sucio en el contexto es del drain. En el `catch` general borraría ediciones
    del usuario sin guardar si fallara el propio barrido, y eso no tiene seam: lo fija un scan que empareja llaves en
    `DrainUnitClockUnreadableTests` (el `do` del rollback abre DESPUÉS del barrido y encierra los dos saves; ningún
    rollback dentro de `sweepAndBuildLookups`). **Si falla el save del OUTBOX se retiran también sus entradas del
    espejo**, que se escriben antes a propósito (Q3): sin eso, `rehydrateOutboxFromMirror` —diff incondicional en cada
    arranque— re-insertaba y subía unas filas deshechas. Si falla el del cursor, las filas ya están en disco y su espejo
    se queda: es la semántica de un kill entre 6 y 7.
  - **`drainOnce` devuelve si terminó, y es la pieza que más cuesta ver** (lo cazó la review, en MI fix): antes, un
    save del outbox fallido dejaba sus filas SUCIAS en el contexto, y un fetch del outbox las veía; con el rollback ya
    no están ni ahí. ⇒ quien lee el outbox tras un drain para decidir algo no puede seguir con `false`: el pull no
    aplica la página (el guard D-1 no vería la edición y la pisaría), el drenaje de cuarentena del arranque espera, y
    la verificación, la reconciliación del líder, el drenaje de la vuelta y la subida del snapshot salen como avería
    LOCAL (`.blocked(.localFailure)` o el `notWired` retomable del líder), igual que con el outbox ilegible. **Un
    llamador nuevo de `drainOnce` que lea el outbox después, lo comprueba**; el scan
    `drainCallersThatReadTheOutbox_checkThatItFinished` cuenta los que no lo hacen, cada uno con su porqué. `true` no
    cubre la traducción cortada: ticket `clock-drift-aborted-drain-lets-the-pull-overwrite-untranslated-edits`. Desde
    `personal-clock-rollback-wedges-the-drain-forever` la deriva del reloj ya no la corta; solo un año fuera de rango
    (seam `_testThrowOnClockStamp`).
  - **El de Grupos también devuelve si terminó (2026-09-26), y ahí la traducción cortada SÍ es `false`**
    (`GroupsSyncClient.drainOnce`, ticket `groups-drain-failure-reads-as-nothing-pending`). Sus lectores no son el
    pull sino gestos que BORRAN —cierre, desasociar, «Empezar de cero»—, y lo que queda detrás del corte es justo lo
    que se perdería. No lo llaman a pelo: pasan por la captura de salida (`captureLocalWritesForExit`: rehidratar el
    espejo → drenar → barrer) y deciden con `CloudSignOutFlowLogic.groupsCaptureVerdict`, que con el outbox a 0 exige
    además la captura completa y el espejo sin entradas fuera del outbox (salvo con la captura atascada, que desde el
    2026-10-05 cicla en vez de salir: ver unas líneas más abajo). **Un gesto nuevo que borre el outbox o el
    espejo de Grupos pasa por ahí**, y el push-all re-captura tras cada ciclo que lo deja a 0: el drain del ciclo no
    viaja en su outcome. Con la traducción cortada tampoco se re-ancla el token (saltaría el corte).
    **Desde el 2026-10-05 esa captura da sus vueltas, y una atascada no quita la salida de perderlos** (ticket
    `groups-drain-that-always-aborts-takes-the-loss-exit-away`, gemelo del personal). Cuatro cosas que no se tocan sin
    reabrirlo: (1) **toda captura de una salida pasa por `CloudSessionSignOut.captureGroupsForExit`** salvo el pre-check
    síncrono del alert (`groupsOutboxIsSettledEmpty`): **reintentos espaciados con espera creciente durante varios segundos,
    con el mismo cambio fallando** (decisión de Jürgen; las esperas son `groupsExitCaptureRetryDelays`, 0,5 · 1 · 2 · 4 s).
    Tras cada intento fallido lee la sonda de solo lectura `GroupsSyncClient.uncapturedGroupsChanges` (la ventana del drain
    siguiente, con su 3-bis; sin cursor, el History entero), y es `.stuck` solo si ALGÚN cambio siguió fuera en TODOS los
    intentos con el History leído en cada uno (`groupsExitCapture`): un fallo pasajero que se cura dentro de los reintentos,
    un History ilegible o lo de fuera que cambia de intento en intento son `.unfinished` y no abren la salida del atasco.
    Cada intento tras una espera vuelve a mirar la quiescencia del import (sin ella corta); con el atasco ya probado en el
    gesto basta un intento con alguno de esos mismos cambios fuera (`groupsCaptureStillStuck`); (2) **atascada, el motivo que abre la salida
    se conserva** (`lossBlockAfterRecapture`), el push-all **cicla aunque el outbox esté a 0** para saber la causa, y tras un
    ciclo que lo vacía decide `stuckCaptureVerdict` con el último ciclo REAL (uno `.coalesced` no decide): el motivo del
    ciclo si abre la salida, los cambios de otra cuenta si quedan filas retenidas en el outbox o el History apunta a otra
    cuenta (`uncapturedPointsToAnotherAccount`: TODO lo de fuera ajeno o sin dueño, o ALGO de otra cuenta CONCRETA según
    `SessionSignInLog`; lo «sin dueño» mezclado con lo propio es ruido de la sonda y no abre nada) —desde el 2026-10-05,
    ticket `stuck-groups-drain-hides-held-rows-of-another-account`: hasta ese día el outbox no se miraba y las dos causas
    salían de una en una; un recuento de filas ajenas que falla (`Int.max`) o un History ilegible no prueban nada y no abren
    la salida—, y entonces la oferta pierde lo ajeno y lo atascado y su texto nombra las dos causas
    (`GroupsLoss.readsUncaptured` decide el texto en cierres, Welcome —también al invitado, sin salida— y «Empezar de cero»;
    el desasociar, `DetachBlockedNotice`), y si no
    `.groupsCaptureUnfinished` sin salida — un teléfono con attest y sesión no
    la tiene, decisión A de Jürgen; su texto no promete plazo, dice cerrar y abrir Yala o actualizarla (opción A del
    2026-10-05). Llega a los tres gestos, y la puerta de Grupos del Welcome necesita su rama: su catch-all no es exhaustivo;
    (3) **el aviso cuenta el History**: lo que se pierde son dos mitades (`GroupsLoss`, y una tercera en
    `FreshStartGroupsLoss`), lo aceptado las cubre por clave (`CausedLossAcceptance.uncaptured`) y los recuentos pegados al
    borrado —los dos de los cierres, el de la celda C pegado al arm y el cinturón de «Empezar de cero»— lo releen. **Sin
    cifra no hay oferta** (2026-10-05, decisión A de Jürgen, ticket
    `stuck-groups-loss-without-a-count-covers-own-edits-made-after-the-notice`): la oferta RELEE el History y esa lectura
    puede fallar aunque la captura lo leyera bien; con un motivo que abre la salida y esa mitad en `nil`, las cuatro ofertas
    (celda C, paso 2 de la nube, `pushGroupsForSignOut`, `settleFreshStartBlock`) enseñan `.groupsCaptureUnfinished` sin
    salida (`CloudSignOutFlowLogic.groupsLossShownReason`), y lo aceptado con esa mitad sin leer ya no cubre ningún cambio
    nuevo (`historyHalfCovers`, antes `groupsHistoryHalfCovers`; las filas y el espejo siguen con `lossHalfCovers`). **Una oferta nueva de grupos pasa
    por esa función.** La celda C cuenta su oferta con lo aceptado todavía puesto, a propósito: así lee el History aunque su
    captura terminara, y la comprobación pegada al arm —que no captura— ve un cambio apuntado tras el aviso. La mitad personal
    sigue la misma regla desde el 2026-12-08 (lote L23, `personal-loss-without-a-count-covers-own-edits-made-after-the-notice`):
    sin cifra, `personalUploadBlockDecision` bloquea sin salida (sin sesión, con «vuelve a entrar») y `PersonalLossAcceptance`
    usa `historyHalfCovers`; (4) **el
    History solo se lee con la captura atascada** (o con lo aceptado sobre una): sin cursor de Grupos la sonda lee el History
    entero, y en un teléfono con grupos de la era CloudKit contaría ediciones que nunca suben. Lo pasajero sigue sin salida:
    los reintentos que no prueban el atasco y la captura que terminó con el espejo fuera del outbox. El ciclo del push-all es sustituible en los
    tests (`GroupsExitWitness.cycle`). Lo fija `GroupsStuckDrainLossExitTests`.
  - **Y el drain de Grupos estampa con `HLCClock.sendLocal(eventTime: tx.timestamp)`, no con `send` (2026-09-26,
    ticket `groups-clock-rollback-wedges-the-drain-forever`).** Con `send`, un reloj lógico persistido más de 5 min por
    delante de la transacción (la hora del iPhone adelantada y devuelta) lanzaba la deriva en la MISMA transacción en
    cada vuelta: la fecha de la transacción no sube y el reloj lógico no baja. Nada de grupos subía y las tres salidas
    se bloqueaban con un «inténtalo en un rato» que esperando no se cumplía. Tres cosas que no se tocan sin reabrirlo:
    (1) **no vuelvas a `send` ni a `max(tx.timestamp, ahora)`**: el primero encalla; el segundo rompe el determinismo del
    que depende el dedup `(syncID, hlc, op)` de un re-drain (lo fija `drain_stampsWithTheTransactionTime_notWithNow`,
    con el `now` del cliente tres días por delante: en el régimen adelantado `max(l, pt)` da `l` y no distingue las dos
    variantes); (2) **el contador agotado avanza 1 ms** en vez de lanzar: con el reloj meses por delante los 65 536
    valores se gastan; (3) **`send` no cambia**: lo usan la subida del snapshot, el remap de identidad y el banco de
    vectores, y esos consumidores tratan su deriva como pasajera a propósito. **El precio lo acota el servidor desde
    el 2026-10-07** (regla «Todo HLC guardado queda acotado a `now() + 60 s`», justo debajo): hasta ese día, mientras la
    hora real no alcanzara al reloj lógico, lo que ese teléfono escribiera ganaba por LWW a todo lo que otros miembros
    escribieran en esas filas.
  - **El drain personal y las preferencias estampan igual, con `sendLocal` (2026-09-26, ticket
    `personal-clock-rollback-wedges-the-drain-forever`).** `CloudSyncEngine.appendRow` con la fecha de la transacción y
    `PrefsOutbox.enqueue` con el `now` inyectado. En el personal el encallamiento era silencioso: la vuelta cortada
    devuelve `true` y nada se bloqueaba, los cambios simplemente no salían. En las prefs cada cambio hecho mientras
    `lastIssuedHLC` fuera >5 min por delante salía `clockFailed`, `PreferenceSyncService` lo descarta y no subía nunca:
    ese reloj solo lo avanzan sus propios `enqueue`, así que la guarda solo protegía al teléfono de su propio pasado.
    **Lo que NO se pasó a `sendLocal`, a propósito:** `enqueueSnapshotRows` (subida del snapshot y huérfanas del adopt) y
    `emitIdentityRemap` estampan con `now`, se curan cuando la hora real alcanza al reloj lógico y sus llamadores tratan la
    deriva como pasajera (`.transient`, rollback + defer). Si cambias alguno, mira antes qué hace su llamador con
    `ClockDriftError`. Tests: `PersonalClockRollbackDrainTests` (el oráculo son filas y cursor, no el `Bool`: la vuelta
    cortada también devuelve `true`) y los de reloj de `PrefsOutboxTests`. El precio es el de Grupos, en el canal
    personal, y lo acota la regla siguiente.
  - **Todo HLC guardado queda acotado a `now() + 60 s` en el servidor, y los tres pulls integran lo que bajan
    (2026-10-07).** Tickets `personal-clock-ahead-wins-every-conflict-until-real-time-catches-up` y
    `groups-clock-ahead-wins-every-conflict-until-real-time-catches-up`, decisión A de Jürgen. Seis cosas que no se
    tocan sin reabrirlo:
    (1) **el tope es un trigger, no los RPC** (`qa/cloud/hlc01_cap_future_hlc.sql`, `cap_future_hlc` en las 22 tablas
    sincronizadas): alcanza también al `PATCH` directo, y el cuerpo de `apply_delta`/`apply_pref` no vive en el repo.
    **Se recorta, nunca se rechaza** —rechazar es el atasco de arriba con dead-letters—, y el valor guardado es
    `least(hlc, <now()+60 s>-<contador>-<nodo>)`: acotar a `now() + 60 s` y no a `now()` es lo que lo hace MONÓTONO;
    (2) **el RPC decide con el HLC entrante y el trigger guarda el acotado**, y da el mismo ganador porque todo lo
    guardado cumple `≤ hora de su escritura + 60 s`. El segundo cambio del teléfono adelantado gana al primero aunque
    los dos se guarden acotados, **pero solo si LLEGA después**: con el reloj más de un minuto adelantado, cualquier
    cambio suyo supera a lo guardado, también a su propio cambio posterior. Por eso los dos clientes suben en orden de
    HLC (`HLC.uploadOrder` en `SyncPushClient.push` y `GroupsSyncClient.pushPending`; Grupos subía por `createdAt`, la
    hora de drenado, que se invierte justo cuando la hora vuelve). **No vuelvas a ordenar la subida por otra cosa.** El
    fallo parcial de un lote que se reintenta después queda abierto (`clock-ahead-retried-older-change-beats-the-newer-one`).
    Frente a los demás cuenta el orden de llegada, con una ventana de un minuto;
    (3) **60 s, ni más ni menos**: por encima de la deriva de un iPhone con hora automática y por debajo de los 5 min
    que tolera `send`. Integrar lo que baja lleva el reloj como mucho a la hora real + 60 s, así que un teléfono en hora
    puede relanzarse —la referencia del servidor del punto (4) vive en memoria— y seguir emitiendo con `send`. Con un
    margen de 5 min o más, ese teléfono lanzaría la deriva nada más relanzar;
    (4) **los tres pulls integran el HLC de cada fila con `HLCClock.observePulled`**: el personal en `receiveRemoteClock`
    (D-3), Grupos en `applyPulledPage` (`integratePulledClock`, desde este día) y preferencias en
    `PrefsOutbox.recordPull` (desde este día; antes ese reloj solo lo movían sus `enqueue`). Es lo que cierra la
    divergencia: tras VER una fila, el cambio siguiente se estampa por encima y gana en el servidor, en vez de salir
    `noop`, purgarse y dejar al teléfono mostrando un valor que el servidor no tiene. **Sin guarda de deriva, y no se
    la devuelvas** (2026-12-09, ticket `phone-with-the-clock-behind-loses-after-seeing-the-row`, opción A de Jürgen):
    con la hora del teléfono atrasada más de 5 min, la guarda dejaba fuera justo la fila que acababa de ver, y el
    cambio siguiente perdía en silencio. No hace falta porque el tope del servidor ya acota lo que baja. Solo se
    rechaza un año fuera de 0001–9999 (`.rejected`), y la fila se aplica igual.
    **La otra mitad es `send`, que conserva la guarda pero mide contra `max(hora de pared, serverReference)`**: el HLC más
    alto visto bajar. Con solo la hora de pared, integrar dejaba a un teléfono atrasado lanzando la deriva en cada
    `send`. Un reloj adelantado por la hora PROPIA sigue lanzando. `serverReference` no se persiste: quien recrea el reloj
    del canal personal la pasa a mano (`CloudSyncEngine.loadClock`); tras relanzar renace con el primer HLC que baje, y
    hasta entonces `send` puede lanzar, como mucho lo que el teléfono vaya atrasado. Grupos y preferencias no la pasan
    porque emiten con `sendLocal`, que no mide deriva. Precio aceptado: un servidor SIN la migración contagiaría el
    adelanto de otro teléfono. `HLCClock.receive` conserva su guarda, pero ningún pull lo llama. Y **el pull de Grupos
    adopta antes el reloj persistido si va por delante** (`adoptPersistedClockIfAhead`): escribe `clockLatestHLC` al
    guardar la página, y desde un reloj fresco lo bajaría;
    (5) **`.alreadyAhead` no es un rechazo**: un remoto que no supera al reloj propio no tiene nada que integrar. Antes
    el canario `cloudSyncClockReceiveRejected` salía una vez por fila durante todo el adelanto propio;
    (6) **descartado, y por qué**: que el servidor «toque» la fila perdedora para forzar su re-bajada. En Grupos cada
    re-bajada entra en `notify.modifiedExpenses` y notifica «gasto modificado» a todos los miembros. Lo fijan el banco
    `bash qa/cloud/hlc01-cap-test.sh` (33 casos con `apply_group_delta` real, control sin la migración y 9 mutantes),
    `ClockAheadServerCapTests` y `RelojAtrasadoTests` (la hora atrasada).
  - **Intercambio aceptado**, el de #216: cualquier drain que aborte —también por causas anteriores a este ticket, como
    un save del barrido que falla— deja ahora el pull en `.transient` en vez de aplicar. Y tras un fallo del save del
    cursor, un `applyPage` que corra antes del re-drain persiste un reloj mayor y el replay encola filas DUPLICADAS
    (HLC distintos): el backend las resuelve por LWW, cuesta tráfico, no datos.
  Rastro: `CloudSyncBreadcrumb.drainAborted(errorType:)`, en el `catch` general (toda vuelta abortada). Seams:
  `EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]`, `CloudSyncEngine._testThrowOnDrainOutboxSave` y
  `_testThrowOnDrainCursorSave`. Los relojes duplicados que ya estaban en disco se funden una vez al arrancar el runtime
  (`CloudSyncEngine.mergeDuplicateUnitClocksOnce`, lote L23, `unit-clocks-duplicated-before-the-fix-are-never-merged`).

- **Y el Merkle tampoco, en ninguno de los dos canales (2026-09-22 personal · 2026-09-23 Grupos).** Una tabla que no
  se deja leer NO se hashea como tabla vacía: `[]` entra al ensamblado como `sha256("")`, byte a byte el hash de una
  tabla sin filas. Con el servidor poblado eso salía `.diverged` —en Grupos, cursor a 0 y el grupo entero de vuelta; en
  el personal, canario y presupuesto de MISMATCH de la vuelta a iCloud—, y con el servidor vacío convergía en falso.
  Tickets `verify-reads-a-failed-local-fetch-as-an-empty-outbox` y `groups-merkle-reads-an-unreadable-table-as-an-empty-one`.
  - `SyncMerkle.computeLocalMerkle` y `GroupMerkleProjection.computeLocalMerkle` LANZAN; su único consumidor lo
    convierte en `.skipped(… localMerkleFetchFailed)`, y un skip nunca cuenta, ni remedia, ni es canario. En Grupos el
    guard [R4] de remoto-vacío exige `!localEmpty` y por eso NO lo paraba: no confíes en él para esto.
  - La fila que no canonicaliza sigue SALTÁNDOSE con rastro (`encodeRejected`): el resto de la tabla sí se leyó.
  - Los motivos de Grupos viven en `GroupMerkleSkipReason`, **no** en `MerkleSkipReason`: el `all` de éste es el
    canario de motivo desconocido de `VerifyProbeMapping` (canal personal). Un motivo nuevo de Grupos va allí.
  - Seams: `SyncMerkle._testThrowOnDanglingFetch`/`_testThrowOnLeafFetch` y `GroupMerkleProjection._testThrowOnLeafFetchOf`
    (un CONJUNTO de tablas: con un `Bool` el primer fetch corta y los otros cuatro `catch` son inalcanzables; y lanza
    un `CocoaError`, no el error propio, para que el test solo pase si el `catch` real lo convierte). ESTÁTICOS:
    resetéalos en `defer`. Rastro: `CloudSyncBreadcrumb.merkleLocalReadFailed(stage:)` y
    `GroupsSyncBreadcrumb.groupsMerkleLocalReadFailed(table:)`; ningún test los fija (el `Logger` no tiene sink).

- **Y los inventarios de la migración tampoco (2026-09-23).** Una tabla que no se deja leer NO es una tabla sin filas:
  los seis recorridos por las 16 entidades —snapshot de la ida, captura de identidad, los dos inventarios del adopt, el
  fetch de sus huérfanas y la muestra de la vuelta— saltaban la tabla bajo un `print` de `#if DEBUG` y seguían con el
  resto como si fuera el corpus entero. El snapshot la daba por subida (con la última tabla ilegible, `.completed`), el
  adopt apagaba su guard anti-fusión con un `uploadCount == 0` falso y se cerraba con `completed(uploaded: 0)`, y la
  muestra de la vuelta contaba menos pendientes: un avance falso para el techo o un `.drained` sin datos en iCloud.
  Ticket `an-incomplete-inventory-reads-as-the-whole-corpus`.
  - Todos LANZAN y cada llamador usa el desenlace de «avería local» que su camino ya tenía: el snapshot,
    `.blocked(.localFailure)` (techo corto); la identidad, el `throw` de `assignIdentity` (`driveIdentity` lo convierte
    en `.localFailure`); el adopt, `.transient` retomable; la vuelta, `ReverseUploadStatus.unreadable`, que **ni cierra
    ni cuenta como avance** (no mueve un reloj ya sellado ni el mínimo; si es la primera observación del intento, sella
    el reloj como cualquier otra; el techo sigue venciendo). **Un inventario nuevo sobre las 16 entidades, dentro del
    ejecutor, pasa por `MigrationWorkExecutor.fetchInventory`** (es `private`); fuera de él hace lo mismo a mano:
    saltar la tabla es el bug.
  - El backfill que corre ANTES de dos de esos inventarios (`SyncIdentityService.backfillIdentities`, ida y adopt)
    también LANZA desde este ticket: tragaba su error, y las filas que se quedaban sin identidad las saltaba el
    snapshot (`identityGap`) o el adopt las contaba como `needsIdentity` y no como huérfanas. Rastro:
    `migrationIdentityBackfillFailed(errorType:)`. Si lanza a mitad, lo ya escrito se queda sucio en el contexto sin
    `rollback` (a propósito: el contexto es compartido); la pasada siguiente lo reescribe igual.
  - La excepción que confirma la regla: en la muestra de la vuelta el fetch de TESTIGOS (`SyncIdentity`) sí se tolera
    —las filas van con testigo scratch y la muestra sigue leyendo el SQLite—. Lo que no se tolera es perder filas de
    negocio.
  - **Y la captura de esa muestra tampoco (2026-09-26, `reverse-upload-sample-reads-unreadable-rows-as-drained`)**:
    `CKIdentityCapture` que no pudo leer la metadata de NINGUNA fila —el SQLite no abre, faltan la tabla o sus columnas,
    `Z_PRIMARYKEY` sale vacío, ningún identificador se resuelve, o la consulta falla en todas las que la intentan— marca
    todas `failed`, y `failed` no está en la suma: daba `.drained` y el cuarteto de cierre. Ahora pone
    `Report.structuralFailure` y la muestra es `.unreadable`. **Un llamador nuevo que decida con la suma de la captura
    mira antes ese campo.** Los `failed` POR FILA siguen fuera de la suma a propósito —pueden ser benignos y
    permanentes— y se miden (`Report.failedReasons`, canario `cloudReverseUploadFailedRows`) hasta decidir en
    `reverse-upload-failed-rows-need-a-device-measurement`. «Todas `no-zent` con el mapa leído» es por fila, no
    estructural.
  - `collectLiveByEntityName` (canario de metadata huérfana) deja la tabla ilegible SIN key: con el `Set` vacío de
    antes toda su metadata contaba como huérfana. Y `rehydrateOutboxFromMirror` sigue saliendo sin re-insertar
    —re-insertar sin saber qué hay duplicaría—, pero ya deja `outboxFetchFailed(step: "rehydrate-mirror")`: un
    breadcrumb del dispositivo, no la métrica de flota, que en esa rama sigue sin emitirse.
  - Seams: `MigrationSnapshotUploader._testThrowOnInventoryFetchOf` (conjunto de clases) y
    `MigrationWorkExecutor._testInventoryFetchThrows` (closure `(paso, entidad)`: el adopt lee su inventario varias veces
    con el mismo paso —cuatro desde el relevo del marcador—, y con un conjunto las siguientes lecturas son inalcanzables). Los dos lanzan un `CocoaError` dentro del
    `do` real y son de INSTANCIA. Rastro: `CloudSyncBreadcrumb.migrationInventoryReadFailed(step:entity:)`.

- **Y el outbox de preferencias tampoco: un archivo que no se deja LEER no es uno corrupto (2026-09-26).** Ticket
  `prefs-outbox-reads-an-unreadable-file-as-corrupt-and-overwrites-it`. `PrefsOutbox.loadOrCreateState` metía en el mismo
  `catch` el fallo de `Data(contentsOf:)` y el del decode, y los dos acababan en «estado nuevo»: el siguiente `enqueue` o
  `setPullCursor` lo escribía encima, las prefs pendientes no subían nunca y se reseteaban el `nodeID` y el reloj del LWW.
  Tres cosas que no se tocan sin reabrirlo:
  (1) **la lectura y el decode son dos ramas** (`readState`: sin archivo, decodificado, no decodifica), y el fallo de lectura
  LANZA `PrefsOutboxError.readFailed`: no es un case del enum, para que ningún `switch` lo trate como ausente o corrupto.
  Nadie escribe encima; el cambio de ese instante no se encola (queda como residual con ticket) y lo pendiente sube en el
  primer ciclo en que el archivo se lea. La CORRUPCIÓN conserva el trato de siempre: estado nuevo;
  (2) **el ciclo de prefs lee con `syncSnapshot`, que lanza**, y si no puede leer no hace ni push ni pull: con `[]` y el cursor
  a `0` bajaba todas las prefs y el merge (gana el remoto) revertía en pantalla los cambios pendientes. `entries(forUserID:)`
  y `pullCursor` siguen tolerantes, para LEER una señal; quien decida algo con el outbox usa la lectura que lanza;
  (3) **el drenaje iKV→outbox no cambió**: su cinturón lee tolerante, pero cada `enqueue` posterior lanza sin escribir y el
  centinela no se estampa. **Residual aceptado**: si el archivo vuelve a leerse justo entre el cinturón y el primer
  `enqueue`, el valor del iKV sale con un HLC fresco sobre una pendiente local (la ventana es de microsegundos). Lo fijan `PrefsOutboxTests` (con permisos `000` sobre el archivo, sin seam: la escritura atómica
  renombra en el directorio y el bug viejo SÍ sobrescribía ahí) y los `syncCycle_prefsStep_*` de `CloudSyncRuntimeTests`.
  Rastro: `CloudSyncBreadcrumb.prefsOutboxUnreadable(step:)`.

- **La purga del outbox de preferencias tras el push compara el HLC que viajó, no la key (2026-09-26).** Ticket
  `prefs-push-purge-drops-a-change-made-during-the-upload`. El `await prefsClient.push` de `syncPrefsOnce` suelta el main
  actor, y un `set()` en esa ventana reencola la misma key con un HLC nuevo; purgar por key se llevaba ese cambio, que no
  subía nunca. `PrefsOutbox.removeEntries(pushed:)` recibe `key → hlc` **del wire enviado** (la respuesta no trae HLC) y
  retira solo si la entry conserva ESE hlc. Igualdad, no «≤»: cada `enqueue` emite uno estrictamente mayor, así que el
  mismo HLC es la misma escritura. Cualquier purga futura de una cola que se lee antes de un `await` y se escribe después
  sigue el mismo molde: compara la identidad de lo que viajó. Lo fijan `PrefsOutboxTests#removeEntries_*` y
  `CloudSyncRuntimeTests#syncCycle_prefsStep_changeDuringPush_*` (el stub de red encola DENTRO del push). **Residual con
  ticket** (`prefs-pull-overwrites-a-pending-local-change-on-screen`): el pull del mismo ciclo pinta el valor que acaba de
  subir sobre la pendiente, un ciclo, porque el merge no mira el outbox.

- **El drain no carga tablas ENTERAS en cada vuelta: corre en el hilo principal (2026-10-31, YALA-IOS-2).** Los dos
  drains (`CloudSyncEngine.performDrain`, `GroupsSyncClient.performDrain`) son `@MainActor` y síncronos, y corren cada
  60 s, tras cada pull y en cada página de la subida de la migración. Cargaban e indexaban todas las filas de sus tipos
  antes de mirar el History, y con miles de registros la app se congelaba segundos (Sentry, 2.2 (5)). Tres cosas que no se
  tocan sin reabrirlo:
  (1) **el `syncID` se acuña ANTES de leer el History y solo leyendo las filas sin él** (`assignMissingSyncIDs`,
  `#Predicate` concreto por tipo): así su cambio se consume en la misma vuelta —guardado después, quedaba detrás del token
  y la sonda del cierre de sesión lo contaba como pendiente— y ninguna fila sale de un drain sin `syncID`, que es lo que
  dan por hecho el snapshot de la migración y el Merkle (una fila sin él fuera de la ventana no la acuñaba nadie);
  (2) **los índices persistentID→modelo van DESPUÉS del fetch y solo de lo que la ventana traduce** (`entitiesToTranslate`):
  el conjunto sale del MISMO filtro que el bucle de traducción —autor que no es el motor y entidad del muro—. Una entidad
  sin índice se lee como «borrada» y su cambio no sale, en silencio: **si cambias el filtro del bucle, cambia el del
  conjunto**, y si una traducción empieza a leer el índice de OTRA entidad, entra en el conjunto;
  (3) **la cola entera para deduplicar (`existingOutboxKeys`) solo se lee con algo que traducir**: medido con 4 000 filas
  pendientes, era el 95 % de una vuelta sin cambios, y la cola crece sin red y durante la subida de la migración. Lo que
  queda en cada vuelta son lecturas acotadas (History por token, las filas sin `syncID`). Una lectura nueva de tabla entera
  en el drain o en el ciclo vuelve a congelar. Lo fijan `DrainIndexesOnlyWhatItTranslatesTests` (testigos
  `lastDrainIndexedEntities` y `lastDrainReadOutboxKeys`) y el orden barrido → fetch → índices de
  `DrainUnitClockUnreadableTests`.

- **El apply de una página busca por LOTE, no fila a fila: corre en el hilo principal (2026-11-13, YALA-IOS-J).** Ninguna
  columna de búsqueda tiene índice, así que cada `find*` recorre su tabla entera, y el bucle de `applyPage` hacía de cinco a
  diez por delta: tras «Activar la nube», ~4 s por página de 500 en el iPhone 14 (2,8 s en el simulador; 0,24 s con el
  arreglo). `EntityApplyMap.prepareLookups` lee antes del bucle las filas de la página (un `IN` por tabla), sus testigos,
  relojes y danglers, y enteras las tablas a las que apuntan las refs; la caché (`EntityApplyMap.pageLookups`) solo vive
  dentro de la página. Tres cosas que no se tocan sin reabrirlo:
  (1) **una lectura por lote que falla deja el tipo SIN cubrir**, y la búsqueda de cada fila va al `fetch` de siempre, que
  lanza: la página falla exactamente donde fallaba, y una tabla que la página no necesita no la tumba. No la conviertas en
  «tabla vacía»: sería el `nil` por avería que prohíbe «En el apply del pull, «no pude leer» NUNCA es «no hay nada»»;
  (2) **lo que la página escribe se apunta donde se escribe**: born-remote y testigo (`noteInserted`), tombstone
  (`noteDeleted`, por identidad), dangler (`noteDanglerInserted/Deleted`) y reloj por unidad (`forget`: lo escribe
  `SyncUnitClockStore`, y la siguiente lectura vuelve al `fetch`). **Una escritura nueva dentro de la página, o un applier
  que inserte algo, se apunta o hace `forget`**: si no, una segunda búsqueda de la misma fila en la página no la ve y crea
  un duplicado (no hay `.unique`). Una búsqueda nueva del apply va por un `find*` concreto, que ya consulta la caché;
  (3) **los tipos que se borran en CASCADA no se cubren** (`CashFlowLine`, `CashFlowOverride`, hijos de `CashFlowPlan`): la
  propagación del borrado solo la ve un `fetch` del contexto, y la caché devolvería la fila condenada. Un `@Model` nuevo con
  `deleteRule: .cascade` saca a sus hijos de `prepareLookups`. Lo fija `YalaTests/SentryHangs2026Nov/ApplyPageBatchLookupTests`
  (testigo `EntityApplyMap._testSingleRowFetches` y la coherencia de lo que la página escribe).
  **Y el pase final de refs colgadas también (2026-11-20, YALA-IOS-13).** `reresolveDanglingRefs` corre al final de CADA
  ciclo —también el que sigue a guardar un movimiento— y hacía dos `find*` sueltos por dangler: 800 sobre 4.000
  movimientos, 3,5 s de app congelada en el simulador. Ahora pone la misma caché con `prepareDanglerLookups` (filas
  origen por `IN`, destinos de tablas grandes por `IN`, y enteras solo las tablas pequeñas que algún dangler consulta).
  Un caso nuevo de `reresolveDanglerReadingStrictly` se añade a sus dos espejos, `danglerTargetRowTable` (destino en
  otra tabla grande) y `danglerWholeTables` (cuenta, categoría o subcategoría), o esa búsqueda sigue yendo fila a fila. **Y la trampa que destapó al medir: asignar una relación a-uno cuya inversa a-muchos es
  grande cuesta ms POR asignación** (`tx.category = c` con 3.200 movimientos en `c`: ~3 ms; SwiftData reescribe la
  lista inversa cada vez). Con la caché puesta el pase seguía en 1 s; asignando desde la lista
  (`c.transactions = (c.transactions ?? []) + filas`, `DanglerRelationshipBatch`), 0,23 s. Un bucle nuevo en el hilo
  principal que asigne cientos de filas a la misma categoría o cuenta lo hace en bloque. Lo fija
  `YalaTests/CuelguesSincronizacion/DanglerPassBatchLookupTests` (testigos `_testSingleRowFetches` y
  `DanglerRelationshipBatch._testBulkAssigned`).
  **Y el ciclo tampoco: confirmar subidas y preparar relojes van por lote, y el ciclo cede entre pasos (2026-12-05,
  Tirones 2.3.1 · 2).** En el iPhone 14 de Jürgen (3.078 registros) un ciclo con cambios gastaba ~450 ms de hilo
  principal de una pieza: `confirmUploaded` buscaba en el outbox y guardaba POR FILA (274-316 ms) y `prepareUnitClocks`
  buscaba un reloj por fila (129 ms). Ahora `SyncUnitClockStore.findRows` lee un tramo de 400 `syncID` por `fetch` (y
  `prepareWrites` pasa por ahí), y `CloudSyncEngine.confirmUploaded(_:context:sigue:)` purga por tramos con UN guardado
  cada uno, cediendo entre tramos con `CesionDelHilo`; `applyResults` junta las confirmaciones y las purga al final. El
  ciclo cede entre sus pasos síncronos (`cederEntrePasos`): un `await` que no suspende no deja respirar al run loop.
  Medido en el simulador con 3.100 registros y 100 cambios: el peor bloqueo pasa de 474-530 ms a 145-227 ms, y subir y
  confirmar, de ~300 ms a 13-21 ms. En el iPhone 14 (Yala Dev, 3.000 registros, 100 cambios), de 316-334 ms a 202-240 ms.
  Tres cosas que no se tocan sin reabrirlo:
  (1) **la semántica por fila es la de siempre**: se purgan TODAS las filas con ese `(syncID, hlc)` y el espejo se borra
  aunque el guardado falle; (2) **una lectura por lote que falla LANZA**, como `findRow`: no es «no hay reloj»;
  (3) **una tarea cancelada no corta el ciclo ni la confirmación**: solo el teardown de la sesión (`sessionEpoch`).
  **Lo que queda por encima de 50 ms, medido el mismo día y sin arreglar:** el drain indexa la tabla ENTERA de un tipo en
  cuanto cambia una fila suya (`buildLookups` → `indexType`, 60-74 ms con 3.100 movimientos), aplicar la página del eco
  de 100 filas cuesta 46-54 ms, y el drain de Grupos relee el History personal en CADA ciclo, también sin cambios
  (80-100 ms: su token solo avanza con transacciones del store de Grupos). Lo fijan
  `YalaTests/CloudSync/CicloNubePorLoteTests` (testigos `_testBatchFetches` y `_testConfirmChunks`); la medición,
  `MedicionCicloNubeTests` (solo con `TEST_RUNNER_YALA_MEDIR_CICLO=1`).

- **El ciclo de la nube solo avisa a la app si el pull cambió algo: el eco de lo propio no cuenta (2026-11-21, YALA-IOS-A).**
  El servidor devuelve en el pull lo que este teléfono acaba de subir (`server_seq > since`, sin filtro de origen), y desde
  el 13-nov el aviso (`fanOutRemoteChangesApplied` → `RemoteChangesFanOut`) sube `dataVersion` en el acto: cada guardado
  recalculaba todas las pantallas DOS veces. Medido en el simulador con 20.000 movimientos: 7,2 s de hilo principal
  bloqueado tras un guardado, 3,9 s sin el eco. Ahora el runtime avisa con `pagesApplied > 0` **y**
  `engine.lastPullChangedLocalData`, que escribe `pullAndApplyOnce` y cuenta: fila nueva, fila borrada, parte aplicada cuyo
  HLC remoto difiere del de `SyncUnitClock` (o sin reloj local), cuarentena, ref colgada resuelta y reconciliador que
  guardó. Tres cosas que no se tocan sin reabrirlo:
  (1) **el eco se APLICA igual que siempre**: solo deja de avisar. El camino de los datos no cambió, a propósito;
  (2) **el reloj local se lee ANTES del apply** (el upsert lo mueve) y una lectura que falla cuenta como cambio; una parte
  SIN HLC remoto no decide (nadie la estampó). En la duda, se avisa: avisar de más es lo de antes;
  (3) **un escritor nuevo dentro del pull** (un applier, un pase, un reconciliador) que cambie lo que la app enseña tiene
  que llegar a ese testigo, o la pantalla se queda con lo viejo hasta el siguiente aviso.
  Lo que NO arregla: el hero del Panel por tramos se corta y recarga el Panel entero si CUALQUIER guardado —también un ciclo
  vacío— llega mientras calcula (`StoreRemoteChangeCounter`), con historiales grandes. Lo fija
  `YalaTests/NubeCongelamiento/EcoDelGuardadoTests` (servidor falso que devuelve lo subido, tres mutantes); la medición,
  `MedicionGuardadoConNubeTests` (solo con `YALA_MEDIR_CONGELAMIENTO=1`).
