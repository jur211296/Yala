//
//  WelcomeFlowContainer.swift
//  Yala
//
//  Contenedor unificado del flow Welcome (Hero + Chooser) bajo un solo
//  `fullScreenCover`. Resuelve el "azul vacío" entre dismiss del Hero y
//  present del Chooser que aparecía con dos covers separados — el background
//  gradient persiste y la transición entre steps es un cross-fade smooth.
//
//  **El Hero desemboca SIEMPRE en el chooser** (decisión del owner 2026-08-11,
//  punto 2 de MODO-NUBE-REVISION-FLUJOS-NOTAS): aquí vivía el alert "Detectamos
//  tu cuenta", que empujaba hacia la cuenta iCloud del container a quien podía
//  tener su cuenta en la nube. La reentrada la elige el usuario en
//  "Ya tengo una cuenta", que ofrece las tres vías.
//

import SwiftUI

enum WelcomeFlowStep: Equatable {
    case hero
    case chooser
    /// 2º nivel de "Ya tengo una cuenta" (H4): Restaurar iCloud | Sign in with Apple.
    /// Solo alcanzable con >1 opción visible (bypass en `handleExistingBranch`).
    case existingChooser
    /// 2º nivel de "Soy nuevo" (A4 de D-A7, §k.2): privacidad total (iCloud) | cuenta en la nube.
    /// Solo alcanzable con >1 opción visible (bypass en `handleNewBranch`).
    case newChooser
    /// G2 · 2º nivel de «Vengo por un grupo»: los dos caminos con los que se empieza un grupo —crearlo o
    /// entrar con la invitación—. La rama `.invite` del chooser deja de salir por el portal para venir
    /// aquí; el que ya tiene enlace sale por el MISMO `Destination .inviteRecovery` desde la card.
    case groupsChooser
    /// G3 · la PUERTA de la rama organizador: re-mide el canal de Grupos con `force` y comprueba en qué
    /// estado está el store personal de este arranque. Es un step y no un alert porque el source-scan de
    /// W1 prohíbe `.alert(` en este fichero, y porque una pantalla con salida no es un camino muerto.
    /// **Nada se escribe hasta que esta puerta dice que sí** — salvo la vuelta al neutro, que sí escribe
    /// porque su trabajo ES borrar, y solo después de haberlo dicho.
    ///
    /// **El propósito va DENTRO del case, y eso es lo que hace imposible el defecto que la review cazó.**
    /// Mientras vivió al lado —un `@State` de `ContentView` que acompañaba al step— tres de los cinco
    /// productores no lo escribían y heredaban el del uso anterior: quien tapeaba «Crear mi primer grupo»
    /// después de haber vuelto atrás en una invitación acababa uniéndose al grupo de otro. Aquí el
    /// compilador obliga a cada productor a decir a qué viene.
    case groupsGate(purpose: WelcomeGroupsGateView.Purpose)
    /// La rama privada, en sesión secundaria: **informa y sigue**. No es una puerta como `.groupsGate` —no
    /// hay nada que impedir desde que el dominio de preferencias por sesión cerró las escrituras al dueño—
    /// sino el paso que faltaba para que la app no se contradijera según por dónde entres.
    /// Paso 4 del rediseño · **la puerta de la rama privada: le pregunta a iCloud qué hay ANTES de que
    /// nadie vea una pantalla de reinicio** (ADR §9). Es un step y no un alert por las mismas razones que
    /// `.groupsGate`, más una medida: un `.alert` del anchor de `ContentView` desmonta este cover entero.
    case privateICloudGate
    /// **La misma puerta, directa al borrado del teléfono** (ticket
    /// `fresh-start-has-no-way-out-when-group-writes-can-never-upload`). La abre el «Borrar todo y continuar» del shell
    /// cuando quedan cambios de grupos sin subir: aquel alert ya confirmó el borrado, pero no puede subirlos ni enseñar por
    /// qué no suben, y esta puerta sí —con la salida «perderlos» cuando esperar no lo arregla—. No le pregunta nada a
    /// iCloud (`WelcomePrivateICloudGateView.Entry.wipeDevice`).
    case freshStartDeviceWipe
    /// R2 · TERMINAL: este proceso montó el store NEUTRO y el destino elegido necesita el mirror de
    /// CloudKit ⇒ hay que reabrir la app. Vive DENTRO de este cover a propósito: un cover propio sería una
    /// presentación nueva colgando del anchor de `ContentView` (matriz de readiness, regla (3) de
    /// Presentaciones) para enseñar dos párrafos; aquí es un step más del contenedor que ya está montado.
    case mirrorRelaunch
}

struct WelcomeFlowContainer: View {
    /// Step inicial. Para flujo normal `.hero`; para casos como "back" desde
    /// InviteRecovery (rama C → vuelve al Chooser) se pasa `.chooser`.
    let initialStep: WelcomeFlowStep

    var onSelectBranch: (WelcomeChooserView.Branch) -> Void
    /// Sub-elección de "Ya tengo una cuenta" (también el resultado del bypass).
    var onSelectExistingOption: (WelcomeAccountChoiceLogic.ExistingOption) -> Void
    /// "Soy nuevo" con la opción PRIVADA elegida (también el resultado del bypass, que es el
    /// recorrido de producción de hoy).
    var onSelectPrivateAccount: () -> Void
    /// A5: "Soy nuevo" con la opción NUBE elegida ⇒ alta born-cloud (consent → sign-in → claim →
    /// par → relanzamiento). El destino es el MISMO cover que la re-entrada, con `Entry.bornCloud`.
    var onSelectCloudAccount: () -> Void
    /// ADR 2026-09-09 §10: el faro de iCloud-KV dice que este Apple ID YA tiene cuenta nube ⇒ «Soy nuevo»
    /// ENCAMINA a entrar con ella, y la pantalla de destino ofrece «Crear otra cuenta» (paso 6). El
    /// argumento es el método según el faro; `nil` = el faro no lo sabe.
    var onBeaconRoutesToCloudSignIn: (CloudSignInProvider?) -> Void
    /// **Bienvenida 2.3 (Y23-02):** «Entrar con Google / Apple» de la vitrina. Un botón por proveedor que crea o entra
    /// según exista la cuenta: la entrada a la cuenta con `Entry.unified`, que verifica siempre.
    var onSelectUnifiedAccess: (CloudSignInProvider) -> Void = { _ in }
    /// G3: «Crear mi primer grupo» con la puerta ya CONFIRMADA abierta (canal encendido y sin datos de
    /// otro humano en el device). El container no comprueba nada aquí: eso es del step `.groupsGate`, que
    /// es el único que puede llamarlo.
    ///
    /// Bienvenida 2.3 (Y23-06): lleva el camino elegido —crear un grupo o «Solo crear mi cuenta»— y el proveedor que la
    /// persona tocó en la puerta de Grupos, para que la hoja de inicio de sesión de Grupos no se lo vuelva a preguntar.
    /// Los dos van EXPLÍCITOS en cada salida: un estado aparte que heredara el del intento anterior es el defecto que
    /// la review cazó en el propósito de la puerta.
    var onSelectGroupsOrganizer: (_ accountOnly: Bool, _ provider: CloudSignInProvider?) -> Void
    /// R2: el destino elegido necesita el mirror y este proceso montó neutro ⇒ el container va a su step
    /// terminal y ContentView PERSISTE el destino para retomarlo tras el relanzamiento. Se separa en dos
    /// responsabilidades porque el container no debe tocar `UserDefaults` ni los flags de onboarding.
    var onNeedsMirrorRelaunch: (WelcomeMirrorRelaunchLogic.Destination) -> Void
    /// Mitad 2 del paso 5 · la vuelta al neutro de la puerta de Grupos armó el borrado. **No es un
    /// `Destination` más y por eso no pasa por `leaveWelcome`**: aquí el relanzamiento no lo pide el
    /// destino elegido sino el borrado que acaba de armarse, y el terminal que lo cuenta es el del cierre
    /// de sesión, que vive fuera de este cover. El container solo reenvía: persistir el destino y cerrar
    /// el Welcome es de `ContentView`, por la misma razón que el callback de arriba.
    /// Recibe el propósito del step que armó el borrado: es lo que decide qué destino se persiste para el
    /// arranque siguiente —el alta del organizador o la invitación— y, en el segundo caso, que el par
    /// `{groupID, token}` cruce el wipe.
    var onGroupsGateNeutralReturnArmed: (WelcomeGroupsGateView.Purpose) -> Void
    /// La puerta del INVITADO abrió: cerrar el Welcome y retomar el join del grupo que se nombra. Separado
    /// de `onSelectGroupsOrganizer` porque son dos destinos distintos del mismo step, y **no pasa por
    /// `leaveWelcome`**: no hay `Destination` que elegir ni mirror que evaluar — el dispositivo acaba de
    /// quedar neutro a propósito, o nunca dejó de estarlo.
    ///
    /// El `groupID` VIAJA en el callback y no lo lee `ContentView` de un estado suyo: así no hay un segundo
    /// sitio donde el propósito pueda quedarse desfasado respecto al step que se está pintando.
    var onGroupsGateInviteProceed: (String) -> Void
    /// **La puerta de la entrada con otra cuenta abrió** (opción B, 2026-11-10): el teléfono ya no tiene datos que dejar
    /// aparte, así que se vuelve a la entrada a la cuenta con el método que viaja. Como el del invitado, **no pasa por
    /// `leaveWelcome`**: el dispositivo acaba de quedar neutro a propósito y no hay espejo que evaluar.
    var onGroupsGateCloudAccountProceed: (_ provider: CloudSignInProvider, _ fromExistingChooser: Bool) -> Void
    /// G3: fetch VIVO del corpus local para la puerta (mismo closure que alimenta el guard cross-cuenta
    /// del sign-in de nube — un snapshot no vale, el mirror puede estar re-importando).
    var hasLocalDataNow: @MainActor @Sendable () -> Bool
    /// **Lo que el Welcome trata como datos de OTRA persona** (ticket
    /// `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`): sin la marca del aviso tardío es
    /// `hasLocalDataNow`; con ella, los grupos que el aviso conservó son de quien está delante y no cuentan. Lo leen la
    /// puerta del organizador y la pregunta del corpus del teléfono con mount neutro (`deviceCorpusGate`). El borrado
    /// del teléfono ya decidido (`.freshStartDeviceWipe`) sigue con `hasLocalDataNow`: ahí se pregunta qué queda.
    var welcomeDeviceDataNow: @MainActor @Sendable () -> Bool
    /// **La misma lectura, con «no se pudo leer» aparte**, y solo para la puerta privada (ticket
    /// `private-gate-device-notice-has-no-forward-exit`): allí un error de lectura enseñaba «Ya hay datos» con borrar o
    /// volver. El resto de consumidores sigue con `welcomeDeviceDataNow`, que falla cerrado a propósito.
    var welcomeDeviceDataReading: @MainActor @Sendable () -> WelcomePrivateICloudGateLogic.DeviceDataReading
    /// Paso 4: el borrado del corpus de iCloud. Vive en `ContentView` —es quien tiene el `modelContext`,
    /// y el borrado tiene que llevarse también las filas que el espejo hubiera bajado ya—; el container
    /// solo lo reenvía a la puerta.
    var performICloudCorpusWipe: @MainActor () async -> String?
    /// El borrado del corpus que ya está en el TELÉFONO, con su purga del dominio de Grupos y su sello de
    /// handover. Vive en `ContentView` por lo mismo que el de arriba, y es OTRO callback y no un
    /// parámetro de aquél porque sus dos consumidores no coinciden: éste solo lo usa el Welcome, y la
    /// activación de Yala completo —que comparte la puerta— jamás debe borrar lo local.
    var performDeviceCorpusWipe: @MainActor () async -> String?

    /// Desde qué pantalla se abrió Restaurar, para que su «Volver» vuelva allí (UX 2.2 · L6-11).
    var onRestoreOrigin: (WelcomeFlowStep) -> Void
    /// De qué pantalla se abrió «¿Cómo empiezas?», cada vez que se abre (card mgaj). `ContentView` lo guarda y lo devuelve
    /// en `groupsChooserOrigin` al volver a montar el Welcome tras «Pega tu enlace» o el inicio de sesión de crear grupo.
    var onGroupsChooserOrigin: (WelcomeFlowStep) -> Void
    /// Y23-06 · la puerta de la vitrina y el proveedor tocado en la de Grupos, cada vez que cambian: `ContentView` los
    /// guarda y los devuelve al re-montar el cover (tras «Pega tu enlace» o una cancelación de la rama de Grupos), igual
    /// que `groupsChooserOrigin`. Sin esto, volver dejaba «Mis finanzas» y perdía «Solo crear mi cuenta» (review).
    var onGroupsProvider: (CloudSignInProvider?) -> Void
    var onShowcaseDoor: (WelcomeShowcaseLogic.Door) -> Void

    @State private var step: WelcomeFlowStep = .hero
    /// De qué pantalla se abrió el 2.º nivel de grupos, y por tanto a dónde vuelve su «Volver»: la fila del elector o la
    /// pregunta de pie de «Es mi primera vez» (propuesta B, 24-oct). Lo escribe cada productor al abrirlo; la vuelta
    /// desde la puerta de crear no lo toca. Si el cover se re-monta, arranca con el que `ContentView` guardó (card mgaj:
    /// volver de «Pega tu enlace» subía un nivel de más, porque caía siempre al elector).
    @State private var groupsChooserOrigin: WelcomeFlowStep
    /// Lo mismo para «¡Hola de nuevo!»: la abre la fila del elector o la pregunta de pie del 2.º nivel de grupos (card
    /// 2osn), y su «Volver» devuelve a la que la abrió (`WelcomeBackStepLogic.existingChooserOrigin`).
    @State private var existingChooserOrigin: WelcomeFlowStep = .chooser

    /// La puerta de la vitrina en pantalla (Y23-06): volver de una entrada de Grupos deja la de Grupos.
    @State private var showcaseDoor: WelcomeShowcaseLogic.Door = .finances
    /// Y23-06 · el proveedor que se tocó en la puerta de Grupos. Lo escribe CADA apertura del 2.º nivel de Grupos (el
    /// tocado, o `nil` si se llegó por otro sitio), así que nunca se hereda el de un intento anterior.
    @State private var groupsProvider: CloudSignInProvider?
    /// Y23-06 · el camino que abrió la puerta de crear: crear un grupo o «Solo crear mi cuenta». Lo escriben las dos
    /// filas antes de abrir la puerta; `nil` = nadie lo eligió en este Welcome (se montó ya en la puerta, tras reabrir), y
    /// entonces vale lo guardado (`WelcomeGroupsOrganizerResume`).
    @State private var organizerAccountOnly: Bool?
    /// De dónde se abrió la puerta privada: el sub-elector «Elige dónde guardar tus datos» o la vitrina. Lo escribe la
    /// única puerta de entrada (`handleNewOption(.privateAccount)`); al re-montar el cover arranca en la vitrina.
    @State private var privateGateOpenedFromNewChooser = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        initialStep: WelcomeFlowStep = .hero,
        onSelectBranch: @escaping (WelcomeChooserView.Branch) -> Void,
        onSelectExistingOption: @escaping (WelcomeAccountChoiceLogic.ExistingOption) -> Void,
        onSelectPrivateAccount: @escaping () -> Void,
        onSelectCloudAccount: @escaping () -> Void,
        onSelectGroupsOrganizer: @escaping (Bool, CloudSignInProvider?) -> Void,
        onBeaconRoutesToCloudSignIn: @escaping (CloudSignInProvider?) -> Void,
        onSelectUnifiedAccess: @escaping (CloudSignInProvider) -> Void = { _ in },
        onNeedsMirrorRelaunch: @escaping (WelcomeMirrorRelaunchLogic.Destination) -> Void,
        onGroupsGateNeutralReturnArmed: @escaping (WelcomeGroupsGateView.Purpose) -> Void,
        onGroupsGateCloudAccountProceed: @escaping (CloudSignInProvider, Bool) -> Void,
        onGroupsGateInviteProceed: @escaping (String) -> Void,
        hasLocalDataNow: @escaping @MainActor @Sendable () -> Bool,
        welcomeDeviceDataNow: @escaping @MainActor @Sendable () -> Bool,
        welcomeDeviceDataReading: @escaping @MainActor @Sendable () -> WelcomePrivateICloudGateLogic.DeviceDataReading,
        performICloudCorpusWipe: @escaping @MainActor () async -> String?,
        performDeviceCorpusWipe: @escaping @MainActor () async -> String?,
        onRestoreOrigin: @escaping (WelcomeFlowStep) -> Void = { _ in },
        groupsChooserOrigin: WelcomeFlowStep = .chooser,
        onGroupsChooserOrigin: @escaping (WelcomeFlowStep) -> Void = { _ in },
        groupsProvider: CloudSignInProvider? = nil,
        onGroupsProvider: @escaping (CloudSignInProvider?) -> Void = { _ in },
        showcaseDoor: WelcomeShowcaseLogic.Door = .finances,
        onShowcaseDoor: @escaping (WelcomeShowcaseLogic.Door) -> Void = { _ in }
    ) {
        self._groupsProvider = State(initialValue: groupsProvider)
        self.onGroupsProvider = onGroupsProvider
        self._showcaseDoor = State(initialValue: showcaseDoor)
        self.onShowcaseDoor = onShowcaseDoor
        self.onRestoreOrigin = onRestoreOrigin
        self.onSelectUnifiedAccess = onSelectUnifiedAccess
        self.onGroupsChooserOrigin = onGroupsChooserOrigin
        self._groupsChooserOrigin = State(initialValue: groupsChooserOrigin)
        self.initialStep = initialStep
        self.onSelectBranch = onSelectBranch
        self.onSelectExistingOption = onSelectExistingOption
        self.onSelectPrivateAccount = onSelectPrivateAccount
        self.onSelectCloudAccount = onSelectCloudAccount
        self.onBeaconRoutesToCloudSignIn = onBeaconRoutesToCloudSignIn
        self.onSelectGroupsOrganizer = onSelectGroupsOrganizer
        self.onNeedsMirrorRelaunch = onNeedsMirrorRelaunch
        self.onGroupsGateNeutralReturnArmed = onGroupsGateNeutralReturnArmed
        self.onGroupsGateInviteProceed = onGroupsGateInviteProceed
        self.onGroupsGateCloudAccountProceed = onGroupsGateCloudAccountProceed
        self.hasLocalDataNow = hasLocalDataNow
        self.welcomeDeviceDataNow = welcomeDeviceDataNow
        self.welcomeDeviceDataReading = welcomeDeviceDataReading
        self.performICloudCorpusWipe = performICloudCorpusWipe
        self.performDeviceCorpusWipe = performDeviceCorpusWipe
        self._step = State(initialValue: initialStep)
    }

    /// A dónde vuelve «Volver» desde la puerta, según su propósito.
    private func groupsGateBackStep(_ purpose: WelcomeGroupsGateView.Purpose) -> WelcomeFlowStep {
        guard case .enterCloudAccount(_, let fromExistingChooser) = purpose else { return .groupsChooser }
        return fromExistingChooser ? WelcomeBackStepLogic.existingBranchOrigin(options: visibleExistingOptions) : .chooser
    }

    private var visibleExistingOptions: [WelcomeAccountChoiceLogic.ExistingOption] {
        Self.liveVisibleExistingOptions
    }

    /// Las entradas de «Ya tengo una cuenta» que se pintan hoy. Estático para que `ContentView` sepa a qué step
    /// vuelve un «atrás» desde Restaurar o desde la entrada a la nube (UX 2.2 · L6-3 y L6-11) con el MISMO
    /// predicado que decide si se enseña el sub-chooser — dos copias de los tres términos es como divergen.
    static var liveVisibleExistingOptions: [WelcomeAccountChoiceLogic.ExistingOption] {
        // `-uitest-cloud-chooser` (opt-in EXPLÍCITO, sesión 2): destapa las cards cloud bajo
        // uitest SOLO para el XCUITest del chooser — el resto de uitest queda byte-idéntico
        // (bypass a restore intacto). `remoteCloudEnabled` (DIFERIDOS #34): kill-switch de la
        // ENTRADA; bajo uitest/DEV sin fetch el default es ON (byte-idéntico), y si el fetch
        // aterriza con la vista abierta se lee en el siguiente render (sin live-update — asumido).
        WelcomeAccountChoiceLogic.visibleExistingOptions(
            isConfigured: CloudBackendConfig.isConfigured,
            isUITest: SwiftDataConfiguration.isUITesting && !UITestHooks.forceCloudChooser,
            remoteCloudEnabled: CloudRemoteFlags.cloudModeEnabled)
    }

    /// A4: espejo EXACTO de los argumentos del existing (mismo opt-in de uitest, mismo kill-switch)
    /// más los dos términos propios del born-cloud: la constante COMPILADA (hoy `true`) y el
    /// sub-flag remoto de la elección. Desde el paso 8 los lee `WelcomeNewOptionsGate`, que comparte con la
    /// activación de Yala completo: el chooser es el mismo y su gate también tiene que serlo.
    private var visibleNewOptions: [WelcomeAccountChoiceLogic.NewOption] {
        WelcomeNewOptionsGate.live
    }

    /// El encaminamiento por faro (ADR §10) va a la MISMA pantalla que la card `.cloudSignIn` del
    /// sub-chooser de "Ya tengo cuenta" ⇒ su disponibilidad se DERIVA de ahí en vez de re-escribir
    /// los tres términos, que es como dos gates que deberían coincidir empiezan a divergir.
    private var cloudEntryAvailable: Bool {
        visibleExistingOptions.contains(.cloudSignIn)
    }

    /// ¿La apertura de una invitación tapa un paso con trabajo en vuelo? (Los de pura navegación los sustituye.)
    private var coversStepWithInviteOpening: Bool {
        InviteOpeningState.shared.isOpening && !step.isPlainNavigation
    }

    var body: some View {
        ZStack {
            // **«Abriendo tu invitación…» SUSTITUYE a los pasos de pura navegación** (card z81w): en el Hero y los
            // selectores no hay nada en vuelo, y taparlos no basta — medido con `axe describe-ui` en iOS 27.0, con el paso
            // debajo `accessibilityHidden` y transparente, «Empezar» seguía en el árbol de accesibilidad. En un paso con
            // trabajo en vuelo (una puerta midiendo o borrando) no se desmonta nada: la capa de abajo lo tapa.
            if InviteOpeningState.shared.isOpening && step.isPlainNavigation {
                WelcomeInviteOpeningView()
                    .transition(.opacity)
            } else {
            switch step {
            // **Bienvenida 2.3 (Y23-01): la vitrina es el primer nivel**, y pinta los dos pasos que lo eran —el Hero de
            // «Empezar» y el elector de tres tarjetas—. Así toda vuelta que ya existía al elector (los «Volver» de las
            // puertas y entradas, el respaldo del cover de `ContentView`) aterriza aquí sin tocar a sus productores.
            case .hero, .chooser:
                WelcomeShowcaseView(
                    initialDoor: showcaseDoor,
                    providersAvailable: providerAccessAvailable,
                    onAccess: { access, door in handleShowcaseAccess(access, from: door) },
                    onDoorChange: { door in
                        showcaseDoor = door
                        onShowcaseDoor(door)
                    }
                )
                .transition(.opacity)
            case .groupsChooser:
                WelcomeGroupsChooserView(
                    // G3: la card de crear ya está cableada y por tanto se pinta. Su handler NO sale del
                    // cover: abre la puerta, que es el step siguiente. El portal se cruza más tarde, y
                    // solo si la puerta abre.
                    onCreate: {
                        organizerAccountOnly = false
                        WelcomeGroupsOrganizerResume.remember(.init(accountOnly: false, provider: groupsProvider))
                        chooseGroupsPath(.altaCaminoGrupoCrear) { goTo(.groupsGate(purpose: .createGroup)) }
                    },
                    onJoin: {
                        chooseGroupsPath(.altaCaminoGrupoUnirse) {
                            leaveWelcome(to: .inviteRecovery) { onSelectBranch(.invite) }
                        }
                    },
                    // Y23-06 · «Solo crear mi cuenta»: la misma puerta que crear; la rama termina en Grupos vacío.
                    onAccountOnly: groupsProvider == nil ? nil : {
                        organizerAccountOnly = true
                        WelcomeGroupsOrganizerResume.remember(.init(accountOnly: true, provider: groupsProvider))
                        chooseGroupsPath(.altaCaminoGrupoCrear) { goTo(.groupsGate(purpose: .createGroup)) }
                    },
                    onBack: { goTo(groupsChooserOrigin) },
                    // Card 2osn: «¿Ya tienes una cuenta? Entra aquí» va por la MISMA puerta que «Ya tengo una cuenta» del
                    // elector (bypass incluido), y su «Volver» devuelve aquí. Card x5tm: «Empezar» aterriza en Grupos.
                    onSignIn: {
                        WelcomeGroupsDoorLanding.arm()
                        handleExistingBranch()
                    }
                )
                .transition(.opacity)
            case .groupsGate(let purpose):
                WelcomeGroupsGateView(
                    purpose: purpose,
                    // Re-envuelto en vez de reenviado: pasar la property directa convierte un valor de
                    // función no-Sendable y avisa (`may introduce data races`). El closure nuevo nace ya en
                    // este contexto y no cruza ninguna frontera.
                    // El detector del WELCOME, no el entero: los grupos que conservó el aviso tardío son de quien está
                    // delante (`groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`).
                    //
                    // **Salvo la entrada con otra cuenta, que mide con el detector ENTERO**: es el mismo que su guard
                    // cross-cuenta (`WelcomeCloudSignInView.hasLocalDataNow`). Con el del Welcome, unos grupos conservados
                    // que el guard sí cuenta harían que esta puerta dejara pasar y el guard volviera a mandar aquí: un bucle.
                    hasLocalDataNow: {
                        purpose.isCloudAccountEntry ? hasLocalDataNow() : welcomeDeviceDataNow()
                    },
                    onProceed: {
                        // El destino del `.proceed` lo decide el propósito, y por eso la rama del invitado
                        // NO pasa por `leaveWelcome`: aquel evalúa si el destino elegido necesita el mirror
                        // y aquí no hay destino que elegir — quien viene por una invitación va a su join,
                        // sobre un dispositivo que acaba de quedar neutro o que nunca dejó de estarlo.
                        if case .enterCloudAccount(let provider, let fromExistingChooser) = purpose {
                            onGroupsGateCloudAccountProceed(provider, fromExistingChooser)
                        } else if let groupID = purpose.invitedGroupID {
                            onGroupsGateInviteProceed(groupID)
                        } else {
                            // Tras «Vuelve a abrir Yala» el Welcome nace en la puerta sin lo elegido: lo trae el disco.
                            let path = WelcomeGroupsOrganizerResume.path(
                                chosenAccountOnly: organizerAccountOnly, provider: groupsProvider,
                                stored: WelcomeGroupsOrganizerResume.load())
                            WelcomeGroupsOrganizerResume.forget()
                            // En una línea con el portal: lo exige el escáner de R2 (`NeutralMountRelaunchZeroTests`).
                            leaveWelcome(to: .groupsOrganizer) { onSelectGroupsOrganizer(path.accountOnly, path.provider) }
                        }
                    },
                    // La entrada con otra cuenta vuelve a donde se abrió: «¡Hola de nuevo!» (o su bypass), o el chooser si
                    // llegó por el faro o desde Grupos, como hacía el «Volver» del bloqueo.
                    onBack: {
                        if purpose == .createGroup { WelcomeGroupsOrganizerResume.forget() }
                        goTo(groupsGateBackStep(purpose))
                    },
                    onNeutralReturnArmed: { onGroupsGateNeutralReturnArmed(purpose) }
                )
                .transition(.opacity)
            case .existingChooser:
                // vb1f (opción A): el faro ordena las entradas y marca la del método con que se creó la cuenta. Se lee
                // al pintar, con el mismo adaptador que encamina «Soy nuevo».
                // Desde la puerta de Grupos, sin iCloud ni la nota del faro (E13 del recorrido del 13-nov). La marca de la
                // puerta y no solo el origen: al volver de la entrada a la cuenta el contenedor se monta de nuevo y el
                // origen guardado aquí se pierde; la marca sigue puesta hasta que se elige otra entrada.
                let order = WelcomeNewBranchRouter.existingOrder(
                    beacon: CloudBeacon(), options: visibleExistingOptions,
                    fromGroupsDoor: WelcomeGroupsDoorLanding.isArmed || existingChooserOrigin == .groupsChooser)
                WelcomeExistingChooserView(
                    options: order.options,
                    usedOnThisDevice: order.usedOnThisDevice,
                    onSelect: { option in handleExistingOption(option) },
                    onBack: { goTo(existingChooserOrigin) },
                    // La pregunta de pie («¿Es tu primera vez en Yala?») entra por la MISMA puerta que la card
                    // «Es mi primera vez» del Chooser: el faro se consulta igual y el bypass también.
                    onStartNew: { handleNewBranch() }
                )
                .transition(.opacity)
            case .newChooser:
                WelcomeNewChooserView(
                    options: visibleNewOptions,
                    onSelect: { option in handleNewOption(option) },
                    onBack: { goTo(.chooser) },
                    // Propuesta B: «¿Solo vienes a dividir gastos? Empieza por aquí» lleva al MISMO 2.º nivel que la fila
                    // de grupos del elector, y su «Volver» devuelve aquí.
                    onStartGroups: { openGroupsChooser(from: .newChooser) }
                )
                .transition(.opacity)
            case .privateICloudGate:
                WelcomePrivateICloudGateView(
                    onProceed: {
                        leaveWelcome(to: .privateOnboarding) { onSelectPrivateAccount() }
                    },
                    // La tercera salida del aviso. Se delega en `handleExistingOption` en vez de cruzar el
                    // portal aquí: ese helper YA es el que traduce «restaurar» a su `Destination`, y
                    // escribir la traducción por segunda vez es como divergen dos caminos que deben acabar
                    // en la misma pantalla.
                    // **Y retira el arm del borrado antes de irse.** «Traer mis datos» es la voluntad
                    // expresada DESPUÉS de haberlo pedido, que es el mismo criterio con el que
                    // `presentNextOnboardingScreen` hace ganar al destino pendiente sobre el arm. Sin
                    // esto, quien sale por aquí tras un borrado fallido restaura su histórico y el
                    // arranque siguiente se lo borra entero sin preguntar: con el espejo ya adjunto esta
                    // salida NO relanza, así que no hay destino pendiente que arrastre el arm consigo.
                    onRestore: {
                        StorageModePersistence.clearICloudCorpusWipeArm()
                        handleExistingOption(.restoreICloud)
                    },
                    // Cancelar → la elección privado / nube, que es de donde vino: con bypass nunca vio el
                    // sub-chooser, así que mandarlo ahí sería enseñarle una pantalla nueva al retroceder.
                    onBack: { goTo(privateGateOrigin) },
                    performWipe: performICloudCorpusWipe,
                    // **El Welcome SÍ pregunta por el corpus del teléfono.** Es la otra mitad del aviso de
                    // datos existentes: con el mount neutro, esta rama sale por el relanzamiento y nunca
                    // llega al `onSelectPrivateAccount` que lo levantaba. El fetch va VIVO —el mismo
                    // closure que alimenta el guard cross-cuenta— porque el espejo puede estar
                    // re-importando mientras esta pantalla está montada.
                    // Los dos RE-ENVUELTOS y no reenviados: pasar las properties directas convierte
                    // valores de función no-Sendable y avisa (`may introduce data races`). Las closures
                    // nuevas nacen ya en este contexto y no cruzan ninguna frontera — mismo remedio que
                    // `hasLocalDataNow` en el step de la puerta de Grupos.
                    deviceCorpus: deviceCorpusGate,
                    // **En el Welcome se sigue**: quien llega aquí acaba de elegir «privado» y todavía no
                    // ha pedido borrar nada, así que no hay ningún borrado que declarar. No poder
                    // preguntarle a iCloud jamás bloquea (ADR §9) y sin esta salida la pantalla sería un
                    // camino muerto: las otras dos ramas del chooser también necesitan red. El testigo
                    // aplaza la validación al primer arranque en que se pueda hacer.
                    unverifiedExit: .proceedWatchingTheMirror,
                    // **El borrado a medias lo termina el aviso tardío**: su «Terminar de borrar» usa el alcance que este
                    // borrado apuntó al entrar —`.handover`, o `.importedRows` con los grupos que conservó un aviso
                    // anterior—. Salir lo deja escrito en vez de olvidar que iCloud ya quedó vacío.
                    halfwayWipe: .leaveForLateNotice
                )
                .transition(.opacity)
            case .freshStartDeviceWipe:
                WelcomePrivateICloudGateView(
                    // Borrado y subida hechos: sigue por el mismo portal que la puerta, que vuelve a mirar si hay datos y
                    // ya no los hay.
                    onProceed: {
                        leaveWelcome(to: .privateOnboarding) { onSelectPrivateAccount() }
                    },
                    // Inalcanzable: `.wipeDevice` no mide iCloud, así que nunca enseña «traer mis datos». Se cablea al
                    // mismo sitio que la puerta para no dejar un closure vacío que un cambio futuro volvería alcanzable.
                    onRestore: {
                        StorageModePersistence.clearICloudCorpusWipeArm()
                        handleExistingOption(.restoreICloud)
                    },
                    onBack: { goTo(privateGateOrigin) },
                    // Re-envuelto y no reenviado, como `deviceCorpus`: pasar la property directa avisa (`may introduce
                    // data races`). La entrada `.wipeDevice` no llega a usarlo: no mide iCloud.
                    performWipe: { await performICloudCorpusWipe() },
                    // **Con el corpus del teléfono SIEMPRE**, y no con `deviceCorpusGate`, que lo pide solo con el mount
                    // neutro: aquí el borrado ya se decidió en el alert del shell, que es el camino del mount que espeja.
                    // El borrado es `performDeviceCorpusWipe`, el mismo del alert más la espera del import y la subida.
                    deviceCorpus: .init(read: { hasLocalDataNow() ? .present : .none },
                                        wipe: { await performDeviceCorpusWipe() }),
                    unverifiedExit: .proceedWatchingTheMirror,
                    // Mismo Welcome y mismo borrado que la puerta de arriba. Esta entrada no borra iCloud, así que no
                    // llega a dejar la zona a medias; se declara igual para no dejar un default que un cambio heredaría.
                    halfwayWipe: .leaveForLateNotice,
                    entry: .wipeDevice
                )
                .transition(.opacity)
            case .mirrorRelaunch:
                WelcomeMirrorRelaunchView()
                    .transition(.opacity)
                    // Telemetría (card 4b7h): se le pidió reabrir en pleno alta. El destino ya está guardado: quien lleva a
                    // este paso lo escribe antes.
                    .onAppear {
                        if let asked = MetricsUseFeature.relaunchAsked(
                            destination: WelcomePendingDestinationStore.peek()) {
                            MetricsService.used(asked)
                        }
                    }
            }
            }
        }
        // **En los demás pasos, «Abriendo tu invitación…» los tapa sin desmontarlos** (card z81w, 2026-10-20): ni se tocan
        // ni se ven, y vuelven tal cual si vence el techo (`InviteOpeningLogic.ceiling`).
        .opacity(coversStepWithInviteOpening ? 0 : 1)
        .allowsHitTesting(!coversStepWithInviteOpening)
        .accessibilityHidden(coversStepWithInviteOpening)
        .overlay {
            if coversStepWithInviteOpening {
                WelcomeInviteOpeningView()
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: InviteOpeningState.shared.isOpening)
        // **El step inicial manda AUNQUE el cover ya esté montado, y sin esto se ignoraba en silencio.**
        //
        // `@State` se inicializa una sola vez por identidad de la vista, así que un productor que escriba
        // `welcomeFlowInitialStep` mientras este cover está en pantalla no movía nada. Hasta hoy no se
        // notaba porque los cinco productores venían de sitios donde el cover estaba BAJADO. El sexto
        // —el drain del intent de la puerta del invitado— no: `dismissWelcomeChainForSupersedingIntent`
        // baja `showWelcomeFlow` y el `case` lo vuelve a subir en la MISMA vuelta síncrona, así que
        // SwiftUI no renderiza entre las dos escrituras, el cover nunca se desmonta y el step pedido se
        // perdía. El invitado se quedaba mirando el Hero con su invitación viva y sin pantalla que la
        // retomara.
        //
        // Es seguro para todos los demás porque **este valor solo se escribe para navegar**: los catorce
        // escritores de `welcomeFlowInitialStep` van seguidos de `showWelcomeFlow = true` (medido). No es
        // un dato que se actualice por su cuenta.
        .onChange(of: initialStep) { _, new in
            guard step != new else { return }
            step = new
        }
        .task {
            // DIFERIDOS #34: refresh del remote-config en la ENTRADA (fresh install pre-onboarding
            // puede no tener cache del boot todavía). Min-interval 6 h.
            // Bajo uitest NO se toca red (hermeticidad — los getters ya devuelven el default).
            guard !SwiftDataConfiguration.isUITesting else { return }
            await RemoteConfigClient.shared.refreshIfDue()
        }
    }

    /// **R2 · el único portal de salida del Welcome.** Toda elección que abandona este cover pasa por aquí,
    /// y aquí se decide si antes hay que reabrir la app.
    ///
    /// Está en el CONTAINER y no en los callbacks de `ContentView` por una razón concreta: los destinos se
    /// producen en SEIS sitios (las dos cards del sub-chooser de grupos —«Tengo una invitación» directa y
    /// «Crear mi primer grupo» a través de su puerta—, el sub-chooser existente, el encaminamiento por faro
    /// y las dos cards del sub-chooser nuevo), varios de ellos con bypass, y repartir la comprobación por
    /// los seis es exactamente cómo divergen. Con un portal único, añadir una salida nueva obliga a nombrar
    /// su `Destination`.
    ///
    /// G2 (2026-08-11) movió el primero de nivel: lo producía la card `.invite` del chooser y ahora lo
    /// produce la card de unirse DENTRO del step de grupos. El `Destination` es el MISMO —`.inviteRecovery`,
    /// con su misma fila `requiresMirror`— así que el invitado no pierde nada; lo que cambia es que
    /// `hasShownWelcomeChooser` deja de marcarse al tapear la card de nivel 1, igual que ya pasaba con las
    /// otras dos ramas cuando muestran su 2º nivel.
    ///
    /// G3 (2026-08-11) añadió el sexto, `.groupsOrganizer`, y es el único que pasa por una PUERTA: la card
    /// de crear no llama aquí, va al step `.groupsGate` y es él quien cruza el portal si —y solo si— el
    /// canal está encendido y el device no tiene datos de otro humano.
    ///
    /// Eran SEIS hasta el 2026-08-11 por otra razón: el alert «Detectamos tu cuenta» tenía el suyo
    /// (`.restoreICloud`), y se fue entero con el alert cuando la reentrada pasó a ser decisión del usuario.
    private func leaveWelcome(to destination: WelcomeMirrorRelaunchLogic.Destination,
                              proceed: () -> Void) {
        // **L6-2 · «Restaurar» sin iCloud entra sin reabrir**: Restaurar dirá «Activa iCloud para continuar» en el acto,
        // y si la persona lo enciende y vuelve a buscar, es Restaurar quien pide reabrir (`WelcomeRestoreRelaunchLogic`).
        // «Sin iCloud» es sin CUENTA, no sin iCloud Drive (card 6a12): con Drive apagado se reabre y se restaura. Si
        // CloudKit aún no contestó, se entra sin reabrir y Restaurar le pregunta antes de decidir.
        guard WelcomeMirrorRelaunchLogic.shouldRelaunch(
            destination: destination,
            mountedDecision: SwiftDataConfiguration.personalStoreMountedDecision),
              !WelcomeRestoreRelaunchLogic.skipsRelaunch(
                destination: destination,
                iCloudAccountPresent: iCloudSyncService.shared.hasICloudAccount) else {
            proceed()
            return
        }
        onNeedsMirrorRelaunch(destination)
        goTo(.mirrorRelaunch)
    }

    /// "Ya tengo una cuenta": con una sola opción visible (prod DARK / uitest) hace
    /// bypass directo — comportamiento idéntico al flujo restore de hoy; con ambas,
    /// muestra el 2º nivel.
    private func handleExistingBranch() {
        // El bypass mira las mismas opciones que se pintarían: desde la puerta de Grupos, sin «Restaurar desde iCloud».
        let options = WelcomeAccountChoiceLogic.existingOptions(
            visibleExistingOptions, fromGroupsDoor: step == .groupsChooser)
        if let single = WelcomeAccountChoiceLogic.bypass(options) {
            handleExistingOption(single)
        } else {
            existingChooserOrigin = WelcomeBackStepLogic.existingChooserOrigin(openedFrom: step)
            goTo(.existingChooser)
        }
    }

    /// R2: el sub-chooser de "Ya tengo una cuenta" y su bypass comparten portal. Solo `restoreICloud`
    /// necesita el mirror; las dos entradas a la cuenta nube montan el mismo store que el neutro ya es.
    ///
    /// **«Restaurar» retira también el borrado a medias** (ticket `private-gate-leave-after-a-halfway-wipe-forgets-the-zone`,
    /// review adversarial). Quien sale de la puerta tras un borrado a medias y elige traer sus datos se queda con lo que hay
    /// en el teléfono: es la voluntad expresada DESPUÉS, el mismo criterio con el que se retira el arm. Con la marca viva,
    /// el arranque le ofrecería «Terminar de borrar» sobre lo que acaba de elegir conservar. Aquí y no en cada `onRestore`:
    /// este es el portal por el que pasan las tres entradas a Restaurar del Welcome.
    private func handleExistingOption(_ option: WelcomeAccountChoiceLogic.ExistingOption) {
        // Embudo del alta (telemetría propia): el camino elegido, antes de puertas y relanzamientos.
        MetricsService.used(option == .restoreICloud ? .altaCaminoRestaurar : .altaCaminoEntrar)
        let destination: WelcomeMirrorRelaunchLogic.Destination
        switch option {
        case .restoreICloud:
            // Restaurar no termina en «Empezar»: la puerta de Grupos no tiene dónde aterrizar (card x5tm).
            WelcomeGroupsDoorLanding.disarm()
            StorageModePersistence.clearICloudCorpusWipeLeftHalfway()
            onRestoreOrigin(WelcomeBackStepLogic.restoreOrigin(openedFrom: step))
            // Desde «¡Hola de nuevo!» o la puerta de Grupos la persona aún no eligió traer nada: Restaurar le pregunta. Desde
            // la puerta de iCloud privado la marca ya la encendió su «Traer mis datos» (`RestoreBringChoiceStore`).
            if step != .privateICloudGate { RestoreBringChoiceStore.clear() }
            destination = .restoreICloud
        case .cloudSignIn, .googleSignIn: destination = .cloudSignIn
        }
        leaveWelcome(to: destination) { onSelectExistingOption(option) }
    }

    /// "Soy nuevo" (A4). **El faro se consulta ANTES de ofrecer nada** —encaminar es el default del ADR
    /// §10— y, por tanto, antes de que `ContentView` limpie las prefs residuales del fresh-start: ese
    /// orden es el contrato. Medido el 2026-08-09: `OnboardingResetHelper.safeKeysToClear` son SOLO
    /// `userName` y `defaultCurrencyCode`, así que la limpieza no toca las `yala.cloud.*` del faro — no
    /// hay bug ahí, y el orden se respeta igual para que siga sin haberlo.
    ///
    /// **Encaminar ya no es decidir** (paso 6): la pantalla a la que lleva `.cloudSignIn` ofrece «Crear
    /// otra cuenta», que vuelve a este container en `.newChooser` —el chooser ENTERO, sin bypass—. Esa
    /// vuelta no pasa por aquí a propósito: el faro la volvería a encaminar.
    ///
    /// Con una sola opción visible NO se muestra pantalla intermedia: en producción (percent
    /// remoto en 0) y bajo uitest el recorrido es byte-idéntico al de hoy.
    private func handleNewBranch() {
        switch WelcomeNewBranchRouter.route(
            beacon: CloudBeacon(),
            cloudEntryAvailable: cloudEntryAvailable,
            options: visibleNewOptions
        ) {
        case .cloudSignIn(let provider):
            MetricsService.used(.altaCaminoEntrar)
            leaveWelcome(to: .cloudSignIn) { onBeaconRoutesToCloudSignIn(provider) }
        case .single(let option):
            handleNewOption(option)
        case .chooser:
            goTo(.newChooser)
        }
    }

    /// **Preguntar por el corpus del teléfono, pero SOLO cuando este camino se va a saltar el alert.**
    ///
    /// El predicado es el MISMO que decide el relanzamiento, y eso no es una coincidencia que convenga
    /// perder de vista — son las dos caras del hueco que este término cierra:
    ///
    ///  · **`shouldRelaunch == true`** (mount neutro): el portal sale por `onNeedsMirrorRelaunch` y
    ///    `onSelectPrivateAccount` **no corre**, así que el alert de datos existentes de
    ///    `startFreshPrivateOnboarding` no se levanta. Aquí hace falta este aviso, o no hay ninguno.
    ///  · **`shouldRelaunch == false`**: el portal llama a `proceed()`, corre `onSelectPrivateAccount` y
    ///    el alert de siempre hace su trabajo. Preguntar aquí sería enseñar DOS avisos del mismo hecho.
    ///
    /// **Y hay una segunda razón, más dura, que obliga a que sea este predicado y no otro**
    /// (`.claude/rules/swiftdata-cloudkit.md`, «ARCHIVOS, nunca FILAS»): el borrado que cuelga de este
    /// aviso quita FILAS. Con `NSPersistentCloudKitContainer` montado, los deletes se quedan en la History
    /// y el espejo los EXPORTA — vaciaría el iCloud de la persona en todos sus dispositivos. Un mount
    /// neutro es `cloudKitDatabase: .none` explícito: no hay espejo que pueda exportar nada, y es
    /// exactamente el caso en el que este término se enciende. El daño no es teórico: con la red caída la
    /// sonda devuelve `.failed`, el aviso saldría igual (es lo correcto: lo de aquí se cuenta sin red) y
    /// el espejo exportaría los deletes en cuanto volviera la conexión.
    private var deviceCorpusGate: WelcomePrivateICloudGateView.DeviceCorpus? {
        guard WelcomeMirrorRelaunchLogic.shouldRelaunch(
            destination: .privateOnboarding,
            mountedDecision: SwiftDataConfiguration.personalStoreMountedDecision) else { return nil }
        // El detector del WELCOME: con los grupos que conservó el aviso tardío, no se pregunta por ellos — el borrado que
        // cuelga de aquí los purga y sella (`groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`).
        return .init(read: { welcomeDeviceDataReading() },
                     wipe: { await performDeviceCorpusWipe() })
    }

    /// De dónde vino quien está en la puerta de iCloud, y por tanto a dónde lo devuelve su «volver».
    /// Es el MISMO término que `handleNewBranch` usa para decidir si enseña el sub-chooser: con bypass no
    /// hubo 2º nivel y el origen es el chooser de primer nivel. Se RE-DERIVA en el «volver» en vez de
    /// capturarse al entrar: así no hay un segundo sitio donde escribir la condición.
    /// Bienvenida 2.3 · a dónde vuelve la puerta privada: a la vitrina si se abrió desde «Entrar con mi iCloud», al
    /// sub-elector si se abrió desde él (review adversarial: el «volver» derivado mandaba a quien venía de la vitrina a
    /// «Elige dónde guardar tus datos», una pantalla que no vio y que ofrece el alta vieja).
    private var privateGateOrigin: WelcomeFlowStep {
        privateGateOpenedFromNewChooser ? .newChooser : .chooser
    }

    private var newBranchOriginStep: WelcomeFlowStep {
        WelcomeAccountChoiceLogic.bypass(visibleNewOptions) == nil ? .newChooser : .chooser
    }

    /// Embudo del alta: apunta el camino de Grupos y sigue.
    private func chooseGroupsPath(_ path: MetricsUseFeature, then next: () -> Void) {
        MetricsService.used(path)
        next()
    }

    private func handleNewOption(_ option: WelcomeAccountChoiceLogic.NewOption) {
        // Embudo del alta (telemetría propia): el camino elegido, antes de puertas y relanzamientos.
        MetricsService.used(option == .privateAccount ? .altaCaminoPrivada : .altaCaminoNube)
        switch option {
        case .privateAccount:
            privateGateOpenedFromNewChooser = step == .newChooser
            // **Paso 4 · esta rama ya no sale directa por el portal: pasa por la puerta.** Hasta el
            // 2026-09-10 iba a `leaveWelcome(.privateOnboarding)`, y con el mount neutro eso persiste el
            // destino y **NO llama a `onSelectPrivateAccount`** — el único callback que consultaba «¿hay
            // datos?». Resultado medido en device el 2026-09-09: instalación fresca + iCloud con meses de
            // histórico → pantalla de reinicio CIEGA, y al reabrir el onboarding completo montándose
            // encima mientras el espejo bajaba el corpus viejo por debajo.
            //
            // La puerta no sustituye al portal, va DELANTE: su `onProceed` es el mismo
            // `leaveWelcome(to: .privateOnboarding)` de siempre, con su relanzamiento. Lo que cambia es que
            // ya no se cruza sin haber preguntado a iCloud (ADR §9, punto 4).
            //
            // R2: es «Soy nuevo» sin nube, y el que paga el relanzamiento que el alta nube deja de pagar
            // — el reparto que la Opción C aprueba. **Dejó de ser el bypass de producción**: con el percent
            // de la elección nube EN 100 (medido el 2026-09-09) el sub-chooser SÍ se muestra en prod y esta
            // rama es una de sus dos salidas, no la única. Sigue siendo camino ÚNICO donde el percent no
            // llega: device sin snapshot fetcheado (fail-closed), bajo UITest, y si se vuelve el percent a 0.
            goTo(.privateICloudGate)
        case .cloudAccount:
            // A5: el alta born-cloud. El stub explícito de A4 (`showBornCloudPendingAlert`) queda
            // BORRADO en este mismo commit, no silenciado — era una promesa con fecha.
            // R2: pasa por el portal igual que los demás, y sale sin relanzar — que es el chip entero.
            leaveWelcome(to: .cloudAccount) { onSelectCloudAccount() }
        }
    }

    /// Los botones de proveedor de la vitrina solo se ofrecen si la entrada a la cuenta de Yala está disponible: es el
    /// MISMO predicado que la tarjeta de «Ya tengo una cuenta» (kill-switch remoto incluido). Sin ella, la vitrina deja
    /// solo iCloud, en vez de dos botones que no llevan a ninguna parte.
    private var providerAccessAvailable: Bool { cloudEntryAvailable }

    /// **Bienvenida 2.3 · los tres accesos de la vitrina** (Y23-01, Y23-03, Y23-06).
    ///
    /// · iCloud → la puerta privada de siempre (`handleNewOption(.privateAccount)`): revisa iCloud y, con datos, ofrece
    ///   «Traer mis datos»; sin datos, reabre y sigue a la conversación.
    /// · Google o Apple desde «Mis finanzas» → la entrada única (Y23-02), que VERIFICA SIEMPRE si ese acceso ya tiene
    ///   cuenta (`GET /account/exists`): con cuenta, «¿Cargamos tus datos y entramos?»; sin ella, «Vamos a crear tu
    ///   cuenta» con el consentimiento de la nube en la misma hoja.
    /// · Google o Apple desde Grupos → los caminos de Grupos.
    private func handleShowcaseAccess(_ access: WelcomeShowcaseLogic.Access, from door: WelcomeShowcaseLogic.Door) {
        // Una entrada nueva desde la vitrina deja de ser la de «Entra aquí» de Grupos (card x5tm).
        WelcomeGroupsDoorLanding.disarm()
        switch (access, door) {
        case (.iCloud, _):
            handleNewOption(.privateAccount)
        case (.google, .finances):
            enterWithProvider(.google)
        case (.apple, .finances):
            enterWithProvider(.apple)
        case (.google, .groups):
            openGroupsChooser(from: .hero, provider: .google)
        case (.apple, .groups):
            openGroupsChooser(from: .hero, provider: .apple)
        }
    }

    /// Y23-02 · el acceso único. Mismo portal y mismo `Destination` que las entradas a la cuenta de «Ya tengo una
    /// cuenta» (no necesitan el espejo), y la misma telemetría del embudo.
    private func enterWithProvider(_ provider: CloudSignInProvider) {
        MetricsService.used(.altaCaminoEntrar)
        leaveWelcome(to: .cloudSignIn) { onSelectUnifiedAccess(provider) }
    }

    /// Abre el 2.º nivel de grupos apuntando de dónde se vino (`WelcomeBackStepLogic.groupsChooserOrigin`).
    private func openGroupsChooser(from origin: WelcomeFlowStep, provider: CloudSignInProvider? = nil) {
        groupsProvider = provider
        onGroupsProvider(provider)
        groupsChooserOrigin = WelcomeBackStepLogic.groupsChooserOrigin(openedFrom: origin)
        onGroupsChooserOrigin(groupsChooserOrigin)
        goTo(.groupsChooser)
    }

    private func goTo(_ next: WelcomeFlowStep) {
        guard step != next else { return }
        // El mismo fundido que el cover entre los pasos y la entrada a la cuenta (card feer): no desplaza nada, así que
        // vale también con «Reducir movimiento».
        withAnimation(.easeInOut(duration: WelcomeCoverContentLogic.crossfadeSeconds)) {
            step = next
        }
    }
}

extension WelcomeFlowStep {
    /// Pasos sin nada en vuelo, que «Abriendo tu invitación…» puede sustituir sin cancelar ningún trabajo (card z81w).
    var isPlainNavigation: Bool {
        switch self {
        case .hero, .chooser, .existingChooser, .newChooser, .groupsChooser: return true
        default: return false
        }
    }
}
