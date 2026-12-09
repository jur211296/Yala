//
//  ReturningUserBeginnerTips.swift
//  Yala
//
//  Quien vuelve por «Ya tengo una cuenta» con sus datos no ve los tips de principiante.
//
//  Decisión de Jürgen (2026-10-22, card «Quien entra por "Ya tengo una cuenta" vuelve a ver todos los tips»): el
//  criterio es **llegar con datos**. Si su iCloud o su cuenta en la nube trae al menos un movimiento, las guías de cada
//  pestaña y los tours de principiante se dan por vistos; si llega vacío, los ve como alguien nuevo.
//
//  Por qué en dos tiempos: la entrada (`completeOnboardingAsRestoreSkip`, restaurar con datos o adoptar una cuenta de
//  la nube) termina cuando los datos pueden estar todavía bajando. Al entrar se apunta la hora (`armOnReentry`); y
//  quien tenga ocasión de enseñar un tip —el arranque, cada vuelta a primer plano, cada guía al aparecer, el tour de
//  Ajustes— pregunta antes si ya llegó algo de ANTES de esa hora (`settleIfPending`). «De antes» es lo que distingue
//  lo que la persona trajo de lo que apunta ella misma después: su primer gasto en una cuenta vacía no apaga los tips.
//  Pasados 7 días sin que llegue nada, se deja de preguntar.
//
//  **Segundo teléfono, opción S2 de Jürgen (tutoriales 2.4, parte 3, 8-dic-2026): las guías se deducen de los datos.**
//  Medido por qué volvieron «Arma tu Panel», «Tus gráficas viven en Más» y la guía de Ajustes el 13-nov
//  (`docs/qa/recorrido-bienvenida-2026-11-13`, escenario E01): no faltaba ninguna de esas marcas. La restauración de iCloud
//  con datos pero sin el resumen completo pasa por las tres preguntas de la bienvenida y termina como un alta nueva
//  (`ContentView.onboardingCover` → `.freshInstall`): no apunta la vuelta y marca la instalación como nueva, así que salían
//  Primeros pasos y las guías. Y con la vuelta apuntada, las guías salían igual mientras los datos bajaban. Tres cambios:
//
//  1. **Todas las marcas.** Faltaban cuatro guías de pantalla (`accountForm`, `categoriesSettings`, `tagsSettings`,
//     `favoritesManage`). Las guías de `PlaceGuide` no guardan marca propia: las de cada paso salen solo con Primeros
//     pasos (que se retira aquí) y la de «días después» tiene la suya (`LaterChartsGuideLogic.shownKey`, en la lista).
//  2. **Mientras bajan los datos, ninguna guía.** Al apuntar la vuelta, las marcas que faltaban se ponen ya y se anotan
//     (`heldKey`). Si llegan datos, se quedan; si la cuenta llega vacía, se devuelven y la persona ve las guías como
//     alguien nuevo: en cuanto la nube termina su primera bajada (o a los 60 s en iCloud, que restaura antes de entrar),
//     o a los 7 días.
//  3. **El camino del 13-nov, deducido del dato.** En una instalación nueva de 2.3, un registro creado antes del primer
//     arranque de Yala en este teléfono (`reviewFirstLaunchDate`, que el arranque escribe una vez y los borrados conservan)
//     solo puede venir de otro teléfono. Se resuelve igual que una vuelta con datos. Lo de abrir la vuelta en ese camino
//     es una línea en `ContentView` que queda propuesta aparte.
//
//  El estado de los tips es local (`UserDefaults` y TipKit) y los borrados lo reinician
//  (`DataWipeService.removeUserPreferenceKeys`); por eso volvían a salir tras reinstalar o cerrar sesión.
//

import Foundation
import SwiftData

enum ReturningUserBeginnerTips {

    /// La hora de la entrada por «Ya tengo una cuenta» que aún no se ha resuelto. Ausente = nada pendiente.
    static let pendingKey = "beginnerTips.reentryPendingSince"

    /// Las marcas que se pusieron al apuntar la vuelta, para devolverlas si la cuenta llega vacía.
    static let heldKey = "beginnerTips.reentryHeldKeys"

    /// Ya se resolvió por los datos que trajo (por cualquiera de los dos caminos): no se vuelve a deducir, así «Volver a ver
    /// las guías» de «Aprende Yala» las devuelve de verdad.
    static let settledByDataKey = "beginnerTips.broughtDataSettled"

    /// El primer arranque de Yala en este teléfono. Lo escribe `ReviewPromptService.recordFirstLaunchIfNeeded` (clave
    /// privada allí; `CloudSessionRetirement.priorInstallEvidenceKeys` la lee igual, por su nombre).
    static let firstLaunchKey = "reviewFirstLaunchDate"

    /// Las guías contextuales de cada pestaña (`ContextualGuideBanner`), las mismas que reinicia un borrado. Todas las que
    /// se cierran con «Entendido»; `budgetFilterInfo` es informativa (sin X) y no tiene marca.
    static let guideIDs = ["panel", "trends", "categories", "records", "budgets", "scheduled",
                           "accounts", "transaction", "comparative", "cashflow", "insights", "inbox",
                           "budgetEditor", "scheduledEditor",
                           // Tutoriales 2.4, parte 3: las cuatro que faltaban.
                           "accountForm", "categoriesSettings", "tagsSettings", "favoritesManage"]

    /// Los tours y avisos de principiante que no son guías.
    static let tourKeys = ["hasSeenSettingsTour", "hasSeenCashFlowSetupTour", "hasSeenCashFlowTableTour",
                           "hasSeenChatContextHint", AppPreferences.Keys.hasSeenTodayFXCoachMark,
                           // «Días después» (Y23-15): quien vuelve con datos ya sabe dónde están sus gráficas.
                           LaterChartsGuideLogic.shownKey]

    /// Todas las marcas de «visto» que se ponen a quien vuelve con datos.
    static var seenKeys: [String] { guideIDs.map { "guide.\($0).dismissed" } + tourKeys }

    /// Tras la entrada, 7 días esperando a que lleguen los datos; después se deja de preguntar.
    static let patience: TimeInterval = 7 * 24 * 3600

    /// Con la bajada ya terminada y nada traído, cuánto se espera aún antes de dar la cuenta por vacía.
    static let emptyAccountHold: TimeInterval = 60

    /// Margen contra un reloj movido: un registro cuenta como de otro teléfono si es de una hora antes del primer arranque.
    static let firstLaunchMargin: TimeInterval = 3600

    enum Decision: Equatable {
        /// Llegó algo de antes de la entrada: los tips de principiante se dan por vistos.
        case markSeen
        /// Aún no llegó nada: se vuelve a preguntar más tarde (y las guías siguen apartadas).
        case keepWaiting
        /// La cuenta llegó vacía: ve los tips como alguien nuevo.
        case giveUp
        /// No hay ninguna entrada pendiente.
        case nothingPending
    }

    /// - Parameter downloadSettled: la bajada de la cuenta ya terminó (la nube hizo su primer tirón; en iCloud la
    ///   restauración termina antes de entrar). Sin datos y con la bajada hecha, la cuenta se da por vacía pasado
    ///   `emptyAccountHold`.
    static func decide(pendingSince: Date?, broughtData: Bool, now: Date, downloadSettled: Bool = false) -> Decision {
        guard let pendingSince else { return .nothingPending }
        if broughtData { return .markSeen }
        let waited = now.timeIntervalSince(pendingSince)
        if waited > patience { return .giveUp }
        if downloadSettled && waited >= emptyAccountHold { return .giveUp }
        return .keepWaiting
    }

    /// La entrada por «Ya tengo una cuenta» acaba de terminar. Una entrada nueva sustituye a la anterior. Las marcas que
    /// faltaban se ponen ya, para que ninguna guía salga mientras bajan los datos, y se anotan para devolverlas si la cuenta
    /// llega vacía.
    static func armOnReentry(now: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(now.timeIntervalSince1970, forKey: pendingKey)
        var held = Set(defaults.stringArray(forKey: heldKey) ?? [])
        for key in seenKeys where !defaults.bool(forKey: key) {
            defaults.set(true, forKey: key)
            held.insert(key)
        }
        defaults.set(held.sorted(), forKey: heldKey)
    }

    /// Si hay una entrada pendiente y ya llegó algún movimiento anterior a ella, marca los tips como vistos y retira
    /// «Primeros pasos». Sin entrada pendiente, prueba el otro camino (un registro de antes del primer arranque en una
    /// instalación nueva). Barato sin nada que hacer: lecturas de `UserDefaults`.
    ///
    /// **«Primeros pasos» también** (card ds09, 2026-10-28): en el 2.º iPhone de Jürgen salió «1 de 7» tras volver por «Ya
    /// tengo una cuenta» con el 1.º en 7 de 7. Su progreso es local, como el de los tips, y el borrado lo reinicia
    /// (`SetupChecklistManager.resetAll`); el criterio es el mismo —llegar con datos—, así que se resuelve en el mismo sitio.
    /// `dismissSetupChecklist` se inyecta para que los tests no escriban en el `UserDefaults` del proceso; `nil` es el de verdad.
    /// `downloadSettled` y `isFreshInstall`, igual: `nil` leen el motor y la marca de verdad.
    @MainActor
    @discardableResult
    static func settleIfPending(context: ModelContext, now: Date = .now, defaults: UserDefaults = .standard,
                                dismissSetupChecklist: (() -> Void)? = nil,
                                downloadSettled: Bool? = nil,
                                isFreshInstall: Bool? = nil)
        -> Decision {
        #if DEBUG
        armForUITestIfAsked(now: now, defaults: defaults)
        if uiTestHoldsTheDownload, defaults.object(forKey: pendingKey) != nil { return .keepWaiting }
        #endif
        guard let raw = defaults.object(forKey: pendingKey) as? Double else {
            return settleFromFirstLaunch(context: context, defaults: defaults, dismissSetupChecklist: dismissSetupChecklist,
                                         isFreshInstall: isFreshInstall ?? TabBarDefaultsMigration.isFreshInstall(defaults: defaults))
        }
        let since = Date(timeIntervalSince1970: raw)
        guard let broughtData = hasRecord(createdBefore: since, in: context) else { return .keepWaiting }
        let decision = decide(pendingSince: since, broughtData: broughtData, now: now,
                              downloadSettled: downloadSettled ?? liveDownloadSettled())
        switch decision {
        case .markSeen:
            markEverythingSeen(defaults: defaults, dismissSetupChecklist: dismissSetupChecklist)
            defaults.removeObject(forKey: pendingKey)
        case .giveUp:
            // Llegó vacía: lo que se apartó al entrar vuelve a salir.
            for key in defaults.stringArray(forKey: heldKey) ?? [] { defaults.removeObject(forKey: key) }
            defaults.removeObject(forKey: heldKey)
            defaults.removeObject(forKey: pendingKey)
        case .keepWaiting, .nothingPending:
            break
        }
        return decision
    }

    // MARK: - El camino del 13-nov

    /// Restaurar de iCloud por las tres preguntas termina como un alta nueva, sin vuelta apuntada. Si en una instalación
    /// nueva de 2.3 hay un registro creado antes del primer arranque de Yala en este teléfono, vino de otro: se resuelve
    /// como una vuelta con datos. Una sola vez (`settledByDataKey`).
    @MainActor
    private static func settleFromFirstLaunch(context: ModelContext, defaults: UserDefaults,
                                              dismissSetupChecklist: (() -> Void)?, isFreshInstall: Bool) -> Decision {
        guard isFreshInstall, !defaults.bool(forKey: settledByDataKey), firstLaunchDeductionAllowed,
              let firstLaunch = defaults.object(forKey: firstLaunchKey) as? Date
        else { return .nothingPending }
        guard hasRecord(createdBefore: firstLaunch.addingTimeInterval(-firstLaunchMargin), in: context) == true
        else { return .nothingPending }
        markEverythingSeen(defaults: defaults, dismissSetupChecklist: dismissSetupChecklist)
        return .markSeen
    }

    /// Bajo XCUITest los datos sembrados no dicen nada del primer arranque: la deducción se apaga, salvo en la prueba del
    /// segundo teléfono.
    private static var firstLaunchDeductionAllowed: Bool {
        !UITestHooks.isActive || ProcessInfo.processInfo.arguments.contains(uiTestSecondPhoneArg)
    }

    // MARK: - Piezas

    @MainActor
    private static func markEverythingSeen(defaults: UserDefaults, dismissSetupChecklist: (() -> Void)?) {
        for key in seenKeys { defaults.set(true, forKey: key) }
        defaults.removeObject(forKey: heldKey)
        defaults.set(true, forKey: settledByDataKey)
        if let dismissSetupChecklist { dismissSetupChecklist() } else { SetupChecklistManager.shared.dismissCompleted() }
    }

    /// `nil` si no se pudo leer el almacén.
    @MainActor
    private static func hasRecord(createdBefore date: Date, in context: ModelContext) -> Bool? {
        var descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.createdAt < date })
        descriptor.fetchLimit = 1
        do {
            return try context.fetchCount(descriptor) > 0
        } catch {
            #if DEBUG
            print("ReturningUserBeginnerTips: Error leyendo los movimientos: \(error)")
            #endif
            return nil
        }
    }

    /// En la nube, la primera bajada terminó; en iCloud la restauración termina antes de entrar (la espera mínima basta).
    @MainActor
    private static func liveDownloadSettled() -> Bool {
        CloudSyncFlags.storageMode == .cloud ? SyncQuiescenceCoordinator.shared.hasCompletedFirstPull : true
    }

    // MARK: - XCUITest

    /// `-uitest-second-phone`: finge la entrada en un segundo teléfono con la cuenta ya con datos (todo lo sembrado cuenta
    /// como traído). `-uitest-second-phone-waiting`: la misma entrada con la bajada todavía en curso durante todo el
    /// proceso (la decisión se queda en «seguir esperando»: lo que se prueba es que, esperando, ninguna guía sale; la
    /// decisión la fijan las pruebas unitarias). Se apunta una vez por proceso. No toca `UITestHooks`.
    static let uiTestSecondPhoneArg = "-uitest-second-phone"
    static let uiTestSecondPhoneWaitingArg = "-uitest-second-phone-waiting"

    #if DEBUG
    @MainActor private static var armedForUITest = false

    @MainActor
    private static func armForUITestIfAsked(now: Date, defaults: UserDefaults) {
        guard !armedForUITest, UITestHooks.isActive else { return }
        let args = ProcessInfo.processInfo.arguments
        let waiting = args.contains(uiTestSecondPhoneWaitingArg)
        guard waiting || args.contains(uiTestSecondPhoneArg) else { return }
        armedForUITest = true
        // Con datos: la entrada «después» de todo lo sembrado, así todo cuenta como traído. Bajando: la entrada es ahora.
        armOnReentry(now: waiting ? now : now.addingTimeInterval(24 * 3600), defaults: defaults)
    }

    @MainActor private static var uiTestHoldsTheDownload: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(uiTestSecondPhoneWaitingArg)
    }
    #endif
}
