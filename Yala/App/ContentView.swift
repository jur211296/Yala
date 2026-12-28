//
//  ContentView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import CloudKit
import StoreKit
import SwiftData
import SwiftUI

// MARK: - ContentView (Punto de entrada principal)

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false
    /// La navegación de la ventana líder, que es la única que monta este shell (fase 4 del carril adaptativo).
    @Environment(SceneNavigation.self) private var navigation
    @AppStorage("hasShownWelcomeChooser") private var hasShownWelcomeChooser: Bool = false
    @AppStorage(AppPreferences.Keys.hasShownYalaAIOnboarding) private var hasShownYalaAIOnboarding: Bool = false
    @State private var showOnboarding: Bool = false
    @State private var showLanguageSelection: Bool = false
    @State private var showWelcomeRestore: Bool = false
    // H4: re-entrada a cuenta del Modo Nube desde el Welcome (SIWA → exists → adopt).
    // A5: el MISMO cover sirve el alta born-cloud — lo distingue `welcomeCloudEntry`.
    @State private var showWelcomeCloudSignIn: Bool = false
    /// Qué va a hacer el cover de nube: re-entrar a una cuenta que ya existe (con el provider que
    /// eligió la card, o el que dictó el faro) o dar de ALTA una cuenta nueva (A5, el provider se
    /// elige dentro). Cada productor lo setea EXPLÍCITO antes de presentar — jamás se hereda el del
    /// intento anterior.
    @State private var welcomeCloudEntry: WelcomeCloudSignInView.Entry = .reentry(.apple)
    /// Card gd78: el cover de la entrada se abre para RETOMAR un traspaso que un cierre dejó a medias, no para firmar.
    @State private var welcomeCloudResumesAdopt = false
    /// UX 2.2 · L6-3: la entrada a la nube la abrió «¡Hola de nuevo!» (y no la puerta de Grupos ni el faro). Decide dos
    /// cosas de esa entrada: cancelar su consentimiento —que es su primera pantalla— vuelve a «¡Hola de nuevo!», y
    /// «atrás» también. Cada productor del cover la escribe EXPLÍCITA, como `welcomeCloudEntry`.
    @State private var cloudSignInFromExistingChooser: Bool = false
    // H4 + fix carrera 2026-07-14: DUEÑO ÚNICO del cover de relaunch del sign-out
    // `.cloud`/secundario. ProfileView ya NO presenta (ante la fase cierra su sheet) —
    // dos anchors ante el mismo observable tumbaban ambas cadenas. La presentación se
    // VERIFICA por onAppear del contenido real y se reintenta (SignOutRelaunchNetModifier).
    @State private var showSignOutRelaunchCover: Bool = false
    /// Forzado de actualización (min-version): red visual del cover terminal. La CONDICIÓN VIVA es
    /// `ForceUpdateGate.shared.isUpdateRequired` (blocker de la matriz); este @State es la red de
    /// presentación (molde showSignOutRelaunchCover). DARK en prod.
    @State private var showForceUpdateCover: Bool = false
    @State private var showInviteRecovery: Bool = false
    /// Prefilled summary from iCloud restore (rama B). Pasado a OnboardingView
    /// como `prefilledData`. Reseteado tras data wipe para evitar values stale.
    @State private var prefilledOnboardingData: ICloudAccountSummary?
    @State private var showSplash: Bool = true
    @State private var splashOpacity: Double = 1
    /// Hero + Chooser unificados en un solo cover. El step interno (hero/chooser)
    /// lo maneja `WelcomeFlowContainer` — el ContentView solo decide cuándo
    /// presentar el flow y con qué `initialStep`.
    @State private var showWelcomeFlow: Bool = false
    @State private var welcomeFlowInitialStep: WelcomeFlowStep = .hero
    /// Desde dónde se abrió Restaurar en este proceso; `nil` si se abrió al arrancar (destino pendiente). UX 2.2 · L6-11.
    @State private var welcomeRestoreOrigin: WelcomeFlowStep?
    /// De qué pantalla se abrió «¿Cómo empiezas?» (el 2.º nivel de grupos), para que su «Volver» siga llevando allí cuando
    /// el Welcome se vuelve a montar al regresar de «Pega tu enlace» o del inicio de sesión de «Crear mi primer grupo»
    /// (card mgaj). Lo apunta el contenedor cada vez que lo abre; aquí solo se guarda entre montajes.
    @State private var welcomeGroupsChooserOrigin: WelcomeFlowStep = .chooser
    /// Y23-06 · la puerta de la vitrina y el proveedor de la de Grupos, para el re-montaje del cover (como el origen).
    @State private var welcomeGroupsProvider: CloudSignInProvider?
    @State private var welcomeShowcaseDoor: WelcomeShowcaseLogic.Door = .finances
    /// Positive confirmation toast for reactive events (remote onboarding / restore).
    /// Replaces the noisy "Syncing…" banner. Nil when hidden.
    @State private var positiveToast: String?
    @State private var toastDismissTask: Task<Void, Never>?
    @State private var wipeGraceTask: Task<Void, Never>?
    /// **Cuándo cayeron las filas** que arrancaron la gracia en curso. Lo apunta la caída (`.startGrace`) y NO el
    /// re-armado del drenaje: el techo de la espera al primer import (`RemoteWipeGraceLogic.firstImportCeilingSeconds`)
    /// se cuenta desde la caída, o cada re-armado lo estrenaría.
    @State private var remoteWipeDropAt: Date = .now
    @State private var remoteWipeTask: Task<Void, Never>?
    /// **Red VISUAL del aviso de vaciado remoto, no su condición.** El blocker de la matriz es
    /// `remoteWipeNoticePending` (abajo); este flag es sólo el `isPresented` del `.alert`, y la red de
    /// presentación lo apaga y lo vuelve a encender cuando UIKit no llegó a montarlo. Molde exacto de
    /// `showSignOutRelaunchCover`, y por el mismo motivo: si la matriz colgara de este flag, el toggle
    /// del reintento la abriría durante 50 ms y el router montaría otra cosa justo debajo del aviso.
    @State private var showRemoteWipeAlert: Bool = false
    /// **La otra cara de la misma red visual: el aviso de «iCloud no está disponible en este iPhone».** Sale en
    /// lugar del de borrado cuando los datos faltan porque iCloud no está (Drive apagado, sin sesión de iCloud), y
    /// comparte con él la cola, la condición viva y la red de presentación: solo cambia qué `.alert` se monta. Lo
    /// elige el drenaje (`remoteWipeNoticeKind`) y lo enciende el mismo `mountRemoteWipeAlert()`.
    @State private var showICloudUnavailableAlert: Bool = false
    /// Qué aviso monta el drenaje. Lo decide `RemoteWipeGraceLogic.noticeDecision` con lo de AHORA.
    @State private var remoteWipeNoticeKind: RemoteWipeGraceLogic.Notice = .dataRemoved
    /// **La CONDICIÓN VIVA del aviso de vaciado remoto: hay un aviso pedido y sin contestar.** Es lo que
    /// entra a `ShellReadinessState` y lo que la red de presentación vigila. Lo enciende el drenaje de
    /// `.presentRemoteWipeNotice`; lo apagan las dos ramas del alert —las dos, que un `.alert` no tiene
    /// `onDismiss`— y el desarme de la red cuando la presentación no llega a montar.
    @State private var remoteWipeNoticePending: Bool = false
    /// La red de presentación efectiva del aviso (`RelaunchNetLogic`). Viva sólo mientras dura la
    /// verificación: termina en cuanto UIKit confirma la presentación, el aviso se contesta o el cap
    /// del ciclo se agota.
    @State private var remoteWipeNoticeNetTask: Task<Void, Never>?
    @State private var showICloudRestartAlert: Bool = false
    /// **El aviso del cambio de Apple ID, pedido y sin resolver** (ADR §1). Lo enciende el drain de
    /// `.appleIDChangedClosePrivate` y lo presenta `AppleIDCloseNoticeModifier`, que es su dueño único y su
    /// red de presentación. Es la CONDICIÓN VIVA de la matriz: `nil` = nada pendiente. Qué se ve dentro lo
    /// decide `AppleIDCloseNoticeLogic` con la fase del coordinador de cierre.
    @State private var appleIDCloseNotice: AppleIDCloseNotice?
    @State private var showFreshStartWipeAlert: Bool = false
    /// **¿Había un Welcome debajo cuando se encendió el alert de arriba?** Lo escribe su disparador
    /// (`startFreshPrivateOnboarding`) y lo lee la ruta de su botón destructivo con cambios de grupos pendientes
    /// (`FreshStartAlertRoutingLogic`). Se captura al disparar porque presentar el alert desmonta el cover: al pulsar,
    /// `showWelcomeFlow` ya es `false`.
    @State private var freshStartAlertPresentedOverWelcome: Bool = false
    /// El wipe de «empiezo de cero» LANZÓ (cualquiera de los dos caminos que borran). Blocker de la
    /// matriz de readiness como sus hermanos: mientras esté puesto, nada del router presenta debajo.
    @State private var showFreshStartWipeFailedAlert: Bool = false
    /// **Paso 4 · el espejo que se adjunta TARDE.** Corpus previo encontrado en el iCloud de este Apple
    /// ID después de que la persona eligiera privado sin poder validarlo. `nil` = nada que avisar.
    ///
    /// **Una sola presentación y no dos alerts encadenados** (review adversarial, 2026-09-10): dos
    /// `.alert` del mismo anchor se pisan, y un `.alert` no tiene `onDismiss` con el que encadenarlos como
    /// hace `UserDataResetView`. La confirmación, el progreso y el fallo son FASES de
    /// `LateICloudMirrorNoticeView`.
    ///
    /// Y lleva también «el borrado quedó a medias» (`LateICloudNotice.wipeLeftHalfway`): es la misma hoja en otro
    /// momento, con el mismo blocker en la matriz.
    @State private var lateICloudNotice: LateICloudNotice?
    @State private var showSyncSettingsSheet: Bool = false
    /// Dónde abre esa hoja de Ajustes: iCloud (el banner de sincronización) o «Dónde viven tus datos» (L24b · YAL-72,
    /// la segunda salida del bloqueo de Grupos). Lo fija cada productor antes de abrirla.
    @State private var syncSettingsDestination: ProfileDestination = .iCloudSync
    @State private var showProTrialOffer: Bool = false
    /// Y23-18: la oferta presentada es la del final de Primeros pasos (la apunta quien la pidió, no el estado del mazo).
    @State private var trialOfferIsSetupCompletion = false
    /// Lo que la persona probó gratis en el paso 2, para que la oferta lo nombre (opción B de Jürgen, 20-nov-2026).
    @State private var trialOfferTriedMethods: [RecordTutorialLogic.Method] = []
    /// «Pruébalo ahora» de «¡Listo! Tienes Pro»: la función que se abre cuando la hoja termina de cerrarse.
    @State private var pendingProTryNow: ProTryNowAction?
    @State private var showWhatsNew: Bool = false
    @State private var whatsNewData: (features: [WhatsNewFeature], version: String)?
    @AppStorage("lastSeenAppVersion") private var lastSeenAppVersion: String = ""
    @State private var isInitialCheckDone: Bool = false
    /// Card 7e60 (2026-10-28): `presentNextOnboardingScreen` se calló porque el cierre de sesión esperaba reabrir. Tras un
    /// cierre que cambia el almacén EN CALIENTE (`PersonalContainerSwap`), este `ContentView` se monta y decide su pantalla
    /// con la fase todavía en `.awaitingRelaunch` —vuelve a `.idle` al terminar el re-bootstrap—, así que el Welcome no se
    /// presentaba nunca y la persona se quedaba ante una pantalla sin nada que tocar. Lo recoge `signOutPhaseChanged`.
    @State private var onboardingRoutingDeferredForRelaunch = false
    @State private var showGroupInviteOnboarding: Bool = false
    /// Marca del invite (nombre/icono/color del grupo) para personalizar el welcome de
    /// `GroupInviteOnboardingView`. La FUENTE es `PendingJoinStore` — ver el drain de
    /// `.presentGroupBackendInviteOnboarding`.
    @State private var pendingInviteMetadata: InviteLinkService.BrandedMetadata?
    /// Zona (== `group_id`) del invite que está presentando el cover. La vista la necesita para dos cosas
    /// que no puede hacer sin ella: sellar la confirmación de ESE grupo y no de los otros invites vivos, y
    /// poder decir «más tarde» sobre una invitación concreta.
    @State private var pendingInviteZone: String?
    /// G4-invites (A2): sheets del flujo backend sign-in → consent → join, drenados de
    /// `.presentGroupsConsent` / `.presentGroupsSignIn`. Con `groupsBackendEnabled` OFF no se emiten, y
    /// eso lo garantiza cada PRODUCTOR, no el drenado (ver el `case` del drenado).
    @State private var showGroupsConsent: Bool = false
    @State private var showGroupsSignIn: Bool = false
    /// **Bloque [I]** · el bloqueo «esa cuenta ya tiene Yala completo». Vive aquí y no en el modifier
    /// porque tiene que entrar en la matriz de readiness, y esa la construye ESTE tipo.
    @State private var showGroupsAccountIsCompleteBlock: Bool = false
    /// **Bloque [I]** · el cover del adopt se abrió con la sesión ya firmada en la puerta de Grupos, así
    /// que arranca en el consentimiento y no en el intro (le ahorra un sign-in que acaba de hacer). Se
    /// repone al cerrarse el cover: la siguiente entrada por el chooser es un recorrido normal.
    @State private var adoptStartsAtConsent: Bool = false
    /// Keying `zoneName` (== group_id backend) del join pendiente que abrió el sheet. `nil` cuando los
    /// mismos dos sheets los abre la rama ORGANIZADOR (G3), que no se une a ninguna zona.
    @State private var pendingGroupsJoinZone: String?
    /// G3 · la rama organizador del Welcome está en curso. Es el discriminador de la continuación del
    /// anchor único de `GroupsBackendInviteModifier`: sin él, ese modifier solo sabe seguir el camino del
    /// INVITADO, que se apoya en `pendingGroupsJoinZone`. Se enciende al salir por el portal con
    /// `.groupsOrganizer` y se apaga cuando el alta termina o cuando el usuario cancela un sheet.
    @State private var groupsOrganizerFlowActive: Bool = false
    /// G3 · la ÚNICA presentación nueva de la rama (paso 6). Blocker propio de la matriz de readiness.
    @State private var showGroupsOrganizerName: Bool = false
    /// G3 · one-shot de resultado del cover del nombre, molde de los dos de `GroupsBackendInviteModifier`:
    /// se arma en el callback de éxito y se consume en `onDismiss`. **No se mira `hasCompletedOnboarding`
    /// en su lugar** aunque el alta lo escriba: ese `@AppStorage` se refresca por notificación y depender
    /// de su timing dentro del `onDismiss` es una carrera; el flag es la señal directa.
    @State private var organizerSetupCompleted: Bool = false
    /// Bienvenida 2.3 (Y23-06) · la rama del organizador vino por «Solo crear mi cuenta»: el formulario abre en la
    /// pregunta del nombre y termina en Grupos vacío. Lo escribe cada salida del Welcome hacia la rama, explícito.
    @State private var groupsOrganizerAccountOnly: Bool = false
    /// Y23-06 · el proveedor tocado en la puerta de Grupos de la vitrina: la hoja de inicio de sesión de Grupos lo lanza
    /// sola. `nil` = la hoja enseña los dos botones, como siempre.
    @State private var groupsOrganizerProvider: CloudSignInProvider?
    /// C2 · el educativo como PRIMER escalón de la rama del organizador (la puerta A; la B, la card «Solo
    /// grupos», se retiró el 2026-09-10). Blocker propio de la matriz de readiness, igual que su hermana de
    /// arriba y por la misma regla.
    @State private var showGroupsEducational: Bool = false
    @State private var showFullModeActivation: Bool = false
    /// Card p0iu · el aviso «Ya tienes Yala completo de nuevo» sale cuando la hoja de la vuelta ya bajó.
    @State private var pendingReturnToFullToast = false
    /// Card p0iu · una vuelta en marcha (espera a que Ajustes se vaya): un segundo toque no lanza otra.
    @State private var isReturningToFull = false
    /// Paso 8 · «Primera vez → nube» descubrió una cuenta solo-grupos: cuando su sesión quede montada en este
    /// dispositivo (`hasCompletedOnboarding` pasa a `true` en modo solo-grupos) se le ofrece «Activar Yala
    /// completo» (ADR §7). En memoria a propósito: es una OFERTA, no una decisión sobre datos — si la app muere
    /// antes, la persona la tiene igual en Perfil y en los empujones de Grupos, y un estado durable que
    /// sobreviviera a su motivo podría ofrecerla en un momento que nadie pidió.
    @State private var offersFullActivationAfterGroupsEntry = false
    /// Inbox alert payload, driven by .contentView drain of .showInboxAlert.
    @State private var activeInboxNotification: PendingInboxNotification = .init()
    /// Invite error detail, carried by .showInviteError intent.
    @State private var activeInviteError: InviteAlertContent?
    /// Group bridge/sync error message, carried by .showGroupSyncError intent (P0-1).
    @State private var activeGroupSyncError: String?
    /// Reintento del drenaje de `.contentView` mientras un aviso diferible espera a una hoja que ningún flag publica (la
    /// de otra pestaña). Ver `scheduleForeignPresentationRedrain`.
    @State private var foreignPresentationRedrain: Task<Void, Never>?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.yalaTheme) private var theme
    /// C2 · el educativo de las puertas A/B marca `hasShownGroupsOnboarding` AQUÍ, por el espejo observable
    /// y no por `UserDefaults` directo: el tab lee esa property para decidir su empty state y su sheet, y
    /// escribir por debajo dejaría el valor en memoria stale hasta la siguiente recarga por notificación.
    @Environment(AppPreferences.self) private var appPreferences

    /// Lightweight state for existing data detection (replaces @Query to prevent
    /// synchronous SwiftData fetches during iOS snapshot capture — 0x8BADF00D fix).
    @State private var hasExistingData: Bool = false

    /// Señal **solo del store personal** para el detector de wipe remoto (`onChange` abajo).
    /// NO es `hasExistingData`: ese se ensanchó con grupos y bridgeadas para el handover de
    /// dispositivo, y ensancharlo creó un true→false que antes no existía — un usuario de Solo
    /// Grupos (sin cuentas ni categorías propias) pasaba a dar `true`, así que al salir de su
    /// ÚLTIMO grupo veía el alert de «tus datos se borraron en otro dispositivo» y, al confirmar,
    /// `hasCompletedOnboarding = false` lo devolvía al onboarding. El wipe remoto que este detector
    /// existe para ver es el del ESPEJO de CloudKit del store personal; los grupos viven en otro
    /// store, los sincroniza CKSyncEngine, y salir de un grupo es una acción local legítima.
    @State private var hasPersonalData: Bool = false

    /// **Qué hacer con la próxima caída de `hasPersonalData`** (ticket `wipe-data-does-not-cancel-the-remote-wipe-grace`).
    /// La arma `settleSignalsAfterDeliberateWipe` cuando este teléfono borra a propósito, y la consume el `onChange`
    /// de `hasPersonalData`: así la caída que provoca el borrado no arranca la gracia del vaciado remoto.
    @State private var wipeGrace = RemoteWipeGraceLogic()

    /// Increments cuando el idioma cambia (local o sync iCloud). Usado como `.id()`
    /// del root para forzar re-render de strings y formatters localizados.
    @State private var languageVersion: Int = 0
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        shellObservers(shellPresentations(rootContent))
    }

    /// El árbol base: shell, toast, banner de sync y splash.
    ///
    /// **`body` está partido en tres y eso NO es estético.** Medido con `-warn-long-function-bodies`:
    /// con la cadena entera inline el getter tardaba **591 s** en type-checkear y la compilación moría
    /// con «unable to type-check this expression in reasonable time». El coste es superlineal en la
    /// LONGITUD de la cadena —eran 33 eslabones—, así que lo que lo baja no es simplificar un closure
    /// sino cortarla en tramos que se resuelven por separado. Si al añadir una presentación vuelve a
    /// reventar, el arreglo es partir otra vez, no revertir el cambio.
    @ViewBuilder
    private var rootContent: some View {
        ZStack {
            // Main content deferred until initial state check completes (~2s after launch).
            // Creating MainTabView during the first commit triggers PanelView data loading
            // synchronously on the main thread. Before the first frame renders, the system
            // considers the app "Background" (WatchdogVisibility), with a 5-second timeout.
            // The heavy SwiftData fetches + calculations exceed that, causing 0x8BADF00D.
            // By waiting for isInitialCheckDone, the first frame (just the splash) renders
            // instantly, promoting the app to Foreground (20s timeout).
            if hasCompletedOnboarding && isInitialCheckDone {
                MainTabView(storeLooksEmpty: !hasExistingData)
                    .environment(SessionState.shared)
                    .modifier(TagCatalogProvider())
                    .id(languageVersion) // re-render on .languageDidChange
                    .accessibilityIdentifier(UITestHooks.shared.rootIdentifier)
            } else if ShellWaitingLogic.showsBrandedWaiting(
                groupsOrganizerFlowActive: groupsOrganizerFlowActive,
                chainPresentationUp: showGroupsEducational || showGroupsSignIn || showGroupsConsent
                    || showGroupsAccountIsCompleteBlock || showGroupsOrganizerName,
                isBootstrapSettled: SessionState.shared.isBootstrapSettled) {
                // Card apsn · sin shell y con la cadena de Grupos de la bienvenida en marcha, o con el arranque todavía
                // reteniendo lo que viene (`bootstrapPending`), lo que se ve entre una presentación y la siguiente es ESTO
                // y no el fondo vacío: medido el 21-oct, ~10 s de pantalla negra tras «Vengo por un grupo». Es la pantalla
                // de carga que la app ya tiene, con su marca; ninguna decisión visual nueva.
                SplashScreenView()
                    .ignoresSafeArea()
                    .accessibilityIdentifier("shell_waiting_brand")
            } else {
                theme.background
                    .ignoresSafeArea()
            }

            // Positive toast overlay — only for reactive events (remote onboarding,
            // remote restore). The noisy "Syncing…" banner was removed; failure states
            // are surfaced by SyncStatusBanner below when MainTabView is mounted.
            //
            // UX 2.2 · L6-12: más legible y DEBAJO de la barra del Panel. Era un `caption` de una línea a 32 pt del borde,
            // que quedaba medio tapado por los botones de arriba justo cuando el onboarding se cerraba de golpe. Ahora
            // lleva su icono, el texto en dos líneas si hace falta y baja lo que mide una barra de navegación.
            if let toast = positiveToast {
                HStack(alignment: .top, spacing: DS.Spacing.sm) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(Color.incomeAmount)
                        .accessibilityHidden(true)
                    Text(toast)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.md)
                .glassEffect()
                .padding(.horizontal, DS.Spacing.lg)
                .transition(.move(edge: .top).combined(with: .opacity))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, PositiveToastLayout.topInset)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("positive_toast")
            }

            // Sync status banner overlay — failure/stalled states from iCloudSyncService.
            // Gated to match MainTabView timing: only shows once onboarding/splash/initial
            // check are resolved, avoiding competition with splash, iCloudSyncWaitingView,
            // and onboarding flows.
            if hasCompletedOnboarding && isInitialCheckDone && !showSplash {
                syncStatusBannerOverlay
            }

            // Splash screen overlay — waits for both minimum duration AND initial state check
            if showSplash {
                SplashScreenView()
                    .opacity(splashOpacity)
                    .ignoresSafeArea()
                    .task {
                        // 2,5 s solo en la primera impresión; después, lo que tarde la app (UX 2.2 · L1-1).
                        let minimum = SplashDurationLogic.minimumSeconds(hasCompletedOnboarding: hasCompletedOnboarding)
                        if minimum > 0 {
                            // Cancelada = el splash ya se desmontó: no queda nada que ocultar.
                            do { try await Task.sleep(for: .seconds(minimum)) } catch { return }
                        }
                        // Wait until initial check determines what to show (avoids blank flash)
                        while !isInitialCheckDone {
                            try? await Task.sleep(for: .milliseconds(50))
                        }
                        dismissSplash()
                    }
            }
        }
        .task {
            // Una «Eliminar cuenta» de la celda D que se cerró a medias se termina ya, sin esperar al splash.
            Task { await resumeAccountDeletionCloseIfPending() }
            await checkInitialSyncState()
            // Forzado de actualización (min-version): recomputa desde el snapshot de remote-config
            // + build local. DARK en prod (sin snapshot → false). El fetch de /config lo dispara
            // AppBootstrapper; aquí solo se lee el último snapshot conocido.
            ForceUpdateGate.shared.recompute()
            // El store ya puede nacer vacío y entonces no habrá caída que pida el aviso de iCloud: lo pide el arranque.
            // Va el ÚLTIMO de esta tarea porque espera al bootstrap, y no debe retrasar ni el splash ni lo de arriba.
            await requestColdStartICloudNoticeAfterBootstrap()
        }
        .onReceive(NotificationCenter.default.publisher(for: .languageDidChange)) { _ in
            // L16-5: la hoja de Ajustes que abre el banner de sincronización cuelga de AQUÍ, fuera del `.id`, y la
            // reconstrucción no la cierra: quien cambió el idioma sigue en Personalización y el Panel no debe abrir otra
            // debajo (con el ancla tapada no saldría, y su botón de Ajustes quedaría muerto). Review del 2026-10-23.
            if showSyncSettingsSheet { navigation.pendingSettingsReturn = nil }
            languageVersion &+= 1
        }
        .onChange(of: SessionState.shared.dataVersion) { _, _ in
            // Replaces @Query-based observation. dataVersion increments on CRUD, CloudKit sync,
            // and sheet dismissals — covers all cases where data may have arrived or changed.
            // A4 v3.1: el `wipeGraceTask` (onChange abajo) detecta data desaparecida — pero mira
            // `hasPersonalData`, no este flag. El gate isWaitingForSync se eliminó con el rediseño.
            hasExistingData = checkHasExistingData()
            hasPersonalData = checkHasPersonalData()
        }
        .onChange(of: hasCompletedOnboarding) { _, newValue in
            // Card 7e60: la entrada en la cuenta terminó; la marca de «a medias» ya no encamina nada.
            if newValue { WelcomeUnfinishedAccountEntry.clear() }
            // Paso 8 · la oferta de «Activar Yala completo» a quien vino a estrenar Yala por la nube y resultó
            // tener una cuenta de grupos. Se consume en la primera transición, sea cual sea, y solo se ofrece
            // si lo que quedó montado es de verdad solo-grupos: desde otro modo la activación no tiene chooser.
            // El eje se lee de la marca persistida y no del espejo en memoria: el alta del organizador
            // la escribe ahí antes de que esta transición ocurra.
            // **La marca de los grupos que conservó el aviso tardío vive lo que tarda el onboarding** (ticket
            // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`): con él completo ya no describe a
            // nadie que esté en el Welcome, y dejarla puesta le daría los grupos a quien llegue al Welcome otro día.
            if newValue { LateNoticeKeptGroupsMark.clear() }
            // Lo que llegó de fuera durante el onboarding (un enlace, una foto compartida) espera aplazado: sale ya.
            if newValue { AppBootstrapper.shared.resumeEntriesAfterOnboarding() }
            if newValue, offersFullActivationAfterGroupsEntry {
                offersFullActivationAfterGroupsEntry = false
                if !PrivateSessionMark.hasPrivateSession() {
                    RouterEntryGate.shared.submit(.presentFullModeActivation)
                }
            }
            // Data wipe path: invalida summary stale + respeta el flag del chooser.
            // `performLocalWipeForRemoteSync` resetea `hasShownWelcomeChooser=false` cuando
            // el wipe requiere re-onboarding completo, así que el chooser vuelve a presentarse.
            if !newValue {
                prefilledOnboardingData = nil
                // **Con el Welcome MONTADO, él manda, y sin este guard el borrado se sabotea a sí mismo.**
                // `DataWipeService.wipeAllUserData` borra `hasCompletedOnboarding`, así que todo camino
                // que borre desde dentro del cover dispara esta transición — y `presentNextOnboardingScreen`
                // **CONSUME el destino del relanzamiento** (`WelcomePendingDestinationStore.consume()`) y
                // enciende `showOnboarding`. Dos daños medidos en el camino de la puerta privada: una
                // segunda presentación ante el mismo anchor que ya está mostrando el terminal «reabre Yala»
                // (regla (4) de Presentaciones, la que puede tumbar ambas cadenas), y el relanzamiento
                // DESARMADO —`RelaunchNetLogic.shouldExitOnBackground` se alimenta de que ese destino siga
                // puesto—, con lo que el onboarding privado correría entero sobre un store sin espejo.
                //
                // Quien está dentro del Welcome ya tiene quien lo encamine: su propio portal. Este
                // `onChange` existe para el wipe REMOTO, que llega con el cover bajado.
                guard !showWelcomeFlow else { return }
                presentNextOnboardingScreen()
            }
        }
        .onChange(of: hasPersonalData) { oldValue, newValue in
            // **`!showFullModeActivation` es un término nuevo (2026-09-14) y cierra un defecto ALTA que
            // introdujo «Restaurar → Empezar desde cero» dentro de la activación.** Ese borrado es
            // DELIBERADO y baja `hasPersonalData` desde su propio envoltorio; cancelar la gracia allí antes
            // del `await` no sirve, porque la tarea la crea ESTE `onChange` en el update siguiente, cuando
            // el `cancel()` ya pasó.
            //
            // Y el término `hasCompletedOnboarding` no lo tapa, que es lo que lo hacía peligroso: los otros
            // borrados deliberados lo bajan de paso (`resetAllUserPreferences` se lleva la key) y por eso el
            // guard cerraba solo. El scope `.importedRows` lo CONSERVA a propósito —es lo que impide mandar
            // al Welcome a quien está a mitad de activar— así que es el único que llega aquí con el guard
            // abierto. Cinco segundos después, sobre alguien escribiendo su nombre en el onboarding, saltaba
            // un alert que dice que le borraron los datos en otro dispositivo; y al colgar de este mismo
            // anchor, **desmonta la sheet de la activación** (traza del 2026-09-03 en
            // `ShellDataAlertsModifier`). Su botón destructivo, además, lo dejaba en el Welcome.
            //
            // Mientras la activación está en pantalla, unos datos que desaparecen no son un wipe remoto: los
            // está borrando la persona que mira. Y la sesión sigue siendo solo-grupos hasta
            // `completeFullActivation`, así que tampoco es de las que obedecen esa señal (paso 9).
            //
            // **Y la caída que provoca un borrado DELIBERADO de este teléfono se absorbe antes que nada**
            // (ticket `wipe-data-does-not-cancel-the-remote-wipe-grace`). Los borrados que REPONEN
            // `hasCompletedOnboarding` —«Vaciar datos» en solo-grupos, el restore remoto con el onboarding
            // ya hecho en otro dispositivo— dejaban el guard abierto, y cancelar la gracia antes de borrar
            // no la evita por lo mismo que arriba. La absorción la arma `settleSignalsAfterDeliberateWipe`.
            switch wipeGrace.personalDataChanged(from: oldValue, to: newValue,
                                                 hasCompletedOnboarding: hasCompletedOnboarding,
                                                 isShowingFullModeActivation: showFullModeActivation) {
            case .absorbDeliberateDrop:
                cancelWipeGrace()
            case .startGrace:
                remoteWipeDropAt = .now
                startRemoteWipeGrace()
            case .cancelGrace:
                // Data reappeared — cancel pending wipe grace
                cancelWipeGrace()
            case .ignore:
                break
            }
        }
        .onChange(of: SessionState.shared.deliberateWipeSettleRequests) { _, _ in
            // «Vaciar datos» vive en otra vista y no ve este estado: pide el asentamiento por aquí, en la misma
            // vuelta del main actor que su borrado (ver `SessionState.requestDeliberateWipeSettle`).
            settleSignalsAfterDeliberateWipe()
        }
    }

    /// **La gracia de cinco segundos del aviso de vaciado remoto.** La arranca la caída de `hasPersonalData`
    /// (`.startGrace`) y la RE-ARMA el drenaje cuando, al ir a enseñar el aviso, encuentra una importación de iCloud
    /// en marcha (ticket `tablero-apagar-icloud-drive-hace-que-yala-diga-t-i1o5`).
    @MainActor
    private func startRemoteWipeGrace() {
        // Data disappeared — debounce 5s before acting (transient CloudKit gap)
        wipeGraceTask?.cancel()
        wipeGraceTask = Task {
            do {
                try await Task.sleep(for: .seconds(5))
                // **Y una importación en marcha retiene la decisión** (2026-10-15). Con iCloud Drive
                // encendido de nuevo, el espejo vacía y reimporta, y el aviso salía con las filas a medio
                // volver. No se calla sin más: un vaciado remoto de verdad también llega como importación,
                // así que se espera a que se asiente y lo que haya entonces decide. Va ANTES de leer el
                // eje, para que el eje siga leyéndose tras la última espera.
                try await waitWhileAnImportCouldStillBringTheRowsBack()
                // **El aviso afirma «TUS datos fueron eliminados de iCloud», y en una sesión que no
                // obedece la señal del Apple ID el «tus» de esa frase señala a otra persona.** El
                // iCloud del que habla es el del Apple ID del teléfono, y esta sesión no guarda ahí
                // los suyos — por eso no obedece la señal, y por eso el aviso tampoco es para ella.
                // Su botón, además, es el camino GENÉRICO de degradación (`hasCompletedOnboarding =
                // false` más el borrado de dos centinelas de semilla): sin `isWipingData`, sin
                // aterrizaje elegido y sin toast, expulsa al onboarding a quien no lo pidió.
                // Decisión de Jürgen (2026-09-14): en esa celda no se enseña nada.
                //
                // **QUIÉN LLEGA AQUÍ DE VERDAD, medido el 2026-09-14 — y NO es el caso que da nombre
                // al ticket.** El ticket lo atribuía al espejo de CloudKit de un teléfono prestado, y
                // esa celda hoy no lo ejercita por los dos lados: un solo-grupos dado de alta desde el
                // 2026-09-10 monta `.neutralNoMirror` (`SwiftDataConfiguration.shouldMountNeutralDurable`),
                // así que no hay espejo que le baje las filas; y uno anterior a esa fecha sí tiene
                // espejo, pero el backfill del eje le escribe `hasPrivateSession = true`
                // (`PrivateSessionMark.backfillIfNeeded`), así que este guard NO lo calla. Lo que sí
                // llega, en producción y hoy:
                //
                //  · **El aviso AUTO-INFLIGIDO tras «Vaciar datos» en una sesión solo-grupos**, que era
                //    el caso común. En solo-grupos `applyWipeLanding(.groupsShell)` REPONE
                //    `hasCompletedOnboarding`, así que el guard de arriba no cerraba y la gracia
                //    arrancaba. Hasta el 2026-09-30 esta línea era lo único que lo callaba; desde
                //    entonces la caída se absorbe antes (`settleSignalsAfterDeliberateWipe`, ticket
                //    `wipe-data-does-not-cancel-the-remote-wipe-grace`) y la gracia ya no nace.
                //  · La ventana entre que una sesión solo-grupos nace y su neutro entra en vigor (la
                //    marca del mount actúa en el arranque SIGUIENTE; la del eje, ya), y la simétrica
                //    entre desarmar ese neutro y el relanzamiento.
                //
                // La celda del teléfono prestado la cierra el EJE, no esta línea. Su ticket
                // —`remote-wipe-axis-misses-groups-only-installs-before-the-mount-mark`— se cerró el
                // 2026-09-14 MIDIENDO que esa población es cero: cero altas solo-grupos en la
                // telemetría de producción (90 días, cubren entera la vida del camino) y cero
                // identidades en el backend de Grupos. El desglose vive en
                // `PrivateSessionMark.backfillIfNeeded`.
                //
                // **El mismo predicado que el borrado, a propósito** (`wipeSignalObeyedByThisSession`,
                // tercera superficie del eje). Las tres responden «¿los datos de este teléfono son
                // los del Apple ID?» y el signo de su error coincide: hacia `true` se afirma algo
                // falso sobre datos ajenos, hacia `false` solo se calla. Por eso la entrada es
                // `confirmedPrivateSession()` —marca ausente ⇒ `false`— y no `hasPrivateSession()`.
                // Un predicado propio del aviso divergiría del que gobierna el borrado en el commit
                // siguiente, y la divergencia sería silenciosa.
                //
                // **Se lee AQUÍ y no al arrancar la gracia**: el aviso afirma un hecho sobre AHORA,
                // y este es el único punto de todo `Yala/` que PIDE ese aviso. (El literal de esa
                // línea no se cita en esta prosa a propósito: el escáner que fija que es único
                // cuenta sobre el target de producción, y citarlo aquí haría que documentarlo lo
                // rompiera.) No sustituye a `!showFullModeActivation`, que se evalúa en la transición
                // e impide que la tarea NAZCA: si la activación se completa dentro de estos 5 s, el
                // eje ya dice `true` y solo aquel término lo tapa. Los dos alcances son distintos.
                //
                // **Y se vuelve a leer en el DRENAJE, que es donde el aviso se enciende.** No es
                // una duplicación por si acaso: el intent no es transitorio y puede esperar en cola
                // a través de un background entero —bajo un cover del Welcome, bajo el sheet de la
                // activación—, así que entre esta lectura y la pantalla puede mediar un cambio de
                // sesión. Las dos lecturas responden a preguntas distintas: aquí, si el aviso llega
                // a PEDIRSE; allí, si todavía es verdad cuando toca enseñarlo.
                //
                // **Lo que se calla de más, y está aceptado.** El aviso tiene otra causa legítima
                // —un hueco transitorio de CloudKit—, y en esta celda también se calla. Lo que
                // pierde esa persona es información: los datos vuelven cuando vuelven, y el botón
                // que se va con él era el peor de los dos caminos. En solo-grupos, además, la shell
                // es `.groupsFocused`, así que las pantallas que se vacían ni siquiera están montadas.
                // El otro residual, éste por el término `storageMode`: una sesión privada dentro de la
                // ventana del cutover deja de ver el aviso en la única celda donde era verdad
                // (`storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`). Hoy sin población —el
                // Modo Nube está DARK y `.cloud` solo lo escribe el cutover— pero se enciende con él.
                let sessionObeysWipeSignal = DestructiveScopeLogic.wipeSignalObeyedByThisSession(
                    confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(),
                    storageMode: CloudSyncFlags.storageMode,
                    personalMountAttachesMirror: RemoteWipeMirrorWitness.mountAttachesMirror())
                guard sessionObeysWipeSignal else { return }
                // Data still gone after 5s — ask user. **Por la COLA y no encendiendo el `@State`
                // desde aquí** (2026-09-14, `remote-wipe-alert-skips-the-router`): quien enciende
                // es esta tarea de fondo, y a los cinco segundos el anchor de `ContentView` puede
                // estar presentando cualquier otra cosa. Un `.alert` encendido ahí DESMONTA lo que
                // hubiera debajo —traza del 2026-09-03 en `ShellDataAlertsModifier`— y encima puede
                // no llegar a montar, dejando el flag en `true` y la matriz de readiness bloqueada
                // para el resto de la sesión. Por la cola, el aviso espera a que el anchor esté
                // libre; es la regla (3) de Presentaciones y el molde de su vecino
                // `.presentLateICloudMirrorNotice`.
                RouterEntryGate.shared.submit(.presentRemoteWipeNotice)
            } catch {
                // Cancelled — data reappeared
            }
        }
    }

    /// **Qué aviso toca AHORA, o si hay que esperar**, con lo que `iCloudSyncService` sabe en este instante. Un
    /// solo sitio para la gracia y el drenaje: las dos preguntas tienen que contestarse con las mismas entradas.
    @MainActor
    private func currentRemoteWipeNoticeDecision() -> RemoteWipeGraceLogic.NoticeDecision {
        let sync = iCloudSyncService.shared
        return RemoteWipeGraceLogic.noticeDecision(
            iCloudAccountPresent: sync.hasICloudAccount,
            mirrorReportedNotAuthenticated: sync.mirrorReportedNotAuthenticated,
            firstImportCompleted: sync.hasCompletedFirstImport,
            isImporting: sync.status.isImporting,
            lastImportActivityAt: sync.lastImportActivityAt,
            droppedAt: remoteWipeDropAt,
            now: .now)
    }

    /// Duerme de segundo en segundo mientras una importación de iCloud pueda estar devolviendo las filas, y en cada
    /// vuelta RE-MIDE las filas en vivo. **El re-medido no es por si acaso** (review del 15-oct): `hasPersonalData`
    /// solo se recalcula con un bump de `dataVersion`, y un import de CloudKit no lo da hasta que algo lo pide (una
    /// vista que aparece, volver a primer plano). Con la persona quieta en el Panel mientras vuelven sus 34 filas, la
    /// señal seguía en `false` y la gracia pedía el aviso de borrado sobre unos datos que ya estaban. Si han vuelto,
    /// la escritura dispara el `.cancelGrace` de la subida y esta espera sale sin pedir nada.
    @MainActor
    private func waitWhileAnImportCouldStillBringTheRowsBack() async throws {
        while true {
            remeasurePersonalData()
            if hasPersonalData { throw CancellationError() }
            guard currentRemoteWipeNoticeDecision() == .waitForImport else { return }
            try await Task.sleep(for: .seconds(1))
        }
    }

    /// `hasPersonalData` con la medida de AHORA. Solo escribe si cambia, para no despertar el `onChange` de balde.
    @MainActor
    private func remeasurePersonalData() {
        let measured = checkHasPersonalData()
        if measured != hasPersonalData { hasPersonalData = measured }
    }

    /// Tramo 2: las presentaciones del anchor — covers, sheets y los siete `ViewModifier` del shell.
    private func shellPresentations(_ base: some View) -> some View {
        base
        .modifier(ShellDataAlertsModifier(
            showRemoteWipeAlert: $showRemoteWipeAlert,
            showICloudUnavailableAlert: $showICloudUnavailableAlert,
            showICloudRestartAlert: $showICloudRestartAlert,
            showFreshStartWipeAlert: $showFreshStartWipeAlert,
            showFreshStartWipeFailedAlert: $showFreshStartWipeFailedAlert,
            freshStartAlertPresentedOverWelcome: freshStartAlertPresentedOverWelcome,
            hasCompletedOnboarding: $hasCompletedOnboarding,
            hasExistingData: $hasExistingData,
            hasPersonalData: $hasPersonalData,
            showWelcomeFlow: $showWelcomeFlow,
            showOnboarding: $showOnboarding,
            welcomeFlowInitialStep: $welcomeFlowInitialStep,
            onCancelWipeGrace: { cancelWipeGrace() },
            onRemoteWipeDismiss: { dismissRemoteWipeNotice() },
            onSettleSignalsAfterWipeKeepingGroups: { settleSignalsAfterDeliberateWipe() }
        ))
        // **El cambio de Apple ID es una hoja con fases, no un alert** (2026-09-15): pregunta, cierra y, si el
        // cierre se bloquea, lo enseña con su motivo. El modifier es el dueño de la presentación y de su red;
        // la condición viva (`appleIDCloseNotice`) vive aquí porque la matriz de readiness la lee.
        .modifier(AppleIDCloseNoticeModifier(notice: $appleIDCloseNotice))
        // L20-15 (opción B de Jürgen, 2026-10-23): «Datos no disponibles» como hoja, en su propio modificador. Sus dos
        // salidas son las de siempre; la red de presentación sigue siendo `armRemoteWipeNoticePresentationNet`.
        .modifier(RemoteWipeNoticeSheetModifier(
            isPresented: $showRemoteWipeAlert,
            noticePending: remoteWipeNoticePending,
            onAnswered: { answerRemoteWipeNotice() },
            onStartFreshChosen: { startFreshAfterRemoteWipeNotice() },
            onKeepWaitingChosen: { dismissRemoteWipeNotice() }))
        // Paso 4 · el aviso del espejo tardío. Sheet y no alert: lleva dos gestos, un progreso y un
        // fallo, y encadenar presentaciones desde este anchor es la carrera medida del 2026-09-03.
        .sheet(item: $lateICloudNotice) { notice in
            LateICloudMirrorNoticeView(
                notice: notice,
                onKeep: {
                    // «Déjalo así»: los dos corpus conviven, que es lo que ya pasaba — la diferencia es
                    // que ahora lo eligió la persona. Se retira el testigo: ya decidió, y volver a
                    // preguntárselo en cada arranque sería no haberla escuchado.
                    StorageModePersistence.clearPrivateChoseWithoutICloud()
                    // **Y el borrado que esperaba su respuesta se retira con ella** (ticket
                    // `late-icloud-wipe-stays-frozen-after-a-settled-failed-migration`): tras una ida fallida, un arm que no
                    // llegó a tocar nada se pregunta con este aviso y se queda puesto hasta que la persona contesta. Sin
                    // arm (lo normal), no hace nada.
                    StorageModePersistence.clearICloudCorpusWipeArm()
                },
                // El alcance no lo decide esta vista: el aviso EMPIEZA un borrado, el borrado a medias TERMINA el que
                // se armó (`performLateICloudWipe`).
                performWipe: { await performLateICloudWipe(finishingPendingWipe: notice.finishesPendingWipe) },
                onWiped: { settleAfterLateICloudWipe() }
            )
        }
        .fullScreenCover(isPresented: $showLanguageSelection) { languageSelectionCover }
        .fullScreenCover(isPresented: $showInviteRecovery) { inviteRecoveryCover }
        .fullScreenCover(isPresented: $showWelcomeRestore) { welcomeRestoreCover }
        .fullScreenCover(isPresented: $showOnboarding) { onboardingCover }
        .modifier(WelcomeFlowModifier(
            showWelcomeFlow: $showWelcomeFlow,
            welcomeFlowInitialStep: $welcomeFlowInitialStep,
            welcomeRestoreOrigin: $welcomeRestoreOrigin,
            welcomeGroupsChooserOrigin: $welcomeGroupsChooserOrigin,
            welcomeGroupsProvider: $welcomeGroupsProvider,
            welcomeShowcaseDoor: $welcomeShowcaseDoor,
            showOnboarding: $showOnboarding,
            showWelcomeRestore: $showWelcomeRestore,
            showInviteRecovery: $showInviteRecovery,
            showWelcomeCloudSignIn: $showWelcomeCloudSignIn,
            welcomeCloudEntry: $welcomeCloudEntry,
            welcomeCloudResumesAdopt: $welcomeCloudResumesAdopt,
            adoptStartsAtConsent: $adoptStartsAtConsent,
            cloudSignInFromExistingChooser: $cloudSignInFromExistingChooser,
            prefilledOnboardingData: $prefilledOnboardingData,
            hasShownWelcomeChooser: $hasShownWelcomeChooser,
            hasCompletedOnboarding: $hasCompletedOnboarding,
            showFreshStartWipeAlert: $showFreshStartWipeAlert,
            freshStartAlertPresentedOverWelcome: $freshStartAlertPresentedOverWelcome,
            groupsOrganizerFlowActive: $groupsOrganizerFlowActive,
            groupsOrganizerAccountOnly: $groupsOrganizerAccountOnly,
            groupsOrganizerProvider: $groupsOrganizerProvider,
            offersFullActivationAfterGroupsEntry: $offersFullActivationAfterGroupsEntry,
            hasExistingData: hasExistingData,
            hasLocalDataNow: { checkHasExistingData() },
            welcomeDeviceDataNow: { checkHasWelcomeDeviceData() },
            welcomeDeviceDataReading: { readWelcomeDeviceDataForTheGate() },
            groupsKeptForThisPersonNow: { LateNoticeKeptGroupsMark.vouchesNow() },
            // **Las dos señales de «hay datos» bajan aquí**: son `@State` de esta vista y
            // `wipeAllUserData` no llama a `incrementDataVersion`, así que el `.onChange(of: dataVersion)`
            // que las recomputa NO dispara. Los OTROS consumidores del mismo borrado ya lo compensan
            // fuera (el `onWiped` del aviso tardío, el arm reanudado y —desde el 2026-09-14— el descarte
            // de la activación, que las RE-MIDE en vez de bajarlas porque conserva los grupos); **la
            // puerta era la única que no**, y dejaba `storeLooksEmpty` mintiendo sobre un store recién
            // vaciado.
            //
            // **Lo que este envoltorio NO es, aunque su primera versión lo dijera** (review adversarial,
            // 2026-09-14): la defensa contra el alert de fresh-start. `WelcomeFlowModifier` recibe
            // `hasExistingData` **por valor**, no por binding, así que escribir el `@State` de aquí no
            // cambia el `let` que ya capturó el `body` — y entre esta línea y la lectura no hay ningún
            // punto de suspensión que obligue a re-evaluarlo. Esa defensa es ahora el fetch VIVO de
            // `startFreshPrivateOnboarding`, que es además lo que el docblock de `hasLocalDataNow` lleva
            // pidiendo desde el review S5.
            //
            // **La gracia del wipe remoto se cancela ANTES del borrado, no después de que salga bien**, y
            // es la corrección que su hermana `performDeviceCorpusWipe` ya lleva escrita:
            // `wipeAllUserData` guarda por lotes, así que un borrado que lanza a media lista deja el
            // `hasPersonalData` cayendo igual — y cancelar solo en la rama de éxito es justo al revés de
            // donde hace falta. Sin eso, ese `true → false` se lee como «te borraron los datos en otro
            // dispositivo» y levanta un alert que DESMONTA el cover del Welcome.
            //
            // `hasCompletedOnboarding` **no** se toca: lo borra `wipeAllUserData` por su cuenta, y
            // forzarlo aquí dispararía el encaminamiento que `onboardingReset_doesNotHijackTheWelcome`
            // vigila.
            performICloudCorpusWipe: {
                cancelWipeGrace()
                // El borrado del Welcome es `.handover`, y si queda a medias lo termina el aviso tardío: la marca de
                // «la sesión nació de la activación» sale ANTES, o ese final sería `.importedRows`
                // (`PrivateSessionMark.clearBornFromFullActivation`).
                PrivateSessionMark.clearBornFromFullActivation()
                // **Con los grupos que conservó el aviso tardío, no es la frontera de otra persona** (ticket
                // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`): es la misma persona limpiando
                // lo suyo, con el alcance del propio aviso. Sin la marca, `.handover`, como siempre.
                let scope = WelcomeKeptGroupsLogic.welcomeICloudWipeScope(
                    groupsKeptForThisPerson: LateNoticeKeptGroupsMark.vouchesNow())
                let failure = await performICloudCorpusWipe(scope)
                guard failure == nil else { return failure }
                if scope.purgesGroupsDomain {
                    hasExistingData = false
                    hasPersonalData = false
                } else {
                    // Los grupos se quedan y sus filas puenteadas no: el mismo par que el aviso tardío
                    // (`performLateICloudWipe`), y las señales se RE-MIDEN, que `hasExistingData` cuenta los grupos.
                    GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending()
                    GroupsBridgeRestoreConvergenceStore.markPending()
                    settleSignalsAfterDeliberateWipe()
                }
                return nil
            },
            performDeviceCorpusWipe: { await performDeviceCorpusWipe() },
            showGroupInviteOnboarding: showGroupInviteOnboarding
        ))
        .modifier(SignOutRelaunchNetModifier(
            showRelaunchCover: $showSignOutRelaunchCover
        ))
        .modifier(ForceUpdateNetModifier(
            showCover: $showForceUpdateCover
        ))
        .modifier(GroupsBackendInviteModifier(
            showGroupsConsent: $showGroupsConsent,
            showGroupsSignIn: $showGroupsSignIn,
            showGroupsAccountIsCompleteBlock: $showGroupsAccountIsCompleteBlock,
            showGroupsEducational: $showGroupsEducational,
            pendingGroupsJoinZone: $pendingGroupsJoinZone,
            groupsOrganizerFlowActive: $groupsOrganizerFlowActive,
            organizerProvider: groupsOrganizerProvider,
            onGroupsOrganizerCancelled: { returnToGroupsChooser() },
            onAdoptCompleteAccount: { adoptCompleteAccountFromGroups() }
        ))
        // G3 · paso 6 de la rama organizador. Cover propio (no sheet): el alta es terminal —cancelarla a
        // medias dejaría al usuario fuera del Welcome y sin shell— y su blocker `groupsOrganizerName` ya
        // está en la matriz. `onDismiss` de respaldo: si UIKit lo tumba sin que el alta corriera, la rama
        // se apaga en vez de quedarse colgada esperando un paso que nadie va a dar.
        .fullScreenCover(isPresented: $showGroupsOrganizerName, onDismiss: {
            // La continuación corre AQUÍ y no en el callback de éxito (contrato C7): con la dismissal ya
            // terminada, lo que pase después no se lo traga SwiftUI. Cerrar sin alta (UIKit tumbando el cover, o la
            // «X» sin canal de grupos) ⇒ la rama se apaga y el usuario vuelve al Welcome, nunca a una pantalla muerta.
            // Desde la card ycke (C2) la «X» con el canal encendido escribe el alta antes de cerrar (con el nombre escrito,
            // o el que pide en una línea): llega aquí con `organizerSetupCompleted` y aterriza en Grupos sin grupo.
            guard organizerSetupCompleted else {
                groupsOrganizerFlowActive = false
                returnToGroupsChooser()
                return
            }
            organizerSetupCompleted = false
            // L12-12 · el alta ya está escrita y el formulario era el último paso: la rama termina aquí, en Grupos. Con
            // el grupo creado, Grupos propone invitar (L12-10); si crear falló y la persona cerró, aterriza en su estado
            // vacío con «Crear grupo», que ya no vuelve a pedir nada.
            groupsOrganizerFlowActive = false
            navigation.selectedMainTab = .groups
            // La hoja de invitar ya está pedida (la pidió el `onCreated`); soltar esto es lo que la deja salir.
            navigation.isWelcomeGroupFormOpen = false
        }) {
            // L12-12 (decisión B de Jürgen): el nombre de la persona va DENTRO del formulario del grupo, y este cover
            // sustituye a «¿Cómo te llamas?», cuyo botón decía «Crear mi grupo» y abría otro formulario.
            GroupFormView(
                group: nil,
                // Se pide en el acto, también si la persona cerró el formulario mientras se guardaba: la pestaña la
                // presenta cuando el cover ya no está (`isWelcomeGroupFormOpen`).
                onCreated: { navigation.pendingCreatedGroupInviteID = $0.id.uuidString },
                isFirstGroupSetup: true,
                onSetupCompleted: { organizerSetupCompleted = true },
                opensAtNamePrompt: groupsOrganizerAccountOnly
            )
            .environment(SessionState.shared)
        }
        .modifier(GroupInviteModifier(
            showGroupInviteOnboarding: $showGroupInviteOnboarding,
            pendingInviteMetadata: $pendingInviteMetadata,
            pendingInviteZone: $pendingInviteZone,
            hasCompletedOnboarding: $hasCompletedOnboarding,
            activeInviteError: $activeInviteError,
            activeGroupSyncError: $activeGroupSyncError
        ))
        // El destino va en la lista de captura para que el `body` lo lea: sin eso la hoja puede salir con el de antes
        // (`.claude/rules/diseno/presentaciones.md`, `.sheet(isPresented:)` con el contenido de otro `@State`).
        .sheet(isPresented: $showSyncSettingsSheet) { [syncSettingsDestination] in
            ProfileView(initialDestination: syncSettingsDestination)
                .environment(SessionState.shared)
        }
        .sheet(isPresented: $showProTrialOffer, onDismiss: openPendingProTryNow) {
            // Y23-18: la oferta que pidió Primeros pasos, la suya; la de tras guardar un registro, la de siempre.
            if trialOfferIsSetupCompletion {
                SetupCompleteTrialOfferSheet(triedMethods: trialOfferTriedMethods,
                                             onTryNow: { pendingProTryNow = $0 }) { showProTrialOffer = false }
            } else {
                ProTrialOfferSheet(onTryNow: { pendingProTryNow = $0 }) {
                    showProTrialOffer = false
                }
            }
        }
        .sheet(isPresented: $showWhatsNew, onDismiss: {
            if let data = whatsNewData {
                lastSeenAppVersion = data.version
            }
            whatsNewData = nil
        }) {
            if let data = whatsNewData {
                WhatsNewSheet(features: data.features, version: data.version) {
                    showWhatsNew = false
                }
            }
        }
        .sheet(isPresented: $showFullModeActivation, onDismiss: settleReturnToFullSheet) {
            if let returnToFullSummary = SessionState.shared.returnToFullSummary {
                ReturnToFullYalaView(
                    summary: returnToFullSummary,
                    onFinished: { outcome in
                        pendingReturnToFullToast = true
                        // «Empezar de cero» ya volvió dentro de su borrado; «Seguir donde lo dejé» vuelve aquí.
                        if outcome == .keptEverything {
                            Task { @MainActor in await UsageModeService.returnToFull(context: modelContext) }
                        }
                        showFullModeActivation = false
                    },
                    onNotNow: { showFullModeActivation = false })
            } else {
            FullModeActivationView(
                // Paso 8 · la puerta privada de la activación borra SOLO la zona de iCloud. El store de una
                // sesión solo-grupos nunca espejó —lo local es suyo—, y el borrado local (`wipeAllUserData`)
                // además resetea el onboarding y el nombre: mandaría al Welcome a quien está activando.
                performICloudZoneWipe: { await performICloudCorpusWipe(.zoneOnly) },
                // **La otra puerta, la de «Restaurar → Empezar desde cero», y su borrado es OTRO.** Ahí sí
                // hay que llevarse las filas locales: para llegar a esa pantalla hubo relanzamiento, así que
                // el store ESPEJA y lo local es justo el corpus que la persona acaba de decidir no traerse
                // — borrar solo la zona lo dejaba entero y `NSPersistentCloudKitContainer` lo re-exportaba a
                // la zona recién creada. Preferencias y dominio de Grupos NO se tocan (`.importedRows`).
                performICloudZoneAndImportedRowsWipe: {
                    // **La gracia del wipe remoto se cancela ANTES de borrar, no en la rama de éxito.**
                    // `wipeAllUserData` guarda por lotes, así que un borrado que lance a media lista deja el
                    // `hasPersonalData` cayendo igual; ese `true → false` con la gracia viva se lee como «te
                    // borraron los datos en otro dispositivo» y levanta un alert que, colgando de este mismo
                    // anchor, **desmonta la sheet de la activación**. Mismo molde que `performDeviceCorpusWipe`.
                    cancelWipeGrace()
                    let failure = await performICloudCorpusWipe(.importedRows)
                    guard failure == nil else { return failure }
                    // **Se RE-MIDEN, no se bajan a `false`.** `hasExistingData` cuenta también los grupos y
                    // las bridgeadas, y aquí los grupos SIGUEN (decisión 2.2A): ponerlo a `false` sería
                    // mentirle a toda la app. El fetch vivo es además la lección del hallazgo nº1 de la
                    // review del PR hermano — escribir un `@State` no obliga a nadie a re-leerlo.
                    hasExistingData = checkHasExistingData()
                    hasPersonalData = checkHasPersonalData()
                    // **Y las filas PUENTEADAS de los grupos vuelven, porque este borrado se las lleva y
                    // nadie más las repone.** `wipeAllUserData` borra `TransactionItem` sin predicado, o sea
                    // también las que tienen `splitExpenseID`; los `SplitExpense` sobreviven (`.importedRows`
                    // no purga el dominio), pero su materialización personal no, y ningún camino la recrea:
                    // `retryPendingBridges` solo mira las que quedaron `bridgePending`, y el plan de cierre
                    // de `.freshPrivate` no converge. Sin esto, la persona conserva sus grupos y sus saldos
                    // —lo que este scope promete— con el Panel, los Registros y el Inbox vacíos de gastos de
                    // grupo, y sin que nadie se lo haya dicho.
                    //
                    // Va por la intención DURABLE y no llamando a la convergencia aquí, porque sus tres
                    // guards todavía no se cumplen: `hasPrivateSession` no se escribe hasta
                    // `completeFullActivation`, y converger antes haría que el bridge de una sesión
                    // solo-grupos BORRE las transacciones reales del gasto que re-puentea. La recoge
                    // `AppBootstrapper` en el arranque siguiente, con el gate de store listo que la espera
                    // de la sheet no tiene.
                    //
                    // **Las patas de las liquidaciones, con ella y no antes** (ticket
                    // `activation-start-fresh-drops-group-settlement-legs`). Este borrado también se las lleva, y el
                    // retome de `GroupsPendingBridgeIntent` —el camino del aviso tardío hasta el 2026-09-27— no espera
                    // a la sesión privada: tras un corte antes de `completeFullActivation` las re-puentearía con la
                    // forma de solo-grupos, sin el borrador de «¿de qué cuenta?», y nadie las volvería a tocar. La
                    // convergencia sí espera.
                    GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending()
                    GroupsBridgeRestoreConvergenceStore.markPending()
                    return nil
                }
            ) {
                showFullModeActivation = false
            }
            .environment(SessionState.shared)
            }
        }
        // Inbox alert as fullScreenCover (appears over any sheet).
        // Driven by @State set by the .contentView drain handler.
        // Setter real + onDismiss son la red contra teardowns externos (p.ej.
        // UIKit tumba la cadena al cerrar un sheet debajo): sin ellos el estado
        // queda pegado → cover fantasma invisible que bloquea toda la UI y
        // congela la readiness del router (hasActiveInboxAlert).
        .fullScreenCover(isPresented: Binding(
            get: { !activeInboxNotification.isEmpty },
            set: { if !$0 { activeInboxNotification = .init() } }
        ), onDismiss: {
            activeInboxNotification = .init()
        }) {
            InboxAlertModal(
                notification: activeInboxNotification,
                onViewInbox: {
                    RouterEntryGate.shared.submit(.presentInboxSheet)
                },
                onDismiss: {
                    activeInboxNotification = .init()
                }
            )
            .presentationBackground(.clear)
            .environment(SessionState.shared)
        }
    }

    /// Tramo 3: los observadores de ciclo de vida y de readiness.
    private func shellObservers(_ base: some View) -> some View {
        base
        .onAppear {
            themeManager.systemColorScheme = colorScheme
        }
        .onChange(of: colorScheme) { _, newScheme in
            themeManager.systemColorScheme = newScheme
        }
        // El proceso volvió a primer plano. **No el `scenePhase` de esta vista**: es el de SU ventana, y con varias el
        // usuario puede volver por otra y la líder quedarse detrás (fase 4 del carril adaptativo). Lo cuenta `YalaApp`
        // con el agregado del proceso; con una sola ventana dispara en el mismo momento que antes.
        .onChange(of: SceneRegistry.shared.appActivations) { _, _ in
            handleAppBecameActive()
        }

        .onChange(of: SessionState.shared.isWipingData) { _, _ in wipingDataChanged() }
        // El arranque asentó → se abre el gate `bootstrapPending` y la cola retenida drena
        // por prioridad (aviso de bandeja antes que paywall). Con el shell libre, `markReady`
        // bumpea revision y el `.onChange(revision)` de abajo hace el drain — NO llamarlo
        // también aquí: dos drains en el mismo tick montarían el paywall encima del aviso.
        .onChange(of: SessionState.shared.isBootstrapSettled) { _, settled in
            guard settled else { return }
            updateContentViewReadiness()
            // Si el shell sigue tapado NO hubo bump (markUnready no bumpea) y un intent que
            // supersede la cadena welcome esperaría un bump que no llega — el mismo re-peek
            // explícito que hace `dismissSplash` por el deadlock B4-04, aquí para el invite
            // que llega mientras el arranque aún corría.
            if ContentViewReadinessLogic.blocker(state: currentShellReadinessState()) != nil {
                drainContentViewIntents()
            }
        }
        // Fix carrera 2026-07-14: la fase de sign-out alimenta el blocker `signOutRelaunch`
        // como condición viva — cinturón explícito de recompute (leerla en el snapshot ya
        // registra el tracking @Observable; esto la hace grep-able junto a isWipingData).
        //
        // Y **re-mira la cola** (ticket `superseding-intent-can-strand-the-sign-out-coordinator`): un intent que
        // supersede el Welcome y llega con el cierre trabajando o bloqueado espera en la cola, y que la fase
        // vuelva a reposo no bumpea la revisión (`markUnready` no bumpea). Sin el re-peek, la invitación se
        // quedaba esperando un bump que no llega — el deadlock B4-04, en la salida del bloqueo.
        .onChange(of: CloudSessionSignOut.shared.phase) { _, _ in signOutPhaseChanged() }
        // Cross-node: un sheet de MainTabView visible bloquea las presentaciones
        // del shell (el cover del inbox alert no debe montarse encima y ser
        // tumbado por su dismiss — variante cross-node del bug TestFlight).
        .onChange(of: navigation.isMainTabModalVisible) { _, _ in updateContentViewReadiness() }
        // Shell-level modal flags gate readiness via pure-logic
        // ContentViewReadinessLogic. Encapsulated in a ViewModifier to keep
        // ContentView's body within the type-checker's budget.
        .readinessGateObservers(
            forceUpdateRequired: ForceUpdateGate.shared.isUpdateRequired,
            showOnboarding: showOnboarding,
            showWelcomeFlow: showWelcomeFlow,
            showLanguageSelection: showLanguageSelection,
            showWelcomeRestore: showWelcomeRestore,
            showInviteRecovery: showInviteRecovery,
            showWelcomeCloudSignIn: showWelcomeCloudSignIn,
            // Fix carrera 2026-07-14: la condición viva (la FASE) ES el blocker; el @State del
            // cover es la red visual — si la presentación tarda/falla, el router queda contenido igual.
            showSignOutRelaunch: showSignOutRelaunchCover
                || CloudSessionSignOut.shared.phase == .awaitingRelaunch,
            showFreshStartWipeAlert: showFreshStartWipeAlert,
            showFreshStartWipeFailedAlert: showFreshStartWipeFailedAlert,
            showLateICloudNotice: lateICloudNotice != nil,
            // Condición VIVA y no el `@State` del alert: la red de presentación toggla ese flag para
            // re-presentar, y con la matriz colgada de él cada reintento la abriría un instante.
            showRemoteWipeAlert: remoteWipeNoticePending,
            showICloudRestartAlert: showICloudRestartAlert,
            appleIDCloseNoticePending: appleIDCloseNotice != nil,
            // Condición VIVA del dominio, no un `@State`: el gesto que pidió el cierre puede bajar su flag
            // en el tap y el cierre sigue corriendo segundos después (regla 4 de Presentaciones).
            isSignOutWorking: CloudSessionSignOut.shared.phase == .working,
            hasActiveInviteError: activeInviteError != nil,
            hasActiveGroupSyncError: activeGroupSyncError != nil,
            activeInboxNotification: activeInboxNotification,
            showGroupInviteOnboarding: showGroupInviteOnboarding,
            showGroupsConsent: showGroupsConsent,
            showGroupsSignIn: showGroupsSignIn,
            showGroupsAccountIsCompleteBlock: showGroupsAccountIsCompleteBlock,
            showGroupsOrganizerName: showGroupsOrganizerName,
            showGroupsEducational: showGroupsEducational,
            showFullModeActivation: showFullModeActivation,
            showProTrialOffer: showProTrialOffer,
            showWhatsNew: showWhatsNew,
            showSyncSettingsSheet: showSyncSettingsSheet,
            recompute: updateContentViewReadiness
        )
        .onChange(of: AppRouter.shared.revision) { _, _ in
            routerRevisionChanged()
        }
        // .remoteOnboardingCompleted: dual-path. The intent goes through
        // RouterEntryGate too, but the readiness gate blocks .contentView
        // drain while showOnboarding=true — which is precisely when we need
        // the signal to fire (to dismiss that onboarding view from the
        // remote-completion event). Keep this observer to bypass the gate.
        .onReceive(NotificationCenter.default.publisher(for: .remoteOnboardingCompleted)) { _ in
            handleRemoteOnboardingCompleted()
        }
    }

    /// Extraído del `body` por presupuesto del type-checker (ver `ShellDataAlertsModifier`).
    @ViewBuilder
    private var languageSelectionCover: some View {
        LanguageSelectionView {
            showLanguageSelection = false
            if !hasCompletedOnboarding {
                presentNextOnboardingScreen()
            }
        }
        .environment(SessionState.shared)
    }

    /// Extraído del `body` por presupuesto del type-checker (ver `ShellDataAlertsModifier`).
    @ViewBuilder
    private var inviteRecoveryCover: some View {
        InviteRecoveryView(
            onSuccess: { url in
                showInviteRecovery = false
                AppBootstrapper.shared.handleInviteLink(url)
            },
            onBack: {
                // Vuelve al step del que SALIÓ («¿Cómo empiezas con tu grupo?»), no al chooser de nivel 1
                // («¿qué quieres hacer en Yala?»). Hasta el 2026-08-12 usaba el helper compartido con
                // `WelcomeRestoreView` —para el que `.chooser` SÍ es correcto, porque de ahí viene— y a
                // quien llegaba con un enlace le subía un nivel de más: para reintentar tenía que volver a
                // elegir «Vengo por un grupo». Es el mismo criterio que su hermano `returnToGroupsChooser`
                // explica en su comentario.
                returnToWelcomeChooser(dismissing: $showInviteRecovery, step: .groupsChooser)
            }
        )
        .environment(SessionState.shared)
    }

    /// Extraído del `body` por presupuesto del type-checker (ver `ShellDataAlertsModifier`).
    @ViewBuilder
    private var welcomeRestoreCover: some View {
        WelcomeRestoreView(
            onContinueWithSummary: { summary in
                showWelcomeRestore = false
                let destination = RestoreRouter.decide(isFullyPrefilled: summary.isFullyPrefilled)
                RestoreBreadcrumb.destination(String(describing: destination))
                MetricsService.canary(.iCloudRestoreOutcome, detail: String(describing: destination))
                switch destination {
                case .directToApp:
                    // Eje 1: el corpus personal bajó de iCloud y esta persona entra a usarlo.
                    SessionState.shared.hasPrivateSession = true
                    completeOnboardingAsRestoreSkip()
                    hasCompletedOnboarding = true
                    // La sesión privada nació en caliente: si la de Grupos ya estaba viva, sus grupos son de
                    // esta cuenta y no de la que el iCloud-KV del Apple ID recuerde (A · C1, 2026-10-19).
                    GroupsAssociationRegistrar.syncFromLiveSessionNow()
                    reEmitInviteAfterRestore()
                case .onboarding:
                    prefilledOnboardingData = summary
                    showOnboarding = true
                    // Parte F: el re-emit ocurre en el onComplete del OnboardingView
                    // (hasCompletedOnboarding=true ahí → reconnect, no re-oferta).
                }
            },
            onStartFresh: {
                // **«Empezar desde cero» va a la PUERTA del paso 4, no al onboarding.** Hasta el
                // 2026-09-14 este callback limpiaba dos preferencias y encendía `showOnboarding`:
                // **no borraba nada**, ni la zona de iCloud ni lo que el espejo ya había importado.
                // Como esta pantalla solo existe con el espejo adjunto
                // (`WelcomeMirrorRelaunchLogic.requiresMirror(.restoreICloud)`), el corpus seguía
                // bajando por debajo mientras la persona hacía su onboarding «de cero» — bajo un
                // copy que le acababa de prometer «sin tus datos previos».
                //
                // La puerta hace lo que este botón prometía y no cumplía: pregunta a CloudKit,
                // enseña las cifras y ofrece borrar (con segunda confirmación), restaurar o
                // cancelar. **Y pregunta algo que esta pantalla no puede medir**: el resumen del
                // restore cuenta FILAS DEL STORE (`ModelContext.iCloudAccountSummary`), así que un
                // import que no terminó dentro del tope sale de aquí con las cifras en cero
                // —`.notFound` sobre un corpus intacto—; la sonda de la puerta va a la zona.
                //
                // **La limpieza de residuales ya no corre aquí**, y es la regla de
                // `welcome-start-fresh-wipes-before-ask`: se limpia cuando se BORRA, no cuando se
                // pregunta. Aquel ticket exceptuó este call-site porque «el fresh-start ya estaba
                // confirmado y no hay alert que cancelar» — la puerta lo desmiente. No se pierde en
                // ninguna salida: si borra, limpia la puerta (`clearsResidualPreferencesOnWipe`); y
                // si sigue de largo, limpian el portal del relanzamiento o
                // `startFreshPrivateOnboarding`.
                prefilledOnboardingData = nil
                // **Y la persona vuelve a estar ELIGIENDO**, así que el chooser deja de constar como
                // visto. Lo cazó la review adversarial, y son DOS cosas distintas las que dependen de
                // ello — molde de `onCreateAnotherAccount`, que baja el mismo flag por el primer motivo:
                //
                //  · **Un kill aquí ya no se salta la puerta.** Con el flag en `true`,
                //    `presentNextOnboardingScreen` cae en su rama final y abre el onboarding privado
                //    DIRECTO: sin chooser y sin validar iCloud, con el espejo adjunto y el corpus
                //    intacto. O sea, este mismo bug por la puerta de atrás. Con el flag abajo vuelve al
                //    Hero, que es de donde esta persona salió.
                //  · **El neutro durable del borrado deja de ser inerte.** `armICloudCorpusWipe` arma
                //    también `armNeutralMount`, y su predicado es `armado && !hasShownWelcomeChooser`.
                //    A esta pantalla se llega con el flag YA marcado (lo pone `onSelectExistingOption`),
                //    así que el segundo término lo anulaba: un kill durante el borrado montaba espejo en
                //    el arranque siguiente y re-importaba justo lo que se estaba borrando.
                hasShownWelcomeChooser = false
                returnToWelcomeChooser(dismissing: $showWelcomeRestore, step: .privateICloudGate)
            },
            onOpenSettings: {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            },
            onBack: {
                // UX 2.2 · L6-11: «Volver» lleva a la pantalla desde la que se abrió Restaurar («¡Hola de nuevo!», o
                // el chooser si se vino de la puerta privada). Abierto al arrancar no hay origen apuntado: «¡Hola de
                // nuevo!», o el chooser con bypass (una sola entrada visible, sin sub-chooser).
                let back = welcomeRestoreOrigin ?? WelcomeBackStepLogic.existingBranchOrigin(
                    options: WelcomeFlowContainer.liveVisibleExistingOptions)
                welcomeRestoreOrigin = nil
                // Card z5dd, la misma instancia por el otro cover: «Restaurar» marca el chooser al encaminar
                // (`onSelectExistingOption` / `onSelectBranch(.restore)`) y volver de aquí es volver a elegir.
                hasShownWelcomeChooser = false
                returnToWelcomeChooser(dismissing: $showWelcomeRestore, step: back)
            },
            onNeedsMirrorRelaunch: {
                // UX 2.2 · L6-2: se entró a Restaurar SIN reabrir porque no había iCloud, y la persona acaba de
                // encenderlo. Buscar en este proceso no traería nada (el store montó sin el espejo), así que se pide
                // reabrir con el mismo destino durable que escribe el Welcome (`onNeedsMirrorRelaunch` del
                // contenedor): el arranque siguiente lo consume y vuelve aquí ya con el espejo puesto.
                // **`hasShownWelcomeChooser` se marca aquí también** (card 7e60, medido en el iPhone 14 el 2026-11-05).
                // Este comentario decía que ya estaba en `true` porque lo marcaba la elección de «Restaurar», y no siempre
                // hay elección: un destino `.restoreICloud` que el arranque consume abre Restaurar sin pasar por el
                // Welcome, y tras un cierre de sesión la marca está borrada. Sin ella, el neutro armado volvía a montar sin
                // espejo y esta misma línea pedía reabrir otra vez: «reabre Yala» en cada apertura. Mismo par que el
                // `onNeedsMirrorRelaunch` del contenedor del Welcome.
                hasShownWelcomeChooser = true
                StorageModePersistence.clearGroupsOnlyNeutralMount()
                WelcomePendingDestinationStore.set(.restoreICloud)
                returnToWelcomeChooser(dismissing: $showWelcomeRestore, step: .mirrorRelaunch)
            }
        )
        // Card ij0i: abrir Restaurar suelta la retención del iCloud-KV que dejó un cierre de sesión, y aplica en el acto
        // lo del Apple ID: el resumen del restore necesita el nombre. Desde aquí y no desde la pantalla, que no se toca.
        .onAppear { PreferenceSyncService.shared.releaseSignOutPreferenceHoldForRestore() }
        .environment(SessionState.shared)
    }

    /// El onboarding de 8 pasos. Extraído del `body` a una property porque la cadena de ese `body` está en
    /// el límite del type-checker: con este `OnboardingView` inline —medido cuando además llevaba el
    /// callback de la card «Solo grupos», retirada el 2026-09-10— la compilación muere con «unable to
    /// type-check this expression in reasonable time». Es el mismo motivo por el que la mitad de las
    /// presentaciones de esta vista viven en `ViewModifier`s separados.
    /// **Bienvenida 2.3 (Y23-04): el alta es la conversación de tres preguntas**, no el onboarding de ocho pasos (que
    /// sigue vivo para la activación de Yala completo). Propone el nombre que trajo Google o Apple si hay sesión de
    /// cuenta de Yala; con iCloud se escribe. Los efectos al terminar son los de siempre: es el mismo alta.
    @ViewBuilder
    private var onboardingCover: some View {
        // El destino lo dice dónde se guardan los datos, no la sesión del llavero: el llavero sobrevive a desinstalar, y
        // quien vuelve a entrar con iCloud veía «En tu cuenta de Yala» por la sesión vieja (barrido de la build 7).
        let livesInYalaAccount = WelcomeConversationView.livesInYalaAccount(storageMode: StorageModePersistence.read())
        WelcomeConversationView(
            providerName: livesInYalaAccount ? CloudAuthService.shared.capturedFullName() : nil,
            livesInYalaAccount: livesInYalaAccount,
            restoredName: prefilledOnboardingData?.userName,
            restoredCurrencyCode: prefilledOnboardingData?.primaryCurrencyCode,
            onCancel: {
                // Resetea `hasShownWelcomeChooser` para que la bienvenida se vuelva
                // a presentar (no salta al Chooser automáticamente).
                showOnboarding = false
                hasShownWelcomeChooser = false
                prefilledOnboardingData = nil
                presentNextOnboardingScreen()
            }
        ) {
            // Set flag BEFORE dismiss — onChange picks it up reliably
            // El alta REAL: aquí sí van los dos efectos de primera vez (ver `EntryOnboardingEffects`).
            applyEntryOnboardingEffects(.freshInstall)
            // Eje 1: el onboarding personal terminado ES el nacimiento de la sesión privada.
            SessionState.shared.hasPrivateSession = true
            hasCompletedOnboarding = true
            // Y la asociación de Grupos con la sesión viva, en el acto (A · C1, 2026-10-19).
            GroupsAssociationRegistrar.syncFromLiveSessionNow()
            showOnboarding = false
            prefilledOnboardingData = nil
            reEmitInviteAfterRestore()
        }
        .environment(SessionState.shared)
    }

    /// G3 · devuelve al organizador al step de los dos caminos. Es la salida de todo abandono de la rama
    /// (cancelar el educativo, el sign-in, el consent o el cover del nombre): el usuario ya salió del
    /// Welcome y debajo no hay shell —su alta no ha corrido—, así que dejarlo ahí sería el camino muerto
    /// que el chip prohíbe. Va al `.groupsChooser` y no al `.chooser` porque es donde estaba, y porque
    /// desde ahí puede reintentar o irse a la otra vía sin volver a recorrer el Hero.
    @MainActor
    private func returnToGroupsChooser() {
        welcomeFlowInitialStep = .groupsChooser
        showWelcomeFlow = true
    }

    /// Cierra el sub-flow del Welcome (Rama B o C) y devuelve al user al step del que salió.
    ///
    /// El `step` es EXPLÍCITO desde el 2026-08-12 y no tiene default: los dos llamadores vienen de sitios
    /// distintos —`WelcomeRestoreView` del chooser de nivel 1, `InviteRecoveryView` del sub-step de
    /// Grupos— y un default los volvería a igualar en silencio, que es el bug que este parámetro cierra.
    private func returnToWelcomeChooser(dismissing flag: Binding<Bool>, step: WelcomeFlowStep) {
        flag.wrappedValue = false
        welcomeFlowInitialStep = step
        showWelcomeFlow = true
    }

    private func dismissSplash() {
        withAnimation(.easeOut(duration: 0.4)) {
            splashOpacity = 0
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            showSplash = false
            SessionState.shared.isSplashDismissed = true

            // Router drains queued intents once readiness flips.
            updateContentViewReadiness()
            // B4-04: el handoff splash→welcome no genera revision bump (markUnready
            // no bumpea), así que el .onChange(revision) no re-dispara el drain. Un
            // re-peek explícito aquí permite que un group invite encolado durante el
            // splash cierre la cadena welcome y se presente.
            drainContentViewIntents()
        }
    }

    // MARK: - Router Consumer

    /// Builds the current shell readiness snapshot from @State + SessionState.
    /// Single source for both `updateContentViewReadiness` and the welcome-chain
    /// teardown decision in `drainContentViewIntents`.
    @MainActor
    private func currentShellReadinessState() -> ShellReadinessState {
        ShellReadinessState(
            // Condición VIVA = el gate; el @State del cover (showForceUpdateCover) es la red visual.
            forceUpdateRequired: ForceUpdateGate.shared.isUpdateRequired || showForceUpdateCover,
            isSplashDismissed: SessionState.shared.isSplashDismissed,
            isBootstrapSettled: SessionState.shared.isBootstrapSettled,
            isWipingData: SessionState.shared.isWipingData,
            showOnboarding: showOnboarding,
            showWelcomeFlow: showWelcomeFlow,
            showLanguageSelection: showLanguageSelection,
            showWelcomeRestore: showWelcomeRestore,
            showInviteRecovery: showInviteRecovery,
            showWelcomeCloudSignIn: showWelcomeCloudSignIn,
            // Fix carrera 2026-07-14: la condición viva (la FASE) ES el blocker; el @State del
            // cover es la red visual — si la presentación tarda/falla, el router queda contenido igual.
            showSignOutRelaunch: showSignOutRelaunchCover
                || CloudSessionSignOut.shared.phase == .awaitingRelaunch,
            showFreshStartWipeAlert: showFreshStartWipeAlert,
            showFreshStartWipeFailedAlert: showFreshStartWipeFailedAlert,
            showLateICloudNotice: lateICloudNotice != nil,
            // Condición VIVA y no el `@State` del alert: la red de presentación toggla ese flag para
            // re-presentar, y con la matriz colgada de él cada reintento la abriría un instante.
            showRemoteWipeAlert: remoteWipeNoticePending,
            showICloudRestartAlert: showICloudRestartAlert,
            appleIDCloseNoticePending: appleIDCloseNotice != nil,
            // Condición VIVA del dominio, no un `@State`: el gesto que pidió el cierre puede bajar su flag
            // en el tap y el cierre sigue corriendo segundos después (regla 4 de Presentaciones).
            isSignOutWorking: CloudSessionSignOut.shared.phase == .working,
            // Tampoco un `@State`: el bloqueo dura lo que tarde la persona en elegir salida, y su pantalla puede
            // ser un step del Welcome. No retiene el router; solo impide derribar esa cadena (ver el término).
            isSignOutBlocked: signOutIsBlocked,
            hasActiveInviteError: activeInviteError != nil,
            hasActiveGroupSyncError: activeGroupSyncError != nil,
            hasActiveInboxAlert: !activeInboxNotification.isEmpty,
            showGroupInviteOnboarding: showGroupInviteOnboarding,
            showGroupsConsent: showGroupsConsent,
            showGroupsSignIn: showGroupsSignIn,
            showGroupsAccountIsCompleteBlock: showGroupsAccountIsCompleteBlock,
            showGroupsOrganizerName: showGroupsOrganizerName,
            showGroupsEducational: showGroupsEducational,
            showFullModeActivation: showFullModeActivation,
            showProTrialOffer: showProTrialOffer,
            showWhatsNew: showWhatsNew,
            showSyncSettingsSheet: showSyncSettingsSheet,
            isMainTabModalVisible: navigation.isMainTabModalVisible
        )
    }

    /// Single source of truth for `.contentView` readiness. Called from every
    /// flag that can block shell presentation. Delegates to pure-logic
    /// `ContentViewReadinessLogic.isReady(state:)` so the gating matrix is
    /// testable independently of SwiftUI state.
    /// El proceso volvió a primer plano (ver el `onChange(of: appActivations)` del cuerpo).
    @MainActor
    private func handleAppBecameActive() {
        // Card y2vg: el arranque fue en segundo plano y dejó la hoja de quien vuelve para la primera activación.
        if ReturningUserSheetDeferral.pendingUntilActive {
            ReturningUserSheetDeferral.pendingUntilActive = false
            presentReturningUserSheetIfPending()
        }
        // GC-08: Recalculate user segment on each foreground activation
        UserSegmentService.shared.recalculate()
        // Si el cierre de una «Eliminar cuenta» retomado al arrancar no llegó (la quiescencia), se reintenta aquí.
        Task { await resumeAccountDeletionCloseIfPending() }
        // Cinturón del join intent: cubre "grupo ya local pero el reconcile
        // de boot se difirió por quiescencia". El propio reconciler gatea
        // por quiescencia y hace no-op sin intents.
        Task { @MainActor in
            await GroupJoinReconciler.reconcile(trigger: .foreground)
        }
        // Batch "salir de todos mis grupos" (D10): reanuda un batch a medio ejecutar al volver a
        // foreground. No-op sin trabajo pendiente; el orquestador gatea por quiescencia por grupo.
        Task { @MainActor in
            await GroupBatchLeaveOrchestrator.resume(trigger: .foreground)
        }
        // Re-chequeo de actualización al volver a foreground (una app que no se mata en días
        // no veía el banner). Barato: el cache de 24h de checkForUpdate hace no-op dentro de
        // la ventana. Solo returning-users (paridad con el boot, runReturningUserPostChecks);
        // un dismiss en sesión sobrevive (checkForUpdate no resetea dismissedInSession).
        if hasCompletedOnboarding {
            Task { await AppUpdateService.shared.checkForUpdate() }
        }
        // Forzado de actualización: re-evalúa contra el último snapshot (que un fetch de
        // foreground pudo refrescar). DARK en prod.
        ForceUpdateGate.shared.recompute()
        // El exit-on-background del relaunch terminal (decisión owner UX 2026-07-14) vive en YalaApp, NO aquí.
    }

    /// Recalcula la matriz. **Bloquear es inmediato; liberar va una vuelta del main actor después.**
    ///
    /// Casi todos los llamadores son acciones de `onChange` (`ReadinessGateObservers`, `isWipingData`, el
    /// asentamiento del arranque, la fase del cierre…), que corren DENTRO de la actualización de la vista. Liberar
    /// ahí es `markReady`, que sube la `revision`, y medido el 2026-10-08 el `.onChange(of: revision)` de este mismo
    /// cuerpo a veces no llega a ver ese bump: la cola no vuelve a drenar y lo retenido —oferta de prueba, aviso de
    /// bandeja, invitación— no sale hasta relanzar la app (1 de 7-16 arranques al cerrar la hoja del cambio de
    /// Apple ID o el aviso de vaciado remoto). Fuera de la actualización, el bump re-evalúa el cuerpo y llega.
    ///
    /// Solo se aplaza la liberación, y por eso no abre ninguna ventana: un bloqueo que llega en el mismo tick que
    /// un drenaje sigue reteniendo en el acto, y la vuelta aplazada vuelve a medir la matriz antes de liberar.
    /// Liberar más tarde solo retrasa un drenaje; nunca añade otro.
    @MainActor
    private func updateContentViewReadiness() {
        guard ContentViewReadinessLogic.blocker(state: currentShellReadinessState()) == nil else {
            applyContentViewReadiness()
            return
        }
        Task { @MainActor in applyContentViewReadiness() }
    }

    /// Publica el blocker y marca el consumidor en el acto. Directo solo desde `drainContentViewIntents`, que drena
    /// en la misma llamada y no depende de que el `onChange(of: revision)` vea el bump; el resto pasa por
    /// `updateContentViewReadiness`.
    @MainActor
    private func applyContentViewReadiness() {
        let state = currentShellReadinessState()
        let currentBlocker = ContentViewReadinessLogic.blocker(state: state)
        // Publica el blocker para los guards de drain de .mainTab/.panel
        // (Clase D): con el shell tapado, sus intents esperan en cola.
        // Choke point único — en la ventana líder, `SceneNavigation.shellModalBlocker` no tiene otro escritor.
        if navigation.shellModalBlocker != currentBlocker {
            navigation.shellModalBlocker = currentBlocker
        }
        let ready = currentBlocker == nil
        if ready {
            AppRouter.shared.markReady(.contentView, in: navigation.id)
        } else {
            AppRouter.shared.markUnready(.contentView, in: navigation.id)
            if let blocker = currentBlocker {
                #if DEBUG
                print("ContentView readiness blocked by: \(blocker)")
                #endif
                // Throttle telemetry: only fire for non-trivial blockers (skip splash/lock
                // which are common boot states; surface user-visible modals only).
                let surfacedBlockers: Set<String> = [
                    "activeInboxAlert", "groupInviteOnboarding",
                    "fullModeActivation", "remoteWipeAlert", "iCloudRestartAlert",
                    "freshStartWipeAlert", "inviteError",
                    "groupSyncError"
                ]
                if surfacedBlockers.contains(blocker) {
                    MetricsService.routingReadinessBlocked(blocker: blocker)
                }
            }
        }
    }

    /// `true` con el cierre de sesión en `.blocked`, sea cual sea su motivo. Lee la fase del coordinador, así que
    /// `@Observable` la rastrea desde el snapshot.
    @MainActor
    private var signOutIsBlocked: Bool {
        if case .blocked = CloudSessionSignOut.shared.phase { return true }
        return false
    }

    /// La fase del cierre cambió: recomputa la matriz y, si el shell sigue tapado, re-mira la cola — el mismo
    /// re-peek explícito que hacen `dismissSplash` y el asentamiento del arranque por el deadlock B4-04. Con el
    /// shell libre no hace falta: `markReady` bumpea y el `.onChange(revision)` drena.
    @MainActor
    private func signOutPhaseChanged() {
        updateContentViewReadiness()
        if ContentViewReadinessLogic.blocker(state: currentShellReadinessState()) != nil {
            drainContentViewIntents()
        }
        resumeOnboardingRoutingDeferredForRelaunch()
    }

    /// Card 7e60: el cierre se consumó en caliente y volvió a reposo sin pedir reabrir. Lo que el arranque calló esperando
    /// el relanzamiento se hace ahora, una vez: con el onboarding sin hacer, el Welcome. Si el cambio abortó, la fase se
    /// queda en `.awaitingRelaunch` y esto no corre: el cover terminal sigue mandando y el destino del arranque siguiente
    /// queda intacto (el motivo del `guard` de `presentNextOnboardingScreen`).
    @MainActor
    private func resumeOnboardingRoutingDeferredForRelaunch() {
        guard SignOutDeferredRoutingLogic.resumes(deferred: onboardingRoutingDeferredForRelaunch,
                                                  phase: CloudSessionSignOut.shared.phase) else { return }
        onboardingRoutingDeferredForRelaunch = false
        // Las guardas de los otros que lo llaman: con el Welcome o la invitación ya puestos, ellos mandan.
        guard !hasCompletedOnboarding, !showWelcomeFlow, !showGroupInviteOnboarding else { return }
        presentNextOnboardingScreen()
    }

    /// Cada cambio de la cola. Antes de drenar, si el aviso de borradores nuevos está en pantalla y en la cola espera la
    /// orden de abrir la Bandeja (el toque en la notificación de Apple Pay llegó con el aviso ya presentado), el aviso se
    /// cierra como con «Más tarde»: la Bandeja sale en su lugar y enseña lo mismo (ticket
    /// `notification-tap-opens-inbox-then-inbox-notice-pops-after`). Las firmas ya se quemaron al presentarlo.
    private func routerRevisionChanged() {
        if !activeInboxNotification.isEmpty,
           AppRouter.shared.contains(where: IntentSupersessionLogic.opensInbox) {
            activeInboxNotification = .init()
        }
        drainContentViewIntents()
    }

    /// Drains one `.contentView` intent per revision bump. Single-intent
    /// drain — handler may enqueue new intents, they process next tick.
    @MainActor
    private func drainContentViewIntents() {
        // Una hoja de OTRA pestaña no publica nada: se pregunta a UIKit por la ventana, como el Panel. Se mide ANTES del
        // derribo de la cadena del Welcome de abajo, y solo con la matriz libre (`contentViewHoldsForForeignPresentation`).
        let shellClear = ContentViewReadinessLogic.blocker(state: currentShellReadinessState()) == nil
        let windowPresentationVisible = shellClear && ModalPresentationProbe.isAnythingPresented(
            in: SceneRegistry.shared.windowScene(for: navigation.id))
        let heldForForeignPresentation: (RouterIntent) -> Bool = {
            RouterConsumerGateLogic.contentViewHoldsForForeignPresentation(
                $0, shellClear: shellClear, windowPresentationVisible: windowPresentationVisible)
        }
        // B4-04: un intent que supersede la cadena welcome (los sheets del invite backend)
        // está diseñado para REEMPLAZARLA, no apilarse. El cover del WelcomeFlow
        // bloquea el readiness que necesita drenar ese intent → deadlock: el welcome
        // bloquea el propio intent que lo cerraría. Si la cadena welcome es el ÚNICO
        // blocker, ciérrala para que el drain (y la presentación) procedan.
        if let next = AppRouter.shared.peekNext(for: .contentView, in: navigation.id),
           next.supersedesWelcomeChain,
           ContentViewReadinessLogic.isBlockedSolelyByWelcomeChain(state: currentShellReadinessState()) {
            dismissWelcomeChainForSupersedingIntent(for: next.id)
            applyContentViewReadiness()  // recompute síncrono → markReady(.contentView)
        }
        // **La matriz se re-mide VIVA antes de drenar** (card pvwt, ticket
        // `maintab-drain-publishes-its-sheet-after-contentview-may-drain`). El router dice «listo» con lo que la matriz
        // supo en su último `onChange`; una hoja que MainTab acaba de abrir publica `isMainTabModalVisible` en la misma
        // vuelta, pero la matriz solo se entera por su observador, que puede correr DESPUÉS del `onChange(of: revision)`
        // (el orden que en iOS 26.5 destapó el ticket hermano). Tapada de verdad, se bloquea en el acto y no se drena:
        // al soltarse, la liberación de siempre sube la `revision` y drena.
        // Por `update…`, que con la matriz tapada bloquea en el acto y nunca libera aquí dentro.
        // Card ulks: Ajustes abierto desde el propio shell (la hoja de sincronización) sí tapa la matriz, y ahí el aviso de
        // integridad esperaba a que la persona la cerrara. Mismo gesto que con Ajustes de una pestaña: se le pide que se
        // cierre, y al cerrarse la matriz se libera y drena como siempre.
        if ContentViewReadinessLogic.blocker(state: currentShellReadinessState()) == "syncSettingsSheet",
           AppRouter.shared.peekNext(for: .contentView, in: navigation.id,
                                     where: RouterConsumerGateLogic.closesSettingsFirst) != nil {
            navigation.settingsCloseRequest &+= 1
        }
        if ContentViewReadinessLogic.blocker(state: currentShellReadinessState()) != nil {
            updateContentViewReadiness()
            return
        }
        // **Card ulks · un aviso de integridad con Ajustes delante cierra Ajustes y sale después** (decisión de Jürgen del
        // 2026-11-04, opción A). No se presenta y se cierra en la misma vuelta: el aviso se retiene, Ajustes se cierra solo
        // (`settingsCloseRequest`) y el reintento de 300 ms lo drena con la ventana ya libre.
        let settingsPresented = navigation.isSettingsSheetPresented
        if AppRouter.shared.peekNext(for: .contentView, in: navigation.id, where: {
            RouterConsumerGateLogic.contentViewClosesSettingsFirst(
                $0, shellClear: shellClear, settingsPresented: settingsPresented,
                windowPresentationVisible: windowPresentationVisible)
        }) != nil {
            navigation.settingsCloseRequest &+= 1
            scheduleForeignPresentationRedrain()
            return
        }
        // Con varias ventanas (iPad) el aviso sale en esta, la líder, y Ajustes abierto en OTRA seguiría enseñando lo de
        // antes: se le pide cerrarse también. Ahí no hay nada que retener.
        if AppRouter.shared.peekNext(for: .contentView, in: navigation.id,
                                     where: RouterConsumerGateLogic.closesSettingsFirst) != nil {
            for other in SceneRegistry.shared.allNavigations where other.id != navigation.id && other.isSettingsSheetPresented {
                other.settingsCloseRequest &+= 1
            }
        }
        // Los diferibles esperan a que se cierre la hoja; los críticos que vengan detrás salen igual. Y un diferible cede
        // su turno a la hoja de MainTab que vaya delante en la cola (`NoticeOrderLogic`): sin esto salía el del consumidor
        // que mirase antes, no el de más prioridad. No reprograma nada: MainTab drena la suya, y al cerrarla
        // `isMainTabModalVisible` libera la matriz y esto vuelve a mirar.
        let windowID = navigation.id
        guard let intent = AppRouter.shared.drainNext(
            for: .contentView, in: windowID,
            skipping: { heldForForeignPresentation($0) || AppRouter.shared.shellNoticeAhead(of: $0, in: windowID) != nil })
        else {
            if AppRouter.shared.peekNext(for: .contentView, in: navigation.id, where: heldForForeignPresentation) != nil {
                scheduleForeignPresentationRedrain()
            }
            return
        }
        // **Lo que el manejador encienda tapa la cola en ESTA vuelta, no en la del `onChange` que lo observa.** El aviso
        // de vaciado remoto, el de bandeja o la oferta suben su condición viva aquí abajo, pero la matriz solo se
        // entera por `ReadinessGateObservers`, y `drainNext` acaba de subir la `revision`: medido el 2026-10-13 en el CI
        // (iOS 26.5), el `onChange(of: revision)` corría ANTES que el observador, con el router aún «listo», y drenaba
        // la oferta encima del aviso — 8 de ~60 arranques. Una de las dos presentaciones del anchor se perdía: o el aviso
        // no salía, o la oferta quedaba retenida para siempre tras contestarlo (ticket
        // `drained-notice-lets-the-next-intent-drain-before-the-matrix-blocks`). `updateContentViewReadiness` bloquea en
        // el acto y libera una vuelta después, así que esto no añade ningún drenaje.
        defer { updateContentViewReadiness() }
        // La cadena del invitado (firmar, consentir, la hoja o su puerta) releva a la bienvenida: «Abriendo tu
        // invitación…» ya cumplió (card z81w). Aquí y no en `dismissWelcomeChainForSupersedingIntent`, que solo corre con
        // el Welcome como único bloqueo: si la hoja sale sin pasar por ahí y la persona la cancela, el Welcome volvería
        // con la pantalla de apertura puesta hasta el techo.
        if intent.supersedesWelcomeChain {
            InviteOpeningState.shared.finish(.handedOver)
        }
        switch intent {
        case .showInboxAlert(let notif):
            activeInboxNotification = notif
            // Presentación real → recién ahora se queman las firmas de los drafts
            // (consume-once persistente). Ver commitPendingInboxAlertSignatures.
            AppBootstrapper.shared.commitPendingInboxAlertSignatures()
        case .presentTrialOffer:
            // A quien ya usó la prueba no se le enseña la oferta (UX 2.2 · L17-5). Se re-mide aquí, al drenar: es lo
            // último que se sabe. Sin precios no se sabe, y la oferta se queda armada para el arranque siguiente.
            let store = StoreKitManager.shared
            let decision = ProPlanStatusLogic.trialOfferDecision(
                eligibilityKnown: store.isIntroOfferEligibilityKnown,
                isEligible: store.offeredTrialDays != nil,
                isReturning: store.currentProHistory == .returning
            )
            switch decision {
            case .present:
                showProTrialOffer = true
            case .presentComeBack:
                // Lote P15: quien ya estuvo en Pro ve la invitación a volver en vez del silencio (la hoja de siempre,
                // que dice «Vuelve a Yala Pro» y «Volver a Pro» por sí sola).
                showProTrialOffer = true
            case .dropForever:
                // Corte silencioso 4 del ticket `oferta-de-un-mes-se-cae-en-silencio`: Apple dice que no tiene derecho.
                #if DEBUG
                print("ContentView: oferta de prueba descartada: la cuenta ya usó su prueba")
                #endif
            case .holdForLater:
                // Corte 5: sin precios de la App Store no se sabe; se queda armada para el arranque siguiente.
                #if DEBUG
                print("ContentView: oferta de prueba retenida: precios sin cargar")
                #endif
                return
            }
            // Drain == presentación real (mismo nodo que ancla el sheet, y con la
            // matriz completa solo drena con el anchor libre). Limpiar aquí — y no
            // en los productores — permite re-emitir tras un drop transient.
            SessionState.shared.needsPostOnboardingTrial = false
            SessionState.shared.trialOfferMomentReached = false
            // Y23-18: qué oferta se pidió se consume aquí, con la presentación o con la que ya no saldrá.
            trialOfferIsSetupCompletion = SetupCompleteTrialOfferLogic.takePendingOffer()
            trialOfferTriedMethods = SetupCompleteTrialOfferLogic.takeTriedMethods()
            // La oferta del final de Primeros pasos vende el mes gratis; la invitación a volver va en la de siempre (P15).
            if decision == .presentComeBack { trialOfferIsSetupCompletion = false }
        case .presentWhatsNew(let features, let version):
            whatsNewData = (features: features, version: version)
            showWhatsNew = true
        case .presentLateICloudMirrorNotice(let notice):
            lateICloudNotice = notice
        case .showInviteError(let detail):
            // El fallback del cuerpo vacío vivía en la vista; se mueve al productor para que la alerta
            // no tenga que saber de qué camino viene el texto.
            activeInviteError = InviteAlertContent(
                title: String(localized: "groups.invite.linkInvalidTitle"),
                message: detail.isEmpty ? String(localized: "groups.invite.linkInvalidDetail") : detail
            )
        case .showGroupArchivedNotice(_, let groupName):
            // g13_05: el enlace es bueno y el grupo existe — está archivado. Se enseña como ESTADO, con
            // el título (que lleva el nombre del grupo) y el cuerpo de `groups.reconnect.archived.*`, ya
            // traducidos a 16 idiomas y hasta hoy sin ningún consumidor. Su tercer string, `.cta`
            // («Entendido»), NO se usa: ver el aviso medido en `InviteAlertContent`.
            activeInviteError = InviteAlertContent(
                title: L10n.Groups.Reconnect.archivedTitle(groupName),
                message: L10n.Groups.Reconnect.archivedBody
            )
        case .showGroupSyncError(let message):
            activeGroupSyncError = message
        case .iCloudMismatch:
            showICloudRestartAlert = true
        case .appleIDChangedClosePrivate:
            // Cinturón: con un aviso pendiente la matriz ya no deja drenar este intent, así que esta rama no
            // debería ver uno puesto. Si algún día lo viera, volver a `.asking` enseñaría la pregunta sobre un
            // cierre que ya corre.
            if appleIDCloseNotice == nil { appleIDCloseNotice = .asking }
        case .remoteWipe(let skipOnboarding):
            handleRemoteWipeSignal(onboardingAlreadyDone: skipOnboarding)
        case .presentRemoteWipeNotice:
            presentRemoteWipeNoticeIfStillTrue()
        case .remoteOnboardingCompleted:
            handleRemoteOnboardingCompleted()
        case .presentStorageSettings:
            // L24b · YAL-72: la segunda salida del bloqueo de Grupos. Misma hoja que el banner de sincronización (ya en
            // la matriz de readiness), abierta en «Dónde viven tus datos».
            syncSettingsDestination = .storageMode
            showSyncSettingsSheet = true
        case .presentIntegrationGuide(let destino):
            // YAL-55: el QR de una guía de la web. La misma hoja, abierta en esa guía y en ese paso.
            syncSettingsDestination = .integracionGuia(destino)
            showSyncSettingsSheet = true
        case .presentFullModeActivation:
            // Card p0iu: con la sesión privada viva y «Solo grupos» elegido, el intent es la VUELTA, no la activación
            // (que repetiría la bienvenida). Lo piden Ajustes, Más, «Cómo usas Yala», el widget y el enlace.
            if SessionState.shared.isGroupsOnlyByChoice {
                beginReturnToFull()
            } else if SessionState.shared.isGroupsFocusedShell {
                SessionState.shared.returnToFullSummary = nil
                showFullModeActivation = true
            }
            // Con Yala completo ya puesto (un toque del widget que esperó en la cola mientras la vuelta terminaba), no hay
            // nada que activar: abrir la activación sobre una sesión completa repetiría la bienvenida.
        // G4-invites (A2): flujo backend sign-in → consent → (onboarding fresco) → join.
        // **El drenado NO mira `groupsBackendEnabled`, y es a propósito.** El kill lo respeta cada PRODUCTOR
        // antes de emitir: crear grupo y su form (`GroupCreateRoutingLogic`), los empty states y el educativo
        // del tab (`flagOn`), las invitaciones (`GroupInviteChannelRoutingLogic`), re-unirse
        // (`GroupBackendCapability.current`) y —desde 2026-10-02— «Asociar» / «Entrar» de Ajustes
        // (`GroupsAssociationSection.requestSignIn`), que hasta ese día era el único que no lo miraba. Un
        // guard aquí descartaría el intent EN SILENCIO: un toque sin respuesta, y sin salida los flujos ya
        // abiertos que lo re-emiten («Usar otra cuenta»). Un productor nuevo decide él, con el flag leído
        // después de `refreshIfDue(force: true)`. Las vistas
        // (GroupsBackendInviteModifier) son sheets del MISMO anchor — entran a la matriz
        // (`groupsConsent`/`groupsSignIn`) y el drain se retiene mientras un nodo superior tape.
        case .presentGroupsConsent(let zone):
            pendingGroupsJoinZone = zone
            showGroupsConsent = true
        case .presentGroupsSignIn(let zone):
            pendingGroupsJoinZone = zone
            showGroupsSignIn = true
        // G3: un solo intent para toda la rama organizador — el paso se RE-DECIDE aquí con condiciones
        // vivas en vez de viajar en el payload.
        case .presentGroupsOrganizerStep:
            advanceGroupsOrganizerFlow()
        case .presentGroupsInviteNeutralGate(let zone):
            // **La puerta del invitado.** No presenta nada propio: reabre el Welcome en su step
            // `.groupsGate` con el propósito de la invitación, que es el motor de borrado ya probado.
            //
            // **Se re-mide al llegar, y no se confía en el veredicto del productor** (regla del repo): el
            // intent pudo quedar retenido bajo un cover, y entre el submit y esta línea puede haber
            // mediado el relanzamiento entero que esta pantalla provoca. Quien llega ya neutro encuentra
            // `.proceed` y sale sin tocar nada.
            //
            // El propósito se escribe EXPLÍCITO junto al step, en la misma vuelta: son un par, y
            // separarlos es lo que haría que esta invitación entrara por la rama que informa-y-borra.
            welcomeGroupsChooserOrigin = .chooser  // un Welcome que empieza de nuevo no hereda el origen del anterior (mgaj)
            welcomeGroupsProvider = nil
            welcomeShowcaseDoor = .finances
            welcomeFlowInitialStep = .groupsGate(purpose: .acceptInvite(groupID: zone))
            showWelcomeFlow = true
        case .presentGroupBackendInviteOnboarding(let zone):
            // Condición viva al drenar (regla del repo): el intent pudo quedar retenido bajo un cover; si
            // la persona YA confirmó la invitación mientras tanto, no re-presentar — continuar el flujo
            // directo (join).
            //
            // Esta es la SEGUNDA puerta con el mismo corte, y hasta 2026-09-05 preguntaba
            // `!hasCompletedOnboarding`, igual que la tabla. Corregir solo la tabla no habría arreglado
            // nada: el intent llegaba aquí y este `else` lo mandaba a `continueFlow` → join. Tiene que
            // preguntar LO MISMO que `GroupBackendInviteEntryLogic.nextStep`, y por eso lee el mismo hecho
            // del mismo sitio.
            //
            // TRES estados, no dos, y el tercero es el que un `?? false` convertía en daño: **sin entry**
            // no hay nada que confirmar. El intent puede morir entre el submit y este drenaje —el pull baja
            // el member y `.correctAndClear` lo limpia mientras un blocker retiene la cola—, y leer esa
            // ausencia como «no confirmó» le presenta la hoja a alguien que YA está dentro del grupo, con
            // el visual genérico y un CTA que no puede hacer nada (`reconcile` sale por su
            // `guard !entries.isEmpty`). Sin entry no se presenta: no se pide confirmar lo que ya no existe.
            let pendingEntry = PendingJoinStore.entry(zoneName: zone)
            // L12-17 · la tarjeta ya dijo «Unirme» y falta cuenta o consentimiento: lo que toca es seguir la cadena, no
            // volver a enseñarla (una vuelta a primer plano con ella delante deja otra petición en cola).
            if let pendingEntry, !pendingEntry.isInviteConfirmed,
               GroupInviteGroupFirstLogic.skipsSheetToContinueChain(
                   hasAcceptedGroupCard: pendingEntry.hasAcceptedGroupCard,
                   hasSession: GroupBackendInviteEntryHandler.hasSessionProvider(),
                   isConsented: GroupBackendInviteEntryHandler.isConsentedProvider()) {
                Task { @MainActor in
                    await GroupBackendInviteEntryHandler.continueFlow(zoneName: zone)
                }
                break
            }
            switch pendingEntry?.isInviteConfirmed {
            case .some(false):
                // La marca sale del intent PERSISTIDO, no del payload: es lo que hace que también la
                // tenga el invitado que llegó desde la web con la app cerrada, que es el caso normal.
                // Antes esta línea era `= nil` con el comentario «backend: sin CKShare metadata — visual
                // genérico»: cierto entonces (el tipo exigía un `CKShare.Metadata` que el canal backend
                // no tiene) y por eso el nombre del grupo no llegaba nunca. `nil` sigue siendo el
                // fallback correcto — un enlace sin cosméticos pinta el visual genérico.
                pendingInviteMetadata = PendingJoinStore.entry(zoneName: zone)?.branded
                pendingInviteZone = zone
                showGroupInviteOnboarding = true
            case .some(true):
                Task { @MainActor in
                    await GroupBackendInviteEntryHandler.continueFlow(zoneName: zone)
                }
            case .none:
                break
            }
        default:
            break
        }
    }

    /// Cerrar una hoja de otra pestaña no cambia nada que `ContentView` observe, así que nadie re-drenaría: se vuelve a
    /// mirar cada 300 ms mientras quede un aviso diferible retenido por eso (molde de
    /// `PanelShell.scheduleUnpublishedPresentationRedrain`). Un reintento a la vez; cada vuelta que siga retenida programa
    /// la siguiente desde `drainContentViewIntents`.
    @MainActor
    private func scheduleForeignPresentationRedrain() {
        guard foreignPresentationRedrain == nil else { return }
        foreignPresentationRedrain = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }
            foreignPresentationRedrain = nil
            // `ContentView` no tiene `onDisappear` que cancele esto: si esta ventana dejó de ser la líder (se cerró, o
            // ascendió otra), su `ContentView` ya no drena y el bucle se corta aquí.
            guard SceneRegistry.shared.leaderID == navigation.id else { return }
            drainContentViewIntents()
        }
    }

    /// G3 · el avance de la rama organizador, y el ÚNICO sitio que lo decide.
    ///
    /// Los dos primeros pasos encienden los sheets que ya existen (`GroupsBackendInviteModifier` es su
    /// dueño único: un anchor propio sería la regla (4) de Presentaciones, dos anchors ante el mismo
    /// observable) con `pendingGroupsJoinZone = nil`, que es lo que los distingue del camino del invitado.
    /// El último NO presenta nada: pide el formulario en el tab Grupos, donde ya vive su anchor.
    @MainActor
    private func advanceGroupsOrganizerFlow() {
        // Condición viva al drenar: un intent retenido bajo un cover puede llegar con la rama ya abandonada
        // (cancel de un sheet), y entonces no hay nada que avanzar.
        guard groupsOrganizerFlowActive else { return }

        // C3 · **la rama entera no existe en sesión secundaria.** La puerta del Welcome
        // (`WelcomeGroupsGateView`) ya lo comprueba por su cuenta, así que esto es defensa en profundidad,
        switch GroupsOrganizerFlowLogic.nextStep(
            // C2 · el PRIMER escalón. La señal es la misma que usa el tab (`GroupsOnboardingLogic`), con su
            // término legacy incluido: quien completó su alta en modo Grupos antes de C2 ya vio el suyo.
            hasSeenEducational: GroupsOnboardingLogic.hasSeenAnyGroupsEducational(
                hasShownOnboarding: appPreferences.hasShownGroupsOnboarding,
                hasPrivateSession: SessionState.shared.hasPrivateSession,
                hasCompletedSetup: hasCompletedOnboarding),
            hasSession: CloudAuthService.shared.hasSession,
            isConsented: GroupsConsentState.isAccepted,
            // Se lee del `UserDefaults` y NO del `@AppStorage` a propósito: el espejo observable se actualiza
            // por notificación y puede ir un paso por detrás justo después de un alta; si aún dijera `false`,
            // la cadena volvería a `.presentName` — un alta repetida. El `UserDefaults` es la verdad
            // inmediata. (El caso medido era la card «Solo grupos», que escribía el trío en esta misma
            // función y re-submitía; se retiró el 2026-09-10 y la lectura se queda.)
            // Hasta el 2026-09-12 esto iba al CAJÓN de la sesión y no a `.standard` (decisión del owner
            // 2026-09-03); hoy hay un solo dominio. Aquel reparto existía porque quien escribe
            // ese trío es `GroupsOrganizerOnboarding`, que ya va por la puerta
            // (`writer.setLocal` → `PreferenceSyncService.local`). Leerlo de `.standard` preguntaba por la
            // dueña justo después de haber escrito en el cajón de la visita.
            hasCompletedSetup: UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)
        ) {
        case .presentEducational:
            showGroupsEducational = true
        case .presentSignIn:
            pendingGroupsJoinZone = nil
            showGroupsSignIn = true
        case .presentConsent:
            pendingGroupsJoinZone = nil
            showGroupsConsent = true
        case .presentName:
            // Quien vuelve con la misma cuenta y ya está en sus grupos no rellena el formulario del primer grupo: el alta
            // se completa con el nombre que ya tiene allí y aterriza en Grupos (`ReturningGroupsMemberLogic`).
            if let name = returningGroupsMemberName() {
                GroupsOrganizerOnboarding.completeSetup(displayName: name, context: modelContext)
                groupsOrganizerFlowActive = false
                navigation.selectedMainTab = .groups
                return
            }
            navigation.isWelcomeGroupFormOpen = true
            showGroupsOrganizerName = true
        case .presentGroupForm:
            // La rama termina aquí: el form lo abre `GroupsContainerView` al montar el tab (molde de
            // `pendingNewGroupExpense`). Y si el usuario lo cancela, aterriza en el empty state estándar
            // con su CTA «crear grupo» — la red ya existía, por eso el último paso puede ser el form.
            groupsOrganizerFlowActive = false
            navigation.selectedMainTab = .groups
            navigation.pendingNewGroupForm = true
        }
    }

    /// El nombre con el que la cuenta de la sesión ya está en sus grupos, si el canal ya los bajó. `nil` = se pregunta.
    @MainActor
    private func returningGroupsMemberName() -> String? {
        let members: [SplitMember]
        do {
            members = try modelContext.fetch(FetchDescriptor<SplitMember>())
        } catch {
            #if DEBUG
            print("ContentView: Error leyendo los miembros de grupos: \(error)")
            #endif
            return nil
        }
        return ReturningGroupsMemberLogic.returningName(
            members: members.map {
                ReturningGroupsMemberLogic.Member(
                    userID: $0.userID, memberKey: $0.memberKey, status: $0.status,
                    displayName: $0.displayName, joinedAt: $0.joinedAt)
            },
            currentUserID: CloudAuthService.shared.currentUserID
        )
    }

    /// **Bloque [I]** · la cuenta que firmó en la puerta de Grupos lleva Yala completo y no hay sesión
    /// privada que respetar: se adopta y se aterriza en Grupos.
    ///
    /// **Reencamina al cover del Welcome en vez de adoptar aquí**, y no es una comodidad: la pantalla de
    /// adopt —con su progreso, su guard cross-cuenta, su auto-resume y sus seis fases terminales— vive en
    /// `WelcomeCloudSignInView`, cuyo docblock prohíbe instanciarla en paralelo (dos anchors ante el mismo
    /// flujo es la regla (4) de Presentaciones, y ya costó el bug del sign-out del 2026-07-14). Con la
    /// sesión ya viva, `runSignInFlow` salta el sign-in y sigue por `exists` → guard → adopt: es
    /// literalmente el camino que el alta born-cloud usa cuando su claim dice `existing_stable`.
    ///
    /// La pestaña se selecciona **antes**, por debajo del cover, así que al cerrarse la persona ya está en
    /// Grupos sin necesidad de un testigo durable. Si el adopt termina pidiendo relanzamiento, eso se
    /// pierde con el proceso: la invitación se retoma sola en el arranque —vive en `PendingJoinStore`, que
    /// sobrevive— y quien venía a CREAR un grupo aterriza en el Panel. Darle durabilidad a ese intent es
    /// del paso 12 y tiene ticket.
    @MainActor
    private func adoptCompleteAccountFromGroups() {
        // La rama de Grupos se apaga: quien conduce a partir de aquí es la máquina de migración, y dejarla
        // encendida haría que un cancel del cover devolviera al usuario al Welcome de grupos.
        groupsOrganizerFlowActive = false
        navigation.selectedMainTab = .groups
        // Lote L07 (ticket `groups-organizer-intent-is-lost-on-relaunch`): si el adopt termina pidiendo relanzar, la
        // pestaña y la rama se pierden con el proceso. La intención queda en disco y el arranque la retoma
        // (`runReturningUserPostChecks`); si el adopt termina aquí mismo, el cierre del cover la consume (H2 del barrido de
        // 2.3.1: `GroupsOrganizerIntentOnCoverDismiss`).
        GroupsOrganizerRelaunchIntent.record()
        // El proveedor con el que ACABA de firmar, leído del Keychain. `.apple` como último recurso: el
        // `Entry` solo elige el copy y el botón del intro, y ese intro no se muestra —`runSignInFlow` salta
        // el sign-in con la sesión viva—, así que un fallback aquí no puede mandar a nadie al proveedor
        // equivocado.
        let proveedor = CloudSignInProvider(rawValue: CloudAuthService.shared.storedProvider() ?? "")
            ?? .apple
        welcomeCloudEntry = .reentry(proveedor)
        adoptStartsAtConsent = true
        cloudSignInFromExistingChooser = false
        showWelcomeCloudSignIn = true
    }

    /// Cierra los 4 covers de la cadena welcome para que un intent que la
    /// supersede (group invite/reconnect) pueda presentarse sin colisión —
    /// `showWelcomeRestore`/`showInviteRecovery`/`showLanguageSelection` NO están
    /// gateados, así que dejarlos abiertos apilaría dos covers (UI invisible).
    /// `showOnboarding` se excluye a propósito (ver `welcomeChainBlockers`). El
    /// `onDismiss` del reconnect sheet reabre welcome si hace falta. Llamado solo
    /// cuando `isBlockedSolelyByWelcomeChain` es true.
    @MainActor
    private func dismissWelcomeChainForSupersedingIntent(for intentID: String) {
        showLanguageSelection = false
        showWelcomeFlow = false
        showWelcomeRestore = false
        showInviteRecovery = false
        MetricsService.routingWelcomeChainSuperseded(intentID: intentID)
    }

    /// **El cierre local de una «Eliminar cuenta» de la celda D que la app no llegó a terminar** (ticket
    /// `account-deletion-private-close-has-no-durable-intent`). El servidor ya borró la cuenta y su `200` dejó una marca
    /// durable; si la app se cerró antes de armar el borrado, aquí se retoma sin volver a pedir nada. Espera al bootstrap
    /// antes de mirar la marca: el cierre usa el store montado y los servicios del arranque, y el seam de XCUITest la siembra
    /// durante el bootstrap. Sin marca, el servicio no hace nada; con un borrado ya en curso, tampoco.
    ///
    /// No corre sin el arranque ASENTADO (`isBootstrapSettled`, el `defer` de `bootstrap()`): `isInitialized` se pone antes
    /// de las siembras de XCUITest, y `waitForBootstrap` se rinde a los 10 s y sigue. Si no llega, la siguiente vuelta a
    /// primer plano lo retoma.
    private func resumeAccountDeletionCloseIfPending() async {
        for _ in 0..<120 where !SessionState.shared.isBootstrapSettled {
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
        }
        guard SessionState.shared.isBootstrapSettled,
              StorageModePersistence.isAccountDeletedAwaitingLocalClose() else { return }
        await AccountDeletionService.shared.resumePendingPrivateClose(context: modelContext)
    }

    /// Wait for AppBootstrapper to finish (StoreKit products, exchange rates, etc.)
    private func waitForBootstrap() async {
        for _ in 0..<20 {
            if AppBootstrapper.shared.isInitialized { break }
            do { try await Task.sleep(for: .milliseconds(500)) } catch { break }
        }
        #if DEBUG
        print("ContentView: Bootstrap wait done — products=\(StoreKitManager.shared.products.count), initialized=\(AppBootstrapper.shared.isInitialized)")
        #endif
    }

    /// Lightweight check — fetchCount doesn't materialize objects or trigger observation.
    /// Excluye entidades system (A0-Bridge crea cuenta virtual `Grupos [moneda]` y categorías
    /// `Grupos`/`Cobros de grupos` en bootstrap antes del onboarding). Contarlas reportaría
    /// "has data" en fresh installs sin data real del usuario.
    ///
    /// **Los grupos y lo bridgeado SÍ cuentan** (handover de dispositivo, hallazgo `NEW-E2-03`):
    /// excluir *todo* lo de sistema dejaba fuera exactamente lo que el bridge crea, así que un
    /// usuario anterior que venía de «Solo Grupos» (sin cuentas ni categorías propias) daba
    /// `false` ⇒ el alert de confirmación no se mostraba y «Soy nuevo» **no corría wipe alguno**:
    /// el usuario nuevo aterrizaba con las transacciones y los borradores del anterior intactos.
    /// En un fresh install de verdad los tres conteos son 0, así que el racional original se
    /// mantiene: nada de esto existe sin un grupo detrás.
    ///
    /// **Falla CERRADO** (hallazgo `E1-N4` de la auditoría, corregido con el mismo fix): el
    /// `try?` + `?? 0` anterior convertía cualquier fetch fallido en «no hay datos», que es
    /// exactamente el modo de fallo que este detector existe para impedir — «Soy nuevo» se saltaba
    /// el alert y no corría el wipe. Ante un error, asumir que SÍ hay datos solo cuesta una
    /// confirmación de más, que el usuario puede cancelar; asumir que no los hay se los lleva por
    /// delante o, peor, se los deja al usuario siguiente.
    private func checkHasExistingData() -> Bool {
        let accountDescriptor = FetchDescriptor<Account>(
            predicate: #Predicate<Account> { !$0.isSystemAccount }
        )
        let categoryDescriptor = FetchDescriptor<Category>(
            predicate: #Predicate<Category> { !$0.isSystem }
        )
        let groupDescriptor = FetchDescriptor<SplitGroup>()
        let bridgedDescriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { $0.splitExpenseID != nil }
        )
        do {
            let accountCount = try modelContext.fetchCount(accountDescriptor)
            let categoryCount = try modelContext.fetchCount(categoryDescriptor)
            let groupCount = try modelContext.fetchCount(groupDescriptor)
            let bridgedCount = try modelContext.fetchCount(bridgedDescriptor)
            return accountCount > 0 || categoryCount > 0 || groupCount > 0 || bridgedCount > 0
        } catch {
            #if DEBUG
            print("ContentView: checkHasExistingData failed — assuming data exists: \(error)")
            #endif
            return true
        }
    }

    /// Igual que `checkHasExistingData` pero **sin grupos ni bridgeadas**: solo lo que vive en el
    /// store personal espejado por CloudKit. Es la entrada del detector de wipe remoto (ver
    /// `hasPersonalData`). Misma exclusión de entidades de sistema y **misma falla CERRADA** por el
    /// mismo racional: un fetch fallido no debe leerse como «me borraron los datos».
    private func checkHasPersonalData() -> Bool {
        let accountDescriptor = FetchDescriptor<Account>(
            predicate: #Predicate<Account> { !$0.isSystemAccount }
        )
        let categoryDescriptor = FetchDescriptor<Category>(
            predicate: #Predicate<Category> { !$0.isSystem }
        )
        do {
            let accountCount = try modelContext.fetchCount(accountDescriptor)
            let categoryCount = try modelContext.fetchCount(categoryDescriptor)
            return accountCount > 0 || categoryCount > 0
        } catch {
            #if DEBUG
            print("ContentView: checkHasPersonalData failed — assuming data exists: \(error)")
            #endif
            return true
        }
    }

    /// La otra mitad de `checkHasExistingData`: **grupos y filas puenteadas**, con la misma falla CERRADA. Juntas suman
    /// lo mismo que aquélla; separadas dejan al Welcome preguntar por cada mitad (`checkHasWelcomeDeviceData`).
    private func checkHasGroupsData() -> Bool {
        let groupDescriptor = FetchDescriptor<SplitGroup>()
        let bridgedDescriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { $0.splitExpenseID != nil }
        )
        do {
            let groupCount = try modelContext.fetchCount(groupDescriptor)
            let bridgedCount = try modelContext.fetchCount(bridgedDescriptor)
            return groupCount > 0 || bridgedCount > 0
        } catch {
            #if DEBUG
            print("ContentView: checkHasGroupsData failed — assuming data exists: \(error)")
            #endif
            return true
        }
    }

    /// **Lo que el Welcome trata como datos de OTRA persona** (ticket
    /// `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`). Sin la marca del aviso tardío es
    /// `checkHasExistingData`, como siempre; con ella, los grupos que el aviso conservó son de quien está delante y solo
    /// cuenta lo personal. Lo leen el alert de «Es mi primera vez», la pregunta del corpus del teléfono con mount neutro y
    /// las puertas de organizador e invitación. **El guard cross-cuenta de la nube NO**: sigue con el detector entero.
    private func checkHasWelcomeDeviceData() -> Bool {
        WelcomeKeptGroupsLogic.deviceDataForWelcome(
            hasPersonalData: checkHasPersonalData(),
            hasGroupsData: checkHasGroupsData(),
            groupsKeptForThisPerson: LateNoticeKeptGroupsMark.vouchesNow())
    }

    /// **La lectura de la puerta privada del Welcome, con «no se pudo leer» aparte** (ticket
    /// `private-gate-device-notice-has-no-forward-exit`, decisión de Jürgen del 2026-10-12). Mismas entidades y misma
    /// excepción de los grupos conservados que `checkHasWelcomeDeviceData`, pero un fetch que lanza no se lee como «hay
    /// datos»: la puerta enseñaba entonces «Ya hay datos en este teléfono» con borrar o volver, sin un solo dato detrás.
    /// Solo la usa esa puerta; el alert de «Es mi primera vez» y las puertas de organizador e invitado siguen con el
    /// detector que falla cerrado. La regla de las dos mitades es `WelcomePrivateICloudGateLogic.deviceDataReading`.
    private func readWelcomeDeviceDataForTheGate() -> WelcomePrivateICloudGateLogic.DeviceDataReading {
        var personal: Bool?
        var groups: Bool?
        do {
            let accounts = try modelContext.fetchCount(FetchDescriptor<Account>(
                predicate: #Predicate<Account> { !$0.isSystemAccount }))
            let categories = try modelContext.fetchCount(FetchDescriptor<Category>(
                predicate: #Predicate<Category> { !$0.isSystem }))
            personal = accounts > 0 || categories > 0
        } catch {
            #if DEBUG
            print("ContentView: readWelcomeDeviceDataForTheGate personal failed: \(error)")
            #endif
        }
        do {
            let groupRows = try modelContext.fetchCount(FetchDescriptor<SplitGroup>())
            let bridged = try modelContext.fetchCount(FetchDescriptor<TransactionItem>(
                predicate: #Predicate<TransactionItem> { $0.splitExpenseID != nil }))
            groups = groupRows > 0 || bridged > 0
        } catch {
            #if DEBUG
            print("ContentView: readWelcomeDeviceDataForTheGate groups failed: \(error)")
            #endif
        }
        return WelcomePrivateICloudGateLogic.deviceDataReading(
            personal: personal, groups: groups,
            groupsKeptForThisPerson: LateNoticeKeptGroupsMark.vouchesNow())
    }

    /// Card p0iu · la vuelta a Yala completo. Sin registros guardados no se pregunta nada (decisión 3 de Jürgen): vuelve y
    /// avisa. Con registros, la hoja de la activación enseña la vuelta. Si el recuento no se deja leer, vuelve sin
    /// preguntar: conservarlo todo es la salida que no pierde nada, y «Empezar de cero» sigue en «Vaciar datos».
    ///
    /// **Espera a que la ventana no tenga nada presentado** (review de p0iu): desde Ajustes, el botón cierra la hoja y
    /// pide la vuelta, y el router NO retiene este intent (`RouterConsumerGateLogic`, para que «Activar» salga encima de
    /// Ajustes). Presentar la pregunta con Ajustes aún bajando hace que UIKit la rechace y deje el blocker
    /// `fullModeActivation` puesto para siempre; cambiar la shell con Ajustes encima puede desmontar a quien la presenta.
    /// Molde de `SettingsReturnOpening`: esperar el hueco, pedir la hoja y comprobar que llegó.
    private func beginReturnToFull() {
        guard !isReturningToFull else { return }
        isReturningToFull = true
        Task { @MainActor in
            defer { isReturningToFull = false }
            let pause: () async -> Void = {
                do { try await Task.sleep(for: SettingsReturnOpening.pollInterval) } catch {}
            }
            // La ventana libre, como mucho lo que espera `SettingsReturnOpening` (3 s); vencido, se sigue igual.
            for _ in 0..<SettingsReturnOpening.slotWaitPolls where ModalPresentationProbe.isAnythingPresented {
                await pause()
            }
            // Otra vuelta (o un cierre de sesión) pudo cambiarlo mientras se esperaba.
            guard SessionState.shared.isGroupsOnlyByChoice else { return }
            let summary: UsageModeLogic.SavedSummary
            do {
                summary = try UsageModeService.savedSummary(context: modelContext)
            } catch {
                #if DEBUG
                print("ContentView: Error counting saved records for the return: \(error)")
                #endif
                summary = UsageModeLogic.SavedSummary(records: 0, accounts: 0, budgets: 0)
            }
            switch UsageModeLogic.returnRoute(savedRecords: summary.records) {
            case .direct:
                await UsageModeService.returnToFull(context: modelContext)
                showPositiveToast(L10n.UsageMode.backToast)
            case .ask:
                SessionState.shared.returnToFullSummary = summary
                let outcome = await SettingsReturnOpening.run(
                    isWindowPresenting: { ModalPresentationProbe.isAnythingPresented },
                    open: { showFullModeActivation = true },
                    release: { showFullModeActivation = false },
                    pause: pause)
                if outcome != .presented {
                    SessionState.shared.returnToFullSummary = nil
                    #if DEBUG
                    print("ContentView: la hoja de la vuelta no llegó a presentarse (\(outcome))")
                    #endif
                }
            }
        }
    }

    /// Card p0iu · al bajar la hoja: el aviso de la vuelta, si la vuelta terminó, y la hoja otra vez libre para la
    /// activación de siempre.
    private func settleReturnToFullSheet() {
        SessionState.shared.returnToFullSummary = nil
        guard pendingReturnToFullToast else { return }
        pendingReturnToFullToast = false
        showPositiveToast(L10n.UsageMode.backToast)
    }

    /// La capa de borrado cambió: la matriz se recalcula y, si «Vaciar datos» acaba de terminar en el Panel, sale su aviso
    /// (encargo S27i). El aviso espera a que la capa BAJE: con ella puesta, el Panel no está montado y el aviso hablaría
    /// sobre la pantalla de «Vaciando…».
    private func wipingDataChanged() {
        updateContentViewReadiness()
        let session = SessionState.shared
        guard !session.isWipingData, session.wipeLandingToastPending else { return }
        session.wipeLandingToastPending = false
        showPositiveToast(L10n.Settings.wipeLandingToast, seconds: PositiveToastLayout.remoteOnboardingSeconds)
    }

    /// Show a positive confirmation toast for ~3s. Used for remote onboarding
    /// completed and remote restore completed — the only events where a brief
    /// "your data is here" reassurance is worth interrupting the silent sync rule.
    private func showPositiveToast(_ text: String, seconds: Double = PositiveToastLayout.defaultSeconds) {
        withAnimation(.easeInOut) { positiveToast = text }
        toastDismissTask?.cancel()
        toastDismissTask = Task {
            try? await Task.sleep(for: .seconds(seconds))
            withAnimation(.easeInOut) { positiveToast = nil }
        }
    }


    // MARK: - Cross-Device Wipe Handling

    /// Cancela la gracia de cinco segundos del vaciado remoto **y retira el aviso que ya hubiera
    /// pedido**. Las dos mitades cuentan, y la segunda es nueva (2026-09-14): desde que el aviso viaja
    /// por la cola, cancelar la tarea sólo evita los avisos que todavía no se han pedido. Uno ya
    /// encolado sobrevive al `cancel()` —el intent no es transitorio— y saldría más tarde, al liberarse
    /// el anchor, hablando de unos datos que la persona acaba de borrar ella misma.
    ///
    /// Lo llaman los borrados DELIBERADOS (el true→false de `hasPersonalData` lo provocan ellos, no un
    /// wipe remoto) y el camino en el que las filas REAPARECEN.
    @MainActor
    private func cancelWipeGrace() {
        wipeGraceTask?.cancel()
        wipeGraceTask = nil
        AppRouter.shared.drop { $0.id == RouterIntent.presentRemoteWipeNotice.id }
        // El intent que se retira puede ser el del arranque en frío: su marca se va con él.
        ColdStartICloudNotice.requestPending = false
    }

    /// **El segundo productor del aviso: el ARRANQUE en frío** (card `tablero-con-icloud-drive-apagado-antes-de-abrir-n5zw`).
    /// La gracia solo nace de una CAÍDA de las filas, y con Yala cerrada al apagar iCloud Drive iOS vacía la copia local
    /// antes de la primera medida: no hay caída y la app se quedaba vacía y muda, también al relanzar. Lo llama
    /// `requestColdStartICloudNoticeAfterBootstrap`, una vez por montaje.
    ///
    /// Pide «iCloud no está disponible» con las condiciones que lo hacen verdad (`RemoteWipeGraceLogic
    /// .coldStartRequestsICloudNotice`), y lo pide **por la cola**, como la gracia: el arranque es asíncrono y el anchor
    /// puede estar ocupado (regla (3) de Presentaciones). El eje se lee con la MISMA sentencia que la gracia y el drenaje:
    /// el aviso habla del iCloud del Apple ID del teléfono y solo es para la sesión que guarda ahí sus datos. La marca
    /// `ColdStartICloudNotice.requestPending` hace que el drenaje solo enseñe ese aviso, nunca el de borrado.
    ///
    /// **Bajo `-uitest` solo corre con `-uitest-cold-start-icloud-check`**: el simulador no tiene token de iCloud y sin el
    /// seam el aviso saldría en todo XCUITest que arranca sin seed. El seam habilita al productor; decide producción.
    /// **El arranque en frío decide DESPUÉS del bootstrap, no en el splash.** El eje de sesión lo escribe el backfill del
    /// bootstrap (`PrivateSessionMark.backfillIfNeeded`), que corre en paralelo a `checkInitialSyncState`: leído en el
    /// splash, el primer arranque tras actualizar —y todo XCUITest con `-uitest-reset`— lo encontraba ausente y callaba.
    /// Medido en el XCUITest de este ticket. Se re-mide el store por lo mismo: lo de antes del bootstrap ya no vale.
    ///
    /// **Una vez por PROCESO** (`ColdStartICloudNotice.checkedThisProcess`): una ventana que asciende a líder monta otro
    /// `ContentView`, y sin esto volvía a pedir un aviso ya contestado. Y **cede a la gracia** cuando la caída es suya
    /// (`RemoteWipeGraceLogic.coldStartDefersToTheGrace`): si había filas antes de re-medir, la escritura de la re-medida
    /// arranca la gracia en el render siguiente, y pedir los dos sacaba el aviso dos veces. Las dos, de la review del 19-oct.
    @MainActor
    private func requestColdStartICloudNoticeAfterBootstrap() async {
        await waitForBootstrap()
        // Card 90yc: la cuenta la dice CloudKit, y su respuesta llega asíncrona. Se decide una vez: con ella.
        await iCloudSyncService.shared.awaitCloudKitAccountStatus()
        guard !ColdStartICloudNotice.checkedThisProcess else { return }
        ColdStartICloudNotice.checkedThisProcess = true
        let sawRowsBeforeRemeasuring = hasPersonalData
        remeasurePersonalData()
        guard !RemoteWipeGraceLogic.coldStartDefersToTheGrace(
            sawRowsBeforeRemeasuring: sawRowsBeforeRemeasuring, graceArmed: wipeGraceTask != nil,
            noticePending: remoteWipeNoticePending) else { return }
        requestColdStartICloudNoticeIfNeeded()
    }

    @MainActor
    private func requestColdStartICloudNoticeIfNeeded() {
        #if DEBUG
        if UITestHooks.isActive && !UITestHooks.coldStartICloudCheck { return }
        #endif
        let sessionObeysWipeSignal = DestructiveScopeLogic.wipeSignalObeyedByThisSession(
            confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(),
            storageMode: CloudSyncFlags.storageMode,
            personalMountAttachesMirror: RemoteWipeMirrorWitness.mountAttachesMirror())
        let sync = iCloudSyncService.shared
        guard RemoteWipeGraceLogic.coldStartRequestsICloudNotice(
            hasPersonalData: hasPersonalData, hasCompletedOnboarding: hasCompletedOnboarding,
            sessionObeysWipeSignal: sessionObeysWipeSignal,
            iCloudAccountPresent: sync.hasICloudAccount,
            mirrorReportedNotAuthenticated: sync.mirrorReportedNotAuthenticated) else { return }
        ColdStartICloudNotice.requestPending = true
        RouterEntryGate.shared.submit(.presentRemoteWipeNotice)
    }

    /// **Lo que hace un borrado deliberado para que su propia caída no se lea como un vaciado remoto**, y se llama
    /// en la MISMA vuelta del main actor que el borrado (ticket `wipe-data-does-not-cancel-the-remote-wipe-grace`).
    ///
    /// Las tres cosas hacen falta. `cancelWipeGrace()` retira la gracia que ya estuviera corriendo. Re-medir trae
    /// la caída a AHORA: `wipeAllUserData` no bumpea `dataVersion`, así que sin esto `hasPersonalData` seguía en
    /// `true` hasta el siguiente bump de quien fuera, en un momento que nadie controla. Y la absorción —que es lo
    /// que de verdad para la gracia— se arma ANTES de escribir la señal, para que el `onChange` que esta escritura
    /// dispara en el render siguiente la encuentre puesta.
    ///
    /// Cancelar sin absorber no basta, y es lo que hacían los cuatro borrados deliberados de antes: la tarea la
    /// crea ese `onChange` DESPUÉS del `cancel()`. A ellos los salvaba otra cosa —bajan `hasCompletedOnboarding`—
    /// y a los dos que lo reponen, no.
    @MainActor
    private func settleSignalsAfterDeliberateWipe() {
        cancelWipeGrace()
        hasExistingData = checkHasExistingData()
        let measuredPersonalData = checkHasPersonalData()
        wipeGrace.settleAfterDeliberateWipe(measuredPersonalData: measuredPersonalData)
        hasPersonalData = measuredPersonalData
    }

    /// Drenaje de `.presentRemoteWipeNotice`: enciende el aviso de «tus datos fueron eliminados de
    /// iCloud», ya con el anchor de `ContentView` libre (la matriz de readiness es lo que lo garantiza).
    ///
    /// **Re-mide las tres condiciones vivas en vez de fiarse del veredicto del productor**, que es la
    /// regla del repo para todo intent que pueda haber esperado en cola. Y aquí puede esperar mucho: no
    /// es transitorio, así que sobrevive a un background entero bajo el cover que lo estuviera tapando.
    /// Las tres son las que hacen VERDADERA la frase del aviso ahora mismo:
    ///
    ///  · **Las filas siguen sin estar.** Si el espejo de CloudKit las devolvió mientras el aviso
    ///    esperaba turno, no hubo ningún vaciado que anunciar — era el hueco transitorio.
    ///  · **El onboarding sigue completo.** Si dejó de estarlo, la persona ya está en el Welcome o en el
    ///    onboarding: alguien la encaminó por otra vía y este aviso sólo puede estorbar.
    ///  · **El eje de sesión.** El «tus» del aviso señala a los datos del Apple ID de este teléfono, y
    ///    eso sólo es cierto en una sesión privada con su iCloud detrás. Misma lectura estricta que el
    ///    borrado, por el mismo motivo (ver el docblock del predicado).
    ///
    /// **Y una cuarta, que decide QUÉ aviso y si toca ya** (2026-10-15, `RemoteWipeGraceLogic.noticeDecision`): con
    /// iCloud no disponible las filas faltan porque iOS vació la copia local, no porque nadie las borrara, y el aviso
    /// es otro, sin «Empezar de cero»; con una importación en marcha no se enseña nada todavía y se re-arma la
    /// gracia, que vuelve a pedirlo cuando se asiente. Va DETRÁS de los tres guards: esos dicen si hay aviso, ésta
    /// cuál.
    ///
    /// **Y una petición del ARRANQUE en frío solo enseña «iCloud no está disponible»** (card
    /// `tablero-con-icloud-drive-apagado-antes-de-abrir-n5zw`, `RemoteWipeGraceLogic.coldStartDrainPresents`): con otra
    /// decisión se retira sin aviso y SIN re-armar la gracia, que esperaría a la importación y podría acabar en el aviso
    /// de borrado sobre unos datos que nadie borró. La marca se consume al entrar, salga por donde salga.
    @MainActor
    private func presentRemoteWipeNoticeIfStillTrue() {
        let fromColdStart = ColdStartICloudNotice.requestPending
        ColdStartICloudNotice.requestPending = false
        // Medida VIVA y no la señal: ver `waitWhileAnImportCouldStillBringTheRowsBack`.
        remeasurePersonalData()
        guard !hasPersonalData else { return }
        guard hasCompletedOnboarding else { return }
        let sessionObeysWipeSignal = DestructiveScopeLogic.wipeSignalObeyedByThisSession(
            confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(),
            storageMode: CloudSyncFlags.storageMode,
            personalMountAttachesMirror: RemoteWipeMirrorWitness.mountAttachesMirror())
        guard sessionObeysWipeSignal else { return }
        let decision = currentRemoteWipeNoticeDecision()
        if fromColdStart && !RemoteWipeGraceLogic.coldStartDrainPresents(decision) { return }
        guard case .present(let notice) = decision else {
            startRemoteWipeGrace()
            return
        }
        remoteWipeNoticeKind = notice
        remoteWipeNoticePending = true
        mountRemoteWipeAlert()
        armRemoteWipeNoticePresentationNet()
    }

    /// **El único sitio que enciende la RED VISUAL del aviso**: el drenaje y el reintento de la red pasan por
    /// aquí. Va aparte para que el seam del XCUITest del desarme (`-uitest-remote-wipe-notice-never-mounts`)
    /// alcance a los dos con un solo `#if DEBUG`: con él puesto, la condición viva se enciende y el alert no
    /// monta nunca, que es exactamente «UIKit descartó la presentación». Un seam solo en el drenaje no
    /// llegaría al desarme: el primer reintento montaría el aviso y la red acabaría en `.satisfied`
    /// (ticket `presentation-net-desarm-has-no-automated-net`).
    ///
    /// **Monta el `.alert` del aviso que eligió el drenaje** (`remoteWipeNoticeKind`), y solo ése: los dos cuelgan
    /// del mismo anchor y nunca se encienden a la vez. Las salidas apagan siempre los dos flags.
    @MainActor
    private func mountRemoteWipeAlert() {
        #if DEBUG
        guard !UITestHooks.remoteWipeNoticeNeverMounts else { return }
        #endif
        switch remoteWipeNoticeKind {
        case .dataRemoved: showRemoteWipeAlert = true
        case .iCloudUnavailable: showICloudUnavailableAlert = true
        }
    }

    /// **Verificación de presentación EFECTIVA del aviso, y su desarme.** Un `.alert` que se enciende
    /// con el anchor ocupado no se presenta y tampoco avisa: SwiftUI descarta la petición y el flag se
    /// queda puesto. Cuando ese flag además retiene el router —y éste lo hace, a través de
    /// `remoteWipeNoticePending`— «no montó» se convierte en un brick de la sesión entera: ni bandeja,
    /// ni invitaciones, ni ofertas, hasta matar la app. Es la regla escrita en
    /// `.claude/rules/swiftui-ds.md`, y el motivo de que este ticket exista.
    ///
    /// La red es la misma que verifica los covers terminales del relanzamiento —decisión pura en
    /// `RelaunchNetLogic`, cadencias incluidas— con dos diferencias que impone el envoltorio. La primera:
    /// un alert no tiene contenido propio cuyo `onAppear` pruebe que apareció, así que la señal la da
    /// UIKit (`ModalPresentationProbe`). La segunda: **el bucle no termina al confirmar la presentación**,
    /// sigue vigilando hasta que el aviso se conteste, porque aquí el brick tiene dos formas —la
    /// presentación que no monta y la que se cae después— y la regla nombra las dos. Lo que se toggla es
    /// la RED VISUAL (`showRemoteWipeAlert`); la condición viva no se toca, para que la matriz siga
    /// reteniendo durante los reintentos.
    ///
    /// **Lo que la sonda cuesta si se equivocara, medido con un mutante el 2026-09-14.** Forzándola a
    /// contestar siempre «no hay nada presentado» con el aviso REALMENTE en pantalla, los nueve toggles
    /// dejan el alert pegado: el estado se apaga entero, pero UIKit no completa el desmontaje y el aviso
    /// se queda dibujado. La app no se brickea —la matriz queda libre, que es lo que importa— pero el
    /// residuo es feo, y por eso la sonda tiene una red viva en el simulador:
    /// `RemoteWipeNoticeRoutingUITests.test_notice_presentsOverTheShell_andThePresentationNetLeavesItAlone`
    /// se pone rojo el día que un runtime nuevo deje de reconocer la presentación de un `.alert`.
    ///
    /// **Y al agotarse el cap, el aviso se desarma.** Ahí `RelaunchNetLogic` deja el blocker puesto a
    /// propósito —su caso es terminal y la app se relanza—, pero éste no: nueve segundos sin conseguir
    /// presentar significan que algo tapa el anchor perpetuamente, y quedarse retenido cuesta la sesión
    /// entera. Se pierde el aviso, que vuelve en el arranque siguiente si los datos siguen sin estar, y
    /// queda el canario para saber que pasó.
    @MainActor
    private func armRemoteWipeNoticePresentationNet() {
        remoteWipeNoticeNetTask?.cancel()
        remoteWipeNoticeNetTask = Task { @MainActor in
            try? await Task.sleep(for: RelaunchNetLogic.initialVerifyDelay)
            var attempt = 0
            while !Task.isCancelled {
                switch RelaunchNetLogic.verdict(
                    armed: remoteWipeNoticePending,
                    coverDidAppear: ModalPresentationProbe.isAnythingPresented,
                    attempt: attempt
                ) {
                case .standDown:
                    return
                case .satisfied:
                    // **No se sale: se sigue vigilando mientras el aviso esté pendiente.** Terminar aquí
                    // —que es lo que hace el molde del cover— dejaba abierta la otra mitad del mismo
                    // brick: un alert que SÍ montó y que UIKit tumba después sin que corra ninguno de sus
                    // dos botones baja su binding, pero no la condición viva, y el router se queda
                    // retenido con el aviso ya invisible. La regla lo dice de las dos maneras («si UIKit
                    // descarta esa presentación»), y sin este `continue` sólo cubríamos la primera.
                    // El contador se repone: el cap cuenta fallos CONSECUTIVOS, no tiempo en pantalla.
                    attempt = 0
                    try? await Task.sleep(for: RelaunchNetLogic.retryInterval)
                case .retry:
                    attempt += 1
                    // El toggle necesita un runloop turn: en la misma transaction SwiftUI lo colapsa a
                    // un no-op y no re-presentaría nunca.
                    showRemoteWipeAlert = false
                    showICloudUnavailableAlert = false
                    try? await Task.sleep(for: RelaunchNetLogic.toggleGap)
                    // **El guard mira la CONDICIÓN VIVA, no solo la cancelación**, y esa ventana de 50 ms
                    // es real: si la persona contesta el aviso justo entre las dos mitades del toggle, sus
                    // dos ramas apagan los dos flags y este `= true` volvería a encender un alert ya
                    // contestado — con la matriz libre, que es lo peor de las dos mitades: el router
                    // drenaría lo siguiente y lo montaría debajo.
                    guard !Task.isCancelled, remoteWipeNoticePending else { return }
                    mountRemoteWipeAlert()
                    try? await Task.sleep(for: RelaunchNetLogic.retryInterval)
                case .exhausted:
                    remoteWipeNoticePending = false
                    showRemoteWipeAlert = false
                    showICloudUnavailableAlert = false
                    MetricsService.canary(.remoteWipeNoticeNotPresented)
                    return
                }
            }
        }
    }

    /// **«Empezar de cero» del aviso de vaciado remoto: a dónde va la persona, escrito.**
    ///
    /// Al **Hero del Welcome**, que es exactamente donde aterriza este mismo hecho cuando llega por la
    /// señal del Apple ID en vez de por la desaparición de las filas (`performLocalWipeForRemoteSync`,
    /// rama sin `skipOnboarding`). Dos caminos para un solo suceso —los datos personales de este Apple
    /// ID ya no están— y un solo desenlace: las tres ramas de entrada a la vista, con «Restaurar de
    /// iCloud» entre ellas, que es la que le sirve a quien crea que esto fue un error.
    ///
    /// **Hasta el 2026-09-14 el destino no lo elegía nadie.** El botón bajaba `hasCompletedOnboarding` y
    /// lo que pasara después dependía de lo que hubiera en las preferencias: con el chooser marcado como
    /// visto, `presentNextOnboardingScreen` metía a la persona directa al formulario del onboarding, sin
    /// ofrecerle restaurar. El aterrizaje se escribe aquí, y los dos `@AppStorage` se bajan para que
    /// nada de lo que quedara del uso anterior lo cambie.
    ///
    /// **Se monta el cover ANTES de bajar `hasCompletedOnboarding`, y ese orden es load-bearing**: el
    /// `onChange` de ese flag encamina por su cuenta a quien se queda sin onboarding, y su primer guard
    /// es «con el Welcome montado, él manda». Montándolo primero, ese camino se calla y el aterrizaje
    /// queda en un solo sitio — el de aquí. Al revés serían dos, y en esta misma vuelta.
    @MainActor
    private func startFreshAfterRemoteWipeNotice() {
        remoteWipeNoticePending = false
        showRemoteWipeAlert = false
        showICloudUnavailableAlert = false
        // Las filas ya se fueron por el espejo y aquí no corre ningún borrado de `DataWipeService`: sin esto, el widget,
        // Siri y los recordatorios programados seguían enseñando los datos del dueño (ver `RemoteWipeSharedSurfaces`).
        RemoteWipeSharedSurfaces.purgeAfterMirrorWipe()
        // Reset seed guards so onboarding can re-create data. El centinela de categorías va por
        // `CategorySeedSentinel.currentKey`: está namespaceado por store (personal vs
        // `YalaModel-UITest`) y el literal suelto apuntaría al del otro proceso.
        UserDefaults.standard.removeObject(forKey: CategorySeedSentinel.currentKey)
        UserDefaults.standard.removeObject(forKey: "notificationsSeeded")
        hasShownWelcomeChooser = false
        hasShownYalaAIOnboarding = false  // tras un vaciado vuelve a verse el onboarding del chat
        welcomeGroupsChooserOrigin = .chooser  // un Welcome que empieza de nuevo no hereda el origen del anterior (mgaj)
        welcomeGroupsProvider = nil
        welcomeShowcaseDoor = .finances
        welcomeFlowInitialStep = .hero
        showWelcomeFlow = true
        hasCompletedOnboarding = false
        // Igual que en «Ahora no»: la red se auto-terminaría sola, pero no se deja depender de eso.
        remoteWipeNoticeNetTask?.cancel()
        remoteWipeNoticeNetTask = nil
    }

    /// **«Ahora no»: la persona se queda donde estaba, y eso ahora es verdad.**
    ///
    /// Sus dos vecinos de `ShellDataAlertsModifier` tienen que REABRIR el Welcome al cancelar, porque el
    /// suyo se enciende sobre un cover y lo desmonta al presentarse: al cerrarlos no queda nada debajo.
    /// Este aviso ya no puede estar en ese caso —viaja por la cola y sólo monta con el anchor libre, que
    /// es lo que arregla este ticket—, así que cancelar devuelve a la app tal cual estaba, con la shell
    /// montada y sin sus filas.
    ///
    /// Lo que sí hace falta es apagar la CONDICIÓN VIVA además del flag del alert: el binding lo baja
    /// SwiftUI al pulsar cualquiera de los dos botones, pero el blocker de la matriz es el otro, y sin
    /// esta línea el router se quedaría retenido con el aviso ya contestado. El aviso vuelve si las
    /// filas vuelven a desaparecer, o en el arranque siguiente por la señal.
    @MainActor
    private func dismissRemoteWipeNotice() {
        remoteWipeNoticePending = false
        showRemoteWipeAlert = false
        showICloudUnavailableAlert = false
        // La red se auto-termina al ver la condición viva apagada (`verdict` → `.standDown`), pero se
        // cancela explícitamente: que el desarme dependa de que nadie toque el orden del `switch` es una
        // garantía que un refactor puede romper sin enterarse.
        remoteWipeNoticeNetTask?.cancel()
        remoteWipeNoticeNetTask = nil
    }

    /// **Se tocó un botón de la hoja de «Datos no disponibles»** (L20-15, ahora una hoja). Cierra la hoja y para la red
    /// —que si no la vería cerrarse y la re-presentaría—, pero deja puesta la CONDICIÓN VIVA: la matriz sigue reteniendo
    /// la cola mientras la hoja se va. La salida elegida (`startFreshAfterRemoteWipeNotice` o `dismissRemoteWipeNotice`)
    /// la ejecuta el `onDismiss` de la hoja, y ésas sí sueltan la condición.
    ///
    /// **Y un respaldo, porque sin él esto podía brickear** (review adversarial del 2026-10-23): con la red parada, lo
    /// único que suelta la condición viva es el `onDismiss`. Si UIKit tumbara la hoja sin correrlo, el router quedaba
    /// retenido hasta matar la app. A los `answeredSheetFallback` la condición sigue puesta y no hay nada presentado:
    /// se suelta como «Seguir esperando», que no borra nada, con el canario de siempre. El `onDismiss` normal llega
    /// mucho antes y lo cancela (las dos salidas cancelan `remoteWipeNoticeNetTask`).
    @MainActor
    private func answerRemoteWipeNotice() {
        remoteWipeNoticeNetTask?.cancel()
        remoteWipeNoticeNetTask = Task { @MainActor in
            do {
                try await Task.sleep(for: Self.answeredSheetFallback)
            } catch {
                return
            }
            guard remoteWipeNoticePending, !ModalPresentationProbe.isAnythingPresented else { return }
            MetricsService.canary(.remoteWipeNoticeNotPresented, detail: "answeredSheetWithoutDismiss")
            dismissRemoteWipeNotice()
        }
        showRemoteWipeAlert = false
    }

    /// Lo que se espera al `onDismiss` de la hoja contestada antes de soltar la condición viva por las malas.
    private static let answeredSheetFallback: Duration = .seconds(3)

    private func handleRemoteWipeSignal(onboardingAlreadyDone: Bool) {
        let remoteWipe = NSUbiquitousKeyValueStore.default.double(forKey: "lastWipeTimestamp")
        // El eje de SESIÓN: solo una sesión privada obedece la señal del Apple ID. Una en la nube (E)
        // subiría esos borrados a SU cuenta, y una solo-grupos (F) borraría el perfil de quien está
        // usando el teléfono prestado. `confirmedPrivateSession` y NO `hasPrivateSession`: aquí el `true`
        // BORRA filas, así que la marca ausente tiene que fallar cerrado (ver el docblock del predicado).
        let sessionObeysWipeSignal = DestructiveScopeLogic.wipeSignalObeyedByThisSession(
            confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(),
            storageMode: CloudSyncFlags.storageMode,
            personalMountAttachesMirror: RemoteWipeMirrorWitness.mountAttachesMirror())
        let decision = RemoteWipeSignalDecider.decide(
            hasCompletedOnboarding: hasCompletedOnboarding,
            isWipingData: SessionState.shared.isWipingData,
            hasRemoteWipeTimestamp: remoteWipe > 0,
            sessionObeysWipeSignal: sessionObeysWipeSignal
        )

        if decision.shouldMarkSignalsAsProcessed {
            // A4 v3.2: fresh-install con KV-Store contaminado por install previa.
            // Marcar timestamps localmente para que checkForRemoteWipeSignal no
            // re-postee la notif en próximos launches. Bug #6 P0.
            markRemoteSignalsAsProcessed()
        }

        guard decision.shouldProcess else { return }

        // **Las TRES cosas, y las tres hacen falta.** `cancelWipeGrace()` mata la cuenta atrás que
        // pudiera estar corriendo —el espejo de CloudKit y el KV del Apple ID son dos canales sin orden
        // garantizado, así que las filas pueden haber desaparecido ANTES de que llegue la señal— y
        // retira el intent si la gracia ya lo encoló; las otras dos apagan el aviso que ya se hubiera
        // ENCENDIDO. La señal explícita manda sobre la sospecha: lo que procede es el borrado orquestado
        // con su aterrizaje, no una pregunta sobre unos datos que la app está a punto de barrer.
        //
        // La cancelación estuvo a punto de perderse al reescribir este bloque (2026-09-14): sin ella
        // vuelve el «double-alert» que su comentario original decía evitar — el toast «datos
        // restaurados» y, cinco segundos después, «tus datos fueron eliminados de iCloud».
        cancelWipeGrace()
        remoteWipeNoticePending = false
        showRemoteWipeAlert = false
        showICloudUnavailableAlert = false

        performLocalWipeForRemoteSync(skipOnboarding: onboardingAlreadyDone,
                                      signaledAt: Date(timeIntervalSince1970: remoteWipe))
    }

    /// Idempotencia para el guard fresh-install: marca AMBOS timestamps remotos
    /// (wipe + onboarding) como procesados localmente para que tanto el "Caso A"
    /// (`.remoteWipeDetected`) como el "Caso B" (`.remoteOnboardingCompleted`)
    /// de `PreferenceSyncService.checkForRemoteWipeSignal` queden silenciados.
    private func markRemoteSignalsAsProcessed() {
        let iKV = NSUbiquitousKeyValueStore.default
        let local = UserDefaults.standard
        let remoteWipe = iKV.double(forKey: "lastWipeTimestamp")
        let remoteOnboarding = iKV.double(forKey: "lastOnboardingTimestamp")
        if remoteWipe > 0 {
            local.set(remoteWipe, forKey: "lastKnownWipeTimestamp")
        }
        if remoteOnboarding > 0 {
            local.set(remoteOnboarding, forKey: "lastKnownOnboardingTimestamp")
        }
    }

    private func handleRemoteOnboardingCompleted() {
        // Only act if this device is mid-onboarding — otherwise ignore
        guard showOnboarding else { return }
        // A4 v3.2: simetría con handleRemoteWipeSignal — si user está mid-onboarding
        // pero hasCompletedOnboarding=false (este device no completó setup), ignorar
        // signal del KV-Store. User debe terminar onboarding aquí. Bug #6 P0.
        guard hasCompletedOnboarding else { return }
        showOnboarding = false
        // UX 2.2 · L6-12: el onboarding se va de golpe mientras la persona escribía; el aviso dice qué pasó y dura lo
        // bastante para leerlo.
        showPositiveToast(L10n.iCloud.remoteOnboardingCompleted, seconds: PositiveToastLayout.remoteOnboardingSeconds)
    }

    private func performLocalWipeForRemoteSync(skipOnboarding: Bool, signaledAt: Date) {
        remoteWipeTask?.cancel()
        remoteWipeTask = Task {
            let sessionState = SessionState.shared
            sessionState.resetToDefaults()
            sessionState.isWipingData = true

            // Wait for MainTabView to dismount (prevents @Query crash)
            try? await Task.sleep(for: .milliseconds(500))

            do {
                // Conserva los grupos y se lleva solo lo que existía al vaciar: lo que otro dispositivo creó después de
                // la señal se queda, y sin tocarlo (ver `wipeLocallyForRemoteWipeSignal`). `skipOnboarding` es «alguien
                // terminó el onboarding después de la señal»: decide qué pasa con lo que no tiene fecha ni lo usa nadie.
                try DataWipeService.wipeLocallyForRemoteWipeSignal(in: modelContext, signaledAt: signaledAt,
                                                                   fleetStartedOver: skipOnboarding)
                // Con el parque en marcha este dispositivo conserva sus ajustes, el tema incluido (encargo S27i).
                if !skipOnboarding { themeManager.resetToDefaults() }
            } catch {
                #if DEBUG
                print("ContentView: Remote wipe failed: \(error)")
                #endif
            }
            // El borrado es la respuesta de ESTE teléfono a una señal: su caída no es otro vaciado que anunciar. Va
            // aquí, antes del primer `await` tras el borrado y fuera de las ramas de `skipOnboarding`, para cubrir
            // las dos — y la de `skipOnboarding` repone el onboarding, que es lo que dejaba el guard abierto.
            // También tras un fallo: el borrado guarda por lotes y uno a medias baja la señal igual.
            settleSignalsAfterDeliberateWipe()

            // Let SwiftData settle
            try? await Task.sleep(for: .milliseconds(200))

            sessionState.isWipingData = false

            if skipOnboarding {
                hasCompletedOnboarding = true
                // «Datos restaurados» no decía lo que había pasado: los datos se VACIARON desde otro dispositivo, que siguió
                // usando Yala (desde el encargo S27i, el caso normal: «Vaciar datos» ya no repite la bienvenida).
                showPositiveToast(L10n.iCloud.remoteWipeKeptSetup, seconds: PositiveToastLayout.remoteOnboardingSeconds)
                // La persona sigue dentro: lo que este teléfono repone de sus grupos vuelve ahora, no en el arranque
                // siguiente (ticket `wipe-data-group-rows-return-only-on-the-next-cold-launch`).
                await AppBootstrapper.shared.convergeGroupsBridgeInSession(context: modelContext)
            } else {
                // Reset chooser flag: tras wipe completo, el user vuelve a ver las 3 ramas.
                hasShownWelcomeChooser = false
                hasShownYalaAIOnboarding = false  // tras wipe vuelve a verse el onboarding del chat
                hasCompletedOnboarding = false  // onChange triggers onboarding
            }
        }
    }

    /// Whether the device language needs an in-app override
    private var needsLanguageSelection: Bool {
        !LanguageManager.deviceLanguageIsSupported && LanguageManager.overrideLanguage == nil
    }

    /// Returns What's New data if version changed and features exist.
    /// Nil otherwise. Used to enqueue `.presentWhatsNew` router intent.
    private func whatsNewDataIfPending() -> (features: [WhatsNewFeature], version: String)? {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let features = WhatsNewConfig.features(for: currentVersion)
        guard WhatsNewLaunchLogic.shouldPresent(
            currentVersion: currentVersion, lastSeenVersion: lastSeenAppVersion, hasFeatures: features != nil
        ), let features else { return nil }
        return (features: features, version: currentVersion)
    }

    /// Check initial state and decide whether to show language selection, hero, chooser
    /// or main app. Runs during splash so el wait es invisible.
    ///
    /// A4 v3.1: NO hace autopromote por data en iCloud. NO espera 8s con spinner.
    /// El fetch de iCloud lo hace `WelcomeHeroView` invisible mientras el user lee
    /// las cards animadas. Decisión consciente del user — no se carga data sin tap explícito.
    /// **Card gd78 · el arranque que encuentra una entrada a medias.** Lee el journal con la misma lectura que la salida
    /// hacia atrás (`WelcomeAdoptInFlight.relaunchRoute`):
    ///  - si algo del traspaso sigue en vuelo, vuelve a «Conectando con tu cuenta» con la entrada de antes, que retoma el
    ///    traspaso y ofrece «Cancelar la activación»;
    ///  - si consta que salió sin dejar nada, deshace lo que marcó `onAdoptStarted` y vuelve a la bienvenida.
    /// `false` = no hay controller (backend sin configurar): el arranque sigue como siempre.
    private func resumeWelcomeAdoptAfterRelaunch() -> Bool {
        guard let controller = CloudMigrationController.shared else { return false }
        controller.refresh()
        let route = WelcomeAdoptInFlight.relaunchRoute(
            journaledPhase: controller.journaledPhase,
            adoptEffectJournaled: controller.adoptEffectJournaled,
            journalUnreadable: controller.isJournalUnreadable,
            adoptClaimExit: controller.adoptClaimExit,
            hasLocalData: checkHasExistingData())
        CloudSyncBreadcrumb.welcomeAdoptRelaunchRoute(route: "\(route)",
                                                      phase: "\(controller.journaledPhase)")
        switch route {
        case .release:
            // Salió sin poder deshacerse, o el journal no se deja leer: la app, como antes del arreglo (review adversarial:
            // retomar aquí volvía a reclamar una cuenta que la persona dejó, o se quedaba en «Conectando» sin salida).
            WelcomeAdoptInFlight.clear()
            return false
        case .resume:
            welcomeCloudEntry = .reentry(WelcomeAdoptInFlight.provider()
                ?? CloudSignInProvider(rawValue: CloudAuthService.shared.storedProvider() ?? "") ?? .google)
            welcomeCloudResumesAdopt = true
            adoptStartsAtConsent = false
            cloudSignInFromExistingChooser = false
            showWelcomeCloudSignIn = true
        case .backOut:
            if let snapshot = WelcomeAdoptInFlight.snapshot() {
                snapshot.restoreNeutralMount()
                if !snapshot.hasCompletedOnboarding { hasCompletedOnboarding = false }
                if !snapshot.hasPrivateSession { SessionState.shared.hasPrivateSession = false }
            }
            WelcomeAdoptInFlight.clear()
            hasShownWelcomeChooser = false
            welcomeFlowInitialStep = .chooser
            showWelcomeFlow = true
        }
        return true
    }

    private func checkInitialSyncState() async {
        // **El término del corpus de la puerta del invitado, cableado desde aquí.** Contar filas pide un
        // `ModelContext` y `GroupBackendInviteEntryHandler` no tiene ninguno, así que se le instala el
        // MISMO closure que alimenta al guard cross-cuenta y a la puerta del organizador — los tres miden
        // lo mismo, incluido su fallo CERRADO ante un error de fetch.
        //
        // **Lo que este cableado NO cubre, dicho con precisión:** corre en el splash, y el trigger `.boot`
        // del reconciler corre en paralelo desde `AppBootstrapper`, así que un `drive(.boot)` muy temprano
        // puede leer todavía el default (`false`). El caso del ticket no se escapa por ahí —un store que
        // espeja iCloud lo caza el otro término, que no necesita contexto— y las vueltas siguientes
        // (`.foreground`, `.continuation`, `.userAction`) ya leen el closure real. Lo que quedaría fuera de
        // esa ventana es «corpus SIN espejo y sin onboarding completado», que en los estados donde esta
        // puerta actúa no es alcanzable: el neutro durable borra el corpus y una instalación fresca no lo
        // tiene.
        //
        // **Y con los grupos que conservó el aviso tardío, el detector del Welcome** (ticket
        // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`): esta puerta solo mira el corpus con el
        // onboarding sin completar, que es justo cuando la marca vive, y esos grupos son de quien está delante. El
        // término del espejo no cambia.
        GroupBackendInviteEntryHandler.hasLocalDataProvider = { checkHasWelcomeDeviceData() }
        // **Y el término que distingue «sesión privada viva» de «Welcome visible».** Lo cablea aquí y el
        // handler no nombra la key: así el handler no puede elegir dominio por su cuenta.
        // (Hasta el 2026-09-12 el par vivía en un dominio por sesión y separarlos era obligatorio; hoy hay
        // un único dominio y el cableado se conserva porque la forma sigue siendo la correcta.)
        GroupBackendInviteEntryHandler.hasCompletedPersonalOnboardingProvider = {
            UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)
        }

        // Novedades solo al ACTUALIZAR: un dispositivo que arranca sin el onboarding hecho estrena Yala en esta
        // versión, así que se da por vista ya. Va antes de la rama de invitación porque un alta por invitación
        // también es una instalación nueva. Ver `WhatsNewLaunchLogic`.
        if let version = WhatsNewLaunchLogic.versionToMarkSeenAtLaunch(
            hasCompletedOnboarding: hasCompletedOnboarding,
            currentVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        ) {
            lastSeenAppVersion = version
        }

        // GC-08: If group invite onboarding is pending, skip normal flow entirely.
        // The CKShare was already accepted eagerly — just let the invite UI take over.
        if showGroupInviteOnboarding {
            isInitialCheckDone = true
            return
        }

        hasExistingData = checkHasExistingData()
        hasPersonalData = checkHasPersonalData()
        IntentSignalBreadcrumb.initialSyncChecked(hasExistingData: hasExistingData)

        // Card gd78: una entrada a una cuenta que se cerró a mitad, con el par sin escribir, no aterriza en la app: vuelve a
        // «Conectando con tu cuenta», que la retoma, o a la bienvenida si consta que no dejó nada.
        if hasCompletedOnboarding, WelcomeAdoptInFlight.holdsNeutralMount() {
            await waitForBootstrap()
            if resumeWelcomeAdoptAfterRelaunch() {
                isInitialCheckDone = true
                return
            }
        }

        if hasCompletedOnboarding {
            // Returning user este device — ya completó onboarding antes.
            runReturningUserPostChecks()
            #if DEBUG
            // uitest: el Welcome de vuelta tras salir de un adopt, con el trío de su `onBack` (ver `UITestHooks`).
            if UITestHooks.welcomeAfterAdoptExit {
                welcomeFlowInitialStep = .chooser
                showWelcomeFlow = true
            }
            #endif
            isInitialCheckDone = true
            return
        }

        // First launch este device — Hero/Chooser es decisión consciente del user.
        // NO se autopromueve por data en iCloud (eso lo decide el user en el alert post-Hero).
        presentNextOnboardingScreen()
        isInitialCheckDone = true
    }

    /// **Paso 4 · la validación de iCloud que se aplazó, ejecutada cuando por fin se puede.**
    ///
    /// El hueco lo encontró Jürgen el 2026-09-09: quien elige privado sin poder validar sigue en local
    /// —correcto, no poder preguntar nunca bloquea— pero el día que el espejo sincroniza le baja el
    /// histórico viejo encima de lo que acaba de crear, sin decirle nada. Es el bug de este ticket por la
    /// puerta de atrás, y por eso se cubre aquí y no en un ticket aparte.
    ///
    /// Corre en TODO arranque de returning user, y por eso los términos baratos van delante de la sonda.
    @MainActor
    private func runLateICloudMirrorCheck() async {
        // **Paso 8 · una sesión solo-grupos también sale antes que nada.** Este aviso es para quien YA tiene una
        // vida privada en este dispositivo, y un solo-grupos no la tiene. Lo que lo hace obligatorio es el
        // borrado de abajo: la puerta privada de «Activar Yala completo» arma el mismo borrado, y reanudarlo aquí
        // pone `hasCompletedOnboarding = false` —mandaría al Welcome a quien estaba activando—. Mientras siga
        // en solo-grupos el arm queda quieto; si vuelve a elegir privado, la puerta RE-MIDE. Y no sobrevive a la
        // activación: `FullModeActivationView.completeFullActivation` lo retira, porque para entonces la persona
        // ya eligió dónde viven sus datos y reanudarlo aquí, a ciegas, se llevaría el corpus que acaba de crear.
        guard SessionState.shared.hasPrivateSession else { return }
        // **Un borrado que quedó a medias manda sobre todo lo demás: no se pregunta otra vez, se termina.**
        // Aquí sí se reanuda a ciegas —al revés que en la puerta, que vuelve a medir— y la asimetría tiene
        // motivo: para cuando esto corre, el espejo ya mezcló los dos corpus en el store local, así que
        // volver a sondear diría «hay datos» sin distinguir los viejos de los nuevos. La persona confirmó
        // dos veces y lo que falta es acabar.
        //
        // **Y el ciclo se cierra aquí, que es lo que faltaba**: `performICloudCorpusWipe` no retira los
        // testigos —los retiran las vistas al terminar su fase—, así que sin este bloque un borrado
        // reanudado con éxito dejaba el arm puesto y el arranque siguiente volvía a reanudarlo. Bucle.
        //
        // **Salvo que el borrado haya quedado A MEDIAS delante de la persona** (ticket
        // `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`): la zona de iCloud ya no está, lo
        // del teléfono sí, y ella vio el fallo y salió. Eso no se termina a ciegas: se le pregunta. El arm gana si están
        // los dos, porque solo pasa cuando pulsó «Terminar de borrar» y un kill cortó ese intento.
        //
        // **Y con una migración a la nube en vuelo, el borrado pendiente se congela** (ticket
        // `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`): reanudarlo se llevaría lo que la ida está
        // subiendo. «En reposo» es `migrationAtRest`, el estricto, y es lo único que lee la caducidad de la renuncia: con
        // «Reintentar» a la vista, «Activar la nube sin borrar» todavía puede servir.
        //
        // **Pero una ida que FALLÓ y ya está asentada no sube nada, y ahí el borrado no se congela: se vuelve a preguntar**
        // (ticket `late-icloud-wipe-stays-frozen-after-a-settled-failed-migration`, decisión B de Jürgen). Es la segunda
        // lectura, `migrationFailedAndSettled`, del MISMO `MigrationRestReading`: la renuncia sigue mandando y nada se
        // reanuda a ciegas (`lateWipeLaunch`). Solo se paga con algo que decidir. Se espera al bootstrap antes de leer: sin
        // el journal configurado la lectura dice `notStarted`, que es el lado que concede.
        //
        // **Y «Reintentar» no lo convierte en un borrado a ciegas** (ticket
        // `retry-after-a-failed-migration-resumes-the-pending-icloud-wipe-blindly`): el reposo que deja la salida del fallo
        // lleva la marca de que este arm pasó por la ida, y con ella `lateWipeLaunch` pregunta en vez de reanudar.
        var migrationAtRest = true
        var migrationFailedAndSettled = false
        if CloudSyncFlags.storageMode == .icloud,
           StorageModePersistence.hasPendingICloudCorpusWipe()
            || StorageModePersistence.isPendingICloudCorpusWipeWaivedForTheCloud() {
            await waitForBootstrap()
            guard !Task.isCancelled else { return }
            let reading = MigrationRestReading.live
            migrationAtRest = AppleIDChangeCloseLogic.migrationAtRest(reading)
            migrationFailedAndSettled = AppleIDChangeCloseLogic.migrationFailedAndSettled(reading)
        }
        if WelcomePrivateICloudGateLogic.waiverLapses(
            waivedForCloud: StorageModePersistence.isPendingICloudCorpusWipeWaivedForTheCloud(),
            migrationAtRest: migrationAtRest, storageMode: CloudSyncFlags.storageMode) {
            // El «Activar la nube sin borrar» terminó sin nube: la próxima vez se vuelve a preguntar.
            StorageModePersistence.clearICloudCorpusWipeWaiver()
        }
        if WelcomePrivateICloudGateLogic.cancelledNoticeLapses(
            noticePending: StorageModePersistence.isICloudCorpusWipeCancelledInCloudNoticePending(),
            storageMode: CloudSyncFlags.storageMode) {
            StorageModePersistence.clearICloudCorpusWipeCancelledInCloudNotice()
        }
        switch WelcomePrivateICloudGateLogic.lateWipeLaunch(
            armed: StorageModePersistence.isICloudCorpusWipeArmed(),
            leftHalfway: StorageModePersistence.isICloudCorpusWipeLeftHalfway(),
            cancelledInCloudNoticePending: StorageModePersistence.isICloudCorpusWipeCancelledInCloudNoticePending(),
            waivedForCloud: StorageModePersistence.isPendingICloudCorpusWipeWaivedForTheCloud(),
            migrationAtRest: migrationAtRest,
            migrationFailedAndSettled: migrationFailedAndSettled,
            armCrossedFailedMigration: StorageModePersistence.hasICloudCorpusWipeCrossedFailedMigration(),
            storageMode: CloudSyncFlags.storageMode
        ) {
        case .none:
            break
        case .retireInCloud:
            // En la nube ni el arm ni la marca describen este store, y terminar ese borrado se llevaría los datos de la
            // cuenta y sus grupos. Se retiran los dos —el arm con su marca de zona— y sigue la comprobación de siempre,
            // que en la nube sale sola (no hay espejo).
            //
            // **Pero no en silencio** (ticket `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`): la
            // persona pidió ese borrado y no se hizo. La marca del aviso se apunta ANTES de retirar —un kill entre medias
            // no lo pierde— y la hoja la consume al montar. Por el router, como el resto de este aviso.
            StorageModePersistence.cancelPendingICloudCorpusWipeInTheCloud()
            RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(.wipeCancelledInCloud))
        case .askLeftHalfway:
            RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(.wipeLeftHalfway))
            return
        case .resume:
            // El borrado que se armó, con su alcance: reanudarlo con otro sería terminar a ciegas un borrado distinto del
            // que la persona confirmó.
            let failure = await performLateICloudWipe(finishingPendingWipe: true)
            if let failure {
                switch WelcomePrivateICloudGateLogic.classifyLateWipeFailure(
                    groupsPending: failure == CloudSessionSignOut.freshStartGroupsPendingFailure,
                    zoneDone: StorageModePersistence.isICloudCorpusWipeZoneDone(),
                    wasLeftHalfway: StorageModePersistence.isICloudCorpusWipeLeftHalfway()
                ) {
                case .groupsPending:
                    // **Parado en los cambios de grupos, se DESARMA** (ticket
                    // `fresh-start-wipe-kills-unsent-group-writes-silently`, hallazgo de las tres lentes de la review). La
                    // subida corre antes del primer borrado, así que no hay nada a medias que el arm proteja; y dejarlo
                    // puesto reintentaba en silencio cada arranque hasta que un día —con la sesión recuperada, semanas
                    // después— los cambios subían y el borrado se llevaba todo lo creado entretanto sin una sola pantalla.
                    // Desarmado, el testigo del espejo tardío sigue puesto y el aviso vuelve a preguntar.
                    //
                    // **Sin perder la zona**: si esta reanudación viene de un kill tras borrarla, se queda «a medias» y el
                    // arranque siguiente pregunta (review adversarial del 2026-09-26).
                    StorageModePersistence.disarmFailedICloudCorpusWipe()
                case .untouched:
                    // Nada se tocó y nadie vio el fallo: el arm se queda y el arranque siguiente vuelve a intentarlo, que
                    // es para lo que existe tras un kill.
                    break
                case .leftHalfway:
                    // **La zona ya no está: otro intento a ciegas no.** Se le enseña a la persona que quedó a medias, y
                    // el arranque siguiente, si no contesta, vuelve a preguntar en vez de reanudar.
                    StorageModePersistence.leaveICloudCorpusWipeHalfway()
                    RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(.wipeLeftHalfway))
                }
            }
            guard failure == nil else { return }
            StorageModePersistence.clearPrivateChoseWithoutICloud()
            StorageModePersistence.clearICloudCorpusWipeLeftHalfway()
            StorageModePersistence.clearICloudCorpusWipeArm()
            settleAfterLateICloudWipe()
            return
        case .retireWaivedInCloud:
            // La persona eligió «Activar la nube sin borrar» en Ajustes: ya lo sabe, se retira sin contarlo otra vez.
            StorageModePersistence.retirePendingICloudCorpusWipeAsWaived()
        case .tellCancelledInCloud:
            // El borrado ya se retiró en un arranque anterior y la hoja no llegó a montar (un kill): se vuelve a contar.
            RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(.wipeCancelledInCloud))
        case .holdForMigration:
            // Ni reanudar ni preguntar con la ida en vuelo; el borrado sigue pendiente para el arranque siguiente.
            return
        case .holdForWaiver:
            // Tras una ida fallida y asentada, la renuncia de «Activar la nube sin borrar» gana: ni se pregunta ni se
            // borra. El borrado sigue pendiente y la renuncia no caduca hasta el reposo estricto.
            return
        case .askAfterFailedMigration:
            // **Tras una ida fallida y asentada —o tras su «Reintentar», con la marca del arm—, el arm no se reanuda a
            // ciegas: se vuelve a preguntar.** Se clasifica como
            // un borrado que falló: con la zona de iCloud ya ida, «a medias» y su pantalla (la marca va antes de desarmar,
            // así que un kill la vuelve a preguntar). Sin tocar nada, sigue la comprobación de siempre, donde el aviso del
            // espejo tardío vuelve a preguntar con el corpus, y **el arm se queda puesto hasta que la persona contesta**
            // (lo retira «Déjalo así»; «Borrar» lo vuelve a armar): desarmado aquí, un arranque sin red o una hoja
            // deslizada lo perdían, y con él el diálogo de Ajustes y el aviso de la nube (review adversarial del
            // 2026-10-08, dos lentes).
            switch WelcomePrivateICloudGateLogic.classifyLateWipeFailure(
                groupsPending: false,
                zoneDone: StorageModePersistence.isICloudCorpusWipeZoneDone(),
                wasLeftHalfway: StorageModePersistence.isICloudCorpusWipeLeftHalfway()
            ) {
            case .leftHalfway:
                StorageModePersistence.leaveICloudCorpusWipeHalfway()
                RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(.wipeLeftHalfway))
                return
            case .untouched, .groupsPending:
                break
            }
        }
        let watching = StorageModePersistence.privateChoseWithoutICloud()
        // **El pre-filtro es «¿este mount espeja?», no «¿hay iCloud?»**: sin espejo adjunto no hay nada
        // que pueda caer encima. Preguntarlo con `ubiquityIdentityToken` era el pre-filtro que tapaba al
        // criterio — mide iCloud Drive, y `.localNoMirror` adjunta el espejo igual.
        let willSync = ICloudPersonalCorpusProbe.mirrorWillSync()
        // La sonda solo se paga si los dos términos previos la justifican — `decideLateMirror` acepta
        // `nil` justamente para poder decidir sin ella.
        let outcome = (watching && willSync) ? await ICloudPersonalCorpusProbe.probe() : nil
        guard !Task.isCancelled else { return }

        switch WelcomePrivateICloudGateLogic.decideLateMirror(
            watching: watching, iCloudAvailable: willSync, outcome: outcome
        ) {
        case .idle:
            return
        case .standDown:
            StorageModePersistence.clearPrivateChoseWithoutICloud()
        case .ask(let corpus):
            // Por el ROUTER y no encendiendo el `@State`: la sonda contesta desde un `Task` async, y para
            // entonces el anchor puede estar presentando el cover de idioma o el sheet del trial. La
            // matriz de readiness retiene la cola hasta que el anchor esté libre.
            RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(.corpus(corpus)))
        }
    }

    /// **El borrado del aviso tardío, y es UNO para sus tres caminos**: el aviso, su «Terminar de borrar» y la
    /// reanudación del arranque. Hasta el 2026-09-27 los tres escribían `.handover` a mano, y por eso el aviso de quien
    /// activó Yala completo sin poder mirar iCloud le purgaba los grupos que la activación existía para conservar.
    ///
    /// **El alcance lo decide QUÉ borrado es** (ticket `late-notice-of-a-welcome-private-session-purges-groups-joined-later`,
    /// tabla en `ICloudWipeScope.lateNotice`): el aviso con el corpus EMPIEZA uno y se queda en lo personal; «Terminar de
    /// borrar» y la reanudación TERMINAN el que se armó, con el alcance que ese borrado apuntó al entrar. Así el borrado a
    /// medias del Welcome sigue sellando el dominio de quien usó el teléfono antes, y el del propio aviso no se lleva los
    /// grupos a los que la persona se unió después de elegir privado.
    ///
    /// **Con los grupos conservados, sus filas PUENTEADAS no**: `wipeAllUserData` borra `TransactionItem` sin predicado, y
    /// nadie más las repone. Se pide la convergencia durable, la misma receta que «Restaurar → Empezar desde cero» de la
    /// activación, y la recoge `AppBootstrapper` en el arranque siguiente. Detrás del corte del fallo: un borrado que no
    /// ocurrió no dejó nada que reponer.
    @MainActor
    private func performLateICloudWipe(finishingPendingWipe: Bool) async -> String? {
        let scope = ICloudWipeScope.lateNotice(
            .resolve(finishingPendingWipe: finishingPendingWipe,
                     leftHalfway: StorageModePersistence.isICloudCorpusWipeLeftHalfway(),
                     armedWith: StorageModePersistence.icloudCorpusWipeScope()),
            sessionBornFromFullActivation: PrivateSessionMark.isBornFromFullActivation())
        // Antes de borrar, no en la rama de éxito: `wipeAllUserData` guarda por lotes, y un fallo a media lista deja
        // `hasPersonalData` cayendo igual. Mismo molde que los otros envoltorios.
        cancelWipeGrace()
        let failure = await performICloudCorpusWipe(scope)
        guard failure == nil else { return failure }
        if !scope.purgesGroupsDomain {
            // **Las patas de las liquidaciones también vuelven** (review adversarial del 2026-09-27): el borrado se
            // acaba de llevar TODA `TransactionItem`, reales incluidas, y sin esto la cuenta de grupos contaba lo
            // prestado sin descontar lo ya cobrado o pagado. Por la convergencia y no por el retome de
            // `GroupsPendingBridgeIntent`: es el mismo camino que «Empezar desde cero» de la activación, que sí
            // necesita esperar a la sesión privada, y la convergencia solo toca las que se quedaron sin ninguna pata.
            GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending()
            GroupsBridgeRestoreConvergenceStore.markPending()
            // **Y el Welcome tiene que saber que estos grupos son de quien vuelve al onboarding** (ticket
            // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`, decisión A de Jürgen): si cancela el
            // onboarding y vuelve a elegir privado, no son de otra persona. Aquí, antes de que el llamador desarme el
            // borrado: un kill entre medias lo reanuda y vuelve a pasar por esta línea.
            LateNoticeKeptGroupsMark.recordNow()
        }
        return nil
    }

    /// Lo que queda tras un borrado del aviso tardío que terminó bien: las señales al día y el onboarding de nuevo.
    ///
    /// **Las señales se RE-MIDEN, sea cual sea el alcance**: `hasExistingData` cuenta también los grupos, y bajarla a
    /// `false` con los grupos conservados le mentiría a toda la app. Tras un `.handover` la medida da `false` sola: se fue
    /// todo. Y medir es lo único que queda, porque el alcance ya no se puede releer aquí: lo decidía el borrado pendiente,
    /// y sus marcas se retiran antes de llegar. La gracia del wipe remoto se cancela antes: este borrado es deliberado, y
    /// sin esto el true→false se lee como «te borraron los datos en otro dispositivo».
    ///
    /// `hasCompletedOnboarding = false` en los dos: el corpus personal se fue y hay que volver a empezarlo. Quien activó
    /// vuelve al onboarding personal y no al Welcome — la activación dejó `hasShownWelcomeChooser` puesto.
    @MainActor
    private func settleAfterLateICloudWipe() {
        cancelWipeGrace()
        hasExistingData = checkHasExistingData()
        hasPersonalData = checkHasPersonalData()
        // **Si este proceso montó sin espejo, el onboarding no corre aquí** (ticket
        // `late-icloud-wipe-can-re-export-between-its-two-halves`). Pasa cuando el borrado terminó en un arranque que montó
        // neutro para que nada re-exportara (`shouldMountNeutralForCorpusWipeCrossingTheZone`). Se guarda el destino y el
        // `onChange` de `hasCompletedOnboarding` lo encamina como siempre: `presentNextOnboardingScreen` ve el montaje
        // neutro y pide reabrir en vez de abrir el onboarding. No se enciende aquí ninguna presentación: la hoja del aviso
        // tardío puede estar cerrándose (review adversarial del 2026-11-06, regla (4) de Presentaciones).
        if WelcomeMirrorRelaunchLogic.shouldRelaunch(
            destination: .privateOnboarding,
            mountedDecision: SwiftDataConfiguration.personalStoreMountedDecision) {
            WelcomePendingDestinationStore.set(.privateOnboarding)
        }
        hasCompletedOnboarding = false
    }

    /// **El borrado del corpus de iCloud, y es UNO para todos los caminos.** Lo llaman la puerta del
    /// Welcome, el aviso tardío y las dos puertas de «Activar Yala completo», y tiene que hacer lo mismo
    /// en todos: la puerta del Welcome es alcanzable con el espejo YA adjunto —el mount neutro dura un
    /// solo arranque, así que quien abre la app, ve el Welcome y la cierra sin elegir vuelve en
    /// `.iCloudMirror`— y ahí borrar solo la zona dejaría el corpus viejo entero en el dispositivo.
    ///
    /// **El dominio de Grupos solo se purga en el `.handover`** (ADR §6): vive en otro contenedor de
    /// CloudKit, y salvo en la frontera de «aquí empieza otro usuario» esto no es un handover de
    /// dispositivo sino la misma persona limpiando su propio histórico.
    ///
    /// Devuelve `nil` si fue bien, o el motivo del fallo — que la vista que lo llamó enseña.
    ///
    /// El `scope` dice **qué se lleva además de la zona**, y son tres políticas y no dos: ver
    /// `ICloudWipeScope`. Sin default a propósito — un default le devolvería a los call-sites futuros el
    /// derecho a no pronunciarse sobre un borrado, que es la forma exacta de este bug.
    @MainActor
    private func performICloudCorpusWipe(_ scope: ICloudWipeScope) async -> String? {
        // Lo aceptado en «Empezar de cero y perderlos» se toma ANTES del primer `await`: vale para este intento y no
        // puede sobrevivir a una salida temprana (`CloudSessionSignOut.takeFreshStartAcceptedLoss`).
        let acceptedInGesture = CloudSessionSignOut.shared.takeFreshStartAcceptedLoss()
        // **El borrado apunta con qué alcance entra, también antes del primer `await`** (ticket
        // `late-notice-of-a-welcome-private-session-purges-groups-joined-later`). Quien lo termine —el aviso tardío tras un
        // kill o un borrado a medias— tiene que terminar ESTE, y no puede deducirlo: el arm lo comparten tres borrados.
        // Solo con el arm puesto; sin él no hay nada que terminar.
        StorageModePersistence.recordICloudCorpusWipeScope(scope)
        // **Si el import está en vuelo, NO se borra.** Dos motivos y el segundo es duro: un `save()` de
        // SwiftData durante un import de CloudKit dispara el SIGTRAP que ese gate existe para evitar, y
        // borrar la zona con el import a medias deja al espejo re-creando filas que acabamos de quitar.
        //
        // Y **el resultado de la espera se MIRA**: la primera versión lo descartaba con `_ =` y seguía
        // igual al agotar el tope, que con un corpus grande es el caso NORMAL — o sea, crash durante el
        // import, arm superviviente, y el arranque siguiente repitiendo lo mismo. Un borrado aplazado
        // cuesta un arranque; un crash-loop cuesta la app.
        if ICloudPersonalCorpusProbe.mirrorWillSync() {
            let quiescent = await iCloudSyncService.shared.waitForImportQuiescence(timeout: 30)
            // **El motivo se decide DESPUÉS de mirar la cancelación, y ese orden lo obliga el arreglo de
            // `force-fetch-and-wait-ignores-cancellation`.** Desde que la espera observa cancelación,
            // devuelve `false` también cuando la cancelaron — y sin este guard delante, el motivo que
            // esta función le enseña al usuario pasaría a ser «el import no se asentó» cuando lo que
            // pasó fue que el `Task` se fue. Es una mentira nueva, y barata de evitar.
            guard !Task.isCancelled else { return "cancelled" }
            guard quiescent else { return "importNotQuiescent" }
        }
        guard !Task.isCancelled else { return "cancelled" }
        // **Los cambios de grupos suben ANTES del primer borrado, que es la ZONA de iCloud** (ticket
        // `fresh-start-wipe-kills-unsent-group-writes-silently`). Solo con `purgesGroupsDomain`: es el único alcance que
        // se lleva el outbox. Parado aquí no se ha tocado nada, ni en iCloud ni en el teléfono.
        //
        // **Lo que devuelve la subida viaja hasta el cinturón** (ticket
        // `fresh-start-has-no-way-out-when-group-writes-can-never-upload`): si la persona aceptó perder cambios que no
        // pueden subir, el borrado de abajo los deja pasar a ellos y a nada más.
        var acceptedGroupsLoss: CloudSignOutFlowLogic.FreshStartGroupsLoss?
        if scope.purgesGroupsDomain {
            switch await drainGroupsBeforeFreshStart(accepted: acceptedInGesture) {
            case .stop(let failure): return failure
            case .proceed(let accepted): acceptedGroupsLoss = accepted
            }
        }
        if let failure = await ICloudPersonalCorpusProbe.wipe() {
            MetricsService.canary(.freshStartWipeFailed, detail: "icloudCorpusWipe:\(failure)")
            return failure
        }
        // **Aquí se cruza la zona, y lo apunta quien la cruza** (ticket
        // `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`). De esta línea para abajo, un fallo
        // ya no es «nada se tocó»: la zona no está y lo del teléfono sí. Quien lo lee es el aviso tardío —y su reanudación en
        // el arranque—, para no dar por intacto ni reanudar a ciegas un borrado a medias. Solo se escribe con el arm puesto
        // y se va con él. Un fallo DE la zona se queda arriba como «no se tocó»: el espejo usa una sola zona y su borrado
        // es de todo o nada (con varias, un fallo parcial no se vería aquí; el prefijo lo permite, el espejo hoy no).
        StorageModePersistence.markICloudCorpusWipeZoneDone()
        // Las filas locales solo si las hay. **Y sí puede haberlas con el mount neutro**: hasta el
        // 2026-09-13 esta línea decía que el predicado de instalación fresca lo impedía, y el tercer
        // término del neutro (`groupsOnlySessionArmed`) rompió esa equivalencia — una sesión solo-grupos
        // monta neutro con el archivo del store lleno. La llamada siempre fue correcta; lo que era falso
        // era el motivo.
        // **Sin filas locales no hay nada que borrar, pero la SESIÓN sigue ahí.** El JWT vive en su
        // propio llavero y sobrevive al store vacío —una reinstalación es exactamente esa celda—, así que
        // este camino retira la sesión y sale (ticket
        // `previous-person-cloud-session-survives-fresh-start-and-reinstall`).
        //
        // **Lo que NO hace es sellar, y esa asimetría la cazó la review.** La primera versión de este fix
        // metía aquí `wipeLocalGroupsDomain`, que escribe `groupsDomainSealedForFreshStart`: un sello
        // irreversible en este teléfono que se comía **quien reinstala su PROPIA app** y le quitaba la
        // asociación de Grupos de su Apple ID para siempre. Y se lo comía también quien contesta al aviso
        // del espejo tardío, que es la MISMA persona por definición. Es el mismo criterio que la rama
        // hermana de `startFreshPrivateOnboarding`: retirar la sesión y sellar el dominio son dos
        // decisiones, y solo la primera vale cuando no hay corpus ajeno que apartar.
        guard scope.deletesLocalRows, checkHasExistingData() else {
            if scope.purgesGroupsDomain { CloudSessionRetirement.retireForHandover() }
            return nil
        }
        do {
            // El cinturón del escritor, antes de las filas personales: entre la subida y aquí hubo un `await` (la zona).
            if scope.purgesGroupsDomain {
                try DataWipeService.requireNoUnsentGroupWrites(in: modelContext, accepting: acceptedGroupsLoss)
            }
            try DataWipeService.wipeAllUserData(in: modelContext, broadcastSignal: false,
                                                resetsPreferences: scope.resetsPreferences)
            // **Y el dominio de Grupos, por la misma razón que en el borrado del teléfono.** Va DENTRO del
            // guard de `scope.purgesGroupsDomain`, que es el corte que separa a los consumidores de esta
            // función: el Welcome (handover — «empiezo de cero» es la frontera de otro usuario en este
            // dispositivo) y los dos caminos de la activación de Yala completo, donde los grupos son de la
            // misma persona que está activando y purgarlos sería el daño contrario.
            //
            // Sin esto, la celda «iCloud CON datos ∧ teléfono con datos» quedaba sin sellar: el aviso
            // remoto gana al del teléfono (ofrece «traer mis datos», la salida que no destruye), su
            // borrado se llevaba lo personal y dejaba los grupos vivos y el sello sin escribir ⇒ el bridge
            // seguía abierto y el corpus de la etapa anterior subía al iCloud del Apple ID en el arranque
            // siguiente. Es el criterio de aceptación nº4 del ticket, incumplido justo en la celda que la
            // tabla cede al aviso de iCloud.
            if scope.purgesGroupsDomain {
                try DataWipeService.wipeLocalGroupsDomain(in: modelContext, acceptedGroupsLoss: acceptedGroupsLoss)
            }
        } catch {
            MetricsService.canary(.freshStartWipeFailed, detail: "icloudCorpusWipeLocal")
            return "localWipeFailed"
        }
        return nil
    }

    /// La subida de grupos previa a «Empezar de cero», con el contrato de fallo de los borrados de aquí: `.proceed` si
    /// drenó, o `.stop` con el motivo. El bloqueo viaja como `CloudSessionSignOut.freshStartGroupsPendingFailure`, y el detalle (cuántos, por
    /// qué) lo lee la pantalla de `CloudSessionSignOut.freshStartGroupsBlock`.
    ///
    /// **Y tras una subida vuelve a esperar al import de iCloud**, porque el borrado de después guarda sobre el mismo
    /// contexto. El caller esperó ANTES de subir, y una subida con cambios puede tardar minutos (quiescencia estricta,
    /// presupuesto de reintentos, red): un import que empiece en ese hueco pillaría el `save()` del borrado a medias, que
    /// es el SIGTRAP que esa espera existe para evitar. Con el outbox vacío la subida no suspende y esto sale al momento.
    ///
    /// **Y dice qué se aceptó perder**, si algo (ticket `fresh-start-has-no-way-out-when-group-writes-can-never-upload`):
    /// `.proceed(nil)` es el outbox drenado; `.proceed(loss)`, los cambios que la persona aceptó perder en «Empezar de cero
    /// y perderlos» y que siguen sin poder subir. El borrado se lo pasa a su cinturón, que no deja pasar nada más.
    private func drainGroupsBeforeFreshStart(
        accepted acceptedInGesture: CloudSignOutFlowLogic.FreshStartGroupsLoss?
    ) async -> FreshStartGroupsUpload {
        let accepted: CloudSignOutFlowLogic.FreshStartGroupsLoss?
        switch await CloudSessionSignOut.shared.drainGroupsBeforeFreshStart(
            context: modelContext, accepted: acceptedInGesture) {
        case .drained: accepted = nil
        case .lossAccepted(let loss): accepted = loss
        case .blocked: return .stop(CloudSessionSignOut.freshStartGroupsPendingFailure)
        case .busy: return .stop("signOutBusy")
        }
        guard !Task.isCancelled else { return .stop("cancelled") }
        if ICloudPersonalCorpusProbe.mirrorWillSync() {
            let quiescent = await iCloudSyncService.shared.waitForImportQuiescence(timeout: 30)
            // Mismo orden que las dos esperas de los borrados: la cancelación antes que el motivo.
            guard !Task.isCancelled else { return .stop("cancelled") }
            guard quiescent else { return .stop("importNotQuiescent") }
        }
        return .proceed(acceptingLoss: accepted)
    }

    /// El desenlace de la subida previa a «Empezar de cero», con el contrato de los borrados de aquí.
    private enum FreshStartGroupsUpload {
        /// Seguir borrando. `acceptingLoss` = lo que la persona aceptó perder, o `nil` si todo subió.
        case proceed(acceptingLoss: CloudSignOutFlowLogic.FreshStartGroupsLoss?)
        /// Parar: el motivo del fallo, que la pantalla enseña.
        case stop(String)
    }

    /// **Borrar lo que hay en ESTE TELÉFONO, sin tocar iCloud.** Es la mitad que le faltaba a la puerta
    /// privada para el camino que este ticket arregla: quien elige «Es mi primera vez → privado» desde una
    /// sesión solo-grupos tiene datos aquí y ninguno en su iCloud, así que el aviso lo levanta el corpus
    /// local y el borrado no tiene ninguna zona que quitar.
    ///
    /// **No reusa `performICloudCorpusWipe`, y la diferencia es de producto, no de fontanería:** aquélla
    /// la comparte la activación de Yala completo, donde purgar el dominio de Grupos sería el daño
    /// contrario (esos grupos son de la misma persona que está activando). Aquí «empiezo de cero» es la
    /// frontera de otro usuario en este dispositivo —el mismo criterio del alert de
    /// `ShellDataAlertsModifier`— y por eso el dominio de Grupos se purga y se SELLA: sin el sello, el
    /// bridge le mete al usuario nuevo los gastos del anterior en Panel, Inbox y presupuestos, y su corpus
    /// acaba subiendo al iCloud del Apple ID en el arranque siguiente.
    ///
    /// Devuelve `nil` si fue bien, o el motivo del fallo — mismo contrato que su hermana, porque las dos
    /// alimentan la misma pantalla de error.
    private func performDeviceCorpusWipe() async -> String? {
        // Lo aceptado se toma ANTES del primer `await`, como en su hermana (`takeFreshStartAcceptedLoss`).
        let acceptedInGesture = CloudSessionSignOut.shared.takeFreshStartAcceptedLoss()
        // **¿Es el handover?** Sin la marca del aviso tardío, sí. Con ella, los grupos son de quien está delante y este
        // borrado se lleva solo lo personal que haya vuelto al teléfono, como el propio aviso (ticket
        // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`). Se decide aquí, antes del primer
        // `await`: es lo que la persona confirmó.
        let purgesGroups = WelcomeKeptGroupsLogic.deviceWipePurgesTheGroupsDomain(
            groupsKeptForThisPerson: LateNoticeKeptGroupsMark.vouchesNow())
        // **Si el import está en vuelo, NO se borra.** Mismo gate y mismo motivo que su hermana: un
        // `save()` durante un import de CloudKit dispara el SIGTRAP. En el camino de este ticket el mount
        // es neutro y `mirrorWillSync()` es `false`, así que no cuesta nada; en el otro —la puerta
        // alcanzada con el espejo ya adjunto— es lo que evita el crash.
        if ICloudPersonalCorpusProbe.mirrorWillSync() {
            let quiescent = await iCloudSyncService.shared.waitForImportQuiescence(timeout: 30)
            // **El motivo se decide DESPUÉS de mirar la cancelación, y ese orden lo obliga el arreglo de
            // `force-fetch-and-wait-ignores-cancellation`.** Desde que la espera observa cancelación,
            // devuelve `false` también cuando la cancelaron — y sin este guard delante, el motivo que
            // esta función le enseña al usuario pasaría a ser «el import no se asentó» cuando lo que
            // pasó fue que el `Task` se fue. Es una mentira nueva, y barata de evitar.
            guard !Task.isCancelled else { return "cancelled" }
            guard quiescent else { return "importNotQuiescent" }
        }
        guard !Task.isCancelled else { return "cancelled" }
        // **Los cambios de grupos suben ANTES de borrar nada** (ticket
        // `fresh-start-wipe-kills-unsent-group-writes-silently`): el borrado de abajo se lleva el outbox, y quien elige
        // «Es mi primera vez» desde una sesión solo-grupos es la persona que los apuntó. Si no drenan, no se borra nada.
        var acceptedGroupsLoss: CloudSignOutFlowLogic.FreshStartGroupsLoss?
        if purgesGroups {
            switch await drainGroupsBeforeFreshStart(accepted: acceptedInGesture) {
            case .stop(let failure): return failure
            case .proceed(let accepted): acceptedGroupsLoss = accepted
            }
        }
        // **La gracia se cancela ANTES de borrar, no después, y eso es una corrección de la review.**
        // `wipeAllUserData` hace `save()` incrementales, así que un borrado que lanza a media lista deja
        // igualmente el `hasPersonalData` en `true → false`; con la gracia viva eso se lee como wipe
        // REMOTO y enciende su alert, que al colgar del anchor de `ContentView` **desmonta el cover del
        // Welcome** (traza medida en `ShellDataAlertsModifier`) y deja la pantalla negra. La rama de éxito
        // la cancelaba y la de fallo no: justo al revés de donde hace falta.
        cancelWipeGrace()
        do {
            // El cinturón del escritor, ANTES del primer borrado: si lanzara dentro de `wipeLocalGroupsDomain`, lo
            // personal ya estaría borrado y los grupos enteros.
            // Con lo aceptado en «Empezar de cero y perderlos», deja pasar exactamente eso.
            if purgesGroups {
                try DataWipeService.requireNoUnsentGroupWrites(in: modelContext, accepting: acceptedGroupsLoss)
            }
            // Con los grupos conservados, las preferencias se quedan: son de la misma persona (`.importedRows`).
            try DataWipeService.wipeAllUserData(in: modelContext, broadcastSignal: false, resetsPreferences: purgesGroups)
            // El handover: los grupos de la etapa anterior se van de este teléfono y el dominio queda
            // SELLADO hasta que el usuario nuevo adopte Grupos. Va DESPUÉS del borrado personal y dentro
            // del mismo `do`, como en el alert gemelo: si el primero lanza, el segundo no debe correr.
            if purgesGroups {
                try DataWipeService.wipeLocalGroupsDomain(in: modelContext, acceptedGroupsLoss: acceptedGroupsLoss)
            }
        } catch is DataWipeService.GroupsDomainWipeError {
            // El cinturón saltó ANTES del primer borrado (va delante de `wipeAllUserData`): no se tocó nada, y lo que
            // hay que decir es «faltan cambios de grupos», no «puede que parte de tus datos ya no esté».
            CloudSessionSignOut.shared.noteFreshStartGroupsPending(context: modelContext, reason: .uploadRetryLater)
            return CloudSessionSignOut.freshStartGroupsPendingFailure
        } catch {
            MetricsService.canary(.freshStartWipeFailed, detail: "deviceCorpusWipe")
            return "deviceWipeFailed"
        }
        if purgesGroups {
            hasExistingData = false
            hasPersonalData = false
        } else {
            // Los grupos se quedan y sus filas puenteadas no: el par de la convergencia, como el aviso tardío. Y las
            // señales se RE-MIDEN, que `hasExistingData` cuenta los grupos.
            GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending()
            GroupsBridgeRestoreConvergenceStore.markPending()
            settleSignalsAfterDeliberateWipe()
        }
        return nil
    }

    /// La hoja de quien vuelve: Novedades, o la oferta de prueba pendiente (una por arranque). La decide
    /// `runReturningUserPostChecks` en primer plano, o la primera activación si el arranque fue en segundo plano (y2vg).
    private func presentReturningUserSheetIfPending() {
        // GC-08: Skip trial/What's New for groupInvite users — they have no context yet
        // Una hoja por arranque, y Novedades antes que una oferta de prueba pendiente (`WhatsNewLaunchLogic
        // .returningUserSheet`): al actualizar con la oferta pendiente, Novedades salía en el segundo arranque.
        let whatsNew = whatsNewDataIfPending()
        switch WhatsNewLaunchLogic.returningUserSheet(
            // Quien eligió «Solo grupos» sobre Yala completo tampoco: Novedades y la prueba hablan de lo que no ve (p0iu).
            hasPrivateSession: !SessionState.shared.isGroupsFocusedShell,
            whatsNewPending: whatsNew != nil,
            trialOfferPending: SessionState.shared.needsPostOnboardingTrial,
            isPro: FeatureGateService.shared.isProUser) {
        case .whatsNew:
            if let whatsNew {
                RouterEntryGate.shared.submit(.presentWhatsNew(features: whatsNew.features, version: whatsNew.version))
            }
        case .trialOffer:
            // Armada: solo vuelve a pedirse si su momento ya llegó y se perdió (UX 2.2 · L1-12). Sin momento,
            // espera al primer registro. Quien ya es Pro no llega aquí (`returningUserSheet`).
            Task {
                await waitForBootstrap()
                TrialOfferMoments.note(.launch)
            }
        case .none:
            break
        }
    }

    /// Post-checks de returning user: trial pendiente, What's New, language, app update.
    /// Extraído para SSOT — antes vivía inline en `checkInitialSyncState`.
    private func runReturningUserPostChecks() {
        // Una vez por contenedor, no por `ContentView`: con varias ventanas, la que asciende a líder monta uno nuevo
        // a mitad de sesión, y repetir esto ofrecería otra vez la prueba y Novedades y reanudaría un borrado que la
        // líder anterior quizá aún tiene en vuelo. El swap de contenedor sí lo repite: es un arranque nuevo.
        guard SceneRegistry.shared.claimBootChecks(generation: PersonalContainerHost.shared.generation) else { return }
        resumeFullModeActivationIfPending()
        // Lote L07: quien venía a crear su primer grupo y tuvo que reabrir Yala tras entrar con su cuenta aterriza en
        // Grupos con el formulario, como si no hubiera relanzado. `pendingNewGroupForm` lo consume la pestaña al montarse.
        if GroupsOrganizerRelaunchIntent.consume() {
            navigation.selectedMainTab = .groups
            navigation.pendingNewGroupForm = true
        }
        // Card y2vg: un arranque EN SEGUNDO PLANO (iOS relanza la app tras actualizar, o para una tarea de fondo, y
        // reconecta la escena que seguía en el selector) no decide la hoja: se decide en la primera activación. Si no,
        // el arranque se gastaba sin que nadie viera Novedades, y al abrir la app el proceso ya había hecho sus
        // comprobaciones de arranque (`claimBootChecks`).
        if WhatsNewLaunchLogic.defersReturningUserSheet(applicationInBackground:
                                                            UIApplication.shared.applicationState == .background) {
            ReturningUserSheetDeferral.pendingUntilActive = true
        } else {
            presentReturningUserSheetIfPending()
        }
        Task { await AppUpdateService.shared.checkForUpdate() }
        // Paso 4 · el espejo que llega tarde. Va aquí y no en `presentNextOnboardingScreen` porque su
        // población es exactamente la contraria: quien YA completó el onboarding en este device.
        Task { await runLateICloudMirrorCheck() }
        if needsLanguageSelection {
            showLanguageSelection = true
        }
    }

    /// **Paso 8 · la activación de Yala completo que tuvo que reabrir la app para adjuntar el espejo.**
    ///
    /// Un device solo-grupos es *returning user* (`hasCompletedOnboarding == true`), así que el destino durable
    /// del relanzamiento NO lo consume `presentNextOnboardingScreen`, que solo corre con el onboarding
    /// pendiente. Sin este consumidor el destino se quedaría puesto para siempre, y de él cuelga
    /// `RelaunchNetLogic.shouldExitOnBackground`: la app haría `exit(0)` cada vez que pasara a segundo plano.
    ///
    /// Al consumirlo se escribe la marca de reanudación de la activación, que no mata nada y sobrevive a un kill;
    /// y es ESA marca la que reabre la sheet en cada arranque hasta que la activación termine o se cancele. El
    /// orden —marca antes que consumir— es la kill-safety: un kill en medio deja las dos y el arranque siguiente
    /// repite lo mismo.
    private func resumeFullModeActivationIfPending() {
        // El eje de sesión lo decide `resolveAtBoot`, con tabla: una activación solo se retoma si el
        // dispositivo SIGUE en solo-grupos; si no, lo pendiente se retira sin reabrir nada.
        let resolution = FullModeActivationResumeStore.resolveAtBoot(
            pending: WelcomePendingDestinationStore.peek(),
            current: FullModeActivationResumeStore.peek(),
            isGroupsOnlySession: !SessionState.shared.hasPrivateSession)
        if let step = resolution.writesResume {
            FullModeActivationResumeStore.set(step)
        }
        if resolution.clearsResume {
            FullModeActivationResumeStore.clear()
        }
        if resolution.consumesPendingDestination {
            _ = WelcomePendingDestinationStore.consume()
        }
        if resolution.presentsActivation {
            RouterEntryGate.shared.submit(.presentFullModeActivation)
        }
    }

    /// Parte F: tras restaurar/onboarding desde la oferta de invitación se re-emitía el invite retenido en
    /// `PendingInviteStore`. **La Fase 3 se llevó ese store con el canal CKShare**, y el canal backend no lo
    /// necesita: su intención vive en `GroupBackendInviteEntryHandler.persistIntent` y la retoma
    /// `GroupJoinReconciler` en sus tres triggers. Se conserva el hook por sus call-sites y para no
    /// cambiar el flujo de la oferta de restauración en este commit.
    private func reEmitInviteAfterRestore() {
        Task { @MainActor in
            await GroupJoinReconciler.reconcile(trigger: .foreground)
        }
    }

    /// Routing único para presentar la siguiente pantalla del flow inicial.
    /// Si Chooser no se ha visto, presenta el flow Welcome (Hero+Chooser unificado).
    private func presentNextOnboardingScreen() {
        // Card ypit · con un cierre que espera relanzar, el cover terminal es lo único que va en pantalla. Pasa tras un
        // cambio en caliente que abortó con el contenedor vivo: se repone y este `ContentView` se monta otra vez. Seguir
        // aquí consumiría el destino que el arranque siguiente necesita (la persona aterrizaba en la portada en vez de
        // volver a crear el grupo o a la invitación) y presentaría el Welcome contra el cover (lo cazó la review).
        guard CloudSessionSignOut.shared.phase != .awaitingRelaunch else {
            onboardingRoutingDeferredForRelaunch = true
            return
        }
        #if DEBUG
        // uitest: ir directo al OnboardingView (salta Welcome Hero/Chooser) para
        // testear el flujo de onboarding aislado.
        if UITestHooks.startAtOnboarding {
            showOnboarding = true
            return
        }
        // uitest: presentar el cover de GroupInviteOnboarding directo (CKShare no
        // funciona en sim). `-uitest-join-phase` congela la fase del tracker para
        // testear cada step determinista.
        // `-uitest-invite-opening` (card z81w): «Abriendo tu invitación…» encendida justo cuando la bienvenida se va a
        // presentar, para que el techo empiece a contar con ella delante y no durante el splash.
        if UITestHooks.inviteOpening {
            InviteOpeningState.shared.begin(origin: "uitest")
        }
        if UITestHooks.startAtInviteOnboarding {
            if let phase = UITestHooks.joinPhaseOverride {
                GroupJoinIntentTracker.shared._uitestForcePhase(named: phase)
            }
            if UITestHooks.inviteBranded {
                pendingInviteMetadata = InviteLinkService.BrandedMetadata(
                    name: "Depa Miraflores", icon: "house.fill", color: "E91E63",
                    members: ["Lucía", "Ana", "Beto"], inviter: "Lucía")
            }
            showGroupInviteOnboarding = true
            return
        }
        #endif
        if needsLanguageSelection {
            showLanguageSelection = true
            return
        }
        // **Paso 4 · quedó un borrado del corpus de iCloud sin terminar.** Se vuelve a la puerta, que
        // MIDE otra vez en vez de reanudar a ciegas: si la zona ya se borró, la sonda la ve vacía y sale
        // al onboarding limpio; y si no, se le vuelve a preguntar, que es lo honesto cuando no sabemos
        // qué llegó a pasar.
        //
        // **Pero el destino pendiente gana**, y eso es una corrección de la review adversarial: quien
        // abandonó la puerta y eligió «Restaurar de iCloud» expresó su voluntad DESPUÉS, y hacer ganar al
        // arm le borraría justo lo que acaba de pedir recuperar. El arm se retira con él: la petición de
        // borrado ya no está en pie.
        if StorageModePersistence.isICloudCorpusWipeArmed() {
            if WelcomePendingDestinationStore.peek() == nil {
                welcomeFlowInitialStep = .privateICloudGate
                showWelcomeFlow = true
                return
            }
            StorageModePersistence.clearICloudCorpusWipeArm()
        }
        // R2: destino retenido por el relanzamiento del mount neutro. Va ANTES del chooser y del onboarding
        // porque es más específico que los dos: el usuario YA eligió, y lo que este arranque tiene que hacer
        // es honrar esa elección en vez de volver a preguntar (chooser) o asumir la de por defecto
        // (onboarding). Se CONSUME al leerlo — un destino que no se retira secuestra la pantalla inicial de
        // todos los arranques siguientes.
        if let pending = WelcomePendingDestinationStore.consume() {
            // Telemetría (card 4b7h): volvió a abrir Yala tras «Reabre Yala» en pleno alta y el alta sigue. Va en las ramas
            // que siguen, no aquí: con el montaje sin espejo se vuelve a pedir reabrir, y eso no es haber vuelto.
            let noteReturned = {
                if let returned = MetricsUseFeature.relaunchReturned(destination: pending) { MetricsService.used(returned) }
            }
            switch pending {
            case .privateOnboarding:
                // **Con el montaje sin espejo, el onboarding privado no corre: se pide reabrir** (ticket
                // `late-icloud-wipe-can-re-export-between-its-two-halves`). Lo deja así el borrado tardío que termina en un
                // arranque neutro (`settleAfterLateICloudWipe`). El destino se vuelve a guardar para el arranque siguiente,
                // que ya monta el espejo: el neutro de ese borrado se retiró al terminarlo, así que no hay bucle.
                if WelcomeMirrorRelaunchLogic.shouldRelaunch(
                    destination: .privateOnboarding,
                    mountedDecision: SwiftDataConfiguration.personalStoreMountedDecision) {
                    WelcomePendingDestinationStore.set(.privateOnboarding)
                    welcomeFlowInitialStep = .mirrorRelaunch
                    showWelcomeFlow = true
                } else {
                    noteReturned()
                    showOnboarding = true
                }
            case .restoreICloud:
                noteReturned()
                showWelcomeRestore = true
            case .inviteRecovery:
                showInviteRecovery = true
            case .groupsOrganizer:
                // **Mitad 2 del paso 5.** El portal nunca lo persiste (`requiresMirror(.groupsOrganizer)`
                // es `false`), pero la vuelta al neutro de la puerta de Grupos SÍ: el relanzamiento no lo
                // pidió el destino sino el borrado, y este arranque es el que lo ejecutó. Se retoma en LA
                // PUERTA y no en el alta, que es la cautela que el `default` de abajo pedía —«jamás retomar
                // una rama organizador a mitad en un proceso que no ha visto su puerta»— y que aquí se
                // respeta al pie: la puerta vuelve a medir, y en este proceso ya no hay corpus ni espejo,
                // así que abre y sigue sin que la persona toque nada de más.
                welcomeFlowInitialStep = .groupsGate(purpose: .createGroup)
                showWelcomeFlow = true
            case .groupsInvite:
                // **La invitación que devolvió el teléfono al neutro.** Mismo molde que `.groupsOrganizer`
                // y por la misma razón: el relanzamiento no lo pidió el destino sino el borrado, y este
                // arranque es el que lo ejecutó. Se retoma en LA PUERTA, que vuelve a medir — y en este
                // proceso ya no hay corpus ni espejo, así que abre y el join sigue sin que la persona
                // toque nada de más.
                //
                // El `groupID` sale del intent REPUESTO, no del destino: el destino no lleva payload, y
                // quien lo repuso es el boot-hook con la key one-shot de `GroupInviteResumeStore`. Si no
                // hay intent vivo —TTL agotado, o el token nunca llegó a guardarse— no hay puerta que
                // abrir, y el recorrido normal es la respuesta segura.
                // La MÁS RECIENTE y no la primera: `all()` ordena por `createdAt` ascendente, y la que
                // este arranque acaba de reponer es por construcción la última. Con dos invitaciones vivas
                // —posible si el wipe no llegó a correr— coger la vieja retomaría la que nadie confirmó.
                if let zone = PendingJoinStore.all().last(where: { $0.isBackendJoin })?.zoneName {
                    welcomeGroupsChooserOrigin = .chooser  // un Welcome que empieza de nuevo no hereda el origen del anterior (mgaj)
                    welcomeGroupsProvider = nil
                    welcomeShowcaseDoor = .finances
                    welcomeFlowInitialStep = .groupsGate(purpose: .acceptInvite(groupID: zone))
                } else {
                    welcomeFlowInitialStep = .chooser
                }
                showWelcomeFlow = true
            case .cloudSignInAppleKeepingICloudAside, .cloudSignInGoogleKeepingICloudAside:
                // **La entrada con Google o Apple que dejó el iCloud privado aparte** (opción B, 2026-11-10). Mismo molde
                // que `.groupsInvite`: el relanzamiento no lo pidió el destino sino el borrado, y se retoma en LA PUERTA,
                // que vuelve a medir. En este proceso ya no hay corpus, así que abre y vuelve a la entrada con el mismo
                // método; si el borrado no pudo, la puerta lo dice en vez de armarlo otra vez.
                if let provider = ICloudAsideEntryLogic.provider(resuming: pending) {
                    welcomeFlowInitialStep = .groupsGate(purpose: .enterCloudAccount(
                        provider: provider, fromExistingChooser: true))
                } else {
                    welcomeFlowInitialStep = .chooser
                }
                showWelcomeFlow = true
            case .cloudAccount, .cloudSignIn, .fullActivationPrivate, .fullActivationRestore:
                // Inalcanzables: `requiresMirror` es `false` para las dos primeras, así que el portal del
                // Welcome nunca las persiste. Si aparecen, la respuesta segura es el recorrido normal — jamás
                // saltar al cover de nube con una sesión que este proceso no ha visto.
                // Las dos de la activación (paso 8) solo las escribe un device que YA completó el onboarding
                // —solo-grupos— y las consume `resumeFullModeActivationIfPending`. Aquí solo llegarían si el
                // onboarding se vació entre medias, y entonces tampoco hay activación que retomar.
                welcomeFlowInitialStep = .chooser
                showWelcomeFlow = true
            }
            return
        }
        if !hasShownWelcomeChooser {
            welcomeGroupsChooserOrigin = .chooser  // un Welcome que empieza de nuevo no hereda el origen del anterior (mgaj)
            welcomeGroupsProvider = nil
            welcomeShowcaseDoor = .finances
            MetricsService.used(.altaBienvenida)  // embudo del alta (telemetría propia): primera pantalla
            welcomeFlowInitialStep = .hero
            showWelcomeFlow = true
        } else if WelcomeUnfinishedAccountEntry.reopensAtChooser(
            hasShownWelcomeChooser: hasShownWelcomeChooser,
            accountEntryUnfinished: WelcomeUnfinishedAccountEntry.isMarked()) {
            // Card 7e60 (Jürgen, 2026-11-06): eligió entrar en una cuenta y Yala se cerró antes de terminar. Vuelve a
            // elegir; el alta privada de abajo es solo para quien eligió «Es mi primera vez».
            welcomeFlowInitialStep = .chooser
            showWelcomeFlow = true
        } else {
            showOnboarding = true
        }
    }

    /// Extracted from body so the overlay isn't recreated on every ContentView
    /// body recompute (dataVersion changes, etc.).
    private var syncStatusBannerOverlay: some View {
        SyncStatusBannerHost {
            syncSettingsDestination = .iCloudSync
            showSyncSettingsSheet = true
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // Offset below the inline nav bar so the pill doesn't cover the title.
            .padding(.top, 48)
    }

    // A4 v3.1: `iCloudSyncWaitingView` eliminada. El fetch de iCloud ahora corre
    // invisible dentro de `WelcomeHeroView` mientras el user lee las cards animadas.
}

// MARK: - Welcome Flow Modifier

/// Encapsula el flow Welcome con Hero + Chooser unificados en un solo
/// `fullScreenCover` (sin frame "azul vacío" entre ambos). El alert
/// "Detectamos tu cuenta" vive dentro del `WelcomeFlowContainer`.
private struct WelcomeFlowModifier: ViewModifier {
    /// Lo que `onAdoptStarted` cambió, para deshacerlo si el adopt sale hacia atrás sin dejar nada (card 0f7h).
    @State private var adoptStartSnapshot: WelcomeAdoptBackOut.Snapshot?
    @Environment(\.modelContext) private var modelContext
    /// Card x5tm: «Empezar» de quien entró por la puerta de Grupos elige la pestaña de Grupos de esta ventana.
    @Environment(SceneNavigation.self) private var navigation
    @Binding var showWelcomeFlow: Bool
    @Binding var welcomeFlowInitialStep: WelcomeFlowStep
    @Binding var welcomeRestoreOrigin: WelcomeFlowStep?
    @Binding var welcomeGroupsChooserOrigin: WelcomeFlowStep
    @Binding var welcomeGroupsProvider: CloudSignInProvider?
    @Binding var welcomeShowcaseDoor: WelcomeShowcaseLogic.Door
    @Binding var showOnboarding: Bool
    @Binding var showWelcomeRestore: Bool
    @Binding var showInviteRecovery: Bool
    @Binding var showWelcomeCloudSignIn: Bool
    /// Qué hace el cover de nube: re-entrada (con su provider) o alta born-cloud (A5). Cada
    /// productor lo setea EXPLÍCITO antes de presentar — jamás se hereda el del intento anterior.
    @Binding var welcomeCloudEntry: WelcomeCloudSignInView.Entry
    /// Card gd78: el cover se abrió para retomar un traspaso que un cierre dejó a medias. Lo enciende el arranque y se
    /// apaga en cuanto el cover deja de enseñar la entrada.
    @Binding var welcomeCloudResumesAdopt: Bool
    /// **Bloque [I]** · el cover del adopt se abrió con la sesión ya firmada en la puerta de Grupos, así
    /// que arranca en el consentimiento y no en el intro. Lo repone este modifier al cerrarse el cover.
    @Binding var adoptStartsAtConsent: Bool
    /// UX 2.2 · L6-3: la entrada la abrió «¡Hola de nuevo!». Ver el `@State` de `ContentView`.
    @Binding var cloudSignInFromExistingChooser: Bool
    @Binding var prefilledOnboardingData: ICloudAccountSummary?
    @Binding var hasShownWelcomeChooser: Bool
    @Binding var hasCompletedOnboarding: Bool
    @Binding var showFreshStartWipeAlert: Bool
    /// El testigo de «había Welcome debajo» del alert de arriba: lo escribe `startFreshPrivateOnboarding` al encenderlo.
    @Binding var freshStartAlertPresentedOverWelcome: Bool
    /// G3: la rama organizador arranca aquí y la conduce `ContentView` desde su drain — este modifier solo
    /// la ENCIENDE, porque es quien tiene el callback del portal.
    @Binding var groupsOrganizerFlowActive: Bool
    /// Y23-06 · camino y proveedor de la rama del organizador (ver `ContentView.groupsOrganizerAccountOnly`).
    @Binding var groupsOrganizerAccountOnly: Bool
    @Binding var groupsOrganizerProvider: CloudSignInProvider?
    /// Paso 8 · lo enciende `onEnterGroupsOnly` cuando [I] dijo «ofrécele Yala completo»; lo consume
    /// `ContentView` al quedar montada la sesión solo-grupos.
    @Binding var offersFullActivationAfterGroupsEntry: Bool
    let hasExistingData: Bool
    /// S5 del review adversarial: el guard cross-cuenta evalúa datos locales EN el
    /// momento de la decisión (fetch vivo), no el snapshot `hasExistingData` — el
    /// mirror de iCloud puede estar re-importando en background durante el Welcome.
    let hasLocalDataNow: @MainActor @Sendable () -> Bool
    /// **Lo que el Welcome trata como datos de OTRA persona** (`ContentView.checkHasWelcomeDeviceData`): sin la marca del
    /// aviso tardío es `hasLocalDataNow`; con ella, los grupos que el aviso conservó no cuentan. Lo leen el alert de
    /// «Es mi primera vez», la pregunta del corpus del teléfono con mount neutro y la puerta del organizador. El guard
    /// cross-cuenta de la nube sigue con `hasLocalDataNow`.
    let welcomeDeviceDataNow: @MainActor @Sendable () -> Bool
    /// La misma lectura con «no se pudo leer» aparte, solo para la puerta privada (`ContentView.readWelcomeDeviceDataForTheGate`).
    let welcomeDeviceDataReading: @MainActor @Sendable () -> WelcomePrivateICloudGateLogic.DeviceDataReading
    /// ¿Son de quien está delante los grupos de este teléfono? La marca del aviso tardío, leída en el momento
    /// (`LateNoticeKeptGroupsMark.vouchesNow`). Con ella, «Es mi primera vez → privado» no es la frontera de otra persona.
    let groupsKeptForThisPersonNow: @MainActor @Sendable () -> Bool
    /// Paso 4: el borrado del corpus de iCloud, que vive en `ContentView` porque necesita el
    /// `modelContext`. Este modifier solo lo reenvía al container, y el container a la puerta.
    let performICloudCorpusWipe: @MainActor () async -> String?
    /// Y el del corpus que ya está en el TELÉFONO, con su purga del dominio de Grupos y su sello. Mismo
    /// reenvío, y separado del de arriba porque la activación de Yala completo comparte aquél y jamás
    /// debe usar éste.
    let performDeviceCorpusWipe: @MainActor () async -> String?
    let showGroupInviteOnboarding: Bool

    /// Lo último que enseñó el cover del Welcome. Lo pinta mientras baja, cuando ya no lo pide ningún flag, y decide si
    /// el respaldo de la entrada a la cuenta corre al cerrarse (`WelcomeCoverContentLogic`).
    @State private var lastWelcomeCoverContent: WelcomeCoverContentLogic.Content = .flow

    private var requestedWelcomeCoverContent: WelcomeCoverContentLogic.Content? {
        WelcomeCoverContentLogic.requested(showsFlow: showWelcomeFlow, showsCloudSignIn: showWelcomeCloudSignIn)
    }

    private var displayedWelcomeCoverContent: WelcomeCoverContentLogic.Content {
        WelcomeCoverContentLogic.displayed(
            showsFlow: showWelcomeFlow, showsCloudSignIn: showWelcomeCloudSignIn, last: lastWelcomeCoverContent)
    }

    /// El cover se presenta con cualquiera de los dos flags y nunca con la invitación de grupo delante: si llega un
    /// CKShare, el cover se cierra y `hasShownWelcomeChooser` queda `false`, así que el flow reaparece desde el Hero en
    /// el próximo arranque si la invitación se cancela. Si UIKit lo cierra por su cuenta, se apaga el flag de lo que
    /// estaba enseñando, que es lo que hacía cada uno de los dos covers de antes con el suyo.
    private var welcomeCoverIsPresented: Binding<Bool> {
        Binding(
            get: {
                WelcomeCoverContentLogic.isPresented(
                    showsFlow: showWelcomeFlow, showsCloudSignIn: showWelcomeCloudSignIn,
                    inhibited: showGroupInviteOnboarding)
            },
            set: { presented in
                guard !presented else { return }
                switch displayedWelcomeCoverContent {
                case .flow: showWelcomeFlow = false
                case .cloudSignIn: showWelcomeCloudSignIn = false
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            // **Un solo cover para los pasos del Welcome y la entrada a la cuenta** (card 4gfj, decisión A de Jürgen del
            // 2026-10-25). Eran dos covers del mismo anchor: pasar de uno a otro bajaba una pantalla entera, dejaba
            // ~0,6 s de negro y subía la otra. Ahora el degradado se queda quieto y el contenido se funde, como entre
            // los pasos del Welcome. Los dos flags siguen siendo los de siempre.
            .fullScreenCover(isPresented: welcomeCoverIsPresented, onDismiss: welcomeCoverDidDismiss) {
                welcomeCover
            }
            .onChange(of: requestedWelcomeCoverContent, initial: true) { _, now in
                noteWelcomeCoverContent(now)
            }
    }

    /// El degradado del Welcome DEBAJO de las dos pantallas: cada una pinta el suyo, y en el fundido de dos capas
    /// opacas el centro dejaría ver el fondo del cover. Con «Reducir movimiento» el fundido se queda: no desplaza nada.
    /// Desde la bienvenida 2.3 es el fondo F2 de toda la bienvenida (SPEC, «Cómo usar esta especificación»).
    private var welcomeCover: some View {
        ZStack {
            WelcomeF2Background()
                .ignoresSafeArea()
            switch displayedWelcomeCoverContent {
            case .flow:
                welcomeFlowContainer
                    .transition(.opacity)
                    .zIndex(1)
            case .cloudSignIn:
                welcomeCloudSignIn
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: WelcomeCoverContentLogic.crossfadeSeconds),
                   value: displayedWelcomeCoverContent)
        // Una pila de navegación para todos los pasos, quieta como el degradado (card feer): con una por paso, la que
        // salía desaparecía sin fundirse y la que entraba podía crecer desde la esquina con su fondo negro.
        .welcomeNavigationHost()
    }

    /// Apunta lo que enseña el cover y, si la entrada a la cuenta acaba de irse a los pasos del Welcome sin cerrarlo
    /// («Volver», «Crear otra cuenta», la entrada a solo grupos), repone lo que antes reponía su `onDismiss`.
    private func noteWelcomeCoverContent(_ now: WelcomeCoverContentLogic.Content?) {
        if WelcomeCoverContentLogic.cloudSignInLeftForFlow(last: lastWelcomeCoverContent, now: now) {
            resetCloudSignInEntry()
        }
        if let now { lastWelcomeCoverContent = now }
        if now != .cloudSignIn { welcomeCloudResumesAdopt = false }
    }

    /// El arranque-en-consent es de UNA entrada: la siguiente por el chooser es un recorrido normal y debe ver su intro.
    private func resetCloudSignInEntry() {
        adoptStartsAtConsent = false
        cloudSignInFromExistingChooser = false
    }

    /// H4 · respaldo (C2) de la entrada a la cuenta: si UIKit tumba el cover sin terminal, reabrir el chooser — jamás
    /// dejar al usuario en pantalla vacía con onboarding incompleto. Solo si lo último que enseñó fue la entrada: el
    /// cover cerrado desde los pasos del Welcome (Restaurar, la invitación, el onboarding) no tenía respaldo.
    private func welcomeCoverDidDismiss() {
        guard WelcomeCoverContentLogic.runsCloudSignInDismissFallback(last: lastWelcomeCoverContent) else { return }
        resetCloudSignInEntry()
        // Lote L07 + H2 del barrido de 2.3.1: la entrada a la cuenta se cerró en este proceso. Si la persona entra en la
        // app, el adopt del organizador terminó aquí mismo y la intención se CONSUME (Grupos con el formulario, como tras
        // un relanzamiento); si no entra, se abandonó y se retira. La caducidad de 24 h es la de siempre.
        let onboardingCompletedAtDismiss = UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)
        if GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm(
            entersApp: onboardingCompletedAtDismiss && !showOnboarding && !showWelcomeFlow && !showGroupInviteOnboarding) {
            navigation.selectedMainTab = .groups
            navigation.pendingNewGroupForm = true
        }
        // R2: `!showOnboarding` es el término nuevo. El alta born-cloud que NO relanza cierra
        // este cover y enciende el onboarding en la misma vuelta; sin este término, el respaldo
        // devolvería al usuario al chooser encima del onboarding que acaba de abrirse — dos
        // presentaciones ante el mismo anchor, que es la regla (4) de Presentaciones.
        // `!showWelcomeFlow` es el término del bloque [I], hermano del `!showOnboarding` de
        // arriba: desde el cover único `onEnterGroupsOnly` ya no lo cierra (vuelve al Welcome en el step de Grupos
        // fundiendo), pero el término sigue siendo el que impide pisar un Welcome ya pedido con `.chooser`.
        // Card c8i9: el onboarding se lee de disco. El `@Binding` de este `onDismiss` es el de cuando se presentó el cover, y
        // `onAdoptStarted` lo marca con el cover abierto (ver `WelcomeCoverContentLogic.reopensChooserAfterCloudSignIn`).
        let onboardingCompletedNow = UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)
        if WelcomeCoverContentLogic.reopensChooserAfterCloudSignIn(
            onboardingCompletedNow: onboardingCompletedNow, inviteOnboardingShown: showGroupInviteOnboarding,
            onboardingShown: showOnboarding, welcomeFlowShown: showWelcomeFlow) {
            welcomeFlowInitialStep = .chooser
            showWelcomeFlow = true
        }
    }

    /// Los pasos del Welcome (Hero, elector, sub-electores, puertas).
    private var welcomeFlowContainer: some View {
        WelcomeFlowContainer(
            initialStep: welcomeFlowInitialStep,
            onSelectBranch: { branch in
                switch branch {
                case .new:
                    hasShownWelcomeChooser = true
                    // Inalcanzable desde A4: el container desvía `.new` a su 2º nivel
                    // (`handleNewBranch`) igual que ya hacía con `.restore`. Se delega al
                    // MISMO helper que el callback nuevo — dos copias de este camino es
                    // como divergen la limpieza de residuales y el alert de wipe.
                    startFreshPrivateOnboarding()
                case .restore:
                    hasShownWelcomeChooser = true
                    WelcomeUnfinishedAccountEntry.mark()
                    showWelcomeFlow = false
                    showWelcomeRestore = true
                case .invite:
                    // **«Tengo una invitación» no marca el chooser** (card t2q8, 2026-10-20), como «Crear mi primer
                    // grupo»: el invitado todavía no ha elegido dónde viven sus datos personales. Marcado, el enlace
                    // que pega no arma el neutro duradero (`GroupInviteNeutralGateLogic.armsDurableNeutralOnEntry`)
                    // y un relanzamiento a mitad montaba el espejo del iCloud del aparato. Si abandona, el Welcome
                    // vuelve a salir en el arranque siguiente, que es lo honesto.
                    showWelcomeFlow = false
                    showInviteRecovery = true
                }
            },
            onSelectExistingOption: { option in
                // H4: sub-elección de "Ya tengo una cuenta" (o su bypass — hoy en
                // prod DARK siempre .restoreICloud = flujo restore actual intacto).
                hasShownWelcomeChooser = true
                WelcomeUnfinishedAccountEntry.mark()
                switch option {
                case .restoreICloud:
                    showWelcomeFlow = false
                    showWelcomeRestore = true
                case .cloudSignIn, .googleSignIn:
                    // E13 del recorrido del 13-nov: el acceso único de la vitrina (Y23-02), no el consentimiento en una
                    // hoja aparte ANTES de elegir la cuenta. Firma, verifica y enseña el consentimiento dentro de «¿Cargamos
                    // tus datos y entramos?» o «Vamos a crear tu cuenta»: un solo diseño y un solo momento para el aviso.
                    // El proveedor va EXPLÍCITO (jamás heredar el previo), y el origen se marca para que «Volver» regrese
                    // a «¡Hola de nuevo!».
                    welcomeCloudEntry = .unified(option == .googleSignIn ? .google : .apple)
                    cloudSignInFromExistingChooser = true
                    adoptStartsAtConsent = false
                    showWelcomeFlow = false
                    showWelcomeCloudSignIn = true
                }
            },
            onSelectPrivateAccount: {
                // A4: "Soy nuevo" → privacidad total (o su bypass, que es el recorrido de
                // producción de hoy). Byte-idéntico al `case .new` de siempre.
                hasShownWelcomeChooser = true
                startFreshPrivateOnboarding()
            },
            onSelectCloudAccount: {
                // A5: "Soy nuevo" → cuenta en la nube. El alta va por el MISMO cover que la
                // re-entrada (`Entry.bornCloud`): un cover propio sería un segundo anchor
                // presentando ante el mismo estado, y ese es el bug del sign-out de
                // 2026-07-14 (regla (4) de Presentaciones).
                //
                // **NO se llama a `startFreshPrivateOnboarding()`**, y no es un olvido: aquí
                // no se limpia nada ni se pregunta por el wipe. La limpieza de residuales y
                // el alert de datos existentes pertenecen al camino iCloud; el alta nube
                // decide el destino de los datos DESPUÉS del relanzamiento, con el
                // onboarding normal, y el corpus local lo gobierna el guard cross-cuenta si
                // el claim acaba encaminando al returning-user.
                hasShownWelcomeChooser = true
                WelcomeUnfinishedAccountEntry.mark()
                welcomeCloudEntry = .bornCloud
                cloudSignInFromExistingChooser = false
                showWelcomeFlow = false
                showWelcomeCloudSignIn = true
            },
            onSelectGroupsOrganizer: { accountOnly, provider in
                groupsOrganizerAccountOnly = accountOnly
                groupsOrganizerProvider = provider
                // G3 · la puerta ya dijo que sí (canal encendido y sin datos de otro humano): el
                // step `.groupsGate` es el único que puede llegar hasta aquí.
                //
                // **`hasShownWelcomeChooser` NO se marca, y es deliberado**: a diferencia de las
                // otras cinco salidas, esta rama todavía no ha escrito NADA —el trío va cuatro
                // pasos más allá— así que un abandono a mitad tiene que poder volver al Welcome y
                // reintentar. Marcarlo mandaría al usuario al onboarding completo, que no es el
                // camino que eligió. Es el mismo criterio con el que G2 dejó de marcarlo al tapear
                // la card de nivel 1.
                showWelcomeFlow = false
                startGroupsOrganizerBranch()
            },
            onBeaconRoutesToCloudSignIn: { provider in
                // ADR §10: el faro dice que este Apple ID YA tiene cuenta nube ⇒ lo probable es un
                // 2º device o un reinstall, y se ENCAMINA a entrar con ella. Mismo cover que la card
                // "Ya tengo cuenta", pero con su propio `Entry`: el intro dice de dónde viene y
                // ofrece «Crear otra cuenta» (paso 6). El método viene del faro y se setea EXPLÍCITO
                // (jamás heredar el del intento anterior). Aquí NO se limpian prefs residuales: no
                // es un fresh start.
                hasShownWelcomeChooser = true
                WelcomeUnfinishedAccountEntry.mark()
                welcomeCloudEntry = .beaconRouted(accountProvider: provider)
                cloudSignInFromExistingChooser = false
                showWelcomeFlow = false
                showWelcomeCloudSignIn = true
            },
            onSelectUnifiedAccess: { provider in
                // Bienvenida 2.3 (Y23-02): un botón por proveedor. La entrada firma, verifica y decide; el `Entry` va
                // EXPLÍCITO con el proveedor tocado (jamás heredar el del intento anterior), y sin consentimiento previo:
                // va dentro de «Vamos a crear tu cuenta».
                hasShownWelcomeChooser = true
                WelcomeUnfinishedAccountEntry.mark()
                welcomeCloudEntry = .unified(provider)
                cloudSignInFromExistingChooser = false
                adoptStartsAtConsent = false
                showWelcomeFlow = false
                showWelcomeCloudSignIn = true
            },
            onNeedsMirrorRelaunch: { destination in
                // R2: el destino necesita el mirror y este proceso montó neutro. Se cierra la
                // elección (el chooser no vuelve a salir) y se GUARDA a dónde iba, porque el
                // relanzamiento mata el proceso: sin esto, quien pidió restaurar reabriría la app
                // y aterrizaría en el onboarding normal con su elección perdida.
                //
                // La limpieza de residuales del camino privado corre AQUÍ y no tras el
                // relanzamiento: es la misma que hace `startFreshPrivateOnboarding` y tiene que
                // ocurrir antes de que el onboarding lea nada.
                //
                // **Lo que aquí NO se hace es preguntar por los datos, y hasta el 2026-09-13 este
                // comentario decía que no hacía falta.** Decía: «el mount neutro exige que no haya
                // archivo de store, así que en este camino no puede haber datos que confirmar».
                // Eso valía con los dos términos viejos del neutro; el tercero
                // (`groupsOnlySessionArmed`) rompió la equivalencia — una sesión solo-grupos tiene
                // archivo de store CON datos dentro (categorías sembradas, grupos, bridgeadas) y
                // monta neutro igual. El aviso se perdía entero: `proceed()` no corre en este
                // camino, así que no corría `startFreshPrivateOnboarding` ni con él el alert.
                //
                // El aviso vive ahora DELANTE, en la puerta privada
                // (`WelcomePrivateICloudGateView`, término `deviceCorpus`), que es un step del
                // mismo cover y puede pedir confirmación sin desmontar nada. Para cuando este
                // callback corre, la pregunta ya se hizo.
                hasShownWelcomeChooser = true
                // Card gd78: un destino que pide el espejo no puede quedar detrás del neutro de una entrada a medias, o el
                // relanzamiento giraría igual que con el neutro solo-grupos de abajo.
                WelcomeAdoptInFlight.clear()
                // **El anti-bucle del neutro solo-grupos** (paso 5 del rediseño), y va JUNTO a la
                // línea de arriba porque hace exactamente su mismo trabajo sobre el otro
                // predicado de mount. Este callback es el punto ÚNICO donde se decide que un
                // destino necesita el espejo (`WelcomeMirrorRelaunchLogic.shouldRelaunch`), y un
                // device solo-grupos que pide restaurar giraría para siempre sin esto: marca
                // puesta ⇒ mount neutro ⇒ «reabre Yala» ⇒ mount neutro otra vez. Es el bucle que
                // la caducidad por `hasShownWelcomeChooser` cierra para la marca hermana y que
                // ésta, al no caducar, tiene que cerrar aquí.
                StorageModePersistence.clearGroupsOnlyNeutralMount()
                // **Salvo que los grupos de este teléfono sean de quien está delante** (ticket
                // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`): tras el aviso tardío que
                // los conservó, «Soy nuevo → privado» es la misma persona, y retirarle la sesión de Grupos en el
                // arranque siguiente es el borrado que ese aviso acababa de evitar. Mismo criterio que
                // `startFreshPrivateOnboarding`.
                if destination == .privateOnboarding,
                   WelcomeKeptGroupsLogic.freshStartRetiresThePreviousPerson(
                       groupsKeptForThisPerson: groupsKeptForThisPersonNow()) {
                    OnboardingResetHelper.clearResidualPreferencesForFreshStart()
                    // **Y la sesión en la nube de la persona anterior, armada.** Este callback es
                    // la QUINTA declaración de «empiezo de cero» del shell, y la única que no pasa
                    // ni por `wipeLocalGroupsDomain` ni por `startFreshPrivateOnboarding`: con el
                    // mount neutro, «Soy nuevo → privacidad total» sale por aquí en vez de por
                    // `onSelectPrivateAccount` (`WelcomeMirrorRelaunchLogic`, `.privateOnboarding`
                    // exige espejo). Sin esto aterrizaba en el onboarding con el llavero del
                    // anterior intacto — el bug del ticket por la puerta que nadie miró. Lo cazó
                    // la review adversarial.
                    //
                    // **Solo se ARMA, sin disparar**: este camino relanza el proceso, así que lo
                    // consume el `purgeIfArmed` PRE-MOUNT del arranque siguiente, que además es el
                    // consumidor race-free. Y la línea va junto a su vecina porque las dos
                    // declaran lo mismo.
                    CloudSessionRetirement.arm(defaults: .standard)
                }
                // **Con el teléfono todavía en la nube, el onboarding privado no se encola: se deja recién instalado**
                // (opción A). Tras el relanzamiento montaría el store de la nube y correría encima, sin sesión.
                if destination == .privateOnboarding, returnCloudPhoneToFreshInstallIfNeeded() { return }
                WelcomePendingDestinationStore.set(destination)
            },
            onGroupsGateNeutralReturnArmed: { purpose in
                // **Mitad 2 del paso 5 · el borrado está ARMADO y solo falta reabrir la app.**
                //
                // El destino se persiste AQUÍ y no antes de empezar, y el orden es lo que evita un
                // daño concreto: `RelaunchNetLogic.shouldExitOnBackground` lee «hay destino
                // pendiente» como «este proceso tiene que morir al pasar a segundo plano»
                // (`YalaApp.swift`, `welcomeMirrorRelaunchArmed`). Escribirlo antes del arm haría
                // que la app se cerrara sola aunque la vuelta al neutro se hubiera bloqueado o
                // abortado. La ventana que queda —un kill entre el arm y esta línea— cuesta una
                // pantalla, no datos: el borrado corre igual y la persona aterriza en el Welcome.
                //
                // Y se persiste a donde iba. Sobrevive al borrado:
                // `welcome.pendingMirrorRelaunchDestination` no está en el barrido de
                // `DataWipeService.removeUserPreferenceKeys` (medido) y nadie la limpia en
                // producción.
                //
                // **Y qué destino se persiste lo decide el PROPÓSITO que VIENE CON el aviso**, no
                // un estado de esta vista: los dos caminos llegan a este mismo callback desde la
                // misma pantalla, y escribir siempre `.groupsOrganizer` mandaría al invitado al
                // alta de un grupo que no quiso crear.
                //
                // El sobre `{groupID, token}` ya lo escribió la PANTALLA al recibir el gesto —aquí
                // solo se comprueba—: entre el arm del borrado y este callback hay una entrega de
                // SwiftUI, y en el camino del swap in-process la jerarquía se desmonta en la misma
                // vuelta del arm, así que escribirlo aquí lo dejaba fuera de la ventana.
                //
                // Sin sobre no hay join que retomar, así que tampoco se persiste un destino que llevaría a una
                // puerta sin nada detrás: el arranque siguiente cae en el recorrido normal, que es lo honesto
                // cuando la invitación ya no está. La regla vive en `Purpose.destinationAfterNeutralReturn`, que
                // el coordinador usa también para escribirlo pegado al arm (card ypit): con el cambio en caliente
                // esta entrega puede no llegar, y aquí queda de respaldo.
                if let destination = purpose.destinationAfterNeutralReturn {
                    WelcomePendingDestinationStore.set(destination)
                } else {
                    #if DEBUG
                    print("ContentView: invite neutral return armed without a live envelope — nothing to resume")
                    #endif
                }
                // El cover del Welcome y el terminal del cierre de sesión cuelgan del MISMO body,
                // así que UIKit presenta uno solo. Cerrar éste es lo que deja presentarse al otro,
                // que es el que tiene verify loop, blocker de readiness y salida en background.
                showWelcomeFlow = false
            },
            onGroupsGateCloudAccountProceed: { provider, fromExistingChooser in
                // La puerta de la entrada con otra cuenta abrió: el teléfono ya no tiene datos que dejar aparte. Se vuelve a
                // la entrada a la cuenta como desde «¡Hola de nuevo!», porque la sesión no sobrevivió al borrado y la
                // persona tiene que volver a firmar. Desde el E13 del recorrido del 13-nov, por el acceso único: firma y
                // el consentimiento va dentro de la hoja que sigue, no en una hoja aparte antes.
                welcomeCloudEntry = .unified(provider)  // EXPLÍCITO (jamás heredar el previo)
                cloudSignInFromExistingChooser = fromExistingChooser
                adoptStartsAtConsent = false
                showWelcomeFlow = false
                showWelcomeCloudSignIn = true
            },
            onGroupsGateInviteProceed: { zone in
                // La puerta del invitado abrió: este dispositivo ya no cruza datos de nadie. Se
                // cierra el Welcome y se RETOMA el join donde estaba — `continueFlow` re-lee el
                // intent persistido y re-evalúa el paso con condiciones vivas, así que no hace
                // falta recordar en cuál se quedó.
                //
                // **El cover NO se cierra si no hay nada que continuar**, y esa comprobación es la
                // misma que `continueFlow` hace por dentro antes de volverse sin hacer nada. El
                // intent puede haber muerto entre el submit y este tap (el pull baja el member y el
                // reconciler lo limpia), y con el onboarding sin completar debajo de este cover no
                // hay shell ninguna: cerrarlo dejaba a la persona ante un fondo vacío, sin un solo
                // control, hasta matar la app.
                guard PendingJoinStore.entry(zoneName: zone) != nil else {
                    welcomeFlowInitialStep = .groupsChooser
                    return
                }
                showWelcomeFlow = false
                Task { @MainActor in
                    await GroupBackendInviteEntryHandler.continueFlow(zoneName: zone)
                }
            },
            hasLocalDataNow: hasLocalDataNow,
            welcomeDeviceDataNow: welcomeDeviceDataNow,
            welcomeDeviceDataReading: welcomeDeviceDataReading,
            // Paso 4: el borrado vive aquí porque necesita el `modelContext`. La puerta solo
            // decide y enseña.
            //
            // **Sin scope a propósito: esto es un REENVÍO, no una llamada al borrador.** El
            // `performICloudCorpusWipe` que se lee aquí es el closure que `WelcomeFlowModifier`
            // recibió, y quien eligió `.handover` fue el envoltorio que se lo pasó. Ponerle un
            // scope aquí sería darle a este reenvío el derecho a contradecir al de arriba.
            performICloudCorpusWipe: { await performICloudCorpusWipe() },
            performDeviceCorpusWipe: { await performDeviceCorpusWipe() },
            onRestoreOrigin: { welcomeRestoreOrigin = $0 },
            groupsChooserOrigin: welcomeGroupsChooserOrigin,
            onGroupsChooserOrigin: { welcomeGroupsChooserOrigin = $0 },
            groupsProvider: welcomeGroupsProvider,
            onGroupsProvider: { welcomeGroupsProvider = $0 },
            showcaseDoor: welcomeShowcaseDoor,
            onShowcaseDoor: { welcomeShowcaseDoor = $0 }
        )
        .environment(SessionState.shared)
    }

    /// H4: re-entrada a una cuenta del Modo Nube (SIWA → exists → adopt), el alta born-cloud y la entrada a la que
    /// encamina el faro.
    private var welcomeCloudSignIn: some View {
        WelcomeCloudSignInView(
            entry: welcomeCloudEntry,
            resumesAdopt: welcomeCloudResumesAdopt,
            startsAtConsent: adoptStartsAtConsent,
            cancelConsentGoesBack: cloudSignInFromExistingChooser,
            deviceStateNow: {
                // Se compone AQUÍ y se evalúa en el momento de la decisión: el mirror puede
                // asentar entre que se monta la pantalla y que la persona firma, y esta vista es
                // alcanzable desde la puerta de Grupos con el onboarding ya completado.
                CloudIdentityRoutingLogic.deviceState(
                    hasCompletedOnboarding: hasCompletedOnboarding,
                    storageMode: StorageModePersistence.read(),
                    hasPrivateSession: PrivateSessionMark.hasPrivateSession())
            },
            // Re-envuelto y no reenviado: fuera del closure del cover, pasar la property directa avisa (`may introduce
            // data races`). Mismo remedio que `performICloudCorpusWipe` en el contenedor.
            hasLocalDataNow: { hasLocalDataNow() },
            onAdoptStarted: {
                // La foto es la de ANTES del primer intento: un «Reintentar» vuelve a pasar por aquí con todo ya marcado.
                // Tras un cierre, la foto buena es la que guardó la marca: recapturarla ahora tomaría lo que `onAdoptStarted` ya
                // marcó (review adversarial).
                if adoptStartSnapshot == nil, let durable = WelcomeAdoptInFlight.snapshot() {
                    adoptStartSnapshot = durable
                }
                if adoptStartSnapshot == nil {
                    adoptStartSnapshot = WelcomeAdoptBackOut.Snapshot.capture(
                        hasCompletedOnboarding: hasCompletedOnboarding,
                        hasPrivateSession: SessionState.shared.hasPrivateSession)
                }
                // Card gd78: la entrada queda apuntada en disco, con la misma foto, ANTES de marcar nada. Si Yala se cierra
                // antes de escribir el par, el arranque sigue sin espejo y vuelve a esta pantalla (`WelcomeAdoptInFlight`).
                if let snapshot = adoptStartSnapshot {
                    WelcomeAdoptInFlight.arm(snapshot: snapshot, provider: welcomeCloudEntry.signInProvider)
                }
                // TEMPRANO (antes de conducir la máquina): cierra el hazard
                // kill-mid-adopt → el seed del onboarding jamás corre sobre una
                // cuenta existente; un kill aterriza en MainTab con la card de
                // Almacenamiento reflejando el estado real del adopt.
                // Eje 1: adoptar una cuenta existente trae su vida personal a este dispositivo.
                SessionState.shared.hasPrivateSession = true
                completeOnboardingAsRestoreSkip()
                hasCompletedOnboarding = true
                // Adoptar es elegir: el neutro que armó un enlace de invitación no puede sobrevivir a la nube.
                StorageModePersistence.retireNeutralMountOnChoice()
                // El guard cross-cuenta ya contó: el canal de Grupos puede bajar los de esta cuenta (ticket
                // `complete-account-invite-adopt-can-pull-groups-before-the-guard`).
                CompleteAccountAdoptPending.clear()
                // Y nadie más lo arranca: la pestaña de Grupos pudo aparecer con el candado puesto y quedarse sin contexto, y
                // con ella «tirar para refrescar» y los avisos push no hacían nada hasta el siguiente primer plano (review
                // adversarial). Idempotente: con el loop vivo solo lo despierta.
                GroupsSyncClient.shared.startIfEligible(context: modelContext, trigger: "adopt-started")
            },
            onFinishedToApp: {
                adoptStartSnapshot = nil
                // Solo con el par escrito: «Continuar a la app» desde la espera del líder sale sin él, y la marca tiene que
                // seguir sosteniendo el neutro hasta que el traspaso aterrice (review adversarial).
                WelcomeAdoptInFlight.settle(persistedMode: StorageModePersistence.read(),
                                            mirrorOffArmed: StorageModePersistence.isMirrorOffArmed())
                // Card x5tm: quien entró por «Entra aquí» de Grupos aterriza en Grupos, no en el Panel.
                if WelcomeGroupsDoorLanding.consume() { navigation.selectMainTab(.groups) }
                // Card c8i9 (barrido del 14-nov): las páginas montadas bajo la bienvenida calcularon ANTES de entrar en la
                // cuenta, en iCloud y vacías, y cerrar el cover no las vuelve a cargar. Sin esto el Panel se quedaba en S/ 0 y
                // «Crea tu primera cuenta» hasta que llegaba el primer tirón; con esto recalcula ya en la nube y, si la cuenta
                // aún no bajó, enseña su esqueleto (`PanelAccountDataWait`).
                // Barrido final de 2.3 (16-nov): al tocar «Empezar» pueden haber llegado ya algunas cuentas y ningún movimiento.
                // La espera del Panel arranca también así (`AccountEntryPanelWait`), no solo con el teléfono sin cuentas.
                AccountEntryPanelWait.arm()
                SessionState.shared.incrementDataVersion()
                showWelcomeCloudSignIn = false
            },
            onBornCloudCompleted: {
                // R2: el alta terminó sin relanzamiento (mount neutro). Se cierra el cover y se
                // presenta el onboarding NORMAL — que es exactamente lo que el usuario habría visto
                // tras reabrir la app. `hasShownWelcomeChooser` ya quedó `true` al elegir la card
                // nube, así que no hay chooser al que volver.
                //
                // **Sigue siendo SOLO del alta, y conviene saber por qué** (2026-09-07): la
                // re-entrada terminó teniendo su propia fase (`.reentryReady`) y sale por
                // `onFinishedToApp`. Mandarla aquí habría deshecho el `onAdoptStarted` de cuatro
                // líneas más arriba —que marca `hasCompletedOnboarding` para que el seed no corra
                // sobre una cuenta existente— y con el motor ya arrancado en sesión, la cuenta
                // duplicada y las categorías sembradas habrían SUBIDO al backend.
                //
                // `hasCompletedOnboarding` NO se marca aquí: el onboarding es real y lo marca él.
                // Por eso `showOnboarding` se enciende EXPLÍCITAMENTE en vez de dejar que el
                // `onDismiss` decida — su rama de respaldo devuelve al chooser.
                adoptStartSnapshot = nil
                WelcomeAdoptInFlight.clear()
                showWelcomeCloudSignIn = false
                showOnboarding = true
            },
            onEnterGroupsOnly: { offersFullActivation, sessionOpenedHere in
                // Paso 8 · la oferta viaja hasta que la sesión solo-grupos quede montada.
                offersFullActivationAfterGroupsEntry = offersFullActivation
                // **Bloque [I]** · el backend dijo que esta cuenta solo lleva grupos, así que no
                // se adopta nada: el recorrido pasa a la mini-app de Grupos con la sesión VIVA.
                //
                // **Va a la PUERTA de Grupos del Welcome, no a la cadena directamente**, y esa es
                // la corrección de dos defectos que las lentes adversariales cazaron:
                //
                // 1. `startGroupsOrganizerBranch()` se salta `GroupsOrganizerGateLogic`, que es
                //    quien comprueba el canal, el espejo del mount y —lo que más pesa— los DATOS
                //    AJENOS. Por ahí un device con el corpus de otra persona llegaba al alta, y
                //    su final da de alta una sesión solo-grupos encima del corpus del dueño.
                // 2. El `onDismiss` de respaldo de este cover se dispara igual —en el Welcome
                //    `hasCompletedOnboarding` es `false` por construcción, así que el término que
                //    salva a sus hermanos no puede salvar a este— y reabría el chooser encima,
                //    dejando la cadena de Grupos retenida por el blocker `welcomeFlow`. Encender
                //    aquí el flujo del Welcome en su step lo hace explícito, y el respaldo ya no
                //    actúa (su guard mira `showWelcomeFlow`).
                //
                // Lo que NO se hace aquí, y no por olvido: escribir el trío de solo-grupos. Lo
                // escribe el formulario del primer grupo (L12-12) al final de su cadena, que es quien tiene
                // permiso.
                // **El desarme del boot-wipe de grupos, que este camino se saltaba.** Lo medido:
                // «Salir de Yala en este dispositivo» arma `groupsOnlyWipeArmed` y reabre el
                // Welcome SIN relanzar, así que la persona puede volver a entrar por aquí y
                // recuperar sus grupos… hasta el siguiente arranque en frío, que los borra. El
                // único desarme de re-entrada vivía en el closure del sheet de `GroupsSignInView`,
                // y por este camino ese sheet no se presenta (con la sesión viva, `GroupsGateLogic`
                // no pide sign-in). Los otros efectos de ese closure sí se auto-curan: el latch de
                // historial y el arranque del canal los repone el `onAppear` del tab, y el consent
                // baja en el boot siguiente.
                StorageModePersistence.clearGroupsOnlyWipeArm()
                GroupsSignOutBannerMarker.clear()
                // Los grupos que el canal baje desde aquí son de quien acaba de entrar: si deja el alta a
                // medias y vuelve a «Es mi primera vez → privado», la puerta no los trata como de otra persona
                // (ticket `groups-entry-left-half-done-reaches-the-private-gate-with-group-rows`). Solo con la
                // sesión abierta en este intento: una del llavero puede ser de la persona anterior.
                if sessionOpenedHere {
                    LateNoticeKeptGroupsMark.recordAtGroupsEntryIfNoGroupsYet(context: modelContext)
                }
                adoptStartSnapshot = nil
                WelcomeAdoptInFlight.clear()
                welcomeFlowInitialStep = .groupsGate(purpose: .createGroup)
                showWelcomeFlow = true
                showWelcomeCloudSignIn = false
            },
            onLeaveICloudAside: { provider in
                // **Opción B (2026-11-10)** · la entrada encontró el corpus del iCloud privado con copia en iCloud. Se deja
                // ahí, sin tocar, por la vuelta al neutro de la puerta del Welcome, y tras reabrir se vuelve a esta entrada
                // con el mismo método. Mismo trío y orden que `onEnterGroupsOnly`: el `onDismiss` de este cover mira
                // `showWelcomeFlow` y, ya encendido, no pisa el step.
                welcomeFlowInitialStep = .groupsGate(purpose: .enterCloudAccount(
                    provider: provider, fromExistingChooser: cloudSignInFromExistingChooser))
                showWelcomeFlow = true
                showWelcomeCloudSignIn = false
            },
            onCreateAnotherAccount: {
                // **Paso 6 · el faro solo encamina.** Desde la entrada a la que llevó el faro, la
                // persona pide crear otra cuenta: vuelve a «Elige dónde quieres guardar tus datos»
                // ENTERO —las cards que diga `visibleNewOptions`, privado incluido— y NO al chooser
                // de nivel 1, donde «Soy nuevo» la volvería a encaminar. Decisión de Jürgen del
                // 2026-09-09: ni se preselecciona ni se recorta nada.
                //
                // Mismo trío que `onBack`, en el mismo orden: el `onDismiss` de este cover mira
                // `showWelcomeFlow` y, ya encendido, no pisa el step con `.chooser`.
                //
                // **Y la persona vuelve a estar ELIGIENDO**, así que `hasShownWelcomeChooser` vuelve a
                // `false`: es el estado de quien llega a esa pantalla por el recorrido normal. Con el
                // `true` que dejó el faro al encaminar, un cierre de la app aquí abriría el onboarding
                // privado directo —sin elegir y sin la comprobación de iCloud del paso 4— y el arranque
                // siguiente ya no montaría neutro. Mismo gesto que `onCancelFromStep1`.
                // Sale del cover como `onBack`: lo que marcó un adopt sin huella vuelve a como estaba (card 0f7h).
                restoreStateIfAdoptLeftNoTrace()
                hasShownWelcomeChooser = false
                showWelcomeCloudSignIn = false
                welcomeFlowInitialStep = .newChooser
                showWelcomeFlow = true
            },
            onBack: {
                restoreStateIfAdoptLeftNoTrace()
                showWelcomeCloudSignIn = false
                // **Card z5dd · la persona vuelve a estar ELIGIENDO**, así que el chooser deja de constar como visto. Las
                // tres entradas a este cover lo marcan al ENCAMINAR (`onSelectExistingOption`, `onSelectCloudAccount`,
                // `onBeaconRoutesToCloudSignIn`), antes de firmar nada; volver sin bajarlo dejaba un cierre de la app aquí
                // abriendo el onboarding privado directo —sin Welcome y sin la comprobación de iCloud del paso 4— y el
                // montaje del arranque siguiente con el espejo. Mismo gesto que `onCreateAnotherAccount` y
                // `onCancelFromStep1`. Al volver a elegir, la entrada lo marca otra vez.
                hasShownWelcomeChooser = false
                // UX 2.2 · L6-3: la re-entrada vuelve a «¡Hola de nuevo!», que es de donde salió (también al
                // cancelar el consentimiento, que ahora es su primera pantalla). El alta y el faro, al chooser.
                if cloudSignInFromExistingChooser {
                    welcomeFlowInitialStep = WelcomeBackStepLogic.existingBranchOrigin(
                        options: WelcomeFlowContainer.liveVisibleExistingOptions)
                } else {
                    welcomeFlowInitialStep = .chooser
                }
                showWelcomeFlow = true
            }
        )
    }

    /// **Card 0f7h** (decisión A de Jürgen): salir hacia atrás de un adopt que no trajo ni subió nada (cancelado, o tras su techo) devuelve el
    /// onboarding, la sesión privada y el montaje neutro a como estaban antes de `onAdoptStarted`. Sin esto, cerrar Yala
    /// en la bienvenida tras cancelar saltaba la bienvenida en el arranque siguiente y montaba el espejo de iCloud.
    /// Con el journal sin probar que no quedó nada, no se toca: `onAdoptStarted` existe para que un kill a mitad del
    /// adopt aterrice en la app (`WelcomeAdoptBackOut.leftNoTrace`).
    private func restoreStateIfAdoptLeftNoTrace() {
        // Card gd78: tras un cierre a mitad la foto del `@State` ya no existe; la guardó `WelcomeAdoptInFlight`.
        guard let snapshot = adoptStartSnapshot ?? WelcomeAdoptInFlight.snapshot() else { return }
        adoptStartSnapshot = nil
        guard let controller = CloudMigrationController.shared else { return }
        controller.refresh()
        // Card gd78 (review adversarial): si el traspaso ya SALIÓ, la marca se retira aunque no conste que no dejó nada. Si
        // se quedara, el teléfono montaría neutro para siempre y cada arranque volvería a reclamar la cuenta que la persona
        // dejó. Lo que no se puede deshacer se queda como antes del arreglo: la app, con su tarjeta de Almacenamiento.
        if WelcomeStaleMigrationCancel.landed(journaledPhase: controller.journaledPhase,
                                              adoptEffectJournaled: controller.adoptEffectJournaled,
                                              journalUnreadable: controller.isJournalUnreadable) {
            WelcomeAdoptInFlight.clear()
        }
        guard WelcomeAdoptBackOut.leftNoTrace(
            journaledPhase: controller.journaledPhase,
            adoptEffectJournaled: controller.adoptEffectJournaled,
            journalUnreadable: controller.isJournalUnreadable,
            adoptClaimExit: controller.adoptClaimExit,
            hasLocalData: hasLocalDataNow()) else { return }
        WelcomeAdoptInFlight.clear()
        snapshot.restoreNeutralMount()
        if !snapshot.hasCompletedOnboarding {
            hasCompletedOnboarding = false
        }
        if !snapshot.hasPrivateSession {
            SessionState.shared.hasPrivateSession = false
        }
    }

    /// G3 · arranca la rama organizador. **No presenta nada directamente**: submitea el avance al router
    /// para que el primer sheet espere a que el cover del Welcome termine de irse (el gate ve
    /// `showWelcomeFlow` y no drena hasta que baja). Presentarlo a pelo en esta misma vuelta es la carrera
    /// clásica de dos presentaciones sobre el mismo anchor.
    private func startGroupsOrganizerBranch() {
        groupsOrganizerFlowActive = true
        RouterEntryGate.shared.submit(.presentGroupsOrganizerStep)
    }

    /// "Soy nuevo → privacidad total": el camino de siempre, extraído a un helper para que el
    /// callback de A4 y la rama `.new` histórica no puedan divergir.
    private func startFreshPrivateOnboarding() {
        // Card 7e60: eligió el alta privada; si Yala se cierra ahora, reabrir sigue en su Paso 1.
        WelcomeUnfinishedAccountEntry.clear()
        // Segunda barrera vs data residual: el alert "Detectamos tu cuenta" del Hero cubre
        // el caso iCloud-con-data, pero falla en (1) sim sin iCloud, (2) timeout del fetch,
        // (3) CloudKit mirror sync que llega post-Hero. Si hay data al momento del tap,
        // pedir confirmation explícito antes de wipe.
        //
        // **El fetch VIVO y no el snapshot `hasExistingData`** (review adversarial, 2026-09-14). Es el
        // mismo motivo que el docblock de `hasLocalDataNow` lleva escrito desde el review S5 —«el mirror
        // de iCloud puede estar re-importando en background durante el Welcome»— y ahora además hay un
        // camino donde el snapshot está garantizado stale: la puerta de iCloud borra el corpus y sale sin
        // relanzar (el mount ya espeja), así que este modifier sigue con el `let` que capturó el `body`
        // ANTES del borrado. Con él, a quien acababa de confirmar el borrado dos veces le salía un tercer
        // alert pidiéndole borrar lo que ya no existía — y su «Cancelar» lo dejaba plantado en el Welcome.
        //
        // **Y lo que pregunta es por datos de OTRA persona** (ticket
        // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`, decisión A de Jürgen): los grupos que
        // el aviso tardío acaba de conservar son de quien cancela el onboarding y vuelve aquí, y contarlos le ofrecía el
        // borrado del handover —grupos, sesión y sello— con el copy de «aquí empieza otro usuario».
        let groupsKeptForThisPerson = groupsKeptForThisPersonNow()
        if welcomeDeviceDataNow() {
            // **El testigo ANTES de encender el alert**: presentarlo desmonta el cover del Welcome y baja
            // `showWelcomeFlow`, así que es ahora o nunca. Lo lee la ruta de «Borrar todo y continuar» con cambios de
            // grupos pendientes: con el Welcome debajo sigue en la puerta privada aunque el onboarding esté completo,
            // que es lo que deja cualquier salida de un adopt (`FreshStartAlertRoutingLogic`).
            freshStartAlertPresentedOverWelcome = showWelcomeFlow
            showFreshStartWipeAlert = true
            // welcomeFlow sigue visible hasta resolver el alert
        } else {
            // La limpieza de prefs residuales del KV-Store del Apple ID (userName, currency —
            // sobreviven al uninstall) va DENTRO de las ramas que de verdad proceden: aquí, y en
            // el botón destructivo del alert. Corrió durante meses ANTES de este `if`, así que
            // «Cancelar» no la deshacía y el usuario perdía su nombre y su divisa por preguntar.
            // Y el efecto era DIFERIDO —`AppPreferences.loadFromDefaults()` solo corre en el
            // `init` y descarta los vacíos— así que lo percibía un arranque en frío después.
            // Se limpia cuando se BORRA, no cuando se pregunta.
            //
            // **Las cuatro limpiezas de la persona anterior, y no con los grupos que conservó el aviso tardío** (ticket
            // `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`): ahí quien está delante ES esa
            // persona, y retirarle la sesión de Grupos, su asociación y su nombre y divisa es el handover que la decisión A
            // de Jürgen le quitó a este camino. Vuelve al onboarding como el aviso la dejó.
            if WelcomeKeptGroupsLogic.freshStartRetiresThePreviousPerson(
                groupsKeptForThisPerson: groupsKeptForThisPerson) {
                OnboardingResetHelper.clearResidualPreferencesForFreshStart()
                // UX 2.2 · L12-4: el consentimiento de Grupos que la persona anterior aceptó sin iniciar sesión no lleva
                // sello: sin retirarlo aquí, se le atribuiría a quien entre después.
                GroupsConsentState.removeUnsealedSnapshot(in: .standard)
                // **Y la sesión en la nube se retira también por aquí.** Esta rama es la que declara «soy
                // nuevo» cuando no hay NADA que borrar, así que no pasa por `wipeLocalGroupsDomain` y hasta
                // el 2026-09-17 se iba al onboarding con la sesión de la persona anterior intacta — el
                // camino que este ticket mide como reinstalación sin sello.
                //
                // **Solo el retiro, no el sello ni la purga del dominio de Grupos**, y la asimetría es
                // deliberada: aquí no hay grupos que purgar (sin la marca, `welcomeDeviceDataNow()` los cuenta y dijo que no),
                // y el sello es irreversible en este teléfono — se lo comería quien reinstala su PROPIA app
                // y dice «soy nuevo», quitándole la asociación de Grupos de su Apple ID para siempre.
                CloudSessionRetirement.retireForHandover()
                // Y lo que este teléfono RECORDABA de esa cuenta, que sobrevive al store vacío porque no son
                // filas: el espejo local de la asociación le enseñaría a la persona nueva **el correo del
                // anterior** en la fila de Ajustes, y el latch de «aquí hubo sesión de Grupos» le diría
                // «vuelve a tu cuenta» en un empty state que no es suyo. Mismo par y mismo motivo que borra
                // `SwiftDataConfiguration.performSignOutWipeIfArmed` cuando el cierre se lleva los grupos.
                // La copia del iCloud-KV NO se toca: es del Apple ID, y es el camino de vuelta de quien
                // reinstala lo suyo.
                UserDefaults.standard.removeObject(forKey: GroupsAccountAssociation.localKey)
                UserDefaults.standard.removeObject(forKey: GroupsSessionHistoryMarker.key)
            }
            // **Y un borrado a medias de la puerta del Welcome deja de estarlo** (ticket
            // `private-gate-leave-after-a-halfway-wipe-forgets-the-zone`). La marca dice «iCloud vacío y lo del teléfono
            // no», y aquí se acaba de medir el teléfono vacío. Con el espejo puesto, la puerta no mide el teléfono y su
            // `.proceed` llega aquí sin retirarla; sin esta línea, tras el onboarding nuevo el arranque ofrecería
            // «Terminar de borrar» sobre el corpus recién creado.
            StorageModePersistence.clearICloudCorpusWipeLeftHalfway()
            // **Con el teléfono todavía en la nube, no se abre el onboarding: se deja recién instalado** (opción A).
            guard !returnCloudPhoneToFreshInstallIfNeeded() else { return }
            showWelcomeFlow = false
            showOnboarding = true
        }
    }

    /// **«Empezar de cero» en un teléfono que sigue en modo nube lo deja como recién instalado** (ticket
    /// `adopt-over-a-device-already-in-cloud-mode-has-no-exit`, opción A de Jürgen del 13-nov). Lo llaman las salidas del
    /// Welcome que, tras el borrado de «Empezar de cero», iban a abrir el onboarding privado: este cuerpo, el destino
    /// `.privateOnboarding` del relanzamiento del espejo y el alert de datos existentes (`ShellDataAlertsModifier`, con la
    /// misma regla). Con el modo en `.cloud`, ese onboarding corría sobre el store de la nube sin sesión y dejaba armado el
    /// adopt sin salida (`AdoptOverCloudGuardLogic`).
    ///
    /// Cierra el cover del Welcome para que se presente el del cierre si hace falta reabrir: los dos cuelgan del mismo body
    /// y UIKit presenta uno solo. Con el cambio en caliente, la jerarquía se remonta y aterriza en el Welcome.
    ///
    /// - Returns: `true` si tomó el relevo; el llamador no abre nada más.
    private func returnCloudPhoneToFreshInstallIfNeeded() -> Bool {
        guard AdoptOverCloudGuardLogic.freshStartReturnsToFreshInstall(
            persistedMode: StorageModePersistence.read()) else { return false }
        // Armado AQUÍ, síncrono, antes de cerrar nada: con el coordinador ocupado no se toca el Welcome.
        guard CloudSessionSignOut.shared.armReturnToFreshInstallAfterWelcomeFreshStart() else { return false }
        showWelcomeFlow = false
        Task { await CloudSessionSignOut.shared.finishReturnToFreshInstallAfterWelcomeFreshStart() }
        return true
    }
}

// MARK: - Sign-out relaunch net (H4, C1 del review adversarial + fix carrera 2026-07-14)

/// DUEÑO ÚNICO del cover terminal del cierre de sesión `.cloud`/secundario (`awaitingRelaunch`
/// = wipe de boot ARMADO). ProfileView ya NO presenta (ante la fase solo cierra su sheet):
/// dos anchors ante el mismo observable eran una carrera de reconciliación — UIKit no
/// presenta dos veces y tumbaba AMBAS cadenas dejando el flag en `true` sin onDismiss
/// (red muerta, app usable con el wipe armado; bug device 2026-07-14).
///
/// Verificación de presentación EFECTIVA: el flag NO prueba nada — solo el `onAppear` del
/// contenido real (`coverDidAppear`) confirma que UIKit presentó. El primer intento puede
/// caer con la sheet de Profile aún cerrándose → el verify loop reintenta (toggle
/// false→true, cadencias en `RelaunchNetLogic`) hasta `satisfied` o el cap del ciclo.
/// `signOutRelaunch` es además blocker de la matriz por CONDICIÓN VIVA (la fase, no este
/// flag) — el router queda contenido desde la transición aunque el cover tarde en llegar.
private struct SignOutRelaunchNetModifier: ViewModifier {
    @Binding var showRelaunchCover: Bool

    /// true SOLO cuando el onAppear del contenido real disparó (única prueba de presentación).
    @State private var coverDidAppear = false
    @State private var verifyTask: Task<Void, Never>?
    @Environment(\.scenePhase) private var scenePhase

    private var phase: CloudSessionSignOut.Phase { CloudSessionSignOut.shared.phase }

    func body(content: Content) -> some View {
        content
            .onAppear {
                if phase == .awaitingRelaunch { arm() }
            }
            .onChange(of: phase) { _, newPhase in
                if newPhase == .awaitingRelaunch { arm() }
                // Card ypit · de `.awaitingRelaunch` solo se vuelve a reposo cuando el cierre se consumó en caliente
                // (`PersonalContainerSwap`): ya no hay nada que reabrir, y un cover terminal que se quedara puesto
                // bloquearía la matriz y la app entera (lo cazó la review: este modificador solo sabía armarse).
                if newPhase == .idle { standDown() }
            }
            // Barrido del 14-nov (card p9q0): mientras el cambio en caliente está en vuelo no se arma (ver `arm()`). Si termina
            // sin consumarse —el montaje lleva espejo o el almacén no se soltó—, la fase sigue en `.awaitingRelaunch` y la
            // pantalla de reabrir se arma aquí, en el árbol que quedó.
            .onChange(of: CloudSessionSignOut.shared.inPlaceSwapInFlight) { _, inFlight in
                if !inFlight && phase == .awaitingRelaunch { arm() }
            }
            // Ciclo FRESCO al volver a foreground con la condición armada y sin cover
            // (el cap de intentos es por-ciclo, no de por vida).
            .onChange(of: scenePhase) { _, newScene in
                if newScene == .active && phase == .awaitingRelaunch && !coverDidAppear { arm() }
            }
            .fullScreenCover(
                isPresented: $showRelaunchCover,
                onDismiss: {
                    // Terminal: si UIKit lo tumbara, re-presentar (regla toolbar-muerta).
                    coverDidAppear = false
                    if CloudSessionSignOut.shared.phase == .awaitingRelaunch { arm() }
                }
            ) {
                SignOutRelaunchView()
                    .onAppear {
                        // Presentación REAL confirmada (dispara al inicio de la animación;
                        // idempotente ante doble onAppear). Jamás se toggla un cover vivo.
                        coverDidAppear = true
                        verifyTask?.cancel()
                        verifyTask = nil
                    }
            }
    }

    private func arm() {
        // Con el remonte en caliente en curso, la fase sigue en `.awaitingRelaunch` unos segundos (el re-bootstrap) y el
        // `ContentView` nuevo la ve al aparecer: no se arma, porque al terminar el cierre vuelve a `.idle` sin reabrir.
        guard !PersonalContainerSwap.inPlaceRemountInFlight else { return }
        // Barrido del 14-nov (card p9q0), medido en el iPhone 14: el cierre pone la fase en `.awaitingRelaunch` y ENSEGUIDA
        // intenta el cambio en caliente. Armado aquí, el cover se presentaba desde el árbol viejo, el cambio desmontaba ese
        // árbol y UIKit dejaba el cover huérfano encima del Welcome nuevo: «Ya casi está · Vuelve a abrir Yala» con la
        // sesión ya cerrada en caliente («CloudSignOut swap COMPLETED» en la consola). Mientras el cambio está en vuelo lo
        // tapa la pantalla de progreso del cierre; si no se consuma, lo arma el `onChange` del testigo.
        guard !CloudSessionSignOut.shared.inPlaceSwapInFlight else { return }
        showRelaunchCover = true
        // Cancel-before-start: un solo verify loop vivo — dos loops togglando el mismo
        // binding reproducirían la carrera que este fix mata.
        verifyTask?.cancel()
        verifyTask = runRelaunchNetVerifyLoop(
            net: "signout",
            armed: { CloudSessionSignOut.shared.phase == .awaitingRelaunch },
            coverDidAppear: { coverDidAppear },
            setCover: { showRelaunchCover = $0 }
        )
    }

    /// Retira el cover terminal y su red. Solo cuando el cierre ya no espera relanzamiento.
    private func standDown() {
        verifyTask?.cancel()
        verifyTask = nil
        showRelaunchCover = false
    }
}

// MARK: - Force-update net (min-version, molde SignOutRelaunchNetModifier)

/// DUEÑO ÚNICO del cover TERMINAL del forzado de actualización (min-version). Presenta
/// `ForceUpdateView` mientras `ForceUpdateGate.shared.isUpdateRequired`; si UIKit lo tumbara con el
/// forzado aún vigente, re-presenta (regla toolbar-muerta) vía el verify loop compartido.
/// `forceUpdate` es además el blocker de MÁXIMA severidad de la matriz por CONDICIÓN VIVA (el gate,
/// no este @State).
///
/// Coexistencia con los otros 2 net-modifiers terminales (signout/secondary): son PRÁCTICAMENTE
/// DISJUNTOS — el forzado se determina en boot/foreground ANTES de que exista flujo de sign-out (la
/// UI ya está bloqueada) y es el blocker más alto. No se añade guard cruzado (mismo precedente que
/// signout+secondary, que ya coexisten sin él porque no co-arman). DARK en prod (el gate es false).
private struct ForceUpdateNetModifier: ViewModifier {
    @Binding var showCover: Bool

    @State private var coverDidAppear = false
    @State private var verifyTask: Task<Void, Never>?
    @Environment(\.scenePhase) private var scenePhase

    private var isRequired: Bool { ForceUpdateGate.shared.isUpdateRequired }

    func body(content: Content) -> some View {
        content
            .onAppear {
                if isRequired { arm() }
            }
            .onChange(of: isRequired) { _, required in
                if required { arm() }
            }
            // Ciclo FRESCO al volver a foreground con el forzado vigente y sin cover (cap por-ciclo).
            .onChange(of: scenePhase) { _, newScene in
                if newScene == .active && isRequired && !coverDidAppear { arm() }
            }
            .fullScreenCover(
                isPresented: $showCover,
                onDismiss: {
                    // Terminal: si UIKit lo tumbara con el forzado aún vigente, re-presentar.
                    coverDidAppear = false
                    if ForceUpdateGate.shared.isUpdateRequired { arm() }
                }
            ) {
                ForceUpdateView()
                    .onAppear {
                        // Presentación REAL confirmada (idempotente). Jamás togglar un cover vivo.
                        coverDidAppear = true
                        verifyTask?.cancel()
                        verifyTask = nil
                    }
            }
    }

    private func arm() {
        showCover = true
        // Cancel-before-start: un solo verify loop vivo.
        verifyTask?.cancel()
        verifyTask = runRelaunchNetVerifyLoop(
            net: "forceUpdate",
            armed: { ForceUpdateGate.shared.isUpdateRequired },
            coverDidAppear: { coverDidAppear },
            setCover: { showCover = $0 }
        )
    }
}

/// Verify loop COMPARTIDO de las redes de relaunch/forzado terminal (un solo punto de verdad
/// del reintento — la decisión pura vive en `RelaunchNetLogic`, los triggers en cada
/// modifier). El closure `coverDidAppear` lee el `@State` del modifier en el momento de
/// cada chequeo; `setCover` escribe su binding.
@MainActor
fileprivate func runRelaunchNetVerifyLoop(
    net: String,
    armed: @escaping @MainActor () -> Bool,
    coverDidAppear: @escaping @MainActor () -> Bool,
    setCover: @escaping @MainActor (Bool) -> Void
) -> Task<Void, Never> {
    Task { @MainActor in
        try? await Task.sleep(for: RelaunchNetLogic.initialVerifyDelay)
        var attempt = 0
        while !Task.isCancelled {
            switch RelaunchNetLogic.verdict(
                armed: armed(),
                coverDidAppear: coverDidAppear(),
                attempt: attempt
            ) {
            case .standDown, .satisfied:
                return
            case .exhausted:
                CloudSyncBreadcrumb.relaunchNetExhausted(net: net)
                MetricsService.canary(.relaunchNetExhausted, detail: net)
                return
            case .retry:
                // Cede un runloop y re-chequea antes de togglar: el onAppear del cover
                // pudo encolarse justo antes del verdict (presentación aceptada a ~ms del
                // deadline) — jamás tumbar un cover recién vivo.
                await Task.yield()
                guard !Task.isCancelled, !coverDidAppear() else { return }
                attempt += 1
                CloudSyncBreadcrumb.relaunchNetRetried(net: net, attempt: attempt)
                setCover(false)
                try? await Task.sleep(for: RelaunchNetLogic.toggleGap)
                guard !Task.isCancelled else { return }
                setCover(true)
                try? await Task.sleep(for: RelaunchNetLogic.retryInterval)
            }
        }
    }
}

// MARK: - Helpers (file-private SSOT)

/// Los dos efectos de "primera vez" —oferta de prueba y marcador del checklist— aplicados según
/// CÓMO se entró (`EntryOnboardingEffects`, que es donde vive el criterio y sus tests).
fileprivate func applyEntryOnboardingEffects(_ kind: AppEntryKind) {
    if EntryOnboardingEffects.armsTrialOffer(kind, isProUser: FeatureGateService.shared.isProUser) {
        SessionState.shared.needsPostOnboardingTrial = true
    }
    if EntryOnboardingEffects.marksNewInstall(kind) {
        SetupChecklistManager.shared.markAsNewInstall()
        // Bugs de cuenta nube (2026-11-25): sin esto, un teléfono que tuvo Yala antes de 2.3 no enseñaba Primeros pasos a
        // nadie que creara cuenta en él (`TabBarDefaultsMigration.markStartedWithWelcome23`).
        TabBarDefaultsMigration.markStartedWithWelcome23()
    }
    if EntryOnboardingEffects.marksReturningAccount(kind) {
        SetupChecklistManager.shared.markAsReturningAccount()
    }
    // Telemetría del usuario nuevo (card 4b7h): quien vuelve con sus datos no manda «primeros».
    if kind == .reentry { NewUserMetrics.reentered() }
}

/// Side-effect de `WelcomeRestoreView.onCompleteSkipAll` (rama fullyPrefilled) y del arranque del
/// adopt: marca el onboarding como completado.
///
/// **Es una RE-ENTRADA**, así que NO arma la oferta de prueba ni el marcador de instalación nueva
/// (`EntryOnboardingEffects`): sus tres callsites son gente que ya tenía cuenta —restauró de iCloud,
/// era "solo grupos", o está adoptando su cuenta del Modo Nube— y los dos efectos aterrizaban justo
/// en la ventana en la que la app se ve vacía porque sus datos todavía están bajando.
fileprivate func completeOnboardingAsRestoreSkip() {
    applyEntryOnboardingEffects(.reentry)
    // Quien vuelve con datos no ve los tips de principiante (decisión de Jürgen, 2026-10-22). Sus datos pueden estar
    // todavía bajando: se apunta la entrada y se resuelve cuando lleguen (`ReturningUserBeginnerTips`).
    ReturningUserBeginnerTips.armOnReentry()
    // Hasta el 2026-09-12, el CAJÓN de la sesión, por el mismo motivo que su gemelo de `OnboardingView.completeOnboarding`
    // (decisión del owner 2026-09-03): es el MISMO hecho —«esta persona ya no tiene onboarding
    // pendiente»— escrito por el otro camino, el de la restauración. Fuera de sesión secundaria la
    // puerta devuelve `.standard` y esto es byte-idéntico a lo de antes.
    UserDefaults.standard.set(true, forKey: AppPreferences.Keys.hasCompletedOnboarding)
}

// MARK: - Group Invite Modifier (GC-08)

/// Contenido de la alerta que cierra un tap de enlace de grupo. Nació como un `String?` con el título
/// FIJADO a «Enlace no válido» en la vista, y eso dejaba de valer en cuanto apareció un segundo productor:
/// g13_05 rechaza la entrada a un grupo ARCHIVADO, y ahí el enlace es perfecto —lo que pasa es que el
/// grupo ya no admite gente—. Con el título en la vista, ese caso solo podía mentir o irse a la alerta de
/// «Hubo un problema con el grupo», que también miente: no ha habido ningún problema.
///
/// Por eso título y cuerpo viajan juntos desde el productor. Reusa el MISMO anchor
/// (`activeInviteError`), que es lo que mantiene el aviso dentro de los gates de readiness ya existentes
/// (`hasActiveInviteError`) sin abrir una segunda superficie de presentación que habría que enseñarle al
/// router.
///
/// ⚠️ **NO añadas aquí el texto del BOTÓN.** El copy de archivado trae el suyo
/// (`groups.reconnect.archived.cta`, «Entendido») y el primer intento fue pasarlo por este struct para
/// pintarlo con `Button(activeInviteError?.cta ?? …)`. **Eso rompe la app entera, no solo esta alerta**:
/// con el label del `Button` dependiendo del `@State`, el `actions` builder de `.alert` deja la vista sin
/// alcanzar `idle`, y lo que se rompió al medirlo fue **guardar una transacción** —
/// `TransactionSuccessView` no llegaba a montarse y `QuickActionsFavoritesUITests` se caía a 10 s de
/// espera. Aislado por bisección el 2026-09-06 con control en las dos direcciones: CTA literal pasa (×2),
/// CTA dinámico falla (×4); el TÍTULO dinámico, en cambio, pasa sin problema. El botón se queda en
/// `common.ok`, y lo que se pierde es el matiz «Entendido» vs «Aceptar».
struct InviteAlertContent: Equatable {
    let title: String
    let message: String
}

/// Extracted to a ViewModifier to avoid type-checker complexity in ContentView body.
private struct GroupInviteModifier: ViewModifier {

    @Binding var showGroupInviteOnboarding: Bool
    @Binding var pendingInviteMetadata: InviteLinkService.BrandedMetadata?
    @Binding var pendingInviteZone: String?
    @Binding var hasCompletedOnboarding: Bool
    @Binding var activeInviteError: InviteAlertContent?
    @Binding var activeGroupSyncError: String?
    /// La ventana que presenta la hoja: «Ver el grupo» y «Apuntar un gasto» de «Ya estás en «X»» (L12-18) dejan su
    /// destino en ella.
    @Environment(SceneNavigation.self) private var navigation
    /// L12-17 · la invitación cuya tarjeta acaba de decir «Unirme» sin cuenta o sin consentimiento. La cadena sigue en el
    /// `onDismiss` del cover, cuando el ancla ya está libre: pedir el inicio de sesión con el cover aún bajando son dos
    /// presentaciones ante el mismo ancla.
    @State private var zoneAwaitingAccount: String?

    func body(content: Content) -> some View {
        content
            .alert(
                activeInviteError?.title ?? String(localized: "groups.invite.linkInvalidTitle"),
                isPresented: Binding(
                    get: { activeInviteError != nil },
                    set: { if !$0 { activeInviteError = nil } }
                )
            ) {
                // Literal a propósito — ver el aviso en `InviteAlertContent`. Un label dinámico aquí
                // deja la app sin llegar a `idle` y rompe el guardado de transacciones.
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(activeInviteError?.message ?? "")
            }
            .alert(
                String(localized: "groups.bridge.alertTitle"),
                isPresented: Binding(
                    get: { activeGroupSyncError != nil },
                    set: { if !$0 { activeGroupSyncError = nil } }
                )
            ) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(activeGroupSyncError ?? "")
            }
            .fullScreenCover(isPresented: $showGroupInviteOnboarding, onDismiss: {
                // L12-18 · lo que pidió «Ya estás en «X»», ahora que el cover se fue y la pestaña puede presentar.
                if let followUp = navigation.pendingInviteFollowUp {
                    navigation.pendingInviteFollowUp = nil
                    switch followUp {
                    case .addExpense(let groupID):
                        navigation.pendingNewGroupExpenseGroupID = groupID
                        navigation.pendingNewGroupExpense = true
                    case .viewGroup(let groupID):
                        navigation.pendingGroupID = groupID.uuidString
                    }
                }
                guard let zone = zoneAwaitingAccount else { return }
                zoneAwaitingAccount = nil
                Task { @MainActor in
                    await GroupBackendInviteEntryHandler.continueFlow(zoneName: zone)
                }
            }) {
                GroupInviteOnboardingView(
                    inviteMetadata: pendingInviteMetadata,
                    pendingJoinZone: pendingInviteZone
                ) { outcome in
                    // El consumo del invite pendiente según el outcome vivía aquí y su cuerpo llevaba
                    // vacío desde que `PendingInviteStore` —lo único que limpiaba— dejó de existir con el
                    // transporte CloudKit. Un `if` sin cuerpo no es una decisión: es un residuo que se lee
                    // como si algo pasara.
                    //
                    // 2026-09-05 · ahora SÍ hay una decisión que tomar, porque hay un outcome que no
                    // termina en alta: `.declined` es «ahora no», y a quien lo elige no se le marca ningún
                    // onboarding —no ha completado nada— ni se le toca el intent desde aquí (lo retira la
                    // propia vista, que es quien sabe de qué grupo habla). En los demás, el setup ya corrió
                    // (nombre/moneda): no re-onboardear, y el join intent sigue trabajando en background.
                    //
                    // L12-17 · `.continueToAccount` tampoco: la tarjeta del grupo solo apuntó el «sí» y falta la cuenta,
                    // el consentimiento y la propia unión (con su alta, si es nuevo). La cadena sigue al cerrarse el cover.
                    switch outcome {
                    case .declined:
                        break
                    case .continueToAccount:
                        zoneAwaitingAccount = pendingInviteZone
                    default:
                        hasCompletedOnboarding = true
                    }
                    showGroupInviteOnboarding = false
                    pendingInviteMetadata = nil
                    pendingInviteZone = nil
                }
                .environment(SessionState.shared)
                .environment(navigation)
            }
    }
}

// MARK: - TabView Principal con Search Role (iOS 18+)

struct MainTabView: View {
    @Bindable private var sessionState: SessionState
    /// La navegación de ESTA ventana: pestaña, sub-pestañas y lo que la tapa (fase 4 del carril adaptativo).
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.requestReview) private var requestReview
    @Environment(\.yalaTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    /// El ancho de la VENTANA decide la forma de la raíz: barra lateral en regular, pestañas en compact
    /// (ADR «Yala se adapta por espacio, no por dispositivo»). Se lee aquí, fuera de las columnas.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// D1: leído reactivamente para reducir la tab bar cuando el usuario elige «Solo mis grupos».
    @Environment(AppPreferences.self) private var appPreferences
    /// El tema elegido, para decidir si la hoja de fin de Pro avisa de que vuelve a Liquid Glass.
    @Environment(ThemeManager.self) private var themeManager
    @State private var searchText: String = ""
    @AppStorage(TabBarConfiguration.storageKey) private var tabConfigJSON: String = TabBarConfiguration.default.toJSON()
    /// Gate "Grupos necesita iCloud" (§i.8(c)2): singleton observado — leer `status`
    /// (stored) en el branch `.groups` registra la dependencia; `isAccountAvailable`
    /// es computed y @Observable no la trackea. Patrón iCloudSyncSettingsView.
    @State private var syncService = iCloudSyncService.shared

    // On-demand data for downgrade resolution (replaces @Query to prevent 0x8BADF00D)
    @State private var downgradeAccounts: [Account] = []
    @State private var downgradeBudgets: [Budget] = []
    @State private var showDowngradeResolution = false
    /// La hoja de fin de Pro avisa y devuelve el icono de Pro al original (UX 2.2 · L16-11).
    @State private var downgradeIconWillReset = false
    /// Y el tema de Pro a Liquid Glass (decisión B de Jürgen, 2026-10-21).
    @State private var downgradeThemeWillReset = false
    @State private var showTrialExpired = false
    /// Milestone number for the upgrade sheet — also drives sheet
    /// presentation (non-nil → shown). Carried by .presentMilestoneUpgrade.
    @State private var activeMilestone: Int?
    /// Reintento del drenaje de `.mainTab` mientras un aviso espera a una hoja que ningún flag publica (la de otra
    /// pestaña). Ver `scheduleForeignPresentationRedrain`.
    @State private var foreignPresentationRedrain: Task<Void, Never>?

    /// La configuración que la barra tiene MONTADA mientras el editor de Más está abierto; `nil` fuera de él, y entonces
    /// la barra sigue a la guardada. Al cerrarse el editor vuelve a `nil` y la barra se monta de nuevo con lo elegido
    /// (`.id(tabConfig.activeTabs)`, card fozu). Ver `SceneNavigation.isEditingTabBarLayout`.
    @State private var frozenTabConfigJSON: String?

    private var tabConfig: TabBarConfiguration {
        TabBarConfiguration.fromJSON(frozenTabConfigJSON ?? tabConfigJSON)
    }

    /// El eje 1 se lee del espejo OBSERVABLE de `SessionState` y no de la marca persistida: esta
    /// propiedad se recalcula cuando SwiftUI observa un cambio, y un point-read no lo provocaría.
    private var reduceToGroupsOnly: Bool {
        sessionState.isGroupsFocusedShell
    }

    private var modeConfig: TabBarConfiguration {
        TabBarConfiguration.forMode(
            stored: tabConfig,
            reduceToGroupsOnly: reduceToGroupsOnly)
    }

    /// Barra lateral (ventana ancha) o barra de pestañas (ventana compacta). Ver `RootTabLayoutLogic`.
    private var layout: RootTabLayoutLogic.Layout {
        RootTabLayoutLogic.layout(
            isRegularWidth: horizontalSizeClass == .regular,
            reduceToGroupsOnly: reduceToGroupsOnly)
    }

    /// La forma que la barra ya tiene puesta: va un instante por detrás de `layout` al estrechar la ventana.
    @State private var settledLayout: RootTabLayoutLogic.Layout?

    private var mountsMoreTab: Bool {
        RootTabLayoutLogic.mountsMoreTab(layout: layout, settled: settledLayout)
    }

    /// Las páginas que se VEN: todas en la barra lateral; las de siempre (más la seleccionada) en la barra de
    /// pestañas. Incluye siempre la seleccionada: una pestaña oculta y seleccionada tumba la app (medido, ver
    /// `RootTabLayoutLogic`).
    private var shownTabs: [ConfigurableTab] {
        RootTabLayoutLogic.shownTabs(
            layout: layout,
            orderedTabs: RootTabLayoutLogic.orderedTabs(activeTabs: modeConfig.activeTabs),
            tabBarTabs: visibleTabs,
            selected: navigation.selectedMainTab,
            reduceToGroupsOnly: reduceToGroupsOnly)
    }

    /// Las páginas que la `TabView` monta: las seis siempre (salvo en la shell de solo grupos), para que al estrechar
    /// la ventana ninguna esté sin controlador. Ver `RootTabLayoutLogic.mountedTabs`.
    private var mountedTabs: [ConfigurableTab] {
        RootTabLayoutLogic.mountedTabs(
            orderedTabs: RootTabLayoutLogic.orderedTabs(activeTabs: modeConfig.activeTabs),
            tabBarTabs: visibleTabs,
            reduceToGroupsOnly: reduceToGroupsOnly)
    }

    /// Las montadas que no se ven: en la barra de pestañas, las que no están en `shownTabs`. Nunca la seleccionada.
    private var hiddenTabs: [ConfigurableTab] {
        RootTabLayoutLogic.hiddenTabs(mounted: mountedTabs, shown: shownTabs)
    }

    /// La página que se ve de verdad (`RootTabLayoutLogic.displayedTab`): la que cada página compara para saber si está
    /// a la vista (card 2m2r).
    private var displayedTab: AppTab {
        RootTabLayoutLogic.displayedTab(
            selected: navigation.selectedMainTab,
            mounted: mountedTabs,
            showsMore: mountsMoreTab,
            showsSearch: showsSearchTab)
    }

    /// Tabs to show in the TAB BAR: mode-aware config + temporary tab (if set and not already active)
    private var visibleTabs: [ConfigurableTab] {
        var tabs = modeConfig.activeTabs
        if let temp = navigation.temporaryTab, !tabs.contains(temp) {
            tabs.append(temp)
        }
        return tabs
    }

    /// iPhone's tab bar shows at most 5 items; anything beyond collapses into
    /// iOS's native "More" controller (stray back chevron + ugly system list).
    /// configurables + More + Search reaches 6 once a temporary tab pushes the
    /// configurable count to 4, so we drop Search there.
    ///
    /// Edge case: navigating *from* Search to a hidden tab sets `temporaryTab`
    /// synchronously while `selectMainTab` defers `selectedMainTab` ~50ms, so the
    /// selection can briefly point at an unmounted Search tab; it self-heals once
    /// `selectedMainTab` lands on the destination. Keeping Search mounted during
    /// that window would push the bar back to 6 items, so the transient is
    /// accepted over re-triggering iOS's native More.
    private var showsSearchTab: Bool {
        RootTabLayoutLogic.showsSearchTab(layout: layout, tabBarTabCount: shownTabs.count)
    }

    /// «La app se ve vacía», medido por el shell con el MISMO detector que decide el alert del Welcome
    /// (`checkHasExistingData`). Solo lo consume el banner de hidratación; viaja por el init en vez de
    /// re-contarse aquí porque dos detectores distintos de «hay datos» es como divergen.
    private let storeLooksEmpty: Bool

    init(storeLooksEmpty: Bool = false) {
        self.storeLooksEmpty = storeLooksEmpty
        // Get SessionState from the environment wrapper
        // This is initialized here to work with @Bindable
        _sessionState = Bindable(wrappedValue: SessionState.shared)
    }

    var body: some View {
        // IMPORTANT: When wiping data, completely unmount the TabView to deactivate all @Query observers
        // This prevents crashes from SwiftUI trying to access invalidated model instances
        @Bindable var navigation = navigation
        if sessionState.isWipingData {
            wipingDataView
        } else {
            TabView(selection: $navigation.selectedMainTab) {
                // Las seis páginas, montadas en los dos tamaños; la barra de pestañas oculta las que no tocan
                // (la configuración + la temporal + la seleccionada quedan a la vista). Ver `RootTabLayoutLogic`.
                ForEach(mountedTabs) { tab in
                    Tab(tab.displayName, systemImage: tab.iconName, value: tab.appTab) {
                        viewForTab(tab)
                            // Lo que aparece al desplazar no se decide con la página oculta (card 2m2r).
                            .environment(\.isRootPageShown, displayedTab == tab.appTab)
                    }
                    .hidden(hiddenTabs.contains(tab))
                }

                // Más solo en la barra de pestañas: en la lateral ya está todo a la vista.
                // Al estrechar la ventana entra un instante después que las demás (`mountsMoreTab`, card YAL-484).
                if mountsMoreTab {
                    Tab(L10n.Tab.more, systemImage: "ellipsis", value: .more) {
                        MoreView()
                            .environment(\.isRootPageShown, displayedTab == .more)
                    }
                    // El punto de «algo nuevo» tras aprender a registrar (Y23-10); se apaga al abrir Más.
                    .badge(MoreTabNews.shared.isPending ? Text(verbatim: "") : nil)
                }

                // Search tab with .search role - pinned to trailing edge.
                // Hidden past the 5-item limit while a temporary tab is active.
                if showsSearchTab {
                    // Con título propio en el idioma de Yala: sin él, iOS pone «Buscar» en el idioma del teléfono.
                    Tab(L10n.Tab.search, systemImage: "magnifyingglass", value: .search, role: .search) {
                        GlobalSearchView()
                            .environment(\.isRootPageShown, displayedTab == .search)
                    }
                }
            }
            // La barra que el usuario elige se monta de NUEVO, no se recoloca en caliente (card fozu, 2026-10-27).
            // Guardar otra configuración reordena las seis páginas montadas y cambia cuáles van ocultas; UIKit no
            // aguanta ese cambio sobre una barra viva: cambiar Estadísticas por Registros cerraba la app al guardar
            // (`-[UITab viewController]` desde `setTabs:animated:`, medido 2 de 2 en iOS 27.0), y Jürgen vio Grupos y
            // Registros en negro hasta matar la app. Con otra identidad la `TabView` nace con el orden nuevo, como en
            // un arranque. Solo la configuración GUARDADA: la pestaña temporal y la shell de solo grupos siguen
            // cambiando en sitio, como antes. Con el editor de Más abierto la barra se queda como estaba
            // (`frozenTabConfigJSON`): montarla de nuevo ahí cerraba el editor al guardar.
            .id(tabConfig.activeTabs)
            .modifier(TabBarLayoutFreeze(
                isEditing: navigation.isEditingTabBarLayout,
                storedJSON: tabConfigJSON,
                frozenJSON: $frozenTabConfigJSON))
            .tabViewStyle(.sidebarAdaptable)
            // La pestaña elegida es texto e icono sobre la barra: el acento de texto (card 1c9w).
            .tint(theme.accentText)
            // Encoge al bajar, y llega desplegada a cada pestaña (L8-2): ver `TabBarArrivesExpandedModifier`.
            .tabBarArrivesExpanded(selection: navigation.selectedMainTab)
            // Las guías «dónde vive cada cosa» avanzan al tocar la pestaña que señalan (Y23-15).
            .placeGuideFollowsTab(navigation.selectedMainTab)
            .transaction { $0.animation = nil }
            // Fase real de la hidratación: la invitada (M1) y, desde 2026-08-12, también el dueño que
            // vuelve — tras el relanzamiento del adopt su store nace igual de vacío. `hasExistingData`
            // es el MISMO detector que decide el alert del Welcome; pasárselo evita un segundo contador
            // de «hay datos», que es como divergen.
            .overlay(alignment: .top) {
                CloudHydrationBanner(storeLooksEmpty: storeLooksEmpty)
            }
            .sheet(isPresented: $showDowngradeResolution) {
                DowngradeResolutionSheet(
                    accounts: downgradeAccounts,
                    budgets: downgradeBudgets,
                    iconWillReset: downgradeIconWillReset,
                    themeWillReset: downgradeThemeWillReset
                ) {
                    showDowngradeResolution = false
                }
            }
            .sheet(isPresented: $showTrialExpired) {
                UpgradePromptSheet(feature: .voiceInput, context: .trialExpired, source: "trialExpired")
                    // One-shot quemado al PRESENTARSE de verdad (no en el drain):
                    // si el sheet queda tapado por un cover superior, el flag sigue
                    // false y el productor re-emite en el próximo foreground.
                    // En el callsite (no dentro de UpgradePromptSheet: multi-contexto).
                    .onAppear { ProUpsellService.shared.markTrialExpiredSheetShown() }
            }
            .sheet(item: Binding(
                get: { activeMilestone.map(MilestoneIdentifier.init) },
                set: { activeMilestone = $0?.value }
            )) { wrapper in
                MilestoneUpgradeSheet(milestone: wrapper.value)
            }
            .routerConsumer(.mainTab) {
                drainMainTabIntents()
            }
            // iPad con teclado y arrastrar: los atajos globales de esta ventana y soltar recibos (fase 3).
            .modifier(RootCommandsModifier(
                navigation: navigation,
                sections: mountedTabs,
                canSearch: showsSearchTab,
                isGroupsOnly: reduceToGroupsOnly))
            // Re-drain al liberarse el shell (cerrar un cover superior no bumpea
            // revision — mismo racional que el gate del ChatSheet en PanelShell).
            .onChange(of: navigation.shellModalBlocker) { _, newBlocker in
                if newBlocker == nil { drainMainTabIntents() }
            }
            .task(id: layout) {
                if layout == .tabBar, settledLayout == .sidebar {
                    do {
                        try await Task.sleep(for: RootTabLayoutLogic.moreTabMountDelay)
                    } catch {
                        return  // La ventana volvió a cambiar de forma.
                    }
                }
                settledLayout = layout
            }
            // Más no existe en la barra lateral: si la ventana se ensancha con Más elegida, se vuelve al
            // Panel en vez de dejar la selección en una pestaña oculta.
            .onChange(of: layout) { _, newLayout in
                if !RootTabLayoutLogic.showsMoreTab(layout: newLayout), navigation.selectedMainTab == .more {
                    navigation.selectMainTab(.panel)
                }
            }
            // Un `MainTabView` que se desmonta con una hoja propia abierta (una seguidora que pasa a esperar, una
            // ventana que asciende a líder) no llega a publicar que se cerró: sin esto el flag se quedaba en `true` y
            // retenía `.panel` y la matriz del shell para el resto de la sesión (review adversarial, 2026-10-02).
            .onDisappear {
                navigation.isMainTabModalVisible = false
                navigation.isEditingTabBarLayout = false
                cancelForeignPresentationRedrain()
                UITestHooks.shared.noteLifecycle(.shellUnmounted)
            }
            .onChange(of: showDowngradeResolution) { _, _ in publishMainTabModalVisibilityAndRedrain() }
            .onChange(of: showTrialExpired) { _, _ in publishMainTabModalVisibilityAndRedrain() }
            .onChange(of: activeMilestone) { _, _ in publishMainTabModalVisibilityAndRedrain() }
            .tracksUsedTab(displayedTab, planning: navigation.selectedPlanningTab)
        }
    }

    /// Lo que enseñaría la hoja de fin de Pro, o `nil` si no hay nada que decir: ni cuentas o presupuestos de más que
    /// elegir, ni un icono de Pro que devolver al original (UX 2.2 · L17-6 y L16-11). Con un fetch fallido tampoco: no
    /// se presenta con datos parciales, y el productor re-encola en el arranque siguiente mientras dure el downgrade.
    private func endOfProSheetContent() -> (accounts: [Account], budgets: [Budget], iconWillReset: Bool, themeWillReset: Bool)? {
        do {
            let accounts = try modelContext.fetch(FetchDescriptor<Account>())
            let budgets = try modelContext.fetch(
                FetchDescriptor<Budget>(predicate: #Predicate { $0.isActive })
            )
            let hasExcess = accounts.billableUserAccounts.count > (ProFeature.accounts.freeLimit ?? Int.max)
                || budgets.count > (ProFeature.budgets.freeLimit ?? Int.max)
            let iconWillReset = !FeatureGateService.shared.isProUser && UIApplication.shared.alternateIconName != nil
            let themeWillReset = ProPlanStatusLogic.themeWillReset(
                isProUser: FeatureGateService.shared.isProUser, currentTheme: themeManager.userChoice)
            guard ProPlanStatusLogic.endedSheetIsNeeded(
                hasExcess: hasExcess, iconWillReset: iconWillReset, themeWillReset: themeWillReset) else {
                return nil
            }
            return (accounts, budgets, iconWillReset, themeWillReset)
        } catch {
            #if DEBUG
            print("ContentView: fetch downgrade falló: \(error)")
            #endif
            return nil
        }
    }

    /// True mientras un sheet propio de MainTabView está presentado.
    private var ownModalVisible: Bool {
        showDowngradeResolution || showTrialExpired || activeMilestone != nil
    }

    /// Publica la visibilidad para el guard de `.panel` y la matriz del shell,
    /// y re-drena al cerrar un sheet propio (el siguiente intent retenido entra).
    private func publishMainTabModalVisibilityAndRedrain() {
        if navigation.isMainTabModalVisible != ownModalVisible {
            navigation.isMainTabModalVisible = ownModalVisible
        }
        if !ownModalVisible { drainMainTabIntents() }
    }

    /// Drain peek-first de `.mainTab` (Clase D): un intent que presenta un sheet
    /// propio se RETIENE en cola mientras el shell esté tapado o ya haya un
    /// sheet propio arriba — antes se consumía a ciegas y el sheet se seteaba
    /// tapado (one-shots quemados sin verse, presentaciones "que saltan").
    private func drainMainTabIntents() {
        guard let next = AppRouter.shared.peekNext(for: .mainTab, in: navigation.id) else { return }
        // Una hoja de OTRA pestaña no publica nada: se pregunta a UIKit por la ventana, como el Panel.
        let windowPresentationVisible = ModalPresentationProbe.isAnythingPresented(
            in: SceneRegistry.shared.windowScene(for: navigation.id))
        let decision = RouterConsumerGateLogic.mainTabDecision(
            intent: next,
            shellBlocker: navigation.shellModalBlocker,
            ownModalVisible: ownModalVisible,
            windowPresentationVisible: windowPresentationVisible
        )
        guard decision == .drain else {
            if RouterConsumerGateLogic.mainTabHoldsOnlyForUnpublishedPresentation(
                intent: next,
                shellBlocker: navigation.shellModalBlocker,
                ownModalVisible: ownModalVisible,
                windowPresentationVisible: windowPresentationVisible
            ) {
                scheduleForeignPresentationRedrain()
                // Lo que no presenta hoja (`navigate`) no espera detrás del aviso retenido: cambiar de pestaña no
                // cierra la hoja de la otra.
                if let passing = AppRouter.shared.drainNext(
                    for: .mainTab, in: navigation.id, skipping: { RouterConsumerGateLogic.presentsModal($0) }) {
                    RouterHoldCanary.shared.noteDrained(intentID: passing.id)
                    handleMainTabIntent(passing)
                }
                return
            }
            // Canario D4: solo los flags PUBLICADOS pueden quedar pegados
            // (shellModalBlocker); ownModalVisible es @State local atado a
            // sheets reales que SwiftUI resetea en el dismiss.
            if let blocker = navigation.shellModalBlocker {
                RouterHoldCanary.shared.noteHold(intentID: next.id, blocker: blocker, consumer: "mainTab")
            }
            #if DEBUG
            print("MainTabView drain hold: \(next.id) por \(navigation.shellModalBlocker ?? "ownModal")")
            #endif
            return
        }
        // **Cede su turno a lo del shell que vaya delante en la cola** (`NoticeOrderLogic`): con un aviso de
        // `.contentView` por delante, ese sale primero y esta hoja espera a que se cierre. Lo que no presenta hoja
        // (`navigate`) pasa igual. El re-drenaje es el de siempre: el drenaje de `.contentView` sube la `revision` y
        // su aviso publica `shellModalBlocker`, que al soltarse vuelve a llamar aquí.
        if AppRouter.shared.shellNoticeAhead(of: next, in: navigation.id) != nil {
            #if DEBUG
            print("MainTabView drain yields: \(next.id) espera a un aviso del shell que va delante")
            #endif
            if let passing = AppRouter.shared.drainNext(
                for: .mainTab, in: navigation.id, skipping: { RouterConsumerGateLogic.presentsModal($0) }) {
                RouterHoldCanary.shared.noteDrained(intentID: passing.id)
                handleMainTabIntent(passing)
            }
            return
        }
        guard let intent = AppRouter.shared.drainNext(for: .mainTab, in: navigation.id) else { return }
        RouterHoldCanary.shared.noteDrained(intentID: intent.id)
        handleMainTabIntent(intent)
        // La hoja que el manejador acaba de abrir se publica en ESTA vuelta, no en el `onChange` de su flag (card pvwt):
        // en esa ventana el drenaje de `.contentView` veía la matriz libre y podía sacar un aviso encima. Sin re-drenar:
        // `drainNext` ya subió la `revision`. Lee el `@State` real, así que un manejador que decide no presentar no deja
        // el flag puesto.
        if navigation.isMainTabModalVisible != ownModalVisible {
            navigation.isMainTabModalVisible = ownModalVisible
        }
    }

    /// Cerrar una hoja de otra pestaña no cambia nada que `MainTabView` observe: se vuelve a mirar cada 300 ms mientras
    /// el aviso siga retenido solo por eso (molde de `PanelShell.scheduleUnpublishedPresentationRedrain`).
    private func scheduleForeignPresentationRedrain() {
        guard foreignPresentationRedrain == nil else { return }
        foreignPresentationRedrain = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return  // Cancelado: `MainTabView` se desmontó.
            }
            foreignPresentationRedrain = nil
            drainMainTabIntents()
        }
    }

    private func cancelForeignPresentationRedrain() {
        foreignPresentationRedrain?.cancel()
        foreignPresentationRedrain = nil
    }

    private func handleMainTabIntent(_ intent: RouterIntent) {
        // Lo que este intent encadene (`.navigate(.inbox)` → `.presentInboxSheet`) va a ESTA ventana, la que lo drenó.
        SceneRegistry.shared.noteFocused(navigation.id)
        switch intent {
        case .navigate(let dest):
            // GC-08 guard centralizado en SceneNavigation.selectMainTab — los
            // intents no-groups en modo groupInvite se descartan ahí.
            switch dest {
            case .panel:
                // El aviso de la tarjeta abre su ficha en ESTA ventana (UX 2.2 · L10-14).
                if let accountID = AlertDeepLinkTarget.account.consume() {
                    navigation.pendingAccountID = accountID
                }
                navigation.selectMainTab(.panel)
            case .statistics:
                // Un informe o un enlace con pestaña y período: se aplican en ESTA ventana. El período vale para esta
                // visita y vuelve el de antes al salir de Estadísticas (UX 2.2 · L11-2).
                // Se consume siempre; en la shell de solo grupos no se aplica: ahí Estadísticas no abre y la visita no
                // terminaría nunca.
                if let request = StatisticsDeepLinkTarget.shared.consume(), !sessionState.isGroupsFocusedShell {
                    if let tab = request.tab {
                        navigation.selectedDetailTab = tab.detailTab
                    }
                    if let period = request.period {
                        let selection = period.selection()
                        sessionState.applyVisitPeriod(selection.period, customRange: selection.customRange)
                    }
                    // La parte de la pestaña que el widget amplía (UX 2.2 · L15-3).
                    navigation.pendingStatisticsFocus = request.focus
                }
                navigation.selectMainTab(.statistics)
            case .records:
                navigation.selectedDetailTab = .records
                navigation.selectMainTab(.statistics)
            case .categories:
                navigation.selectedDetailTab = .categories
                navigation.selectMainTab(.statistics)
            case .planning:
                navigation.selectMainTab(.planning)
            case .budgets:
                // La alerta de un presupuesto lo abre en ESTA ventana, la que drenó el intent (UX 2.2 · L9-5).
                if let budgetID = BudgetAlertRouting.shared.consume() {
                    navigation.pendingBudgetID = budgetID
                }
                // Un enlace o un aviso trae cifras de calendario: `navigateToBudgets` las abre en «Mensual» (YAL-27).
                navigation.navigateToBudgets()
            case .inbox:
                navigation.selectMainTab(.panel)
                RouterEntryGate.shared.submit(.presentInboxSheet)
            case .scheduledPayments:
                // El recordatorio de un pago abre su detalle en ESTA ventana (UX 2.2 · L10-13).
                if let paymentID = AlertDeepLinkTarget.scheduledPayment.consume() {
                    navigation.pendingScheduledPaymentID = paymentID
                }
                navigation.selectedPlanningTab = .scheduledPayments
                navigation.selectMainTab(.planning)
            case .recordsStandalone:
                // Un resultado de Spotlight abre su registro en ESTA ventana (card ste6). Si ya no está, Registros lo
                // olvida al no encontrarlo entre lo cargado (`RecordsPendingRecordObserver`).
                if let recordID = SpotlightRecordTarget.shared.consume() {
                    navigation.pendingRecordID = recordID
                }
                navigation.selectMainTab(.records)
            case .groups, .groupDetail:
                sessionState.enteredViaGroupNotification = true
                if case .groupDetail(let groupID) = dest {
                    navigation.pendingGroupID = groupID
                } else if let personID = AlertDeepLinkTarget.person.consume() {
                    // El recordatorio de un préstamo abre la ficha de la persona en ESTA ventana (YAL-127).
                    navigation.pendingPersonID = personID
                }
                navigation.selectMainTab(.groups)
            }
        case .presentDowngradeResolution:
            // Se re-mide al drenar: un intent encolado mientras la persona reactivaba Pro desde la propia hoja no
            // puede volver a pedirle que archive (review del lote decidido 06).
            guard StoreKitManager.shared.justDowngraded, let ended = endOfProSheetContent() else { break }
            downgradeAccounts = ended.accounts
            downgradeBudgets = ended.budgets
            downgradeIconWillReset = ended.iconWillReset
            downgradeThemeWillReset = ended.themeWillReset
            showDowngradeResolution = true
        case .presentTrialExpired:
            // Una sola hoja al acabarse Pro (UX 2.2 · L17-6): si la de fin de Pro ya salió (quema este aviso al
            // aparecer) o va a salir, esta no. El one-shot se quema en el onAppear del sheet, no aquí: .mainTab
            // drena aunque un cover superior lo tape y quemarlo drenado-tapado perdía el aviso PARA SIEMPRE.
            let endedSheetPending = StoreKitManager.shared.justDowngraded && endOfProSheetContent() != nil
            guard ProPlanStatusLogic.trialExpiredPresents(
                alreadyShown: ProUpsellService.shared.trialExpiredSheetWasShown,
                endedSheetPending: endedSheetPending
            ) else { break }
            showTrialExpired = true
        case .presentMilestoneUpgrade(let milestone):
            activeMilestone = milestone
        case .requestAppStoreReview:
            let action = requestReview
            Task {
                try? await Task.sleep(for: .seconds(1))  // UX delay, not sync
                action()
                ReviewPromptService.recordPromptShown()
            }
        default:
            break
        }
    }

    @ViewBuilder
    private func viewForTab(_ tab: ConfigurableTab) -> some View {
        switch tab {
        case .panel:
            PanelShell()
        case .statistics:
            StatisticsView()
        case .planning:
            PlanningView()
                .foldsListDetailWhenColumnsDontFit()
        case .records:
            RecordsStandaloneView()
                .foldsListDetailWhenColumnsDontFit()
        case .reports:
            FinancialReportView()
        case .groups:
            // `isAccountAvailable` es COMPUTED (@Observable no la trackea); `status` es
            // stored y transiciona vía NSUbiquityIdentityDidChange → leerlo registra la
            // dependencia que re-evalúa este branch cuando la cuenta iCloud cambia.
            let _ = syncService.status
            // El muro «Grupos necesita iCloud» (gate CloudKit-era + `GroupsICloudUnavailableView`) se
            // RETIRÓ aquí, que es el retiro real que su propio comentario prometía «post-G6»: el canal
            // superviviente no exige la cuenta iCloud del OS. La lectura de `syncService.status` de
            // arriba se conserva a propósito — sigue siendo lo que registra la dependencia @Observable
            // de este branch. El gate del código beta «1050» también se retiró (2.1: Grupos abierto
            // para todos), y por eso el tab monta su contenido SIN condición.
            GroupsContainerView()
                .foldsListDetailWhenColumnsDontFit()
                // Entrar al tab ES el acto de adopción del dominio: ocupa el hueco que dejó el
                // código beta. Sin este escritor, un dispositivo SELLADO por «empiezo de cero» se
                // queda sin nadie que escriba la key y el bridge le queda cerrado en silencio
                // («mis gastos de grupo no aparecen»). Es idempotente — ver el guard del marker.
                .onAppear { GroupsDomainAdoptionMarker.recordEntry() }
        }
    }

    private var wipingDataView: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: DS.Spacing.xl) {
                ProgressView()
                    .scaleEffect(1.5)

                Text(L10n.Settings.deletingData)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Congela la barra de pestañas mientras el editor de Más está abierto: guarda la configuración montada al abrirse y la
/// suelta al cerrarse, para que la barra se monte de nuevo con lo elegido sin llevarse el editor por delante (card fozu).
private struct TabBarLayoutFreeze: ViewModifier {
    let isEditing: Bool
    let storedJSON: String
    @Binding var frozenJSON: String?

    func body(content: Content) -> some View {
        content.onChange(of: isEditing, initial: true) { _, editing in frozenJSON = editing ? storedJSON : nil }
    }
}

/// `.sheet(item:)` requires Identifiable — this wraps Int so milestone
/// presentation binds to `activeMilestone: Int?` directly.
private struct MilestoneIdentifier: Identifiable {
    let value: Int
    var id: Int { value }
}

// MARK: - App Tab Enum

enum AppTab: Hashable {
    case panel
    case statistics
    case planning
    case more
    case search
    case records
    case reports
    case groups
}


#Preview {
    ContentView()
        .environment(SceneNavigation())
        .modelContainer(
            for: [
                Account.self,
                TransactionItem.self,
                Category.self,
                Subcategory.self,
                Tag.self,
                Budget.self,
                ExchangeRate.self,
            ], inMemory: true)
}

// MARK: - «Pruébalo ahora» tras la oferta

extension ContentView {
    /// La hoja de la oferta terminó de cerrarse: si en «¡Listo! Tienes Pro» se tocó un acceso, se abre esa función
    /// (opción B de Jürgen, 20-nov-2026; sustituye al tour Pro).
    fileprivate func openPendingProTryNow() {
        guard let action = pendingProTryNow else { return }
        pendingProTryNow = nil
        ProTryNow.open(action)
    }
}

/// H2 del barrido de 2.3.1 (card `tablero-crear-mi-primer-grupo-con-una-cuenta-com-raqp`): quien venía a crear su primer
/// grupo y entró con una cuenta de Yala completo veía el formulario solo si la app se relanzaba. Al cerrarse la entrada a
/// la cuenta en el mismo proceso, la marca se consume si la persona entra en la app y se retira si no.
nonisolated enum GroupsOrganizerIntentOnCoverDismiss {
    /// ¿Abre Grupos con el formulario del grupo nuevo? Entrar en la app consume la marca (y respeta su caducidad);
    /// no entrar la retira, para que no salte en un arranque posterior.
    static func opensNewGroupForm(entersApp: Bool, defaults: UserDefaults = .standard, now: Date = .now) -> Bool {
        guard entersApp else {
            GroupsOrganizerRelaunchIntent.clear(defaults: defaults)
            return false
        }
        return GroupsOrganizerRelaunchIntent.consume(defaults: defaults, now: now)
    }
}
