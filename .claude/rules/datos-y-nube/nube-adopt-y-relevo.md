---
description: Adoptar una cuenta que ya está en la nube y el relevo entre dispositivos: linaje, identidades, marcador, líder desplazado y seguidor.
paths:
  - "Yala/Services/CloudSync/*Adopt*"
  - "Yala/Services/CloudSync/*Migration*"
  - "Yala/Services/CloudSync/*Lineage*"
  - "Yala/Services/CloudSync/*Relay*"
  - "Yala/Services/CloudSync/*Corpus*"
  - "YalaTests/CloudSync/*Adopt*"
  - "YalaTests/CloudSync/*Migration*"
  - "YalaTests/CloudSync/*Lineage*"
  - "Yala/Services/CloudSync/CloudAuthService.swift"
  - "Yala/Services/CloudSync/CloudSyncEngine.swift"
  - "Yala/Services/CloudSync/CloudSyncRuntime.swift"
  - "Yala/Services/CloudSync/GroupsAccountAssociation.swift"
  - "Yala/Services/CloudSync/SyncIdentity.swift"
  - "Yala/Services/CloudSync/Groups/AccountEntryGroupsHold.swift"
  - "Yala/Services/CloudSync/Groups/CompleteAccountAdoptPending.swift"
  - "Yala/Services/CloudSync/Groups/GroupsSyncClient.swift"
  - "YalaTests/CloudSync/AccountEntry/**"
  - "Yala/Models/Account.swift"
---
# Datos y nube · Adopt, linaje y relevo entre dispositivos

- **Y el EFECTO del adopt también: techo, texto y salida (2026-09-23).** Ticket `adopt-effect-retries-forever-with-no-ceiling`,
  decisiones de Jürgen: 15 min acumulados con la base local que no se deja leer, 72 h con cualquier causa, la tarjeta de
  progreso con «Cancelar» mientras espera, y dos textos propios. Es el par `(notStarted, [.adoptBackendAccount])` que deja un
  claim que ya contestó `existing_stable` cuando el reconcile de huérfanas no termina; hasta ese día el runner lo reintentaba
  para siempre, Almacenamiento lo pintaba `.idle` y el motor no arrancaba. Seis cosas que no se tocan sin romperlo:
  (1) **la espera NO pasa por `handle`**: una transición que repusiera el pendiente lo ejecutaría otra vez dentro del mismo
  `handle`. La observación (`MigrationRunner.observeAdoptEffectFailure`, desde el `catch` de `drainPendingEffects`) sella
  `adoptEffectStall*` con su propio save y lanza `Stop.effectFailed`; solo la salida es un evento (`.adoptEffectStalled`,
  `.invalid` bajo presupuesto en la máquina);
  (2) **quién reinicia el reloj**: toda transición de `handle` (el claim que vuelve a emitir el efecto, la cancelación, la
  salida, un «Migrar» que reemplaza el pendiente) y el save que retira el efecto cuando el adopt termina. «Retomar», el
  re-kick de 30 s, el auto-resume del Welcome y relanzar NO lo reinician: pasan por `resume`, no por un claim;
  (3) **el corto es el reloj de «cualquier motivo definitivo»** (`CauseStallClock.observeAnyDefinitive`): la base local
  (`MigrationExecutorError.adoptLocalFailure`) y, desde el 2026-09-24, el linaje sin probar (`adoptLineageUnproven`, regla
  de abajo); la salida la nombra la causa de la observación que lo vence. La red y la quiescencia lo PAUSAN. El ejecutor separa
  `.localFailure` de `.transient` en `runAdoptOrphanReconcile` —inventario, backfill, fetch de huérfanas, encolado salvo la
  deriva del reloj, outbox— y lee el inventario una vez ANTES de la red, para que una avería local no pague la enumeración
  entera en cada reintento (el plan preliminar del guard anti-fusión se vuelve a leer después de enumerar). La sesión borrada y el 403 de la enumeración siguen en el largo (la enumeración los aplana a `nil`);
  (4) **sin techo ni «Cancelar» con `.cloud` ya persistido** (`MigrationWorkExecuting.hasPersistedCloudMode`, término de
  `AdoptEffectScope.isPending`): un kill entre `writeCloudArmed` y el save que retira el pendiente relanza así, y salir a
  `failedRollback` dejaría `.cloud` en un terminal de fallo —la regla del cutover, en `nube-ida.md`—. Se reintenta como antes;
  (5) **la salida es la del claim del adopt** (`failedRollback` con `[.rollback]`) y **la marca es la suya**:
  `AdoptClaimExit` gana `effectLocalFailure` y `effectStalled`, que eligen texto y hacen que «Reintentar» lleve a «Activar
  la nube en este dispositivo», atada a la cuenta que apuntó el claim. Ningún texto afirma que la nube no cambió —el
  reconcile pudo subir algo antes de fallar— ni que «tus datos siguen en este dispositivo», falso en un teléfono recién
  instalado: dicen «lo que tienes en este dispositivo sigue aquí» (`cancelAdoptEffectBody` es el cuerpo del diálogo). Lo elige el techo
  que VENCIÓ: el corto solo vence en una pasada con el motivo;
  (6) **la pantalla lo pinta como progreso** (`CloudMigrationUIStateDeriver`, `adoptEffectJournaled` del snapshot del
  journal): `.migrating` con la fase `notStarted` y `adoptEffectFraction`. Con eso cuenta como `isEngaged`, apaga la
  comprobación del cambio de Apple ID (su guard exige `uiState == .idle`; en el arranque solo desde el 2026-09-26, regla
  «Un guard que lee el controller de migración…») y el «Retomar» del Welcome deja de
  re-reclamar: ahora reanuda, que es lo que no reinicia el reloj. Conserva la sección de Grupos (puede durar 72 h, y es la
  única puerta para soltar esa cuenta), y el «sí» de «Cancelar» se mira ANTES de cada intento: mirándolo solo al fallar,
  un intento que salía bien adoptaba a quien acababa de cancelar. Residual con ticket: un import que no se asienta nunca no
  llega a observarse. (El `save()` local que fallaba dejando el sello en memoria se descartó midiendo el 2026-10-02:
  regla de los pasos de la ida, punto 7.) La sesión que abrió el adopt se cierra al salir
  desde el 2026-09-23: regla «Y la sesión que abrió el adopt», más abajo. **La bienvenida lee la misma marca y cancela por el mismo camino** desde
  `welcome-adopt-effect-failure-has-no-reason-and-no-cancel`: el texto de cada salida y el cuerpo del diálogo salen de
  `StorageFailureCopyLogic.adoptExitMessage` / `cancelMigrationBody`, que comparten las dos pantallas, así que un motivo
  nuevo se añade ahí y aparece en las dos. El cuerpo del diálogo elige la fase en un solo sitio, pero en las dos fases del
  adopt la segunda frase es de cada pantalla (`surface`, sin default): en la bienvenida, al confirmar, se vuelve al
  selector, y el «desde aquí» de Almacenamiento sería falso (ticket `welcome-adopt-cancel-dialog-says-from-here`). **Y `notStarted` no prueba que una cancelación aterrizara**: es también el
  efecto pendiente ANTES de cancelar y el adopt que terminó bien. La huella es `notStarted` + sin `.adoptBackendAccount`
  pendiente + marca `.cancelled` (`WelcomeAdoptCancel.afterCancel`), y se mira en cada vuelta del poll, porque con la
  pre-espera del import vencida el «sí» lo ejecuta una pasada posterior. Mientras tanto el `uiState` es `.idle`, que el
  Welcome pinta como `.adopting(0)`, y su «Retomar» con `.idle` volvería a reclamar la cuenta: con la cancelación pedida
  reanuda.

- **El adopt solo sube lo que el backend no conoce si demuestra que el corpus es de ESA cuenta (2026-09-24).** Ticket
  `adopt-uploads-a-foreign-corpus-without-a-lineage-check`. El diff del reconcile sabe «el backend no conoce esta fila», y eso
  es igual de cierto para la huérfana de la ventana del cutover que para el corpus entero de otro iCloud: un seguidor de otro
  Apple ID, o cualquier teléfono que llegue al adopt con datos ajenos, los subía como huérfanos. Cuatro cosas que no se
  tocan sin reabrirlo:
  (1) **dos pruebas, y basta una**: el `CloudMigrationMarker` con el `accountHash` de la sesión (`adoptLineageProven`),
  que el líder escribe en SU CloudKit en el cutover —o, desde el 2026-09-25, un adoptador que entró con cobertura total
  (el relevo, regla «Y el adopt que entra sin marcador deja el suyo»)—, **o una fila VIVA de la cuenta en el inventario del plan**, en su tabla
  y fuera de `ExchangeRate` (`lineageSharedLiveRows`, la prueba de la ida). La segunda existe desde el 2026-09-24 (ticket
  `adopt-after-the-cutover-needs-a-marker-the-leader-never-exported`): desde g16_04 quien llega tras el cutover del
  SERVIDOR adopta, y el líder estampa `migrated_at` ANTES de exportar el marcador; dormido en `cutover(.markerWritten)`, o
  tras agotar el tope y borrarlo, dejaba fuera para siempre al 2.º teléfono del mismo iCloud. Ninguna tabla personal tiene
  identidades fijas entre teléfonos (se acuñan por dispositivo, también las de sistema), así que un corpus de otro iCloud
  no comparte ninguna: **un test que modele el corpus ajeno con una fila compartida no representa un teléfono real**. La
  excepción medida es un store que YA mezcló la vuelta a iCloud (filas de la cuenta + la zona de otro iCloud): esa cuenta
  sigue con `reverse_frozen_at` tras `reverse_complete` y el gateway rechaza su push con 409, así que la mezcla no llega.
  **Y la fila compartida sola no basta: en cada tabla con algo que subir tienen que estar ya TODAS las filas vivas de la
  cuenta** (`adoptSharedRowsProof`, `.accountRowsMissing`). El marcador se exporta después de las identidades que el líder
  asignó, así que traerlo implicaba traerlas (el relevado, después de TODAS las filas vivas del backend, que el adoptador
  tenía con su identidad); sin él, la exportación del líder puede estar parada, la cuenta (`shortcutID`)
  se comparte, sus movimientos siguen aquí sin `syncID` y el backfill los subiría DUPLICADOS con otra identidad. **Desde
  `lineage-coverage-blocks-forever-after-a-row-deleted-during-the-wait` (2026-09-24) «todas» es «ninguna que falte con
  gemela aquí»**: regla «Una fila que falta solo bloquea si aquí puede tener gemela», más abajo. Los tipos
  de cambio tampoco piden cobertura (los siembra cualquier teléfono). El
  marcador se mira primero (su tabla ilegible para con `.localFailure`). **El faro NO vale** (lo escribe también el alta
  born-cloud, sin corpus en CloudKit), ni «hay algún marcador» (uno de otra cuenta, de una migración anterior de este
  iCloud, lo daría por bueno);
  (2) **solo se exige con algo que subir** (huérfanas o filas sin identidad), **fuera de `ExchangeRate`**
  (`adoptLineageExemptTables`). El 2.º dispositivo de una cuenta NACIDA en la nube entra por este mismo adopt
  (`BornCloudSignUpFlow.continueAsReturningUser`) y nunca puede tener marcador; y nunca llega con el store vacío, porque
  el arranque siembra tipos de cambio sin identidad ANTES del Welcome (`AppBootstrapper.loadExchangeRates`). Un test con
  el inventario vacío no representa un teléfono real: lo cazó la review. Se decide sobre el plan preliminar Y sobre el
  definitivo, que es el que sube;
  (3) **va ANTES de toda mutación y del guard de backend vacío**: ese guard SIGUE el adopt y cambia el modo, y con un corpus
  ajeno eso lo deja dentro de la cuenta, listo para subir en la primera edición. La tabla del marcador se lee por
  `fetchInventory` (paso `adopt-lineage`): ilegible es `.localFailure`, nunca «probado»;
  (4) **esperar no lo arregla**: `.lineageUnproven` → `adoptLineageUnproven` → causa definitiva del techo CORTO, con salida y
  texto propios (`effectLineageUnproven`). La espera legítima —lo que aún se importa— la para ANTES la quiescencia.
  Esa salida deja la marca SIN cuenta (`adoptClaimAccountHash = nil`): atada, `blocksReentry` impedía entrar con la cuenta
  buena, que es justo el arreglo cuando la persona eligió otra en el chooser.
  **No cubre el relevo de un líder callado**: el `created` del takeover de `claim_account` va a la subida del LÍDER, no al
  adopt, y ahí no hay marcador (el líder nunca llegó al cutover). Lo cubre la regla siguiente.
  Los tests del reconcile que suben algo necesitan el marcador del líder (`seedLeaderMarker` en `MigrationWorkExecutorTests`)
  o una fila compartida con su backend; los que prueban el bloqueo, un backend sin filas del inventario
  (`seedWindowCorpus(...).foreignBackend`).

- **Y lo que el puente de Grupos crearía antes del adopt no llega a crearse: el canal espera a que el adopt aterrice (2026-11-13).**
  Ticket `adopt-lineage-block-shows-connecting-for-fifteen-minutes`. Al entrar desde el Welcome en una cuenta
  con grupos, el canal bajaba ANTES del claim y el puente acuñaba en local «Grupos PEN», sus categorías, la pata y el
  borrador del gasto con identidades de ESTE teléfono; la cuenta ya los tenía con las del otro aparato, así que el adopt los
  leía sin linaje (`noSharedRows`) y la persona veía «Conectando… 60 %» 15 min. Le pasa a toda persona con grupos en un
  teléfono nuevo, no a un caso de datos ajenos. Tres cosas que no se tocan sin reabrirlo:
  (1) **el arreglo es el ORDEN, no el linaje**: reconocer esas filas como propias las haría subir, y la cuenta tendría dos
  cuentas de sistema y el mismo gasto de grupo dos veces. `AccountEntryGroupsHold` lo arma `WelcomeCloudSignInView.ensureSignedIn`
  ANTES de abrir la sesión (comodín si aún no la hay: no está medido qué disparador arrancaba el canal) y lo consulta
  `GroupsSyncClient.startIfEligible` antes de fijar su `context`, así que sin canal tampoco bajan el push ni la UI;
  (2) **se suelta al aterrizar** (`.cloud` con `CloudSyncRuntime.canRunDomain()`), cuando Grupos corre detrás del pull
  personal en el mismo ciclo (paso 5.6) y el puente encuentra lo que la cuenta ya tenía; también cuando la cuenta es solo de
  grupos y al cerrarse la pantalla sin un adopt que proteger. Frena con plazo de 1 h **o** con una migración en vuelo en el
  journal (el adopt puede esperar al import horas); un journal ilegible decide por el plazo;
  (3) **no es `CompleteAccountAdoptPending`**, el de la invitación, que se suelta al EMPEZAR el adopt porque su trabajo es el
  guard cross-cuenta. Una entrada nueva a una cuenta que adopte arma el mismo candado. Residual: un teléfono que ya tenía
  sesión solo-grupos con sus patas puenteadas y adopta una cuenta completa sigue chocando con el linaje (el candado no
  borra lo que ya existe). Lo fija `YalaTests/CloudSync/AccountEntry/AccountEntryGroupsHoldTests`.

- **Y la IDA tampoco sube su corpus sobre el de otro dispositivo: el relevo prueba el linaje en la identidad (2026-09-24).**
  Ticket `migration-takeover-uploads-without-a-lineage-check`. `claim_account` da `created` a un dispositivo que reclama con
  `migration` cuando el líder lleva más de 60 min sin latir (el relevo), y el cliente no lo distinguía de un alta: subía su
  corpus encima de lo que el otro alcanzó a subir, fuera o no el mismo. Cinco cosas que no se tocan sin reabrirlo:
  (1) **la pista es del servidor** (g16_03): todo `created` lleva `has_personal_writes` (fila en `sync_seq_counters`), que
  `performClaim` guarda y `handle` journalea en `MigrationState.forwardLineageUnverified` (schema 16) en el MISMO save que
  ENTRA en la identidad. **En `handle` y no en `driveClaim`**: el seguidor que recibe el relevo entra por `pollLeaderInternal`,
  que es otro claim, y es justo el caso del ticket. `false` no comprueba —el alta normal no paga nada—; `true` y la AUSENCIA
  comprueban, y `nil` en el journal también (una fila de antes de la v16): falla cerrado. Va en los cinco `created` porque la
  respuesta perdida de un relevo se reintenta por la rama del mismo líder;
  (2) **la prueba es una identidad compartida** (`MigrationWorkExecutor.checkForwardLineage`): alguna fila VIVA del backend
  está en el inventario local, en su tabla. `exchange_rates` no cuenta ni para pedir ni para dar prueba
  (`adoptLineageExemptTables`). No es el marcador (el líder callado no llegó al cutover) ni el faro (lo escribe el propio
  claim del relevo). El relevo legítimo la tiene al instante porque la subida va por tablas en orden UTF-8 y `accounts` va
  primero, con una identidad (`Account.shortcutID`) que nace con la fila y viaja por CloudKit sin esperar al líder.
  **Y la compartida sola no basta, como en el adopt** (2026-09-24, ticket
  `migration-takeover-may-duplicate-rows-whose-leader-identities-never-arrived`): en cada tabla con algo que subir tienen
  que estar ya TODAS las filas vivas del backend (`adoptSharedRowsProof`, la misma función; si no,
  `ForwardLineageOutcome.accountRowsMissing`). Medido: el servidor solo deduplica por `(user_id, sync_id)`, los testigos
  `SyncIdentity` del rebind son locales de cada teléfono (store de metadatos, `cloudKitDatabase: .none`: el relevo nunca
  tiene los del líder) y el
  `verify` baja las copias del líder ANTES del Merkle, que así CUADRA con el libro doble. Sin la cobertura, un relevo cuyas
  identidades sintéticas (movimientos, categorías, borradores, favoritos, comercios) no llegaron las acuñaba de nuevo y
  duplicaba lo que el líder había subido; el test que daba `proven` a ese caso fijaba el bug como contrato;
  (3) **el Merkle tiene que dar la enumeración por completa ANTES de cualquier veredicto** (`verifyEnumerationComplete`):
  para «no hay nada» y «no comparte nada», y desde el 2026-09-24 también para «llegó todo» —hasta ese día una compartida
  probaba sin él—, porque la página que faltó es justo la que escondería las filas que no están. Una enumeración incompleta
  es `transient`, nunca `unproven` ni `proven`;
  (4) **va en `driveIdentity` ANTES de `assignIdentity()`**, tras la quiescencia de la pasada, y probada se journalea `false`
  para no enumerar otra vez. `accountRowsMissing` tiene su bloqueador y su texto (`ForwardStepBlocker.leaderRowsNotArrived`,
  `storage.failed.stepLeaderRowsNotArrived`, la misma pantalla `.lineageExit` de la bienvenida, que lleva el motivo): el de
  `unproven` dice «no coinciden» y pide revisar la cuenta, falso en el mismo iCloud. Un borrado hecho durante la espera
  lo dejaba sin salida hasta el 2026-09-24: regla siguiente.
  `unproven` es causa DEFINITIVA del techo corto del paso (`ForwardStepBlocker.lineageUnproven`,
  15 min) con texto propio (`storage.failed.stepLineageUnproven`, `StorageFailureCopyLogic.forwardLineageMessage`), el mismo
  en Almacenamiento y en la bienvenida (`CloudWelcomeSignInPhase.lineageExit`, con la flecha y «Reintentar»). La red y la
  enumeración incompleta van al largo;
  (5) **reintentar ES la recuperación, y por eso el sello `.proceedMigration` se queda**: el relevo bloqueado sigue siendo
  líder, así que toda entrada suya recibe `created` y vuelve a comprobar; el legítimo bloqueado en falso (un import lento,
  un `shortcutID` que cada dispositivo reparó por su cuenta) pasa cuando sus datos llegan. Se probó retirar el sello y la
  review lo tumbó: no cortaba el bucle —el adopt que recomienda la puerta de «Migrar» lo reabre— y dejaba al legítimo sin
  salida. Residual aceptado: el relevo bloqueado se queda el lease hasta que caduca (no hay RPC para soltarlo). El líder
  desplazado que volvía y seguía subiendo se cerró en la regla siguiente.

- **Una fila que falta solo bloquea si aquí puede tener gemela (2026-09-24).** Ticket
  `lineage-coverage-blocks-forever-after-a-row-deleted-during-the-wait`. La cobertura de las dos reglas anteriores pedía
  TODAS las filas vivas de la cuenta, y una que este teléfono borró durante la espera —o fundió un deduplicador— no llega
  nunca: el único que la tombstonea en el backend es el motor del líder, callado. Relevo y adopt esperaban para siempre.
  El duplicado de #241 necesita que la MISMA fila esté aquí con otra identidad, así que `adoptSharedRowsProof` (la función
  de las dos) pregunta por las **candidatas**: las filas de esa tabla sin identidad del backend, que son lo único que sube.
  Siete cosas que no se tocan sin reabrirlo (las cazaron DOS rondas de review; la primera versión fallaba abierta):
  (1) **falla cerrado**: tras casar, una fila que falta sigue bloqueando mientras quede UNA candidata sospechosa. Solo
  dejan de serlo la que consta creada aquí DESPUÉS de la última escritura del backend (`provenNew`) y la semilla cuya
  clave de FUSIÓN es la de alguna fila sin explicar (`LineageTwinKey.fusion`: si sube duplicada, el deduplicador del
  arranque la funde con esa). «La clave de linaje no casa» NO prueba nada;
  (2) **«creada aquí después» se lee del historial de SwiftData** (`lineageRowsBornHere`): un insert en una transacción
  SIN el autor del espejo (`PrivateSignOutExportGateLogic.mirrorAuthorPrefix`, que firma lo que BAJÓ) posterior a la
  última escritura del backend (componente físico del HLC más alto de la enumeración) más 10 min por relojes desfasados.
  Solo se lee desde ese corte. Un HLC ilegible deja la última escritura en `nil` y NADA consta como nuevo. **Se apoya en
  que el espejo firme TODAS sus importaciones con ese prefijo**: lo mismo que el cierre de la sesión privada, y sin medir
  en device todavía (primer punto del device-QA de `session-exits-one-verb-per-session`). Si alguna no lo lleva, esto falla
  abierto. Residual aceptado: un desfase de relojes de más de 10 min (B adelantado o A atrasado);
  (3) **casar exige una clave ÚNICA**: una vez entre TODAS las vivas de la tabla en el backend y una vez entre las
  candidatas; y una fila del backend SIN clave legible apaga el casado de su tabla entera. Casa ⇒ la candidata TOMA la
  identidad del backend y se guarda antes de devolver `proven` (`resolveLineageCoverage`; si el guardado falla deshace SOLO
  lo suyo, sin `rollback`: el contexto es compartido). Importaciones, recurrentes y el `createdAt` que la migración ligera
  rellenó con `Date.now` en cada teléfono repiten el milisegundo, y casar dentro de un grupo cruzaría identidades;
  (4) **la clave de linaje (`LineageTwinKey`) usa lo que no se edita**: movimientos, borradores y favoritos por
  `created_at` en ms; comercios por `merchant_canonical`; categorías SEMILLA por la clave del deduplicador
  (`icon|color|isIncome`, la de `CategoryDeduplicationService.identityKey`). **Las categorías del usuario no tienen clave**:
  con el nombre, «borro Gym y renombro Sport a Gym» casaba la fila de Sport con la identidad de Gym. **Si cambias la clave
  de un deduplicador, cambia la de linaje o la de fusión**: un test las compara;
  (5) **identidad propia** (cuentas, subcategorías, presupuestos, etiquetas, avisos, cashflow, preferencias de puente): no
  casan —su UUID lo referencian los espejos CSV— y siguen la regla (1). Fusión: subcategorías semilla por icono (el
  criterio del deduplicador de categorías) y avisos de sistema por `typeRaw` (los `custom` no). Una fila que BAJÓ de
  iCloud sin estar en el backend puede ser la del líder re-identificada aquí (`repairCollapsedIdentityUUIDs`): bloquea;
  (6) **la única mutación nueva de `checkForwardLineage` es la re-identificación**, y en el adopt va antes del backfill,
  que ya no acuña identidad a las casadas (`identityAssigned` las descuenta). Leer candidatas o historial que falle es
  `.localFailure`, nunca «probado». El camino feliz (nada falta) no lee nada;
  (7) **lo que NO cierra, con ticket**: la fila borrada aquí antes del relevo ya NO vuelve en dos casos, y en el resto
  sí (sigue viva en el backend y el `verify`/pull la baja; ticket
  `row-deleted-during-the-relief-wait-comes-back-after-the-relief`). Sale con su tombstone en el outbox del relevo, solo con
  `.proven` y solo con testigo en el historial —un borrado sin el autor del espejo ni el del motor
  (`reliefDeleteWitnesses`)—: (a) **identidad propia** (opción B, `reliefOwnIdentityTables`), con el UUID preservado igual
  al del backend; (b) **sintéticas** (opción C, `reliefSyntheticTables`: movimientos, borradores, favoritos, comercios y
  categorías semilla), con el `syncID` preservado igual al del backend **y** la clave de linaje de esa fila legible, única
  en su tabla del backend (entera legible) y ausente de toda fila viva de aquí (`reliefSyntheticEligible`). **Vuelve** lo
  borrado ANTES de que llegara la identidad: esos modelos conservan solo `syncID` al borrar, no la clave, y con `syncID`
  nulo no hay con qué casar (residual con ticket `2026-12-09-borrado-sintetico-relevo-2-4`, sección «Residual»); y
  vuelven las categorías del usuario y los tipos de cambio (sin clave). Un historial o un inventario ilegibles y un
  encolado que falla no paran el relevo. El adopt SIN marcador contra una
  cuenta en la que otro teléfono escribe a diario no llega nunca a «creada después» (el corte es global a propósito).
  Desde el 2026-09-25 eso solo pasa si el primer adoptador no tenía cobertura total: si la tenía, releva el marcador y los
  siguientes entran por él (regla «Y el adopt que entra sin marcador deja el suyo»). Y sigue esperando, con el techo de 15 min
  y su texto, el teléfono que conserva una fila del líder sin su identidad que no casa: el caso que #241 protege.

- **Y el líder DESPLAZADO no sube ni una página más: la ida sube solo con el lease confirmado (2026-09-24).** Ticket
  `displaced-migration-leader-keeps-uploading-after-a-takeover`. El linaje protege a quien TOMA el relevo; el teléfono que lo
  pierde no vuelve a pasar por la identidad, y seguía subiendo desde su cursor encima de lo del nuevo líder hasta que el
  `cutover` le decía `other_leader`. Cuatro cosas que no se tocan sin reabrirlo:
  (1) **la puerta va delante de CADA página y de cada verificación** (`MigrationWorkExecuting.confirmMigrationLease`, en
  `driveUpload` y `driveVerify`), no de cada pasada: una pasada suspendida más de 60 min se reanuda a mitad. Solo `.held`
  sube; `.lost` sale; `.unconfirmed` (red, 5xx, `no_profile`, `bad_action`, 401 con la sesión guardada) y `.sessionExpired`
  (sesión borrada) esperan con el trato de la red y de la sesión de cada fase. La verificación entra porque empuja el
  outbox y trae el corpus de la cuenta;
  (2) **una confirmación vale 60 s contados desde que se PREGUNTÓ, con `ContinuousClock`**: el servidor estampa el lease
  después de recibir la pregunta, y el reloj monotónico sigue contando con el teléfono en reposo —cuando caduca el lease—
  y no se mueve si cambian la hora. **Sin throttle de intentos**, a diferencia de `sendLeaseHeartbeatIfDue` (que arma el
  suyo también con un rechazo): cada pregunta sin `ok` deja la siguiente sin confirmar, y nada se cachea, porque el mismo
  teléfono puede volver a liderar tras «Reintentar». El requisito del protocolo no tiene default: un `.held` heredado sería
  una puerta que falla abierta;
  (3) **`not_in_progress` también es «perdido»**: `migration_progress` mira «¿hay migración en curso?» ANTES que «¿quién
  lidera?», así que es lo que recibe el desplazado cuando el nuevo líder ya terminó. En la subida no llega por otro camino;
  (4) **sale EN EL ACTO** (`MigrationEvent.migrationLeaseLost`, solo desde `uploadingSnapshot` y `verifying`, a
  `failedRollback` con `[.rollback]`) y journalea `forwardStepExitReasonRaw = otherDevice`: texto `stepOtherDevice` en
  Almacenamiento. Sin techo porque ninguna espera devuelve el lease; el `cutover(.pending)` conserva su techo de 15 min
  para el mismo `other_leader`. La subida ya no llama a `sendLeaseHeartbeatIfDue`: la puerta la sustituye y lee la respuesta.
  **Y el lease cambió de significado, a propósito**: antes solo latía una página CONFIRMADA, así que un líder conectado cuyo
  push fallaba (5xx, un rechazo transitorio) dejaba caducar el lease y otro tomaba el relevo — justo el escenario de este
  bug. Ahora late cada pasada que PREGUNTA (≤ 1/min), también en la verificación: el lease dice «el líder está vivo», no «el
  líder avanza». Un líder sin red sigue sin latir y pierde el lease a los 60 min, como antes; el que se atasca conectado lo
  conserva hasta su propio techo, y el seguidor espera con el suyo. Además la confirmación caduca a MEDIA página: los trozos
  del push (50 filas) y el pull de la verificación se cortan si la confirmación tiene más de 30 min
  (`MigrationWorkExecutor.leaseInFlightBudget`), el caso de la app congelada entre dos trozos. Residual con ticket: la
  bienvenida pinta esta salida como error de red (`welcome-shows-a-takeover-exit-as-a-connection-error`). El líder que
  pierde el lease DESPUÉS del cutover va en la regla siguiente.

- **Y después del cutover el líder desplazado no sube, no sale: averigua quién cerró y se une (2026-09-24).** Ticket
  `leader-displaced-after-the-cutover-pushes-its-residual-in-the-reconcile`. El lease puede caducar esperando el marcador
  o el relanzamiento (ahí no late nadie), y `claim_account` daba el relevo sin mirar `migrated_at` (medido en producción;
  lo cierra g16_04, en la regla siguiente). El reconcile
  de `done` empujaba el residual encima de la migración del otro y reintentaba el efecto —con su `complete`
  `other_leader`— en cada arranque, con Almacenamiento
  diciendo «nube activa». Cinco cosas que no se tocan sin reabrirlo:
  (1) **aquí no hay salida a iCloud**: el marcador ya se exportó y el corpus del líder está verificado en la cuenta. La
  salida de la regla anterior (`failedRollback`) contradiría «el cutover jamás hace rollback». Por eso la máquina no
  cambia: todo vive en el efecto (`MigrationWorkExecutor.resolvePostCutoverLease`);
  (2) **la puerta va delante del drain y del push**, y el push lleva el mismo `continueWhile` de 30 min que la subida. Un
  push que entrega menos resultados que filas (un trozo cortado) lanza `sweepTransient` ANTES del `complete`: el Worker
  contesta un resultado por delta (`gateway/src/sync/routes.ts`), así que menos es un barrido a medias;
  (3) **`not_in_progress` del latido es AMBIGUO aquí**, a diferencia de la subida: también lo recibe el líder cuyo propio
  `complete` llegó y perdió la respuesta. Lo desempata `complete`, que el RPC contesta `ok` al líder aunque la migración
  ya esté cerrada (guard de líder primero). Tratarlo como «perdido» dejaba sin cerrar a un líder legítimo;
  (4) **con `other_leader` en el `complete`, un claim de migración decide**, y va DIRECTO a `accountClient.claim`, no por
  `performClaim`, que estamparía el sello de ese claim (`claiming_in_progress` dejaba al runtime sin arrancar):
  `created` = el otro dejó caducar el lease y este vuelve a liderar (se confirma con otro latido antes de subir);
  `claiming_in_progress` = el otro sigue vivo → espera sin subir, sin canario (el re-kick de 30 s lo repetiría);
  `existing_stable` = la migración ya no está en curso (la cerró el otro, o la cuenta volvió a iCloud) → el efecto
  termina con el sello `.routeReturningUser` y el residual viaja por el sync normal de una cuenta cerrada (si la cuenta
  está VOLVIENDO a iCloud, el push recibe el 409 de cuenta revirtiendo, como cualquier otro dispositivo). Ese claim sí
  escribe una cosa: con `existing_stable` estampa `personal_adopted_at` (g16_02), que es verdad —este teléfono entra en
  la cuenta— y solo pesa en la rama g16_01, cerrada para una cuenta con contador. La espera dura lo que la migración del
  otro: termina, o deja de latir y a los 60 min este teléfono recupera el relevo. **El runtime NO se para mientras tanto**
  (medido el 2026-09-25): `CloudSyncRuntime.canRunDomain` no mira los efectos pendientes y el sello sigue en
  `.proceedMigration` hasta el cierre, así que el arranque lo pone en marcha con el reconcile pendiente (ticket
  `cloud-engine-can-start-with-a-reverse-abort-pending`). Que `complete` de quien NO lidera conteste `other_leader` y no
  `not_in_progress` está medido en el cuerpo vivo (md5 `14fc5e2c…`: las acciones de ida miran el líder antes que nada);
  (5) **sin texto nuevo, a propósito**: no hay nada que la persona pueda decidir y «Nube activa» es verdad en cuanto se une.
  Canario `cloudPostCutoverLeaseLost` (`joined` | `retaken`).

- **Y el servidor ya no da ese relevo: después del cutover, quien llega entra en la cuenta (g16_04, 2026-09-24).** Ticket
  `claim-grants-a-takeover-after-the-leader-passed-the-cutover`; decisión de Jürgen: B adopta, no espera ni releva. Con
  `migrated_at` puesto y el lease del líder vencido, `claim_account` contesta `existing_stable` —con y sin `migration`;
  con ella estampa `personal_adopted_at`— y **no cambia de líder**. Tres cosas que no se tocan sin reabrirlo:
  (1) **el líder apuntado ES el del cutover**: `migrated_at` solo lo estampa el `cutover` del líder, y con la migración en
  curso el único otro que cambia de líder es `reverse_claim`, que la cierra. Por eso quien hizo el cutover ya no pierde el
  lease ante otra ida: al volver, su latido da `.held` y cierra con su `complete`. Las ramas `created`/`claiming_in_progress`
  del paso (4) de la regla anterior quedan para un servidor sin g16_04, y se conservan porque el cliente no sabe cuál le
  contesta;
  (2) **el cliente no cambia**: `existing_stable` ya lleva al adopt por las tres puertas (poll del seguidor, `driveClaim`
  con `adoptIfExisting`, alta del Welcome) y ninguna lee `profile.migration_in_progress`. La cuenta queda con la migración
  del líder abierta hasta que vuelva, y eso no bloquea nada: el Worker no mira `migration_in_progress` en el push. Un
  adoptador sube solo sus huérfanas (`runAdoptOrphanReconcile`), nunca el corpus entero. Con algo que subir, el adopt no
  necesita el marcador que el líder puede no haber exportado aún: le basta una fila de la cuenta (regla del adopt, punto 1).
  Residual con ticket: una huérfana del adoptador puede ganar a la edición que el líder ausente aún no subió
  (`adopt-orphan-with-a-fresh-hlc-beats-the-absent-leaders-edit`);
  (3) **lease vigente, latido nulo y antes del cutover, sin cambio**: con el lease vivo el líder cierra enseguida
  (`claiming_in_progress`); un latido nulo nunca vence; y sin `migrated_at` el relevo legítimo sigue. El banco (27
  escenarios, 13 mutantes) está en `qa/cloud/g16_04_claim_no_takeover_after_the_cutover.sql`.

- **Y lo que el líder desplazado exporta TARDE a iCloud no le cambia la identidad al relevo (2026-09-24).** → checklist `syncid-cambiado-escribe-testigo`, `lectura-fallida-no-es-vacio`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §4.

- **Y el borrado de una fila re-identificada sale también con la identidad que el backend conoce (2026-09-25).** Ticket
  `relay-row-rekeyed-then-deleted-tombstones-the-leader-identity`. La restauración de la regla anterior solo alcanza a las
  filas VIVAS; si el usuario borra una fila re-identificada antes de la siguiente, el drain emitía el tombstone con
  `tombstone[\.syncID]` —la identidad del líder, que el backend no conoce— y el movimiento reaparecía en los otros
  teléfonos (y el Merkle de la verificación no cuadraba). Seis cosas que no se tocan sin reabrirlo:
  (1) **el vínculo es la fila por su `Z_PK` (con el identificador del store), no el record de CloudKit**: el cambio de
  identidad del espejo es un update del MISMO objeto y Core Data no reutiliza `Z_PK` en un store. El record del objeto
  borrado solo se lee hasta que el espejo exporta el borrado (segundos con red; del cutover al relanzamiento pueden ser
  horas), así que no sirve de testigo. El registro es `RelayIdentityLedger` (JSON en Application Support), sembrado por
  `assignIdentity` con los seis tipos acuñados. **Se fusiona, nunca se recorta** durante la migración: la entrada de una
  fila ya borrada es la que hace falta, y una pasada repetida tras un kill no puede tirarla;
  (2) **es un fichero y no un modelo porque lo leen DOS motores**: el executor tiene su propio `CloudSyncEngine`
  (`CloudMigrationController.makeExecutor`) y el runtime otro, y el registro tiene que sobrevivir al relanzamiento del
  cutover. Los dos leen `relayIdentityLedgerURL`, que en producción es `RelayIdentityLedger.defaultURL`; los tests lo
  apuntan a su directorio (el helper `makeExecutor` de `MigrationWorkExecutorTests` lo hace para motor y executor);
  (3) **salen LAS DOS identidades, no una traducción**: desde un teléfono no se sabe cuál conoce el backend —en el relevo es
  la del registro; en el líder desplazado, al que el espejo le trae la del relevo, es la preservada—, y `apply_delta`
  guarda como borrada una identidad que no conoce (medido en producción el 2026-09-25: inserta la fila con
  `deleted = true`), así que la que sobra no hace daño. La del registro se añade solo con las condiciones de la
  restauración (`CloudSyncEngine.relayTombstoneIdentity`): la preservada NO tiene testigo, la del registro sí, de su tipo
  y con las tres coordenadas, y ninguna fila viva la lleva. Si añades un camino local que cambie un `syncID` ya puesto SIN
  escribir el testigo, esto también lo leerá como obra del espejo;
  (4) **un testigo o una fila que no se dejan leer abortan la vuelta ENTERA del drain** (`RelayTombstoneReadFailure`,
  `drainOnce` devuelve `false`), no solo su transacción: con `true`, el guard D-1 del pull y el `complete` del reconcile
  daban por completo un outbox al que le faltaba el borrado (lo cazó la review). Un registro ilegible, o que no se puede
  escribir al sembrar, deja rastro (`relayIdentityLedgerUnavailable`) y sale solo la preservada, como antes: parar la
  migración por esta red (un disco lleno) sería peor que el daño que cubre;
  (5) **se retira por MARCA, no por fase**: el cierre del reconcile de `done` (`stampMigrationFinished`) la pone y el primer
  drain completo DESPUÉS borra el registro. Con la fase a secas el runtime podía retirarlo antes de que el reconcile
  restaurara (arranca con el reconcile pendiente). **Si esa restauración toleró unos metadatos de CloudKit ilegibles, no
  se marca**: pudo quedar una fila viva con la identidad del líder y el registro es lo único que traduciría su borrado.
  La vuelta atrás antes del cutover (`.rollback`) lo borra; sembrar quita una marca vieja;
  (6) canario `cloudRelayTombstoneTranslated` (el tipo).
  Residuales con ticket: un teléfono que se actualice a este build DESPUÉS de su `assignIdentity` no tiene registro y sigue
  como antes (`relay-identity-ledger-missing-after-an-update-mid-migration`). Que la restauración de #243 en el líder
  desplazado tras el cutover duplicara se descartó el 2026-09-25: esa identidad está en el backend (punto (4) de la regla
  anterior).

- **Y en el ADOPT tampoco: el marcador prueba el linaje, no las identidades (2026-09-25).**
  Ticket `adopt-window-late-leader-identity-export-can-duplicate-after-the-remount`. Un teléfono que adopta
  recibe por su espejo lo que exporta TARDE un líder desplazado (qué gana CloudKit sigue sin medir; se diseña para el peor
  caso, como en #243). Dos ventanas, medidas con tests que fallaban sin el arreglo:
  - **antes del reconcile de huérfanas**, la grande: del remonte del relevo al adopt pueden pasar días, y a partir de ahí
    CloudKit se queda con la identidad del líder (el relevo ya no espeja y no la devuelve). Con el marcador,
    `adoptLineageGate` salía en `adoptLineageProven` sin casar nada: la fila re-identificada subía como huérfana y el
    duplicado quedaba EN EL BACKEND. Le pasa también al líder desplazado cuando entra en la cuenta;
  - **del reconcile al remonte**, la del ticket: el runtime arrancaba, drenaba la edición bajo la identidad nueva (fila
    aparte en el backend) y el pull creaba un born-remote con la copia del backend.
  Seis cosas que no se tocan sin reabrirlo:
  (1) **con el marcador, las filas sin identidad del backend casan por clave de linaje ÚNICA con las que faltan**
  (`rebindRekeyedRows`, sobre el plan PRELIMINAR, antes del backfill; `lineageKeyRebinds`, la misma función del paso 1 de
  `adoptSharedRowsProof`). **Las que no traen identidad también**: la primera versión las dejaba fuera y la review lo
  tumbó, porque en un reintento el backfill anterior ya se la había dado y el mismo teléfono casaba o no según hubiera
  fallado el push. El canario cuenta solo las que traían otra identidad. En el plan definitivo no se casa;
  (2) **lo que no casa NO bloquea, a propósito**: el líder desplazado trae también filas que creó sin red, que no están en
  el backend y tienen que subir, y con el marcador faltan casi siempre filas (lo que el relevo escribe tras su remonte no
  llega por CloudKit). Bloquear dejaba fuera para siempre a todo teléfono que adopte. Sube como antes: las categorías del
  usuario no tienen clave, los movimientos cuyo `createdAt` rellenó cada teléfono tampoco casan, los tipos de cambio no
  piden linaje (`adoptLineageExemptTables`) y una gemela BORRADA en el backend no casa (el casado mira solo las vivas),
  así que el movimiento borrado vuelve. Residual con ticket
  (`adopt-rekeyed-rows-without-a-unique-lineage-key-still-duplicate`);
  (3) **el adopt siembra `RelayIdentityLedger` con sus identidades DEFINITIVAS** (`pinAdoptedIdentities`, tras la guarda
  definitiva y antes del primer `await` que la sigue, en todas las salidas que terminan el adopt, también sin huérfanas),
  captura las coordenadas de sus testigos (el drain las pide para traducir un borrado, #244) y deja la **marca del adopt**
  (`RelayIdentityLedger.markAdoptPin`). Sembrar quita esa marca: la siembra de una ida no la hereda;
  (4) **el runtime restaura al arrancar tras el remonte, antes de su primer drain y de su primer pull**
  (`CloudSyncEngine.restoreAdoptedRelayIdentitiesIfPinned`, en `CloudSyncRuntime.start`), y marca el registro para que ese
  drain lo retire. **Por `Z_PK`, no por coordenadas** (`restoreRelayIdentitiesFromLedger`): tras el remonte no hay espejo y
  la lectura de sus metadatos no está medida. Mismas condiciones que el tombstone de #244 menos las coordenadas: la
  identidad de ahora sin testigo, la del registro con testigo de su tipo, ninguna fila viva que la lleve y una sola fila que
  la reclame. Sin la marca no hace nada: la ida la sigue retirando el reconcile de `done`. Si falla, la marca se queda y
  el motor arranca igual (el registro sigue traduciendo borrados);
  (5) **en un reintento del adopt, la misma restauración al empezar el reconcile, solo hacia identidades que el backend
  conoce (vivas o borradas) o que ya esperan en el outbox** (`onlyTo`). Las del outbox cuentan porque la huérfana que la
  pasada anterior encoló y no llegó a subir aún no está en el backend: sin ella la fila subía con las dos (lo cazó la
  review). Un outbox ilegible es `.localFailure` con rastro (`adopt-reconcile-restore`). Por eso el adopt NO llama a `restoreRelayIdentities`: en el líder desplazado el
  testigo huérfano con coordenadas es SU identidad, que el backend no ha visto, y la restauración de la ida se la pondría;
  (6) canario `cloudRelayIdentityRestored`, el mismo de #243: mide lo mismo, que CloudKit le dio la razón al líder.

- **Y el adopt que entra sin marcador deja el suyo: el relevo del marcador (2026-09-25).** Ticket
  `markerless-adopt-stays-blocked-while-another-device-writes-to-the-account`. **Medido**: el líder no apaga su espejo sin
  exportar su marcador (paso 4), así que «otro teléfono escribe a diario y yo no tengo marcador» no sale de un líder que
  terminó: sale de una cuenta cuyo líder nunca lo exportó (murió o abortó tras el cutover del servidor) y en la que el que
  escribe es un ADOPTADOR. Los adoptadores no escribían marcador, y todo teléfono posterior —también el líder abortado,
  que vuelve «por adopt»— se quedaba fuera para siempre: sus filas que faltan crecen cada día y nunca viajan por iCloud.
  Flota: producción con 0 perfiles ese día, y el bloqueo solo dejaba `os_log`. Seis cosas que no se tocan sin reabrirlo:
  (1) **releva solo con COBERTURA TOTAL** (`adoptCoverageComplete`): toda fila viva del backend, en TODAS las tablas y
  fuera de `exchange_rates`, está aquí con su identidad, y hay al menos una. Más estricta que la prueba del adopt, que
  tolera filas que faltan sin gemela posible: el marcador lo va a creer otro teléfono sin mirar nada. Con eso vale lo
  mismo que el del líder: quien lo importa trae antes todo lo que el backend tenía (el espejo exporta en orden, lo mismo
  que asume el marcador del líder), y lo que se escribe en la nube después no pasa por iCloud, así que no tiene gemela.
  Sin marcador de ESTA cuenta (uno de otra no cuenta) y solo tras un reconcile `.completed`, en UN sitio
  (`relayAdoptMarkerIfCovered`, detrás de `uploadAdoptOrphans`);
  (2) **se distingue por el prefijo `relay:` de `writerDeviceID`** (`CloudMigrationMarker.isRelay`), sin campo nuevo (el
  schema de CloudKit pediría deploy a Production). No por el `deviceID`: `identifierForVendor` puede ser nil y entonces
  cambia en cada arranque;
  (3) **el líder no lo cuenta**: `isMarkerExported` y el aborto del paso 4 (`.deleteCutoverCloudKitMarkers`, efecto
  append-only) miran solo los del cutover. Si el aborto lo borrara, el borrado se exportaría y dejaría fuera a todos otra
  vez; y el líder abortado que lo conserva entra por adopt, que es lo que la cuenta necesita. **La reversa sí los borra
  todos** (`.deleteCloudKitMarker`): ahí la nube deja de mandar. `MigrationRunner.markerSeqCut` también los salta (corte 0:
  el adoptador no sabe el del líder);
  (4) **el adopt espera a verlo exportado antes de armar el apagado del espejo** (`relayMarkerAwaitingExport`, en
  `runAdoptFlow` antes y después del reconcile, con `adoptRetry(reason: "relayMarkerExport")`: el runner lo trata como la
  red). Es el paso 4 del líder para el relevo: con el par armado, el relanzamiento monta sin espejo y el marcador se queda
  en local. **Tope: 10 min desde `migratedAtStamp`** (`relayMarkerExportBudget`); vencido, o con el reloj atrasado por
  debajo del sello, entra igual: la espera es un añadido y no puede dejar fuera de la nube a quien releva. Un fallo al
  leerlo tampoco espera. El reintento de la espera sale antes del reconcile (no enumera el backend cada 30 s);
  (5) **canarios**: `cloudAdoptMarkerRelayed` (`exported` | `unconfirmed`, al terminar la espera, no al escribirlo) y
  `cloudAdoptLineageBlocked` (`noSharedRows|rowsMissing` × `active|quiet|unknown`, una vez por proceso;
  `active` = el backend se escribió en las últimas 24 h). `rowsMissing|active` sostenido es este ticket sin arreglar;
  (6) **lo que NO cierra**: el primer adoptador sin cobertura total (borró o fundió una fila de la cuenta) no releva, y los
  siguientes siguen fuera mientras alguien escriba (ticket `markerless-adopt-without-full-coverage-never-relays-the-marker`).
  Y el relevo le lleva a estas cuentas los residuales del camino del marcador: la fila sin clave única de un adoptador
  concurrente sube duplicada (`adopt-rekeyed-rows-without-a-unique-lineage-key-still-duplicate`), donde antes se bloqueaba.
  Ninguna lente encontró un duplicado propio del relevo que no exista ya con el marcador del líder.

- **Y con el espejo adjunto, el adopt no juzga un store al que aún no ha llegado el corpus de iCloud (2026-09-25).** Ticket
  `adopt-on-an-empty-store-uploads-what-the-mirror-imports-before-the-relaunch`. **Medido**: el adopt corre con el espejo
  ADJUNTO en el resume del arranque, en el «Ya tengo una cuenta» de un Welcome que se mató a mitad (el fichero del store ya
  existe y no hay neutro) y en Ajustes (que casi siempre llega con categorías del onboarding: ahí decide la guarda). Nada
  fuerza el relanzamiento, el espejo sigue importando, y el drain traduce los imports como cualquier escritura. Con el store
  sin nada que pida linaje, la guarda devolvía `nil`, el adopt armaba la nube y el corpus que bajaba después subía entero en
  el primer drain. Cinco cosas que no se tocan sin reabrirlo:
  (1) **el paso 0-bis del reconcile** (`awaitICloudCorpusIfNotLocal`, antes de la red del backend): con el espejo adjunto y
  ninguna fila local fuera de las tablas exentas (`adoptInventoryHasLineageRows`), le pregunta a CloudKit sin el espejo
  (`ICloudPersonalCorpusProbe.adoptRelevantRecords`). `found` → `.awaitingICloudCorpus` → `adoptRetry` (techo LARGO);
  `none`/`noAccount` → sigue; `failed` → `.transient`: **sin respuesta no se entra**;
  (2) **tras un `found`, la primera tanda no basta**: espera a `adoptImportSettled` (primer import del proceso terminado y
  quieto) aunque ya haya filas, y solo entonces decide la guarda. Sin eso, una fila de la cuenta apagaba el paso 0-bis y el
  resto del corpus quedaba por encima del ancla del paso 3 (lo cazó la review). El `found` vive en memoria: un kill a mitad
  deja que la pasada siguiente juzgue lo que haya llegado, el import-lag de siempre;
  (3) **los tipos que busca son los que la guarda contaría** (`CD_` + `CloudSyncEngine.personalEntityNames` menos
  `adoptExemptEntityNames`), y `AdoptICloudCorpusCheckWiringTests` ata esa exención a `adoptLineageExemptTables` entidad a
  entidad. Baja solo metadatos (`desiredKeys: []`) y para en el primero: los tipos de cambio de ESTE teléfono ya están en esa
  zona (el espejo los exporta) y por eso no cuentan;
  (4) **los seams nacen apagados** (`adoptMirrorAttached` `{ false }`, la sonda `.failed("unwired")`, `adoptImportSettled`
  `{ true }`): el testigo del mount MIENTE en el host de test. Producción los inyecta en `CloudMigrationController.makeExecutor`
  con `attachesCloudKitMirror` —no `isICloudAvailable`, que mide Drive— y el mismo test lo fija;
  (5) **falla cerrado, con precio**: una sonda que no contesta, o un espejo que nunca baja lo que la zona tiene, dejan a esta
  población esperando hasta el techo de 72 h (`effectStalled`) donde antes entraba al momento. El canario
  `cloudAdoptICloudCorpusChecked` (`found|none|noAccount|failed:<motivo>`) lo hace visible; `failed:` sostenido en la flota es
  la sonda rota en producción. Y el 2.º teléfono de una cuenta nacida en la nube cuyo iCloud tiene un corpus VIEJO de Yala ya
  no entra por ganarle la carrera al import: sale por linaje, como siempre que el import llegaba antes.
  **Anclar la línea base sin transacción personal NO era el arreglo**: un teléfono real siempre tiene una (los tipos de cambio
  del arranque) y lo importado después del paso 3 queda por encima de cualquier ancla. Tampoco `hasCompletedFirstImport` solo
  (no se enciende con un iCloud sin nada que importar) ni la gracia de `BootSaveGateLogic` (falla abierta con un import lento).
  **Sin medir en device**: CloudKit no existe en el simulador. En `Yala Dev` con `.localNoMirror` la sonda mira el contenedor
  `.dev` y el espejo `.automatic` puede usar otro (solo desarrollo). Residuales con ticket: lo que llega al espejo DESPUÉS de la
  respuesta —otro teléfono del mismo Apple ID que escribe, o una cuenta de iCloud que se inicia tras un `noAccount`— sube igual
  (`adopt-window-uploads-what-reaches-the-mirror-after-the-icloud-check`). Lo que un import tardío trae de filas que el backend
  ya conoce se cerró el mismo día: regla siguiente.

- **Y lo que el espejo importa TARDE de filas que el backend ya conoce no sube: manda el backend (2026-09-25).** Ticket
  `adopt-window-late-imports-overwrite-newer-cloud-edits`. Tras el paso 3 del adopt (`fastForwardHistoryBaseline`) el espejo
  sigue adjunto hasta el remonte, y lo que importa ahí lo lee el primer drain tras relanzar —el síncrono de
  `CloudSyncRuntime.start`, detrás de `restoreAdoptedRelayIdentitiesIfPinned`—, y sube ANTES del primer pull. De una fila que el backend ya tiene, eso es la versión vieja de iCloud, y
  traducida subía con un HLC fresco que ganaba por LWW a la edición más nueva de la nube. Se eligió no traducirla —el pull
  trae la del backend— en vez de acuñarle el HLC que tenía: ese HLC no viaja por CloudKit y no hay de dónde leerlo. Cinco
  cosas que no se tocan sin reabrirlo:
  (1) **qué conoce el backend lo dice la enumeración del reconcile** (vivas y borradas, `enumeration.known`), guardada junto
  al registro del adopt (`RelayIdentityLedger.writeAdoptBackendKnown`, fichero `….backend-known`) por `pinAdoptedIdentities`,
  detrás de la marca del adopt. Vive y muere con el registro: la siembra de una ida la quita, la vuelta atrás la borra, la
  salida por backend vacío (`abortedEmptyBackend`) quita la de una pasada anterior, y la retira el primer drain completo
  después de que la restauración del arranque marque el registro. Si esa restauración lanza, no hay marca y la lista sigue
  hasta un arranque que termine: inerte, porque sin espejo no hay imports. **La retirada decide por la MARCA, no por el
  fichero del registro** (`retireRelayIdentityLedgerIfFinished`): un adopt sin filas acuñadas con testigo no escribe el
  registro, y con el guard de antes la lista se quedaba para siempre;
  (2) **altas, cambios y borrados**, no solo altas: un cambio o un borrado que el espejo trae de una fila conocida también
  subía con HLC fresco. **El borrado se mira con sus DOS identidades**: re-identificada por el espejo, la preservada es la
  del líder y la del registro (`relayTombstoneIdentity`) es la que el backend conoce; mirando solo la primera, el tombstone
  traducido salía (lo cazaron dos lentes de la review). Por eso esa función ya no emite su rastro ni su canario: los deja
  `translateChange` cuando el borrado sale de verdad. El borrado que no sale deja que el pull devuelva la fila (la
  resurrección benigna del residual (b) del reconcile) o la borre si el backend ya lo hizo. Si el cursor del pull ya hubiera pasado esa fila, la cura el Merkle
  (reset y re-pull en `runMerkleVerification`), inferido y sin test;
  (3) **las altas se filtran sin mirar el autor; cambios y borrados, solo con el del espejo**
  (`PrivateSignOutExportGateLogic.mirrorAuthorPrefix`). Dentro de la ventana ningún camino local da a una fila NUEVA una
  identidad que el backend ya tiene —el barrido acuña UUIDs frescos, el alta que baja del pull la firma el motor, y el
  REBIND de `backfillIdentities`, que sí reusa la identidad de un testigo, corre en el reconcile, antes del paso 3—, así que
  el alta no depende de una firma sin medir en device; lo que se edita o borra en este teléfono en la ventana sí sale, con
  cualquier otro autor. **Si añades un camino que inserte una fila con una identidad del backend después del paso 3, este
  filtro se la come**;
  (4) **lo que el backend NO conoce sigue subiendo**: es `adopt-window-uploads-what-reaches-the-mirror-after-the-icloud-check`.
  Y lo que el backend aprendió después de la enumeración (otro teléfono que sube en la ventana) no está en la lista: sube
  como antes. Tampoco cierra una edición de este teléfono en la ventana sobre una fila que el espejo pisa DESPUÉS: el drain
  construye el cambio desde la fila viva y sube, en las columnas que el usuario tocó, el valor que dejó el espejo (ticket
  `adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it`);
  (5) **una lista ilegible es «como antes»**, con rastro (`relayIdentityLedgerUnavailable(step: "drain-backend-known")`):
  parar el motor por esta red sería peor, la regla del registro. Canario `cloudAdoptLateImportSkipped` (tipo, cuántos),
  contado solo en las transacciones que el drain consume: distinto de cero mide lo que el ticket solo pudo inferir, **salvo
  en un drain que re-anclara el token** (`historyTokenRecovered`): esa recuperación relee un margen anterior al paso 3 y sus
  imports también se saltan y se cuentan.
  **Cambió un contrato de `adopt-window-late-leader-identity-export-can-duplicate-after-the-remount`**: sus tests afirmaban
  que la edición que el espejo trae junto con la re-identificación sube tras restaurar; ahora no sube y manda el backend,
  y sigue sin duplicarse. Lo fijan los `adoptLateImport_*` de `MigrationWorkExecutorTests` (con control sin la lista) y
  `start_afterAnAdopt_restoresTheRekeyedIdentityBeforeTheFirstDrain`, que sigue cazando el orden: restaurada después del
  drain, la edición saldría con la identidad del líder.

- **Y lo que el espejo trae tras el chequeo y el backend NO conoce, se cuenta antes de decidir (2026-10-05).** Ticket
  `adopt-window-uploads-what-reaches-the-mirror-after-the-icloud-check`. Decisión de Jürgen (2026-10-04): canario primero,
  la política después. Lo que el espejo baja en la ventana del adopt (del paso 3 al remonte) de filas que el backend no
  conoce **sigue subiendo** en el primer drain tras relanzar, sin prueba de linaje; ahora se cuenta
  (`CloudSyncEngine.countAdoptUnprovenInsert`). Cinco cosas que no se tocan sin reabrirlo:
  (1) **mide el drain que CIERRA la ventana**: `….backend-known` presente y legible **y** la marca de retirada que pone la
  restauración del arranque (`RelayIdentityLedger.isRetirable`). Sin esa marca no cuenta: tras el remonte el espejo está
  apagado y una lista que sobrevive a una restauración fallida contaría, drain tras drain, las altas normales del usuario.
  Si el primer drain se corta, el siguiente cuenta lo que quedó;
  (2) **solo lo posterior al ancla con que empezó la vuelta** (`drainAdoptWindowFloor` = `lastDrainedTxAt`, el paso 3 en el
  primer drain). Un re-anclaje del token —el remonte es justo el caso de token no comparable— relee 60 s anteriores, y ahí
  están las huérfanas que el adopt ya subió con prueba: sin el suelo contaban como `mirror|none` (lo cazó la review);
  (3) **cuenta lo que SUBE: la fila añadida**, no el alta traducida. El códec puede descartarla. **Medido**: tras un kill
  entre el outbox y el cursor el re-drain NO deduplica —el HLC lleva el reloj físico y sale otro— y vuelve a añadirla, así
  que esa vuelta la cuenta; la muerta no había emitido. Yo había supuesto lo contrario y lo desmintió un mutante vivo;
  (4) **dos series por autor**: `mirror` (firma `PrivateSignOutExportGateLogic.mirrorAuthorPrefix`) y `local` (cualquier
  otra). Que el espejo firme sus imports **no está medido en device**: si no firmara, lo importado caería en `local`. Y
  `local` no es solo el usuario: el arranque deriva altas antes del primer drain (los borradores de pagos programados
  vencidos, `processDueScheduledPayments`), y de un pago que bajó el espejo salen como `InboxDraft` local;
  (5) **el camino de entrada viaja con la lista** (`RelayIdentityLedger.AdoptRoute`, fichero `….adopt-route`, lo escribe
  `pinAdoptedIdentities` desde `adoptEntryRoute` del paso 0-bis): `none` · `noAccount` (la sonda dijo que no había nada que
  probar: la población del ticket) · `found` · `lineageRows` · `noMirror`; sin fichero, `unknown`. Mismo ciclo de vida que
  la lista: lo quitan la siembra, la vuelta atrás, `clearAdoptBackendKnown` y la retirada.
  Canario `cloudAdoptLateImportUnproven`, `detail = <autor>|<camino>|<clase>` (clase `TransactionItem` u `other`), `value`
  = cuántas (el wire omite `x` cuando vale 1; en Analytics Engine es `double1`). **Agrupa a propósito**
  (`adoptUnprovenCanaryDetails`): la vuelta que lo emite es la que puede traer un corpus entero, y por tipo serían hasta 30
  eventos de golpe en un spool de 50 que tira el más viejo. El tipo exacto queda en el rastro
  (`CloudSyncMigration adoptLateImportUnproven`). No cuenta las tablas exentas (`adoptLineageExemptTables`), ni cambios ni
  borrados. Lo fijan los `adoptLateImportUnproven_*` de `MigrationWorkExecutorTests`.
  **Lo que no ve, con ticket**: la salida por backend vacío arma la nube sin ventana
  (`adopt-empty-backend-exit-leaves-the-window-unmeasured`), y lo que el espejo importe entre el último inventario del
  reconcile y el paso 3 ni lo juzga la guarda ni lo traduce el drain
  (`adopt-imports-between-the-reconcile-and-the-baseline-are-never-drained`). Y si la retirada no puede borrar el registro,
  la ventana no se cierra y cada drain sigue contando altas `local` (rastro `relayIdentityLedgerUnavailable(step: "retire")`).

- **Y la espera del seguidor también: techo, aviso y «Cancelar» (2026-09-23).** Ticket
  `adopt-follower-waits-for-the-leader-with-no-ceiling`, decisiones de Jürgen: el techo del 22 % y la salida del adopt.
  `waitingForLeader` —el adopt cuyo claim contestó `claiming_in_progress`— solo apuntaba `lastClaimBlocker` con la
  sesión borrada o un 403 y devolvía sin evento: «esperando a otro dispositivo» para siempre. Cuatro cosas que no se tocan
  sin romperlo:
  (1) **es el cuarto `ForwardStepPhase`** (raw `waitingForLeader`, valor nuevo de `cloudForwardStepWaiting` y
  `cloudForwardStepAborted`) y usa los mismos campos `forwardStepStall*`, sin schema nuevo. `pollLeaderInternal` clasifica
  como `driveClaim` (sesión borrada por el SDK y 403 al corto; red y 401 con la sesión guardada al largo);
  (2) **aquí el avance es que el servidor vuelva a contestar `claiming_in_progress`**: prueba que el líder latió en la
  última hora (la rama no refresca el lease; desde `displaced-migration-leader-keeps-uploading-after-a-takeover` el latido
  sale con la puerta de la subida y de la verificación del líder, avance o no: ver la regla del líder desplazado). `noteLeaderAlive`
  BORRA los dos relojes en su propio save, porque la fase no cambia, y **no los re-sella**: los sella la primera
  observación que no avanza, como en los otros tres. La primera versión sellaba al entrar y en cada respuesta, y la review
  lo tumbó: el seguidor es justo quien cierra Yala mientras espera, y al volver días después sin red el primer poll lo
  sacaba con «lleva días sin avanzar» aunque su líder hubiera terminado. Al seguidor no lo acotan los techos del líder
  sino el lease: a los 60 min sin latido el claim contesta `created` y el seguidor pasa a liderar. Residual: una fila con
  `migration_in_progress` y el latido `NULL` no caduca nunca (lo avisa el SQL de `claim_account`); ahí la salida es
  «Dejar de esperar»;
  (3) **`AdoptClaimScope.isAdoptClaim` y `ForwardCancelScope` lo incluyen**: misma marca `adoptClaimExitRaw`, mismo aviso
  (`adoptClaimNotice`) y mismos textos de la tarjeta de fallo. **El botón y su diálogo son propios** («Dejar de esperar»,
  `canStopWaitingForLeader`; texto de Jürgen del 2026-09-23): «Cancelar la activación» bajo «otro de tus dispositivos está
  activando la nube» se leía como parar el otro teléfono, que no se entera. Con eso deja de perderse el «sí» dado con el
  claim del adopt en vuelo cuando contesta `claiming_in_progress`: la pasada lo honra en la espera en vez de retirarlo;
  (4) **el «sí» se mira ANTES de volver a reclamar, tras un `claiming_in_progress` y antes de traducir un `created`**: el
  poll no pasa por `drive()` en los dos primeros, y en el tercero el relevo escribía el faro y cancelaba ya en la
  identidad, sin marca. Si el líder terminó, lo para además la comprobación previa al efecto del adopt.

- **Y la sesión que abrió el adopt se cierra cuando el adopt sale (2026-09-23).** Ticket
  `adopt-exit-keeps-the-session-it-opened`, decisión A de Jürgen: techo, «Cancelar» y «Dejar de esperar» cierran la sesión que
  firmó el propio intento, como hace «Migrar» (`closeSessionIfOpened`, que sigue siendo el único `signOut` del controller).
  Sin eso `GroupsAssociationRegistrar` la registraba como cuenta de grupos en el arranque siguiente. Seis cosas que no se
  tocan sin romperlo:
  (1) **el testigo es DURABLE** (`AdoptSessionOwnership`, key `cloudSync.adoptSessionAccountHash`, sin schema): el techo del
  efecto son 72 h y casi siempre vence en el `resume` de un arranque posterior, así que el molde en memoria de
  `migrationAttempt` solo cubría el caso raro. Guarda el hash del faro de la cuenta, y solo cierra si la sesión viva es ESA;
  **y describe una SESIÓN**: `CloudAuthService` la borra en cada sign-in y sign-out (una sesión de Grupos firmada después
  con la misma cuenta la heredaba);
  (2) **se apunta ANTES de conducir y se retira si la llamada no llegó al claim** (`stoppedBeforeTheClaim`). Después, un
  kill en la primera pasada —que dentro de un solo `submit` hace el claim y hasta el efecto— dejaba el adopt sin marca;
  sin retirarla, un `authenticating` normalizado se leía como salida y la bienvenida perdía la sesión de su «Retomar». Con
  la marca puesta, «salió» es `failedRollback` o `notStarted` sin el efecto, y eso cubre también las salidas del líder de
  un adopt que contestó `created`, que no dejan `adoptClaimExitRaw`;
  (3) **«la abrió el intento» es literal**: en Ajustes, el camino que firma; en la bienvenida, la pantalla que firmó
  (`sessionOpenedHere`). La sesión de Grupos (`.useLiveSession`) y la que trae la puerta de Grupos al cover
  (`adoptCompleteAccountFromGroups`) no se cierran nunca. Un intento que no abrió la suya conserva la marca solo si ya
  describe la sesión viva (`markToRecord`: un «Retomar» tras relanzar), y «Migrar» la borra;
  **la cancelación de la bienvenida desde la vitrina no depende de la marca** (2026-11-16, card xhbn): medido en el iPhone
  14, la marca quedaba en `nil` también con la sesión abierta por la pantalla, la sesión sobrevivía, al cerrarse la
  pantalla se soltaba `AccountEntryGroupsHold` y el canal bajaba los grupos de la cuenta cancelada (el puente dejaba
  «Grupos PEN» en el teléfono). Ahora suelta la sesión viva ANTES de `onBack()` (`WelcomeAdoptCancel.releasesSessionAfterCancel`,
  solo en el acceso único: la de la puerta de Grupos sigue sin cerrarse). Por qué la marca queda en `nil` ahí no está aislado;
  (4) **se mira por NIVEL** (`closeSessionOfExitedAdopt`) tras `resume`, `pollLeader` y `cancelMigration` y al empezar
  `resumeIfNeeded`, que es el arranque y el re-kick. El adopt que llega a la nube la olvida sin cerrar, y sin sesión
  legible no se decide (un llavero aún protegido no es «otra sesión»);
  (5) **el registrador de Grupos no asocia la sesión de un adopt** (`ownsLiveSession`, dentro de
  `syncFromLiveSessionIfNeeded`): `signOut` espera antes de borrar la sesión y en el arranque el registrador podía llegar
  antes, y un arranque a MITAD del adopt la asociaba. La bienvenida sin sesión vuelve a firmar en su «Retomar».
  (6) **la parada ANTES del claim cierra la sesión solo en Ajustes** (2026-09-24, ticket
  `settings-adopt-stalled-before-the-claim-keeps-the-session`): si `submit(.signInSucceeded)` vence la quiescencia, la rama
  adopt de `continueToClaim` cierra la que abrió el intento y avisa, como «Migrar». El predicado es el MISMO que retira la
  marca (`withdrawAdoptSessionOwnershipIfNotStarted` devuelve si paró): dos definiciones de «no llegó al claim» divergirían.
  La bienvenida no pasa por `continueToClaim` y conserva la sesión para su «Retomar»; no le añadas el cierre. El aviso nombra
  iCloud solo con el import aún sin asentar (`settingsAdoptStoppedBeforeTheClaim`) y no habla de la sesión, porque sale
  también cuando el intento reusó la de Grupos y no cerró nada. Lo fijan `AdoptSessionOwnershipTests` (tabla, tienda y cableado con los
  cuerpos enteros) y `GroupsAssociationRegistrarTests.noRegistraLaSesionDeUnAdopt`.

- **Una entrada a una cuenta desde la bienvenida que se cierra a medias sigue NEUTRA y vuelve a «Conectando» (2026-11-13,
  cards gd78/285z/jxbp, medido en el iPhone 14).** `onAdoptStarted` marca el onboarding y retira el neutro ANTES de
  conducir; con el par aún sin escribir, el arranque siguiente montaba el espejo de iCloud, importaba el iCloud privado,
  exportaba lo bajado y retomaba el traspaso encima de la mezcla. Lo sostiene `WelcomeAdoptInFlight`: marca durable con la
  foto de `onAdoptStarted`, término del adaptador `shouldMountNeutralDurable`, asentada por `settle` cuando el par existe,
  y ruta del arranque (`ContentView.resumeWelcomeAdoptAfterRelaunch`: retomar en la pantalla de conexión, o deshacer si
  salió sin rastro). Tres cosas que no se tocan sin reabrirlo: (1) **con la marca puesta el arranque no siembra nada
  sincronizable** aunque el onboarding conste hecho — los 7 avisos de `seedDefaultNotifications` paraban el traspaso
  retomado por linaje («sin marcador ni filas suyas»); un sembrado nuevo del arranque mira `holdsNeutralMount()`; (2)
  **la marca se retira cuando el traspaso aterriza o se deshace** (par escrito, `onFinishedToApp`, salida sin rastro, salir
  a Grupos o al alta, la cancelación de la puerta) y en el borrado; un «Volver» con algo aún en el journal la conserva a
  propósito, para que el arranque siguiente lo retome sin espejo. Una marca superviviente sin traspaso decidiría el
  montaje tras «Volver a iCloud»; (3) **«Cancelar la activación» se
  toca con el efecto del adopt en vuelo** (`MigrationImportWaitLogic.cancelEnabled(adoptEffectPending:)`): cada reintento
  relee la cuenta entera y apagado no había salida. La barra del efecto avanza por pasos reales (`AdoptEffectProgress`,
  leída del Merkle y de las páginas) y la pantalla conduce y refresca a la vez (`driveWhilePolling`). La puerta de la
  bienvenida ofrece cancelar un paso a medias de otro intento (`WelcomeStaleMigrationCancel`, opción A de Jürgen). Lo fijan
  `AdoptHalfwayExitTests` y su suite de cableado.
