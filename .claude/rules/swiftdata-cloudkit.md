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

<!-- INDICE:inicio — generado por scripts/indexar_doc.py, no editar a mano -->

## Índice de reglas (123)

> Este fichero son **343 KB en 123 reglas largas**. No lo leas entero: localiza la regla
> aquí y lee **solo su tramo** con `sed -n '<linea>,<linea+N>p'`.
> Los números de línea se desplazan al editar — regenera con
> `python3 scripts/indexar_doc.py <fichero> --apply`.

| Línea | Regla | Peso |
|---|---|---|
| `L182` | CloudKit compat | 119 B |
| `L184` | Schema del container PERSONAL — una propiedad nueva en un `@Model` del store personal es un campo nuevo de CloudKit, y P | 1.4 KB |
| `L186` | Una columna nueva del canal personal del Modo Nube lleva `since` en el manifest, y sube `manifest_version` (2026-10-18). | 3.9 KB |
| `L201` | Y una columna nueva del canal de GRUPOS lleva su `since` en `GroupsSyncCapability.columnSince`, NO en su emisor (2026-10 | 2.7 KB |
| `L203` | El enlace de una tarjeta con varias divisas es el `shortcutID` CRUDO de la principal (`Account.parentAccountID`), no una | 1.3 KB |
| `L205` | Fundir duplicados que llegan de dos dispositivos: los dos eligen el MISMO superviviente, o entre los dos no queda ningun | 835 B |
| `L207` | La categoría de tu registro de un gasto de grupo la decide `GroupBridgeChosenCategoryLogic`, y el apunte es lo que dice  | 1.0 KB |
| `L209` | `#Predicate` GENÉRICO-PROTOCOLO crashea (`DataUtilities.swift:85`) — usa concreto por tipo | 1.8 KB |
| `L211` | Un `PersistentIdentifier` guardado en disco no vuelve a encontrar el objeto (medido el 2026-11-22). | 689 B |
| `L218` | Mover, borrar o insertar miles de registros va por `RelacionesEnLote` (medido el 2026-12-16, lote L30). | 1.2 KB |
| `L230` | Acciones post-accept de un CKShare = intent PERSISTENTE reconciliable, nunca one-shot (bug Pia 2026-07-11) | 1.3 KB |
| `L232` | `context.hasChanges` y lo que llega al canal de sync NO son la misma señal, y confundirlas justifica guards por razones  | 2.1 KB |
| `L238` | Lazy M2M con CloudKit — CSV mirror | 1020 B |
| `L240` | CSV mirror — stale ≠ nil al regenerar un UUID de identidad (commit `899c1c25`) | 1.4 KB |
| `L242` | Sync de Grupos (CKSyncEngine) NO debe arrancar/`save()` sobre el `mainContext` compartido antes de que el primer import  | 403 B |
| `L244` | Lo que el gate de quiescencia DIFIERE solo se recupera solo si es un evento de CloudKit. Si es una INTENCIÓN, el diferid | 425 B |
| `L246` | `DefaultHistoryToken` es POR-STORE, y un drain que ancla su high-water en el store equivocado queda ciego al suyo PARA S | 444 B |
| `L248` | Un borrado tiene DOS mitades y el camino remoto solo copió una: la fila del grupo se borra, el PUENTE personal se queda  | 398 B |
| `L250` | Un gate por ZONA calculado sobre filas VIVAS es la herramienta equivocada para un tombstone por FILA — y con un duplicad | 510 B |
| `L254` | El par que apaga el mirror NO se puede hacer atómico ni invertir: se enforcea en el CONSUMIDOR (C-1, commit `246a6939`). | 2.0 KB |
| `L256` | Un journal que no se deja leer NO es `notStarted`, y una lectura no escribe (2026-09-22). | 6.6 KB |
| `L318` | Un guard que lee el controller de migración falla ABIERTO sin controller: lee también el journal (2026-09-26). | 4.7 KB |
| `L360` | El push-all del cierre de sesión también pasa por el candado del motor, y «pendiente» incluye el History (2026-09-25). | 1.9 KB |
| `L377` | Y con el motor abierto, el outbox a 0 tampoco prueba nada: se relee el History, y la purga ya no lo borra (2026-09-26). | 4.4 KB |
| `L420` | En el apply del pull, «no pude leer» NUNCA es «no hay nada» (2026-09-22). | 1.9 KB |
| `L438` | Un importe o una tasa no finitos que bajan por el pull van a CUARENTENA, no al `@Model` (2026-10-08). | 1.9 KB |
| `L457` | Y las refs colgadas tampoco (2026-09-23). | 2.3 KB |
| `L480` | Y el drain tampoco (2026-09-23). | 17.6 KB |
| `L640` | Y el Merkle tampoco, en ninguno de los dos canales (2026-09-22 personal · 2026-09-23 Grupos). | 1.8 KB |
| `L657` | Y los inventarios de la migración tampoco (2026-09-23). | 4.1 KB |
| `L697` | Y el outbox de preferencias tampoco: un archivo que no se deja LEER no es uno corrupto (2026-09-26). | 2.0 KB |
| `L715` | La purga del outbox de preferencias tras el push compara el HLC que viajó, no la key (2026-09-26). | 1.1 KB |
| `L726` | Un terminal de fallo DENTRO del cutover tiene que devolver el modo a `.icloud` como PRIMER efecto, o es peor que el limb | 1.3 KB |
| `L728` | `isMarkerExported()` es necesaria-no-suficiente y su espera necesita TOPE: no hay API de cuota de iCloud. | 1.9 KB |
| `L730` | La subida del snapshot de la IDA también tiene techo y salida, con dos relojes (2026-09-22). | 5.3 KB |
| `L781` | Y los otros tres pasos de la ida también: claim, identidad y `cutover(.pending)` (2026-09-22). | 7.0 KB |
| `L846` | Y el EFECTO del adopt también: techo, texto y salida (2026-09-23). | 5.5 KB |
| `L894` | El adopt solo sube lo que el backend no conoce si demuestra que el corpus es de ESA cuenta (2026-09-24). | 4.9 KB |
| `L940` | Y lo que el puente de Grupos crearía antes del adopt no llega a crearse: el canal espera a que el adopt aterrice (2026-1 | 2.1 KB |
| `L959` | Y la IDA tampoco sube su corpus sobre el de otro dispositivo: el relevo prueba el linaje en la identidad (2026-09-24). | 4.7 KB |
| `L1003` | Una fila que falta solo bloquea si aquí puede tener gemela (2026-09-24). | 5.8 KB |
| `L1055` | Y el líder DESPLAZADO no sube ni una página más: la ida sube solo con el lease confirmado (2026-09-24). | 3.3 KB |
| `L1086` | Y después del cutover el líder desplazado no sube, no sale: averigua quién cerró y se une (2026-09-24). | 3.5 KB |
| `L1119` | Y el servidor ya no da ese relevo: después del cutover, quien llega entra en la cuenta (g16_04, 2026-09-24). | 2.1 KB |
| `L1139` | Y lo que el líder desplazado exporta TARDE a iCloud no le cambia la identidad al relevo (2026-09-24). | 257 B |
| `L1141` | Y el borrado de una fila re-identificada sale también con la identidad que el backend conoce (2026-09-25). | 4.0 KB |
| `L1179` | Y en el ADOPT tampoco: el marcador prueba el linaje, no las identidades (2026-09-25). | 4.4 KB |
| `L1220` | Y el adopt que entra sin marcador deja el suyo: el relevo del marcador (2026-09-25). | 4.0 KB |
| `L1257` | Y con el espejo adjunto, el adopt no juzga un store al que aún no ha llegado el corpus de iCloud (2026-09-25). | 4.0 KB |
| `L1293` | Y lo que el espejo importa TARDE de filas que el backend ya conoce no sube: manda el backend (2026-09-25). | 4.9 KB |
| `L1338` | Y lo que el espejo trae tras el chequeo y el backend NO conoce, se cuenta antes de decidir (2026-10-05). | 3.8 KB |
| `L1373` | Y la espera del seguidor también: techo, aviso y «Cancelar» (2026-09-23). | 2.8 KB |
| `L1400` | Y la sesión que abrió el adopt se cierra cuando el adopt sale (2026-09-23). | 4.2 KB |
| `L1439` | La vuelta a iCloud necesita el historial ENTERO desde donde lo dejó el espejo: en modo nube no se purga (2026-11-17). | 1.8 KB |
| `L1441` | La espera de `reverseUpload` también lleva techo, y mide el tiempo SIN AVANZAR, no el total (2026-09-16). | 6.2 KB |
| `L1443` | El claim de la reversa tampoco puede quedarse sin salida: todo `.rejected` vuelve al origen (2026-09-16). | 3.4 KB |
| `L1445` | Y una sesión que caduca ANTES de montar el espejo tampoco puede dejar la barra muda (2026-09-17). | 3.2 KB |
| `L1468` | Y las cuatro fases previas al montaje también tienen techo y salida, con efectos CERO (2026-09-21). | 15.2 KB |
| `L1607` | «Migrar a la nube» nunca adopta, y hacen falta las dos capas que lo impiden (2026-09-16). | 5.5 KB |
| `L1609` | La salida de la espera de la vuelta a iCloud deja el teléfono como la copia de la nube: lo que bajó el espejo no sube (2 | 2.9 KB |
| `L1635` | La vuelta a iCloud de un teléfono nacido en la nube pregunta antes qué sumaría (2026-10-15; cuenta migrada, 2026-12-16). | 2.8 KB |
| `L1662` | «¿Nació la cuenta en la nube?» lo dice el SERVIDOR, no el dispositivo (2026-11-04). | 1.5 KB |
| `L1677` | Volver a pasar a la nube con la cuenta que volvió a iCloud REEMPLAZA su copia congelada, y solo lo pide «Migrar» (2026-1 | 1.6 KB |
| `L1691` | Grupos no elige «loop propio o piggyback» con la fase de RELLENO (2026-11-04). | 599 B |
| `L1697` | «Activar la nube» devuelve lo que tiró si sale antes del claim (2026-09-27). | 1.8 KB |
| `L1712` | `existing_stable` ya no llega al reintento del MISMO dispositivo sobre una cuenta vacía (2026-09-24). | 2.6 KB |
| `L1735` | El faro de iCloud-KV (`CloudBeacon`) solo se limpia con PRUEBA de que su cuenta no existe, y «el backend dice que no exi | 4.9 KB |
| `L1762` | Al ELIMINAR una función, lista lo que hacía ADEMÁS de lo que la sustituye — un guard no viaja solo con el camino que pro | 1.5 KB |
| `L1764` | Un dominio de preferencias por SESIÓN es la parte fácil; el INVENTARIO es la difícil (`2a773ed3` → `d04fe0b6`, retirado  | 2.7 KB |
| `L1771` | Antes de sincronizar una preferencia, pregunta DE QUIÉN es el hecho (2026-09-13). | 842 B |
| `L1773` | Lo que una sesión solo-grupos guarda con la puerta del iCloud-KV cerrada se DEBE al KV cuando nace la sesión privada nue | 2.0 KB |
| `L1775` | Las altas solo-grupos retiran en LOCAL las preferencias que dejó el arranque neutro, y las copias en memoria con ellas ( | 255 B |
| `L1777` | Una caché compartida se protege con un SELLO, no con una purga — y al retirar el sello, dilo donde estaba (widget, 2026- | 689 B |
| `L1779` | El dominio Grupos pertenece al Apple ID, no al humano: toda frontera de «otro usuario en este device» tiene que SELLARLO | 429 B |
| `L1781` | EXCEPCIÓN al punto anterior, y las tres trampas que trae (C-3, 2026-07-27, `612b21ee`) | 2.9 KB |
| `L1783` | `isCurrentUser` es un flag del canal CloudKit y en el BACKEND nace APAGADO para casi todo el mundo — toda resolución de  | 2.4 KB |
| `L1785` | Duplicar un canal duplica sus ESCRITURAS; sus OBSERVACIONES se quedan atrás, y eso no lo caza ningún test de un canal so | 2.5 KB |
| `L1787` | Una señal puede viajar en NEGATIVO — y entonces el `return` que no deja rastro es un bug de LECTURA, no de escritura (S4 | 372 B |
| `L1789` | Un gate de feature NO puede decidir SI se PARSEA la entrada: solo QUÉ hacer con ella. Y «byte-idéntico al camino viejo»  | 435 B |
| `L1791` | En una frontera de USUARIO el outbox de Grupos y su cursor tienen signos OPUESTOS: uno hay que matarlo y el otro hay que | 5.0 KB |
| `L1793` | El cursor del pull de Grupos (`GroupSyncCursor.groupCursorsJSON`) NO se resetea para «forzar una re-entrega» — es dañino | 1.5 KB |
| `L1795` | Un CONSENT no es una preferencia, y por eso el de Grupos SALIÓ del canal de prefs (C1, 2026-08-11). | 1.8 KB |
| `L1797` | `PreferenceSyncService.remove/set` propaga a la CUENTA, no al device — NUNCA limpiar un consent desde un camino con `.cl | 273 B |
| `L1799` | CARGAR una preferencia no puede ESCRIBIRLA — y el eco de eso convertía al receptor en autor LWW de algo que no escribió  | 373 B |
| `L1801` | El resolvedor canónico de identidad NO es un reemplazo mecánico del flag: contesta otra pregunta en DOS ejes (2026-09-05 | 3.7 KB |
| `L1803` | Un borrado del corpus de iCloud que FALLA no es uno: antes de la zona no tocó nada; después, iCloud ya no está y el telé | 2.2 KB |
| `L1805` | La marca «a medias» ya no es solo del aviso tardío: la escribe también la puerta privada, y quién la TERMINA depende del | 2.9 KB |
| `L1807` | El arm del borrado del corpus de iCloud se retira al SALIR de la puerta desde cualquier fase, y en la nube no se reanuda | 5.8 KB |
| `L1809` | En la puerta privada del Welcome, un teléfono que no se deja leer NO tiene datos: tiene su propia pantalla (2026-10-12). | 1.4 KB |
| `L1811` | El alcance del borrado del aviso del espejo tardío lo decide QUÉ borrado es: empezar uno se queda en lo personal, termin | 4.7 KB |
| `L1823` | Los grupos que el aviso tardío conserva son de la persona que vuelve al onboarding, también si vuelve al Welcome (2026-1 | 2.9 KB |
| `L1825` | `ubiquityIdentityToken` mide iCloud DRIVE, no CloudKit — y `.localNoMirror` adjunta el espejo igual, así que usarlo como | 2.0 KB |
| `L1827` | Un mount del store personal NOMBRA su contenedor: `.automatic` toma el PRIMERO de los entitlements, y en `Yala Dev` ese  | 1.2 KB |
| `L1829` | El testigo del mount MIENTE en los hosts de test, y por eso `attachesCloudKitMirror` necesita un seam en cualquier gate  | 2.6 KB |
| `L1831` | Una salida que borra lo local con el espejo montado borra ARCHIVOS antes del mount, nunca FILAS, y solo después de confi | 1.7 KB |
| `L1833` | Lo que espera en el App Group no está en el historial: el cierre privado lo materializa ANTES de contar, y con el borrad | 281 B |
| `L1835` | Lo que la app escribe sola no es un cambio de la persona para el cierre privado (2026-11-19). | 2.4 KB |
| `L1857` | `CKDatabase.modifyRecordZones` solo LANZA por un fallo de la operación entera: los fallos por ZONA llegan dentro del tup | 1.1 KB |
| `L1859` | Un campo Codable NUEVO y no opcional en el snapshot del App Group apaga TODOS los widgets, y el DTO está DUPLICADO en do | 2.1 KB |
| `L1861` | «ARCHIVOS, nunca FILAS» es una regla sobre el ESPEJO, y el store de Grupos tiene otro camino de salida: su DRAIN. Ahí lo | 4.6 KB |
| `L1863` | Un token que no llega NO es una sesión caducada: pregúntale al SDK si la conserva (2026-09-15). | 221 B |
| `L1865` | El canal personal separa lo mismo desde el 2026-09-16, y cada sitio decide por su cuenta | 212 B |
| `L1867` | La puerta para volver a entrar en la nube es UNA, y el aviso del cierre la nombra (2026-09-25). | 2.1 KB |
| `L1888` | Que `signOut()` volviera no dice que la sesión se fuera: pregúntale a su valor de retorno (2026-09-26). | 3.1 KB |
| `L1916` | Tras un borrado de filas que conserva los grupos (`.importedRows`), las patas de las liquidaciones vuelven por la CONVER | 3.0 KB |
| `L1918` | «Vaciar datos» de Ajustes es el TERCER borrado que conserva los grupos, y pide lo mismo (2026-09-27). | 2.2 KB |
| `L1919` | El dispositivo que RECIBE la señal de «Vaciar datos» pide la convergencia SOLO si su borrado se lleva lo que el origen y | 267 B |
| `L1920` | El eje de la señal de «Vaciar datos» lee el modo O el espejo montado, y el espejo por su seam (2026-12-14, card YAL-2). | 984 B |
| `L1921` | Aprobar el borrador de una liquidación deja una MARCA: un borrador aprobado NUEVO, enlazado a la transacción real (2026- | 5.2 KB |
| `L1922` | Si cambia el importe de una liquidación ya aprobada, el Inbox AVISA, y el aviso no se enlaza a la transacción (2026-10-0 | 1.7 KB |
| `L1923` | El receptor tardío de «Vaciar datos» se lleva solo lo que existía al vaciar: corta por la hora de la señal (2026-09-28). | 4.5 KB |
| `L1924` | El libro de conservados al desasociar frena el puente solo mientras el movimiento conservado SIGUE en el Panel (2026-10- | 3.3 KB |
| `L1925` | Una fila de grupo SIN cuenta se clasifica con UNA regla, y «no se sabe» no se toca (2026-10-16). | 2.5 KB |
| `L1926` | «Vaciar datos» dice QUÉ repone, y el receptor del orden normal repone el resto (2026-09-28). | 3.6 KB |
| `L1927` | Y lo que el origen promete y no repone, lo repone el receptor pasadas 72 horas (2026-09-28). | 2.8 KB |
| `L1928` | «Vaciar datos» ya no repite la bienvenida, y el receptor tiene que conservar lo mismo que el origen (2026-10-29). | 1.7 KB |
| `L1943` | El outbox de Grupos tiene DUEÑO por fila, y la subida solo manda lo de la sesión (2026-09-28). | 7.8 KB |
| `L2015` | El sello del claim se olvida cuando el teléfono cambia de persona (2026-09-29). | 2.4 KB |
| `L2038` | La pantalla de la ida y la vuelta pinta pasos con su cifra, y la cifra solo INFORMA (2026-10-23). | 1.8 KB |
| `L2056` | El drain no carga tablas ENTERAS en cada vuelta: corre en el hilo principal (2026-10-31, YALA-IOS-2). | 2.0 KB |
| `L2076` | La subida de la ida funde las tasas duplicadas ANTES del baseline del historial (2026-11-05, card i9wh). | 5.9 KB |
| `L2132` | El apply de una página busca por LOTE, no fila a fila: corre en el hilo principal (2026-11-13, YALA-IOS-J). | 5.5 KB |
| `L2182` | El ciclo de la nube solo avisa a la app si el pull cambió algo: el eco de lo propio no cuenta (2026-11-21, YALA-IOS-A). | 1.8 KB |

<!-- INDICE:fin -->

- SIEMPRE `@Relationship(inverse:)` en relaciones bidireccionales.
- Verificar `deleteRule` en cada relación.
- `@MainActor` en servicios que manipulan `ModelContext`.

- **CloudKit compat:** NUNCA `@Attribute(.unique)`, propiedades con default obligatorias, ni relaciones non-optional.

- **Schema del container PERSONAL — una propiedad nueva en un `@Model` del store personal es un campo nuevo de CloudKit, y Production no lo crea solo (2026-10-10).** CloudKit en Development crea un campo SOLO cuando un build guarda un valor no `nil`, y el Development de `iCloud.com.jurgenschmidt.yala` solo lo alimentan los builds Debug del scheme `Yala` (`Yala Dev` usa el contenedor `.dev`). Un opcional que nadie rellenó ahí no llega al deploy, y en Production iCloud rechaza el registro que lo trae, sin error visible. ⇒ el campo va en los cuatro `Cloudkit Schemas/yala*.ckdb` en el mismo PR —`PersonalCloudKitSchemaParityTests` lo exige, comparando contra el `NSManagedObjectModel` que genera SwiftData— y se despliega a Production ANTES de publicar el build que lo escribe (guía en `docs/cloudkit-schema-diff-2.1.md`). Una relación a-uno es un campo `STRING`; una a-muchos no es campo. Nunca se borra ni se cambia de tipo un campo de Production: un tipo equivocado se arregla con otra propiedad (`knownTypeMismatches` del test, cada entrada con ticket). **Si el encargo solo deja tocar los `.ckdb` de desarrollo** (despliega Dan, 2026-11-22), el campo entra en `pendingProductionDeploy` del mismo test con el formato exacto de su hueco; `scripts/asc-preflight.sh` para la subida a TestFlight mientras esa lista tenga algo, y un caso del test falla en cuanto el campo aparece en el snapshot de producción, para que la entrada se retire al re-exportar.

- **Una columna nueva del canal personal del Modo Nube lleva `since` en el manifest, y sube `manifest_version` (2026-10-18).** Medido ese día: todo iOS hasta 2.1 manda `X-Yala-Capability-Set: v1`, y el Worker trataba `v1` como el set COMPLETO; el Merkle serializa un NULL como `key:null`. Una columna añadida a secas deja divergente el Merkle de esa tabla en cada teléfono viejo, y un teléfono nuevo contra un Worker viejo recibe `unknown_column` con la fila ENTERA. Por eso: la columna declara `"since": <versión que la estrena>`, el Worker proyecta `vN` sin las posteriores y anuncia su `manifest_version` en `/sync/pull` y `/sync/merkle`, y el cliente declara la menor entre la suya (`SyncCapability.clientManifestVersion`) y la anunciada. Emisión (`DeltaEmitter`), hoja del Merkle (`SyncMerkle.channel1Payload`) y cabecera salen de `SyncCapability`, nunca de `emission.emitters` a secas. **Subir de versión tiene dos deudas, y la review las cazó las dos**: lo que BAJÓ en `vN-1` llegó sin la columna (también la página que anuncia la subida), y lo que este teléfono cambió en ella no subió. `applyCapabilityUpgradeIfPending`, al principio del bucle del pull, encola SOLO lo que quien filtró apuntó (`noteSuppressedAccountLink`) y luego vuelve el cursor a 0. Reemitir a ciegas «toda fila con valor» sube con HLC fresco copias viejas y pisa cambios de otros teléfonos; re-bajar sin encolar antes pisa los cambios propios. Orden de despliegue: DDL → Worker → app; el Worker antes que el DDL da 502 en el Merkle de los teléfonos nuevos, y un Worker con el manifest más viejo que el desplegado rechaza filas enteras: lo para el guard `gateway/scripts/check-manifest-not-older.mjs` del `predeploy`. Ticket `multi-currency-accounts-1-model-and-sync`; lo fijan `gateway/test/manifest.capability.test.ts` y `AccountLineSyncTests`. **Desde la v3 (2026-10-21, `cashflow_lines.amount_changes_raw`) la subida se pide al cruzar CUALQUIER versión, y el «antes» es lo que el teléfono declaró la última vez (`cloudSync.lastDeclaredLevel`), no lo que declararía el build que corre**: la versión también sube al ACTUALIZAR LA APP con el Worker ya por delante, y recalculado con el build nuevo nadie pedía la subida (lo cazó la review; `CashFlowAmountChangeSyncTests.upgradeByUpdatingTheApp_*`). Una columna nueva que solo se pueda escribir desde la build que la estrena no lo notaría; una que ya escribían builds anteriores, sí. **Desde la v5 (2026-10-27, card nmtk: `accounts.credit_card_statement_day` y `credit_card_reminder_days_before`) dos
cosas más, las dos cazadas por la review:** (1) **una columna cuyo modelo NO es opcional (`Int = 0`) emite su valor por
defecto como NULL** y su applier lee NULL como ese valor (`Apply.intNullAsZero`): la columna nace NULL en toda fila que el
servidor ya tenía, el Merkle del servidor dice `null` y el del teléfono decía `0`, así que `accounts` divergía en cada
teléfono v5. En v2-v4 todas eran opcionales y no se notaba; (2) **con dos columnas en la misma versión, el apunte es POR
COLUMNA** (`SyncCapability.suppressedCreditCardCycles`, `[UUID: Set<String>]`): reemitir las dos con HLC fresco pisaba por
LWW la que había cambiado otro teléfono ya en v5. Lo fija `CreditCardCycleSyncTests`.
  **La versión libre se mira también en los PR abiertos, no solo en la rama base (2026-12-10).** Dos PR que suben
  `manifest_version` al mismo número escriben LA MISMA línea en `capability_manifest.json` y en
  `SyncCapability.clientManifestVersion`, y Git une dos cambios idénticos sin conflicto: entran los dos y dejan dos
  migraciones bajo una sola versión del Worker. Pasó con Cuotas 2.4 (#1431) y el límite de presupuestos (#1429), los dos
  en la 15; `turno_merge.py ver` lo delató al listar el #1429 con los mismos ficheros de sync. ⇒ antes de poner el
  auto-merge, `gh pr list --base 2.4 --search capability_manifest.json` y el `manifest_version` de cada uno: si otro ya
  la toma, sube a la siguiente.

- **Y una columna nueva del canal de GRUPOS lleva su `since` en `GroupsSyncCapability.columnSince`, NO en su emisor (2026-10-24).** Desde la card k5ve Grupos declara su versión (`X-Yala-Capability-Set` en pull y Merkle, `group_capability_manifest.json` v2) y el Worker poda por versión; **la cabecera AUSENTE vale v2 fija** (todo iOS hasta 2.1 la omite y ya conoce el presupuesto), no el manifest entero. La trampa: el drain de Grupos llama a `DeltaEmitter.emit` SIN `capabilityLevel`, que por defecto es `SyncCapability.declaredLevel` — el nivel del canal PERSONAL —, así que un `since` en el emisor de Grupos dejaría de subir esa columna en todo teléfono cuyo canal personal declara 1. Lo fija `GroupsCapabilityManifestParityTests` (ningún emisor de Grupos con `since` propio, y cada columna del manifest en `supabase-groups-staging.ddl`). **Las cuatro piezas que pedía la primera columna con `since: 3` están puestas desde el 2026-10-28 (card u8cl)**: el drain emite con `GroupsSyncCapability.emission(_:upTo:)` y `capabilityLevel: GroupsSyncCapability.declaredLevel` (un `DeltaEmitter.emit` de Grupos sin ese argumento vuelve a la trampa, y `GroupsNextColumnPiecesTests` los cuenta); lo que filtra con valor se apunta y `GroupsSyncClient.applyCapabilityUpgradeIfPending`, antes del push de cada ciclo, lo re-encola y vuelve a bajar desde 0 SOLO los grupos con fila local (así no es el reset externo que prohíbe la regla del cursor: no hay página en vuelo y tras «Empezar de cero» el cursor sigue siendo barrera); el guard de despliegue mira también `group_capability_manifest.json` (`/config` publica `sync.groupsManifestVersion`); y la poda es por grupo de coherencia ENTERO, la misma para lo que viaja y lo que se hashea (`GroupsSyncCapability.keptColumns`, espejo de `droppedGroupsFor`). La columna nueva solo se declara en `columnSince` y en el manifest. **La v3 (2026-11-02, g29_01, card xi74: `split_expenses.last_edited_by_member_key` y `split_settlements.recorded_by_member_key`) dejó dos cosas que la próxima columna hereda:** (1) **una columna que dice QUIÉN hizo el cambio tiene que viajar con cada cambio, no solo cuando cambia**: colgada solo de su keypath, reescribir el mismo autor no emite (regla de `hasChanges` de abajo) y el servidor se quedaba sin él para siempre en los gastos que ya editabas antes de la v3. Va colgada de los keypaths que escribe el formulario (`GroupEntityEmissionMap.expenseAuthorColumn` en `columnKeyPaths`), y no de `is_settled`/`is_opening_balance`, que no son una edición; (2) **en el apply, con la key presente manda el servidor también con NULL**: conservar el valor local divergiría el Merkle en cada fila anterior a la columna. Sin la key (Worker o nivel que no la conocen) el local se queda. Lo fija `GroupsChangeAuthorChannelTests`.

- **El enlace de una tarjeta con varias divisas es el `shortcutID` CRUDO de la principal (`Account.parentAccountID`), no una relación, y quien cambie o funda un `shortcutID` de `Account` arrastra sus líneas (2026-10-18).** Ningún `.nullify` lo limpia y ningún CSV mirror lo cubre. Hoy lo hacen los tres sitios que tocan esa identidad: `repairCollapsedIdentityUUIDs` y el one-shot de `AppBootstrapper` (por `AccountLineService.relinkAfterIdentityRegeneration`, que solo reenlaza con UNA candidata posible) y `AccountTagMergeService.mergeDuplicateAccounts` (pasa las líneas del perdedor al ganador; `accountIdentity` incluye el enlace para no fundir una línea con una cuenta suelta). **Qué es cada cuenta lo decide SOLO `AccountLineLogic.resolve`**: un enlace roto (huérfano, principal archivada, misma divisa, segundo nivel, duplicado por divisa) se lee como cuenta suelta y visible. **Dos líneas de la misma (tarjeta, divisa) se desduplican LEYENDO, no escribiendo**: el menor `shortcutID` tiene la ranura. Desvincular la perdedora en cada teléfono se probó y la review lo tumbó: con un archivado en vuelo o un `shortcutID` reparado en un solo teléfono, cada uno desvinculaba una distinta y la tarjeta se quedaba sin ninguna. Y las líneas NUNCA usan `isSystemAccount`: el bridge de Grupos las tomaría por patas virtuales.

- **Fundir duplicados que llegan de dos dispositivos: los dos eligen el MISMO superviviente, o entre los dos no queda ninguno (2026-10-17).** Sin fecha en el modelo, la regla es el menor `id` en todos los caminos —la pasada que borra y los lectores que pintan— (`CashFlowOverrideLineMigration.survivor`). «Gana el que ya estaba» depende del orden de llegada: un teléfono conserva el que el otro borra, y los borrados viajan. Con la regla del mínimo, cada pasada borra solo lo que no es el mínimo de lo que ve, así que nunca borra el que acabará quedándose. Y un registro sin clave natural —el huérfano que una versión vieja recibió sin conocer el campo— no se funde ni se borra: borrarlo viaja a iCloud y se lleva el del otro teléfono. Ticket `cashflow-two-devices-with-the-same-month-adjustment-end-up-with-two`.

- **La categoría de tu registro de un gasto de grupo la decide `GroupBridgeChosenCategoryLogic`, y el apunte es lo que dice «no la tocaste» (2026-12-04).** Decisión A de Jürgen: el registro sigue la categoría nueva del grupo solo si la que tiene es la que el grupo le puso (`TransactionItem.subcategoryFromGroupID`, el `shortcutID`); otra cualquiera la eligió la persona y se respeta, y sin apunte (registros de antes) se conserva. Por eso ningún sitio de edición marca nada, y por eso **todo camino nuevo del puente que ponga la categoría del grupo en un registro pasa por `GroupTransactionBridge.applyGroupCategory` o apunta el campo a mano**: sin el apunte, ese registro cuenta como elegido y deja de seguir al grupo para siempre. Al revés también: un camino que NO sea el puente no escribe el campo, o una elección de la persona se leería como del grupo y la pisaría el siguiente cambio. Viaja por iCloud (`CD_subcategoryFromGroupID`) y en Modo Nube desde la v12. Lo fija `YalaTests/CompartidoCategoriaElegida/`.

- **`#Predicate` GENÉRICO-PROTOCOLO crashea (`DataUtilities.swift:85`) — usa concreto por tipo:** NUNCA un fetch genérico `func f<T: SomeProto>(…) { FetchDescriptor<T>(predicate: #Predicate { $0.id == id }) }` donde `id` es un **requisito del protocolo** — `$0.id` resuelve al keypath del **witness del protocolo**, que SwiftData NO puede casar con el keypath concreto `\ConcreteType.id` del schema → `Fatal error: Couldn't find \X.<computed …> on X` al EJECUTAR el fetch (SIGTRAP, no atrapable). Síntoma: dos keypaths distintos para `id` en el mensaje. SIEMPRE `#Predicate<ConcreteType> { $0.id == id }` **concreto por tipo** (los concretos resuelven en CUALQUIER `ModelContext`; si necesitas DRY, un genérico que solo EJECUTE un `FetchDescriptor<T>` ya construido concretamente es seguro). Costó el crash de "generar enlace / forzar sync" en Grupos (`fetchByID<T: HasUUID>`/`deleteModel` → 5 helpers concretos `splitGroup/Expense/…(byID:in:)`, protocolo `HasUUID` ELIMINADO como footgun; commit `c74349fc`). El `ModelContext(container)` dedicado NO era la causa (los `#Predicate` concretos del mismo archivo nunca crashearon ahí). **Variante 2 (device, 2026-07-09, spike S6): `localizedStandardContains` sobre una propiedad OPCIONAL coalescada (`(x.note ?? "").localizedStandardContains(y)`) genera `TERNARY(...) CONTAINS[cdl]` que el SQL de SwiftData NO implementa → `NSInvalidArgumentException` en SQL generation, excepción ObjC que el `do/catch` de Swift NO atrapa (crash).** Compila limpio; solo revienta al EJECUTAR contra el store. Patrón seguro probado en device: igualdad exacta (`$0.note == x`, disjunción de variantes conocidas si hace falta). Si necesitas substring de verdad sobre opcional, testéalo en device ANTES de confiar en él (commit `4a270b4a`).

- **Un `PersistentIdentifier` guardado en disco no vuelve a encontrar el objeto (medido el 2026-11-22).**
  En el lote 1 de Importar registros, «Deshacer importación» apuntaba los identificadores de lo creado en un JSON y, al deshacer, no
  encontraba nada: tampoco el saldo inicial, que ya estaba guardado antes del import. No se aisló si por el identificador
  temporal o por la vuelta por JSON. ⇒ **lo que tenga que sobrevivir a la sesión se identifica por un campo del modelo**
  (`shortcutID`, `Tag.id`, y para un movimiento su `createdAt` exacto con fecha e importe; molde
  `ImportUndoRecord`), y nunca se resuelve con `model(for:)`, que fabrica el objeto aunque no exista.

- **Mover, borrar o insertar miles de registros va por `RelacionesEnLote` (medido el 2026-12-16, lote L30).**
  SwiftData mantiene la lista inversa (`Account/Category/Subcategory/Tag.transactions`) sacando
  cada registro de la de su dueño uno a uno, y crece con el cuadrado: con 10.000 registros, `tx.subcategory = otra` en
  bucle tardaba 58 s, guardar un borrado 72 s (el `.nullify` hace lo mismo dentro del `save()`), insertar con dueño 24 s y
  añadir una etiqueta con `setTags(from:)` 53 s (la lista `Tag.transactions`, a-muchos por los dos lados).
  Reasignar la lista del dueño de una vez cuesta 0,08 s, y el guardado de después ~1 s. ⇒ quien cambie de dueño o
  inserte muchos usa `RelacionesEnLote.reasignar` (las etiquetas, `ponerEtiquetas`, que escribe también el espejo
  `tagIDs`), y quien borre muchos llama antes a `soltarAntesDeBorrar`
  (`TransactionService.swift`). Las tandas con una vuelta del hilo principal (`ImportUndoService.undoInBatches`) siguen
  para que la pantalla responda, pero no eran el arreglo. Sigue fila a fila, sin medir: `SubcategoryTransferViewModel`,
  `DataWipeService` y los borrados del canal de la nube. Lo fijan `YalaTests/LoteL30MilesDeRegistros/`.

- **Acciones post-accept de un CKShare = intent PERSISTENTE reconciliable, nunca one-shot (bug Pia 2026-07-11):** toda acción tras `container.accept` que dependa de estado local sincronizado (p.ej. crear el `SplitMember` del invitado, que exige el `SplitGroup` de la zona) NUNCA debe ser un one-shot gateado por `if let` sobre estado que puede no haber llegado — la zona compartida tarda ≥60s en bajar (ventana export-only) y el skip silencioso deja al usuario "unido" sin member: el owner jamás recibe la solicitud y NADIE lo reintenta. Patrón vigente: `PendingJoinStore` (intent persistente, TTL 7d) + `GroupJoinReconciler` (3 triggers: acceptShare/boot/foreground, decisión pura en `GroupJoinReconcileLogic`) + `GroupJoinIntentTracker` (@Observable — la UI muestra la fase REAL; el "¡Todo listo!" del onboarding SOLO con member confirmado, jamás como fallback defensivo). Corolario de notifs: en el PRIMER import de una zona recién unida los members preexistentes clasifican como "nuevos" → `MemberChangeNotificationLogic` exige baseline (`SplitGroup.initialMemberImportStartedAt`, set en applyGroupMeta rama NUEVO, clear en `didFetchRecordZoneChanges`, ventana 15 min auto-sana) + autoexclusión por identidad (`memberID` del record vs `cachedRecordName`) — sin eso, el invitado recibía "Jür se unió al grupo" por el member del owner.

- **`context.hasChanges` y lo que llega al canal de sync NO son la misma señal, y confundirlas justifica guards por razones falsas (medido el 2026-09-08).** Asignar a un `@Model` un valor **idéntico** al que ya tenía deja `context.hasChanges == true`, pero el `drainOnce` del motor **no produce ni una fila de `SyncOutbox`**: el change-set que el History entrega al drain (`CloudSyncEngine.translateChange` → `typed.updatedAttributes`) no es el estado sucio del contexto. Medido con el motor real y su control positivo en `YalaTests/FXRepairQueueTests.swift` (`FXRepairQueueOutboxTests`): tras el insert 1 fila, tras la reescritura idéntica **1**, tras un cambio real **2**. ⇒ **una reescritura idéntica NO emite, NO expande el grupo de coherencia y NO sella un HLC nuevo**, así que no puede pisar por LWW la edición de otro dispositivo. El ticket `repair-queue-has-no-exit-for-partial-rate-rows` daba por hecho lo contrario y colgaba de ahí dos de sus tres daños; los dos eran falsos. **Lo que sí ahorra un guard de igualdad es el `save()`** —contexto sucio = escritura a disco— y que `hasChanges` deje de mentirle a quien lo consulte después, que no es poco pero es otra cosa. **Al escribir un guard de igualdad «para no emitir», mídelo antes**: `updatedAttributes` aparece cuatro veces en todo el repo y ninguna documenta este comportamiento, así que la intuición no tiene dónde apoyarse. Y la forma de medirlo NO es leer el estado final —re-escribir el mismo valor deja el store idéntico y el mutante no cae— sino **contar filas de outbox tras un `drainOnce`**, con el andamio de `CloudSyncEngineTests` (containers on-disk con los tres stores: el History es por-CONTAINER). **Y el History no le entrega al drain una actualización vacía: no le entrega
  NINGUNA** (medido el 2026-09-11 con el mutante M15 del paso 9, que le quita el `> 0` a
  `PersonalExportPendingCounter` y deja verde el test de la reescritura idéntica). ⇒ un filtro por
  `updatedAttributes.isEmpty` río abajo es cinturón sobre tirantes, y **ningún test puede matarlo**: no lo
  escribas creyendo que es él quien produce el cero, ni lo pongas como la explicación de un test verde.

- **Lazy M2M con CloudKit — CSV mirror:** cuando una `@Relationship` M2M `[Type]?` es crítica para correctness (cálculos, filtros, displays) y la app corre en cold start con sync activo, **duplica el filtro como CSV de UUIDs** en el mismo record. Patrón replicado en `Budget.subcategoryIDs/accountIDs/tagIDs` y `TransactionItem.tagIDs`. Helpers: `setFilters(...)`/`setTags(from:)` para dual-write; `resolvedXIDs(scheduleBackfill:)` para read CSV-first con M2M fallback y auto-cura async. La relación M2M queda solo para cascade `.nullify` automático. Razón: SwiftData/CloudKit puede entregar el record con relaciones lazy `nil` mientras espera que lleguen los Tag/Subcategory/Account records — el código pre-fix interpretaba `nil` como "sin filtros" → comportamiento catastrófico. Naming asimétrico aceptado: `Tag.id`, `Subcategory.shortcutID`, `Account.shortcutID`, `Budget.id`. Backfill eager en bootstrap **solo para Budget** (pocos records); TX usa lazy on hot path (miles de TX, eager sería caro).

- **CSV mirror — stale ≠ nil al regenerar un UUID de identidad (commit `899c1c25`):** `resolvedXIDs(scheduleBackfill:)` (y los `resolved*` de Budget) leen **CSV-first y SOLO caen a M2M si el CSV es `nil`**. Un CSV *stale-pero-presente* (apunta a un UUID que ya no existe — p.ej. tras regenerar un id de identidad) NO cae a M2M → `byIDLookup` no lo resuelve → display/filtro queda **huérfano permanente** (no auto-sana). ⇒ **regenerar cualquier UUID de identidad (`Tag.id`/`Account.shortcutID`/`Subcategory.shortcutID`) OBLIGA a reconstruir TODOS los mirrors que lo referencian con _nuke-on-nil_**: si la M2M forward viene `nil` (ventana lazy en paths sin quiescencia: force-sync/DEBUG), escribir `encode((m2m ?? []).map(\.id))` (= nukea el CSV → fuerza el fallback a M2M en la próxima lectura), NUNCA saltar (dejar el CSV stale orfanaría permanente). El colapso de estos UUIDs (CloudKit entrega el record sin el campo → default `UUID()` evaluado UNA vez y compartido) lo auto-cura `CategoryDeduplicationService.repairCollapsedIdentityUUIDs` (repetible, gateado por quiescencia, regenera solo colisionados vía `collidedUUIDItems`/`regenerateDuplicateUUIDs` + reconstruye mirrors); la migración one-shot **difiere** si el primer import de CloudKit no se asentó (`MigrationGateLogic.shouldDeferMigration`) para no regenerar sobre datos parciales y quedar bloqueada por su sentinel.

- **Sync de Grupos (CKSyncEngine) NO debe arrancar/`save()` sobre el `mainContext` compartido antes de que el primer import personal de CloudKit se asiente — crash-loop en restore de iCloud** — el caso entero (10 KB): [Sync de Grupos (CKSyncEngine) NO debe arrancar/`sa…](../../docs/aprendizajes-tecnicos.md#sync-de-grupos-cksyncengine-no-debe-arrancarsave-sobre-el-maincontext-compartido-antes)

- **Lo que el gate de quiescencia DIFIERE solo se recupera solo si es un evento de CloudKit. Si es una INTENCIÓN, el diferido tiene que ser DURABLE — y su par no se puede romper a mitad (fix 2026-07-30).** — el caso entero (15 KB): [Lo que el gate de quiescencia DIFIERE solo se recu…](../../docs/aprendizajes-tecnicos.md#lo-que-el-gate-de-quiescencia-difiere-solo-se-recupera-solo-si-es-un-evento-de-cloudkit-si-es)

- **`DefaultHistoryToken` es POR-STORE, y un drain que ancla su high-water en el store equivocado queda ciego al suyo PARA SIEMPRE (bloqueante del épico, medido en producción 2026-07-31, dos iPhones, build 8, rollout 100 %).** — el caso entero (15 KB): [`DefaultHistoryToken` es POR-STORE, y un drain que…](../../docs/aprendizajes-tecnicos.md#defaulthistorytoken-es-por-store-y-un-drain-que-ancla-su-high-water-en-el-store-equivocado-q)

- **Un borrado tiene DOS mitades y el camino remoto solo copió una: la fila del grupo se borra, el PUENTE personal se queda (device, producción, 2026-08-02, build 9, dos iPhones).** — el caso entero (15 KB): [Un borrado tiene DOS mitades y el camino remoto so…](../../docs/aprendizajes-tecnicos.md#un-borrado-tiene-dos-mitades-y-el-camino-remoto-solo-copi-una-la-fila-del-grupo-se-borra-el)

- **Un gate por ZONA calculado sobre filas VIVAS es la herramienta equivocada para un tombstone por FILA — y con un duplicado deja de frenar justo cuando más falta hace (2026-08-02, mismo fichero y mismo día que la regla de arriba).** — el caso entero (48 KB): [Un gate por ZONA calculado sobre filas VIVAS es la…](../../docs/aprendizajes-tecnicos.md#un-gate-por-zona-calculado-sobre-filas-vivas-es-la-herramienta-equivocada-para-un-tombstone-por)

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
  2026-09-23: regla «Y la espera del seguidor también», más abajo;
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
  `failedRollback` dejaría `.cloud` en un terminal de fallo —la regla del cutover de arriba—. Se reintenta como antes;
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

- **«Migrar a la nube» nunca adopta, y hacen falta las dos capas que lo impiden (2026-09-16).** Ticket `settings-migrate-to-cloud-adopts-silently-instead-of-migrating`. Adoptar no es «no subir»: `runAdoptOrphanReconcile` sube a la cuenta toda fila local que el backend no conoce, así que con la cuenta de otra persona es una FUSIÓN que llega a todos sus dispositivos. **Capa 1, la comprobación** (`StorageMigrationIdentityGateLogic`, cableada en `CloudMigrationController.continueToClaim` y adelantada al toque con sesión viva en `preflightMigrationIdentity`): corre con el runner en `authenticating`, que no es durable, y si para vuelve por `.signInFailed` sin claim. **Sola no basta**: `/account/exists` da `groups_only` a la cuenta que volvió a iCloud y el claim le contesta `existing_stable`. **Capa 2, la intención** (`ForwardClaimIntent.migrateOnly`): con ella `driveClaim` devuelve `existing_stable` y `claiming_in_progress` a `notStarted` (`claimRefusedExistingAccount`, sin efectos: esas ramas de `claim_account` no escriben). Tampoco se sigue a otro líder (Jürgen, 2026-09-16): seguirle acaba en un adopt y relevarle sube lo local encima de lo suyo, y con otro iCloud eso mezcla dos corpus. Seis cosas que no se tocan sin romperlo: (1) **la intención que decide es la JOURNALEADA** (`MigrationState.forwardClaimIntentRaw`, en el save de `authenticating → claimingMigration`), no la de memoria: un claim aparcado por la red se retoma tras relanzar con un runner nuevo, y la review midió que esa ventana no es «una petición»; (2) **la cuenta `complete` que reclamó ESTE dispositivo sigue** (sello `.proceedMigration` de `CloudClaimActionStore`): la cuenta que crea un intento ya es `complete`, y sin la excepción «Reintentar» tras un rollback quedaba bloqueado para siempre, aunque el servidor le da `created` al mismo líder. Y el `complete` del líder cambia ese sello por `.routeReturningUser` (`.runLeaderReconcileFromFrozenCloudKit`): sin eso, una migración TERMINADA seguía abriendo la comprobación; (3) **el sello del claim devuelto se deshace antes de journalear la vuelta** (`MigrationWorkExecutor.discardLastClaimStamp`, que repone el anterior), o el Welcome leería `.routeReturningUser` de una cuenta que nadie adoptó; (4) **la sesión que abrió el intento se cierra ANTES de `submit(.signInFailed)`**, que espera quiescencia hasta 120 s: una sesión viva en un iPhone con sesión privada la registra como cuenta de grupos el arranque siguiente (`GroupsAssociationRegistrar`, salvo en un teléfono sellado), sea completa o no; y un `submit(.signInSucceeded)` que no llega al claim también es una parada, con aviso y cierre; (5) **toda entrada que lleve al claim de la ida fija la intención antes** (`setForwardClaimIntent`): el adopt del Welcome, la tarjeta del marcador y el panel DEBUG ponen `.adoptIfExisting`, porque ahí una cuenta con datos es lo esperado, y una entrada nueva sin ella heredaría la del intento anterior (ninguna de las tres lee el sello de «Empezar desde cero»: ver residuales); (6) **en un teléfono que empezó desde cero, `nil` no deja seguir con una sesión que no abrió el intento** (`deviceSealedForFreshStart`, ticket `fresh-start-keeps-a-groups-session-that-migrate-promotes`): «Empezar desde cero» RETIRA la sesión desde el 2026-09-17 (`CloudSessionRetirement`), pero el retiro es asíncrono y una REINSTALACIÓN no deja sello, así que la sesión viva todavía puede ser la de la persona anterior. Solo retira un `.proceed` —promover y crear cuenta nueva— y va DESPUÉS de la excepción de «Reintentar». `preflightMigrationIdentity` pasa `false`, `continueToClaim` el `openedSession` de verdad, y el sello se lee de `UserDefaults.standard`, como lo leen la asociación y el bridge. **Y el `nil` necesita que nadie fabrique un `true`**: con el sello, `GroupsAccountAssociation.associate` solo apunta una sesión abierta por el propio sign-in (`sessionOpenedByThisSignIn`), porque el cinturón de `GroupsSignInView` reusa la sesión viva cuando una unión por invitación vuelve pidiendo sesión con la sesión aún guardada (hoy, un 401 del gateway; hasta el 2026-09-17 también el token que no se renovaba sin red), y apuntarla le daba a la puerta el `true` de la persona anterior (lo cazaron las dos lentes de la review). `clear()` tampoco toca el iCloud-KV con el sello: es la salida a la que manda el aviso. Lo fijan `StorageMigrationIdentityGateLogicTests`, `MigrationRunnerTests` §10c y los cuerpos enteros de `MigrationIdentityGateWiringTests`. Residuales con ticket: el seguidor de un líder con otro corpus (`adopt-uploads-a-foreign-corpus-without-a-lineage-check`), el segundo dispositivo del mismo iCloud antes de la marca (`settings-migrate-blocks-a-second-device-before-its-marker`: desde el 2026-10-09 sigue parado, pero con `migration_in_progress` de `/account/exists` y el faro de la cuenta el motivo es `migrationInProgressOnAnotherDevice` —«otro de tus dispositivos…»—, también en el `claiming_in_progress` del claim; el líder que reinstala a mitad sigue sin salida, `reinstall-mid-migration-has-no-exit-from-the-identity-gate`), los residuales que deja el retiro de la sesión anterior (`previous-person-cloud-session-survives-fresh-start-and-reinstall`, cerrado el 2026-09-17: el sello `.proceedMigration` de un intento previo y el Apple ID del teléfono al volver a firmar), la sesión del intento tras un relanzamiento (`migrate-attempt-session-survives-a-relaunch-mid-attempt`) y los pendientes del origen que tira el techo del claim (`migration-activation-ceiling-drops-origin-pending-effects`).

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

### Preferencias y fronteras de cuenta

> **La sesión de visita (M1) YA NO EXISTE — retirada el 2026-09-13, PR-B del paso 12.** Con ella se
> fueron `SecondarySessionStore`, `SessionDefaults`, `SessionPreferenceKeys`, el store
> `YalaModel-Secondary`, el percent del gateway y los flags de onboarding de los que colgaba la shell
> (`OnboardingMode`, `UsageFocus`). **Ninguno de esos símbolos existe ya en `Yala/` — verificado con
> `git grep` en este árbol**, así que todo párrafo de abajo que describa «la visita», «la invitada» o
> «la sesión secundaria» habla de un mecanismo MUERTO: explica por qué las cosas son como son, no lo
> que hace el código de hoy. El modelo vivo tiene **dos nombres**: *sesión privada* (dispositivo +
> iCloud privado, su eje es `PrivateSessionMark`) y *sesión en la nube* (cuenta Google/Apple, completa
> o solo grupos). Prestar el móvil dejó de ser un caso propio: el dueño cierra sesión, la otra persona
> entra con su cuenta, y luego el dueño restaura. **Dos identidades sobre un store del Apple ID siguen
> existiendo**: quien entra por un grupo en ese móvil (celda F) tiene debajo el iCloud-KV del dueño.
> `OwnerKeyValueStore` perdió su guard el 2026-09-13 por la premisa «ya solo hay una sesión por teléfono» y
> lo recuperó al día siguiente (`OwnerKeyValueGate`). Antes de retirar un guard de frontera de cuenta,
> recórrelo celda por celda contra la matriz del ADR.
>
> **Estas reglas se reescribieron en vez de borrarse, y esa decisión es de Jürgen** (2026-09-09): lo
> que merezca sobrevivir a un símbolo se queda en `.claude/rules/`. Las cuatro que hablaban de la
> visita —y se localizan por su primera frase: «Al ELIMINAR una función…», «Un dominio de preferencias
> por SESIÓN…», «Un CONSENT no es una preferencia…» y «`PreferenceSyncService.remove/set` propaga a la
> CUENTA…»— se pagaron con incidentes, y ninguna de sus lecciones dependía de que hubiera dos humanos
> en un teléfono: dependían de la FORMA del error, que se repite en cualquier frontera de cuenta. El
> barrido añadió además dos reglas nuevas, que no vienen de ahí.

- **Al ELIMINAR una función, lista lo que hacía ADEMÁS de lo que la sustituye — un guard no viaja solo con el camino que protegía (C2, 2026-08-12, `3a960fd9`).** Una función del onboarding se borró a propósito: escribía un trío de preferencias sin sesión y sin consent, y su sustituta hacía lo mismo al final de la cadena y con identidad en mano ⇒ el cambio parecía estrictamente mejor. **Lo que el borrado se llevó sin que nadie lo listara fue su guard de frontera de cuenta**, que no estaba en ninguna descripción de lo que esa función «hacía»: era una precondición, no una escritura. Y la sustituta no lo tenía **por una razón que el propio borrado invalidó**: su docblock declaraba que no hacía falta porque «su único call-site es inalcanzable con una sesión ajena viva» — cierto hasta que el mismo commit le añadió un segundo call-site. ⇒ **al mover un camino de una función a otra, la pregunta no es «¿el sustituto escribe lo mismo?» sino «¿las precondiciones del destino siguen siendo ciertas con el call-site nuevo?»** — y esa respuesta suele estar en un docblock escrito cuando el call-site era uno. Lo cazó la MUTACIÓN de un source-scan de cableado, no un test de comportamiento: con el guard quitado, todo lo observable en el harness era idéntico, porque la condición que el guard miraba es `false` en cualquier test normal. Corolario de método: **un docblock que justifica la AUSENCIA de un guard citando cuántos call-sites hay es una afirmación con fecha de caducidad — cuéntalos otra vez antes de creértelo.**

- **Un dominio de preferencias por SESIÓN es la parte fácil; el INVENTARIO es la difícil (`2a773ed3` → `d04fe0b6`, retirado el 2026-09-13 con su caso de uso).** Existió una puerta que resolvía a qué `UserDefaults` iba cada preferencia y un inventario que decidía qué key era de la persona y cuál del dispositivo (99 keys + 3 familias dinámicas · 10 excepciones). Las cinco lecciones que deja **no dependen de que haya dos sesiones**: valen para cualquier allowlist, cualquier escáner y cualquier cambio de dominio.
  1. **El contrato de una puerta de dominio tiene tres cláusulas y las tres tienen mutante.** Instancia **cacheada** por suite (dos `UserDefaults(suiteName:)` son objetos distintos y `addObserver(object:)` filtra por identidad ⇒ construirlo inline deja al lector sin recargar, **en silencio, toda la sesión**); nombre resuelto **por llamada** y jamás capturado (el estado que decide el dominio puede cambiar con el proceso vivo); lectores **congelados** al arranque a propósito (uno reactivo produce el brick de la pantalla inicial sobre un store vacío). Si alguien viene a «optimizar» cacheando la resolución, eso ES el mutante de la cláusula 2.
  2. **Una excepción de entorno cubre TODAS las operaciones —resolver, sembrar, destruir— y bajo `isRunningTests` Y `isUITesting`.** Los seams de XCUITest se plantan en el dominio VOLÁTIL, pero un `suiteName` PERSISTE y los anclajes del ciclo de vida están apagados ahí ⇒ nace un cajón que nadie destruye. El precedente exacto es `groupsDomainSealedForFreshStart`.
  3. **Destruir un dominio compuesto va ANTES de borrar el dato que compone su nombre, y con ese dato por parámetro explícito.** Al revés queda un dominio huérfano permanente, con datos de otra persona dentro. Y resolver «lo que devuelva la puerta» en ese punto para borrarlo arrasaría el `UserDefaults` **entero**. La retirada de M1 (`SecondarySessionRetirement`) conserva ese orden por esto mismo.
  4. **Un ESCÁNER SOLO PROTEGE LO QUE ESTÁ DECLARADO, y ahí es donde el propio fix se hizo daño.** Al mover un contador al cajón sin su par —la fecha con la que se compara—, el servicio quedó comparando la fecha de una persona contra el contador de otra: el lector desalineado en su forma exacta, creado por el commit que existe para evitarlo, y **el escáner no lo vio** porque la otra mitad del par no estaba en el inventario. ⇒ **al añadir una key, la pregunta no es solo «¿de quién es?» sino «¿con qué se COMPARA?»**; los pares se declaran juntos o no están cubiertos.
  5. **Escritor y lectores de una key viajan en el MISMO commit.** El plan estimaba «tres» lectores desalineados; medidos eran **40**. Un escritor movido con su lector atrás deja la app incoherente, que es **peor** que el bug original.

- **Antes de sincronizar una preferencia, pregunta DE QUIÉN es el hecho (2026-09-13).** Hasta el barrido, «por dónde entró esta persona» viajaba por el iCloud-KV del Apple ID con merge **never-downgrade por rank**, y eso tenía un daño que costó caro: el valor de OTRO dispositivo ganaba sobre el de éste y le recortaba la shell al dueño, sin vuelta atrás por el canal — había que repararlo a mano en el relevo de humano, escribiendo `""` al KV para que el merge lo ignorase sin pisarle el modo a los demás dispositivos. El eje que decide la shell hoy (`PrivateSessionMark`) es un hecho del DISPOSITIVO y **por definición no viaja**, con lo que el relevo se cierra en un solo sitio. ⇒ si una key describe el teléfono y no a la persona, no va al canal de preferencias; y si ya está ahí, sácala antes de construir encima.

- **Lo que una sesión solo-grupos guarda con la puerta del iCloud-KV cerrada se DEBE al KV cuando nace la sesión privada nueva, y lo paga una marca durable (2026-09-30).** Ticket `full-activation-local-state-never-reaches-the-apple-id-kv`. «Activar Yala completo → privado» persiste el onboarding con el eje en `false` (orden kill-safe del plan), así que `OwnerKeyValueStore` se traga cada escritura, y el merge siguiente (`PreferenceMergeLogic.decide`: gana el remoto) le devolvía la vida anterior del Apple ID. `PrivateBirthKeyValueHandover` lo sube. Cinco cosas que no se tocan sin reabrirlo: (1) **la marca se ARMA antes del eje y se PAGA después, y otra vez en el arranque antes de `PreferenceSyncService.bootstrap`**; una línea detrás del eje sin marca deja un kill que devuelve el hueco entero; (2) **el arranque la consume SIEMPRE**: con la puerta cerrada (kill antes del eje) la descarta, y reactivar la vuelve a armar, así que no sobrevive a un arranque ni llega a una Restauración posterior; (3) **solo `.freshPrivate`** (`FullModeActivationFlowLogic.handsLocalStateToAppleID`): en Restaurar valen las del Apple ID, en la nube las prefs van al outbox; (4) **sube el estado local ENTERO de las `PrefSyncKey`**, no las del onboarding: lo presente se escribe y lo AUSENTE se retira (`removeObject`, el gesto de «idioma del sistema»), porque saltarlo dejaba entrar el remoto viejo; **salvo el consentimiento de la nube**, que ningún camino borra; y el espejo del interruptor maestro si está en `true`; (5) **la puerta no se abre durante la activación**: la subida corre con el eje ya en `true`. Si un escritor nuevo escribe al KV en solo-grupos, pregúntate si se lo debe a la sesión que nace: la subida lo cubre solo si es una `PrefSyncKey` o el espejo del interruptor. Residuales con ticket: la señal `lastOnboardingTimestamp` (`full-activation-onboarding-signal-never-reaches-the-apple-id-kv`) y el espejo en la activación a la nube (`cloud-activation-master-toggle-mirror-never-reaches-the-apple-id-kv`). Lo fija `PrivateBirthKeyValueHandoverTests`.

- **Las altas solo-grupos retiran en LOCAL las preferencias que dejó el arranque neutro, y las copias en memoria con ellas (2026-10-01).** → checklist `frontera-de-persona-no-hereda`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §5.

- **Una caché compartida se protege con un SELLO, no con una purga — y al retirar el sello, dilo donde estaba (widget, 2026-08-14 · retirado 2026-09-13).** El snapshot del App Group llevaba el `sub` de la sesión que lo escribió, y el lector descartaba el que no casara. Lo que lo hacía correcto no era la limpieza sino el sello: esa caché sobrevive a casi todo, así que la única defensa que no dependía de que un borrado llegara a correr era que el dato dijera de quién era. Se fue con la sesión de visita —el único caso de dos identidades sobre esa caché— y la lección queda escrita en `WidgetDataService.loadSnapshot`: si vuelve a haber dos, la defensa es el sello.

- **El dominio Grupos pertenece al Apple ID, no al humano: toda frontera de «otro usuario en este device» tiene que SELLARLO, y borrar sus filas OBLIGA a resetear los tokens del engine (fix handover 2026-07-27)** — el caso entero (3 KB): [El dominio Grupos pertenece al Apple ID, no al hum…](../../docs/aprendizajes-tecnicos.md#el-dominio-grupos-pertenece-al-apple-id-no-al-humano-toda-frontera-de-otro-usuario-en-este-d)

- **EXCEPCIÓN al punto anterior, y las tres trampas que trae (C-3, 2026-07-27, `612b21ee`):** «el dominio Grupos pertenece al Apple ID» deja de ser cierto para el canal BACKEND — ahí la identidad es el `sub` de la cuenta Yala, así que un cambio de Apple ID del OS es un NO-EVENTO para esas filas y borrarlas es pérdida PERMANENTE. `clearAllLocalGroupData` pasa por `GroupsIdentityPurgeGate` (`Yala/App/Logic/`), que retiene `isBackendGroup || movedToBackendAt != nil` mientras `CloudAuthService.hasSession` (sin sesión borra como antes). **(1) `clearState(name:)` NO resetea nada por sí solo** — solo borra el fichero `<name>.json`; los engines siguen VIVOS con su `stateSerialization` en memoria y el delegate la re-escribe en el siguiente `.stateUpdate`, así que sin `recreateEnginesAfterIdentityChange()` (molde de `enableAutoSync` pero con `state: nil` y SIN transferir los pendientes, que son del Apple ID que se fue) «resetear los tokens» es no-determinista y a veces no ocurre nunca. Corolario: ese descarte se lleva el marcador de migración, que vivía SOLO en `engine.state` ⇒ hay que re-armar `markerEnqueuedFlag = false` en las filas de owner migrado o los members no congelan JAMÁS. **(2) Decidir por FILA cuando el borrado es por ZONA destruye lo que se acaba de retener**: existen `SplitGroup` distintos con el mismo `cloudKitZoneID` (`SplitGroupDeduplicationService`) y el flip de canal marca solo uno; como los hijos cuelgan de `groupZoneID`, procesar el duplicado sin marcar vacía el grupo conservado. Agrupar por zona ANTES de decidir. Relacionado: borrar hijos por `CKConstants.zoneName(for: group.id)` en vez de por `group.cloudKitZoneID` deja HUÉRFANOS en todo grupo born-backend (el pull inserta `SplitGroup()` con id nuevo y le pisa la zona). **(3) Retener la fila obliga a revocar CUATRO credenciales, no una**: el `backendReInviteToken`, su re-hidratación desde el GroupMeta (`CKRecordTranslator.update` lo devuelve en el siguiente fetch, y el reset de tokens GARANTIZA ese fetch ⇒ hace falta la marca LOCAL-only `SplitGroup.rejoinRevokedAt`), el `cloudKitUserRecordID` del `SplitMember` con `isCurrentUser` (que `legacyMemberKeyForRejoin` usa para pedir el rebind server-side) y el `legacyMemberKey` del `PendingJoinStore` (UserDefaults, TTL 7d, fuera del store). Con una sola viva, el humano nuevo entra COMO el anterior con permiso de editar y borrar. **Corolario de alcance:** retener vuelve alcanzables los sitios que escriben a CKSyncEngine (`enqueueSave`, `enqueueDeletion`, los 2 recoveries, `reconcileMarkers`) y `GroupService.refreshCurrentUserFlags` — este último apagaba `isCurrentUser` en el grupo retenido, dejándolo sin «quién soy». Los guards de escritura usan `isBackendGroup || isMigratedFrozen` (primitiva de `GroupFreezeLogic`), NO `movedToBackendAt != nil` crudo: su mitigación #9 (owner tras reinstall) perdería su último camino de subida.

- **`isCurrentUser` es un flag del canal CloudKit y en el BACKEND nace APAGADO para casi todo el mundo — toda resolución de identidad del canal nuevo necesita un fallback por `sub` (2.6, Fase 2):** solo hay UN escritor que lo enciende en el canal backend, `GroupBackendMembershipService.createGroup` sobre el member del CREADOR; `GroupsSyncClient.applyMember` NUNCA lo setea (lo dicen `GroupJoinReconciler.swift:115` y `:156`) ⇒ **quien se UNE a un grupo, y CUALQUIERA en un 2º device o tras un reinstall, recibe su propio `SplitMember` por el PULL sin el flag**. Y `GroupService.refreshCurrentUserFlags` tampoco lo arreglaba: su guard C-3 saltaba los grupos del canal backend ENTEROS —correcto mientras la única señal era el record-name, que ahí siempre da `false`—, así que su rama por `sub` era inalcanzable en la práctica. Se cae en cascada y sin ruido: `GroupDetailViewModel.currentUserMember` lee SOLO ese flag ⇒ sin banda de balance, sin FAB, sin editar/liquidar, `mySharesByExpense` vacío. **El re-cableo tiene tres partes y las tres importan:** (a) el salto C-3 pasa a ser condicional (`!backendCanResolve`) para que el member backend llegue a la rama por `sub`; (b) los sitios que juzgan por record-name (`cloudKitMatch`, el backfill legacy, la inferencia de `isGroupOwner`) se apagan en zonas del canal backend **y** cuando el record-name no resolvió — sin ese par, dejar la función viva sin iCloud APAGA `isCurrentUser` en todos los grupos CloudKit del device; (c) los resolvedores de la UI y del write-side (`GroupExpenseService.selectCurrentUserMemberID`, `GroupJoinReconciler.currentUserMemberExists`, `GroupSettingsView.hasOutstandingBalance`) llevan el fallback por `userID`/`memberKey == sub` **después** del flag y **antes** del record-name: primero el flag para no divergir de `GroupNotificationService.currentMemberID(inZone:)` (que resuelve solo por él), y el `sub` antes que iCloud porque en el canal nuevo es la identidad autoritativa. Con `groupsBackendEnabled` OFF el `currentUserID` es nil en todos los callsites ⇒ byte-idéntico. **Trampa de forma:** `GroupSettingsView` probaba el record-name PRIMERO y devolvía nil sin caer al fallback — en un grupo backend eso da siempre nil (`cloudKitUserRecordID` vacío por diseño, pero el recordName de iCloud SÍ existe) y el usuario aparecía sin deuda al archivar o salir. Un `if let` sobre una identidad que puede no casar NUNCA debe cortocircuitar la cadena de fallbacks.

- **Duplicar un canal duplica sus ESCRITURAS; sus OBSERVACIONES se quedan atrás, y eso no lo caza ningún test de un canal solo (banner de aprobación, device 2026-07-31):** el canal backend heredó el apply, las notificaciones y el freeze de `SplitSyncManager`, pero NO las dos cosas que su post-fetch hace además de escribir: llamar al reconciliador desde su post-fetch y mirar el member para mover la fase del join intent (`processPendingRemoteChanges`, la rama `phase == .pendingApproval`). Consecuencia medida con dos iPhones contra producción: el owner aprobaba (`approve_member - Ok`, cursor del pull avanzando), el `SplitMember` propio quedaba `active` en el store —el banner de DENTRO del grupo desaparecía, porque lo pinta el status local— y el banner de tab `groups.invite.waitingApproval.banner` se quedaba puesto **para siempre**. **Y el reconciliador no era la red que parecía**: `reconcileBackendEntry` dispara `.correctAndClear` en cuanto el member existe localmente **aunque esté `pendingApproval`**, y eso LIMPIA el intent ⇒ cuando llega la aprobación los tres triggers vivos salen por su `guard !entries.isEmpty`. Un intent que se limpia con el trabajo a medias deja de ser una red: aquí el estado «pendiente» todavía tenía una transición pendiente por delante. El gemelo silencioso era el RECHAZO, que dejaba el banner igual de pegado. **Fix vigente**: `GroupInviteOnboardingLogic.shouldRepublishPhase` (pura — zona trackeada + fase EN VUELO; nunca desde `.idle`, que resucitaría un banner que nadie muestra, ni desde `.active`/`.failed`, que tienen salida propia) consumida por `GroupsSyncClient.publishTrackedJoinPhaseIfNeeded`, **POST-SAVE** —dentro del `saveWithAuthor` publicaría la fase de un member que el `rollback()` revierte— y **antes** de notificaciones/freeze/bridge, porque a partir de esa línea el member ya está en disco y cualquier hueco deja el banner puesto sobre una aprobación aplicada. Lo que se publica es el status del member **PROPIO leído del store y resuelto por `sub`**, JAMÁS el `status` del delta: en el mismo pull baja la aprobación de un compañero, y `isCurrentUser` está apagado por diseño (regla de arriba). ⇒ **al portar lógica de un canal al otro, lista lo que el viejo OBSERVA además de lo que escribe** (fases de UI, reconciliadores, trackers `@Observable`): las escrituras las echa en falta el compilador o una fila que no aparece; una observación que falta no rompe nada — solo deja una pantalla mintiendo, y con `ENFORCE`/canales asimétricos la suite entera puede estar verde.

- **Una señal puede viajar en NEGATIVO — y entonces el `return` que no deja rastro es un bug de LECTURA, no de escritura (S4, `c6581184`, 2026-08-04).** — el caso entero (5 KB): [Una señal puede viajar en NEGATIVO — y entonces el…](../../docs/aprendizajes-tecnicos.md#una-seal-puede-viajar-en-negativo--y-entonces-el-return-que-no-deja-rastro-es-un-bug-de-lec)

- **Un gate de feature NO puede decidir SI se PARSEA la entrada: solo QUÉ hacer con ella. Y «byte-idéntico al camino viejo» es una afirmación que hay que MEDIR, no declarar (invite backend mudo, device 2026-07-31).** — el caso entero (3 KB): [Un gate de feature NO puede decidir SI se PARSEA l…](../../docs/aprendizajes-tecnicos.md#un-gate-de-feature-no-puede-decidir-si-se-parsea-la-entrada-solo-qu-hacer-con-ella-y-byte-i)

- **En una frontera de USUARIO el outbox de Grupos y su cursor tienen signos OPUESTOS: uno hay que matarlo y el otro hay que conservarlo (2.7, Fase 2):** los dos viven en `syncMetaSchema` —el store que `DataWipeService.wipeAllUserData` NO toca— así que un «empiezo de cero» del Welcome (`wipeLocalGroupsDomain`, los 2 call-sites de `ContentView`) los deja vivos a ambos. Pero **no se purgan juntos**: (a) las filas de `GroupSyncOutbox` son escrituras PENDIENTES de la sesión que las firmó ⇒ **se SUBEN antes de borrar nada, y si no suben el gesto se para** (desde el 2026-09-26, ticket `fresh-start-wipe-kills-unsent-group-writes-silently`: `CloudSessionSignOut.drainGroupsBeforeFreshStart` en los tres callers y `DataWipeService.requireNoUnsentGroupWrites` como cinturón del escritor; lo que el borrado mata son las dead-letter). **Hasta ese día esta regla decía «hay que borrarlas»** porque «se subirían firmadas como suyas»: van firmadas por su dueño a sus grupos, que es a donde iban, y quien empieza de cero puede ser esa misma persona — tirarlas perdía en silencio sus gastos sin cobertura. No lo «arregles» de vuelta. **La única excepción, desde el mismo día** (ticket `fresh-start-has-no-way-out-when-group-writes-can-never-upload`): con `.sessionExpired`, `.permanent` o `.attestUnavailable` —los motivos que esperar no arregla, `CloudSignOutFlowLogic.freshStartOffersGroupsLossExit`— el gesto ofrece perderlos, con la cifra y un «¿seguro?». Lo aceptado va **por fila** (`FreshStartGroupsLoss`: `clientMutationID` del outbox y clave `(syncID, hlc, op)` del espejo, que el borrado purga entero), el motivo se re-mide en el gesto (la confirmación vuelve a subir) y el cinturón deja pasar eso y nada más (`requireNoUnsentGroupWrites(accepting:)`). Un caller nuevo del borrado del dominio no pasa `acceptedGroupsLoss` salvo con lo que devolvió `drainGroupsBeforeFreshStart` en `.lossAccepted`. **Y el espejo se cuenta ENTERO, también con sesión** (2026-10-05, ticket `fresh-start-drops-mirror-entries-of-another-identity-without-counting-them`, decisión A de Jürgen): el recuento, lo aceptado, el pre-check del alert y el cinturón usan `MirrorPendingScope.wholeMirror`, porque el borrado purga también las entradas de otra cuenta; con la sesión abierta y solo esas, el motivo es `.groupsChangesFromAnotherAccount` (`.anotherAccount` lo decide). El cierre y el desasociar siguen con `.sessionOwnerOrEveryoneWhenSignedOut` a propósito (B2): **un gesto nuevo que purgue el espejo entero cuenta con `.wholeMirror`, no con el alcance del cierre**; (b) `GroupSyncCursor` es la **BARRERA** que impide que el corpus del anterior BAJE a este device con ese mismo JWT (el bug de `31dded30`) ⇒ borrarlo REABRE la fuga. El par coherente es **outbox vacío (subido) + cursor vivo**. **Desde el 2026-09-17 ese camino SÍ cierra la sesión (`CloudSessionRetirement`, armado dentro de `wipeLocalGroupsDomain` y consumido por `AppBootstrapper`), y MEDIDO: no invierte el signo del cursor** — está indexado por `groupID`, así que los grupos de la persona nueva son otros IDs y bajan enteros; si comparten grupo, el re-join ya lo resetea (`cursorResetGroupIDs`); y el retiro es un `Task` que un kill puede dejar para el arranque siguiente, así que el cursor sigue siendo la barrera mientras tanto. Lo que cambia es el PORQUÉ del outbox, no el par. ⇒ **NO reusar `CloudSessionSignOut.purgeGroupsSyncState` en este camino**: borra AMBOS, y su propio docblock acota su uso al camino solo-grupos «tras el teardown (generación cortada)» — precondición que el Welcome sigue sin cumplir aunque desde el 2026-09-17 sí RETIRE la sesión: retirar no es cortar la generación del canal —no hay teardown, el retiro es un `Task` que puede no llegar, y el arm lo repara en el arranque SIGUIENTE—. **Ojo con esta línea:** hasta ese día la precondición se leía «ahí no se cierra la sesión», así que quien la midiera hoy la encontraría cumplida, repuntaría el default a `purgeGroupsSyncState` y reabriría `31dded30`. **Y la mitad que se olvida:** borrar las filas sin purgar el espejo del App Group es COSMÉTICO — `GroupsSyncClient.rehydrateOutboxFromMirror` las re-inserta en el próximo boot, y su filtro por `userID` tampoco basta aquí: desde el 2026-09-17 este camino retira la sesión, pero el retiro es asíncrono y hasta que termine la identidad de las entries del anterior sigue casando ⇒ el borrado de filas va con `GroupsOutboxMirror()?.purgeAll()` en el seam `resetSyncState`. Pinneado en los DOS sentidos por `HandoverGroupsDomainTests` (outbox 0 **y** cursor 1, con su contenido intacto) + `HandoverGroupsWiringTests` (el espejo se purga; la función de sign-out no se llama — la aserción busca `purgeGroupsSyncState(` CON paréntesis, porque el fichero nombra esa función en el comentario que explica por qué no la usa). **Aviso de plan:** el §2.7 de [[MODO-NUBE-PLAN-SIMPLIFICACION-GRUPOS]] prescribía «repuntar el default a `purgeGroupsSyncState`» — cerraba (a) y abría (b). Un plan puede estar equivocado; esta regla gana.

- **El cursor del pull de Grupos (`GroupSyncCursor.groupCursorsJSON`) NO se resetea para «forzar una re-entrega» — es dañino por tres vías independientes (C-3, 2026-07-27):** (a) en la ventana de migración a medias (paso 1 hecho, paso 3 pendiente) el server solo tiene meta+members —el contenido sube en el paso 4— así que re-entrega una CÁSCARA, y `applyGroupMeta` la re-crea born-remote con `isBackendGroup = true` ⇒ `handleFetchedRecordZoneChanges` descarta desde entonces TODO record CloudKit de esa zona y el grupo deja de casar el predicado de `fetchCandidates` ⇒ migración muerta y datos que HOY volverían al re-firmar, perdidos; (b) el reset lo PISA la propia página en vuelo: `applyPulledPage` mergea los `page.cursors` autoritativos del server DESPUÉS de leer el mapa, y el server los manda aunque no haya deltas; (c) en «empiezo de cero» ese cursor superviviente es la BARRERA que impide que el corpus del usuario anterior baje al device del nuevo (el bug de `31dded30`) — purgarlo ahí lo reabre en el canal backend. El JWT vive en Keychain propio y sobrevivía al relevo; desde el 2026-09-17 se retira (`CloudSessionRetirement`), pero el retiro es asíncrono y puede fallar, y el cursor es lo único que queda entonces. El par coherente es **filas retenidas + cursor vivo**; lo que perdía datos era «filas borradas + cursor vivo». Si de verdad hace falta re-pedir un grupo, el molde correcto es el reset por re-join (`cursorResetGroupIDs` DENTRO del apply, después del merge), no un reset externo.

- **Un CONSENT no es una preferencia, y por eso el de Grupos SALIÓ del canal de prefs (C1, 2026-08-11).** La regla de abajo describe cómo no destruir un consent que viaja por `PrefSyncKey`; la lección de C1 es anterior a eso: **el destino de una pref lo decide el `behavior` del INSTANTE en que se escribe**, y `groupsConsentAcceptedAt`/`groupsConsentTextVersion` se escribían casi siempre con `storageMode == .icloud` —el default del parque— mientras Grupos va al 100 % **sin exigir Modo Nube** ⇒ acababan en el iCloud KV del Apple ID y **jamás llegaban a Yala**. No era un bug de un camino: era la rama normal. Como responsables del tratamiento no podíamos demostrar el consentimiento (RGPD Art. 7.1) de casi nadie. ⇒ el registro vive ahora en `groups_consents` (Supabase), **append-only POR EL GRANT** (`select, insert`, sin `update` y sin `delete`), y la copia local es un **snapshot SELLADO con el `userID` dentro** (`GroupsConsentState`), no dos keys sincronizadas. Tres corolarios que se generalizan: (1) **el grant es mejor invariante que el docblock** — con `delete` revocado, el incidente `bdbc46d1` (un `.int(0)` sin tombstone pisando por LWW el epoch de una cuenta viva) deja de ser posible por construcción, y los cinco `clear()` del cierre dejan de ser un campo de minas; (2) **un hecho de la CUENTA se lee con su propio request, no por el canal de prefs** — el molde completo ya existía en `AccountEntitlementService`/`AccountEntitlementStore`; (3) **la seguridad de una caché de sesión viene del SELLO, no de una purga**: lo que hace inofensiva la caché de otra cuenta es que su `userID` no case, corra o no corra ninguna limpieza. Al añadir una key nueva a `PrefSyncKey`, la pregunta previa es **de quién es el hecho**: si es de la cuenta y no del device, no va ahí.

- **`PreferenceSyncService.remove/set` propaga a la CUENTA, no al device — NUNCA limpiar un consent desde un camino con `.cloud` VIVO (commit `bdbc46d1`)** → checklist `frontera-de-persona-no-hereda`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §6.

- **CARGAR una preferencia no puede ESCRIBIRLA — y el eco de eso convertía al receptor en autor LWW de algo que no escribió (`05c44cf4`, 2026-08-05).** — el caso entero (4 KB): [CARGAR una preferencia no puede ESCRIBIRLA — y el …](../../docs/aprendizajes-tecnicos.md#cargar-una-preferencia-no-puede-escribirla--y-el-eco-de-eso-converta-al-receptor-en-autor-lww)

- **El resolvedor canónico de identidad NO es un reemplazo mecánico del flag: contesta otra pregunta en DOS ejes (2026-09-05, PR #64).** Alinear los catorce consumidores estrechos de `isCurrentUser` con `GroupExpenseService.resolveCurrentUserMember` (la regla de `isCurrentUser`, más arriba, aplicada al resto) introdujo **cuatro cambios de comportamiento que nadie pidió**, y los cuatro salen de las mismas dos diferencias: el resolvedor **(a) colapsa a UNA fila por zona** (`min(by: joinedAt)`) donde el `#Predicate` devolvía TODAS las marcadas, y **(b) no filtra por estado** — puede devolver un member `pendingApproval`, `left` o `removed`. ⇒ **antes de sustituir, pregunta cuál de las dos formas necesita el consumidor.** Los cuatro casos, porque cada uno enseña una forma distinta de equivocarse: **(1) Un consumidor que solo distingue «existe / está activo» convierte (b) en daño.** El gate de `ScheduledPaymentDraftService` pausa al no-activo escribiendo `payment.isActive = false`, persistente y sin re-encendido: resolver la identidad le APAGABA el pago recurrente a quien espera aprobación — el usuario que el arreglo venía a atender. Un `pendingApproval` es el mismo «todavía no se sabe» que su `.retryLater` ya cubría, no el «removido/salido» que su propio comentario dice querer pausar. **(2) Una pregunta POR FILA no se contesta con la canónica, y aquí el precio es un borrado.** El guard removed-self de `AppBootstrapper` pregunta «¿existe una fila mía expulsada?»; el resolvedor contesta «¿la canónica lo está?». Con dos filas del mismo humano divergen en las dos direcciones, y la mala dispara `performRemovedSelfCleanup` —que borra el `SplitGroup`, cascadea gastos/shares/liquidaciones y **emite tombstones al backend**— sobre un grupo al que el usuario acaba de re-unirse (un re-join estrena `member_key` ⇒ la fila vieja `removed` sobrevive junto a la nueva `active`). Quedó SIN alinear a propósito, con el motivo escrito en la línea. **(3) Colapsar donde había que unir deja al gemelo huérfano PARA SIEMPRE.** `updateCurrentUserDisplayName` renombraba solo la canónica; como su filtro de trabajo es `displayName != nuevo`, reentraba en cada arranque sin converger nunca. Para eso existe la variante **plural** `resolveAllCurrentUserMembers` (mismos tres criterios en OR en vez de en cascada) — úsala cuando la pregunta sea «¿cuáles son mis filas?». **(4) `resolver-y-filtrar` ≠ `buscar-la-que-cumple-ambas`.** `first { isCurrentUser && isActive }` escanea hasta encontrar una que cumpla las dos; resolver y luego filtrar por `isActive` devuelve la canónica y la descarta, dando «no hay nadie» cuando sí lo hay. Con dos filas mías y la más antigua inactiva, eso reabría el formulario EN BLANCO — el síntoma exacto que el arreglo quitaba. La forma correcta es `resolveCurrentUserMember(from: members.filter(\.isActive))`. **Y un detalle del helper por zona:** su fetch va `sortBy: joinedAt` porque ante empate exacto `min(by:)` devuelve el primero DEL ARRAY, y los demás consumidores canónicos resuelven sobre el array ya ordenado de `GroupService.fetchMembers` — sin ordenar, dos filas empatadas al milisegundo bastan para que el formulario marque un pagador y el bridge resuelva otro. **Corolario de verificación, y es el que más costó:** un **source-scan de cableado** (¿este fichero llama al resolvedor?) prueba que el cambio se APLICÓ, no lo que HACE. Ninguno de los cuatro fallos de arriba se ve en un grep; los cuatro los cazó una review adversarial por lentes y los pinnea ahora `YalaTests/GroupJoinerConsumerBehaviourTests` con su control en la dirección contraria (al pendiente no se le pausa **y** al expulsado sí). Un escáner es una red contra la regresión del cableado, nunca la red del comportamiento.

- **Un borrado del corpus de iCloud que FALLA no es uno: antes de la zona no tocó nada; después, iCloud ya no está y el teléfono sí (2026-09-26).** El arm (`armICloudCorpusWipe`) significa cosas opuestas en cada caso: antes de la zona no protege nada y dejarlo puesto hace que `ContentView.runLateICloudMirrorCheck` termine el borrado A CIEGAS en el arranque siguiente —zona, filas y dominio de Grupos— sobre quien acababa de decir «déjalo así»; después de la zona es lo único que termina un borrado a medias, pero terminarlo a ciegas tras un fallo que la persona VIO tampoco vale. Y el copy de `.failed` («Tus datos siguen en iCloud, intactos») solo es verdad en el primero. ⇒ **quien cruza la zona lo apunta** (`markICloudCorpusWipeZoneDone`, justo tras `ICloudPersonalCorpusProbe.wipe()`, sub-estado del arm que muere con `clearICloudCorpusWipeArm`) y el fallo se clasifica con `WelcomePrivateICloudGateLogic.classifyLateWipeFailure`, **al ENTRAR en el fallo y no al salir** (así cubre botón, barra, deslizar y kill): antes → desarma y el aviso vuelve; después → `leaveICloudCorpusWipeHalfway` (marca `icloudCorpusWipeLeftHalfway` y desarma) y la hoja enseña «El borrado quedó a medias». El arranque, sin arm y con esa marca, PREGUNTA (`lateWipeLaunch`) — **solo en `.icloud`**: en `.cloud` la retira sin preguntar (ver la entrada siguiente). **No clasifiques por el string del motivo**: el único de después de la zona hoy es `localWipeFailed`, y un motivo nuevo caería en «nada se tocó» sin que nadie lo viera. Un kill a mitad (nadie vio el fallo) sigue reanudando, como siempre. Tres cosas más que cazó la review: **los grupos pendientes también desarman al ENTRAR**, y con `disarmFailedICloudCorpusWipe`, que conserva «a medias» si la zona ya se había ido (un kill tras la zona cuya reanudación se para en la subida); **«Terminar de borrar» pasa por su «¿seguro?» y va en el botón destructivo** —la pantalla puede salir días después, con datos nuevos—; y **`DataWipeService.wipeAllUserData` retira la marca** en cualquier scope, porque `cloudSync.*` la saca del barrido y sobrevivía a «Vaciar datos». Ticket `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`.

- **La marca «a medias» ya no es solo del aviso tardío: la escribe también la puerta privada, y quién la TERMINA depende del alcance del borrado de cada montaje (2026-09-27).** Salir de la puerta tras un borrado que ya se llevó la zona retiraba el arm a secas (`clearICloudCorpusWipeArm`, que borra también `icloudCorpusWipeZoneDone`) y nada recordaba que iCloud había quedado vacío. Copiar el desarme del aviso tardío (`disarmFailedICloudCorpusWipe`) en los tres montajes no valía: su remedio es «Terminar de borrar» con `.handover`, y en la activación de Yala completo eso purga los grupos que la activación existe para conservar. ⇒ **la puerta recibe `halfwayWipe` sin default** (`WelcomePrivateICloudGateLogic.HalfwayWipe`) y todo desarme pasa por su `disarm()`: el Welcome (`.handover`) deja la marca para el aviso tardío (`.leaveForLateNotice`); «Activar Yala completo → Restaurar → Empezar desde cero» (`.importedRows`) la deja y **la termina ella misma** al volver a entrar con iCloud vacío, con su propio borrado, en vez de seguir al onboarding encima de las filas importadas (`.finishOnReentry`); la puerta privada de la activación (`.zoneOnly`) no borra filas, así que con la zona ida su borrado ya terminó y retira como siempre (`.nothingLeftBehind`). **Terminar al volver también cuenta `zoneDone`**, no solo la marca: un kill justo tras la zona deja el arm y la marca de la zona sin «a medias», y en solo-grupos nadie devuelve a la puerta en el arranque (review adversarial). Y **ningún `.handover` llega a quien no le corresponde**: `completeFullActivation` retira la marca junto al arm (mientras la sesión es solo-grupos el aviso tardío no corre; en cuanto se completa, sí), y el arranque en `CloudSyncFlags.storageMode == .cloud` la retira en vez de preguntar —el modo nube cuenta como sesión privada, y «Soy nuevo → nube» lleva la marca del Welcome hasta ahí—. **Se retira solo donde consta que no queda mitad**: el `.proceed` de la puerta que midió también el teléfono (`deviceCorpus != nil`), la salida «sin poder preguntarle a iCloud» del Welcome con el teléfono medido (`unverifiedExitRetiresHalfway`, 2026-09-27: dejarla ahí hacía que, tras el onboarding, «Terminar de borrar» terminara con el `.handover` del Welcome y purgara los grupos a los que la persona se unió después), el borrado de la puerta que termina bien donde toca filas (sin filas, `performICloudCorpusWipe` sale antes de `wipeAllUserData`), y `startFreshPrivateOnboarding` con el teléfono vacío (el Welcome con espejo no mide el teléfono en la puerta); y **donde la persona elige quedarse con lo que hay**: «Restaurar» del Welcome (`handleExistingOption(.restoreICloud)`, el portal de sus tres entradas), con el mismo criterio con el que se retira el arm. El copy del fallo suma la marca previa (`failureFoundZoneGone`), como `classifyLateWipeFailure`. Ticket `private-gate-leave-after-a-halfway-wipe-forgets-the-zone`.

- **El arm del borrado del corpus de iCloud se retira al SALIR de la puerta desde cualquier fase, y en la nube no se reanuda nunca; el neutro durable tiene dos dueños y cada desarme retira solo el suyo (2026-09-27).** Tras un kill en `.wiping` el arranque devuelve a la puerta con el arm puesto, la puerta re-mide y enseña `.found`: volver desde ahí y crear cuenta en la nube dejaba el arm vivo, y `runLateICloudMirrorCheck` lo reanudaba con `.handover` sobre los datos de la cuenta y sus grupos. ⇒ **`leaveGate()` desarma sin condición** (`disarm(); onBack()`), y eso solo es seguro porque `backAction` devuelve `nil` en `.wiping` y `.wipingDevice`: **esas dos líneas son ahora la única red** de la kill-safety y las fija `PrivateGateHalfwayWipeWiringTests`. Y **`lateWipeLaunch` mira `.cloud` PRIMERO** (`.retireInCloud`: arm, zona y «a medias» fuera, sin borrar ni preguntar) — en la nube nada arma ese borrado (el aviso tardío no sale sin espejo), así que un arm ahí siempre es una petición privada que sobrevivió al cambio de modo. **La trampa que cazó la review**: `armICloudCorpusWipe` arma también el neutro durable (`armNeutralMount`), y el cierre de sesión lo arma igual; `clearICloudCorpusWipeArm` lo retiraba sin mirar quién lo puso, así que desarmar desde más fases se llevaba el neutro del cierre de sesión y el arranque siguiente montaba el espejo sobre el Welcome recién vaciado. No vale dejarlo huérfano: **seis sitios vuelven a poner `hasShownWelcomeChooser = false`**, y un neutro sobrante SÍ cambia un montaje. ⇒ `cloudSync.icloudCorpusWipeOwnsNeutralMount` dice si lo armó el borrado; `armNeutralMount` (el cierre de sesión) la retira, y el desarme solo retira el neutro propio. Un dispositivo que actualice con un borrado ya armado no tiene la marca y deja el neutro puesto: se prefirió a llevarse el ajeno. Ticket `private-gate-back-from-found-keeps-a-resumed-arm`. **Y retirarlo en la nube ya no es en silencio** (2026-10-04, `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`, decisión A de Jürgen): «Activar la nube» de Ajustes pregunta antes con un borrado pendiente (arm o «a medias», `hasPendingICloudCorpusWipe`), y «sin borrar» es una RENUNCIA durable (`cloudSync.icloudCorpusWipeWaivedForCloud`) que NO retira nada: la primera versión retiraba el borrado al arrancar la migración y lo perdía en silencio en cada salida previa al cutover (hoja de Apple/Google cancelada, puerta de identidad, claim rechazado, «Cancelar», techo) — lo cazaron las tres lentes de la review. **Un estado que solo es verdad al llegar se retira al llegar, no al pedirlo.** El arranque en la nube decide: con renuncia, `.retireWaivedInCloud` (sin aviso); sin ella, `.retireInCloud` vía `cancelPendingICloudCorpusWipeInTheCloud`, que apunta `cloudSync.icloudCorpusWipeCancelledInCloud` ANTES de retirar y la hoja la consume al montar (un kill se recoge con `.tellCancelledInCloud`). En iCloud, **con la migración en vuelo el borrado se congela** (`.holdForMigration`, `AppleIDChangeCloseLogic.migrationAtRest` tras `waitForBootstrap`): reanudarlo se llevaría lo que la ida sube. **Con una ida FALLIDA y asentada ya no se congela** (2026-10-08, `late-icloud-wipe-stays-frozen-after-a-settled-failed-migration`, decisión B de Jürgen; `AppleIDChangeCloseLogic.migrationFailedAndSettled`, mismo `reading`): no sube nada, así que el arranque vuelve a preguntar y nunca reanuda. «A medias» enseña su pantalla; el arm sale por `.askAfterFailedMigration`, que lo clasifica como un borrado fallido (`classifyLateWipeFailure`): con la zona ida pasa a «a medias» y pregunta, sin tocar nada el aviso del espejo tardío vuelve a preguntar con el corpus **y el arm se queda puesto hasta que la persona contesta** («Déjalo así» lo retira en el `onKeep` de `ContentView`; «Borrar» lo vuelve a armar). Desarmar al decidir lo perdía con un arranque sin red o una hoja deslizada, y con él el diálogo de Ajustes y el `.retireInCloud` (review adversarial del 2026-10-08). **Con la renuncia puesta gana la renuncia** (`.holdForWaiver`: ni pregunta, ni borra, ni retira), y su caducidad sigue exigiendo reposo estricto. **Y «Reintentar» tampoco lo convierte en un borrado a ciegas** (2026-10-12, `retry-after-a-failed-migration-resumes-the-pending-icloud-wipe-blindly`, opción A de Jürgen): «Reintentar» devuelve el journal a `notStarted`, y en reposo el arm se reanudaba. La salida del fallo (`MigrationRunner.resetAfterRollback`, rama `.failedRollback`, la ÚNICA arista de ese terminal al reposo) apunta `cloudSync.icloudCorpusWipeCrossedFailedMigration` antes del save, sub-estado del arm como la marca de la zona, y con ella `lateWipeLaunch(armCrossedFailedMigration:)` da `.askAfterFailedMigration` también en reposo. Se va con `clearICloudCorpusWipeArm` y con `armICloudCorpusWipe` (la persona reconfirma: un kill a mitad de ESE borrado se reanuda). El runner la escribe en el `UserDefaults` que recibe (`wipeDefaults`, aislado en sus tests). Fuera de su alcance, medido: una ida que no pasa por `failedRollback` (`signInFailed`, `claimRefusedExistingAccount`) vuelve directa a `notStarted` y su arm se reanuda como siempre, y el panel DEBUG que borra el journal no la apunta. Residual: sin testigo del espejo tardío, o con la sonda en `.standDown`, nadie pregunta y el arm sigue congelado como antes — **y desde la marca, también tras «Reintentar», sin fin**: antes lo «desatascaba» terminar el borrado a ciegas, que era el bug. Solo lo retira llegar a la nube (`.retireInCloud`). Con la migración en reposo la renuncia caduca (`waiverLapses`) y el aviso pendiente también (`cancelledNoticeLapses`). La activación de Yala completo que acaba en `.cloud` cuenta igual (`completeFullActivation`). Retirar a mano con `clearICloudCorpusWipeArm` en un camino que lleve a la nube devuelve el silencio.

- **En la puerta privada del Welcome, un teléfono que no se deja leer NO tiene datos: tiene su propia pantalla (2026-10-12).** Ticket `private-gate-device-notice-has-no-forward-exit`, decisión de Jürgen «solo lo alcanzable». El detector del Welcome falla CERRADO (`checkHasWelcomeDeviceData`), y en la puerta eso enseñaba «Ya hay datos en este teléfono» con borrar o volver sin un dato detrás. La puerta lee ahora `ContentView.readWelcomeDeviceDataForTheGate` (`DeviceDataReading`: `none` · `present` · `unreadable`, regla pura `deviceDataReading(personal:groups:groupsKeptForThisPerson:)`) y `decide(…, deviceData:)` da `.deviceUnreadable`: «No pudimos revisar este teléfono» con «Reintentar» (vuelve a medir) y «Volver» (`leaveGate`), sin ningún borrado. El corpus de iCloud sigue ganando. **Solo la puerta**: el alert de «Es mi primera vez» y las puertas de organizador e invitado conservan el detector que falla cerrado, a propósito. Un `catch` del lector no escribe valor: lo no leído se queda `nil`. Seam `-uitest-private-gate-device-reading <present|unreadable>` (finge la lectura; el simulador nunca llega por sí solo). Residual: con un fetch que falla SIEMPRE, la rama privada queda cerrada (antes ofrecía borrar). Y «Activar Yala completo» no se añadió: la pantalla de datos del teléfono solo es alcanzable, inferido, desde un alta de grupos a medias (`groups-entry-left-half-done-reaches-the-private-gate-with-group-rows`).

- **El alcance del borrado del aviso del espejo tardío lo decide QUÉ borrado es: empezar uno se queda en lo personal, terminar uno usa el alcance con que se armó (2026-09-27).** Quien se lleva el testigo del espejo tardío —el Welcome privado sin iCloud o sin red, y «Activar Yala completo → privado» igual— sigue adelante: la validación se aplaza, no se tira. Su aviso borraba con `.handover` y días después «Empezar de cero» le purgaba los grupos (a los que se unió después de elegir privado, o los que la activación existía para conservar), con su sesión de Grupos y el sello. ⇒ todo borrado del aviso pasa por **un solo** `ContentView.performLateICloudWipe(finishingPendingWipe:)`, cuyo alcance es `ICloudWipeScope.lateNotice(_:sessionBornFromFullActivation:)`: `.startFresh` (el aviso con el corpus) es `.importedRows` para todas las sesiones; `.finishPending` («Terminar de borrar» del aviso a medias y la reanudación del arranque) es el alcance que ese borrado APUNTÓ al entrar. Seis cosas que no se tocan sin reabrirlo: **(1)** empezar es `.importedRows` porque el testigo solo lo dejan dos puertas y las dos garantizan que los grupos son de la persona: la del Welcome sigue a `startFreshPrivateOnboarding`, que solo arranca con el teléfono vacío —cuenta `SplitGroup`— o tras borrarlo con el handover; la de la activación existe para conservarlos. **Si aparece una tercera puerta que deje el testigo, revisa esa premisa**; **(2)** el apunte lo escribe el borrado, no las vistas: `performICloudCorpusWipe` llama a `StorageModePersistence.recordICloudCorpusWipeScope(scope)` antes de su primer `await` (solo con el arm puesto). Es un sub-estado del borrado pendiente (`cloudSync.icloudCorpusWipeScope`): sobrevive al paso a «a medias», se va cuando no queda ni arm ni «a medias», y un borrado nuevo lo sobrescribe **solo si llega a las filas**: `.zoneOnly` no deja nada que terminar, y apuntado encima de un «a medias» ajeno haría que ese se terminara solo con la zona. Qué borrado es lo decide `ICloudWipeScope.LateWipe.resolve`: termina quien lo dice y también cualquiera con «a medias» puesto (el «Terminar de borrar» del aviso con el corpus cuyo propio borrado quedó a medias sigue presentado como `.corpus`). Así el borrado a medias de la puerta del Welcome (`.leaveForLateNotice`) se sigue terminando con su `.handover` y sella el dominio de la persona anterior, y el del propio aviso no se lleva los grupos; **(3)** sin apunte (un arm de un build anterior) manda de dónde nació la sesión: `PrivateSessionMark.isBornFromFullActivation` ? `.importedRows` : `.handover` — el criterio de antes. La marca la escribe solo `completeFullActivation`, antes de encender el eje (kill-safe), vive y muere con el eje, y el borrado del Welcome la retira antes de armarse (`clearBornFromFullActivation`); **(4)** los `rawValue` de `ICloudWipeScope` son formato persistido: renombrar un case deja los apuntes viejos en el alcance de reserva; **(5)** con los grupos conservados, sus `TransactionItem` puenteadas se van con el resto: se pide `GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending()` y después `markPending()` —en ese orden, y es el mismo par en «Restaurar → Empezar desde cero» de la activación— (ver la entrada de las liquidaciones tras un borrado de filas); **(6)** tras el borrado las señales se RE-MIDEN siempre (`settleAfterLateICloudWipe`): el alcance ya no se puede releer ahí —sus marcas se retiran antes— y `hasExistingData` cuenta también los grupos. El copy no cambia: «tus registros, tus cuentas y tus presupuestos» ya describe `.importedRows`. Tickets `activation-private-gate-leaves-a-late-notice-that-purges-groups` y `late-notice-of-a-welcome-private-session-purges-groups-joined-later`.
  **Y el alcance se pierde con el arm (review adversarial del 2026-11-11, decisión 57 de la revisión 2.3).**
  `clearICloudCorpusWipeArm` y `disarmFailedICloudCorpusWipe` borran también `icloudCorpusWipeScope` si no hay «a
  medias», y `armICloudCorpusWipe` no lo vuelve a poner: un reintento tras un fallo sin daños rearma SIN alcance y
  cae en `.handover` (purga los grupos que el apunte conservaba). ⇒ quien termine un borrado YA armado (hoy, «Terminar
  de borrar y empezar de cero» de Ajustes: `LateICloudNotice.finishArmedWipe` / `.finishHalfwayWipe`) guarda el
  alcance al abrir y lo vuelve a apuntar al rearmar, y en el fallo sin daños NO retira el arm: ya estaba antes de que
  la persona llegara. Un texto que diga qué se lleva terminar pregunta el alcance con
  `LateICloudNotice.finishingPendingWipePurgesGroups`, la misma resolución que el borrado. Pin:
  `PendingICloudWipeCloudWiringTests` (`settingsFinish_keepsTheWipeAndItsScope`,
  `finishPurgesGroups_onlyWithTheHandoverScope`).

- **Los grupos que el aviso tardío conserva son de la persona que vuelve al onboarding, también si vuelve al Welcome (2026-10-06).** Ticket `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`, decisión A de Jürgen. Tras «Empezar de cero» del aviso (`.importedRows`), «Cancelar» en el paso 1 del onboarding lleva al Welcome, y el Welcome contaba esos grupos como datos de OTRA persona: «Es mi primera vez → privado» ofrecía el handover (grupos, sesión, sello). ⇒ el aviso deja `LateNoticeKeptGroupsMark` y el Welcome decide con `WelcomeKeptGroupsLogic`. Cinco cosas que no se tocan sin reabrirlo: **(1)** la marca la escribe `performLateICloudWipe` en la rama `!scope.purgesGroupsDomain`, detrás del corte del fallo y antes de que el llamador desarme (un kill reanuda y la reescribe), **atada al `sub` de la sesión de Grupos** de ese momento (o a «sin sesión»), y **solo la invalida OTRA cuenta abierta**: sin sesión sigue valiendo, porque el guard cross-cuenta del Welcome cierra la sesión que la propia persona acaba de abrir y una caducada también se va (lo cazó la review: atarla a «la misma sesión o nada» devolvía el handover); **(2)** muere al completarse el onboarding (la transición en `ContentView` y el barrido del arranque `retireIfOnboardingCompleted`), dentro de `DataWipeService.wipeLocalGroupsDomain` y en el borrado del cierre de sesión. Un escritor nuevo del dominio que purgue grupos sin pasar por `wipeLocalGroupsDomain` tiene que retirarla; **(3)** con la marca, **ningún borrado del Welcome purga los grupos ni retira la sesión**: el de «Encontramos datos» de la puerta privada pasa a `.importedRows`, y los dos del teléfono (`performDeviceCorpusWipe` y el del alert, `ShellDataAlertsModifier.performFreshStartWipe`) borran solo lo personal, sin resetear preferencias, sin subir antes los cambios de grupos y con la convergencia de lo puenteado; «Es mi primera vez» sin datos personales no levanta el alert ni hace las cuatro limpiezas de la persona anterior, y el portal del relanzamiento no arma el retiro de la sesión. Nombre y divisa: los borra el que BORRA (la puerta privada y el alert, como siempre), no el camino que no borra nada. Un borrado nuevo del Welcome consulta `WelcomeKeptGroupsLogic`; **(4)** **el guard cross-cuenta de la nube y el borrado del teléfono ya decidido (`.freshStartDeviceWipe`, que pregunta qué queda) siguen con el detector entero** (`hasLocalDataNow`); **(5)** el término del ESPEJO de las puertas de organizador e invitación no cambia: con el espejo puesto (lo normal tras el aviso) vuelven al neutro igual, y esa vuelta es un cierre de sesión que sube los grupos y los recupera al volver a entrar; su término de DATOS (`checkHasWelcomeDeviceData`) solo decide con el mount neutro. Lo fijan `WelcomeKeptGroupsTests` y `WelcomeLateNoticeKeptGroupsUITests` (seam `-uitest-late-notice-kept-groups` + seed `solo-grupos-tras-aviso`, que no deja nada personal, con el handover real como control).

- **`ubiquityIdentityToken` mide iCloud DRIVE, no CloudKit — y `.localNoMirror` adjunta el espejo igual, así que usarlo como gate de «¿me va a caer algo de iCloud encima?» falla ABIERTO (2026-09-10).** `SwiftDataConfiguration.isICloudAvailable()` es `FileManager.default.ubiquityIdentityToken != nil`, y es el predicado correcto para **la tabla de mounts** —para eso existe—. Lo que NO es, es una respuesta a «¿este Apple ID tiene datos en CloudKit que van a bajar a este dispositivo?»: con **iCloud Drive apagado y la sesión de iCloud viva**, el token es `nil` mientras CloudKit funciona perfectamente, y el mount que sale de ahí (`.localNoMirror`) **adjunta el mirror igual** porque no pasa `cloudKitDatabase:` y cae en `.automatic` (medido en la auditoría R1(c); está escrito en `PersonalStoreDecision.attachesCloudKitMirror`). ⇒ un gate escrito con ese token deja pasar exactamente a la población que pretende proteger. Costó el defecto más grave del paso 4 del rediseño de sesiones: la puerta de «Primera vez → privado» le decía a esa gente «no pude comprobar tu iCloud», la dejaba seguir, y el histórico le bajaba encima igual — **el bug que el ticket arreglaba, reintroducido por el predicado elegido para arreglarlo.** Las dos preguntas y sus dos testigos: «¿este arranque ESPEJA?» → `SwiftDataConfiguration.personalStoreMountedDecision.attachesCloudKitMirror`; «¿hay cuenta a la que preguntar?» → **el error de la propia llamada a CloudKit** (`CKError.notAuthenticated` / `.managedAccountRestricted`), que es la única fuente que no puede discrepar del canal que importa. **Corolario que costó una segunda vuelta:** `attachesCloudKitMirror` tampoco vale como pre-filtro en cualquier sitio — devuelve `false` para `.neutralNoMirror`, que es el mount de TODA instalación fresca, así que en la puerta del Welcome apagaba la validación en el 100 % de su población. Sirve donde la pregunta es sobre el espejo que YA está puesto (el aviso del espejo tardío), no donde el espejo llega en el arranque siguiente.

- **Un mount del store personal NOMBRA su contenedor: `.automatic` toma el PRIMERO de los entitlements, y en `Yala Dev` ese es el de producción (2026-10-25, card n5zw).** `Yala-Debug.entitlements` lista `iCloud.com.jurgenschmidt.yala` antes que `.dev`, y hasta ese día `.localNoMirror` (iCloud Drive apagado) montaba con `.automatic`: en `Yala Dev` el espejo saltaba al contenedor de producción, vaciaba la copia local y reimportaba de otro sitio. Las dos mediciones del QA guiado («con Drive apagado la app arranca vacía», 15 y 19-oct) fueron en `Yala Dev`, y de ahí salió una premisa falsa —«iOS vacía la copia al apagar Drive»— sobre la que se escribió un aviso. ⇒ **todo `ModelConfiguration` del store personal pasa `cloudKitDatabase:` explícito** (`.private(cloudKitContainerIdentifier)` o `.none`; lo fija `ICloudAccountWitnessWiringTests`), y **un QA de datos que se van o vuelven, hecho en `Yala Dev`, mide también el contenedor** antes de inferir nada sobre producción. Y la otra mitad: con Drive apagado HAY cuenta para CloudKit; la pregunta «¿hay cuenta?» la contesta `iCloudSyncService.hasICloudAccount` (token **o** `CKContainer.accountStatus() == .available`), no el token.

- **El testigo del mount MIENTE en los hosts de test, y por eso `attachesCloudKitMirror` necesita un seam en cualquier gate que lo consulte (2026-09-11).** `SwiftDataConfiguration.personalConfiguration` sale por su rama `YalaModel-UITest` —`cloudKitDatabase: .none`, o sea que ese store NO espeja— **antes** de llamar a `capturePersonalStoreMountedDecisionOnce`, así que `personalStoreMountedDecision` se queda en el default de su DECLARACIÓN, que es `.iCloudMirror`. El eje ancho da `true` en toda corrida de XCUITest, y el estrecho también. La consecuencia ya estaba escrita para el otro lado (`UITestEphemeralDefaults.applySecondarySession`: «`capturePersonalStoreMountedDecisionOnce` tampoco corre»); lo que faltaba era el corolario para quien LEE el testigo. Costó el hallazgo más caro de la mitad 2 del paso 5: la puerta de «Vengo por un grupo» volvía SIEMPRE al neutro bajo test, `.proceed` era inalcanzable, un XCUITest de control se caía, y **cada corrida armaba un boot-wipe real** cuya key (`cloudSync.signOutWipeArmed`) sobrevive a `-uitest-reset` y a `DataWipeService` — así que el siguiente arranque MANUAL del simulador, donde el ejecutor sí corre, borraba el store. ⇒ **un gate nuevo que lea el mount declara su seam, con el default en la VERDAD del host de test (`false`) y no en una inversión**, y el hook solo lo enciende quien quiera recorrer la otra rama. **Y «hosts de test» es literal: el de UNIT también miente, por la misma razón y sin `-uitest` de por medio** (medido el 2026-09-11 en la puerta del invitado, `GroupInviteNeutralGateLogic`). Bajo `YalaTests` nadie monta el store de producción, así que `personalStoreMountedDecision` se queda igualmente en `.iCloudMirror` y **el eje ancho vale `true` en toda celda** — el gate nuevo disparaba en las 12 celdas de dos suites que no tenían nada que ver con él (`GroupInviteSheetAlwaysShownTests`, `GroupJoinReconcilerTests`), y sus rojos NO señalaban al gate: decían que la hoja del invitado no se presentaba. El seam de `isUITesting` no las cubre, porque `isRunningTests` es otra cosa. ⇒ **el provider del mount se INYECTA en el `makeEnv` de toda suite que ejercite un camino que lo lea**, con `false`, que es la verdad de un dispositivo sin espejo; exentar el host de unit dentro del seam sería peor —cegaría a los tests que sí quieren medir la rama del espejo—. Y una trampa aparte, medida el mismo día: **una purga del arm en `applyUITestHooksEarly` NO sirve** — el ejecutor corre en `PersonalContainerHost.makeContainer()`, que se construye antes, y bajo `-uitest` está apagado de todos modos; la única red real es no armar.

- **Una salida que borra lo local con el espejo montado borra ARCHIVOS antes del mount, nunca FILAS, y solo después de confirmar el export contra el historial (paso 9 del rediseño de sesiones, 2026-09-11).** Borrar filas con `NSPersistentCloudKitContainer` montado deja los deletes en la History y el espejo los exporta: vaciaría el iCloud de la persona en todos sus dispositivos. Por eso los cierres de la sesión privada (C, D) y de la solo-grupos (F) usan el mismo boot-wipe que la nube (`armSignOutWipe` → `SwiftDataConfiguration.performSignOutWipeIfArmed`) y relanzan: el swap sin relanzar no admite mounts con espejo. iOS no expone «export pendiente», así que el testigo es propio: cambios LOCALES del store personal en el historial de SwiftData —sin el autor `NSCloudKitMirroringDelegate…`, que es lo que BAJÓ— posteriores al `startDate` del último evento de export con éxito (`iCloudSyncService.confirmedExportStart`, monótono, invalidado por cambio de cuenta, de reloj y `.notAuthenticated`). Tres cosas que parecen simplificables y no lo son: **(1)** el ancla es el INICIO del export y no su fin, porque un cambio guardado mientras un export corría puede no haber viajado en él; **(2)** sin ancla no hay número honesto, así que el contador devuelve «desconocido» si hay escrituras locales y el aviso lo dice con esas palabras en vez de inventar una cifra; **(3)** el último recuento va PEGADO al arm, sin ningún `await` entre medias, porque cualquier suspensión deja entrar un save que el borrado se llevaría sin haberlo contado. Lo que el simulador no puede probar —que el espejo firme sus importaciones con ese prefijo y que emita el evento de export tras un save— es el primer punto del device-QA de `session-exits-one-verb-per-session`.

- **Lo que espera en el App Group no está en el historial: el cierre privado lo materializa ANTES de contar, y con el borrado armado nadie lo drena (2026-09-26).** → checklist `cierre-sin-perder-lo-pendiente`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §7.

- **Lo que la app escribe sola no es un cambio de la persona para el cierre privado (2026-11-19).** El ancla del export
  sobrevive al borrado, así que en un iPhone que ya usó iCloud todo lo de una cuenta nueva queda detrás de ella: categorías,
  subcategorías y avisos de serie (80 objetos medidos) y un año de tipos de cambio. Contado, el cierre enseñaba «Cambios
  por subir: 893» en una cuenta vacía. `PersonalExportPendingCounter` no cuenta `ExchangeRate` (`rebuildableEntityNames`)
  ni las altas de serie que nadie tocó (`untouchedAppDefaults`), y una actualización solo de `appMaintainedAttributes`
  (hoy `Subcategory.systemRoleRaw`, que escribe el arranque) no es tocar. ⇒ **un sembrado o una reparación nueva que
  escriba en el store personal en cada alta o arranque entra en esas listas**, o vuelve a inflar el contador; un borrado
  cuenta siempre. Pin: `CerrarSesionCuentaVaciaTests`.
  **Y lo que la app repara tras importar de iCloud tampoco (lote L07, 2-dic-2026).** Medido en el iPhone 14 con una
  instalación nueva sobre un iCloud con datos: 679 «pendientes» y ninguno de la persona (copias `tagIDs` reconstruidas,
  `Tag.id` reparados, avisos de serie deduplicados, el borrador de un pago programado y su anotación en la cuenta), y la
  puerta de Grupos del Welcome esperaba el export y avisaba de «cambios que se perderán». Ahora no cuentan: las copias CSV y
  los ids que solo repara la app (`appMaintainedAttributes`), el lado «muchos» de un uno-a-muchos, leído del esquema
  (`oneToManyInverseSides`; un muchos-a-muchos como `TransactionItem.tags` sí cuenta), lo que guarda una deduplicación
  firmada con `PrivateSignOutExportGateLogic.appMaintenanceAuthor` (y el alta de lo que borró) y el borrador de un pago
  programado que nadie tocó. ⇒ **una deduplicación nueva que borre en el store personal firma su guardado con ese autor**
  (hoy `NotificationService.deduplicateNotifications` y `CategoryDeduplicationService.runDedupIfQuiescent`), y **una copia
  CSV nueva entra en `appMaintainedAttributes`**; sin firma, un borrado suyo y uno de la persona son iguales en el
  historial. El autor solo lo lee el contador: el espejo y los dos motores miran otros. El almacén vive en el App Group y
  sobrevive a desinstalar la app: para medir una instalación limpia, reabre antes Yala para que corra el borrado armado.
  Pin: `YalaTests/PrimerUsoSinTropiezos/InstalacionNuevaSinCambiosFalsosTests`.

- **`CKDatabase.modifyRecordZones` solo LANZA por un fallo de la operación entera: los fallos por ZONA llegan dentro del tuple, en silencio (2026-09-10).** La firma async devuelve `(saveResults:, deleteResults:)`, dos diccionarios de `Result`, y descartarlos con `_ = try await …` convierte un `zoneBusy`, un `quotaExceeded` o una red que se cae a medio batch en un **éxito reportado**. En el borrado del corpus personal eso era: se retiraba el arm, nadie reintentaba, y en el camino que además vacía el store local la persona se quedaba **sin sus datos locales Y con el corpus viejo entero en iCloud** — la peor combinación posible. Es la misma familia que el `recordZoneChanges` de al lado, que devuelve `modificationResultsByID: [CKRecord.ID: Result<…>]` y sí hay que desempaquetar. ⇒ **toda API de CloudKit que devuelva `Result` por elemento se recorre; `try` no cubre lo parcial.** Y al clasificar el fallo, `String(describing: type(of: error))` colapsa todo a `"CKError"`: usa `error.code.rawValue`, que no lleva PII y es lo único que distingue una cuota agotada de una red caída en el canario.

- **Un campo Codable NUEVO y no opcional en el snapshot del App Group apaga TODOS los widgets, y el DTO está DUPLICADO en dos targets (2026-09-09).** `WidgetDataSnapshot` viaja de la app al widget por `UserDefaults(suiteName:)` + `JSONEncoder`, y se lee con `JSONDecoder().decode(WidgetDataSnapshot.self, …)` — **struct entera y sin versionado**. Una clave nueva que falte en el payload ya escrito lanza `keyNotFound`, `loadSnapshot()` devuelve nil y **todos** los widgets de la pantalla de inicio se quedan en cero hasta que el usuario abra la app; en un widget eso pueden ser horas. Y no es un fallo del campo: si la clave cuelga de `thisMonthSummary` —que tampoco es opcional— **revienta el snapshot entero**. ⇒ **todo campo nuevo va `Bool?`/`T?` y se lee con `?? valor`**, con el precedente del propio fichero (`periodBalance`, `sessionSeal`, `WidgetScheduledPayment.isVariableAmount`, los tres con «Optional for backwards compatibility with old cache format»). **Y hay que declararlo en los DOS lados**: `Yala/Services/WidgetDataCache.swift` (escribe) y `YalaWidgets/Services/WidgetDataService.swift` (lee) son structs distintas que decodifican el mismo payload; ponerlo opcional solo en el lector deja al otro roto — que es como se descubrió. **Lo cazó un test que existía para otra cosa**: un caso escrito para el sello de identidad de sesión, que decodifica un JSON con «la forma exacta que hay hoy en los discos». Ese sello se retiró el 2026-09-13 con la sesión de visita y el caso **se mudó** en vez de irse con él — hoy vive en `WidgetSnapshotLegacyDecodeTests`. Al añadir un campo, extiéndelo ahí — el caso original llevaba `"transactions":[]`, así que no ejercitaba `WidgetTransaction`. **Aviso de cobertura, medido:** ese test resuelve a la struct de la APP, porque el target `YalaTests` sincroniza `YalaTests` y compila `Yala`, **no `YalaWidgets`** (`project.pbxproj`, `fileSystemSynchronizedGroups`). La copia del lector no la cubre ningún test de decodificación: lo único que impide quitarle el `?` es un source-scan, y por eso ese scan tiene que nombrar cada campo.

- **«ARCHIVOS, nunca FILAS» es una regla sobre el ESPEJO, y el store de Grupos tiene otro camino de salida: su DRAIN. Ahí lo que blinda un borrado local es el AUTOR del `save()` (2026-09-11).** La regla de arriba prescribe borrar archivos antes del mount porque con `NSPersistentCloudKitContainer` montado los deletes de filas quedan en la History y el espejo los exporta. El store de Grupos monta `cloudKitDatabase: .none` —no hay espejo— y su único camino de export es el drain, que traduce el SwiftData History a filas de `GroupSyncOutbox`. ⇒ para él la forma correcta no es el boot-wipe (que además exigiría relanzar, y el desasociar de Ajustes es in-session) sino **firmar la transacción con `GroupsSyncClient.outboxSaveAuthor`**: `performDrain` descarta por autor ANTES de traducir, así que esos deletes dejan de ser traducibles mire el drain el History desde donde lo mire. Vive DENTRO de `DataWipeService.deleteLocalGroupsRows`, que por eso hace SIEMPRE el `save()` y ofrece `alsoDeleting` para lo que el llamador quiera meter en la misma transacción: con el autor restaurado antes de un save ajeno la firma no serviría de nada, y un tercer camino que borre estas filas tiene que nacer firmado sin acordarse. **Lo que NO vale es apoyarse en que el canal esté cortado**: cortar el canal protege ESTE proceso, no el siguiente — el History sobrevive al relanzamiento, y hasta este ticket lo único que cerraba el agujero era un efecto colateral del orden dentro de `syncCycleOnce` (el drain corre antes del pull ⇒ `backendGroupZoneIDs` vacío ⇒ no emite), que se reabría con que ese primer drain lanzara. **Y tres cosas que se probaron y NO ayudan, medidas** (ticket `detach-history-replay-can-tombstone-groups-on-next-launch`): (1) conservar el ancla del drain en vez de borrar el cursor **no protege esos deletes** —son posteriores al ancla, así que `fetchHistory($0.token > token)` los devuelve igual— y clava `lastDrainedTxAt`, uno de los cuatro suelos del corte de purga del History, sin canal que lo avance; (2) el re-barrido completo del History **con las filas ya borradas no emite nada**, porque el `case` de insert/update no resuelve ninguna fila viva por `PersistentIdentifier` — el daño de re-emitir upserts con HLC nuevos es del par «cursor borrado + filas VIVAS»; (3) por eso el par de una frontera de CUENTA sigue siendo «filas borradas + cursor borrado», sin excepción a la regla del reset del cursor. Pinneado por `YalaTests/CloudSync/GroupsDetachHistoryReplayTests` (5 casos, tres mutantes verificados: quitar la firma deja 2 en rojo, quitar el borrado del cursor o el del outbox deja 1 cada uno). **Y ese par NO es atómico, aunque esta regla lo dijo hasta el 2026-10-01** (ticket `groups-purge-save-crosses-two-stores-without-atomicity`): un `save()` de un `ModelContext` con varias `ModelConfiguration` comitea STORE A STORE. Medido con tres stores on-disk y uno en `allowsSave: false`: el `save()` lanza y los otros dos quedan escritos — con el de Grupos cerrado sale justo «cursor borrado + filas vivas». ⇒ `deleteLocalGroupsRows` hace **primero todas las lecturas** (un `fetch` que lanza sigue sin escribir nada) y **después un `save()` por tramo en orden**: outbox → `GroupBridgePreference` → filas de Grupos → cursor. Tres razones, y cada una es un hallazgo de la review: el cursor no puede irse antes que las filas; las filas son el TESTIGO con el que los reintentos de «Empiezo de cero» saben que falta borrar (`ContentView.checkHasExistingData` cuenta `SplitGroup`, así que con ellas fuera y otro tramo a medias nadie vuelve a escribir el sello) y por eso van lo más tarde posible; y el outbox va primero porque el Merkle de Grupos SALTA los grupos con dead-letters (guard [R7]). El único corte con las filas fuera es «cursor vivo» sin outbox, en el desasociar: local y con salida (su reintento, y el Merkle al volver a entrar: grupo vacío en local ⇒ `.diverged` ⇒ cursor a 0 y re-pull — inferido del código, no medido en device). **Si añades un borrado que cruce stores, no lo metas en un `save()` y lo llames transacción: elige el orden.** `alsoDeleting` DEVUELVE las filas, no las borra, para que su lectura vaya en la fase de lecturas. Y para inyectar el fallo en un test, `allowsSave: false`: un lock exclusivo de SQLite desde otra conexión cuelga a Core Data, que espera sin tope. **Y prueba varios contenedores, no uno**: el orden en que Core Data comitea los stores de un `save()` cruzado cambia entre contenedores, y con un solo intento el mutante del `save()` único salía verde (el par peligroso salió en 6 de 20). Lo fija `GroupsPurgeCrossStoreOrderTests`.

- **Un token que no llega NO es una sesión caducada: pregúntale al SDK si la conserva (2026-09-15).** → checklist `token-nil-no-es-sesion-caducada`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §8.

- **El canal personal separa lo mismo desde el 2026-09-16, y cada sitio decide por su cuenta** → checklist `token-nil-no-es-sesion-caducada`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §9.

- **La puerta para volver a entrar en la nube es UNA, y el aviso del cierre la nombra (2026-09-25).** Ticket
  `cloud-session-expiry-with-only-group-changes-has-no-sign-in-door`. El cierre en la nube que bloquea por sesión caducada
  enseña `.cloudSessionExpired` («abre Dónde viven tus datos y toca Iniciar sesión»), y esa puerta es la tarjeta de
  sincronización (`SyncSignInBannerLogic`, `CloudMigrationController.signInToResumeSync`). Cuatro cosas que no se tocan sin
  reabrirlo:
  (1) **la tarjeta cuenta las DOS colas** (personal y `GroupSyncOutbox` vivas) y sale con el motor en `.stoppedUntilSignIn`
  **o en `.idleSignedOut` sin sesión** — el segundo es el caso principal: tras relanzar con la sesión borrada por el SDK el
  motor arranca así (`start()`), y la primera versión lo dejaba sin puerta (tres lentes de la review). Si añades un texto
  que mande a esa puerta, comprueba en qué estados del motor sale;
  (2) **con la sesión guardada, la puerta prueba con un ciclo antes de firmar**: `accessToken()` devuelve el JWT que el
  servidor acaba de rechazar, y el atajo «hay token ⇒ despierta» era un botón que no entraba;
  (3) **la firma se ata al dueño del motor** (`CloudSyncRuntime.ownerUserID`) y, sin dueño en memoria, al sello del claim
  —el gate de `start()`—; con otra cuenta la sesión se cierra por `closeSessionIfOpened` (el único `signOut` del controller)
  y no se reanuda. El proveedor sale del faro cuando su hash es el del dueño: `storedProvider()` lo reescribe cualquier
  firma. **El ciclo del motor aplica la misma guarda** (`sessionBelongsToAnotherAccount`, paso 1.5 de `performCycle`) y
  `handleBecameActive` no reanuda con otra cuenta; **las entradas directas de Grupos, desde el 2026-09-28, por el dueño de
  cada fila** (regla «El outbox de Grupos tiene DUEÑO por fila»);
  (4) **el cierre para el motor al bloquear** (`CloudSyncRuntime.stopUntilSignIn`, solo desde `.running`): la cadencia
  puede tardar un minuto en chocar con el mismo 401. Las celdas privadas siguen con `.sessionExpired` y su texto sin sitio
  (`private-signout-groups-session-expiry-does-not-say-where-to-sign-in`).

- **Que `signOut()` volviera no dice que la sesión se fuera: pregúntale a su valor de retorno (2026-09-26).** Ticket
  `detach-does-not-verify-the-cloud-session-actually-closed`. Medido en supabase-swift 2.50.0
  (`SupabaseSignOutContractTests`): `signOut(scope: .local)` borra la sesión ANTES de la red, así que sin red LANZA con la
  sesión ya fuera; el borrado del llavero traga su error, así que con el llavero negándose NO lanza y la sesión sigue; y un
  refresco del token en vuelo la repone al terminar. Cuatro cosas que no se tocan sin reabrirlo:
  (1) **el testigo es el retorno de `CloudAuthService.signOut()`** (`@discardableResult -> Bool`), que relee el llavero con
  `sessionIsGone`: viva si el SDK la ve, si el llavero no se deja leer o si guarda algo que decodifica como sesión. Ni
  `currentSession` a secas (convierte un fallo de LECTURA en `nil`: fallaría abierto justo cuando el borrado tampoco entró)
  ni `hasSession` (lleva el seam `-uitest-fake-cloud-session`: bloquearía todo XCUITest que lo use);
  (2) **un camino que escribe algo irreversible detrás lo comprueba antes de su punto de no retorno**. El desasociar se
  para en `.blocked(.sessionNotClosed)` sin escribir nada del dominio Grupos. **Desde el 2026-09-26 también los cierres**
  (ticket `sign-out-exits-do-not-verify-the-cloud-session-closed`): los cuatro voluntarios se paran ANTES del arm en
  `.blocked(.signOutSessionSurvived)` —motivo propio: Ajustes silencia `.sessionNotClosed` y el genérico habla de cambios
  sin subir—, y los dos tras borrar la cuenta no se paran (la cuenta ya no existe) sino que arman el retiro durable
  (`CloudSessionRetirement.arm`). **Y el borrado del arranque purga el llavero entero** (`retireForSignOutWipe`, tras el
  guard S3, verificado con `isEmpty()` porque el swap sin relanzar corre con el SDK vivo): cubre el refresco que aterriza
  DESPUÉS de la comprobación cuando hay relanzamiento; en el swap sin relanzar, uno que aterrice después de esa relectura
  no lo ve nadie (el mismo mecanismo que `detach-postcondition-misses-a-token-refresh-that-lands-after-it`). Se lleva los pares de SIWA y
  Google, como «Empezar desde cero». **Un cierre nuevo que arme el borrado comprueba el `signOut()` antes del arm y se
  añade a los `arguments:` de `SignOutChecksTheSessionBeforeArmingTests`**: el scan enumera las firmas, no las descubre.
  Y **todo lector que enseñe el motivo** necesita su rama: la puerta de Grupos del Welcome tiene un `case .blocked:` final
  que no es exhaustivo y le decía «faltan cambios de tus grupos por subir». El borrado solo-grupos no purga: solo lo arma
  el cierre tras borrar la cuenta solo-grupos, que ya arma el retiro;
  (3) **el perfil capturado y el proveedor se borran SOLO con la sesión ida**: borrados antes, el registrador de Grupos del
  arranque reescribía la asociación sin nombre, también en el iCloud-KV;
  (4) **un refresco que aterriza DESPUÉS de la lectura no lo ve el gesto** (`detach-postcondition-misses-a-token-refresh-that-lands-after-it`).
  En los cierres lo recoge la purga del borrado del arranque; en el desasociar, que no relanza, sigue abierto.

- **Tras un borrado de filas que conserva los grupos (`.importedRows`), las patas de las liquidaciones vuelven por la CONVERGENCIA, no por el retome de `GroupsPendingBridgeIntent` (2026-09-27).** El borrado se lleva toda `TransactionItem`, también las de `splitSettlementID`, y la convergencia de gastos no re-puentea liquidaciones (en el restaurar borraría las reales que vuelven). Sin reponerlas, la cuenta de grupos contaba lo prestado sin descontar lo cobrado o pagado. ⇒ los dos borrados de iCloud que conservan los grupos —el aviso tardío y «Restaurar → Empezar desde cero» de la activación— piden `GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending()` y luego `markPending()`, y `GroupsBridgeRestoreConvergence.convergeIfPending` re-puentea las confirmadas (`reBridgeSettlementLegs`). Cuatro cosas que no se tocan sin reabrirlo: **(1)** por la convergencia y no armando la intención durable, porque el retome del arranque NO espera a la sesión privada: en «Empezar desde cero» la sesión sigue en solo-grupos hasta `completeFullActivation`, y tras un corte antes de ella el bridge crearía la pata virtual sin el borrador de «¿de qué cuenta?» y la daría por atendida — para siempre. La convergencia corre detrás de su guard de `hasPrivateSession`; **(2)** solo las que se quedaron **sin ninguna pata** (`GroupsBridgeRestoreConvergenceLogic.settlementsToReBridge`). Un guard «sin pata real» NO basta, y fue el primer diseño: aprobar el borrador de una liquidación crea la transacción real **sin `splitSettlementID`** (`DraftService`, D7), así que una liquidación re-puenteada por el sync y aprobada entre el borrado y la convergencia solo enseña su pata virtual; re-puentearla sacaría otro borrador del mismo pago y, aprobado, contaría doble. Consecuencia aceptada: una liquidación re-puenteada en solo-grupos en esa ventana se queda con esa forma (pata virtual sin borrador), como cualquier otra puenteada en solo-grupos antes de activar; **(3)** la petición de liquidaciones se escribe ANTES de `markPending()`, `clear` retira las dos y el relevo de persona también (`removeGroupsDomainPreferenceKeys`): un corte entre ellas la deja dormida e inocua gracias a (2), al revés la convergencia correría sin ellas; **(4)** lo no atendido (member propio sin resolver) va a la intención durable con canal `.backend`, igual que los gastos. Ticket `activation-start-fresh-drops-group-settlement-legs`. **Desde el 2026-12-14 (card YAL-3, opción B de Jürgen)** la deduplicación de patas virtuales de la convergencia se queda la MÁS NUEVA, la misma regla que la limpieza de cada sincronización (`GroupBridgeLeftoverLogic.settlementPlan`, que corre en todos los dispositivos): con reglas distintas, dos teléfonos borraban cada uno la que el otro conservaba. Y con la entera de un restaurar (`GroupsWholeConvergenceOrigin`) el re-puente de liquidaciones espera a ver el import en el proceso (`GroupsBridgeRestoreConvergence.restoreImportSeen`, techo 24 h): la espera del store listo abre también por el escape del store vacío, que es un restaurar lento.

- **«Vaciar datos» de Ajustes es el TERCER borrado que conserva los grupos, y pide lo mismo (2026-09-27).** Borra por `DataWipeService.wipePersonalDataKeepingGroups`, que pide `markSettlementLegsPending()` y `markPending()` y luego llama a `wipeAllUserData`. Cuatro cosas que no se tocan sin reabrirlo: **(1)** las peticiones van **ANTES** del borrado, no después: `wipeAllUserData` guarda por pasos, y uno que lanza —o un kill— después de borrar las transacciones dejaba los gastos de grupo fuera de lo personal sin nadie que los pidiera; pedir de más es inocuo porque la convergencia es idempotente sobre filas intactas (real preservada, virtual rehecha, liquidaciones solo sin ninguna pata); **(2)** en los DOS aterrizajes: con sesión privada vuelven EN LA MISMA SESIÓN desde el 2026-11-06 (`AppBootstrapper.convergeGroupsBridgeInSession`, con los gates del arranque; la llaman el aterrizaje en el Panel, «Empezar de cero» al volver de «Solo grupos», el receptor remoto con `skipOnboarding` y, desde el 2026-12-01, el final de «Activar Yala completo» en sus cuatro planes, y sube `dataVersion` al converger; si el store no está listo, el arranque siguiente, como antes — ticket `wipe-data-group-rows-return-only-on-the-next-cold-launch`); en solo-grupos la petición queda dormida hasta activar Yala completo y entonces vuelven SIN la pregunta del historial (el caso ya abierto en `activation-discard-loses-the-group-history-question`), que es mejor que no volver nunca; **(3)** la convergencia **salta las liquidaciones de un grupo oculto** (`isHiddenForAll`, borrado o retirado): `bridgeSettlement` no lo mira, a diferencia de `bridgeExpense`, y re-puentearla dejaba la pata de la liquidación sin la del gasto que la compensaba — una deuda fantasma. Afecta también a los dos borrados de iCloud; **(4)** `wipeAllUserData` retira en cualquier alcance el libro de conservados al desasociar (`GroupsDetachedBridgeLedger`), porque se lleva los movimientos que afirma y sin eso la convergencia daba esos gastos por atendidos sin crear nada. NO va en `removeRowDerivedKeys`: esa lista corre también en el borrado del arranque tras cerrar sesión, cuyas filas pueden volver del espejo, y allí decide ese camino. Ticket `wipe-data-keeps-groups-but-drops-their-bridged-rows`.
- **El dispositivo que RECIBE la señal de «Vaciar datos» pide la convergencia SOLO si su borrado se lleva lo que el origen ya repuso (2026-09-27).** → checklist `borrados-que-conservan-grupos`. Texto entero en `.claude/rules/archivo/swiftdata-cloudkit.md` §10.
- **El eje de la señal de «Vaciar datos» lee el modo O el espejo montado, y el espejo por su seam (2026-12-14, card YAL-2).** `DestructiveScopeLogic.wipeSignalsAppleIDDevices` (y el receptor, que delega) es `confirmedPrivateSession && (storageMode == .icloud || mount espeja)`: en la ida a la nube hasta el relanzamiento y en la vuelta a iCloud tras montar el espejo la sesión es privada y sus filas las del Apple ID, y con el eje solo por el modo la detección consumía la señal sin obedecerla, para siempre. Un O, nunca el mount solo (`.neutralNoMirror` es `false` en toda instalación fresca). Los siete llamadores leen el espejo con `RemoteWipeMirrorWitness.mountAttachesMirror()`, que en un host de test devuelve `false` salvo `override`: el testigo del mount miente ahí (regla de abajo). Un llamador nuevo del eje pasa por ese testigo. Tickets `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal` y `remote-wipe-signal-is-burned-even-when-the-session-ignores-it`.
- **Aprobar el borrador de una liquidación deja una MARCA: un borrador aprobado NUEVO, enlazado a la transacción real (2026-09-27).** La transacción real sigue sin `splitSettlementID` (D7: el bridge la borraría al re-puentear), y hasta ese día aprobar borraba el borrador sin dejar nada: un re-puente posterior (convergencia, retome, y **cualquier upsert remoto de la liquidación**, porque `GroupsSyncClient.applySettlement` la re-puentea siempre) volvía a preguntar por un pago ya registrado y, aprobado, el banco lo contaba doble. Ahora `DraftService.approveDraft` (las dos ramas `groupSettlement`, la normal y la opt-in) inserta en el MISMO guardado que la transacción un `InboxDraft` `.approved` con su `splitSettlementID` y `approvedTransaction`, y borra el pendiente; `bridgeSettlement` lo lee con `GroupSettlementDraftResolutionLogic`. Nueve cosas que no se tocan sin reabrirlo (la primera versión cayó en parte en la review de tres lentes): **(1)** **la marca es un registro NUEVO, no el pendiente pasado a `.approved`**: el pendiente nació con la pata virtual, un receptor tardío que importó la virtual lo importó con él, y su borrado llegaría después y se llevaría la marca. El nuevo corre la suerte de la transacción real: si un receptor se lleva la real y la marca, volver a preguntar es lo correcto; **(2)** **no es un campo nuevo en `TransactionItem`** porque un campo nuevo del contenedor personal exige desplegar su schema a Production (sin eso, producción rechaza los registros) y una columna en el backend para el modo nube: el borrador aprobado es el mecanismo que el Inbox ya tiene y viaja por los dos canales (`status_raw`, `split_settlement_id` y `approved_transaction_ref` se emiten y se aplican); **(3)** `bridgeSettlement` **solo sustituye los borradores PENDIENTES que creó él** (`isReplacedOnReBridge`): los opt-in se preservaban ya, y los resueltos son la decisión de la persona. Con un `.approved` rehace la pata virtual y nada más —ni borrador ni pata real enlazada del Caso C aunque el formulario traiga cuenta—; con un `.rejected` no pregunta otra vez, pero la pata real con una cuenta elegida ahora sí se crea; el aprobado gana. **Preservar el rechazo no es opcional**: como todo upsert remoto re-puentea, sin eso cualquier cambio de la otra persona deshacía el rechazo; **(4)** **la marca cuenta por su ESTADO, no por su transacción enlazada**, en el re-puente y al aprobar: CloudKit puede traer la marca antes que su transacción, y exigir `approvedTransaction` al aprobar creaba justo la segunda transacción que esto evita. Aprobar un pendiente de una liquidación con marca lanza `DraftServiceError.groupSettlementAlreadyRegistered` (con texto al usuario) y NO borra el pendiente, porque la hoja que lo muestra sigue montada; **(5)** **la poda en frío** `GroupTransactionBridge.pruneSettlementDraftsAlreadyResolved`, en `AppBootstrapper.retryPendingBridges` detrás de todo lo que re-puentea el arranque (la convergencia y `takeOverIfOverdue`) y de sus gates, retira los pendientes que otro dispositivo creó antes de ver lo resuelto (un receptor tardío CON grupos que converge sin tener la marca, un segundo dispositivo que puentea el mismo id); **(6)** **la marca viva (con su transacción) no se borra ni vuelve a pendientes desde el Inbox** (`isLiveSettlementApprovalMark`; `deleteDraft` lanza, `bulkDelete` y los dos «devolver a pendientes» la saltan): «Eliminar» en Archivados se llevaba la protección, y «Devolver a pendientes» la convertía en un pendiente que se aprobaba otra vez. Sin transacción vuelve a ser un aprobado más: tocarla la re-aprueba, el camino nativo del Inbox; **(7)** **el borrador de una liquidación se puede rechazar y borrar** (`DraftSourceType.blocksInboxDismissal`, solo `.groupExpense` bloquea); `isFromGroup` NO se tocó porque decide el ruteo del aprobar en lote. Borrado no deja rastro y un re-puente vuelve a preguntar, sin riesgo de dinero doble; **(8)** **el rechazado sin cuenta SALE en Archivados** (`InboxDraft.isShownInArchive`): el filtro pedía `cachedAccountName` y un borrador de liquidación se rechaza sin cuenta, así que el rechazo quedaba invisible y, con (3), irreversible. Su fila solo lee valores guardados; **(9)** la guarda «solo sin ninguna pata» de la convergencia NO se relaja: protege la pata real enlazada. Residuales: las liquidaciones aprobadas antes del cambio no tienen marca (su borrador ya se puede rechazar); **una versión anterior de la app no solo no deja marca: su re-puente borra las ajenas** (borraba todo borrador no opt-in) y el borrado viaja; el rechazo sí cambia el registro pendiente, así que un receptor tardío que lo importó se lo lleva y la liquidación vuelve a preguntar (sin dinero en juego); si la persona borra la transacción real, el re-puente ya no pregunta y se re-aprueba desde la marca en Archivados; al soltar la cuenta de grupos conservando, la marca pasa a `.manual` y al libro de conservados como cualquier borrador de grupo (ticket `groups-reassociation-does-not-restore-the-bridge-link`); y si otra persona edita el importe de una liquidación ya aprobada, la pata virtual cambia y la transacción real no (ticket `settlement-amount-edited-after-approval-leaves-the-bank-stale`). Ticket `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`.
- **Si cambia el importe de una liquidación ya aprobada, el Inbox AVISA, y el aviso no se enlaza a la transacción (2026-10-05).** Ticket `settlement-amount-edited-after-approval-leaves-the-bank-stale`, decisión A de Jürgen. El aviso es un `InboxDraft` `.groupSettlement` pendiente con `originReasonKey` propio (`isSettlementAmountChangeNotice`); «Ajustar» (`DraftService.applySettlementAmountChange`) pone la transacción real y la marca en el importe nuevo, «Dejar» lo rechaza. Cinco cosas que no se tocan sin reabrirlo: **(1)** **`InboxDraft.approvedTransaction` es UNO A UNO con `TransactionItem.approvedDraft`**: apuntar un segundo borrador a la misma transacción le anula el enlace al primero. La primera versión enlazaba el aviso y le quitaba la transacción a la marca: la marca dejaba de proteger, se podía re-aprobar y el banco contaba doble (lo cazaron las tres lentes). La transacción se resuelve SIEMPRE por la marca viva (`GroupTransactionBridge.amountChangeTarget`); **ningún borrador nuevo se enlaza a una transacción que ya tiene borrador**; **(2)** la referencia es el importe de la MARCA, no el de la transacción (la persona puede editarla a mano sin que eso avise); el rechazado con el importe de hoy es la decisión; **(3)** todo lo que lee la marca o sustituye pendientes deja fuera los avisos, y `computeFreezePlan` los BORRA: convertidos a manual tienen cuenta, importe y subcategoría, y aprobarlos crearía otra transacción; **(4)** no se aprueban deslizando ni en lote (`requiresApprovalForm`) ni se borran desde el Inbox; **(5)** sin aviso con dos marcas vivas, otra divisa, la transacción ya en el importe nuevo o la liquidación en sentido contrario. Lo fijan `SettlementAmountChangeNoticeTests` y `SettlementAmountChangeNoticeUITests`.
- **El receptor tardío de «Vaciar datos» se lleva solo lo que existía al vaciar: corta por la hora de la señal (2026-09-28).** Hasta ese día `wipeLocallyForRemoteWipeSignal` borraba todo, y si procesaba la señal tarde se llevaba lo que el origen había apuntado después de vaciar; el borrado viajaba por el espejo al origen. Ahora `wipeAllUserData(remoteWipeCut:)` borra lo que elige `DataWipeService.rowsToWipe` con `RemoteWipeCutLogic`. Siete cosas que no se tocan sin reabrirlo (la primera versión cayó en parte en la review de tres lentes): **(1)** **lo fechado, por `createdAt ≤ señal`** (el mismo instante cuenta como anterior); `MerchantMemory` por `lastApprovedAt`, que no es de creación (residual); un borrador que sale de un pago programado que se va, se va aunque sea posterior; **(2)** **lo sin fecha (`Account`, `Category`, `Subcategory`, `ExchangeRate`), por uso**: se queda si lo usa algo que se queda —medido desde las relaciones a uno de las filas fechadas, el CSV de `Budget` y las líneas de plan; una subcategoría usada pasa el uso a su categoría—; se va si solo lo usa lo que se va; sin uso, se queda solo si el parque empezó de nuevo. Una subcategoría sin uso de una categoría que se va, se va con ella. Todas las relaciones son `.nullify`: llevarse la cuenta de un gasto nuevo lo dejaba huérfano; **(3)** **los borradores y las memorias NO protegen lo que usan** (sí cuentan como uso de lo que se va): el arranque de este dispositivo los crea sobre cuentas y subcategorías viejas antes de procesar la señal (Apple Pay, pagos programados), y una categoría vieja conservada impide la semilla (`seedCategoriesIfNeeded` exige cero) hasta que el espejo se la lleva: sin ninguna categoría; **(4)** **«el parque empezó de nuevo» es la marca O la evidencia**: `skipOnboarding` (`lastOnboardingTimestamp > lastWipeTimestamp`) se congela al DETECTAR la señal y viaja por el KV, y las filas por el espejo, así que una fila personal posterior a la señal también lo prueba (`RemoteWipeCutLogic.startedOver`). No cuentan borradores, memorias ni filas de grupo, por lo de (3). Sin vida nueva lo no usado se va como antes — si no, la semilla de este dispositivo no correría; **(5)** **lo que se queda no se escribe**: cada limpieza del PASO 1 toca solo filas que se van, y todos los fetch van arriba, antes de ningún `.nullify` (un test lo mide en el History, que es lo que el espejo exporta). La excepción inevitable son las inversas a-muchos de una fila sin fecha compartida con algo que se va; **(6)** **sin hora de señal (≤ 0) no hay corte**, y el «Vaciar datos» propio tampoco lo pasa: borrado entero, como antes. El camino sin corte lee también todo arriba, así que un error de fetch aborta antes de tocar nada; **(7)** el borrado cancela todo lo programado en el sistema, así que con corte **reprograma los avisos de lo que se queda** (`rescheduleSurvivingReminders`, seam `rescheduleReminders`): con `skipOnboarding` no pasa por un arranque y quedaban mudos. La convergencia de grupos se sigue pidiendo como en #284 (regla de arriba) y ya no se declara al parque. Residuales con ticket: `late-remote-wipe-cut-keeps-what-it-cannot-date-until-the-mirror-decides` (filas que el origen nunca tuvo, reloj desfasado, relación sin hidratar), `late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted` (etiqueta vieja en un gasto nuevo, cuenta vieja que el espejo borra después) y `a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere` (el origen sin los grupos, en el orden normal; cerrado el mismo día, regla siguiente). Ticket `late-remote-wipe-signal-also-wipes-rows-created-after-it`. **Desde el 2026-12-14 lo viejo que usa algo que se queda se RESUCITA** (card YAL-5, opción B de Jürgen; ticket `late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted`): `RemoteWipeResurrection` re-crea con identidad nueva la cuenta, categoría, subcategoría o etiqueta vieja y re-apunta a la copia todo lo que se queda, antes de ningún `.nullify`; la vieja se va con el corte. «Vieja» exige PRUEBA: lo sin fecha, que lo use también algo que se va (`resurrectsUndated`; lo que solo usa lo nuevo puede ser la cuenta o la semilla nueva del origen, y copiarla la duplicaría); la etiqueta, su fecha. Las filas de sistema del puente no se copian. Son las únicas escrituras del borrado en filas que se quedan, a propósito: viajan al origen. **Un modelo nuevo que apunte a cuentas, categorías o etiquetas entra en el re-apunte** (`RemoteWipeResurrection.apply`), o se queda apuntando a la vieja.
- **El libro de conservados al desasociar frena el puente solo mientras el movimiento conservado SIGUE en el Panel (2026-10-01).** `GroupsDetachedBridgeLedger` guarda, por gasto y por liquidación conservados, un `Movement` por transacción: su `persistentModelID` y su huella (fecha, importe, divisa, nota). El guard del puente (`stillHoldsBridge`) y el arranque (`reviveVanished`, justo antes de `GroupsPendingBridgeResume.resumeIfNeeded` en `retryPendingBridges`) retiran la entrada cuando ya no está; el arranque además arma la intención durable `.backend`, porque un gasto que nadie edita no vuelve a pasar por el puente. Ocho cosas que no se tocan sin reabrirlo (la primera versión cayó en parte en la review de tres lentes): **(1)** la ausencia se detecta, no se engancha en los caminos de borrado: son decenas (fila, detalle, lote, cuenta, otro dispositivo, wipe) y un campo nuevo en `TransactionItem` exigiría deploy de schema a Production; **(2)** todo lo que no permita afirmar «ya no está» devuelve `.unknown` y frena como antes: entrada sin identidades (libros previos, borradores conservados), identidad de OTRO store sin huella que case (`storeIdentifier` distinto del `NSStoreUUIDKey` del fichero personal: store recreado y quizá re-importando), **store personal sin ninguna transacción** (la purga del espejo lo vacía antes de re-importar), store en memoria, fetch que lanza. El lado peligroso es el duplicado; **(3)** la huella solo puede decir «sigue ahí» y cubre que la fila vuelva con OTRA identidad (re-importación, store recreado). Se restringe a transacciones sin puntero de grupo y descarta las que el libro atribuye a otro gasto, o dos «Cena · −30» del mismo día se taparían entre sí; **(4)** **cada vez que encuentra el movimiento lo re-ancla**: por identidad refresca la huella (la persona pudo editarlo, y una re-importación posterior ya no casaría con la vieja); por huella toma la identidad nueva (sin eso, tras recrear el store, borrarlo después no se vería nunca); **(5)** **un `PersistentIdentifier` decodificado de JSON es `==` al vivo pero NO tiene su mismo hash** (medido): nunca en un `Set` ni como clave de diccionario; array y `==`. Un `Set` falló 1 de cada 6 corridas. Y los movimientos se decodifican aparte (`Stored.init(from:)`): un formato de Apple que cambie no puede tirar el libro entero, o re-asociar duplicaría todos los conservados; **(6)** **con un desasociar a medias de esa cuenta (`GroupsDetachPendingPurge`) el libro frena como antes**: sus filas `Split*` siguen vivas y su borrado está por venir sin volver a soltar el puente, así que lo que el puente creara quedaría atrapado; **(7)** al revivir, primero se arma la intención y después se retira la entrada (kill-safe: al revés el gasto se queda sin entrada y sin nadie que lo pida); **(8)** con el movimiento vivo, una edición remota del gasto NO lo recrea: que el movimiento siga al gasto es el enlace (`groups-reassociation-does-not-restore-the-bridge-link`). Las identidades se leen DESPUÉS del `save()` del desasociar (antes, una fila sin guardar llevaría una temporal). Residuales: `groups-detach-ledger-cannot-verify-conserved-drafts` y `detach-second-pass-replaces-the-conserved-ledger`. Lo fija `YalaTests/GroupsDetachedLedgerExitTests`. Ticket `groups-detach-ledger-has-no-exit`.
- **Una fila de grupo SIN cuenta se clasifica con UNA regla, y «no se sabe» no se toca (2026-10-16).** Tickets `orphaned-group-records-stay-out-of-the-notice` y `prior-icloud-group-records-summed-without-their-group`. Sin cuenta, la pata real y la virtual se leen igual, y hasta ese día el barredor, el desasociar y la retirada de legacy la trataban como real y la soltaban: una virtual soltada entraba en «Movimientos sin cuenta» como movible y moverla contaba el gasto dos veces. Cinco cosas que no se tocan sin reabrirlo: **(1)** la regla es `GroupLegKindLogic` (pura) con la evidencia de `GroupLegEvidence`: con cuenta manda la cuenta; sin cuenta, virtual si la subcategoría es de sistema y no es «Liquidación enviada»; real si es «Liquidación enviada» sin borrador pendiente de esa liquidación, o si el gasto sigue aquí, lo pagué yo, no es saldo inicial, no hay otra pata real y vale `-total` en su divisa; si no, `.unknown`. **Un sitio nuevo que decida soltar, borrar o mover una fila puenteada sin cuenta pasa por ahí**, no por `account?.isSystemAccount == true`; **(2)** las subcategorías de sistema se reconocen por NOMBRE en todos los idiomas (`GroupBridgeSystemEntities.subcategoryIDs`, que LANZA: con «Liquidación enviada» sin reconocer, su pata real se leería virtual y se borraría); una lectura que falla deja todo en `.unknown`; **(3)** `.unknown` no se suelta ni se borra; en el desasociar entra igual en el libro de conservados, o re-asociar la cuenta crearía otra pata al lado (`bridgeExpense` busca las patas por su cuenta y no ve una sin cuenta); **(4)** la pata real probada que se mueve desde el aviso CONSERVA sus punteros, no cambia de divisa y `OrphanedRecordsService.move` re-puentea su gasto: mientras no tenía cuenta, un re-puente dejó un borrador «¿de qué cuenta?» que, aprobado, creaba una segunda pata real. Las liquidaciones no se re-puentean ahí (`bridgeSettlement` borra todas sus patas, también la movida); **(5)** un borrador `.groupExpense` sin su grupo se quita de la Bandeja SOLO en este teléfono (`InboxGroupDraftsHiddenHere`, `UserDefaults` sin sincronizar, clave = el gasto): rechazarlo o borrarlo viaja por el espejo y en el otro dispositivo es lo único que crea su pata real. Toda lista o recuento de borradores pendientes que vea la persona pasa por `InboxGroupDraftsHiddenHere.visible`. Lo fijan `GroupLegWithoutAccountTests`, `InboxGroupDraftsHiddenHereTests`, `OrphanedBridgedTxSweeperTests.sweep_sinCuenta_clasificaConLaReglaComun` y `GroupRowsWithoutGroupUITests`.
- **«Vaciar datos» dice QUÉ repone, y el receptor del orden normal repone el resto (2026-09-28).** Un origen sin los grupos (nunca entró, o con una parte) convergía sobre nada, su borrado viajaba por el espejo y el receptor con grupos, en el orden normal, no pedía nada: los gastos de grupo desaparecían de lo personal en todo el parque. Ahora `wipePersonalDataKeepingGroups`, si avisa al parque, escribe en el iCloud-KV el **reparto** (`GroupsRemoteWipeDivisionStore.kvKey = "groupsWipeDivision"`: la hora de la señal y los ids que su convergencia repone, con sus filtros —todos los gastos locales, liquidaciones confirmadas fuera de grupos ocultos; vacío con el dominio cerrado—) y la señal sale con esa MISMA hora (`signalWipeInitiated(at:)`). El receptor del orden normal apunta ANTES de borrar que espera el reparto de esa señal (`GroupsRemoteWipeDivision.awaitOrigin`), y el arranque, en `retryPendingBridges` justo antes de la convergencia, lo resuelve (`resolveIfArrived`): pide la convergencia sin esos ids (`GroupsBridgeRestoreConvergenceStore.markPending(excluding:)`), con las liquidaciones. Siete cosas que no se tocan sin reabrirlo: **(1)** **ids, no un sí/no**: un booleano no cubre al origen con una parte de los grupos ni el gasto que el origen aún no conocía al vaciar (el corte del receptor se lo lleva); **(2)** **el orden tardío no cambia**: pide la convergencia ENTERA (#284), y una entera gana siempre —`markPending()` retira el alcance y la espera, y `markPending(excluding:)` no toca una entera—; **(3)** **con una entera puesta, el reparto solo suelta la espera y NO pide las liquidaciones**: la entera de restaurar dentro de «Activar Yala completo» las deja fuera a propósito (re-puentearlas con el corpus bajando borraría las reales que vuelven); **(4)** **una petición con reparto nuevo SUSTITUYE a la vieja**, no se intersecan: el corte de la señal nueva ya se llevó lo que repuso el origen viejo; **(5)** **el alcance se escribe antes que la marca** (un corte entre las dos deja el alcance dormido; al revés correría entera y duplicaría), y **un alcance local ilegible cuenta como entera**; un REPARTO del KV ilegible, en cambio, cuenta como no llegado: se espera y a los 30 días desde que se empezó a esperar se suelta, como con un origen de un build anterior; **(6)** **el formato del reparto es compartido por el parque**: la clave y los campos los fija un test con un JSON literal; **(7)** la espera y el alcance viven con prefijo `fullModeActivation.*` (sobreviven al reset de preferencias del borrado); `clear()` retira el alcance y NO la espera (es de otra señal), y el relevo de persona retira las dos. Residuales con ticket: el origen que declara y no llega a converger (cerrado el mismo día, regla siguiente), lo que el origen recibe por su canal después de vaciar, que puentean los dos (`wipe-division-complement-can-be-bridged-twice`), dos vaciados seguidos con una entera pendiente (`consecutive-wipes-whole-convergence-ignores-the-second-division`, cerrado el 2026-12-08 en el lote L22: **la entera que pidió un BORRADO cede** al procesar la señal en el orden normal —pasa a una petición con exclusión vacía, que repone lo mismo y el reparto sustituye— (`DataWipeService.yieldWholeConvergenceToIncomingDivision`); la del restaurar de la activación no, y la distingue `GroupsWholeConvergenceOrigin`: **un camino nuevo que pida `markPending()` desde un restaurar apunta `markRestore()` antes**, o un vaciado posterior le pediría liquidaciones) y la cuota del KV (`wipe-division-kv-key-has-no-quota-ceiling`). Ticket `a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere`.
- **Y lo que el origen promete y no repone, lo repone el receptor pasadas 72 horas (2026-09-28).** El reparto excluía para siempre lo que el origen prometía, y su convergencia corre en su siguiente arranque en frío: si no llegaba —desinstaló, un relevo de persona retiró la petición, un gasto agotó los intentos de `GroupsPendingBridgeIntent`— nadie lo reponía. Ahora `resolveIfArrived` apunta la **promesa** (`GroupsRemoteWipeDivisionStore.trustedKey`: los ids excluidos, la hora de la señal y la del arranque que la resuelve) ANTES de la petición con exclusión, y `GroupsRemoteWipeDivision.takeOverIfOverdue`, en `retryPendingBridges` justo después de la convergencia, la revisa en cada arranque. Seis cosas que no se tocan sin reabrirlo: **(1)** **«llegó» es que aquí haya alguna fila de ese id POSTERIOR a la señal**, transacción o borrador (una anterior la sube tarde un tercer dispositivo, y su corte se la llevará) (la marca de una liquidación aprobada es un borrador y su real no lleva `splitSettlementID`): el corte del receptor se llevó lo anterior a la señal y su convergencia lo excluye, así que esa fila la trajo el espejo. Lo que llega sale de la promesa para siempre (`GroupsRemoteWipeDivisionLogic.review`); **(2)** **el techo son 72 h desde el arranque que resuelve el reparto, NO desde la espera** (`trustCeiling`, fijado con sus dos vecinos y el reloj que vuelve atrás): contado desde la espera, un reparto tardío o un receptor que no arranca en días vencía en el mismo arranque que lo apuntaba (review adversarial). Cubre el arranque en frío del origen sin dejar a la persona días sin sus gastos de grupo. Pasado, re-puentea lo que falta y tenga en local con los filtros de la convergencia, arma lo no atendido con `.backend` y suelta la promesa; **(3)** **sin copias dobles cuando el origen repone tarde**: con sus filas ya aquí no se re-puentea nada, y si converge después lo hace detrás de la quiescencia del import sobre las filas del receptor ya bajadas, y el bridge concilia por id. Queda el residual de siempre (los dos puentean antes de cruzarse por el espejo, o dos receptores retoman a la vez: en una liquidación son dos borradores aprobables; ticket `wipe-division-takeover-can-cross-a-late-origin-before-the-mirror`). **No** hay nota «me hice cargo» en el iCloud-KV: más cuota para una ventana de segundos; **(4)** **mientras se espera el reparto de una señal más nueva no hace nada**: ese reparto decide y, al resolverse, sustituye la promesa (vacío, la retira); **(5)** mismas puertas que la convergencia (sesión privada, dominio abierto), y el relevo de persona la retira; **(6)** `markPending()` y `markPending(excluding:)` no la tocan: una entera repone esas filas y la promesa las ve llegar. Ticket `wipe-division-exclusion-trusts-the-origin-to-converge`.
- **«Vaciar datos» ya no repite la bienvenida, y el receptor tiene que conservar lo mismo que el origen (2026-10-29).**
  Decisión de Jürgen (encargo S27i): con vida personal, vaciar borra el contenido y deja a la persona en el Panel vacío
  con su sesión, su cuenta, sus grupos y sus ajustes —nombre, divisa, tema, recordatorios— (`WipeLanding.panel`,
  `keepsPersonSettings: true`, el corte de «Empezar de cero»). Tres cosas que no se tocan sin reabrirlo: **(1)** la señal
  sale con la marca de que el parque sigue (`PreferenceSyncService.signalWipeKeepingSetup`: `lastOnboardingTimestamp` =
  señal + 1 ms, escrita ANTES que la señal y en el mismo `synchronize`), y el receptor entra por la rama `skipOnboarding`;
  si la señal llega sola, cae al camino viejo (onboarding), residual aceptado; **(2)** con esa marca el receptor conserva
  preferencias y recordatorios (`wipeLocallyForRemoteWipeSignal`: `resetsPreferences: !fleetStartedOver`,
  `keepsReminders: fleetStartedOver`) — borrar un recordatorio que el origen conserva viaja por el espejo hasta él;
  **(3)** `keepsReminders` conserva las FILAS pero cancela todo lo programado en el sistema (iban también los avisos de
  pagos y presupuestos borrados), y quien llama reprograma (`rescheduleSurvivingReminders`). Y el gemelo de cuenta:
  «Eliminar cuenta» con sesión privada (D) se lleva también lo personal (`closeLocalAfterAccountDeletionPrivate`: zona de
  iCloud → filas → arm), y ahí las FILAS se borran a propósito con el espejo montado, DESPUÉS de la zona, para que lo que
  exporte sean borrados: es la única excepción a «archivos, nunca filas» del coordinador
  (`CloudSignOutFlowLogicTests.noRowWipeAnywhere`).
- **El outbox de Grupos tiene DUEÑO por fila, y la subida solo manda lo de la sesión (2026-09-28).** Ticket
  `groups-outbox-rows-without-a-live-session-have-no-exit`. Hasta ese día `pushPending` subía todas las filas vivas con el
  token de la sesión que hubiera: si la sesión de A caducaba con cambios sin subir y entraba B, llegaban al servidor firmados
  por B. Siete cosas que no se tocan sin reabrirlo:
  (1) **el dueño lo decide la FECHA de la transacción contra un registro de sesiones** (`SessionSignInLog`,
  `GroupsOutboxOwnershipLogic.owner`), no la sesión del drain: el drain traduce el History cuando corre, y lo que A apuntó
  sin red se queda ahí hasta el primer ciclo de B. El registro lo escriben `CloudAuthService` en sus dos canjes (con la sesión
  de antes leída ANTES del canje) y `signOut(returningToPreviousAccount: true)` —SOLO desde
  `CloudMigrationController.closeSessionIfOpened`: una sesión de paso que se cierra sin usarse vuelve a la cuenta de antes—, y
  lo siembra el
  arranque (paso 0.7) con la sesión guardada o la cuenta de grupos asociada, antes de todo drain. **La primera versión
  guardaba solo «el último dueño»** y la review la tumbó por tres caminos (actualizar con el libro vacío, esa sesión de paso,
  la relectura del History con el token re-anclado): no vuelvas a un libro de un solo valor;
  Cualquier otro cierre NO vuelve a nadie: tras una revocación de Apple la persona sigue siendo la que cerró, y volver a la de
  antes le daba sus cambios a otra (segunda ronda de la review);
  (2) **`ownerUserID` no se re-sella nunca**. Lo escriben el drain, la rehidratación (el `userID` de la entrada) y
  `adoptOwnersForUnownedRows`, que da a una fila de un build ANTERIOR (`schemaVersion` 1, `groupSyncOutboxBeforeOwners`;
  dead-letters incluidas) el `sub` de SU entrada del espejo o, sin ella, el del registro a su `createdAt`. **Una fila de
  versión 2 sin dueño se quedó así a propósito**, y adoptarla después se la daba a la sesión de ahora —el registro ya tiene su
  entrada para el `createdAt` del drain que la creó—: el bug del ticket por otra puerta. No aborta el drain. `writeMirror`/`writeMirrorEntry`
  sellan con el dueño de la fila, no con la sesión: sin dueño no se espeja;
  (3) **`pushPending` filtra por dueño SOLO con sesión** (`isUploadable`): sin sesión no filtra, porque es el token quien dice
  «caducada». Y **tras cada `await` —token, attest y el refresh de `pushChunk`— comprueba que la sesión sigue siendo la del
  filtro**: si entró otra cuenta mientras volaba, no sube nada con ella (`.transient`, el ciclo siguiente filtra de nuevo). Una fila sin dueño probado no la sube ninguna sesión. **Un sitio nuevo que
  suba el outbox de Grupos pasa por `pushPending`**;
  (4) **el push-all del cierre cuenta aparte lo retenido** (`GroupsSyncClient.liveRowsHeldForAnotherAccount`,
  `uploadableAfterHeld`): contarlo dejaba el bucle esperando 20 vueltas un outbox que esta sesión no vacía. Con solo filas
  ajenas bloquea con `.groupsChangesFromAnotherAccount` y la cifra del outbox ENTERO (`heldRowsVerdict`), al momento;
  (5) **los cierres ofrecen perderlos también con la sesión caducada** (`CloudSignOutFlowLogic.lossCause`: attest, sin
  sesión, otra cuenta). La oferta y lo aceptado llevan su CAUSA (`CausedLossAcceptance`) y retomar solo sigue si el bloqueo
  sigue siendo de ella (`groupsLossAcceptanceContinues`: la causa, las filas y, desde el 2026-10-05, los cambios del History
  que contó el aviso). El desasociar no la ofrece, el invitado del Welcome
  tampoco, y Ajustes no enciende su aviso para ese motivo sin oferta (lo pone el desasociar);
  (6) **la cifra es lo que el borrado se lleva, y sale de lo MISMO que se acepta** (`groupsLoss`: `groupsLossRowIDs` y, con
  la captura atascada, los cambios del History que el drain no capturó, 2026-10-05): las filas
  vivas más las entradas del espejo sin fila con el alcance del borrado (sin sesión, todas), porque el teardown purga el
  espejo entero. **Y la celda C captura antes de contar** (`captureGroupsBeforeCountingThem`, con la quiescencia del resto de
  salidas): sin sesión el drain no corre en ningún otro sitio, y contar solo el outbox dejaba aceptar dos cambios y perder
  cinco. Captura al empezar y otra vez al entrar en `finalizeSessionExit`, tras la espera de iCloud. Con la captura sin el
  atasco probado bloquea sin ofrecer la pérdida; con la captura atascada la ofrece contando el History (2026-10-05);
  (7) **tests del coordinador: `exitWitnessOverride`**. El espejo REAL del simulador guarda lo que otras suites dejan y sin
  sesión el recuento lo cuenta entero. Residuales con ticket: lo que se escriba en grupos durante la SEGUNDA espera de
  iCloud de la celda C, con la sesión ya suelta (el recuento pegado al arm no captura, no admite `await`;
  `private-sign-out-misses-group-edits-made-during-the-icloud-wait`), las filas sin dueño que ni el espejo ni el registro
  explican (`groups-outbox-rows-without-a-provable-owner-never-upload`). Los cambios PERSONALES de la nube con la sesión
  caducada tienen su salida desde el mismo día (regla de abajo). Lo fijan
  `GroupsOutboxOwnershipTests` (cinco suites) y los XCUITest
  `SessionExitsPerCellUITests#test_privateCell_C_signOutWithGroupChangesAndNoSession_offersTheLoss_andNotNowKeepsThem` y
  `AppleIDCloseNoticeUITests#test_blockedClose_offersTheLoss_notNowKeepsEverything_andLeavesTheCoordinatorFree`.

- **En la nube, los cambios PERSONALES con la sesión caducada tienen la salida del attest, y la sesión que no hay se PRUEBA
  (2026-09-28).** Ticket `cloud-sign-out-with-an-expired-session-and-personal-changes-has-no-exit`. Quien no podía volver a
  entrar —cuenta borrada, correo perdido— no podía cerrar sesión en ese teléfono. Cinco cosas que no se tocan sin reabrirlo:
  (1) **el paso 1 no decide por su cuenta**: cablea `CloudSignOutFlowLogic.personalUploadBlockDecision` (seguir con lo
  aceptado, bloquear, u ofrecer la pérdida con su causa) y la tabla de qué motivo ya traducido abre la salida es
  `personalLossCause` (`.personalAttestUnavailable` y `.cloudSessionExpired`, nada más). La oferta y lo aceptado llevan
  causa (`PersonalLossOffer.cause`, `CausedLossAcceptance`), como en grupos;
  (2) **la sesión que no hay tiene que probarse** (`CloudSyncRuntime.ownersSessionIsGone`: el SDK la borró, o la abierta es
  de otra cuenta). Todo 401 del gateway llega como `.sessionExpired` aunque la sesión siga guardada y renovable —un deploy
  roto, un reloj desfasado—, y ofrecer ahí perder los movimientos se llevaría lo que un arreglo del servidor subiría. Sin la
  prueba, el aviso de siempre, que no pierde nada, y lo aceptado sin sesión deja de cubrir. Sin runtime, `false`;
  (3) **`.cloudSessionExpired` es de los dos pasos**: `offersPersonalLossExit` exige la MISMA causa en el motivo y en la
  oferta, y Ajustes pregunta primero por la personal (el paso 1 vuelve antes que el paso 2) y solo anota su cifra y su causa
  con esa oferta viva;
  (4) **otra cuenta sale como sesión caducada** —así la lee el motor— y el motor no sube nada con ella, tampoco tras aceptar
  perderlos (`CloudSyncRuntimeTests.signOutPushAll_anotherAccount_neverUploadsTheOwnersChanges`). El texto y la puerta de
  ese caso no son exactos tras relanzar (ticket `cloud-sign-out-with-another-account-points-to-a-missing-sign-in-door`);
  (5) **«Exportar» va primero y sin `.keyboardShortcut(.defaultAction)`**: no se puede montar el aviso en el simulador, y un
  cambio así en el `actions` de un `.alert` ya rompió flujos ajenos (`swiftui-ds.md`). Los canarios del attest conservan su
  serie; la sesión va a `cloudSignOutPersonalLossOffered/Exported/Discarded` con `cause=`. Lo fijan
  `CloudExpiredSessionPersonalLossLogicTests`, `CloudPersonalAttestSignOutWiringTests` y los dos `signOutPushAll_*` del
  runtime de este ticket.
- **El sello del claim se olvida cuando el teléfono cambia de persona (2026-09-29).** Prueba que el corpus local es de
  esa cuenta, y tras un borrado ya no lo es. Ticket `a-previous-owners-claim-seal-passes-the-cloud-identity-gate`. Sin dueño del motor en memoria (tras
  relanzar, o tras el teardown del paso 3 de un cierre), el sello de `CloudClaimActionStore` es la única ancla de identidad:
  el gate P6 de `CloudSyncRuntime.start`, `sessionBelongsToAnotherAccount` (la cadencia y el paso 1 del cierre),
  `SyncSignInBannerLogic.afterSignIn` y el guard del Welcome. Hasta ese día ningún borrado lo olvidaba: B usaba la nube y
  cerraba sesión, A la usaba después, y B volvía a entrar sobre el corpus y el outbox de A (medido: el test del runtime sale
  rojo en `2.1`). Tres cosas que no se tocan:
  (1) **el olvido va en `CloudSessionRetirement.arm`**, el escritor común de las fronteras de persona (borrado del cierre vía
  `retireForSignOutWipe`, «Empezar desde cero», cierre tras borrar la cuenta), y olvida los de TODAS las cuentas
  (`forgetAllClaims`): el sello de quien cerró antes es justo el que abre la puerta equivocada. Olvida ANTES de escribir el
  arm. `signOut()` a secas, sin borrado, sigue sin tocarlo: el dueño vuelve a entrar sobre sus datos;
  (2) **nunca en el consumidor** (`purgeIfArmed`, `retireIfArmed`): el arm sobrevive a un llavero que no se deja purgar y se
  reintenta en cada arranque, y se llevaría el sello de la persona que ya entró y reclamó después, con su motor parado sin
  salida;
  (3) **un corpus, un sello**: los tres escritores que fijan dueño —el adopt al persistir `.cloud`, `stampMigrationFinished`
  y born-cloud— sellan con `recordOwner`, que olvida a las demás cuentas solo con una acción que arranca el sync. No en
  `performClaim` (su sello se deshace con `discardLastClaimStamp`). Cubre el kill entre el borrado de «Empezar desde cero» y
  su `arm`, y va limpiando los sellos que sobrevivieron antes de esta versión, que no tienen cómo distinguirse.
  Coste aceptado: tras un cierre de sesión, «Reintentar» una migración a medias hacia la misma cuenta vuelve a preguntar al
  servidor como si la cuenta fuera ajena (el teléfono no distingue a la misma persona de otra). Lo fijan
  `CloudSyncRuntimeTests.aPreviousOwnersSeal_doesNotOpenTheNextOwnersOutbox`, los tres de `CloudSessionRetirementTests` y
  los `recordOwner_*` de `CloudClaimActionStoreTests`.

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

- **La subida de la ida funde las tasas duplicadas ANTES del baseline del historial (2026-11-05, card i9wh).** Medido en el
  iPhone de pruebas: 3234 `ExchangeRate` para 383 días (cada instalación siembra su año antes del import de iCloud y el
  espejo junta las copias) eran casi todos los «3333 elementos» de «Activar la nube», 459 s de 505.
  `MigrationSnapshotUploader.fuseDuplicateExchangeRates` corre con el cursor `nil`, antes de `fastForwardHistoryBaseline`:
  así sus borrados quedan detrás del baseline y el drain no los manda como tombstones de filas que el backend nunca
  conoció. **Moverla detrás del baseline los sube** (mutante en `MigrationSnapshotUploaderTests#duplicateRates_*`).
  Superviviente el menor `syncID` (la regla de «Fundir duplicados que llegan de dos dispositivos»), tasas fundidas de la
  más vieja a la más nueva, sin `rollback` si el guardado falla (`.localFailure`). La causa de fondo sigue abierta:
  `exchange-rates-duplicate-per-day-across-installs`.

- **Un alta que INSERTA antes de que la persona guarde queda en disco con el primer guardado de otro (medido el
  2026-11-10, lote 09 de mejoras necesarias 2.3).** El «+» de Categorías inserta la categoría vacía al abrir el
  formulario y el nombre solo se escribe al guardarla; guardar su primera subcategoría (`SubcategoryDetailView`) guarda
  el contexto entero, y cerrar la app ahí dejaba una categoría SIN NOMBRE en la lista
  (`CuentasCategoriasNecesariasLote09UITests`, rojo en la base). La red es `NewCategoryDraftMark`: marca al insertar,
  la retiran guardar y descartar, y si sigue puesta al abrir Categorías o al arrancar (detrás de
  `awaitPersonalStoreReady`) borra el borrador sin nombre y sin registros. Hoy es la única alta así en `Yala/App`; una
  nueva que inserte antes de guardar necesita su marca o no insertar hasta el guardado.

- **Lo que el puente de Grupos deja de más tras una pasada que no vio tus registros se limpia tras CADA sincronización,
  de la nube y de iCloud (2026-11-09).** Bug de Jürgen (nube, un iPhone): una pasada remota del puente que no ve el
  registro real ni el préstamo de un gasto que pagaste con cuenta crea el borrador «Elige cuenta» y otro «Préstamo a
  grupos»; ya pasaba en 2.1. La única limpieza escuchaba `.transactionsImportedFromSync` (solo iCloud) y solo quitaba el
  borrador. Ahora `GroupBridgeRaceCleaner.convergeAfterSync` corre también tras `.cloudSyncAppliedRemoteChanges`, con la
  quiescencia de cada almacén (`StorageModeSignalRouter`), y la decisión es pura (`GroupBridgeLeftoverLogic`). Cuatro cosas
  que no se tocan sin reabrirlo: (1) **una pata sin cuenta no prueba nada**, ni registro real ni préstamo: es el estado
  en que la pasada remota se equivoca; (2) **el superviviente de los préstamos repetidos es el MÁS NUEVO y, empate, el
  menor `syncID`** (la regla de «fundir duplicados que llegan de dos dispositivos»): cada pasada del puente borra el
  préstamo que ve y crea otro, así que quedarse con el viejo borraba el que la última pasada conserva y, con el borrado
  del viejo llegando después, dejaba el gasto sin ninguno (review adversarial). Con importes o divisas distintos no se
  toca ninguno, y las hojas «Elige cuenta» no leen un borrador ya borrado (la limpieza puede llegar con la hoja abierta); (3) **la automática solo toca lo nacido desde el primer arranque con el arreglo** (sello por teléfono
  `groupBridge.leftoverAutoSince`, decisión de Jürgen): lo anterior lo quita la persona desde el aviso de la Bandeja,
  viendo qué y confirmando; (4) **el disparador no está aislado** (candidatos: el eco del pull personal que re-aplica la
  cuenta o resucita una fila borrada, y un re-puente sobre un almacén personal sin sus filas); el canario
  `groupBridgeLeftoversRemoved` lo mide en la flota. Un emisor nuevo de «llegaron filas personales» engancha la
  limpieza. Lo fijan `GroupBridgeRemotePassBlindTests` y `GroupBridgeLeftoversUITests` (seed `grupos-repetidos`).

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
