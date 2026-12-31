---
description: Reglas inviolables de SwiftData, CloudKit y el sync de Grupos. Se cargan al trabajar con modelos, servicios o el canal de sincronización.
paths:
  - "Yala/Models/**"
  - "Yala/Services/**"
  - "Yala/Utils/SwiftDataConfiguration.swift"
  - "Cloudkit Schemas/**"
  - "YalaTests/CloudSync/**"
---
# SwiftData · CloudKit · Sync de Grupos

> ## ⚠️ Cómo leer este documento desde el 2026-08-06: el TRANSPORTE CloudKit de Grupos ya no existe
>
> **La Fase 3 del Modo Nube (commits 1 y 2) borró el transporte CloudKit de Grupos entero.** Este documento
> lo menciona mucho —`SplitSyncManager` sale **4 veces**, y era 18 antes de las podas— y **no se ha reescrito a propósito**: sus
> lecciones siguen valiendo aunque su código muriera, y varias se pagaron con incidentes de producción que
> nadie quiere volver a pagar. Lo que cambia es cómo se lee, y va aquí en vez de en 18 sitios porque el
> reparto exacto es por PÁRRAFO, no por bullet.
>
> **Símbolos que ya NO EXISTEN en `Yala/` — verificado con `grep` en este árbol:** `SplitSyncManager` ·
> `SplitZoneManager` · `CKRecordTranslator` · `CloudKitConstants` (`CKConstants`) · `CKShareEntryHandler` ·
> `PendingInviteStore` · `PendingLeaveShareTracker` · `SplitSyncStartGate` · `GroupsIdentityPurgeGate` ·
> `GroupsIdentityBootGuardLogic` · `GroupsICloudAvailabilityGateLogic` · `GroupsICloudUnavailableView` ·
> `SoftDeleteObserverLogic` · `CloudKitGroupMetaApplyLogic` · `GroupsIdentityPurgeIntent`. Todo párrafo que
> describa **su comportamiento** es **HISTÓRICO**: explica por qué las cosas son como son y qué se aprendió,
> no lo que hace el código de hoy. ⇒ **no lo uses como mapa, y no vayas a «verificar» nada en ellos.**
>
> **Lo que sigue VIVO y se lee tal cual:** el canal backend (`GroupsSyncClient`, `GroupsMembershipClient`,
> `GroupBackendMembershipService`, el drain y su ancla por-store del History) · el gate de frescura
> (`GroupChannelFreshnessGate` + `GroupChannelFreshness`) · el barredor `OrphanedBridgedTxSweeper` · los
> intents durables que quedan (`GroupsPendingBridgeIntent` / `GroupsPendingBridgeResume`) ·
> `GroupZoneCacheGate` · `GroupFreezeLogic` · `BootSaveGateLogic` · todo lo de SwiftData, `#Predicate`,
> el mirror CSV y el par `.cloud` + `mirrorOffArmed`, que nunca dependió del transporte.
>
> **Y la lección de método que el borrado deja, porque es la que se repite:** una regla que cita un símbolo
> es una afirmación verificable. Antes de obedecer un párrafo de aquí, comprueba que su código existe — un
> `grep` cuesta menos que el trabajo que te ahorra. El molde de marcado, cuando haya que marcar un párrafo
> suelto, es el bloque `[STALE, medido 2026-08-03 …]` que ya está más abajo: conserva el porqué y avisa de
> que el código se fue.

<!-- PARTES:inicio — generado por scripts/reglas_partidas.py, no editar a mano -->

## Las partes (137 reglas en 7 archivos)

> Cada parte se carga sola al tocar un archivo de sus rutas. **Si tu tarea es de un tema cuya parte no
> se ha cargado, ábrela entera con `Read`**: caben sin cortarse. Una cita del tipo «regla «X» de este
> archivo» se busca aquí por su título, y la parte está encima.

### [`datos-y-nube/fronteras-de-cuenta.md`](datos-y-nube/fronteras-de-cuenta.md)

Preferencias, consents, cierre de sesión, cambio de persona, identidad en Grupos y borrados del corpus de iCloud.

- Al ELIMINAR una función, lista lo que hacía ADEMÁS de lo que la sustituye — un guard no viaja solo con el camino que protegía…
- Un dominio de preferencias por SESIÓN es la parte fácil; el INVENTARIO es la difícil (`2a773ed3` → `d04fe0b6`, retirado el…
- Antes de sincronizar una preferencia, pregunta DE QUIÉN es el hecho (2026-09-13).
- Lo que una sesión solo-grupos guarda con la puerta del iCloud-KV cerrada se DEBE al KV cuando nace la sesión privada nueva, y lo…
- Varias preferencias que pasan a viajar juntas llevan la marca de «ya subió» POR CLAVE (2026-12-30, YAL-875).
- Las altas solo-grupos retiran en LOCAL las preferencias que dejó el arranque neutro, y las copias en memoria con ellas…
- Una caché compartida se protege con un SELLO, no con una purga — y al retirar el sello, dilo donde estaba (widget, 2026-08-14 ·…
- El dominio Grupos pertenece al Apple ID, no al humano: toda frontera de «otro usuario en este device» tiene que SELLARLO, y…
- EXCEPCIÓN al punto anterior, y las tres trampas que trae (C-3, 2026-07-27, `612b21ee`):
- `isCurrentUser` es un flag del canal CloudKit y en el BACKEND nace APAGADO para casi todo el mundo — toda resolución de identidad…
- Duplicar un canal duplica sus ESCRITURAS; sus OBSERVACIONES se quedan atrás, y eso no lo caza ningún test de un canal solo…
- Una señal puede viajar en NEGATIVO — y entonces el `return` que no deja rastro es un bug de LECTURA, no de escritura (S4,…
- Un gate de feature NO puede decidir SI se PARSEA la entrada: solo QUÉ hacer con ella. Y «byte-idéntico al camino viejo» es una…
- En una frontera de USUARIO el outbox de Grupos y su cursor tienen signos OPUESTOS: uno hay que matarlo y el otro hay que…
- El cursor del pull de Grupos (`GroupSyncCursor.groupCursorsJSON`) NO se resetea para «forzar una re-entrega» — es dañino por tres…
- Un CONSENT no es una preferencia, y por eso el de Grupos SALIÓ del canal de prefs (C1, 2026-08-11).
- Los permisos de Yala IA viajan con la CUENTA por su propio carril, `AIConsentAccountSync` (YAL-861, 2026-12-30).
- `PreferenceSyncService.remove/set` propaga a la CUENTA, no al device — NUNCA limpiar un consent desde un camino con `.cloud` VIVO…
- CARGAR una preferencia no puede ESCRIBIRLA — y el eco de eso convertía al receptor en autor LWW de algo que no escribió…
- El resolvedor canónico de identidad NO es un reemplazo mecánico del flag: contesta otra pregunta en DOS ejes (2026-09-05, PR #64).
- Un borrado del corpus de iCloud que FALLA no es uno: antes de la zona no tocó nada; después, iCloud ya no está y el teléfono sí…
- La marca «a medias» ya no es solo del aviso tardío: la escribe también la puerta privada, y quién la TERMINA depende del alcance…
- El arm del borrado del corpus de iCloud se retira al SALIR de la puerta desde cualquier fase, y en la nube no se reanuda nunca;…
- En la puerta privada del Welcome, un teléfono que no se deja leer NO tiene datos: tiene su propia pantalla (2026-10-12).
- El alcance del borrado del aviso del espejo tardío lo decide QUÉ borrado es: empezar uno se queda en lo personal, terminar uno…
- Los grupos que el aviso tardío conserva son de la persona que vuelve al onboarding, también si vuelve al Welcome (2026-10-06).
- `ubiquityIdentityToken` mide iCloud DRIVE, no CloudKit — y `.localNoMirror` adjunta el espejo igual, así que usarlo como gate de…
- Un mount del store personal NOMBRA su contenedor: `.automatic` toma el PRIMERO de los entitlements, y en `Yala Dev` ese es el de…
- El testigo del mount MIENTE en los hosts de test, y por eso `attachesCloudKitMirror` necesita un seam en cualquier gate que lo…
- Una salida que borra lo local con el espejo montado borra ARCHIVOS antes del mount, nunca FILAS, y solo después de confirmar el…
- Lo que espera en el App Group no está en el historial: el cierre privado lo materializa ANTES de contar, y con el borrado armado…
- Lo que la app escribe sola no es un cambio de la persona para el cierre privado (2026-11-19).
- `CKDatabase.modifyRecordZones` solo LANZA por un fallo de la operación entera: los fallos por ZONA llegan dentro del tuple, en…
- «ARCHIVOS, nunca FILAS» es una regla sobre el ESPEJO, y el store de Grupos tiene otro camino de salida: su DRAIN. Ahí lo que…
- Un token que no llega NO es una sesión caducada: pregúntale al SDK si la conserva (2026-09-15).
- El canal personal separa lo mismo desde el 2026-09-16, y cada sitio decide por su cuenta
- La puerta para volver a entrar en la nube es UNA, y el aviso del cierre la nombra (2026-09-25).
- Que `signOut()` volviera no dice que la sesión se fuera: pregúntale a su valor de retorno (2026-09-26).
- El outbox de Grupos tiene DUEÑO por fila, y la subida solo manda lo de la sesión (2026-09-28).
- En la nube, los cambios PERSONALES con la sesión caducada tienen la salida del attest, y la sesión que no hay se PRUEBA…
- El sello del claim se olvida cuando el teléfono cambia de persona (2026-09-29).

### [`datos-y-nube/modelos-y-cloudkit.md`](datos-y-nube/modelos-y-cloudkit.md)

SwiftData, esquema de CloudKit, columnas de sync, `#Predicate`, espejo CSV y lecciones generales del canal de Grupos. Se carga con cualquier modelo o servicio.

- SIEMPRE `@Relationship(inverse:)` en relaciones bidireccionales.
- Verificar `deleteRule` en cada relación.
- `@MainActor` en servicios que manipulan `ModelContext`.
- CloudKit compat:
- Schema del container PERSONAL — una propiedad nueva en un `@Model` del store personal es un campo nuevo de CloudKit, y Production…
- Una columna nueva del canal personal del Modo Nube lleva `since` en el manifest, y sube `manifest_version` (2026-10-18).
- Y una columna nueva del canal de GRUPOS lleva su `since` en `GroupsSyncCapability.columnSince`, NO en su emisor (2026-10-24).
- El enlace de una tarjeta con varias divisas es el `shortcutID` CRUDO de la principal (`Account.parentAccountID`), no una…
- Fundir duplicados que llegan de dos dispositivos: los dos eligen el MISMO superviviente, o entre los dos no queda ninguno…
- La categoría de tu registro de un gasto de grupo la decide `GroupBridgeChosenCategoryLogic`, y el apunte es lo que dice «no la…
- Editar un gasto de grupo conserva la fila del reparto de cada persona, y el reparto sube entero (YAL-740, 23-dic-2026).
- `#Predicate` GENÉRICO-PROTOCOLO crashea (`DataUtilities.swift:85`) — usa concreto por tipo:
- Un `PersistentIdentifier` guardado en disco no vuelve a encontrar el objeto (medido el 2026-11-22).
- `InboxDraft.evidence` de un borrador de `.bankStatement` lleva también sus cuotas (2026-12-24, YAL-742).
- Mover, borrar o insertar miles de registros va por `RelacionesEnLote` (medido el 2026-12-16, lote L30).
- Un alta suelta enlaza con `AltaDeMovimiento.insertar`, no con `tx.account = cuenta` (medido el 2026-12-25, YAL-120).
- Asignar un dueño lo marca como cambiado, y guardar reescribe su fila ENTERA (medido el 2026-12-27, YAL-785).
- Acciones post-accept de un CKShare = intent PERSISTENTE reconciliable, nunca one-shot (bug Pia 2026-07-11):
- `context.hasChanges` y lo que llega al canal de sync NO son la misma señal, y confundirlas justifica guards por razones falsas…
- Lazy M2M con CloudKit — CSV mirror:
- CSV mirror — stale ≠ nil al regenerar un UUID de identidad (commit `899c1c25`):
- Sync de Grupos (CKSyncEngine) NO debe arrancar/`save()` sobre el `mainContext` compartido antes de que el primer import personal…
- Lo que el gate de quiescencia DIFIERE solo se recupera solo si es un evento de CloudKit. Si es una INTENCIÓN, el diferido tiene…
- `DefaultHistoryToken` es POR-STORE, y un drain que ancla su high-water en el store equivocado queda ciego al suyo PARA SIEMPRE…
- Un borrado tiene DOS mitades y el camino remoto solo copió una: la fila del grupo se borra, el PUENTE personal se queda (device,…
- Un gate por ZONA calculado sobre filas VIVAS es la herramienta equivocada para un tombstone por FILA — y con un duplicado deja de…
- Un campo Codable NUEVO y no opcional en el snapshot del App Group apaga TODOS los widgets, y el DTO está DUPLICADO en dos targets…
- Un alta que INSERTA antes de que la persona guarde queda en disco con el primer guardado de otro (medido el 2026-11-10, lote 09…
- Un importe que guarda «lo que queda» pierde lo que restó el otro teléfono al sincronizar: anota al lado qué tiene ya descontado…

### [`datos-y-nube/nube-adopt-y-relevo.md`](datos-y-nube/nube-adopt-y-relevo.md)

Adoptar una cuenta que ya está en la nube y el relevo entre dispositivos: linaje, identidades, marcador, líder desplazado y seguidor.

- Y el EFECTO del adopt también: techo, texto y salida (2026-09-23).
- El adopt solo sube lo que el backend no conoce si demuestra que el corpus es de ESA cuenta (2026-09-24).
- Y lo que el puente de Grupos crearía antes del adopt no llega a crearse: el canal espera a que el adopt aterrice (2026-11-13).
- Y la IDA tampoco sube su corpus sobre el de otro dispositivo: el relevo prueba el linaje en la identidad (2026-09-24).
- Una fila que falta solo bloquea si aquí puede tener gemela (2026-09-24).
- Y el líder DESPLAZADO no sube ni una página más: la ida sube solo con el lease confirmado (2026-09-24).
- Y después del cutover el líder desplazado no sube, no sale: averigua quién cerró y se une (2026-09-24).
- Y el servidor ya no da ese relevo: después del cutover, quien llega entra en la cuenta (g16_04, 2026-09-24).
- Y lo que el líder desplazado exporta TARDE a iCloud no le cambia la identidad al relevo (2026-09-24).
- Y el borrado de una fila re-identificada sale también con la identidad que el backend conoce (2026-09-25).
- Y en el ADOPT tampoco: el marcador prueba el linaje, no las identidades (2026-09-25).
- Y el adopt que entra sin marcador deja el suyo: el relevo del marcador (2026-09-25).
- Y con el espejo adjunto, el adopt no juzga un store al que aún no ha llegado el corpus de iCloud (2026-09-25).
- Y lo que el espejo importa TARDE de filas que el backend ya conoce no sube: manda el backend (2026-09-25).
- Y lo que el espejo trae tras el chequeo y el backend NO conoce, se cuenta antes de decidir (2026-10-05).
- Y la espera del seguidor también: techo, aviso y «Cancelar» (2026-09-23).
- Y la sesión que abrió el adopt se cierra cuando el adopt sale (2026-09-23).
- Una entrada a una cuenta desde la bienvenida que se cierra a medias sigue NEUTRA y vuelve a «Conectando» (2026-11-13, cards…

### [`datos-y-nube/nube-ida.md`](datos-y-nube/nube-ida.md)

Pasar a la nube: cutover, subida del snapshot, claim, techos de espera, «Migrar» y «Activar la nube», y el faro de iCloud.

- Un terminal de fallo DENTRO del cutover tiene que devolver el modo a `.icloud` como PRIMER efecto, o es peor que el limbo que…
- `isMarkerExported()` es necesaria-no-suficiente y su espera necesita TOPE: no hay API de cuota de iCloud.
- La subida del snapshot de la IDA también tiene techo y salida, con dos relojes (2026-09-22).
- Y los otros tres pasos de la ida también: claim, identidad y `cutover(.pending)` (2026-09-22).
- «Migrar a la nube» nunca adopta, y hacen falta las dos capas que lo impiden (2026-09-16).
- «¿Nació la cuenta en la nube?» lo dice el SERVIDOR, no el dispositivo (2026-11-04).
- Volver a pasar a la nube con la cuenta que volvió a iCloud REEMPLAZA su copia congelada, y solo lo pide «Migrar» (2026-11-16).
- Grupos no elige «loop propio o piggyback» con la fase de RELLENO (2026-11-04).
- «Activar la nube» devuelve lo que tiró si sale antes del claim (2026-09-27).
- `existing_stable` ya no llega al reintento del MISMO dispositivo sobre una cuenta vacía (2026-09-24).
- El faro de iCloud-KV (`CloudBeacon`) solo se limpia con PRUEBA de que su cuenta no existe, y «el backend dice que no existe» NO…
- La pantalla de la ida y la vuelta pinta pasos con su cifra, y la cifra solo INFORMA (2026-10-23).
- La subida de la ida funde las tasas duplicadas ANTES del baseline del historial (2026-11-05, card i9wh).

### [`datos-y-nube/nube-motor.md`](datos-y-nube/nube-motor.md)

Modo Nube: el par `.cloud` + `mirrorOffArmed`, el journal, el drain, el apply, el Merkle, los outbox y el coste en el hilo principal.

- El par que apaga el mirror NO se puede hacer atómico ni invertir: se enforcea en el CONSUMIDOR (C-1, commit `246a6939`).
- Un journal que no se deja leer NO es `notStarted`, y una lectura no escribe (2026-09-22).
- Un guard que lee el controller de migración falla ABIERTO sin controller: lee también el journal (2026-09-26).
- El push-all del cierre de sesión también pasa por el candado del motor, y «pendiente» incluye el History (2026-09-25).
- Y con el motor abierto, el outbox a 0 tampoco prueba nada: se relee el History, y la purga ya no lo borra (2026-09-26).
- En el apply del pull, «no pude leer» NUNCA es «no hay nada» (2026-09-22).
- Un importe o una tasa no finitos que bajan por el pull van a CUARENTENA, no al `@Model` (2026-10-08).
- Y las refs colgadas tampoco (2026-09-23).
- Y el drain tampoco (2026-09-23).
- Y el Merkle tampoco, en ninguno de los dos canales (2026-09-22 personal · 2026-09-23 Grupos).
- Y los inventarios de la migración tampoco (2026-09-23).
- Y el outbox de preferencias tampoco: un archivo que no se deja LEER no es uno corrupto (2026-09-26).
- La purga del outbox de preferencias tras el push compara el HLC que viajó, no la key (2026-09-26).
- El drain no carga tablas ENTERAS en cada vuelta: corre en el hilo principal (2026-10-31, YALA-IOS-2).
- El apply de una página busca por LOTE, no fila a fila: corre en el hilo principal (2026-11-13, YALA-IOS-J).
- El ciclo de la nube solo avisa a la app si el pull cambió algo: el eco de lo propio no cuenta (2026-11-21, YALA-IOS-A).

### [`datos-y-nube/nube-vuelta.md`](datos-y-nube/nube-vuelta.md)

La vuelta de la nube a iCloud: historial, techos y salidas de cada fase, sesión caducada a medias y lo que se suma.

- La vuelta a iCloud necesita el historial ENTERO desde donde lo dejó el espejo: en modo nube no se purga (2026-11-17).
- La espera de `reverseUpload` también lleva techo, y mide el tiempo SIN AVANZAR, no el total (2026-09-16).
- El claim de la reversa tampoco puede quedarse sin salida: todo `.rejected` vuelve al origen (2026-09-16).
- Y una sesión que caduca ANTES de montar el espejo tampoco puede dejar la barra muda (2026-09-17).
- Y las cuatro fases previas al montaje también tienen techo y salida, con efectos CERO (2026-09-21).
- La salida de la espera de la vuelta a iCloud deja el teléfono como la copia de la nube: lo que bajó el espejo no sube…
- La vuelta a iCloud de un teléfono nacido en la nube pregunta antes qué sumaría (2026-10-15; cuenta migrada, 2026-12-16).

### [`datos-y-nube/puente-de-grupos-y-vaciar-datos.md`](datos-y-nube/puente-de-grupos-y-vaciar-datos.md)

El puente entre Grupos y lo personal, liquidaciones, desasociar y los borrados que conservan los grupos («Vaciar datos»).

- Tras un borrado de filas que conserva los grupos (`.importedRows`), las patas de las liquidaciones vuelven por la CONVERGENCIA,…
- «Vaciar datos» de Ajustes es el TERCER borrado que conserva los grupos, y pide lo mismo (2026-09-27).
- El dispositivo que RECIBE la señal de «Vaciar datos» pide la convergencia SOLO si su borrado se lleva lo que el origen ya repuso…
- El eje de la señal de «Vaciar datos» lee el modo O el espejo montado, y el espejo por su seam (2026-12-14, card YAL-2).
- Aprobar el borrador de una liquidación deja una MARCA: un borrador aprobado NUEVO, enlazado a la transacción real (2026-09-27).
- Si cambia el importe de una liquidación ya aprobada, el Inbox AVISA, y el aviso no se enlaza a la transacción (2026-10-05).
- El receptor tardío de «Vaciar datos» se lleva solo lo que existía al vaciar: corta por la hora de la señal (2026-09-28).
- El libro de conservados al desasociar frena el puente solo mientras el movimiento conservado SIGUE en el Panel (2026-10-01).
- Una fila de grupo SIN cuenta se clasifica con UNA regla, y «no se sabe» no se toca (2026-10-16).
- «Vaciar datos» dice QUÉ repone, y el receptor del orden normal repone el resto (2026-09-28).
- Y lo que el origen promete y no repone, lo repone el receptor pasadas 72 horas (2026-09-28).
- «Vaciar datos» ya no repite la bienvenida, y el receptor tiene que conservar lo mismo que el origen (2026-10-29).
- Lo que el puente de Grupos deja de más tras una pasada que no vio tus registros se limpia tras CADA sincronización, de la nube y…

<!-- PARTES:fin -->
