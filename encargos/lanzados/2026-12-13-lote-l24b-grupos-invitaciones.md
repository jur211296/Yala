Yala
# Lote L24b · Grupos: invitaciones que no se pierden ni caducan sin aviso
---
card: YAL-107
toca: Yala/Services/Groups/GroupJoinReconciler.swift, Yala/Services/Groups/PendingJoinStore.swift, Yala/Services/Groups/InviteLinkService.swift, Yala/App/Views/Groups/GroupsAccountIsCompleteBlockView.swift, Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift, Yala/App/Models/RouterIntent.swift, YalaTests/GruposInvitacionesL24b/, tickets/backlog/groups-join-intent-expires-silently-after-transient-failures.md, tickets/backlog/groups-block-has-no-route-to-storage-settings.md, tickets/backlog/groups-join-is-not-retried-when-the-network-returns.md, tickets/backlog/groups-join-reconcile-can-clear-an-invite-while-its-join-is-in-flight.md, tickets/backlog/private-gate-device-wipe-navigates-after-its-gate-unmounted.md, tickets/done/2026-12-13-lote-l24b-grupos-invitaciones.md
cierre: cierra-sola
esfuerzo: high
---

## Contexto
Lote L24b del roadmap de 2.4 (puesto 30 del orden en docs/roadmap/2.4/README.md), card paraguas YAL-107. Entra en la tanda nocturna del 13-dic, autorizada por Jürgen el 11-dic para que ninguna máquina quede vacía de noche. Son cinco cards chicas del mismo tema: la persona abre una invitación a un grupo y, si la red falla, la invitación se pierde, caduca en silencio o la pantalla le promete un reintento que no llega.

Las cinco cards (cada una con su ticket en tickets/backlog/):
1. YAL-74 · Si me rechazaron de un grupo y vuelvo a pedir entrada sin buena red, la invitación puede perderse mientras se envía. Ticket groups-join-reconcile-can-clear-an-invite-while-its-join-is-in-flight.md. Pista: attemptJoin gasta el tap antes del await y GroupJoinReconciler no tiene guarda de reentrada.
2. YAL-65 · Una invitación que falla por algo pasajero caduca a los 7 días sin avisar. Ticket groups-join-intent-expires-silently-after-transient-failures.md. Pista: PendingJoinStore.
3. YAL-73 · Una invitación que falló sin red no se reintenta al volver la red, aunque el texto groups.invite.slow.body promete «apenas esté listo». Ticket groups-join-is-not-retried-when-the-network-returns.md. Pista: GroupJoinReconciler solo se dispara en acceptShare, arranque y primer plano; falta dispararlo al volver la red.
4. YAL-72 · Cuando Grupos te bloquea una cuenta ya completa, la salida «usarla para tus finanzas» es solo texto, sin botón a Ajustes. Ticket groups-block-has-no-route-to-storage-settings.md. Pista: RouterIntent no tiene caso hacia Ajustes y GroupsAccountIsCompleteBlockView pinta settingsHint como texto; la otra salida sí es botón: usa el mismo estilo de botón.
5. YAL-81 · Si abres una invitación mientras Yala borra el teléfono en la bienvenida, al terminar la app sale igual por el camino privado. Ticket private-gate-device-wipe-navigates-after-its-gate-unmounted.md. Pista: WelcomePrivateICloudGateView.wipeDevice llama a onProceed()/continueWithoutValidating() sin mirar si la puerta sigue montada.

Antes de cada card, mide en origin/2.4 si ya está resuelta. Si lo está, ciérrala con la evidencia y no la rehagas.

Sesiones vecinas: en la Max corre la subida de 2.4 build 2 a TestFlight, con PR abiertos de Cuotas con intereses, Live Activities de Apple Pay y el barrido QA (PR 1457, 1465, 1466, 1467 y 1468), y en la Mini un destrabe del PR de marketing 1469. Esta noche también puede correr otro lote de la tanda nocturna en la otra máquina, con archivos distintos (Importar y exportar, en Yala/App/Views/Import/, ExportWizard y XLSXWriter). No toques esas ramas ni esos archivos, y no los esperes.

## Qué se pide
1. Para cada card, primero una prueba unitaria en YalaTests/GruposInvitacionesL24b/ que falle en origin/2.4 (con red simulada que falla y vuelve, reloj inyectado para la caducidad, y la carrera de YAL-74 reproducida con dobles). Nada de .now en la lógica probada.
2. Arregla en la lógica (reconciliador, almacén de invitaciones pendientes, servicio de enlaces), no con parches en la vista. YAL-74: guarda de reentrada y el tap no se gasta hasta que el intento termina. YAL-73: reintento al volver la red con la misma guarda. YAL-65: antes de caducar, la persona recibe el aviso con un texto que ya exista si lo hay.
3. YAL-72: botón a Ajustes con el estilo del otro botón de esa misma pantalla. YAL-81: tras el borrado, no navega si la puerta ya no está montada y la invitación sigue su camino.
4. Mutante por card: rompe a propósito el arreglo y confirma que su prueba falla; anótalo en la nota de cierre.
5. Cierra en el tablero las cinco cards con su evidencia (o muévelas con motivo si alguna ya estaba hecha o no se puede), y la paraguas YAL-107 al final. Mueve los cinco tickets de backlog a la nota de cierre tickets/done/2026-12-13-lote-l24b-grupos-invitaciones.md, que enlaza la card.

## Qué NO hay que tocar
- El dinero de los grupos (saldos, gastos, liquidaciones), la sincronización de la nube y el gateway.
- El diseño de la pantalla de bloqueo y de la bienvenida: solo el botón de YAL-72 con el estilo que ya existe. Si alguna card pidiera una decisión de diseño nueva (otro aviso, otra pantalla), no la inventes: déjala en «Espera decisión» con 2 o 3 opciones y tu recomendación, con maqueta, y sigue con las demás.
- Textos nuevos: si el aviso de YAL-65 o el botón de YAL-72 necesitan uno que no existe, va en los 16 idiomas, con el mínimo de archivos y anotado en «Saltado o asumido sin preguntar».
- Importar y exportar, Cuotas, Metas y Live Activities.
- La prueba con dos teléfonos reales no hace falta: alcanza con pruebas unitarias y un recorrido en el simulador. Nada en grupos reales del iPhone 14.

## Cómo se sabe que está bien
- Cada prueba nueva falla en origin/2.4, pasa con el arreglo y su mutante la hace fallar.
- En el simulador con Yala Dev, una invitación abierta sin red se completa sola al volver la red, y la pantalla de bloqueo de Grupos lleva a Ajustes con un toque.
- Siguen verdes las pruebas de Grupos que ya existían sobre invitaciones y entrada.

## Reglas
- Base origin/2.4. Compila una vez (build-for-testing, simulador por su id y -derivedDataPath propio) y corre solo los tests filtrados de lo tuyo con test-without-building, sin recompilar; las pruebas de Grupos (invitaciones y entrada) una sola vez antes del PR.
- Simulador con Yala Dev (test@yala-app.pe; no pidas ni busques su contraseña). Permiso para un segundo simulador (tope 2 en la Max y 1 en la Mini) o para el iPhone 14 por DeviceMCP.
- iPhone 14 (es la cuenta real de Jürgen, con TestFlight): no modifiques datos existentes; datos de prueba solo como PRUEBA-… y bórralos antes de cerrar; nada en Compartido ni en grupos; no cierres sesión, no restaures y no desinstales, reinstales ni actualices TestFlight; no conectes ni desconectes integraciones; sin pagos reales. Si sale «el iPhone 14 está ocupado», sigue con el simulador. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Una sola sesión de Yala o marketing por máquina: si al arrancar ya hay otra de Yala/marketing en tu misma máquina, avisa con `BLOQUEANTE:` y no sigas en paralelo.
- Commits y PR sin firma de IA. Un solo PR para el lote. No esperes el CI ni el merge de ningún otro PR: rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI. Part of YAL-107 (y de YAL-65, YAL-72, YAL-73, YAL-74 y YAL-81) en el cuerpo del PR.
- Al lanzar y al cerrar: borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores que usaste. Sin preguntar.
- Entregable visual: artifact de Claude con capturas antes y después de la pantalla de bloqueo de Grupos con su botón y del recorrido de una invitación sin red y el resultado de las pruebas y sus mutantes. Nunca Markdown ni PDF como entregable.
- Si encuentras otro problema, crea una card nueva para cada ticket nuevo y anótala.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

Medido en origin/2.4 (903d6892e): ninguna de las cinco cards está resuelta.

1. **YAL-74 — dónde vive la guarda.** Un registro de uniones en vuelo por grupo en `GroupJoinReconciler`
   (`beginJoin`/`endJoin`/`isJoinInFlight`), que `attemptJoin` abre y cierra; el reconciler no decide sobre un grupo con
   la unión en vuelo. No un mutex de pasada entera: perdería la zona confirmada de un `.acceptShare` concurrente.
   Además el tap se gasta al VOLVER el `join_group`, no antes. Toca `GroupBackendInviteEntryHandler.swift` (fuera del
   `toca:`, inevitable: ahí vive `attemptJoin`).
2. **YAL-73 — disparador.** Trigger nuevo `.networkRestored`. El reconciler observa `NetworkMonitor.shared.isConnected`
   (ya existe) y lanza la pasada al pasar de sin red a con red. Solo reintenta invitaciones backend YA confirmadas: una
   sin confirmar abriría la hoja de golpe con la persona usando la app. Arranca desde `AppBootstrapper` junto al
   reconcile de boot (una línea fuera del `toca:`).
3. **YAL-65 — aviso.** Opción A del ticket: al purgar una invitación caducada que la persona confirmó, el tracker pasa a
   `.failed(.expired)`, que pinta el banner existente de la pestaña Grupos («No pudimos conectar con el grupo. Pídele al
   admin un enlace nuevo.», `groups.invite.expired.banner`, ya en 16 idiomas). Sin texto nuevo.
4. **YAL-72 — botón.** Caso nuevo `RouterIntent.presentStorageSettings`, drenado por `ContentView` reusando su hoja de
   Ajustes (`showSyncSettingsSheet`) con destino `.storageMode`. Botón `YalaPrimaryButton` (el estilo de «Usar otra
   cuenta») con el texto existente `storage.title` («Dónde viven tus datos») bajo la frase de ayuda, que se queda. Botón
   y frase solo cuando Ajustes ofrece la tarjeta (`StorageRowGateLogic.offersCloudMigrationEntry`, alimentada como en
   `StorageSettingsView`). Sin texto nuevo. Toca `ContentView`, `RouterConsumerGateLogic` y
   `GroupsBackendInviteModifier` (fuera del `toca:`, necesarios para drenar y cablear).
5. **YAL-81 — molde.** El de `wipe()`: la cancelación se lee una vez tras el borrado; lo durable (prefs residuales, testigo
   del espejo tardío) se aplica siempre y la navegación solo si la puerta sigue montada.
   `continueWithoutValidating(navigates:)` sigue siendo el único escritor del testigo.
6. **Pruebas.** En `YalaTests/GruposInvitacionesL24b/`, una suite por card. YAL-74 y YAL-65 se escriben con API existente
   y fallan en origin por comportamiento; YAL-73, YAL-72 y YAL-81 necesitan API nueva y en origin no compilan. XCUITest
   del botón de YAL-72 en `YalaUITests` (bloqueo → «Dónde viven tus datos»).
