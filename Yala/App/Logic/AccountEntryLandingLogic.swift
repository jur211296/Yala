//
//  AccountEntryLandingLogic.swift
//  Yala
//
//  Lo que pasa al entrar en una cuenta de Yala desde la bienvenida (recorrido del iPhone 14, 13-nov; ticket
//  `panel-and-groups-show-data-on-entry`): que las pantallas se enteren de los datos que baja la nube, que el Panel espere
//  con su esqueleto en vez de enseñar S/ 0, y que quien entró por la puerta de Grupos aterrice en Grupos.
//

import Foundation

// MARK: - Lo que baja la nube refresca las pantallas a la vista

/// El aviso del motor de la nube tras un tirón con cambios (`.cloudSyncAppliedRemoteChanges`).
///
/// Hasta el 2026-11-13 solo marcaba «hay cambios pendientes», y lo pendiente se aplica al volver a primer plano o al
/// aparecer una vista. Tras «¡Tu cuenta está lista!» los datos de la cuenta llegan justo en ese tirón, con el Panel ya
/// pintado: se quedaba en S/ 0 y Registros en «Sin registros» hasta cambiar de pestaña o cerrar Yala (card c8i9). Con la
/// app delante se aplica en el acto (`dataVersion`), y todas las pantallas montadas recargan; sin ella, espera a volver.
@MainActor
enum RemoteChangesFanOut {
    static func receive(isApplicationActive: Bool) {
        receive(isApplicationActive: isApplicationActive, session: .shared)
    }

    static func receive(isApplicationActive: Bool, session: SessionState) {
        session.markRemoteChangePending()
        guard isApplicationActive else { return }
        session.applyPendingChangesIfNeeded()
    }
}

// MARK: - El Panel espera a la cuenta con su esqueleto

/// «Si los datos de verdad no están listos, un spinner, nunca un Panel en cero» (Jürgen, 13-nov, card c8i9).
///
/// La espera empieza solo si el Panel carga VACÍO (sin ninguna cuenta) con el motor de la nube activo y sin su primer
/// tirón: es la entrada a una cuenta, o un teléfono que la está bajando. Una vez empezada sigue hasta que el tirón
/// termina aunque ya hayan llegado cuentas, para no enseñar datos a medias. Con el teléfono que no consigue App Attest el
/// motor no baja nada (`CloudHydrationLogic`), y no se espera. El techo evita el esqueleto para siempre sin red: pasado,
/// el Panel enseña lo que haya hasta que el tirón termine.
nonisolated enum PanelAccountDataWait: Equatable {
    case idle
    case waiting(since: Date)
    case gaveUp

    static let ceiling: TimeInterval = 60

    var isWaiting: Bool {
        if case .waiting = self { return true }
        return false
    }

    /// - Parameter justEnteredAccount: la persona acaba de tocar «Empezar» al entrar en su cuenta
    ///   (`AccountEntryPanelWait`). Medido en el iPhone 14 el 16-nov (card c8i9, barrido final de 2.3): al tocarlo ya habían
    ///   llegado 2 de sus 6 cuentas y ningún movimiento, así que «sin cuentas» no encendía la espera y el Panel pintaba S/ 0
    ///   y «Crear categorías» 8 s. Con la entrada recién hecha se espera aunque haya cuentas.
    /// - Parameter engineWaitsForSignIn: el motor está parado hasta que se vuelva a iniciar sesión
    ///   (`SyncSignInBannerLogic.engineWaitsForSignIn`). Ahí no baja nada hasta que la persona entre, así que esperar solo
    ///   tapaba el Panel —y su aviso de «Iniciar sesión»— 60 s en cada arranque (bugs de cuenta nube, 2026-11-25).
    func next(
        hasAccounts: Bool,
        cloudEngineActive: Bool,
        firstPullCompleted: Bool,
        attestVerdictIsTerminal: Bool,
        engineWaitsForSignIn: Bool = false,
        justEnteredAccount: Bool = false,
        now: Date
    ) -> PanelAccountDataWait {
        let engineStillBringing = cloudEngineActive && !firstPullCompleted && !attestVerdictIsTerminal
            && !engineWaitsForSignIn
        guard engineStillBringing else { return .idle }
        switch self {
        case .idle:
            return hasAccounts && !justEnteredAccount ? .idle : .waiting(since: now)
        case .waiting(let since):
            return now.timeIntervalSince(since) >= Self.ceiling ? .gaveUp : self
        case .gaveUp:
            return .gaveUp
        }
    }
}

/// La entrada a la cuenta que acaba de terminar con «Empezar» (card c8i9, barrido final de 2.3). La arma
/// `onFinishedToApp` y la consume la espera del Panel en cuanto empieza a esperar. Vive en memoria y caduca con el techo
/// de la espera: si el Panel no llega a cargar en ese rato, una carga posterior no enseña el esqueleto por una entrada vieja.
@MainActor
enum AccountEntryPanelWait {
    private(set) static var armedAt: Date?

    static func arm(now: Date = .now) { armedAt = now }

    static func disarm() { armedAt = nil }

    /// `true` mientras la entrada sea reciente: menos de `PanelAccountDataWait.ceiling` desde que se armó.
    static func isArmed(now: Date = .now) -> Bool {
        guard let armedAt else { return false }
        return now.timeIntervalSince(armedAt) < PanelAccountDataWait.ceiling
    }
}

// MARK: - Quien entra por la puerta de Grupos aterriza en Grupos

/// La bienvenida pierde la puerta por la que se entró en cuanto pasa a «¡Hola de nuevo!»: «Entra aquí» de «¿Cómo
/// empiezas?» va por la misma entrada que «Ya tengo una cuenta», y «Empezar» llevaba al Panel personal (card x5tm). La
/// puerta se apunta al tocar «Entra aquí» y la consume «Empezar». Cualquier otra entrada de la vitrina la retira. Vive en
/// memoria a propósito: si Yala se cierra a mitad, aterriza en el Panel, como antes.
@MainActor
enum WelcomeGroupsDoorLanding {
    private(set) static var isArmed = false

    static func arm() { isArmed = true }

    static func disarm() { isArmed = false }

    /// `true` una sola vez tras `arm()`.
    static func consume() -> Bool {
        defer { isArmed = false }
        return isArmed
    }
}

// MARK: - El esqueleto del Panel con la forma de quien ya tiene datos

/// Qué esqueleto pinta el Panel mientras carga (Jürgen, 28-nov-2026). El esqueleto es una copia redactada del Panel tal
/// como está, y antes de la primera carga el Panel está vacío: quien usa Yala a diario veía al abrir el bloque rosado de
/// «Crea tu primera cuenta». Esta marca recuerda solo si la última carga terminó con cuentas o registros —un `Bool`,
/// sin ningún dato personal— y con ella el Panel pinta la forma de un Panel con filas (`PanelDataShapeSkeleton`).
///
/// Se corrige sola: una carga sin nada la apaga. Tras «Vaciar datos» el primer arranque puede enseñar una vez la forma con
/// filas antes del Panel vacío, y se acepta. Bajo XCUITest no se lee del disco (`-uitest-reset` no limpia todos los
/// `UserDefaults`): se pide con `-uitest-skeleton-had-data`, y sin él sale el esqueleto de siempre.
enum PanelSkeletonMemory {
    static let key = "panel.skeleton.hadDataOnLastLoad"

    /// La regla: hay forma de Panel con datos si la carga terminó con alguna cuenta o algún registro.
    static func hadData(accountCount: Int, transactionCount: Int) -> Bool {
        accountCount > 0 || transactionCount > 0
    }

    static func read(_ defaults: UserDefaults = .standard) -> Bool {
        if UITestHooks.isActive { return ProcessInfo.processInfo.arguments.contains("-uitest-skeleton-had-data") }
        return defaults.bool(forKey: key)
    }

    /// `-uitest-panel-skeleton-hold`: deja el esqueleto puesto para medirlo y capturarlo (la carga dura milisegundos).
    static var holdsForUITest: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains("-uitest-panel-skeleton-hold")
    }

    /// Solo escribe si cambia: corre en cada carga del Panel.
    static func record(accountCount: Int, transactionCount: Int, defaults: UserDefaults = .standard) {
        let value = hadData(accountCount: accountCount, transactionCount: transactionCount)
        guard defaults.bool(forKey: key) != value || defaults.object(forKey: key) == nil else { return }
        defaults.set(value, forKey: key)
    }
}
