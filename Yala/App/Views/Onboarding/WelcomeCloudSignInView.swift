//
//  WelcomeCloudSignInView.swift
//  Yala
//
//  Las DOS entradas a una cuenta del Modo Nube desde el Welcome, en una sola pantalla.
//
//  · `.reentry` (H4/pieza 2) — la cuenta YA existe:
//      consent (paridad con Ajustes) → SIWA/Google → GET /account/exists (read-only — el claim con
//      `created` CREA cuenta server-side, por eso JAMÁS se claimea sin `exists == true`) → guard
//      cross-cuenta → adopt vía la máquina de migración existente
//      (`startAdoptWithExistingSession`, sin re-SIWA) → relaunch asistido.
//
//  · `.bornCloud` (A5 de D-A7) — el ALTA de un usuario nuevo que elige la nube:
//      consent (`path: .bornCloud`) → sign-in → claim (`BornCloudSignUpService`, A2) → par
//      `.cloud` + `mirrorOffArmed` (A3) → terminal «Cierra y reabre Yala» → [el usuario relanza] →
//      `OnboardingView` NORMAL, ya con el store montado sin mirror.
//      **NO hay máquina de estados y NO se journalea nada**: en born-cloud no hay corpus que mover.
//
//  POR QUÉ UNA VISTA PARAMETRIZADA Y NO UNA HERMANA (decisión de A5, y su razón principal no es
//  ahorrar código): el claim del alta puede devolver `existing_stable` —2º device del mismo Apple ID,
//  o una cuenta que ya tiene algo personal escrito (el reintento de ESTE device tras un `created`
//  perdido, con la cuenta vacía y nadie más dentro, recibe `created` desde `qa/cloud/g16_01_…` y `g16_02_…`)— y entonces el contrato es «encamina al returning-user que
//  ya existe, JAMÁS siembres». Aquí eso es una transición de FASE con la sesión ya viva
//  (`runSignInFlow` salta el sign-in cuando `hasSession`); con una vista hermana sería un segundo
//  anchor presentando mientras el primero se desmonta, que es la carrera de reconciliación de la
//  regla (4) de Presentaciones (`.claude/rules/swiftui-ds.md`) y ya costó el bug del sign-out del
//  2026-07-14. De paso, las cuatro fases terminales que ya existen (`relaunch`, `waitingLeader`,
//  `providerMismatch`, `error`) se comparten en vez de duplicarse, y el alta no añade ninguna
//  presentación nueva a la matriz de readiness: cuelga del cover que ya está en ella.
//
//  M0 (ola M, §6.3 del spec M1 revival) — QUIÉN escribe el registro GDPR del consent, y cuándo. El
//  consent SIGUE presentándose antes del sign-in en las dos entradas; lo que cambió es que en `.reentry`
//  la ESCRITURA se difiere hasta que el guard cross-cuenta dice la ruta (tabla:
//  `CloudConsentRegistrationLogic`). Antes se escribía al aceptar, cuando el único modo que
//  `PreferenceSyncService` podía resolver era el `.icloud` del DUEÑO ⇒ un intento cross-cuenta que
//  terminaba BLOQUEADO dejaba el epoch de la otra persona en el iKV de él. Desde el 2026-11-06 el alta
//  born-cloud tampoco escribe al aceptar: su claim puede contestar `existing_stable` y acabar en el mismo
//  guard. Escribe cuando el claim confirma una cuenta nueva (`BornCloudSignUpService.signUp`, paso 5).
//
//  Los flags de onboarding se marcan TEMPRANO (`onAdoptStarted`, antes de conducir
//  la máquina): un kill a mitad del adopt aterriza en MainTab con la card de
//  Almacenamiento reflejando el estado real — el seed del onboarding JAMÁS corre
//  sobre una cuenta existente (hazard seed-over-account). El alta born-cloud NO los marca: su
//  onboarding es justamente lo que corre después del relanzamiento.
//

import AuthenticationServices
import SwiftData
import SwiftUI

struct WelcomeCloudSignInView: View {

    /// Qué está haciendo el usuario en esta pantalla. Decide el `ConsentPath`, el intro y qué pasa
    /// después del sign-in — el resto de fases son comunes.
    enum Entry: Equatable {
        /// Re-entrada a una cuenta que ya existe. El provider lo eligió la card del chooser (o la salida
        /// «Iniciar sesión con…» del mismatch) y se setea EXPLÍCITO por el productor: jamás se hereda el del
        /// intento previo.
        case reentry(CloudSignInProvider)
        /// **Paso 6 · «Soy nuevo» con el faro puesto** (ADR 2026-09-09 §10). El faro dice que este Apple ID
        /// ya tiene una cuenta en la nube y la pantalla ENCAMINA a entrar con ella, sin decidir por la
        /// persona: el intro dice de dónde viene («Este Apple ID ya tiene una cuenta de Yala creada con …»)
        /// y ofrece «Crear otra cuenta». `accountProvider` es el método SEGÚN EL FARO; `nil` = no lo dice.
        ///
        /// Caso propio y no un `.reentry` con un flag: su productor es otro (el faro, no una card) y cada
        /// productor del cover escribe su `Entry` EXPLÍCITO — un `Bool` aparte en `ContentView` se heredaría
        /// del intento anterior. Después del sign-in es una re-entrada como la otra.
        case beaconRouted(accountProvider: CloudSignInProvider?)
        /// Alta born-cloud desde la card «nube» de «Soy nuevo». El provider NO viene decidido: se
        /// elige aquí, con los dos botones de prominencia equivalente (guideline 4.8).
        case bornCloud
        /// **Bienvenida 2.3 (Y23-02) · un único botón por proveedor que crea o entra según exista la cuenta.** Firma
        /// primero (la hoja del sistema), verifica SIEMPRE (`GET /account/exists`) y enseña el caso: «¿Cargamos tus datos
        /// y entramos?» con cuenta; «Vamos a crear tu cuenta», con el consentimiento de la nube dentro, sin ella. El
        /// proveedor lo trae la vitrina. Los casos especiales (otro método en este iPhone, otro dispositivo preparando
        /// la cuenta, datos de otra cuenta, sin conexión, cuenta no disponible) son las fases de siempre.
        case unified(CloudSignInProvider)
    }

    let entry: Entry
    /// **Card gd78 · la pantalla se abre para RETOMAR un traspaso que un cierre dejó a medias** (`ContentView`,
    /// `WelcomeAdoptInFlight`). No firma ni pregunta: vuelve a «Conectando con tu cuenta», retoma el traspaso donde quedó
    /// —o lo vuelve a pedir con la sesión que quedó, si se cerró antes del claim— y ofrece «Cancelar la activación».
    var resumesAdopt: Bool = false
    /// **Bloque [I]** · esta pantalla se abrió con la sesión YA firmada en otra puerta, así que arranca en
    /// el consentimiento en vez de en el intro.
    ///
    /// Sin esto, la adopción desde Grupos le pedía **dos gestos** a quien solo quería ver un grupo: un
    /// «Iniciar sesión con Apple» que acababa de hacer hace dos segundos, y luego el consentimiento. La
    /// decisión de Jürgen (2026-09-09) es explícita: «sin aviso, sin banner y sin preguntar… **no añadas
    /// ceremonia por prudencia**». El tap redundante es ceremonia y se va.
    ///
    /// **El consentimiento se queda**, y no por descuido: Jürgen lo llamó «el único paso que no se
    /// recorta» al decidir el `.notFound`, y adoptar mueve datos personales a la nube — es el registro
    /// GDPR de esa cuenta. Un gesto, y es el que él protegió.
    var startsAtConsent: Bool = false
    /// UX 2.2 · L6-3: la entrada la abrió «¡Hola de nuevo!» y arranca en el consentimiento (`startsAtConsent`). Ahí el
    /// consentimiento ES la primera pantalla —el intro repetía el botón «Iniciar sesión con Apple» que la persona
    /// acababa de tocar—, así que cancelarlo vuelve a «¡Hola de nuevo!» (`onBack`) en vez de dejar el intro. La puerta
    /// de Grupos, que también arranca en el consentimiento, no lo pide: allí cancelar deja el intro, que es su salida.
    var cancelConsentGoesBack: Bool = false
    /// **Bloque [I]** · el estado de sesión de este dispositivo, evaluado EN el momento de la decisión y
    /// no al montar la pantalla: entre una cosa y otra puede asentar un import de iCloud, o el usuario
    /// puede llegar aquí desde la puerta de Grupos con el onboarding ya completado.
    let deviceStateNow: @MainActor () -> CloudIdentityRoutingLogic.DeviceSessionState
    /// Corpus personal en el device, evaluado EN el momento de la decisión (S5: el
    /// mirror de iCloud puede estar re-importando en background durante el Welcome —
    /// un snapshot sería stale). Input del guard cross-cuenta F0-C.
    let hasLocalDataNow: @MainActor () -> Bool
    /// ContentView marca onboarding completado (restore-skip) ANTES del adopt.
    var onAdoptStarted: () -> Void
    /// M1 (D1): variante para la ENTRADA SECUNDARIA — marca los flags SIN trial pendiente
    /// (la invitada no recibe la oferta del device del dueño) ni `markAsNewInstall` (el
    /// checklist es estado device-global del dueño).
    /// Salida a la app (waitingLeader → "Continuar a la app").
    var onFinishedToApp: () -> Void
    /// R2: el alta born-cloud terminó **sin relanzamiento** (el mount ya era compatible) ⇒ cerrar este
    /// cover y presentar el onboarding NORMAL. Distinto de `onFinishedToApp`, que solo cierra: sin este
    /// callback el `onDismiss` del cover devolvería al usuario al chooser (`!hasCompletedOnboarding`),
    /// que es justo el sitio del que acaba de salir.
    var onBornCloudCompleted: () -> Void
    /// **Bloque [I]** · el backend dijo que esta cuenta solo lleva grupos, así que NO se adopta: se cierra
    /// este cover y el recorrido sigue por la mini-app de Grupos con la sesión ya viva.
    ///
    /// Es un callback y no un `phase` propio porque lo que sigue no es una pantalla de este flujo: es la
    /// cadena de Grupos, cuyo anchor es de `GroupsBackendInviteModifier`. Presentarla desde aquí sería el
    /// segundo anchor que la regla (4) de Presentaciones prohíbe.
    ///
    /// `offersFullActivation` (paso 8) distingue los dos destinos de [I] que llegan aquí: quien entró por
    /// «Primera vez → nube» venía a estrenar Yala entero y su cuenta resultó ser de grupos, así que cuando su
    /// sesión solo-grupos quede montada se le pone delante «Activar Yala completo» (ADR §7).
    ///
    /// `sessionOpenedHere` dice si la sesión la abrió ESTE intento (`ensureSignedIn`) o era una que ya estaba en el
    /// llavero. Solo con la primera se puede afirmar que los grupos que baje el canal son de quien está delante
    /// (`LateNoticeKeptGroupsMark.recordAtGroupsEntryIfNoGroupsYet`): una sesión que sobrevivió a una reinstalación es
    /// de la persona anterior.
    var onEnterGroupsOnly: (_ offersFullActivation: Bool, _ sessionOpenedHere: Bool) -> Void
    /// **Opción B de Jürgen (2026-11-10)** · el guard cross-cuenta no deja adoptar sobre lo que hay, y lo que hay es el
    /// corpus del iCloud privado con copia en iCloud (`ICloudAsideEntryLogic`): se deja en iCloud, sin tocar, y se entra a
    /// la cuenta en un teléfono neutro. Es un callback y no una fase propia por lo mismo que `onEnterGroupsOnly`: lo que
    /// sigue es la vuelta al neutro de la puerta del Welcome (`WelcomeGroupsGateView`, propósito `.enterCloudAccount`),
    /// que es un step de OTRO contenido del cover. Lleva el método con el que se firmó, para retomarlo tras reabrir.
    var onLeaveICloudAside: (CloudSignInProvider) -> Void
    /// **Paso 6** · «Crear otra cuenta» desde la entrada encaminada por el faro: cerrar este cover y volver
    /// a «Elige dónde quieres guardar tus datos» ENTERO —las dos cards, privado incluido (decisión de
    /// Jürgen 2026-09-09, que deroga el «card nube activa» del ticket)—. Es un callback y no una fase propia
    /// porque ese chooser es un step del `WelcomeFlowContainer`, que es OTRO cover: presentarlo desde aquí
    /// sería el segundo anchor de la regla (4) de Presentaciones.
    var onCreateAnotherAccount: () -> Void
    /// Volver al chooser: en fases no comprometidas (intro/notFound/blocked/error) y tras cancelar el adopt.
    var onBack: () -> Void

    /// R2: el alta sin relanzar arranca el motor del dominio EN ESTA SESIÓN y `startShared` necesita un
    /// contexto. Es el mismo `mainContext` que el bootstrap le pasa en el paso 14.7.
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var appPreferences

    @State private var phase: CloudWelcomeSignInPhase = .intro
    @State private var showConsent = false
    /// M0 · el usuario ACEPTÓ el consent y su epoch todavía no está escrito. Las tres entradas lo dejan
    /// pendiente: hasta que la ruta se conozca, escribirlo resolvería el destino con el modo del DUEÑO. Se
    /// consume al escribir (una sola vez — el epoch conserva su T0 aunque el flujo reintente).
    @State private var consentPendingPersistence = false
    /// La hora en que la persona aceptó: el epoch del registro, aunque se escriba después (ticket
    /// `borncloud-consent-epoch-written-before-the-guard-decides`). Escribirlo con la hora del claim o del guard
    /// falsearía la traza GDPR, que el cutover re-emite tal cual.
    @State private var consentAcceptedAt: Date?
    /// La persona aceptó el consentimiento EN ESTA PANTALLA (esta pasada). Si después pasa de entrar a crear la cuenta, no
    /// se le vuelve a pedir (`CloudConsentRegistrationLogic.signUpSwitch`).
    @State private var consentAcceptedThisPass = false
    /// A5: el método que el usuario tapeó en el intro del ALTA (en `.reentry` no se usa — ahí el
    /// provider lo trae el `Entry`). Se fija ANTES de abrir el consent y de ahí sale el `provider`
    /// que ve `CloudAuthService`.
    @State private var chosenProvider: CloudSignInProvider?
    /// Bloque [I] + paso 6 · la pantalla se reencaminó a sí misma: al alta (desde «No encontramos una cuenta»
    /// o desde el «Crear cuenta con…» del mismatch) o a entrar con otro método (el «Iniciar sesión con…» del
    /// mismatch). `nil` = manda `entry`.
    @State private var entryOverride: Entry?
    /// Bloque [I] · latch del auto-arranque en el consent (ver el `onAppear`). Sin él, cancelar el consent
    /// lo reabre en bucle: sus condiciones vuelven a cumplirse todas.
    @State private var didAutoOpenConsent = false
    /// El primer consentimiento —el que abre la entrada desde «¡Hola de nuevo!»— devuelve allí al cancelarlo; se
    /// gasta al cerrarlo, aceptado o no.
    @State private var consentBackArmed = true
    /// Task del flujo/poll en vuelo — se cancela en onDisappear (el Task nace de un
    /// callback, NO de `.task`, así que el desmontaje no lo cancela solo).
    @State private var flowTask: Task<Void, Never>?
    /// H-2026-07-17-5: detector de drive aparcado del poll (auto-resume + botón manual).
    @State private var autoResumeState = WelcomeAdoptAutoResume.State()
    /// «Esto puede tardar unos minutos» solo cuando la conexión ya está tardando (card hov2): con una cuenta casi vacía
    /// entrar dura segundos, y el aviso de minutos sobraba.
    @State private var adoptSlowHintVisible = false
    /// Fase journaleada del tick anterior del poll — alimenta `machineAdvanced` (un avance
    /// real repone intentos de auto-resume). `nil` = primer tick (jamás cuenta como avance).
    @State private var lastObservedPhase: MigrationPhase?
    /// El diálogo de «Cancelar la activación» de la barra del adopt (ticket
    /// `welcome-adopt-effect-failure-has-no-reason-and-no-cancel`).
    @State private var confirmCancelAdopt = false
    /// La sesión viva la firmó ESTA pantalla (`ensureSignedIn`). El adopt la cierra si sale (ticket
    /// `adopt-exit-keeps-the-session-it-opened`); la que trae la puerta de Grupos (`adoptCompleteAccountFromGroups`, que
    /// salta el sign-in) no. Se queda puesta en un «Retomar», que reusa la sesión que esta pantalla abrió.
    @State private var sessionOpenedHere = false
    /// La persona confirmó «Cancelar la activación» en ESTE adopt. El poll lo mira en cada vuelta: si la pre-espera del
    /// import venció, el «sí» sigue apuntado en el runner y lo ejecuta una pasada posterior, y sin esto la pantalla se
    /// quedaba en `.adopting(0)` sobre un `notStarted` ya cancelado. También impide que «Retomar» vuelva a reclamar. Se
    /// repone a `false` al empezar cada adopt.
    @State private var cancelRequested = false
    /// De dónde viene el adopt en curso. Lo escribe `runSignInFlow(origin:)` al empezar cada adopt y lo lee el poll para
    /// elegir la terminal de «listo»: el alta que entró en una cuenta ya creada lo dice (ticket
    /// `born-cloud-signup-lands-on-existing-account-silently`).
    @State private var adoptOrigin: WelcomeAdoptOrigin = .reentry
    /// **vb1f (opción C)** · la credencial de Google del intento que acabó en «Esa cuenta usa otro método» o en «No
    /// encontramos una cuenta». La recoge `runSignInFlow` antes de soltar esa sesión y la gasta el SIGUIENTE
    /// `ensureSignedIn`: si es el alta con Google, no vuelve a abrir la hoja. Vive lo que la pantalla.
    @State private var pendingGoogleCredential: GoogleSignInCredential?
    /// Y23-02 · la persona dijo «Cargar mis datos y entrar»: la siguiente pasada conduce el adopt sin volver a preguntar.
    @State private var loadConfirmed = false
    /// Y23-02 · la pantalla a la que vuelve una cancelación de la hoja del sistema lanzada desde dentro del acceso único
    /// («Entrar con …» del mismatch o de «Vamos a crear tu cuenta»). `nil` = la primera hoja, que vuelve a la vitrina.
    @State private var cancelRestores: CloudWelcomeSignInPhase?
    @State private var cancelRestoresEntry: Entry?
    /// Y23-02 · el correo del acceso que se acaba de verificar, para la etiqueta de las hojas. Se lee ANTES de soltar la
    /// sesión, que lo olvida.
    @State private var verifiedEmail: String?
    /// «Otra cuenta de Apple»: el siguiente inicio de sesión de Apple va por la web, con otro Apple ID
    /// (`WelcomeUseAnotherAccount`). Lo gasta `ensureSignedIn`, una sola vez.
    @State private var signsInWithAppleOnTheWeb = false

    var body: some View {
        screen
        .welcomeBackButton(tint: .white, action: backAction)
        .onAppear {
            // Card gd78 · retomar el traspaso que dejó un cierre. One-shot con el mismo latch: `onAppear` corre más de una vez.
            if resumesAdopt, !didAutoOpenConsent {
                didAutoOpenConsent = true
                loadConfirmed = true
                // `sessionOpenedHere` se queda en `false` (review adversarial): no consta quién abrió la sesión que quedó —la
                // de la puerta de Grupos no es de esta entrada— y una salida del traspaso no debe cerrar una que no abrió.
                phase = .adopting(fraction: 0)
                // Card 0f7h: la persona ya dijo «Sí, cancelar» antes de cerrar Yala. Se termina de cancelar, no se retoma.
                if WelcomeAdoptInFlight.isCancelRequested() {
                    cancelRequested = true
                    launchFlow { await cancelAdopt() }
                    return
                }
                launchFlow { await retryAdoptResume() }
                return
            }
            // Y23-02 · el acceso único arranca solo: el botón de la vitrina ya era el gesto. One-shot con el mismo latch
            // que el consentimiento automático, porque `onAppear` corre más de una vez.
            if case .unified(let requested) = entry, !didAutoOpenConsent {
                didAutoOpenConsent = true
                switch UITestHooks.unifiedAccessPhase {
                case "create": phase = .createAccount; return
                case "confirm": phase = .confirmLoad; return
                // Ticket `welcome-returns-after-the-account-is-ready`: el final de cada entrada por los callbacks de
                // producción, en el orden real. La re-entrada marca el onboarding CON el cover abierto (`onAdoptStarted`),
                // que es lo que dejaba viejo el `@Binding` del respaldo y devolvía a la bienvenida tras «Empezar».
                case "reentry-ready":
                    onAdoptStarted()
                    phase = .reentryReady
                    return
                case "born-ready": phase = .bornCloudReady; return
                case "groups-only":
                    // Una vuelta del main actor después: cambiar el contenido del cover dentro de su propio `onAppear`.
                    launchFlow { onEnterGroupsOnly(false, false) }
                    return
                default: break
                }
                // Fallo 2 del 13-nov: con el corpus del iCloud privado, `runSignInFlow` deja iCloud aparte antes de abrir
                // ninguna hoja (`leavesICloudAsideInsteadOfSigningIn`).
                launchFlow {
                    // Una sesión que quedó viva de otro proveedor (app cerrada en «¿Cargamos…?») no se reusa para el
                    // botón que la persona acaba de tocar: se suelta y se firma con el pedido.
                    if CloudAuthService.shared.hasSession,
                       CloudAuthService.shared.storedProvider() != requested.rawValue {
                        await CloudAuthService.shared.signOut()
                    }
                    await runSignInFlow(origin: .reentry)
                }
                return
            }
            // La sesión ya está firmada en otra puerta ⇒ el intro no tiene nada que pedir. Se abre el
            // consent directamente y su `onAccept` sigue por `runFlowAfterConsent`, igual que si el
            // usuario hubiera tapeado el botón.
            //
            // **One-shot, y no un guard por estado.** SwiftUI invoca `onAppear` más de una vez, y las tres
            // condiciones «obvias» (`startsAtConsent`, fase inicial, nada presentado) vuelven a ser TODAS
            // ciertas en cuanto la persona CANCELA el consent: se le reabriría en bucle y no habría forma
            // de llegar al intro. Con el latch, cancelar deja el intro del alta, que es la salida.
            guard startsAtConsent, !didAutoOpenConsent else { return }
            didAutoOpenConsent = true
            // Fallo 2 del 13-nov: la entrada desde «¡Hola de nuevo!» también deja iCloud aparte antes de nada, y aquí antes
            // del consentimiento, que si no se pediría dos veces (antes y después de reabrir). Una vuelta del main actor
            // después: cambiar el contenido del cover dentro de su propio `onAppear`.
            if leavesICloudAsideInsteadOfSigningIn() {
                let aside = provider
                launchFlow { onLeaveICloudAside(aside) }
                return
            }
            showConsent = true
        }
        // EL CONSENT VA SIEMPRE ANTES DEL SIGN-IN, en las dos entradas: el login envía identidad, así
        // que pedir permiso después sería pedirlo para algo ya hecho (docblock de `CloudConsentView`).
        // Estructuralmente lo garantiza que el ÚNICO productor del flujo sea este `onAccept`: los
        // botones del intro solo abren el sheet, nunca firman.
        .sheet(isPresented: $showConsent) {
            CloudConsentView(path: consentPath, persistsOnAccept: persistsConsentOnAccept, onAccept: {
                showConsent = false
                consentBackArmed = false
                consentAcceptedThisPass = true
                consentAcceptedAt = .now
                consentPendingPersistence = !persistsConsentOnAccept
                launchFlow { await runFlowAfterConsent() }
            }, onCancel: {
                showConsent = false
                // Solo el consentimiento que abrió la entrada (`consentBackArmed`, un solo uso): uno que se reabre
                // después —«Crear cuenta con…» tras «No encontramos una cuenta», o otro método— deja el intro del
                // alta, no salta a «¡Hola de nuevo!» (review de UX 2.2 · L6-3).
                let goesBack = WelcomeBackStepLogic.consentCancelReturnsBack(
                    requested: cancelConsentGoesBack && consentBackArmed, isAtIntro: phase == .intro)
                consentBackArmed = false
                if goesBack { onBack() }
            })
        }
        .onDisappear {
            flowTask?.cancel()
            // Sin un adopt que proteger, el candado de Grupos de esta entrada sobra (`AccountEntryGroupsHold`).
            AccountEntryGroupsHold.releaseIfNoAdoptPending()
        }
        // El aviso de «Cancelar la activación» cuelga del `body` y no del botón: el botón sale del árbol en la misma
        // pasada en la que la fase deja de ofrecerlo, y un `.onChange` colgado de él no llegaba a correr (lo cazó la
        // review). Aquí sí baja el aviso si la máquina deja de ofrecer la salida con él abierto. Es un `.alert` y no un
        // `confirmationDialog` (card l4m0): el diálogo salía sin la salida de «no cancelar» (regla de `swiftui-ds.md`).
        .alert(L10n.Storage.Confirm.cancelMigrationTitle, isPresented: $confirmCancelAdopt) {
            Button(L10n.Storage.Confirm.cancelMigrationConfirm, role: .destructive) {
                confirmAdoptCancel()
            }
            Button(L10n.Storage.Confirm.cancelMigrationKeep, role: .cancel) {}
        } message: {
            if let controller = CloudMigrationController.shared {
                Text(StorageFailureCopyLogic.cancelMigrationBody(
                    isAdoptClaim: controller.isAdoptClaim, isAdoptEffectPending: controller.isAdoptEffectPending,
                    surface: .welcome))
            }
        }
        .onChange(of: offersAdoptCancel) { _, offers in
            if !offers { confirmCancelAdopt = false }
        }
        .interactiveDismissDisabled()
    }

    /// ¿Se deja iCloud aparte en vez de firmar? Solo si todavía no hay sesión —con una viva (la que trae la puerta de Grupos,
    /// o la de «¿Cargamos…?») ya no hay hoja que ahorrar, y decide el guard de siempre— y con las condiciones vivas de
    /// `WelcomeLeaveICloudBeforeSignIn`, leídas como las lee el guard cross-cuenta tras firmar (`runSignInFlow`) y la puerta
    /// que va a vaciar (`WelcomeGroupsGateView.cloudAccountEntryPhase`).
    ///
    /// **El alta también** (opción A de Jürgen, 2026-12-09, ticket `born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check`).
    /// Hasta ese día el alta se excluía porque no adopta, pero sí arma `.cloud` sobre lo que el espejo haya bajado del Apple ID
    /// del teléfono, y el primer drain lo subiría a la cuenta nueva: el corpus del dueño de ese iCloud en la cuenta de otra
    /// persona. Tras reabrir sin iCloud, la entrada vuelve por el acceso único con el mismo método, y para una cuenta que no
    /// existe ese acceso ofrece crearla («Vamos a crear tu cuenta»): no hace falta pantalla ni texto nuevo.
    private func leavesICloudAsideInsteadOfSigningIn() -> Bool {
        guard !CloudAuthService.shared.hasSession else { return false }
        let hasLocalData = hasLocalDataNow()
        guard hasLocalData else { return false }
        return WelcomeLeaveICloudBeforeSignIn.leavesICloudAsideFirst(
            hasLocalData: hasLocalData,
            restoreInProgress: ICloudRestoreSessionSignal.isRestoringNow,
            hasClaimSeal: CloudClaimActionStore.shared.hasAnyClaim(),
            asideExit: ICloudAsideEntryLogic.exit(
                exitCell: WelcomeGroupsGateView.exitCell(),
                copyChannel: WelcomeGroupsGateView.copyChannelNow,
                hasLegacyCloudKitGroups: CloudSessionSignOut.hasLegacyCloudKitGroupRows(context: modelContext)))
    }

    private func launchFlow(_ operation: @escaping @MainActor () async -> Void) {
        flowTask?.cancel()
        flowTask = Task { await operation() }
    }

    /// La entrada que manda AHORA. Es `entry` salvo que la pantalla se haya reencaminado a sí misma.
    ///
    /// **Los reencaminamientos son tres, y los tres salen de una pantalla sin nada comprometido.** El del bloque
    /// [I], `.notFound` → alta: quien entró por «Ya tengo cuenta» y no tiene ninguna consigue un botón que le
    /// crea la cuenta con el proveedor que ya eligió. Y los dos del paso 6, las salidas del mismatch: alta con
    /// el método que la persona usó, o re-entrada con el del faro. Los dos que llevan al alta solo existen si el
    /// teléfono puede darse de alta (`WelcomeNewOptionsGate.offersCloudSignUp`). Se hace con un `@State` y no re-presentando el cover con otro `entry` a propósito: el cover
    /// es el mismo, así que cambiarlo desde fuera dejaría la `phase` de esta pantalla en `.notFound` —el
    /// `@State` no se reinicia porque la identidad de la vista no cambia— y el usuario vería el mismo
    /// callejón. Y una vista hermana sería un segundo anchor, que es lo que el docblock de arriba prohíbe.
    private var activeEntry: Entry { entryOverride ?? entry }

    /// Cuál de las cinco puertas del ADR §7 es esta pantalla. Las dos que sirve están en la tabla con
    /// nombres propios porque su celda «nueva» es distinta: el alta la CREA, la re-entrada ofrece crearla.
    private var identityGate: CloudIdentityRoutingLogic.Gate {
        switch activeEntry {
        case .reentry:   return .welcomeExistingAccount
        // Paso 6: la persona tocó «Soy nuevo», y ésa es la puerta física. Hoy da los mismos destinos que la
        // de «Ya tengo cuenta» —la cuenta nueva se resuelve ANTES de la tabla, con el faro—; cuando el
        // ticket 8 separe los dos «solo grupos», le ofrecerá Yala completo a quien venía a estrenarlo.
        case .beaconRouted: return .welcomeFirstTimeCloud
        case .bornCloud: return .welcomeFirstTimeCloud
        // La vitrina es la puerta de quien viene a usar Yala entero: una cuenta que resulte ser solo de grupos recibe la
        // oferta de activarlo, como el alta desde «Es mi primera vez».
        case .unified: return .welcomeFirstTimeCloud
        }
    }

    /// Método con el que se va a firmar. En `.reentry` lo trae el `Entry`; en `.bornCloud` es el que
    /// el usuario acaba de tapear. El `?? .apple` no es una elección silenciosa: el flujo del alta no
    /// arranca sin pasar por un botón, y ese botón siempre escribe `chosenProvider`.
    private var provider: CloudSignInProvider {
        switch activeEntry {
        case .reentry(let p): return p
        case .beaconRouted(let accountProvider):
            return WelcomeAccountChoiceLogic.signInProvider(forBeaconAccount: accountProvider)
        case .bornCloud:      return chosenProvider ?? .apple
        case .unified(let p): return p
        }
    }

    /// Ruta que se registra con el consent (telemetría §j.4). El alta tiene la suya para que el
    /// dashboard pueda separar «cuánta gente entra a una cuenta que ya tenía» de «cuánta se da de alta».
    private var consentPath: CloudMigrationController.ConsentPath {
        switch activeEntry {
        case .reentry:   return .adopt
        // La entrada que encamina el faro es una re-entrada: su consentimiento es el del adopt, y el
        // dashboard la cuenta con quien entra a una cuenta que ya tenía, no con las altas.
        case .beaconRouted: return .adopt
        case .bornCloud: return .bornCloud
        // Su consentimiento no se enseña antes de firmar (va dentro de «Vamos a crear tu cuenta», que pasa al alta).
        case .unified: return .adopt
        }
    }

    /// M0 · quién ESCRIBE el registro GDPR del consent. Ninguna entrada al aceptar: la RE-ENTRADA conoce su
    /// ruta cuando decide el guard, DESPUÉS del sign-in, y escribir antes deja el epoch de la invitada en el iKV
    /// del DUEÑO. El ALTA tampoco (2026-11-06): su claim puede contestar `existing_stable` y seguir por ese mismo
    /// guard. Escribe el paso 5 de `BornCloudSignUpService` cuando el claim confirma una cuenta nueva.
    private var persistsConsentOnAccept: Bool {
        switch activeEntry {
        case .bornCloud: false
        case .reentry:   false
        // La entrada que encamina el faro ES una re-entrada: su ruta también la decide el guard DESPUÉS del
        // sign-in, así que tampoco escribe al aceptar.
        case .beaconRouted: false
        case .unified: false
        }
    }

    /// M0 · escribe el registro GDPR del consent SOLO si (a) la pantalla lo dejó pendiente —re-entrada—
    /// y (b) la ruta que decidió el guard cae en ESTE punto del flujo. La tabla vive en
    /// `CloudConsentRegistrationLogic`, así que llamar desde el punto equivocado es un no-op y no una
    /// fuga: la decisión no se re-deriva aquí.
    private func persistConsentIfDue(
        at point: CloudConsentRegistrationLogic.Placement,
        routedBy decision: CrossAccountEntryGuardLogic.Decision
    ) {
        CloudConsentRegistrationLogic.persistIfDue(
            at: point,
            routedBy: decision,
            pending: &consentPendingPersistence,
            persist: { CloudConsentRegistrar.register(now: consentAcceptedAt ?? .now) })
    }

    /// El registro del ALTA: lo llama `BornCloudSignUpService` solo cuando el claim confirma una cuenta nueva
    /// (`CloudConsentRegistrationLogic.bornCloudWritesConsent`), con el T0 de la aceptación.
    private func persistConsentForNewAccount() {
        CloudConsentRegistrationLogic.persistForNewAccount(pending: &consentPendingPersistence) {
            CloudConsentRegistrar.register(now: consentAcceptedAt ?? .now)
        }
    }

    /// Qué corre al aceptar el consent. Es el ÚNICO punto donde el flujo se bifurca por entrada.
    private func runFlowAfterConsent() async {
        switch activeEntry {
        case .reentry, .beaconRouted, .unified: await runSignInFlow(origin: .reentry)
        case .bornCloud:                        await runBornCloudFlow()
        }
    }

    /// ¿Se ofrece «Cancelar la activación» ahora? Con la barra en pantalla y la máquina en una fase que lo ofrece
    /// (`WelcomeAdoptCancel.offersCancel`), y sin una cancelación ya pedida.
    private var offersAdoptCancel: Bool {
        guard !cancelRequested, let controller = CloudMigrationController.shared else { return false }
        return WelcomeAdoptCancel.offersCancel(screenPhase: phase, canCancelMigration: controller.canCancelMigration)
    }

    /// Back solo en fases donde nada está comprometido; adopt en vuelo o relaunch = sin flecha. El adopt en vuelo tiene
    /// su salida propia, «Cancelar la activación» (`cancelAdoptButton`): la flecha saldría sin cancelar la máquina, y el
    /// re-kick la retomaría a su espalda.
    private var canGoBack: Bool {
        switch phase {
        // `.providerMismatch`: sesión ya soltada y sin claim — nada comprometido.
        // `.accountBlocked`: el claim fue RECHAZADO (403) — tampoco se creó nada, y sin retry ni
        // salida sería un callejón (mismo criterio que `.blockedForeignData`).
        // `.adoptExit`: el adopt ya salió —por su techo— y la máquina está en `failedRollback`: nada en vuelo, como `.error`.
        // `.lineageExit`: lo mismo; la flecha es la salida para elegir otra cuenta.
        case .intro, .notFound, .blockedForeignData, .error, .adoptExit, .lineageExit, .providerMismatch, .accountBlocked: true
        // Y23-02: nada comprometido. En «Vamos a crear tu cuenta» la sesión ya se soltó; en «¿Cargamos tus datos y
        // entramos?» sigue viva y la suelta `goBack()`.
        case .createAccount, .confirmLoad: true
        // `.creating`: el claim está en vuelo y puede CREAR la cuenta server-side — salir a mitad
        // dejaría al usuario sin saber si se dio de alta. Mismo criterio que `.checking`.
        // `.bornCloudReady` es terminal como `.relaunch`: la cuenta está creada y el par escrito.
        // `.reentryReady` lo es por la otra mitad del mismo hecho: la cuenta ya existía y es el ADOPT
        // el que terminó — el par está escrito y el motor corriendo, así que no hay a dónde volver.
        // `.signUpEnteredExistingAccount` es `.reentryReady` con otro título: mismo hecho, misma falta de vuelta.
        case .checking, .creating, .adopting, .waitingLeader, .relaunch, .bornCloudReady,
             .reentryReady, .signUpEnteredExistingAccount: false
        }
    }

    // MARK: - Contenido por fase

    /// **El intro tiene la forma de la referencia del 15-sep** (`WelcomeForm.swift`): titular sin
    /// logo y una tarjeta con lo que se pulsa. Las demás fases —progreso, error, relanzamiento— no son una
    /// pantalla de entrada y se quedan con el logo centrado de siempre.
    @ViewBuilder
    private var screen: some View {
        if phase == .intro {
            introContent
        } else if phase == .createAccount || phase == .confirmLoad {
            // Y23-02 · hojas con decisión y consentimiento: sin el logo grande, para que el botón quede a la vista.
            WelcomeFlowScreen { _ in
                VStack(spacing: 0) {
                    phaseContent
                        .padding(.top, DS.Spacing.xxl)
                    Spacer(minLength: DS.Spacing.xl)
                }
            }
        } else {
            WelcomeFlowScreen { logoTopSpacing in
                VStack(spacing: 0) {
                    Spacer(minLength: logoTopSpacing)

                    Image("YalaLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 128)
                        .colorMultiply(.white)
                        .accessibilityHidden(true)

                    Spacer(minLength: DS.Spacing.lg)

                    phaseContent

                    Spacer(minLength: DS.Spacing.xl)
                }
            }
        }
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch phase {
        case .intro:
            // Inalcanzable: `screen` pinta el intro por su cuenta, con la forma de entrada. Se deja el
            // `case` explícito en vez de un `default` para que una fase nueva siga obligando a decidir.
            EmptyView()
        case .createAccount:
            createAccountContent
        case .confirmLoad:
            confirmLoadContent
        case .checking:
            progressContent(L10n.Welcome.Cloud.checking, hint: nil, espera: .verificar)
        case .creating:
            progressContent(L10n.Welcome.BornCloud.creating, hint: nil, espera: .crear)
        case .adopting(let fraction):
            adoptingContent(fraction: fraction)
        case .waitingLeader:
            waitingLeaderContent
        case .relaunch:
            relaunchContent
        case .bornCloudReady:
            bornCloudReadyContent
        case .reentryReady:
            reentryReadyContent
        case .signUpEnteredExistingAccount:
            signUpEnteredExistingAccountContent
        case .notFound:
            notFoundContent
        case .providerMismatch(let exits):
            providerMismatchContent(exits)
        case .blockedForeignData:
            // La pantalla describe DOS mundos porque el detector no sabe distinguirlos: `hasLocalDataNow`
            // cuenta filas, así que dice «hay datos», nunca «hay datos de otro». El cuerpo habla del caso
            // dominante —datos de otro humano— y el hint nombra el otro, que es el que dejaba a una persona
            // sin salida: el dueño que restauró de iCloud y volvió atrás con el import a medias ve sus
            // PROPIAS filas contadas en su contra. El veredicto no se toca aquí (eso es
            // `ICloudRestoreSessionSignal`, la otra mitad); esto es que la pantalla deje de ser un callejón.
            VStack(spacing: DS.Spacing.lg) {
                messageContent(
                    icon: "lock.shield",
                    title: L10n.Welcome.Cloud.blockedTitle,
                    body: L10n.Welcome.Cloud.blockedBody)
                    // M4 · gancho de QA, hoy sin XCUITest y así declarado: llegar a esta fase exige un
                    // sign-in REAL con SIWA/Google sobre un device con corpus ajeno, y el simulador no
                    // firma. **Y desde el 2026-09-11 tampoco tiene gemela**: la puerta de Grupos-first
                    // dejó de bloquear por corpus —vuelve al neutro— así que este bloqueo se quedó como
                    // la única superficie del hecho «este dispositivo tiene datos de otra cuenta», y
                    // sigue vivo porque aquí sí hay alguien conectando una cuenta distinta. El
                    // identifier va puesto para que el device-QA pueda anclarse a él sin recompilar y
                    // para que el día que exista un seam de sign-in el test no dependa de texto
                    // localizado.
                    .accessibilityIdentifier("welcome_cloud_blocked_foreign_data")

                Text(L10n.Welcome.Cloud.blockedRestoreHint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.xl)

                // La flecha de la toolbar (`canGoBack` la incluye) sigue ahí, pero una pantalla que acaba
                // de bloquear la entrada a una cuenta no puede dejar su única salida en una esquina.
                YalaPrimaryButton(L10n.Welcome.Cloud.blockedBack) {
                    onBack()
                }
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("welcome_cloud_blocked_back")
            }
        case .error(let retryable):
            VStack(spacing: DS.Spacing.lg) {
                messageContent(
                    icon: "wifi.exclamationmark",
                    title: L10n.Welcome.Cloud.errorTitle,
                    body: L10n.Welcome.Cloud.errorBody)
                if retryable {
                    YalaPrimaryButton(L10n.Welcome.Cloud.retry) {
                        launchFlow { await runFlowAfterConsent() }
                    }
                    .padding(.horizontal, DS.Spacing.xl)
                    .accessibilityIdentifier("welcome_cloud_retry")
                }
            }
        case .adoptExit(let exit):
            // El motivo con el texto de Almacenamiento (ticket `welcome-adopt-effect-failure-has-no-reason-and-no-cancel`).
            // Icono de aviso y no de wifi: la causa puede ser del propio teléfono. «Reintentar» repite el sign-in, como `.error`.
            VStack(spacing: DS.Spacing.lg) {
                messageContent(
                    icon: "exclamationmark.triangle",
                    title: L10n.Welcome.Cloud.errorTitle,
                    body: StorageFailureCopyLogic.adoptExitMessage(exit) ?? L10n.Welcome.Cloud.errorBody)
                    .accessibilityIdentifier("welcome_cloud_adopt_exit")
                YalaPrimaryButton(L10n.Welcome.Cloud.retry) {
                    launchFlow { await runFlowAfterConsent() }
                }
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("welcome_cloud_retry")
            }
        case .lineageExit(let reason):
            // El relevo sin linaje (ticket `migration-takeover-uploads-without-a-lineage-check`), con las dos salidas que el
            // texto nombra: la flecha, al chooser, para entrar con otra cuenta; y «Reintentar», que repite el sign-in con la
            // misma y vuelve a comprobar el linaje —es como se recupera el teléfono del mismo iCloud cuyos datos aún no
            // habían llegado—. Icono de aviso y no de wifi: la causa no es la conexión.
            VStack(spacing: DS.Spacing.lg) {
                messageContent(
                    icon: "exclamationmark.triangle",
                    title: L10n.Welcome.Cloud.errorTitle,
                    body: StorageFailureCopyLogic.forwardLineageMessage(for: reason))
                    .accessibilityIdentifier("welcome_cloud_lineage_exit")
                YalaPrimaryButton(L10n.Welcome.Cloud.retry) {
                    launchFlow { await runFlowAfterConsent() }
                }
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("welcome_cloud_retry")
            }
        case .accountBlocked:
            // Icono de CUENTA y no de wifi: el 403 llega con la conexión perfectamente sana, y el copy
            // de `.error` —que empieza por «Revisa tu conexión»— mandaba a la gente a mirar su router.
            // Sin botón de reintentar a propósito: esperar no despierta una cuenta bloqueada.
            //
            // UX 2.2 · L6-9: el texto manda a escribir un correo y el correo no se podía tocar. Ahora el botón ES la
            // instrucción: abre el correo con el destinatario y el asunto puestos. La flecha de atrás sigue ahí.
            VStack(spacing: DS.Spacing.lg) {
                messageContent(
                    icon: "person.crop.circle.badge.xmark",
                    title: L10n.Welcome.Cloud.accountBlockedTitle,
                    body: L10n.Welcome.Cloud.accountBlockedBody(AppConstants.supportEmail))
                    .accessibilityIdentifier("welcome_cloud_account_blocked")
                if let mailURL = SupportMailLinkLogic.url(
                    to: AppConstants.supportEmail, subject: L10n.UXLote6.accountBlockedMailSubject) {
                    YalaPrimaryButton(L10n.UXLote6.writeToSupport, icon: "envelope.fill") {
                        openURL(mailURL)
                    }
                    .padding(.horizontal, DS.Spacing.xl)
                    .accessibilityIdentifier("welcome_cloud_account_blocked_write")
                }
            }
        }
    }

    @ViewBuilder
    private var introContent: some View {
        switch activeEntry {
        case .reentry, .beaconRouted: reentryIntro
        case .bornCloud:              bornCloudIntro
        // Y23-02: el acceso único no tiene intro —el botón ya se tocó en la vitrina—; mientras abre la hoja del sistema
        // se ve la verificación.
        case .unified:
            WelcomeFlowScreen { logoTopSpacing in
                VStack(spacing: 0) {
                    Spacer(minLength: logoTopSpacing)
                    progressContent(L10n.Welcome.Cloud.checking, hint: nil, espera: .verificar)
                    Spacer(minLength: DS.Spacing.xl)
                }
            }
        }
    }

    /// A5 · intro del ALTA. Los dos métodos con prominencia EQUIVALENTE (guideline 4.8, patrón
    /// apilado de `StorageSignInChooserView`): aquí el usuario no re-entra a nada, elige con qué
    /// nace su cuenta.
    ///
    /// W4 (decisión del owner 2026-08-11, puntos 15 y 16): por eso los dos botones dicen CREAR
    /// —`.signUp` en los dos, el del sistema y el nuestro— y la nota es la del alta y no la de la
    /// re-entrada. La compartían, y su primera mitad («entra con el mismo método que usaste») no
    /// significa nada para quien no ha usado ninguno: lo que sí informa aquí es la segunda, que la
    /// cuenta queda ligada al método que elija.
    private var bornCloudIntro: some View {
        WelcomeFormScreen(title: L10n.Welcome.BornCloud.title, subtitle: L10n.Welcome.BornCloud.subtitle) {
            VStack(spacing: DS.Spacing.md) {
                AppleSignInButton(type: .signUp) {
                    DS.Haptic.selection()
                    beginBornCloudSignUp(with: .apple)
                }
                .frame(height: WelcomeFormLayout.buttonHeight)
                .accessibilityIdentifier("welcome_borncloud_signup_apple")

                GoogleSignInButton(variant: .light, purpose: .signUp) {
                    DS.Haptic.selection()
                    beginBornCloudSignUp(with: .google)
                }
                .frame(height: WelcomeFormLayout.buttonHeight)
                .accessibilityIdentifier("welcome_borncloud_signup_google")

                // Decisión A de Jürgen (2026-10-19): la misma frase y key que Ajustes. La cuenta no queda «ligada al método»:
                // con el mismo correo, Apple y Google abren la misma cuenta (medido en el backend, L20-9).
                Text(L10n.Settings.yalaAccountLinkingNote)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            .welcomeFormCard()
        }
        // SIN identifier de contenedor a propósito: uno aplicado al `VStack` PISA el de sus hijos
        // —medido con `snapshot_ui`: los dos botones salían como `welcome_borncloud_intro` y sus
        // propios ids no existían en el árbol— y dejaría el XCUITest sin poder targetearlos
        // (`.claude/rules/testing.md`). La pantalla se identifica por sus botones.
    }

    /// Fija el método y abre el consent. **No firma nada**: el sign-in vive detrás del `onAccept`
    /// del sheet, que es lo que mantiene el orden consent → sign-in.
    private func beginBornCloudSignUp(with provider: CloudSignInProvider) {
        chosenProvider = provider
        // El alta deja iCloud aparte antes de nada, y aquí antes del consentimiento, que si no se pediría dos veces (antes
        // y después de reabrir): el acceso único lo lleva dentro de «Vamos a crear tu cuenta».
        if leavesICloudAsideInsteadOfSigningIn() {
            onLeaveICloudAside(provider)
            return
        }
        showConsent = true
    }

    private var reentryIntro: some View {
        WelcomeFormScreen(
            // UX 2.2 · L6-8: quien llega por el faro tocó «Es mi primera vez»; el título dice lo que pasó («ya hay una
            // cuenta con este Apple ID») en vez de mandarle a entrar en algo que no sabe que tiene.
            title: isBeaconRouted ? L10n.UXLote6.beaconTitle : L10n.Welcome.Cloud.title,
            subtitle: reentrySubtitle.text,
            subtitleIdentifier: reentrySubtitle.identifier
        ) {
            VStack(spacing: DS.Spacing.md) {
                // W4: aquí la cuenta YA existe ⇒ el verbo es iniciar sesión, en los dos botones.
                switch provider {
                case .apple:
                    AppleSignInButton(type: .signIn) {
                        DS.Haptic.selection()
                        showConsent = true
                    }
                    .frame(height: WelcomeFormLayout.buttonHeight)
                    .accessibilityIdentifier("welcome_cloud_signin_button")
                case .google:
                    GoogleSignInButton(variant: .light, purpose: .signIn) {
                        DS.Haptic.selection()
                        showConsent = true
                    }
                    .frame(height: WelcomeFormLayout.buttonHeight)
                    .accessibilityIdentifier("welcome_cloud_signin_button_google")
                }
                // Nota §13 del primer sign-in (AMBOS providers). Desde la decisión A de Jürgen (2026-10-19), la frase de
                // Ajustes: con el mismo correo, Apple y Google abren la misma cuenta.
                Text(L10n.Settings.yalaAccountLinkingNote)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                // **Paso 6 · el faro ENCAMINA, no decide** (ADR §10). Solo en la entrada a la que llevó el faro:
                // quien entró por la card «Ya tengo cuenta» dijo que tenía una, y si no la tiene, «No
                // encontramos una cuenta» ya le ofrece crearla cuando el teléfono puede darse de alta.
                // Dentro de la tarjeta, tras el «o» y con CONTORNO (referencia del 15-sep): es la otra salida,
                // a la vista, y encaminar sigue siendo lo que se propone —el botón de marca va lleno—.
                if isBeaconRouted {
                    WelcomeFormSeparator()
                    WelcomeFormButton(title: L10n.Welcome.Cloud.createAnother, weight: .outline) {
                        onCreateAnotherAccount()
                    }
                    .accessibilityIdentifier("welcome_cloud_create_another")
                    // L6-8: crear otra no borra la que ya existe, y la persona tiene que saberlo antes de tocarlo.
                    Text(L10n.UXLote6.beaconCreateAnotherNote)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("welcome_cloud_create_another_note")
                }
            }
            .welcomeFormCard()
        }
    }

    /// ¿Esta pantalla la abrió el faro? Se lee de `activeEntry` y no de `entry`: si la pantalla se reencaminó
    /// a sí misma (al alta, o a entrar con otro método desde el mismatch), la oferta ya no aplica.
    private var isBeaconRouted: Bool {
        if case .beaconRouted = activeEntry { return true }
        return false
    }

    /// El subtítulo del intro de re-entrada. **El encaminado por el faro dice de dónde viene** (decisión de
    /// Jürgen 2026-09-09: «nombra el proveedor y nada más», sin correo); con el método desconocido, la variante
    /// genérica — jamás se afirma un método que el faro no dice.
    ///
    /// El nombre sale de `accountProvider` —lo que dice el FARO— y nunca de `provider`, que ya lleva el
    /// fallback a Apple del botón: tomarlo de ahí haría decir «creada con Apple» a un faro sin método. El
    /// identificador separa las dos variantes para que el XCUITest pueda verlo sin leer texto localizado.
    private var reentrySubtitle: (text: String, identifier: String) {
        if case .beaconRouted(let accountProvider) = activeEntry {
            guard let name = ProviderMismatchLogic.displayName(forProvider: accountProvider?.rawValue) else {
                return (L10n.Welcome.Cloud.beaconOriginGeneric, "welcome_cloud_beacon_origin_generic")
            }
            return (L10n.Welcome.Cloud.beaconOrigin(name), "welcome_cloud_beacon_origin")
        }
        let subtitle = provider == .google ? L10n.Welcome.Cloud.subtitleGoogle : L10n.Welcome.Cloud.subtitle
        return (subtitle, "welcome_cloud_reentry_subtitle")
    }

    /// **Paso 6 · el mismatch ya no es una pared** (ADR 2026-09-09 §10). Informa con qué método se creó la
    /// cuenta que recuerda el faro y ofrece las DOS salidas del veredicto: entrar con ese método, o crear una
    /// cuenta con el que la persona acaba de usar. La flecha de atrás sigue (`canGoBack`), pero ya no es la
    /// única forma de avanzar.
    ///
    /// **La de crear pasa por la puerta del alta** (`WelcomeNewOptionsGate.offersCloudSignUp`, la de la card «Tu cuenta
    /// en la nube»). Sin ella —un teléfono sin App Attest, o el kill del alta— queda una sola salida hacia delante, la de
    /// entrar, y el cuerpo («Tu cuenta de Yala se creó con …») sigue siendo cierto.
    ///
    /// Botones de MARCA con su verbo por salida: el del método del faro dice INICIAR SESIÓN (esa cuenta
    /// existe) y el del método usado dice CREAR (con él no la hay). Es la única pantalla del Welcome con un
    /// verbo distinto en cada botón, y a propósito: son dos acciones distintas.
    ///
    /// El identificador del mensaje va SOLO en su bloque: puesto en el contenedor pisaría el de los botones
    /// (`.claude/rules/testing.md`).
    private func providerMismatchContent(_ exits: ProviderMismatchLogic.Exits) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            messageContent(
                icon: "person.crop.circle.badge.exclamationmark",
                title: L10n.Welcome.Cloud.providerMismatchTitle,
                body: providerMismatchBody(exits))
                .accessibilityIdentifier("welcome_cloud_provider_mismatch")
            VStack(spacing: DS.Spacing.md) {
                // Las acciones toman el método de `exits` y no un literal por `case`: así un botón no puede firmar
                // con un método distinto del que pinta (lente C de la review).
                switch exits.signInWith {
                case .apple:
                    AppleSignInButton(type: .signIn) {
                        DS.Haptic.selection()
                        signInWithAccountMethod(exits.signInWith, from: exits)
                    }
                    .frame(height: 50)
                    .accessibilityIdentifier("welcome_cloud_mismatch_sign_in")
                case .google:
                    GoogleSignInButton(variant: .light, purpose: .signIn) {
                        DS.Haptic.selection()
                        signInWithAccountMethod(exits.signInWith, from: exits)
                    }
                    .frame(height: 50)
                    .accessibilityIdentifier("welcome_cloud_mismatch_sign_in")
                }
                // La salida de CREAR pasa por la puerta del alta; la de entrar, no: entrar a una cuenta que ya existe es
                // otra decisión.
                if WelcomeNewOptionsGate.offersCloudSignUp {
                    switch exits.createWith {
                    case .apple:
                        AppleSignInButton(type: .signUp) {
                            DS.Haptic.selection()
                            switchToSignUp(with: exits.createWith)
                        }
                        .frame(height: 50)
                        .accessibilityIdentifier("welcome_cloud_mismatch_create")
                    case .google:
                        GoogleSignInButton(variant: .light, purpose: .signUp) {
                            DS.Haptic.selection()
                            switchToSignUp(with: exits.createWith)
                        }
                        .frame(height: 50)
                        .accessibilityIdentifier("welcome_cloud_mismatch_create")
                    }
                }
            }
            .padding(.horizontal, DS.Spacing.xl)
        }
    }

    /// Body del mismatch R9: con provider CONOCIDO interpola su nombre visible; nil o
    /// desconocido → copy genérico (jamás interpolar un rawValue del wire en UI).
    private func providerMismatchBody(_ exits: ProviderMismatchLogic.Exits) -> String {
        // El método elegido es siempre uno de los dos conocidos (`createWith` sale de la sesión que se acaba de firmar).
        let chosen = exits.createWith == .apple ? "Apple" : "Google"
        if let name = ProviderMismatchLogic.displayName(forProvider: exits.accountProvider?.rawValue) {
            return L10n.Welcome.Cloud.providerMismatchBody(accountProvider: name, chosenProvider: chosen)
        }
        return L10n.Welcome.Cloud.providerMismatchBodyGeneric(chosenProvider: chosen)
    }

    /// «Iniciar sesión con <método del faro>», desde el mismatch. **Sin volver a pedir el consentimiento**
    /// (Paso 0, D6): es la MISMA ruta —entrar a una cuenta que existe— que la persona acaba de consentir, y
    /// su registro sigue pendiente hasta que el guard cross-cuenta decida (`consentPendingPersistence`). Solo
    /// cambia el método: la pantalla pasa a una re-entrada EXPLÍCITA con él y relanza el flujo, que empieza
    /// por firmar.
    ///
    /// **Si la persona cancela la hoja de Apple o de Google, vuelve a ESTA pantalla** (lente A de la review):
    /// `ensureSignedIn` la dejaría en el intro de una re-entrada normal, sin «Crear cuenta con…» y pidiéndole
    /// otra vez el consentimiento.
    ///
    /// Dos defensas para un mismatch que llegara desde el ALTA, hoy inalcanzable (la variante B del claim es
    /// solo de la re-entrada) pero mapeado por `BornCloudSignUpFlow`: el alta NO suelta la sesión, así que se
    /// suelta aquí antes de firmar —si no, `ensureSignedIn` reusaría la de Google para «entrar con Apple»—; y
    /// si su consentimiento ya se escribió, fue para OTRA ruta, así que el del adopt se vuelve a pedir.
    private func signInWithAccountMethod(_ method: CloudSignInProvider, from exits: ProviderMismatchLogic.Exits) {
        // Y23-02 · en el acceso único no hay consentimiento antes de firmar: el otro método sigue el mismo recorrido
        // («¿Cargamos…?» lleva el suyo), y cancelar la hoja del sistema devuelve a esta pantalla, no a la vitrina.
        if isUnifiedAccess {
            entryOverride = .unified(method)
            loadConfirmed = false
            cancelRestores = .providerMismatch(exits)
            launchFlow {
                if CloudAuthService.shared.hasSession { await CloudAuthService.shared.signOut() }
                await runSignInFlow(origin: .reentry)
            }
            return
        }
        entryOverride = .reentry(method)
        let consentStillPending = consentPendingPersistence
        launchFlow {
            if CloudAuthService.shared.hasSession { await CloudAuthService.shared.signOut() }
            guard consentStillPending else {
                phase = .intro
                showConsent = true
                return
            }
            await runSignInFlow(origin: .reentry)
            if phase == .intro { phase = .providerMismatch(exits) }
        }
    }

    /// **Bloque [I] + paso 6** · reencamina ESTA pantalla al alta con el método ya elegido y abre su
    /// consentimiento. La usan las dos salidas que crean cuenta —el CTA de «No encontramos una cuenta» y el
    /// «Crear cuenta con…» del mismatch— y es UNA función para que no diverjan.
    ///
    /// **Aquí no se vuelve a preguntar si el teléfono puede darse de alta**: las dos salidas solo se pintan dentro de la
    /// puerta del alta (`WelcomeNewOptionsGate.offersCloudSignUp`), y un guard en esta función dejaría un botón muerto el
    /// día que pintar y pulsar no coincidieran. Por eso toda llamada nueva va dentro de esa puerta, y
    /// `WelcomeNewChooserWiringTests` lo exige a cada llamada del fichero.
    ///
    /// La sesión ya se soltó en las dos (`signOut()` en la rama de cuenta nueva) y **se queda soltada**: lo
    /// que viaja al alta es el método, no la sesión — dejarla viva haría que un «atrás» + otra card la
    /// reusara (`ensureSignedIn` salta con `hasSession`) y la persona entraría con una cuenta que no eligió.
    /// La fase vuelve al intro para que cerrar el consentimiento aterrice en el intro del ALTA, con sus dos
    /// botones, y no otra vez en la pantalla de la que se sale.
    ///
    /// **vb1f (opción C): con Google, viaja también la credencial** (`pendingGoogleCredential`, recogida antes de soltar
    /// la sesión): lo que no se repite es la hoja de Google. No hace falta tocarla aquí: `ensureSignedIn` la gasta en el
    /// siguiente inicio de sesión y solo si es de Google, así que si la persona cierra el consentimiento y elige Apple en
    /// el intro del alta, se descarta sin usarse.
    ///
    /// **Y el consentimiento tampoco se repite si ya se aceptó en esta pasada** (lote decidido 2.2 · 15): es el mismo texto
    /// que la persona aceptó hace un momento antes de «Entrar con…». Su registro sigue PENDIENTE y lo escribe el alta
    /// cuando el claim confirme una cuenta nueva —la regla vive en `CloudConsentRegistrationLogic`—, así que el alta
    /// arranca sin pasar por el intro y sin escribir nada aquí.
    private func switchToSignUp(with signUpProvider: CloudSignInProvider) {
        chosenProvider = signUpProvider
        entryOverride = .bornCloud
        phase = .intro
        switch CloudConsentRegistrationLogic.signUpSwitch(consentAcceptedThisPass: consentAcceptedThisPass) {
        case .askConsent:
            showConsent = true
        case .alreadyAccepted:
            MetricsService.cloudConsentAccepted(path: CloudMigrationController.ConsentPath.bornCloud.rawValue)
            launchFlow { await runBornCloudFlow() }
        }
    }

    /// La Gota en las esperas de entrar a la cuenta (card YAL-728); con la mascota apagada, la ruedita y la barra de siempre.
    private var conMascota: Bool { appPreferences.muestraMascota(en: .bienvenida) }

    private func progressContent(_ text: String, hint: String?, espera: EsperaDeCuenta) -> some View {
        VStack(spacing: DS.Spacing.md) {
            if conMascota {
                EsperaDeCuentaConGota(espera: espera, texto: text)
                    .cercaDelLogo()
            } else {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.4)
                Text(text)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }
            if let hint {
                Text(hint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.xl)
            }
        }
    }

    private func adoptingContent(fraction: Double) -> some View {
        VStack(spacing: DS.Spacing.md) {
            if conMascota {
                EsperaDeCuentaConGota(espera: .conectar(fraction), texto: L10n.Welcome.Cloud.adopting)
            }
            ProgressView(value: fraction)
                .tint(.white)
                .padding(.horizontal, DS.Spacing.xl)
            // UX 2.2 · L6-13. Decidido por la sesión: la opción B pedía las cifras en vivo de Restaurar, pero aquí no
            // suben (el adopt no baja filas: las trae el primer pull, ya con esta pantalla desmontada; review del
            // 2026-10-17). Lo que sí avanza es la barra, así que se dice en número: «45 %».
            Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                .font(DS.Typography.subheadline.monospacedDigit())
                .foregroundStyle(.white.opacity(0.8))
                .contentTransition(.numericText())
                .accessibilityIdentifier("welcome_cloud_adopt_percent")
            if !conMascota {
                Text(L10n.Welcome.Cloud.adopting)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }
            if adoptSlowHintVisible {
                Text(L10n.Welcome.Cloud.adoptingHint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.xl)
                    .accessibilityIdentifier("welcome_cloud_adopt_slow_hint")
            }
            // #36 (H1): pre-espera de quiescencia en curso (hasta 300s) — estado honesto,
            // misma key que la card de Almacenamiento. Leer la propiedad @Observable en
            // body registra la dependencia.
            if CloudMigrationController.shared?.resumeWaitingForImport == true {
                Text(L10n.Storage.Progress.waitingImport)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.xl)
                    .accessibilityIdentifier("welcome_cloud_adopt_waiting_import")
            }
            // H-2026-07-17-5: autos agotados sin avance → Retomar manual (el poll sigue
            // vivo: un avance por otro camino —p.ej. rekick de foreground— lo oculta solo).
            if autoResumeState.showManualRetry {
                YalaPrimaryButton(L10n.Welcome.Cloud.retry) {
                    launchFlow { await retryAdoptResume() }
                }
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.top, DS.Spacing.sm)
                .accessibilityIdentifier("welcome_cloud_adopt_retry")
            }
            if offersAdoptCancel, let controller = CloudMigrationController.shared {
                cancelAdoptButton(controller)
            }
            // Card l4m0: entre «Sí, cancelar» y volver al inicio el traspaso termina su paso en curso. Sin esto la barra
            // se quedaba sin botón ni texto, y parecía que la cancelación no había hecho nada.
            if cancelRequested {
                Text(L10n.Welcome.Cloud.cancelling)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                    .accessibilityIdentifier("welcome_cloud_adopt_cancelling")
            }
        }
        .cercaDelLogo(aire: conMascota ? CercaDelLogo.aireConBarra : 0)
        .accessibilityIdentifier("welcome_cloud_adopting")
        .task {
            // La pista sale si la conexión sigue aquí pasado el plazo. La `.task` muere con la pantalla, así que una
            // conexión que termina antes no la enseña nunca.
            do {
                try await Task.sleep(for: WelcomeAdoptSlowHint.delay)
            } catch {
                return
            }
            adoptSlowHintVisible = true
        }
        .onDisappear { adoptSlowHintVisible = false }
    }

    /// «Cancelar la activación» durante el adopt (ticket `welcome-adopt-effect-failure-has-no-reason-and-no-cancel`,
    /// decisión de Jürgen del 2026-09-23). El MISMO gesto que Almacenamiento: su predicado (`canCancelMigration`), su
    /// diálogo (en el `body`), su cuerpo por fase y su `cancelMigration()`. Del cuerpo, la segunda frase es propia
    /// (`surface: .welcome`, ticket `welcome-adopt-cancel-dialog-says-from-here`): al confirmar se vuelve al selector. Deshabilitado con trabajo en vuelo, como allí,
    /// y atenuado entonces: con el color puesto a mano SwiftUI no lo atenúa solo, y parecía activo sin hacer nada.
    private func cancelAdoptButton(_ controller: CloudMigrationController) -> some View {
        Button(L10n.Storage.Progress.cancelMigration) {
            confirmCancelAdopt = true
        }
        .font(DS.Typography.subheadline)
        .foregroundStyle(.white.opacity(cancelAdoptEnabled(controller) ? 0.8 : 0.4))
        .disabled(!cancelAdoptEnabled(controller))
        .accessibilityIdentifier("welcome_cloud_adopt_cancel")
    }

    /// El criterio de Almacenamiento (`MigrationImportWaitLogic.cancelEnabled`): también durante la pre-espera del import,
    /// que `cancelMigration` corta (ticket `migration-exits-stay-disabled-during-the-import-pre-wait`).
    private func cancelAdoptEnabled(_ controller: CloudMigrationController) -> Bool {
        MigrationImportWaitLogic.cancelEnabled(
            isWorking: controller.isWorking, waitingForImport: controller.resumeWaitingForImport,
            cancelling: controller.isCancellingMigration, adoptEffectPending: controller.isAdoptEffectPending)
    }

    /// «Sí, cancelar». El «sí» se apunta también en disco (card 0f7h): si Yala se cierra antes de que aterrice, el arranque
    /// siguiente lo honra en vez de retomar el traspaso.
    private func confirmAdoptCancel() {
        cancelRequested = true
        WelcomeAdoptInFlight.markCancelRequested()
        launchFlow { await cancelAdopt() }
    }

    /// Cancela y vuelve a mirar. **El poll se para ANTES** (`launchFlow` cancela el task viejo) y vuelve DESPUÉS: quien
    /// decide si la cancelación aterrizó es él, en cada vuelta (`cancelLanded`), porque puede aterrizar ahora o en una
    /// pasada posterior si la pre-espera del import venció.
    private func cancelAdopt() async {
        guard let controller = CloudMigrationController.shared else { return }
        await controller.cancelMigration()
        guard !Task.isCancelled else { return }
        await pollAdoptProgress()
    }

    /// ¿Aterrizó la cancelación que pidió la persona? La huella la lee `WelcomeAdoptCancel.afterCancel`.
    private func cancelLanded(_ controller: CloudMigrationController) -> Bool {
        cancelRequested && WelcomeAdoptCancel.afterCancel(
            journaledPhase: controller.journaledPhase, adoptEffectJournaled: controller.adoptEffectJournaled,
            adoptClaimExit: controller.adoptClaimExit, journalUnreadable: controller.isJournalUnreadable) == .back
    }

    private var waitingLeaderContent: some View {
        VStack(spacing: DS.Spacing.lg) {
            messageContent(
                icon: "iphone.gen3.radiowaves.left.and.right",
                title: L10n.Welcome.Cloud.waitingTitle,
                body: L10n.Welcome.Cloud.waitingBody)
            YalaPrimaryButton(L10n.Welcome.Cloud.retry) {
                // En el ALTA no hay máquina de migración que pollear: lo que se reintenta es el
                // CLAIM, idempotente por contrato (§f.1, el re-claim del mismo device colapsa a
                // `created`). Llamar a `pollLeader()` aquí conduciría una máquina que born-cloud no
                // tiene y dejaría la pantalla clavada.
                switch activeEntry {
                case .reentry, .beaconRouted, .unified: launchFlow { await retryLeaderPoll() }
                case .bornCloud:                        launchFlow { await runBornCloudFlow() }
                }
            }
            .padding(.horizontal, DS.Spacing.xl)
            Button(L10n.Welcome.Cloud.continueToApp) {
                onFinishedToApp()
            }
            .font(DS.Typography.subheadline)
            .foregroundStyle(.white.opacity(0.8))
            .accessibilityIdentifier("welcome_cloud_continue_to_app")
        }
    }

    /// UX 2.2 · L6-7: el mismo mensaje de «reabre Yala» que el del Welcome (`WelcomeRelaunchMessage`), con la
    /// instrucción de cerrarla del todo: este terminal NO se cierra solo al ir a inicio (ver su docblock).
    private var relaunchContent: some View {
        WelcomeRelaunchMessage(kind: .cloudAccount)
            .accessibilityIdentifier("welcome_cloud_relaunch")
    }

    /// R2 · el alta terminó y NO hay nada que reabrir. Es una pantalla de continuidad, no una terminal de
    /// espera: por eso lleva CTA y no un texto pasivo. El copy no promete sincronización todavía —el motor
    /// acaba de arrancar— sino que la cuenta está lista, que es lo único medido en este instante.
    private var bornCloudReadyContent: some View {
        // La cuenta acaba de crearse y aún faltan las tres preguntas: «Creamos tu cuenta» y lo que sigue, no «¡Tu cuenta
        // está lista!» (Jürgen, 13-nov).
        readyContent(id: "welcome_born_cloud_ready", title: L10n.UnifiedAccess.createdTitle,
                     body: L10n.UnifiedAccess.createdBody, action: onBornCloudCompleted)
    }

    /// R3 · la RE-ENTRADA terminó y no hay nada que reabrir. **Misma pantalla que el alta y a propósito**
    /// —mismo copy, mismo icono, mismo botón— porque el hecho que anuncia es el mismo: la cuenta quedó
    /// lista en este proceso. Lo único que cambia es a dónde lleva el botón.
    ///
    /// `onFinishedToApp` y NO `onBornCloudCompleted`: quien re-entra ya tiene `hasCompletedOnboarding`
    /// marcado por `onAdoptStarted` —que existe justamente para que el seed del onboarding no corra sobre
    /// una cuenta existente— así que su siguiente pantalla es la app. Es también el destino EXACTO al que
    /// llegaba antes de este chip: tras el relanzamiento, `checkInitialSyncState` ve el flag puesto y sale
    /// por `runReturningUserPostChecks` sin pasar por `presentNextOnboardingScreen`. El chip le ahorra el
    /// relanzamiento sin cambiarle el destino, que era la condición de la decisión del 6-sep.
    private var reentryReadyContent: some View {
        readyContent(id: "welcome_reentry_ready", title: L10n.Welcome.BornCloud.readyTitle, action: onFinishedToApp)
    }

    /// El ALTA terminó dentro de una cuenta que ya existía (`.signUpEnteredExistingAccount`). La pantalla de la re-entrada,
    /// con su salida, y un título que dice lo que pasó: «Ya tenías una cuenta, has entrado en ella» (decisión de Jürgen del
    /// 2026-10-07). El cuerpo se queda: «todo lo que registres se guardará en tu cuenta» sigue siendo cierto.
    private var signUpEnteredExistingAccountContent: some View {
        readyContent(id: "welcome_signup_existing_account_ready",
                     title: L10n.Welcome.BornCloud.readyExistingAccountTitle, action: onFinishedToApp)
    }

    /// El cuerpo compartido de las terminales de «listo». **Una sola definición a propósito:** son la
    /// MISMA pantalla para el usuario y lo que las separa es a dónde va su botón y, en el alta que entró en una
    /// cuenta ya creada, el título (`.signUpEnteredExistingAccount`). Duplicar el layout
    /// dejaba dos copias del mismo copy que divergirían al primer retoque — que es exactamente la clase de
    /// deriva que el ticket de este chip vino a corregir en otro sitio.
    ///
    /// El identificador de accesibilidad SÍ es distinto por terminal: el device-QA necesita distinguirlas,
    /// porque el defecto que se comprueba ahí es precisamente cuál de las dos salidas se tomó.
    ///
    /// El título lo pasa quien llama: el alta que entró en una cuenta ya creada no puede decir «¡Tu cuenta está lista!».
    private func readyContent(id: String, title: String, body bodyText: String = L10n.Welcome.BornCloud.readyBody,
                              action: @escaping () -> Void) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(.white.opacity(0.9))
                .accessibilityHidden(true)
            Text(title)
                .font(DS.Typography.title2)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(bodyText)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.xl)
            YalaPrimaryButton(L10n.Welcome.BornCloud.readyCta, action: action)
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("\(id)_cta")
        }
        .accessibilityIdentifier(id)
    }

    /// «No encontramos una cuenta». **El botón de crearla pasa por la puerta del alta**, la misma de la card «Tu cuenta en
    /// la nube» (`WelcomeNewOptionsGate.offersCloudSignUp`). Sin ella —un teléfono sin App Attest, o el kill del alta— el
    /// botón principal es «Volver», el mismo del bloqueo por datos de otra cuenta, y lleva a donde la flecha: decisión de
    /// Jürgen del 2026-09-16, para que la pantalla no vuelva a ser el callejón con la salida en una esquina que el bloque
    /// [I] quitó. El copy no promete crear nada, así que sigue siendo cierto con cualquiera de los dos botones.
    ///
    /// El identificador del mensaje va SOLO en su bloque: puesto en el contenedor pisaría el de los botones
    /// (`.claude/rules/testing.md`).
    private var notFoundContent: some View {
        VStack(spacing: DS.Spacing.lg) {
            messageContent(
                icon: "person.crop.circle.badge.questionmark",
                title: L10n.Welcome.Cloud.notFoundTitle,
                body: L10n.Welcome.Cloud.notFoundBody)
                .accessibilityIdentifier("welcome_cloud_not_found")
            if WelcomeNewOptionsGate.offersCloudSignUp {
                YalaPrimaryButton(L10n.Welcome.Cloud.notFoundCta) {
                    DS.Haptic.selection()
                    // El proveedor se captura ANTES de reencaminar —el argumento se evalúa antes de que la función
                    // toque nada—: `provider` se deriva de `activeEntry`, y en cuanto el override dice `.bornCloud`
                    // pasa a leer `chosenProvider`. Leído después, caería en el `?? .apple` y mandaría a Apple a
                    // quien acababa de entrar con Google.
                    switchToSignUp(with: provider)
                }
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("welcome_cloud_not_found_cta")
            } else {
                YalaPrimaryButton(L10n.Welcome.Cloud.blockedBack) {
                    onBack()
                }
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("welcome_cloud_not_found_back")
            }
        }
    }

    // MARK: - Y23-02 · acceso único

    /// La pantalla la abrió el acceso único de la vitrina. Se lee de `entry` (no de `activeEntry`): cuando pasa al alta
    /// o a entrar con el otro proveedor sigue siendo el mismo recorrido, y sus salidas siguen volviendo a la vitrina.
    private var isUnifiedAccess: Bool {
        if case .unified = entry { return true }
        return false
    }

    /// La hoja del sistema se canceló en el acceso único: vuelve a la pantalla desde la que se lanzó, o a la vitrina si
    /// era la primera. Con «Vamos a crear tu cuenta» se restaura también el proveedor (la hoja era la del otro).
    private func cancelUnifiedSignIn() {
        guard let restore = cancelRestores else { return onBack() }
        // Con «Vamos a crear tu cuenta» vuelve también su proveedor. La sesión ya se soltó al cambiar de método, así que
        // «Crear mi cuenta» abrirá la hoja una vez (`ensureSignedIn`).
        if restore == .createAccount { entryOverride = cancelRestoresEntry }
        phase = restore
        cancelRestores = nil
        cancelRestoresEntry = nil
    }

    /// El otro proveedor: el que el aviso de antes de crear propone.
    private var otherProvider: CloudSignInProvider { provider == .apple ? .google : .apple }

    /// La acción del «Volver» de la barra, o `nil` en las fases sin vuelta.
    private var backAction: (() -> Void)? {
        guard canGoBack else { return nil }
        return { goBack() }
    }

    /// «Volver» de la barra. Desde «¿Cargamos tus datos y entramos?» suelta la sesión que abrió esta pantalla: la persona
    /// no entró a nada.
    private func goBack() {
        guard isUnifiedAccess else { return onBack() }
        leaveUnifiedAccess()
    }

    /// Salir del acceso único sin haber entrado a nada: se suelta la sesión, sea de esta pasada o una que quedó viva de
    /// un intento anterior (review adversarial: con la sesión viva, el siguiente «Entrar con Google» reusaba la de
    /// Apple sin enseñar la hoja). En el acceso único no hay sesión legítima que conservar al volver a la vitrina.
    private func leaveUnifiedAccess() {
        launchFlow {
            if CloudAuthService.shared.hasSession { await CloudAuthService.shared.signOut() }
            onBack()
        }
    }

    /// La salida de «Usar otra cuenta» de las dos hojas del acceso único (`WelcomeUseAnotherAccount`).
    private var useAnotherAccountExit: WelcomeUseAnotherAccount.Exit {
        WelcomeUseAnotherAccount.exit(provider: provider,
                                      appleWebSignInEnabled: CloudRemoteFlags.appleWebSignInEnabled)
    }

    /// **«Usar otra cuenta» abre otra cuenta en el acto** (ticket `other-account-sign-in-bounces-to-welcome`): suelta la
    /// sesión verificada y vuelve a firmar con el mismo proveedor —Google enseña su selector de cuentas; Apple, por la web,
    /// deja escribir otro Apple ID—, sin pasar por la vitrina. Cancelar esa hoja vuelve a la vitrina: la sesión de antes
    /// ya se soltó, así que no queda una hoja a la que volver.
    private func useAnotherAccount() {
        let exit = useAnotherAccountExit
        guard exit != .onlyTheOtherProvider else { return enterWithOtherProvider() }
        loadConfirmed = false
        verifiedEmail = nil
        cancelRestores = nil
        cancelRestoresEntry = nil
        signsInWithAppleOnTheWeb = exit == .appleOnTheWeb
        launchFlow {
            if CloudAuthService.shared.hasSession { await CloudAuthService.shared.signOut() }
            await runSignInFlow(origin: .reentry)
        }
    }

    /// La salida de texto de las dos hojas: «Usar otra cuenta», u «Otra cuenta de Apple» cuando lo que se abre es Apple
    /// por la web. Apple sin la web no la lleva: en su sitio va la nota de que Apple usa el Apple ID de este teléfono, y la
    /// salida es «Entrar con Google» (`useAnotherAccountExit`).
    @ViewBuilder
    private func useAnotherAccountControls(id: String, offersOtherProviderButton: Bool) -> some View {
        switch useAnotherAccountExit {
        case .signInAgain:
            textExit(L10n.UnifiedAccess.useAnotherAccount, id: id) { useAnotherAccount() }
        case .appleOnTheWeb:
            textExit(L10n.Storage.SignIn.anotherAppleID, id: id) { useAnotherAccount() }
        case .onlyTheOtherProvider:
            Text(L10n.Storage.MigrateBlock.appleSameAccountNote)
                .font(DS.Typography.caption)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("\(id)_apple_note")
            if offersOtherProviderButton {
                WelcomeFormButton(title: L10n.Showcase.enterWithGoogle, weight: .outline) {
                    DS.Haptic.selection()
                    enterWithOtherProvider()
                }
                .accessibilityIdentifier("\(id)_google")
            }
        }
    }

    /// El correo de la etiqueta. **El de la sesión primero**: Apple solo entrega el correo en la primera autorización, así
    /// que el capturado falta en cada entrada posterior y la etiqueta decía «Apple» donde con Google sale el correo (E10 del
    /// recorrido del 13-nov). La sesión lo trae siempre, como en «Tu cuenta de Yala». Solo para pintar: nada decide con él.
    static func verifiedAccessEmail() -> String? {
        let fromSession = CloudAuthService.shared.sessionEmail?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let fromSession, !fromSession.isEmpty { return fromSession }
        return CloudAuthService.shared.capturedEmail()
    }

    /// La etiqueta del acceso verificado: el correo si el proveedor lo dio, y si no, el proveedor.
    private var verifiedAccessTag: some View {
        HStack(spacing: DS.Spacing.xs) {
            Image(systemName: provider == .apple ? "apple.logo" : "person.crop.circle")
                .accessibilityHidden(true)
            Text(verifiedEmail ?? (provider == .apple ? "Apple" : "Google"))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(DS.Typography.caption)
        .foregroundStyle(.white.opacity(0.8))
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.xs)
        .background(.white.opacity(0.1), in: Capsule())
    }

    /// **«Vamos a crear tu cuenta»** (SPEC Y23-02): el consentimiento de la nube va EN esta hoja —los tres puntos de
    /// `CloudConsentView`, su pie y la política—, y «Crear mi cuenta» es la aceptación explícita: se registra igual que
    /// la del consentimiento de siempre (pendiente hasta que el claim confirme la cuenta nueva). Antes del botón, la nota de
    /// que con el mismo correo Apple y Google abren la misma cuenta, y con otro correo otra, con su salida («Entrar con …»).
    /// Es lo que hace el servidor (GoTrue enlaza las identidades por correo verificado, medido el 16-jul y en E10 del
    /// 13-nov) y lo que decidió Jürgen el 13-nov: hasta ese día la nota decía «con Apple sería una cuenta nueva».
    private var createAccountContent: some View {
        VStack(spacing: DS.Spacing.lg) {
            verifiedAccessTag
            messageContent(icon: "sparkles", title: L10n.UnifiedAccess.createTitle, body: L10n.UnifiedAccess.createBody)
                .accessibilityIdentifier("welcome_cloud_create_account")
            consentCard(id: "welcome_cloud_create_consent")

            Text(L10n.UnifiedAccess.sameEmailNote)
                .font(DS.Typography.caption)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("welcome_cloud_create_other_provider_note")

            VStack(spacing: DS.Spacing.sm) {
                // La salida al alta va detrás de su puerta, como las otras tres (la fase solo existe con ella abierta,
                // pero la regla es por posición: `WelcomeAccountChoiceLogicTests.everySignUpExit_isBehindTheSignUpGate`).
                if WelcomeNewOptionsGate.offersCloudSignUp {
                    YalaPrimaryButton(L10n.Welcome.Cloud.notFoundCta) {
                        DS.Haptic.selection()
                        let signUpProvider = provider
                        acceptConsentInThisSheet()
                        switchToSignUp(with: signUpProvider)
                    }
                    .accessibilityIdentifier("welcome_cloud_create_account_cta")
                }
                WelcomeFormButton(title: otherProvider == .apple ? L10n.Showcase.enterWithApple
                                                                 : L10n.Showcase.enterWithGoogle,
                                  weight: .outline) {
                    DS.Haptic.selection()
                    enterWithOtherProvider()
                }
                .accessibilityIdentifier("welcome_cloud_create_other_provider")
                // La hoja conserva la sesión del acceso verificado: «Usar otra cuenta» la suelta y abre otra en el acto.
                // «Entrar con …» ya está encima, así que Apple sin la web solo añade la nota.
                useAnotherAccountControls(id: "welcome_cloud_create_use_another", offersOtherProviderButton: false)
            }
            .padding(.horizontal, DS.Spacing.xl)
        }
    }

    /// El consentimiento de la nube dentro de las hojas del acceso único: los tres puntos, el pie y la política de
    /// `CloudConsentView`, con los mismos textos (el contrato es el de `CloudConsentText.version`). El botón principal de
    /// cada hoja es su aceptación explícita.
    private func consentCard(id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text(L10n.UXLote6.consentLead)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.white.opacity(0.75))
            ForEach(Self.consentPoints, id: \.title) { point in
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    Image(systemName: point.icon)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(Color.neonCyan)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(point.title).font(DS.Typography.subheadlineEmphasized).foregroundStyle(.white)
                        Text(point.detail).font(DS.Typography.caption).foregroundStyle(.white.opacity(0.7))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            Button {
                openURL(AppConstants.privacyURL)
            } label: {
                Text(L10n.Storage.Consent.privacyLink)
                    .font(DS.Typography.caption.weight(.medium))
                    .foregroundStyle(Color.neonCyan)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .padding(DS.Spacing.lg)
        .welcomeFlowCard(radius: DS.Radius.xl)
        .padding(.horizontal, DS.Spacing.lg)
        .accessibilityIdentifier(id)
    }

    /// **«¿Cargamos tus datos y entramos?»** (SPEC Y23-02): la cuenta existe; se confirma antes de traer nada.
    private var confirmLoadContent: some View {
        VStack(spacing: DS.Spacing.lg) {
            verifiedAccessTag
            messageContent(icon: "person.crop.circle.badge.checkmark",
                           title: L10n.UnifiedAccess.existsTitle, body: L10n.UnifiedAccess.existsBody)
                .accessibilityIdentifier("welcome_cloud_confirm_load")
            // Traer los datos de la cuenta a este teléfono también es un consentimiento (review adversarial): el de
            // siempre, el «único paso que no se recorta» del alta y la re-entrada.
            consentCard(id: "welcome_cloud_confirm_load_consent")
            VStack(spacing: DS.Spacing.sm) {
                YalaPrimaryButton(L10n.UnifiedAccess.loadAndEnter) {
                    DS.Haptic.selection()
                    confirmLoadAndEnter()
                }
                .accessibilityIdentifier("welcome_cloud_confirm_load_cta")
                useAnotherAccountControls(id: "welcome_cloud_confirm_load_use_another", offersOtherProviderButton: true)
            }
            .padding(.horizontal, DS.Spacing.xl)
        }
    }

    private func textExit(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.white.opacity(0.85))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// «Crear mi cuenta» acepta el consentimiento de esta hoja, con su hora, y el alta con el mismo proveedor.
    /// El registro GDPR queda PENDIENTE y lo escribe el paso 5 de `BornCloudSignUpService` cuando el claim confirma la
    /// cuenta nueva, como el del consentimiento de siempre (`CloudConsentRegistrationLogic.bornCloudWritesConsent`).
    private func acceptConsentInThisSheet() {
        consentAcceptedThisPass = true
        consentAcceptedAt = .now
        consentPendingPersistence = true
    }

    /// «Entrar con …» desde «Vamos a crear tu cuenta»: la misma verificación con el otro proveedor.
    private func enterWithOtherProvider() {
        let other = otherProvider
        let previousOverride = entryOverride
        entryOverride = .unified(other)
        loadConfirmed = false
        verifiedEmail = nil
        // Cancelar la hoja del otro proveedor vuelve a «Vamos a crear tu cuenta» con el proveedor de antes.
        cancelRestores = .createAccount
        cancelRestoresEntry = previousOverride
        launchFlow {
            if CloudAuthService.shared.hasSession { await CloudAuthService.shared.signOut() }
            await runSignInFlow(origin: .reentry)
        }
    }

    /// «Cargar mis datos y entrar»: vuelve a pasar por la verificación con la sesión viva (no se pide otra vez la hoja
    /// del sistema) y ahora sí conduce el guard cross-cuenta y el adopt.
    private func confirmLoadAndEnter() {
        // La hoja lleva el consentimiento de la nube (review adversarial): «Cargar mis datos y entrar» es su aceptación,
        // con su hora, y la escribe el guard cross-cuenta antes del adopt (`persistConsentIfDue(at: .beforeAdopt)`).
        // Sin esto el paso 5-bis del adopt subía `now()` como fecha de un consentimiento que nadie vio.
        consentAcceptedThisPass = true
        consentAcceptedAt = .now
        consentPendingPersistence = true
        MetricsService.cloudConsentAccepted(path: CloudMigrationController.ConsentPath.adopt.rawValue)
        loadConfirmed = true
        launchFlow { await runSignInFlow(origin: .reentry) }
    }

    private struct ConsentPoint {
        let icon: String
        let title: String
        let detail: String
    }

    /// Los tres puntos de `CloudConsentView`, con los mismos textos: el contrato es el de `CloudConsentText.version`.
    private static var consentPoints: [ConsentPoint] {
        [
            ConsentPoint(icon: "server.rack", title: L10n.UXLote6.consentServersTitle,
                         detail: L10n.Storage.Consent.pointServers),
            ConsentPoint(icon: "photo.on.rectangle", title: L10n.UXLote6.consentPhotosTitle,
                         detail: L10n.Storage.Consent.pointPhotos),
            // En el alta y la entrada del Welcome no se nombra iCloud (Jürgen, 13-nov): el punto de siempre sin «Sin
            // depender de iCloud», y sin el pie de «Puedes volver a tu iCloud». No cambia el contrato (`CloudConsentText`):
            // ni qué sale, ni quién lo lee, ni dónde se guarda.
            ConsentPoint(icon: "key.fill", title: L10n.UXLote6.consentAccessTitle,
                         detail: L10n.UnifiedAccess.consentAccessDetail),
        ]
    }

    private func messageContent(icon: String, title: String, body bodyText: String) -> some View {
        VStack(spacing: DS.Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundStyle(.white.opacity(0.8))
                .accessibilityHidden(true)
            Text(title)
                .font(DS.Typography.title3)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.lg)
            Text(bodyText)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.xl)
        }
    }

    // MARK: - Flujo

    /// Sign-in con el método elegido. Devuelve `false` cuando NO hay que seguir (y deja la fase ya
    /// puesta). Extraído para que el alta y la re-entrada compartan literalmente los mismos catches
    /// —incluida la asimetría Apple/Google, que no es cosmética— en vez de tener dos copias que se
    /// separen a la primera.
    private func ensureSignedIn() async -> Bool {
        // El canal de Grupos espera a que el adopt decida (ticket `adopt-lineage-block-shows-connecting-for-fifteen-minutes`):
        // se arma ANTES de abrir la sesión, porque cualquier disparador del canal (primer plano, la pestaña montada) correría
        // en cuanto la sesión exista. Sin sesión, con el comodín.
        AccountEntryGroupsHold.arm(sub: CloudAuthService.shared.currentUserID)
        // Retry con sesión ya viva (falló solo el paso siguiente): no re-pedir Face ID.
        guard !CloudAuthService.shared.hasSession else { return true }
        // vb1f: la credencial de Google que ya dio esta pantalla sirve a ESTE inicio de sesión y a ninguno más.
        let reusable = GoogleCredentialReuseLogic.credentialForNextSignIn(
            pendingGoogleCredential, provider: provider, now: Date())
        pendingGoogleCredential = nil
        let appleOnTheWeb = signsInWithAppleOnTheWeb && provider == .apple
        signsInWithAppleOnTheWeb = false
        do {
            try await CloudAuthService.shared.signIn(with: provider, reusingGoogleCredential: reusable,
                                                     appleOnTheWeb: appleOnTheWeb)
            sessionOpenedHere = true
            return true
        } catch CloudAuthError.cancelled {
            // Cancel EXPLÍCITO (Google) → volver al intro en silencio (el user re-tapea). Y23-02: el acceso único no
            // tiene intro, así que vuelve a la vitrina, que es donde se tocó.
            if isUnifiedAccess { cancelUnifiedSignIn(); return false }
            phase = .intro
            return false
        } catch {
            #if DEBUG
            print("WelcomeCloudSignInView: sign-in \(provider.rawValue) falló/cancelado: \(error)")
            #endif
            switch provider {
            case .apple:
                // BYTE-IDÉNTICO con hoy: ASAuthorization no distingue cancel de fallo →
                // volver al intro sin alarma. Y23-02: el acceso único vuelve a la vitrina.
                if isUnifiedAccess { cancelUnifiedSignIn(); return false }
                phase = .intro
            case .google:
                // Google SÍ distingue (el cancel ya salió arriba): esto es fallo REAL
                // (red/SDK/exchange) → error visible con retry.
                phase = .error(retryable: true)
            }
            return false
        }
    }

    // MARK: - A5 · el alta born-cloud

    /// El encadenado del ALTA, y **el orden ES el contrato**: sign-in (el consent ya se aceptó, es
    /// quien invoca esto) → claim → par `.cloud` + terminal de relanzamiento.
    ///
    /// Lo que NO hace, y no por olvido: no marca los flags de onboarding (el onboarding NORMAL corre
    /// después del relanzamiento — `hasShownWelcomeChooser` ya quedó `true`, así que
    /// `presentNextOnboardingScreen` va directo a `OnboardingView`), no journalea ninguna fase (el
    /// journal se queda en `notStarted`, que YA es estable para el runtime) y no conduce ninguna
    /// máquina de migración: en born-cloud no hay corpus que mover.
    private func runBornCloudFlow() async {
        // La misma puerta para las entradas que llegan aquí sin pasar por el intro (el consentimiento ya aceptado de
        // `switchToSignUp`, «Reintentar»). Con la sesión viva no hay hoja que ahorrar y contesta que no.
        if leavesICloudAsideInsteadOfSigningIn() {
            onLeaveICloudAside(provider)
            return
        }
        phase = .creating
        guard await ensureSignedIn() else { return }

        let service = BornCloudSignUpService(session: LiveCloudSessionProvider())
        switch BornCloudSignUpFlow.step(for: await service.signUp(
            registerConsentForNewAccount: { persistConsentForNewAccount() })) {
        case .activateStorageAndRelaunch:
            // m387 · el alta creó la cuenta de quien está delante, y desde R2 sobre un montaje neutro no relanza: sin
            // esto, el consentimiento de Grupos esperaba a la pestaña o a un arranque.
            GroupsConsentRegistrar.shared.sealAfterSessionAccepted()
            // El par se escribe ANTES de sembrar nada — en born-cloud es trivialmente cierto porque
            // no hay nada pre-relanzamiento que sembrar. La primitiva DEVUELVE la fase terminal;
            // jamás mata el proceso.
            //
            // R2: qué terminal sale de ahí lo decide el TESTIGO de mount de este proceso, no la pantalla.
            // Se le pasa desde aquí (y no lo lee la primitiva por dentro) para que la decisión sea
            // inyectable y su tabla, testeable sin montar un container.
            phase = service.activateBornCloudStorage(
                mountedDecision: SwiftDataConfiguration.personalStoreMountedDecision,
                context: modelContext)
        case .continueAsReturningUser:
            // Variante A de §f.1: la cuenta ya estaba poblada ⇒ **NO se siembra**. Con la sesión ya
            // viva, `runSignInFlow` salta el sign-in y sigue por el returning-user que YA existe
            // (`exists` → guard cross-cuenta → adopt). Sin cover nuevo y sin pantalla nueva.
            //
            // El origen viaja para que la terminal lo diga: la persona pidió crear una cuenta y ha entrado en la que ya
            // tenía (ticket `born-cloud-signup-lands-on-existing-account-silently`).
            await runSignInFlow(origin: .signUpFoundExistingAccount)
        case .show(let terminal):
            phase = terminal
        case .releaseSessionAndShowError:
            // 401: soltar la sesión ANTES de mostrar el error, o el retry la reusaría muerta.
            await CloudAuthService.shared.signOut()
            phase = .error(retryable: true)
        }
    }

    // MARK: - Re-entrada (H4)

    /// `origin` no tiene valor por defecto a propósito: cada llamador dice de dónde viene el adopt, y solo el alta que
    /// encontró la cuenta ya creada pasa `.signUpFoundExistingAccount`.
    private func runSignInFlow(origin: WelcomeAdoptOrigin) async {
        adoptOrigin = origin
        // Fallo 2 del 13-nov: con el corpus del iCloud privado en el teléfono, se deja aparte ANTES de firmar
        // (`WelcomeLeaveICloudBeforeSignIn`). Firmando primero, la vuelta al neutro purgaba la sesión y tras reabrir había
        // que volver a firmar. Aquí lo cubre para todas las entradas que firman: la vitrina, «Usar otra cuenta», «Entrar
        // con …» y los botones del intro.
        if leavesICloudAsideInsteadOfSigningIn() {
            onLeaveICloudAside(provider)
            return
        }
        phase = .checking
        guard await ensureSignedIn() else { return }

        guard let userID = CloudAuthService.shared.currentUserID else {
            phase = .error(retryable: true)
            return
        }

        // **El descubrimiento va por `CloudIdentityDiscovery`, el motor del bloque [I].** Antes esta función
        // tenía su propia copia de la secuencia —pedir el JWT, `GET /account/exists`, cachear el tipo— y la
        // puerta de Grupos la suya: dos sitios donde el mismo hecho se averigua y se guarda, y ya guardaban
        // distinto (uno por `AccountKindLogic.snapshotToPersist`, que NO pisa con un `kind` ausente, y el
        // otro escribiendo el snapshot a pelo). El motor conserva por dentro `CloudWelcomeSignInFlow.route`,
        // así que la tabla que traduce el wire sigue siendo la misma y sus tests siguen valiendo. Y sigue
        // construyendo `CloudAccountClient` SIN `attestProvider` a propósito: `/account/exists` va por
        // `requireUser` y es PRE-SESIÓN por definición (`.claude/rules/gateway-attest.md`).
        //
        // Paso 6: el método se le pasa al motor desde AQUÍ, que acaba de firmar con él, y no se deja que lo lea
        // del Keychain: una escritura fallida de `storedProvider` dejaría el de una sesión anterior, y con él la
        // prueba de Apple del faro huérfano podría borrar el faro de una cuenta viva (lente B de la review).
        let firmadoCon = provider
        switch await CloudIdentityDiscovery(sessionProviderName: { firmadoCon.rawValue }).discover(gate: identityGate) {
        case .discovered(.newAccount, _, _):
            // Guard R9 SUB-FIRST (sesión 2, H4): antes del `.notFound` engañoso, consultar el
            // faro del device — si la cuenta nube de este Apple ID se creó con OTRO método y
            // este sub NO la matchea, lo probable es "método equivocado", no "sin cuenta".
            //
            // Paso 6: si el faro apuntaba a una cuenta que esta respuesta PRUEBA borrada, el motor ya lo
            // limpió (`CloudIdentityDiscovery`), así que aquí se lee apagado y sale el `.notFound` honesto. Y
            // el mismatch que queda ya no es una pared: lleva sus dos salidas.
            let beacon = CloudBeacon()
            let verdict = ProviderMismatchLogic.decide(
                accountExists: false,
                beaconLinked: beacon.isCloudAccountLinked,
                beaconAccountHash: beacon.accountHash,
                beaconProvider: beacon.linkedProvider,
                sessionSubHash: CloudBeacon.hash(userID),
                sessionProvider: provider)
            // vb1f: las dos salidas de aquí llevan al alta con el método que se acaba de usar (`switchToSignUp`). La
            // credencial de Google se recoge ANTES de soltar la sesión —`signOut()` la olvida— para que el alta no
            // vuelva a pedirla. La SESIÓN no viaja, solo la credencial: lo que sigue de abajo no cambia.
            verifiedEmail = Self.verifiedAccessEmail()
            let nextPhase: CloudWelcomeSignInPhase
            switch verdict {
            case .mismatch(let exits): nextPhase = .providerMismatch(exits)
            case .proceed:
                nextPhase = UnifiedAccessLogic.phaseWithoutAccount(isUnifiedAccess: isUnifiedAccess,
                                                                   offersSignUp: WelcomeNewOptionsGate.offersCloudSignUp)
            }
            // **Y23-02 · «Vamos a crear tu cuenta» conserva la sesión** (review adversarial): soltarla obligaba a Apple a
            // enseñar su hoja otra vez al tocar «Crear mi cuenta», y la segunda autorización ya no trae nombre ni correo
            // (Apple los da solo la primera vez, y `signOut()` borra los capturados). Sus salidas la sueltan
            // (`goBack`, «Usar otra cuenta», «Entrar con …»), y el alta la reusa (`ensureSignedIn`).
            if nextPhase != .createAccount {
                // vb1f: las dos salidas de aquí llevan al alta con el método que se acaba de usar (`switchToSignUp`). La
                // credencial de Google se recoge ANTES de soltar la sesión —`signOut()` la olvida— para que el alta no
                // vuelva a pedirla. La SESIÓN no viaja, solo la credencial: lo que sigue de abajo no cambia.
                pendingGoogleCredential = CloudAuthService.shared.takeGoogleCredentialForReuse()
                // Sin claim no se creó NADA server-side; soltar la sesión SIEMPRE (no dejar el
                // sign-in colgado) — también en mismatch (jamás dejar un sub huérfano vivo).
                await CloudAuthService.shared.signOut()
            }
            switch verdict {
            case .mismatch(let exits):
                MetricsService.cloudSignInProviderMismatch()
                phase = .providerMismatch(exits)
            case .proceed:
                // Y23-02 · el acceso único no dice «No encontramos una cuenta»: ofrece crearla con el consentimiento en
                // la misma hoja. Sin la puerta del alta, el «No encontramos» de siempre, con su «Volver».
                phase = nextPhase
            }
        case .unavailable(let retryable):
            phase = .error(retryable: retryable)
        case .discovered(let discovery, _, _):
            // El tipo de cuenta ya lo cacheó el motor: es el único punto de la app donde el backend lo dice
            // antes de que la sesión esté en marcha.
            //
            // **Bloque [I]**: aquí es donde el tipo de cuenta por fin elige pantalla. Hasta hoy esta rama
            // iba SIEMPRE al adopt, así que quien solo tenía grupos acababa con Yala completo montado.
            //
            // El estado del dispositivo se PREGUNTA, no se asume. La versión anterior lo cableaba a
            // «móvil limpio» justificándolo con «esta pantalla solo se alcanza desde el Welcome, y el
            // Welcome solo se muestra con el onboarding sin completar» — y ese razonamiento lo rompió el
            // propio bloque [I]: `adoptCompleteAccountFromGroups` presenta este cover desde la puerta de
            // GRUPOS, donde el onboarding sí puede estar completado. `nil` en la cuenta asociada porque
            // esta puerta no puede saberlo y la tabla no se lo pregunta.
            let destino = CloudIdentityRoutingLogic.destination(
                gate: identityGate,
                discovery: discovery,
                deviceState: deviceStateNow(),
                isAssociatedGroupsAccount: nil)
            switch destino {
            case .enterGroupsOnly, .enterGroupsOnlyOfferingFullActivation:
                // La cuenta existe y solo lleva grupos: **no se adopta**. La sesión se queda VIVA —es la
                // suya y la mini-app la necesita— y el recorrido sigue por la cadena de Grupos, que ya
                // sabe pedir lo que falte en este dispositivo. Los dos destinos comparten rama porque van al
                // mismo sitio; lo único que los separa es la oferta de «Activar Yala completo» al terminar
                // (paso 8), y viaja como argumento.
                // m387 · la puerta acepta la sesión: es la de quien sigue a Grupos.
                GroupsConsentRegistrar.shared.sealAfterSessionAccepted()
                // Sin adopt: la persona viene a usar sus grupos, y el canal tiene que poder arrancar ya. Se arranca aquí porque
                // el primer plano que lo habría arrancado al volver de la hoja del proveedor lo frenó el candado, y la cadena de
                // Grupos lee lo que el canal bajó (el nombre de quien vuelve, `ReturningGroupsMemberLogic`).
                AccountEntryGroupsHold.clear()
                GroupsSyncClient.shared.startIfEligible(context: modelContext, trigger: "account-entry-groups-only")
                onEnterGroupsOnly(destino == .enterGroupsOnlyOfferingFullActivation, sessionOpenedHere)
                return
            // `.adoptAsComplete` es el destino NORMAL de esta puerta: sigue al guard cross-cuenta y al
            // adopt de abajo, intactos. Los demás son inalcanzables aquí con `exists == true` —lo afirma
            // `soloTresDestinosSalenDelWelcome`, que solo permite estos tres— y comparten rama porque, si
            // algún día saliera otro, caer en el camino de HOY es no-regresión y no silencio.
            case .adoptAsComplete,
                 .createCompleteAccountThenPersonalOnboarding, .adoptAsCompleteAndOpenGroups,
                 .continueGroupsSetup, .associateGroupsAccount, .offerSignUpNoAccountFound,
                 .blockedAccountIsComplete, .blockedAnotherGroupsAccountAssociated,
                 .cutoverPrivateToCloud, .promoteAssociatedAccountThenCutover:
                break
            }
            // Y23-02 · «¿Cargamos tus datos y entramos?» antes de conducir nada. Confirmar vuelve a pasar por aquí
            // (`confirmLoadAndEnter`) con la sesión viva y la respuesta del servidor fresca.
            if UnifiedAccessLogic.asksBeforeLoading(isUnifiedAccess: isUnifiedAccess, loadConfirmed: loadConfirmed,
                                                    origin: origin) {
                verifiedEmail = Self.verifiedAccessEmail()
                phase = .confirmLoad
                return
            }
            let sameAccountClaimExists = CloudClaimActionStore.shared.action(forUserID: userID) != nil
            // **Sobre un teléfono que ya está en la nube no se adopta sin el sello de esta cuenta** (ticket
            // `adopt-over-a-device-already-in-cloud-mode-has-no-exit`, opción A de Jürgen). Ese adopt quedaba pendiente para
            // siempre, sin «Cancelar» ni techo. Se para con el bloqueo de siempre, que vuelve al elector, y desde ahí
            // «Empezar de cero» deja el teléfono recién instalado. Con el sello de esta cuenta sigue como hoy.
            let refusesAdoptOverCloud = AdoptOverCloudGuardLogic.refusesAdopt(
                persistedMode: StorageModePersistence.read(), sameAccountClaimExists: sameAccountClaimExists)
            if refusesAdoptOverCloud {
                MetricsService.canary(.adoptOverCloudRefused)
            }
            let decision: CrossAccountEntryGuardLogic.Decision = refusesAdoptOverCloud ? .blockedForeignData : CrossAccountEntryGuardLogic.decide(
                hasLocalData: hasLocalDataNow(),
                sameAccountClaimExists: sameAccountClaimExists,
                // Se lee AQUÍ y no se cachea: el mirror puede asentar entre que se monta la pantalla y
                // que el usuario firma, y con el import ya asentado sus filas dejan de ser «las que
                // estoy bajando». Mismo criterio que `hasLocalDataNow`, que es un closure por eso mismo.
                restoreInProgress: ICloudRestoreSessionSignal.isRestoringNow)
            switch decision {
            case .blockedForeignData:
                // M0: aquí NO se escribe el consent — la tabla dice `.never`. La sesión se descarta sin
                // dejar rastro en el device y el registro GDPR real de esa cuenta vive en SU backend;
                // escribirlo antes de saber la ruta era el bug del chip (caía en el iKV del dueño).
                await CloudAuthService.shared.signOut()
                // **Opción B (2026-11-10)**: si lo que hay es el corpus del iCloud privado y tiene copia en iCloud, no
                // se bloquea —ni al dueño ni al teléfono ajeno, que el guard no sabe distinguir—: se deja en iCloud sin
                // tocar y se entra a la cuenta en un teléfono neutro. Se mide DESPUÉS de soltar la sesión, con la celda
                // que el cierre privado va a encontrar. Sin copia, o con el teléfono en la nube, el bloqueo de siempre.
                switch ICloudAsideEntryLogic.exit(
                    exitCell: WelcomeGroupsGateView.exitCell(),
                    copyChannel: WelcomeGroupsGateView.copyChannelNow,
                    hasLegacyCloudKitGroups: CloudSessionSignOut.hasLegacyCloudKitGroupRows(context: modelContext)) {
                case .leaveICloudAside:
                    onLeaveICloudAside(provider)
                case .staysBlocked:
                    phase = .blockedForeignData
                }
            case .proceed:
                // M0: la ruta ya se conoce y es la del PROPIO dueño ⇒ el epoch se escribe AQUÍ, antes de
                // arrancar la máquina: el paso 5-bis de `adoptBackendAccount` re-emite el epoch
                // PERSISTIDO y sin él cae al fallback `now()`, que es la hora de FIN del adopt.
                persistConsentIfDue(at: .beforeAdopt, routedBy: decision)
                onAdoptStarted()
                phase = .adopting(fraction: 0)
                // Detector de aparcada FRESCO por adopt (un retry tras `.error` no debe
                // heredar attempts/showManualRetry del ciclo anterior).
                autoResumeState = WelcomeAdoptAutoResume.State()
                lastObservedPhase = nil
                cancelRequested = false
                WelcomeAdoptInFlight.clearCancelRequest()
                await driveWhilePolling {
                    await CloudMigrationController.shared?.startAdoptWithExistingSession(
                        sessionOpenedByThisAttempt: sessionOpenedHere)
                }
            }
        }
    }
    /// Deriva la fase de pantalla del uiState de la máquina cada segundo
    /// (molde del refresh de StorageSettingsView) hasta un estado terminal.
    /// H-2026-07-17-5: además DETECTA el drive aparcado (transient a mitad de página →
    /// `startAdoptWithExistingSession` retornó con el journal transicional) y re-conduce
    /// solo por el MISMO camino del boot/rekick (`resumeIfNeeded`, guard de reentrada A2).
    /// El `await` del auto-resume es ESTRUCTURADO dentro del task del poll: el cancel de
    /// onDisappear le propaga igual que al sleep (sin Tasks huérfanos). Durante el drive
    /// del resume el poll no tickea (UI congelada en la última fase) — paridad con el
    /// drive inicial, y la pre-espera larga la cubre el hint `resumeWaitingForImport`.
    private func pollAdoptProgress() async {
        guard let controller = CloudMigrationController.shared else {
            phase = .error(retryable: true)
            return
        }
        while true {
            controller.refresh()
            // La cancelación que pidió la persona, en cuanto aterrice: al chooser. Va ANTES del mapeo, que pintaría el
            // `.idle` que deja como `.adopting(0)` con un «Retomar» que volvería a reclamar la cuenta.
            if cancelLanded(controller) {
                // Card xhbn: la sesión se suelta ANTES de cerrar la pantalla. Cerrarla suelta el candado de Grupos
                // (`onDisappear`), y con la sesión viva el canal bajaba los grupos de la cuenta cancelada.
                if WelcomeAdoptCancel.releasesSessionAfterCancel(
                    isUnifiedAccess: isUnifiedAccess, hasSession: CloudAuthService.shared.hasSession) {
                    await CloudAuthService.shared.signOut()
                }
                onBack()
                return
            }
            // `nil` = el journal no se dejó leer en este tick: la pantalla se queda como estaba y el poll sigue. El
            // detector de aparcada corre igual, con la fase que se está pintando; su `resumeIfNeeded` no decide nada sin
            // journal.
            guard let next = CloudWelcomeSignInFlow.phase(
                for: controller.uiState,
                claimBlocker: controller.claimBlocker,
                adoptClaimExit: controller.adoptClaimExit,
                forwardStepExit: controller.forwardStepExitReason,
                origin: adoptOrigin) else {
                await evaluateAutoResume(controller: controller, screenPhase: phase)
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return  // task cancelada (view desmontada)
                }
                continue
            }
            // Review adversarial: con el drive en vuelo, un final de fallo es del intento de ANTES (el `failedRollback` que el
            // «Reintentar» todavía no repuso, un bloqueo del claim anterior). Antes el sondeo empezaba al volver el drive y no
            // podía verlo; ahora corre a la vez, así que se espera a que el drive diga lo suyo.
            if controller.isWorking, CloudWelcomeSignInFlow.isFailureTerminal(next) {
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                continue
            }
            // Card jxbp: la barra no retrocede cuando un reintento del efecto vuelve a empezar por su primer paso.
            if case .adopting(let now) = next, case .adopting(let before) = phase {
                phase = .adopting(fraction: AdoptEffectProgress.displayed(previous: before, next: now))
            } else {
                phase = next
            }
            switch next {
            case .relaunch, .error, .adoptExit, .lineageExit:
                return
            case .reentryReady, .signUpEnteredExistingAccount:
                // Terminal de ÉXITO del adopt sin relanzamiento. Para igual que `.relaunch`, y el
                // motivo de nombrarla explícitamente es que antes este caso LLEGABA como `.relaunch`:
                // dejarla caer al `default` mantendría el poll vivo a 1 Hz por debajo de una pantalla
                // terminal, reasignando `phase` y refetcheando el outbox en cada tick.
                return
            case .accountBlocked:
                // Terminal: el poll para. Seguir tickeando solo repetiría un claim que el backend ya
                // rechazó, y el auto-resume gastaría sus intentos contra una puerta cerrada.
                return
            case .waitingLeader:
                return
            default:
                break
            }
            await evaluateAutoResume(controller: controller, screenPhase: next)
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return  // task cancelada (view desmontada)
            }
        }
    }

    /// Un tick del detector de aparcada (lógica pura en `WelcomeAdoptAutoResume`).
    private func evaluateAutoResume(
        controller: CloudMigrationController,
        screenPhase: CloudWelcomeSignInPhase
    ) async {
        let journaled = controller.journaledPhase
        let advanced = lastObservedPhase != nil && lastObservedPhase != journaled
        lastObservedPhase = journaled
        var isAdopting = false
        if case .adopting = screenPhase { isAdopting = true }
        let (newState, fire) = WelcomeAdoptAutoResume.tick(
            isAdopting: isAdopting,
            isWorking: controller.isWorking,
            machineAdvanced: advanced,
            state: autoResumeState)
        // Breadcrumb del agotamiento SOLO en la transición false→true (sin spam por tick).
        if newState.showManualRetry && !autoResumeState.showManualRetry {
            CloudSyncBreadcrumb.welcomeAdoptAutoResumeExhausted(phase: "\(journaled)")
        }
        autoResumeState = newState
        guard fire else { return }
        // Belt de paridad con `rekickIfParked`: jamás conducir con el wipe de sign-out armado.
        guard !StorageModePersistence.isSignOutWipeArmed() else { return }
        CloudSyncBreadcrumb.welcomeAdoptAutoResume(attempt: newState.attempts, phase: "\(journaled)")
        await controller.resumeIfNeeded()
    }

    /// Retomar manual (autos agotados). Espejo de `retryLeaderPoll`: cancela el poll viejo
    /// (via launchFlow), conduce y re-pollea. El efecto del adopt pendiente ya no es `.idle` (ticket
    /// `adopt-effect-retries-forever-with-no-ceiling`): se pinta `.migrating` y aquí se REANUDA, sin reclamar
    /// otra vez, que es lo que no reinicia su techo. Con el journal normalizado a `notStarted` sin
    /// efectos (`uiState == .idle`, adopt perdido antes del claim) `resumeIfNeeded` sería un
    /// no-op perpetuo → re-arranca el adopt con la sesión aún viva; si una salida del adopt la cerró
    /// (`adopt-exit-keeps-the-session-it-opened`), vuelve a firmar por `runFlowAfterConsent`;
    /// la decisión de RE-claimear queda detrás del gesto del usuario, jamás en el auto.
    private func retryAdoptResume() async {
        autoResumeState = WelcomeAdoptAutoResume.State()
        lastObservedPhase = nil
        guard let controller = CloudMigrationController.shared else {
            phase = .error(retryable: true)
            return
        }
        controller.refresh()
        // Un adopt que se retoma o se vuelve a pedir sin pasar por `ensureSignedIn`: el canal de Grupos vuelve a esperar a que
        // decida (`AccountEntryGroupsHold`). Sin sesión, `runFlowAfterConsent` firma y lo arma igual.
        AccountEntryGroupsHold.arm(sub: CloudAuthService.shared.currentUserID)
        // Con una cancelación pedida NUNCA se vuelve a reclamar: se reanuda, que ejecuta el «sí» apuntado, y el poll sale.
        if case .idle = controller.uiState, !cancelRequested {
            // La salida de un adopt cierra la sesión que abrió: sin ella se vuelve a firmar, en vez de reclamar sin sesión.
            guard CloudAuthService.shared.hasSession else {
                await runFlowAfterConsent()
                return
            }
            await driveWhilePolling {
                await controller.startAdoptWithExistingSession(sessionOpenedByThisAttempt: sessionOpenedHere)
            }
        } else {
            await driveWhilePolling { await controller.resumeIfNeeded() }
        }
    }

    /// **Card jxbp · la barra se mueve MIENTRAS el traspaso trabaja.** Hasta ese día el poll arrancaba cuando el drive
    /// volvía, así que la pantalla se quedaba en el 0 % durante todo el trabajo (leer la cuenta, comprobarla, preparar el
    /// teléfono) y saltaba al final. Los dos corren a la vez en el hilo principal: el poll lee el progreso que el drive va
    /// dejando en el controller, y el auto-resume no dispara mientras `isWorking`.
    ///
    /// Dos cosas de la review adversarial: (1) **el drive va en su propia tarea**, no en la de la pantalla: «Cancelar»
    /// relanza el flujo (`launchFlow`) y cancelaba con él el efecto a mitad, que el runner no espera (sus esperas leen la
    /// cancelación como «se agotó el plazo»); (2) **el primer vistazo espera a que el drive arranque** (`isWorking`) o
    /// termine: sin eso leía el estado de ANTES —el `failedRollback` de un «Reintentar»— y se iba a un final viejo. Los
    /// finales de fallo con el drive en vuelo los ignora el propio sondeo (`pollAdoptProgress`).
    private func driveWhilePolling(_ drive: @escaping @MainActor () async -> Void) async {
        let flag = AdoptDriveFlag()
        let driving = Task { @MainActor in
            await drive()
            flag.finished = true
        }
        for _ in 0..<AdoptDriveFlag.startWaitTicks {
            if flag.finished || CloudMigrationController.shared?.isWorking == true { break }
            do {
                try await Task.sleep(for: .milliseconds(50))
            } catch {
                break
            }
        }
        await pollAdoptProgress()
        await driving.value
    }

    private func retryLeaderPoll() async {
        phase = .adopting(fraction: 0)
        await CloudMigrationController.shared?.pollLeader()
        await pollAdoptProgress()
    }
}

// MARK: - Botón SIWA nativo

/// `ASAuthorizationAppleIDButton` (obligado por HIG/App Review 4.8 — aquí SIWA es el único
/// login). El flujo real (nonce, exchange, captura de perfil) vive en
/// `CloudAuthService.signInWithApple()`; este botón es solo el afford visual + target-action.
///
/// W4: el `type` lo decide el contexto y NO tiene default, igual que el `purpose` del botón de
/// Google — el par tiene que decir lo mismo o la pantalla se contradice a sí misma. Los gemelos de
/// `StorageSignInChooserView` y `GroupsSignInView` conservan su `.signIn` fijo: sus pantallas están
/// fuera del alcance del punto 15, y ahí sus dos botones siguen diciendo lo mismo entre ellos.
private struct AppleSignInButton: UIViewRepresentable {
    let type: ASAuthorizationAppleIDButton.ButtonType
    let action: () -> Void

    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(type: type, style: .white)
        button.cornerRadius = DS.Radius.lg
        button.addTarget(context.coordinator, action: #selector(Coordinator.tapped), for: .touchUpInside)
        return button
    }

    func updateUIView(_ uiView: ASAuthorizationAppleIDButton, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    final class Coordinator: NSObject {
        let action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func tapped() { action() }
    }
}

// MARK: - Card gd78 · el método con el que se entra

extension WelcomeCloudSignInView.Entry {
    /// El proveedor de esta entrada, para retomarla tras un cierre (`WelcomeAdoptInFlight`). `nil` en el alta y en el faro
    /// que no lo dice: la pantalla que retoma usa entonces el de la sesión guardada.
    var signInProvider: CloudSignInProvider? {
        switch self {
        case .reentry(let provider), .unified(let provider): return provider
        case .beaconRouted(let provider): return provider
        case .bornCloud: return nil
        }
    }
}

/// La tarea que conduce el traspaso, vista desde la pantalla: ¿terminó? (`driveWhilePolling`).
@MainActor
private final class AdoptDriveFlag {
    var finished = false
    /// Cuánto espera el primer vistazo a que el drive arranque: 3 s en tramos de 50 ms.
    static let startWaitTicks = 60
}
