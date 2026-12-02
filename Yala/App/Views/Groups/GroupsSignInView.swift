//
//  GroupsSignInView.swift
//  Yala
//
//  Sign-in SOLO-GRUPOS (G4-invites A2, §16d): un invitado por link backend sin sesión Nube firma con
//  Apple o Google para poder unirse. Autentica (SIWA/Google → JWT en `CloudAuthService`) y **pregunta al
//  backend qué hay detrás de esa identidad** — reglas duras que SIGUEN en pie: NO `CloudMigrationController`,
//  NO `startAdoptWithExistingSession`, NO `CrossAccountEntryGuardLogic`, NO toca `StorageMode` ni flags de
//  onboarding de migración. La cuenta queda como sesión viva que `GroupsMembershipClient.tokenProvider`
//  ya consume.
//
//  ## Bloque [I] (2026-09-10): esta puerta CAMBIÓ DE MOTOR, no de aspecto
//
//  Hasta hoy firmaba y nada más, así que trataba como solo-grupos a quien tenía años de finanzas en esa
//  misma cuenta. Ahora, con la sesión ya viva, `CloudIdentityDiscovery` pregunta `GET /account/exists` y
//  `CloudIdentityRoutingLogic` dice a dónde va la persona. Lo que esta vista NO hace es ejecutar ese
//  destino: se lo entrega al productor, que es el dueño del anchor.
//
//  **Por fuera no cambia nada** —decisión de Jürgen, 2026-09-09: «cambia de motor, no de aspecto»—. Los
//  dos botones, su verbo, el spinner y el mensaje de error son los mismos; el descubrimiento corre dentro
//  del MISMO `Task` del sign-in, así que lo único que ocurre es que el spinner gira un poco más — **y en
//  el camino del belt, que antes no tenía spinner, ahora lo hay**. Si algún día esta puerta debe
//  unificarse visualmente con el Welcome, eso es del ticket 12.
//
//  **Las tres reglas duras se conservan y siguen siendo ciertas**: el guard cross-cuenta y el adopt viven
//  en `WelcomeCloudSignInView`, y a esta puerta le llega el destino `adoptAsCompleteAndOpenGroups` para
//  que el productor la reencamine ALLÍ. Nada de eso se ejecuta aquí.
//
//  Invariante R9 (§2): el copy dice que esa será LA cuenta si algún día migra lo personal.
//  Si ya hay sesión viva, la vista JAMÁS se presenta (`GroupBackendInviteEntryLogic.nextStep` lo
//  garantiza en el productor) — y el belt de `onAppear` la cierra igual si aparece. **Ya no es
//  «de inmediato»**: desde el bloque [I] ese belt también descubre el tipo de cuenta, así que enciende el
//  spinner y cierra al volver la red. Sin el spinner, esa ventana re-ofrecería el sign-in con sesión viva,
//  que es justo lo que la regla dura prohíbe.
//
//  Solo la presenta el drenado de `.presentGroupsSignIn`, y ese drenado NO mira `groupsBackendEnabled`: con
//  el canal matado no aparece porque cada productor del intent decide con el flag antes de emitirlo. El
//  último que no lo hacía era «Asociar» / «Entrar» de Ajustes, cerrado el 2026-10-02
//  (`GroupsAssociationSection.requestSignIn`). La lista y el porqué, en el `case` del drenado en `ContentView`.
//

import AuthenticationServices
import SwiftUI

struct GroupsSignInView: View {
    /// De dónde sale la sesión con la que se avisa al caller.
    enum SessionOrigin: Equatable {
        /// La persona firmó en esta hoja: eligió la cuenta.
        case signedInHere
        /// Ya había sesión y el cinturón del `onAppear` la reusó sin enseñar botones.
        case alreadyOpen
    }

    /// Se invoca con la sesión VIVA (recién firmada o preexistente), con el **destino** que decidió el
    /// bloque [I] y con el origen de esa sesión. El caller cierra el sheet y rutea: `continueGroupsSetup` /
    /// `associateGroupsAccount` siguen el flujo encadenado de siempre (consent → join), y los otros dos son
    /// las novedades.
    ///
    /// **El origen existe por la asociación** (ticket `fresh-start-keeps-a-groups-session-that-migrate-promotes`): en un
    /// teléfono que empezó desde cero, una sesión que ya estaba abierta puede ser de la persona anterior, y
    /// `GroupsAccountAssociation.associate` no la apunta como cuenta de grupos de nadie.
    /// ¿Hay una invitación detrás? Decide el texto: «sigue con tu invitación» solo a quien la tiene. Lo pasa quien
    /// presenta la hoja (con la zona pendiente vacía o `nil` no la hay: crear un grupo, la pestaña sin sesión). Sin
    /// valor por defecto, para que cada llamada se pronuncie.
    let isForInvitation: Bool
    /// Bienvenida 2.3 (Y23-06) · el proveedor que la persona ya tocó en la puerta de Grupos de la vitrina: la hoja lo
    /// lanza sola al aparecer, una vez. Si cancela la hoja del sistema, quedan los dos botones de siempre.
    var preselectedProvider: CloudSignInProvider? = nil
    var onAuthenticated: (CloudIdentityRoutingLogic.Destination, SessionOrigin) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    /// [I] · el eje de sesión privada se lee del espejo observable (rules de área: preferencias
    /// persistentes por `AppPreferences`, nunca `UserDefaults` a pelo en una vista).
    @Environment(AppPreferences.self) private var appPreferences

    @State private var isSigningIn = false
    /// One-shot del proveedor elegido en la vitrina: `onAppear` corre más de una vez y cancelar la hoja del sistema no
    /// tiene que relanzarla.
    @State private var didStartPreselected = false
    @State private var signInFailed = false
    /// La tarea del inicio de sesión en vuelo y quién decide cancelarla (nace de un callback, no de `.task`). Ya no la
    /// cancela cualquier `onDisappear`: medido en el iPhone 14 el 2026-12-01, la hoja desaparece y reaparece en 7 ms al
    /// presentarse con el proveedor elegido en la vitrina, y ese parpadeo dejaba «Conecta tu cuenta» girando sin fin.
    @State private var taskOwner = GroupsSignInTaskOwner()
    /// El origen de la sesión que se abrió en esta hoja (o que ya estaba). Lo conserva el reintento tras un error con la
    /// sesión ya viva, que no vuelve a firmar: solo vuelve a descubrir.
    @State private var liveSessionOrigin: SessionOrigin?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    Spacer(minLength: DS.Spacing.xxl)

                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 52)) // A11Y-DT: icono decorativo hero, tamaño fijo intencional (patrón GroupInviteOnboardingView)
                        .foregroundStyle(DS.Semantic.infoForeground)
                        .accessibilityHidden(true)

                    VStack(spacing: DS.Spacing.sm) {
                        Text(L10n.Groups.SignIn.title)
                            .font(DS.Typography.title2)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text(isForInvitation ? L10n.Groups.SignIn.body : L10n.Groups.SignIn.bodyNoInvite)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, DS.Spacing.lg)
                    }

                    if signInFailed {
                        // C-10: el texto anterior ("no pudimos conectar tu cuenta, inténtalo de nuevo")
                        // era terminal — reintentar daba siempre lo mismo y no decía qué pasaba con el
                        // grupo. Ahora dice que no se pierde nada y que el grupo sigue accesible detrás.
                        Text(L10n.Groups.SignIn.retryLater)
                            .font(DS.Typography.caption)
                            .foregroundStyle(DS.Semantic.errorForeground)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, DS.Spacing.lg)
                            .accessibilityIdentifier("groups_signin_error")
                    }

                    if isSigningIn {
                        ProgressView()
                            .controlSize(.large)
                            .accessibilityIdentifier("groups_signin_progress")
                    } else {
                        // Apple + Google con prominencia EQUIVALENTE (sesión 2; guideline 4.8).
                        VStack(spacing: DS.Spacing.md) {
                            GroupsAppleSignInButton(colorScheme: colorScheme) {
                                DS.Haptic.selection()
                                startSignIn(provider: .apple)
                            }
                            .frame(height: 50)
                            .accessibilityIdentifier("groups_signin_button")

                            // UX 2.2 · L19-17 (decisión de Jürgen, 2026-10-18): «Continuar con Apple» y
                            // «Continuar con Google», el mismo verbo para las dos. G3 (2026-08-11) había puesto
                            // `.signUp` porque sus dos entradas eran altas, pero a esta hoja también vuelve quien
                            // cerró su sesión de grupos (la pestaña «Tus grupos están en tu cuenta»), y ese lee
                            // «Crear cuenta con Google» y duda de si perderá sus grupos. Es el verbo de L12-7.
                            GoogleSignInButton(variant: colorScheme == .dark ? .dark : .light,
                                               purpose: .continue) {
                                DS.Haptic.selection()
                                startSignIn(provider: .google)
                            }
                            .frame(height: 50)
                            .accessibilityIdentifier("groups_signin_button_google")
                        }
                        .padding(.horizontal, DS.Spacing.xl)

                        // UX 2.2 · L12-7 (decisión B de Jürgen, 2026-10-18): los dos botones entran si hay cuenta y la
                        // crean si no; esta línea quita la duda de cuál le toca a cada uno.
                        Text(L10n.GroupsCreate.signInEitherWay)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, DS.Spacing.xl)
                            .accessibilityIdentifier("groups_signin_either_way")
                    }

                    // Invariante R9: esta será LA cuenta si algún día migra lo personal.
                    Text(L10n.Groups.SignIn.accountNote)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, DS.Spacing.xl)

                    Spacer(minLength: DS.Spacing.xxl)
                }
                .padding(.vertical, DS.Spacing.xxl)
            }
            .yalaScreenBackground(.subtle)
            // L12-7: un solo título, el de dentro (antes salía también en la barra).
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarTextButton(L10n.Common.cancel) {
                        // Cancelar corta en el acto: esperar al plazo del parpadeo dejaría que un inicio de sesión que
                        // aterrizara en ese rato avisara al productor como bueno con la hoja ya cerrándose.
                        taskOwner.cancel()
                        dismiss()
                    }
                    .accessibilityIdentifier("groups_signin_cancel")
                }
            }
        }
        .onAppear {
            taskOwner.appeared()
            // Belt del productor: con sesión viva la vista nunca debió presentarse — cerrar
            // y continuar (jamás re-ofrecer sign-in con sesión).
            //
            // [I]: también por aquí hay que descubrir el destino. Sin esto, el único camino con sesión
            // preexistente se saltaría la tabla entera y seguiría tratando como solo-grupos a una cuenta
            // completa — el bug del ticket, entrando por la puerta de atrás.
            if CloudAuthService.shared.hasSession {
                // `isSigningIn` ANTES del await, y es lo que mantiene viva la regla dura del docblock
                // («jamás re-ofrecer sign-in con sesión»). Sin él, el descubrimiento convierte un frame en
                // un viaje de red con los dos botones y el «Cancelar» tapeables: un tap en Apple firmaría
                // ENCIMA de una sesión viva, y un tap en Cancelar mataría el Task y el productor trataría
                // como cancelada una sesión que era buena.
                //
                // Con un inicio de sesión ya en vuelo no se arranca otro: es la hoja que reaparece tras el parpadeo con la
                // sesión recién abierta AQUÍ, y relanzar la tarea la avisaría como `.alreadyOpen`.
                guard !isSigningIn else { return }
                resumeAlreadyOpenSession()
            } else if let preselectedProvider, !didStartPreselected {
                didStartPreselected = true
                startSignIn(provider: preselectedProvider)
            }
        }
        .onDisappear {
            taskOwner.disappeared()
        }
    }

    /// Sign-in y NADA MÁS (reglas duras §16d) — Apple o Google, mismo contrato. Cancelación/fallo
    /// de Apple → volver al botón sin alarma (ASAuthorization no distingue); el cancel de Google
    /// llega TIPADO (`.cancelled`) → botón de vuelta SIN mensaje de error; fallo real → error visible.
    private func startSignIn(provider: CloudSignInProvider) {
        guard !isSigningIn else { return }
        // Reintento tras un error con la sesión YA abierta (el descubrimiento no volvió a tiempo): no se firma otra vez
        // encima de una sesión viva, se vuelve a descubrir con el origen que tenía. La que ya estaba al abrir la hoja
        // vuelve por el cinturón; la que se abrió AQUÍ, por este mismo camino sin la firma.
        if CloudAuthService.shared.hasSession, liveSessionOrigin == .alreadyOpen {
            return resumeAlreadyOpenSession()
        }
        let signsIn = !CloudAuthService.shared.hasSession
        isSigningIn = true
        signInFailed = false
        taskOwner.start {
            do {
                if signsIn {
                    try await CloudAuthService.shared.signIn(with: provider)
                    guard !Task.isCancelled else { return }
                }
                // [I] · el descubrimiento va DENTRO de este Task, antes de avisar al productor. Fuera
                // —en el closure del callback— habría carrera: el `onDismiss` del sheet corre en cuanto
                // `showGroupsSignIn` baja, y llegaría al ruteo con el destino todavía sin resolver.
                guard let destino = await discoverWithCeiling(origin: .signedInHere) else { return }
                onAuthenticated(destino, .signedInHere)
            } catch CloudAuthError.cancelled {
                guard !Task.isCancelled else { return }
                isSigningIn = false  // cancel silencioso: jamás signInFailed
            } catch {
                #if DEBUG
                print("GroupsSignInView: sign-in \(provider.rawValue) falló/cancelado: \(error)")
                #endif
                guard !Task.isCancelled else { return }
                isSigningIn = false
                signInFailed = true
            }
        }
    }

    /// El cinturón: la sesión ya estaba al abrir la hoja (o es la de un reintento de ese mismo caso). Descubre y avisa
    /// con `.alreadyOpen`, sin ofrecer los botones mientras tanto.
    private func resumeAlreadyOpenSession() {
        isSigningIn = true
        signInFailed = false
        taskOwner.start {
            guard let destino = await discoverWithCeiling(origin: .alreadyOpen) else { return }
            onAuthenticated(destino, .alreadyOpen)
        }
    }

    /// Con la sesión viva: descubre el destino con techo. **Si el descubrimiento no vuelve a tiempo, la hoja sale con el
    /// error reintentable** en vez de girar para siempre (encargo del 2026-12-01), y devuelve `nil`; también con la tarea
    /// cancelada. Reintentar no vuelve a firmar.
    private func discoverWithCeiling(origin: SessionOrigin) async -> CloudIdentityRoutingLogic.Destination? {
        liveSessionOrigin = origin
        let destino = await GroupsSignInCeiling.bounded(GroupsSignInCeiling.discovery) {
            await resolveDestination()
        }
        guard !Task.isCancelled else { return nil }
        isSigningIn = false
        guard let destino else {
            #if DEBUG
            print("GroupsSignInView: el descubrimiento no volvió en \(GroupsSignInCeiling.discovery)")
            #endif
            signInFailed = true
            return nil
        }
        return destino
    }
}

// MARK: - Bloque [I] · el descubrimiento

extension GroupsSignInView {

    /// Pregunta al backend qué hay detrás de la identidad viva y consulta la tabla del ADR §7.
    ///
    /// **Un `exists` que no contesta NO bloquea la entrada al grupo.** Degrada a `groupsOnly`, que es lo
    /// que esta puerta hacía antes de que el dato existiera, y `AccountKindService.refresh()` corrige en el
    /// arranque siguiente. La alternativa —parar el recorrido— dejaría a un invitado sin poder unirse
    /// porque el gateway tosió, y la matriz de escenarios pide justo lo contrario para cualquier [I] sin
    /// red: «error reintentable, sin crear ni borrar nada». Aquí no hay nada que crear ni borrar todavía.
    /// Lo que no contesta NUNCA —ni respuesta ni error— no llega a esta degradación: lo corta el techo de
    /// `discoverWithCeiling` (`GroupsSignInCeiling.discovery`) con el error reintentable de la hoja.
    ///
    /// El estado del dispositivo se lee VIVO, en el instante de la decisión: entre montar el sheet y firmar
    /// puede haber terminado un restore de iCloud, y con él aparece una sesión privada que no estaba.
    @MainActor
    func resolveDestination() async -> CloudIdentityRoutingLogic.Destination {
        let discovery: CloudIdentityRoutingLogic.Discovery
        var userID: String?
        switch await CloudIdentityDiscovery().discover(gate: .groups) {
        case .discovered(let resultado, let discoveredUserID, _):
            discovery = resultado
            userID = discoveredUserID
        case .unavailable:
            discovery = .groupsOnly
        }
        return CloudIdentityRoutingLogic.destination(
            gate: .groups,
            discovery: discovery,
            deviceState: CloudIdentityRoutingLogic.deviceState(
                // Por el espejo observable y no por `UserDefaults.standard`: es lo que piden las rules
                // de área para una vista, y `hasCompletedOnboarding` es la key más dispersa del árbol —
                // un lector nuevo a pelo la dispersa un poco más.
                hasCompletedOnboarding: appPreferences.hasCompletedOnboarding,
                storageMode: StorageModePersistence.read(),
                hasPrivateSession: PrivateSessionMark.hasPrivateSession()),
            // Paso 10 · desde aquí SÍ se puede contestar: la asociación es estado propio y persistido.
            // La tabla solo lo mira en la puerta de Ajustes, así que por ésta no cambia ningún destino —
            // se pasa igual porque el parámetro no tiene default a propósito y porque el día que la
            // tabla lo consulte aquí, la respuesta correcta ya estará puesta.
            //
            // `nil` solo cuando no hay asociación registrada. Con una registrada y sin `userID` (el descubrimiento no
            // lo dejó y no hay sesión) es `false`. Esta puerta no lo lee; en la de Ajustes `nil` deja seguir y `false`
            // bloquea (2026-09-16), así que la falta de `userID` cae del lado del bloqueo. Salvo en un teléfono que
            // empezó desde cero, donde `nil` con una sesión que no abrió el intento también bloquea
            // (`StorageMigrationIdentityGateLogic.check`).
            isAssociatedGroupsAccount: GroupsAccountAssociation.shared.isAssociated(
                sub: userID ?? CloudAuthService.shared.currentUserID))
    }
}

// MARK: - La tarea y su techo

/// **Quién cancela el inicio de sesión de la hoja.** Lo cancela «Cancelar» en el acto, o que la hoja deje de verse de
/// verdad. Un `onDisappear` seguido de un `onAppear` dentro de `disappearGrace` es un parpadeo de la presentación y NO
/// cancela nada.
///
/// Medido en el iPhone 14 (iOS 27.2.1) el 2026-12-01, por el camino de la bienvenida «Dividir gastos con amigos» ›
/// «Entrar con Google» › «Solo crear mi cuenta»: la hoja hizo `onAppear` → `onDisappear` (7 ms) → `onAppear` (32 ms)
/// con el mismo `@State`. El `onDisappear` cancelaba la tarea. Google seguía abierto porque su SDK no mira la
/// cancelación, pero el canje con Supabase salía `NSURLErrorCancelled` y la tarea terminaba sin apagar el indicador.
/// Con una sesión que sí entraba, terminaba en el `guard !Task.isCancelled` sin avisar a nadie.
///
/// Es una clase y no un `@State` de valor porque la espera del plazo la lee DESPUÉS de que la vista pueda haberse ido.
@MainActor
final class GroupsSignInTaskOwner {
    /// Muy por encima del parpadeo medido (~40 ms) y por debajo de lo que tarda en cerrarse una hoja de verdad.
    nonisolated static let disappearGrace: Duration = .milliseconds(600)

    private(set) var task: Task<Void, Never>?
    private(set) var isShown = false
    private var appearances = 0
    private let grace: Duration

    init(grace: Duration = disappearGrace) {
        self.grace = grace
    }

    func appeared() {
        isShown = true
        appearances += 1
    }

    /// Cancela solo si, pasado el plazo, la hoja sigue sin verse y no volvió a aparecer entretanto. Captura `self` fuerte
    /// a propósito: la hoja cerrada puede soltar su estado antes de que venza el plazo, y la tarea no puede quedarse viva.
    func disappeared() {
        isShown = false
        let seen = appearances
        let grace = grace
        Task { @MainActor in
            do {
                try await Task.sleep(for: grace)
            } catch {
                return
            }
            guard !self.isShown, self.appearances == seen else { return }
            self.cancel()
        }
    }

    /// Arranca una tarea nueva y cancela la anterior, si la había.
    func start(_ work: @escaping @MainActor () async -> Void) {
        task?.cancel()
        task = Task { @MainActor in await work() }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}

/// El techo de la espera tras firmar. Lo que corre después de la hoja de Google es red: `GET /account/exists` y, si el
/// token vence, su renovación. Ninguna de las dos tiene un plazo propio que esta hoja controle.
@MainActor
enum GroupsSignInCeiling {
    /// `exists` contesta en ~1 s (medido el 2026-12-01 contra staging); 20 s es una red muy mala, no una cuenta nueva.
    nonisolated static let discovery: Duration = .seconds(20)

    /// Devuelve lo que devuelva `work`, o `nil` si vence `ceiling` antes. Con una continuación y no con un `TaskGroup`: el
    /// grupo esperaría al hijo colgado al cerrarse (regla de `gateway-attest.md`, molde de `GroupsSignInSettle`).
    static func bounded<T: Sendable>(_ ceiling: Duration,
                                     _ work: @escaping @MainActor () async -> T) async -> T? {
        let once = ResumeOnce<T>()
        return await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
            once.continuation = continuation
            once.timer = Task { @MainActor in
                do {
                    try await Task.sleep(for: ceiling)
                } catch {
                    return
                }
                once.resume(nil)
            }
            Task { @MainActor in
                let value = await work()
                once.resume(value)
            }
        }
    }

    @MainActor
    private final class ResumeOnce<T: Sendable> {
        var continuation: CheckedContinuation<T?, Never>?
        var timer: Task<Void, Never>?
        func resume(_ value: T?) {
            timer?.cancel()
            timer = nil
            continuation?.resume(returning: value)
            continuation = nil
        }
    }
}

// MARK: - Botón SIWA nativo

/// `ASAuthorizationAppleIDButton` (obligado por HIG/App Review 4.8). El flujo real (nonce, exchange,
/// captura de perfil) vive en `CloudAuthService.signInWithApple()`; este botón es solo el afford
/// visual + target-action. Estilo según el scheme del sheet (fondo `.subtle`, no el hero oscuro
/// del Welcome — ahí vive el gemelo privado de `WelcomeCloudSignInView`).
private struct GroupsAppleSignInButton: UIViewRepresentable {
    let colorScheme: ColorScheme
    let action: () -> Void

    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(
            type: .continue,  // L19-17: «Continuar con Apple», pareja del «Continuar con Google».
            style: colorScheme == .dark ? .white : .black
        )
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
