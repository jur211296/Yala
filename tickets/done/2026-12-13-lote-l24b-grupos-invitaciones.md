---
id: 2026-12-13-lote-l24b-grupos-invitaciones
status: done
priority: low
area: "groups, invitaciones, onboarding, settings"
created: 2026-12-13
updated: 2026-12-13
card: YAL-107
source: "roadmap 2.4, puesto 30 (`docs/roadmap/2.4/README.md`); tanda nocturna del 13-dic-2026"
---

# Lote L24b · Grupos: invitaciones que no se pierden ni caducan sin aviso (2.4)

Cinco cards del mismo tema: la persona abre una invitación a un grupo y, si la red falla, la invitación se perdía,
caducaba en silencio o la pantalla le prometía un reintento que no llegaba. Las cinco quedan arregladas, cada una con su
prueba (que falla en `origin/2.4`) y su mutante (que la hace fallar con el arreglo puesto). Ninguna estaba resuelta en
`origin/2.4` (medido en 903d6892e).

## Arregladas

| Card | Ticket (retirado de `backlog/`) | Qué cambia para la persona |
|---|---|---|
| YAL-74 | `groups-join-reconcile-can-clear-an-invite-while-its-join-is-in-flight` | Si te rechazaron y vuelves a pedir entrada con mala red, la invitación ya no se pierde mientras se envía |
| YAL-65 | `groups-join-intent-expires-silently-after-transient-failures` | Una invitación que confirmaste y no llegó a completarse avisa al caducar, con el banner de la pestaña Grupos |
| YAL-73 | `groups-join-is-not-retried-when-the-network-returns` | La unión que falló sin red se reintenta sola al volver la red, con Yala abierta |
| YAL-72 | `groups-block-has-no-route-to-storage-settings` | El bloqueo de Grupos lleva a «Dónde viven tus datos» con un botón, solo si allí hay algo que decidir |
| YAL-81 | `private-gate-device-wipe-navigates-after-its-gate-unmounted` | Si abres una invitación mientras Yala borra el teléfono en la bienvenida, al terminar ya no sale por el camino privado encima de la invitación |

## Cómo quedó cada una

- **YAL-74.** `attemptJoin` gasta el tap cuando el `join_group` VUELVE, no antes, y marca la unión en vuelo
  (`GroupJoinReconciler.beginJoin`/`endJoin`). El reconciler no decide nada sobre un grupo con la unión en vuelo: es la
  guarda de reentrada, por grupo y no por pasada (una pasada bloqueada perdería la zona que trae un `.acceptShare`).
- **YAL-65.** `PendingJoinStore.all(now:)` avisa al purgar una invitación caducada que la persona confirmó
  (`expiryWarnsThePerson`): el tracker pasa a `.failed(.expired)` y la pestaña Grupos pinta
  `groups.invite.expired.banner`. Texto existente, en 16 idiomas. Una invitación que nadie confirmó caduca en silencio.
- **YAL-73.** Trigger nuevo `.networkRestored`. El reconciler escucha `NetworkMonitor` (lo arranca `AppBootstrapper`)
  y, al pasar de sin red a con red, reintenta solo las invitaciones ya confirmadas, con la misma guarda de YAL-74.
- **YAL-72.** `RouterIntent.presentStorageSettings`, que `ContentView` drena con su hoja de Ajustes abierta en
  «Dónde viven tus datos». El bloqueo pinta la frase de ayuda y un `YalaPrimaryButton` («Dónde viven tus datos», texto
  existente) solo si `StorageRowGateLogic.offersCloudMigrationEntry` lo permite (sin App Attest o con el kill, ni botón
  ni frase). Al tocarlo, el bloqueo se cierra, suelta la sesión rechazada y pide el intent.
- **YAL-81.** `wipeDevice` lee la cancelación una vez tras el borrado (molde de `wipe()`): lo durable se aplica siempre y
  la salida solo con la puerta montada. `continueWithoutValidating(navigates:)` sigue siendo el único escritor del
  testigo del espejo tardío.

## Pruebas y mutantes

Cada prueba nueva falla en `origin/2.4` y pasa con el arreglo; cada mutante la hace fallar. Evidencia en
`~/Claude/entregas/2026-12-13-lote-l24b-grupos-invitaciones/evidencia/`.

| Card | Prueba | En `origin/2.4` | Mutante (rompe a propósito) | Cae |
|---|---|---|---|---|
| YAL-74 | `UnionEnVueloTests.reconcilerNoTocaUnaUnionEnVuelo` | rojo: la pasada de primer plano borra la invitación | M1 · el reconciler ignora la unión en vuelo | sí |
| YAL-74 | `UnionEnVueloTests.tapSigueArmadoMientrasLaUnionVuela` | rojo: el tap se gasta antes de volver | M2 · el tap se gasta antes del `await` | sí |
| YAL-65 | `InvitacionCaducadaAvisaTests.confirmadaQueCaduca_avisa` | rojo: el tracker se queda en `.idle` | M4 · la purga no avisa | sí |
| YAL-73 | `ReintentoAlVolverLaRedTests.alVolverLaRed_seReintentaLaUnionConfirmada` | no compila (API nueva) | M3 · la vuelta de la red no lanza pasada | sí |
| YAL-72 | `BloqueoGruposLlevaAAjustesTests.contentViewAbreAjustesEnLaFilaDeAlmacenamiento` + XCUITest `GroupsBlockStorageExitUITests` | no compila (intent nuevo) | M5 · Ajustes abre en iCloud | sí |
| YAL-81 | `BorradoDelTelefonoSinPuertaTests.navegaSoloConLaPuertaMontada` | no compila (API nueva) | M6 · navega aunque la puerta no esté | sí |

Además: 20 casos nuevos verdes; `YalaTests` entera verde (19.145 casos, 2.439 suites), con las de invitaciones y entrada
de Grupos dentro; `GroupsBlockStorageExitUITests` 2 de 2 (botón → «Dónde viven tus datos»; sin App Attest, sin botón).
Se ajustaron tres scans existentes de la puerta privada a la firma nueva `continueWithoutValidating(navigates:)` y a la
lectura única de la cancelación en `wipeDevice` (`WelcomePrivateICloudGateTests`, `WelcomeLateNoticeKeepsJoinedGroupsTests`,
`RestoreStartFreshGateTests`): siguen fijando lo mismo (un solo escritor del testigo, ningún `guard` de cancelación que se
coma las consecuencias del borrado).

## Saltado o asumido sin preguntar

- **Recorrido en el simulador de «invitación sin red que se completa al volver la red»**: no se hizo. El simulador no
  tiene un interruptor de red por app y la unión real necesita una sesión de Grupos contra el servidor (no se buscan
  credenciales). Lo cubre la prueba unitaria con la red simulada (`ReintentoAlVolverLaRedTests`) y su mutante.
- **Ficheros fuera del `toca:`**, necesarios para el arreglo: `GroupBackendInviteEntryHandler.swift` (ahí vive
  `attemptJoin`), `AppBootstrapper.swift` (una línea que arranca la escucha de la red), `ContentView.swift` (drenar el
  intent nuevo), `RouterConsumerGateLogic.swift` (dos `switch` exhaustivos), `GroupsBackendInviteModifier.swift` (cablear el
  botón), tres scans de `YalaTests/CloudSync/`, el XCUITest nuevo en `YalaUITests/Flows/` y el área de cobertura.
- **Interfaz del gate**: corrieron las clases que eligió `interfaz-de-lo-tocado.py` menos `GroupsBlockStorageExitUITests`,
  que ya había pasado sobre el mismo código (presupuesto de 30 min de interfaz).
- **Sin textos nuevos**: el aviso de YAL-65 usa `groups.invite.expired.banner` y el botón de YAL-72 usa `storage.title`,
  los dos ya en 16 idiomas.

## Decidido sin consultar

- **YAL-65, opción A del ticket** (la recomendada): avisar al purgar, con el banner existente de la pestaña Grupos; solo
  para invitaciones que la persona confirmó. «Antes de caducar» se leyó como «la caducidad deja de ser muda».
- **YAL-73, opción 1 del ticket** (reintentar al volver la red), que pide el encargo, reusando `NetworkMonitor`. Solo
  reintenta invitaciones ya confirmadas: una sin confirmar abriría su hoja con la persona en otra pantalla.
- **YAL-74, guarda por grupo y no por pasada**: un candado de pasada entera perdería la zona confirmada de un
  `.acceptShare` que llegue a la vez.
- **YAL-72, el botón dice «Dónde viven tus datos»** (texto existente) y la frase de ayuda se queda encima; botón y frase
  solo cuando Ajustes ofrece la tarjeta de la nube. El estilo es el de «Usar otra cuenta», como pide el encargo.
- **Captura del «antes»** con una copia de `origin/2.4` compilada aparte, sin tocar el árbol del lote.

## Lección

Una guarda «a lo sumo una vez» que se apoya en gastar algo ANTES de un `await` abre una ventana en la que otro lector
ve el estado gastado y decide en falso. Lo que se gasta se gasta cuando el efecto termina, y la exclusión durante el
efecto va aparte (aquí, el registro de uniones en vuelo).

## Anexo · los cinco tickets, tal como estaban en `backlog/`

### `groups-join-reconcile-can-clear-an-invite-while-its-join-is-in-flight`

#### Si me rechazaron de un grupo y vuelvo a pedir entrada, la invitación puede perderse mientras se envía

##### El problema, en lenguaje de usuario

Un admin me rechazó de un grupo. Me manda un enlace nuevo, lo toco desde WhatsApp y Yala se abre. La petición no llega a
salir bien (la red falla en ese momento) y Yala no vuelve a intentarlo nunca: la invitación ha desaparecido del teléfono.

##### Lo medido (2026-09-17, leído en el código, sin ejecutar)

- `GroupBackendInviteEntryHandler.attemptJoin` gasta el tap (`consumeInviteTapArm`) ANTES de esperar a `join_group`. Si
  la unión falla por algo pasajero, lo re-arma y conserva la invitación para que el reconciler la reintente.
- `GroupJoinReconciler.reconcile` no tiene guarda de reentrada, y el paso a `.active` lo lanza (`ContentView`,
  `trigger: .foreground`). Abrir Yala desde un enlace es justo un paso a `.active`.
- Con un miembro local en estado terminal (`rejected`, `left` o `removed`, `GroupJoinReconcileLogic.isTerminal`) y el tap
  ya gastado, `decideBackend` devuelve `.correctAndClear`, y el reconciler borra la invitación (`PendingJoinStore.clear`).
- ⇒ si esa pasada cae entre el gasto del tap y la respuesta de `join_group`, y la unión falla por algo pasajero, el tap se
  re-arma sobre una invitación que ya no existe. Nada vuelve a intentarlo.
- Con la unión en éxito no se pierde nada visible: el servidor ya tiene la solicitud y el pull trae el miembro.
- La ventana es la duración de `join_group`, con el reintento corto de los fallos de red (hasta ~4 s más). No es nueva:
  existía antes del 2026-09-17 con el token vigente.
- Sin medir: si en un teléfono real el `.active` llega antes o después de que el enlace lance la unión.

##### Por dónde va

Que el reconciler no decida sobre una zona con la unión en vuelo (una marca en memoria que `attemptJoin` pone y quita), o
gastar el tap después de la respuesta, conservando «a lo sumo un `join_group` por tap». Precedente del tap:
`rejected-member-cold-tap-does-nothing`.

##### Relación con otros tickets

- `rejected-member-cold-tap-does-nothing` — de donde salen el tap armado y la re-solicitud del miembro rechazado.
- `groups-join-is-not-retried-when-the-network-returns` — la cadencia del reintento.

##### Medido en 2.1 (triage 2026-10-08)

- `GroupBackendInviteEntryHandler.attemptJoin` sigue gastando el tap (`consumeInviteTapArm`) antes del `await` de `join_group`, y `GroupJoinReconciler` sigue sin guarda de reentrada ni marca de «unión en vuelo».
- El único commit posterior sobre esos ficheros (`5f00f0566`, la puerta del invitado) no toca esta ventana.
- Hace falta un miembro rechazado, que el `.active` caiga dentro de la llamada y un fallo pasajero a la vez; volver a tocar el enlace lo recupera.

Triage 2026-10-08: abierto · low → low · la ventana sigue abierta pero exige tres condiciones a la vez y volver a tocar el enlace la recupera.

### `groups-join-intent-expires-silently-after-transient-failures`

#### Una invitación que falla por algo pasajero caduca a los 7 días sin que nadie lo diga

##### El problema, en lenguaje de usuario

Toco el enlace de invitación a un grupo. La pantalla de unión se queda esperando y me dice «Está tardando un poco más
de lo normal». Sigo usando la app. El grupo no aparece nunca, y una semana después la invitación ya no existe: nadie
me avisó de que no entré.

##### Lo medido (leído en el código, sin ejecutar)

- Un fallo pasajero de `join_group` —sin red, un 5xx, desde el 2026-09-15 un 401 por App Attest ausente y, desde el
  2026-09-17, el token que no se renueva sin red con la sesión guardada— se clasifica `.transient` (`GroupBackendAcceptErrorLogic.classify`). `GroupBackendInviteEntryHandler.handleJoinError`
  lo trata sin alerta y sin `noteAcceptFailed`: conserva el intent y re-arma el tap para que el reconciler reintente.
- A los 20 s la pantalla de unión pasa a `groups.invite.slow.title`, «Está tardando un poco más de lo normal»
  (`GroupInviteOnboardingLogic`).
- El intent vive en `PendingJoinStore` con un TTL de 7 días (`PendingJoinStore.ttl`). Al leerlo caducado, `all(now:)`
  lo borra y solo emite el canario `groupJoinIntentExpired`, que `groups-join-intent-reconciler` declara «debe ser 0».
  A la persona no se le dice nada.
- Si el fallo se cura, el reconciler completa la unión en un arranque posterior y esto no pasa. Lo que estira el fallo
  hasta la caducidad es una causa que no se cura sola, como un teléfono que no consigue App Attest
  (`groups-phone-that-never-attests-is-told-to-retry-forever`).
- Antes del 2026-09-15, con App Attest ausente, el mismo intent reabría el inicio de sesión de Grupos en cada
  reintento: no arreglaba nada, y la caducidad era igual de silenciosa. Lo mismo hacía hasta el 2026-09-17 el token que
  no se renovaba sin red (`groups-actions-read-an-offline-token-refresh-as-a-session-expiry`). Ese fallo se cura al
  volver la red, así que por el punto de arriba solo llegaría a la caducidad sin abrir Yala con conexión en esos 7 días
  (inferido, sin medir).
- Sin medir: cuántas invitaciones caducan. El canario `groupJoinIntentExpired` en Analytics Engine lo diría.

##### Lo que hay que decidir (Jürgen)

1. Avisar al caducar: al purgar el intent, un aviso de que no pudimos unirte al grupo y de que pidas otro enlace.
2. Avisar antes: tras varios reintentos pasajeros, decirlo en la pantalla de unión o en la pestaña Grupos.
3. Dejarlo: el canario ya lo cuenta.

##### Relación con otros tickets

- `groups-sync-reads-a-missing-attest-401-as-a-session-expiry` — de donde sale.
- `groups-phone-that-never-attests-is-told-to-retry-forever` — la causa que no se cura sola.
- `groups-join-intent-reconciler` — el diseño del intent y su canario.

##### Medido en 2.1 (triage 2026-10-08)
- `PendingJoinStore.ttl` en `PendingJoinStore.swift:132`; `all(now:)` (`:159-168`) purga y solo emite `groupJoinIntentExpired`.
- `groups-phone-that-never-attests-is-told-to-retry-forever` ya está en `done/`: la causa que estiraba el fallo hasta la caducidad tiene hoy aviso fijo en la pestaña. Lo que queda es la caducidad silenciosa por otras causas (7 días sin abrir Yala con red).
- Gemelo relacionado, no duplicado: `groups-join-is-not-retried-when-the-network-returns` (reintento al volver la red).

##### Pregunta para Jürgen (triage 2026-10-08)
- **A.** Avisar al caducar: al purgar el intent, un aviso de que no pudimos unirte y que pidas otro enlace.
- **B.** Avisar antes: tras varios reintentos pasajeros, decirlo en la pantalla de unión o en la pestaña Grupos.
- **C.** Dejarlo: el canario lo cuenta.
- **Recomendación: A** — barato, un solo sitio (`PendingJoinStore.all`) y cierra el silencio. Con A, prioridad `low`.

Triage 2026-10-08: abierto · medium → low · PendingJoinStore sigue purgando el intent caducado solo con el canario; la causa que no se curaba sola (teléfono sin App Attest) ya tiene aviso propio, así que baja la frecuencia.

### `groups-join-is-not-retried-when-the-network-returns`

#### Una invitación que falló sin red no se reintenta al volver la red, aunque la pantalla diga que sí

##### El problema, en lenguaje de usuario

Sin conexión, toco «Unirme al grupo». A los 20 s Yala me dice «Está tardando un poco más de lo normal. Seguimos conectando
con tu grupo en segundo plano. Puedes usar Yala mientras tanto: el grupo aparecerá en la pestaña Grupos apenas esté listo.»
Toco «Seguir a la app». Vuelve la red con Yala abierta y no pasa nada: el grupo no aparece hasta que bloqueo el teléfono,
cambio de app o vuelvo a abrir Yala. Mientras tanto, la pestaña Grupos no dice que haya una unión en curso.

##### Lo medido (2026-09-17, leído en el código, sin ejecutar)

- Un fallo pasajero de `join_group` (sin red, un 5xx, el 401 de App Attest y, desde el 2026-09-17, el token que no se
  renueva sin red) no avisa: `GroupBackendInviteEntryHandler.handleJoinError` conserva la invitación y re-arma el tap.
- Lo que vuelve a intentar la unión: el arranque, el paso a `.active` (`ContentView`, `GroupJoinReconciler.reconcile(trigger:
  .foreground)`), un nuevo toque del enlace, el CTA de la hoja y `GroupJoinIntentTracker.retry`. **Nada reacciona a que
  vuelva la red.**
- El texto `groups.invite.slow.body` promete que sigue conectando «en segundo plano» y que el grupo aparecerá «apenas esté
  listo» (`GroupInviteOnboardingView`).
- La pestaña Grupos pinta su franja de unión desde `GroupJoinIntentTracker.phase`, y en el camino backend un fallo pasajero
  no mueve la fase: sigue `.idle` y la franja no sale (`GroupsContainerView.joinIntentBanner`).
- **Antes del 2026-09-17**, con el token caducado sin red, la unión abría la hoja de inicio de sesión y su cinturón la
  cerraba y volvía a intentarlo en bucle: parpadeaba, pero completaba la unión en cuanto volvía la red. Ese bucle se quitó a
  propósito (`groups-actions-read-an-offline-token-refresh-as-a-session-expiry`), y con él ese reintento continuo.

##### Lo que hay que decidir (Jürgen)

1. Reintentar al volver la red: un vigilante de conexión (`NWPathMonitor`) que lance el reconciler. Hoy la app no tiene
   ninguno a propósito (decisión D6 de `groups-push-reads-an-offline-token-refresh-as-a-session-expiry`).
2. Ajustar el texto para que no prometa «apenas esté listo», y enseñar la franja de unión en la pestaña.
3. Dejarlo: se cura en el siguiente `.active`.

##### Relación con otros tickets

- `groups-join-intent-expires-silently-after-transient-failures` — lo que pasa si el fallo dura 7 días.
- `groups-loop-in-backoff-ignores-the-return-to-foreground` — la cadencia del canal de sync al volver a la app.

##### Medido en 2.1 (triage 2026-10-08)

- `GroupJoinReconciler` sigue teniendo solo tres disparadores (`acceptShare`, `boot`, `foreground`); nada reacciona a que vuelva la red.
- Matiz a la premisa: la app SÍ tiene un vigilante de conexión, `NetworkMonitor` (`NWPathMonitor`, desde enero), pero solo lo consultan la IA, la voz y las imágenes. La decisión D6 citada aplica al canal de sync, no a este monitor.
- `groups.invite.slow.body` sigue prometiendo que el grupo aparecerá «apenas esté listo».
- Recomendación para la decisión: opción 2 (ajustar el texto y enseñar la franja de unión), que es barata y deja de prometer; la 1 puede reutilizar `NetworkMonitor` sin vigilante nuevo.

Triage 2026-10-08: abierto · low → low · la unión sigue sin reintentarse al volver la red y el texto lo promete; se cura en el siguiente paso a primer plano.

### `groups-block-has-no-route-to-storage-settings`

#### La segunda salida del bloqueo de Grupos es texto, porque no hay forma de navegar a Ajustes

##### El problema, en lenguaje de usuario

Tengo mi Yala privado y quiero asociar una cuenta para grupos. Entro con una cuenta que ya lleva Yala
completo y Yala me lo bloquea bien: me explica por qué y me deja usar otra cuenta. Pero la otra salida
—«si quieres que esa cuenta lleve tus finanzas, se decide en Ajustes»— me la dan **escrita**, y me toca
encontrar la pantalla yo.

##### Lo medido (2026-09-10, árbol `8964c734`)

La fila «¿Dónde viven tus datos?» se alcanza **solo** por `NavigationLink(value: ProfileDestination.storageMode)`
(`Yala/App/Views/Profile/ProfileView.swift:983` y `YalaAccountView.swift:149`). **No existe ningún
`RouterIntent`** que navegue hasta ahí: `Yala/App/Models/RouterIntent.swift` no tiene ningún caso de
Ajustes, y tampoco hay deep link (`yala://settings…` no existe).

Por eso el ADR pide dos salidas y el bloqueo entrega una como botón
(`GroupsAccountIsCompleteBlockView.onUseAnotherAccount`) y la otra como instrucción exacta
(`L10n.Groups.AccountIsComplete.settingsHint`). Mandar a la persona con la instrucción es mejor que un
botón que no lleva a donde dice, pero es media salida.

##### Lo que se espera

Un intent de router que abra Ajustes en la fila de almacenamiento, y el botón que lo use. Sirve además
a los tickets 8, 9 y 10, que mandan al usuario a esa misma fila desde otras pantallas.

##### Medido el 2026-09-16: en Ajustes no siempre hay tarjeta que decidir

Desde `cloud-migration-offers-the-cloud-to-a-phone-without-app-attest`, **un teléfono sin App Attest no ve la tarjeta de la
nube** en «Dónde viven tus datos»: ni «Migrar a la nube» ni «Activar la nube en este dispositivo». Bajo el kill de la nube
tampoco sale (y la fila solo se abre si hay una cuenta de grupos que soltar). En esos dos casos la instrucción de
`settingsHint` ya es falsa hoy: manda a una pantalla donde no hay nada que decidir.

Jürgen decidió no tocarla en ese PR y dejarlo escrito aquí, porque este ticket va a cambiar esa salida. **Al hacerlo, la
salida —texto o botón— se condiciona a que Ajustes ofrezca la tarjeta**, con la misma puerta:
`StorageRowGateLogic.offersCloudMigrationEntry`, alimentada como en `StorageSettingsView` (su entrada de App Attest la
fija un scan de paridad, `StorageRowGroupsAssociationWiringTests`). Un botón que navegue a una pantalla sin la tarjeta es
la misma promesa rota con otro envoltorio.

La población es pequeña y sin medir: teléfonos sin App Attest, con sesión privada, que entran a Grupos con una cuenta que
ya tiene Yala completo. A esos teléfonos Grupos tampoco les sincroniza.

##### Criterios de aceptación

- [ ] `RouterIntent` gana un caso que abre Ajustes → «¿Dónde viven tus datos?», drenado por `ContentView`.
- [ ] Entra en la matriz de readiness si presenta algo del anchor de `ContentView`.
- [ ] El bloqueo de Grupos cambia su instrucción por un botón real.
- [ ] Un XCUITest recorre botón → fila de almacenamiento.
- [ ] La salida solo se ofrece cuando Ajustes ofrece la tarjeta (sin App Attest, o con el kill, no sale).

##### Medido en 2.1 (triage 2026-10-08)

- `RouterIntent` sigue sin ningún caso que abra Ajustes y `DeepLinkDestination` tampoco tiene uno (el `.settings` de `SessionState.swift` es de `KeyboardPanelRequest`, un atajo de teclado del iPad).
- `GroupsAccountIsCompleteBlockView` sigue mostrando `L10n.Groups.AccountIsComplete.settingsHint` como texto y sin condicionarlo a `StorageRowGateLogic.offersCloudMigrationEntry`.

Triage 2026-10-08: abierto · low → low · la segunda salida sigue siendo texto y sin router hacia Ajustes; la persona tiene la otra salida como botón.

### `private-gate-device-wipe-navigates-after-its-gate-unmounted`

#### El borrado del teléfono de la puerta privada sale del Welcome aunque la puerta ya no esté en pantalla

##### El síntoma (inferido, sin reproducir)

Elijo «Es mi primera vez → privado» sobre un teléfono con datos, confirmo el borrado, y mientras borra abro una
invitación de grupo. La invitación sustituye la pantalla, pero en cuanto termina el borrado la app sale del Welcome por
el camino privado: relanza, o baja el cover encima de la invitación.

##### Lo medido (2026-09-27)

`WelcomePrivateICloudGateView.wipeDevice` no mira la cancelación después de `await deviceCorpus.wipe()`, a propósito:
un borrado consumado tiene que aplicar sus consecuencias. Pero junto a las consecuencias durables (preferencias
residuales, testigo del espejo tardío) también navega: `onProceed()` o `continueWithoutValidating()`.

La `.task(id: phase)` de la puerta solo se cancela si la puerta se desmonta: durante `.wipingDevice` no hay «volver»
y solo esta función cambia la fase. Una invitación de grupo que reemplaza la cadena del Welcome
(`RouterIntent.presentGroupsInviteNeutralGate`) cambia el step y la desmonta (`WelcomeFlowContainer`,
`onChange(of: initialStep)`). Con el mount neutro, `onProceed` → `leaveWelcome(.privateOnboarding)` persiste el
destino del relanzamiento (con su `exit(0)` al pasar a segundo plano) y va a `.mirrorRelaunch`.

**Inferido:** que la invitación llegue justo en esa ventana. El borrado del teléfono es local y corto.

##### Por dónde va

El molde que cerró `private-gate-remote-wipe-can-strand-its-arm` en `wipe()`: la cancelación se lee una vez; lo
durable se aplica siempre y la navegación solo con la puerta montada. Aquí lo durable incluye
`markPrivateChoseWithoutICloud()`, que hoy va dentro de `continueWithoutValidating()` junto a `onProceed()`: hay que
separarlos sin duplicar el único escritor del testigo (lo fija `lateWitness_writtenOnContinueOnly`).

##### Medido en 2.1 (triage 2026-10-08)

- `WelcomePrivateICloudGateView.wipeDevice(iCloudUnverified:)`: tras `await deviceCorpus.wipe()` navega con `onProceed()` o `continueWithoutValidating()` sin leer la cancelación ni el montaje; el único commit posterior (e403c93c2) no toca esta función.

Triage 2026-10-08: abierto · low → low · exige que la invitación llegue justo durante un borrado local corto; inferido, sin reproducir.
