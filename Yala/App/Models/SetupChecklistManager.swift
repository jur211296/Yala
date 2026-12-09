//
//  SetupChecklistManager.swift
//  Yala
//
//  Manages «Primeros pasos» for new users: the deck of seven steps (Y23-05, bienvenida 2.3), what is done or skipped,
//  the steps already done by the data, and when the card shows (in progress / completed / expired).
//

import Foundation
import UIKit
import SwiftData

@MainActor
@Observable
final class SetupChecklistManager {

    // MARK: - Singleton

    static let shared = SetupChecklistManager()

    // MARK: - Storage Keys

    private enum Keys {
        static let collapsed = "setup.collapsed"
        static let collapsedAtSession = "setup.collapsedAtSession"
        static let completedAll = "setup.completedAll"
        static let completedAllDate = "setup.completedAllDate"
        static let completedDismissed = "setup.completedDismissed"
        static let isNewInstall = "setup.isNewInstall"
        static let recordTutorialRunning = "setup.recordTutorial.running"
        /// Dijo «Sí, mostrarlo en el Panel» en el paso 3 o en el 4: la puerta del Panel progresivo abre Planificación.
        static let planningShownInPanel = "setup.panel.planningShown"
        /// Secciones que la persona encendió en «Configurar Panel» con el mazo a medias: la puerta las deja ver.
        static let sectionsOpenedByHand = "setup.panel.sectionsOpenedByHand"
        /// Registros que entraron con «Empieza con tu último mes» (Tutoriales y guías 2.4, parte 2): no cuentan para
        /// «Aprende a registrar».
        static let importedRecords = "setup.importedRecords"
        // Step keys: SetupStepID.storageKey ("setup.step.N.completed")
    }

    // MARK: - Constants

    /// Sessions between re-expand attempts when collapsed.
    private let reExpandInterval = 3
    /// Days after 8/8 completion before the card disappears.
    private let expirationDays = 3

    // MARK: - Observable State

    /// Completion state for each step.
    private(set) var stepCompleted: [SetupStepID: Bool] = [:]

    /// Pasos saltados con «Ahora no» (UX 2.2 · L5-2). No cuentan como hechos; sí cierran la lista.
    private(set) var stepSkipped: [SetupStepID: Bool] = [:]

    /// Whether the user has collapsed the card.
    private(set) var isCollapsed: Bool = false

    /// Whether every step is resolved: done, or skipped with «Ahora no» (UX 2.2 · L5-2).
    private(set) var isAllComplete: Bool = false

    /// Date when all steps were completed (nil if not yet).
    private(set) var completedAllDate: Date?

    /// Whether the user manually dismissed the completed banner.
    private(set) var isCompletedDismissed: Bool = false

    /// «Ahora no» en la oferta del mes gratis de la tarjeta final (opción C de Jürgen, 25-nov-2026): la oferta se pliega
    /// y la tarjeta sigue con su «Cerrar».
    private(set) var isCompletedOfferDeclined: Bool = false

    // MARK: - Computed

    /// Pasos del mazo hechos (las prácticas de voz y foto no cuentan).
    var completedCount: Int {
        SetupStepID.deck.count(where: { stepCompleted[$0] == true })
    }

    /// Pasos del mazo.
    var totalCount: Int {
        SetupStepID.deck.count
    }

    /// Progress fraction (0.0 to 1.0).
    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }

    /// Los pasos del mazo con su estado, en orden.
    var steps: [SetupStep] {
        SetupStepID.deck.map { id in
            let completed = stepCompleted[id] ?? false
            return SetupStep(id: id, isCompleted: completed, isSkipped: !completed && stepSkipped[id] == true)
        }
    }

    /// First step neither done nor skipped (the "current" one to highlight).
    var currentStep: SetupStep? {
        steps.first { !$0.isCompleted && !$0.isSkipped }
    }

    /// Si se saltó algún paso con «Ahora no»: el final de la lista ya no dice «¡Ya eres experto!» (UX 2.2 · L5-2).
    var hasSkippedSteps: Bool {
        SetupStepID.deck.contains { stepCompleted[$0] != true && stepSkipped[$0] == true }
    }

    /// El mazo (Y23-05): el paso actual adelante, su lugar («N de 7») y los dos siguientes por hacer asomando detrás.
    /// `nil` cuando ya no queda ninguno.
    var deck: SetupDeckLogic.Deck? {
        SetupDeckLogic.deck(order: SetupStepID.deck, isResolved: { isResolved($0) })
    }

    /// El mazo de Primeros pasos (Y23-05) es de las instalaciones que empezaron con la bienvenida de 2.3. A quien venía
    /// de 2.2 con la lista a medias no se le cambia por un mazo de siete pasos que no pidió ni puede plegar.
    var showsDeck: Bool {
        shouldShow && TabBarDefaultsMigration.isFreshInstall()
    }

    /// Primeros pasos está a medias: el mazo se ve y no está terminado.
    var isInProgress: Bool {
        showsDeck && !isAllComplete
    }

    /// Primeros pasos se ve en el Panel y está a medias: es lo que calla las guías, los coach tips y lo que el Panel aún no
    /// enseña (acuerdo de Jürgen del 19-nov-2026). Bajo `-uitest` el mazo se calla, salvo `-uitest-show-setup-deck`, y con
    /// él la puerta: así los tests de las guías siguen viéndolas.
    var isPrimerosPasosShown: Bool {
        (!UITestHooks.isActive || UITestHooks.showsSetupDeck) && isInProgress
    }

    /// Dijo «Sí, mostrarlo en el Panel» en el paso 3 o en el 4 (`PrimerosPasosPlanningCreator.showInPanel`).
    private(set) var isPlanningShownInPanel: Bool = false

    func markPlanningShownInPanel() {
        guard !isPlanningShownInPanel else { return }
        isPlanningShownInPanel = true
        UserDefaults.standard.set(true, forKey: Keys.planningShownInPanel)
    }

    /// Lo que la persona encendió en «Configurar Panel» con el mazo a medias (encargo de claridad, 6-dic-2026). Antes
    /// no salía hasta terminar Primeros pasos, aunque el interruptor quedara encendido.
    private(set) var sectionsOpenedByHand: Set<PanelSectionKind> = []

    /// Encender (o apagar) una sección en «Configurar Panel». Solo se apunta con el mazo a medias: fuera de él la puerta
    /// no oculta nada. Apagarla la quita aunque el mazo ya haya terminado, para no dejar un apunte viejo.
    func setSectionOpenedByHand(_ kind: PanelSectionKind, isVisible: Bool) {
        var next = sectionsOpenedByHand
        if isVisible {
            guard isPrimerosPasosShown else { return }
            next.insert(kind)
        } else {
            next.remove(kind)
        }
        guard next != sectionsOpenedByHand else { return }
        sectionsOpenedByHand = next
        UserDefaults.standard.set(PanelSectionKind.allCases.filter(next.contains).map(\.rawValue),
                                  forKey: Keys.sectionsOpenedByHand)
    }

    /// Lo que el Panel deja ver ahora (Panel progresivo).
    func panelGate() -> PrimerosPasosPanelGate {
        PrimerosPasosPanelGate.make(
            deckInProgress: isPrimerosPasosShown,
            accountStepResolved: isResolved(.firstAccount),
            recordStepResolved: isResolved(.firstExpense),
            planningShown: isPlanningShownInPanel,
            openedByHand: sectionsOpenedByHand)
    }

    /// Se está aprendiendo a registrar (paso 2): ahí se apuntan hasta cuatro registros de prueba.
    var isLearningToRecord: Bool {
        isInProgress && !isResolved(.firstExpense)
    }

    /// La llegada tranquila (Y23-05): en una instalación nueva de 2.3, mientras «Aprender a registrar» no esté hecho
    /// ni omitido, el mazo es la única acción del Panel. Después vuelven Nuevo registro, Voz, Foto y Yala IA, y el mazo
    /// va debajo.
    var isQuietArrival: Bool {
        isLearningToRecord
    }

    /// Whether the checklist card should be visible.
    /// Hidden for: existing users (pre-v1.2), or after all complete + expirationDays passed.
    var shouldShow: Bool {
        if isExistingUser { return false }
        if isCompletedDismissed { return false }

        if let date = completedAllDate {
            let daysSinceComplete = Calendar.current.dateComponents(
                [.day], from: date, to: .now
            ).day ?? 0
            return daysSinceComplete < expirationDays
        }
        return true
    }

    /// Whether this user existed before the checklist feature was introduced.
    /// True if they had a lastSeenAppVersion set (meaning they used a previous version).
    private var isExistingUser: Bool {
        // "setup.isNewInstall" is set during onboarding in v1.2+.
        // If it's not set, the user installed before this feature existed.
        !UserDefaults.standard.bool(forKey: Keys.isNewInstall)
    }

    /// Whether the completion celebration should show (just completed 8/8).
    var shouldShowCelebration: Bool {
        guard isAllComplete, let date = completedAllDate else { return false }
        // Show celebration only within the first 5 seconds of completion
        return Date.now.timeIntervalSince(date) < 5
    }

    /// Pending practice cleanup item (set by editors, consumed by PanelView or by Planning — UX 2.2 · L5-5).
    var pendingPracticeCleanup: PracticeCleanupItem?

    /// Toma la pregunta pendiente si es de uno de estos pasos (Planificación pregunta por el presupuesto y el pago al
    /// cerrar su editor, UX 2.2 · L5-5). La deja en su sitio si es de otro paso: esa la hace el Panel.
    func takePendingPracticeCleanup(for steps: Set<SetupStepID>) -> PracticeCleanupItem? {
        guard let pending = pendingPracticeCleanup, steps.contains(pending.stepID) else { return nil }
        pendingPracticeCleanup = nil
        return pending
    }

    /// Lo que pasa al completar «Primeros pasos»: la oferta de prueba (UX 2.2 · L1-12, `TrialOfferMomentLogic`).
    /// Inyectable porque el de producción escribe en `SessionState` y pide al router, y un test que complete la
    /// lista no debe dejar una oferta armada al resto de la suite.
    ///
    /// Y23-18: con el mazo, la oferta sube un momento después de la tarjeta «¡Primeros pasos completos!» (1,6 s; 0,2 s
    /// con Reducir movimiento), como en el prototipo.
    ///
    /// Desde la opción B de Jürgen (20-nov-2026) la oferta del mazo sale al terminar el paso 2
    /// (`TrialOfferMoments.noteRecordStepFinished`); aquí solo si aquella no se pidió nunca.
    var onAllStepsCompleted: () -> Void = {
        guard SetupChecklistManager.shared.showsDeck else {
            TrialOfferMoments.note(.setupChecklistCompleted)
            return
        }
        // Opción C (25-nov-2026): con la oferta dentro de la tarjeta final, la hoja no sube encima.
        guard SetupCompleteTrialOfferLogic.completionSubmitsSheetNow else { return }
        UserDefaults.standard.set(true, forKey: SetupCompleteTrialOfferLogic.pendingOfferKey)
        TrialOfferMoments.note(
            .setupChecklistCompleted,
            submitDelay: SetupCompleteTrialOfferLogic.offerDelay(reduceMotion: UIAccessibility.isReduceMotionEnabled))
    }

    // MARK: - Init

    private init() {
        loadState()
    }

    // MARK: - Public Methods

    /// El tutorial de «Aprender a registrar» (Y23-08 a Y23-10) está en marcha. Mientras dure, nada da por hecho el
    /// paso 2: ni el formulario al guardar, ni `autoDetect` al ver registros, ni las prácticas. Lo cierra el tutorial al
    /// terminar (`finishRecordTutorial`). Persistido: si iOS cierra Yala a mitad, el tutorial sigue donde iba.
    private(set) var isRecordTutorialRunning: Bool = false

    /// Empieza el tutorial del paso 2.
    func beginRecordTutorial() {
        isRecordTutorialRunning = true
        UserDefaults.standard.set(true, forKey: Keys.recordTutorialRunning)
    }

    /// Se cerró el tutorial sin probar ninguna manera: el paso 2 deja de estar retenido y sigue sin resolver.
    func cancelRecordTutorial() {
        isRecordTutorialRunning = false
        UserDefaults.standard.removeObject(forKey: Keys.recordTutorialRunning)
    }

    /// Termina el tutorial del paso 2: hecho si se guardó al menos un registro; si no, omitido.
    func finishRecordTutorial(savedAnyRecord: Bool) {
        isRecordTutorialRunning = false
        UserDefaults.standard.removeObject(forKey: Keys.recordTutorialRunning)
        if savedAnyRecord {
            markCompleted(.firstExpense)
        } else {
            markSkipped(.firstExpense)
        }
    }

    /// Mark a step as completed, optionally with a practice item for cleanup.
    func markCompleted(_ step: SetupStepID, practiceItem: PracticeCleanupItem? = nil) {
        guard stepCompleted[step] != true else { return }
        // Durante el tutorial del paso 2, sus registros (y las prácticas de voz y foto) no lo cierran ni piden «¿era de
        // prueba?» uno a uno: la hoja del final pregunta por todos a la vez (Y23-10).
        if isRecordTutorialRunning, Self.isHeldByRecordTutorial(step) { return }

        if let item = practiceItem {
            pendingPracticeCleanup = item
        }

        stepCompleted[step] = true
        stepSkipped[step] = false
        UserDefaults.standard.set(true, forKey: step.storageKey)
        UserDefaults.standard.removeObject(forKey: step.skippedStorageKey)
        // Telemetría del usuario nuevo (card 4b7h): el paso hecho y, si no viene «¿Era de prueba?», el primer registro,
        // presupuesto o pago que esperaba a saber si se quedaba.
        NewUserMetrics.stepCompleted(step, practicePending: practiceItem != nil)

        #if DEBUG
        print("SetupChecklist: Step \(step.rawValue) completed (\(completedCount)/\(totalCount))")
        #endif

        checkAllComplete()
    }

    /// Deshace un paso que se dio por hecho y no llegó a quedarse: la cuenta que «Empieza con tu último mes» crea al
    /// enseñar «Esto leí» se retira si la persona vuelve atrás o sale sin guardar (Tutoriales y guías 2.4, parte 2).
    func undoCompleted(_ step: SetupStepID) {
        guard stepCompleted[step] == true else { return }
        stepCompleted[step] = false
        UserDefaults.standard.removeObject(forKey: step.storageKey)
    }

    /// «Ahora no» en la práctica de voz o de foto (UX 2.2 · L5-2): el paso queda saltado, no hecho. No suma al
    /// progreso, se ve en gris con «Probar», y si con él se resuelve la lista, el final no dice «¡Ya eres experto!».
    /// Antes «Ahora no» lo marcaba como hecho, con ✓.
    func markSkipped(_ step: SetupStepID) {
        guard stepCompleted[step] != true, stepSkipped[step] != true else { return }
        if isRecordTutorialRunning, Self.isHeldByRecordTutorial(step) { return }
        stepSkipped[step] = true
        UserDefaults.standard.set(true, forKey: step.skippedStorageKey)
        checkAllComplete()
    }

    /// Marca un paso «crea tu primer X» tras guardar uno, y ofrece «¿era de prueba?» SOLO si lo
    /// recién guardado es TODO lo que hay de su tipo en el store.
    ///
    /// La marca del paso no basta para saber que es el primero: `autoDetect` la pone desde el
    /// `onAppear` del Panel con los recuentos que el Panel tenga cargados EN ESE INSTANTE, y si los
    /// datos llegan después (iCloud restaurando, una importación, el seed de XCUITest) la marca se
    /// queda sin poner con historial de sobra. El siguiente guardado se trataba entonces como «tu
    /// primer gasto»: el aviso pedía borrar como prueba algo que no lo era, y su alerta cerraba el
    /// formulario antes de la pantalla de éxito. Medido el 2026-10-06 en la QA programada (3 de 3
    /// reintentos de `EdgeCasesUITests` y `QuickActionsFavoritesUITests`).
    ///
    /// - Parameters:
    ///   - totalOfKind: cuántos elementos de ese tipo hay en el store, YA contando lo guardado.
    ///   - justSaved: cuántos de ellos acaba de crear este guardado (2 en una transferencia).
    func markFirstCreation(
        _ step: SetupStepID,
        totalOfKind: Int,
        justSaved: Int = 1,
        practiceItem: PracticeCleanupItem
    ) {
        if Self.isOnlyOneOfItsKind(totalOfKind: totalOfKind, justSaved: justSaved) {
            markCompleted(step, practiceItem: practiceItem)
        } else {
            markCompleted(step)
        }
    }

    /// Si marcar `step` completaría «Primeros pasos»: es el único paso que falta.
    func wouldCompleteAll(by step: SetupStepID) -> Bool {
        !isAllComplete && step.isDeckStep && SetupStepID.deck.allSatisfy { $0 == step || isResolved($0) }
    }

    /// Hecho o saltado: ya no falta para cerrar la lista.
    func isResolved(_ step: SetupStepID) -> Bool {
        stepCompleted[step] == true || stepSkipped[step] == true
    }

    /// Los pasos que el tutorial del paso 2 retiene mientras dura: el propio paso y las prácticas de voz y foto.
    nonisolated static func isHeldByRecordTutorial(_ step: SetupStepID) -> Bool {
        step == .firstExpense || step == .tryVoiceInput || step == .tryImageInput
    }

    /// Lo recién guardado es lo único de su tipo: no había nada antes.
    nonisolated static func isOnlyOneOfItsKind(totalOfKind: Int, justSaved: Int) -> Bool {
        totalOfKind <= justSaved
    }

    /// Si un `TransactionItem` cuenta como algo que la persona APUNTÓ, para el paso «Registra tu primer gasto».
    ///
    /// El «Saldo inicial» que crea el onboarding y los ajustes de saldo son `TransactionItem` también, pero no los
    /// apuntó nadie: los escribe la app. Contados, el paso salía hecho al terminar el onboarding de toda persona que
    /// escribía un saldo distinto de cero, y por eso el «¿era de prueba?» del primer gasto no salía nunca (medido el
    /// 2026-10-14 en el simulador: `setup.step.2.completed` en el primer Panel, con una sola fila `initial_balance`).
    /// Las transferencias sí cuentan, como hasta ahora.
    static func countsAsUserRecord(balanceAdjustmentType: String?) -> Bool {
        balanceAdjustmentType != InitialBalanceService.typeInitialBalance
            && balanceAdjustmentType != InitialBalanceService.typeAdjustment
    }

    /// Los `TransactionItem` que cuentan para «Registra tu primer gasto», para contarlos en el store: el mismo criterio
    /// que `countsAsUserRecord`. El `nil` va explícito porque en SQL `NULL != 'x'` no es verdadero, y los registros
    /// normales son justo los `nil`.
    static func userRecordsDescriptor() -> FetchDescriptor<TransactionItem> {
        let initialBalance = InitialBalanceService.typeInitialBalance
        let adjustment = InitialBalanceService.typeAdjustment
        return FetchDescriptor<TransactionItem>(predicate: #Predicate<TransactionItem> { item in
            item.balanceAdjustmentType == nil
                || (item.balanceAdjustmentType != initialBalance && item.balanceAdjustmentType != adjustment)
        })
    }

    /// Mark this as a new install (called during onboarding completion in v1.2+).
    /// Existing users who update won't have this flag set, so the checklist won't show for them.
    func markAsNewInstall() {
        UserDefaults.standard.set(true, forKey: Keys.isNewInstall)
    }

    /// Entró a una cuenta que ya existe (adoptar una cuenta de la nube, restaurar de iCloud): Primeros pasos no vuelve.
    /// Retira el marcador de instalación nueva, que el borrado del cierre de sesión conserva a propósito: sin esto, cerrar
    /// sesión y volver a entrar a la misma cuenta enseñaba el mazo desde el principio (QA guiado de la 2.3, build 13).
    /// Es el trato de quien venía de una versión sin la lista (`isExistingUser`). Un alta nueva lo vuelve a poner.
    func markAsReturningAccount() {
        UserDefaults.standard.removeObject(forKey: Keys.isNewInstall)
    }

    /// Auto-detect steps already completed based on existing data.
    ///
    /// - Parameters:
    ///   - accountCount: cuentas de la persona (sin las de sistema de Grupos).
    ///   - groupCount: grupos en los que está.
    func autoDetect(
        accountCount: Int = 0,
        transactionCount: Int,
        budgetCount: Int,
        scheduledCount: Int,
        groupCount: Int = 0
    ) {
        if accountCount > 0 { markCompleted(.firstAccount) }
        if groupCount > 0 { markCompleted(.groups) }
        if SetupImportedRecordsLogic.countsAsFirstRecord(transactionCount: transactionCount,
                                                         importedRecords: importedRecords) {
            markCompleted(.firstExpense)
        }
        if budgetCount > 0 { markCompleted(.firstBudget) }
        if scheduledCount > 0 { markCompleted(.scheduledPayment) }
    }

    /// Registros que entraron importando el último estado de cuenta (Tutoriales y guías 2.4, parte 2).
    var importedRecords: Int {
        UserDefaults.standard.integer(forKey: Keys.importedRecords)
    }

    /// Suma los registros que acaba de guardar la importación del último estado de cuenta. Se llama ANTES de aprobarlos
    /// (con los que se van a aprobar) y se corrige después con los que entraron de verdad: el Panel detecta los pasos
    /// mientras se guardan, y si viera los registros sin la cuenta hecha daría por hecho «Aprende a registrar».
    func noteImportedRecords(_ delta: Int) {
        let next = max(0, importedRecords + delta)
        UserDefaults.standard.set(next, forKey: Keys.importedRecords)
    }

    /// Toggle collapsed state.
    func toggleCollapsed() {
        isCollapsed.toggle()
        UserDefaults.standard.set(isCollapsed, forKey: Keys.collapsed)

        if isCollapsed {
            let sessionCount = UserDefaults.standard.integer(forKey: "pro.upsell.sessionCount")
            UserDefaults.standard.set(sessionCount, forKey: Keys.collapsedAtSession)
        }
    }

    /// Dismiss the completed banner permanently.
    func dismissCompleted() {
        UserDefaults.standard.set(true, forKey: Keys.completedDismissed)
        isCompletedDismissed = true
    }

    /// «Ahora no» en la oferta del mes gratis de la tarjeta final: pliega la oferta y deja la tarjeta.
    func declineCompletedOffer() {
        UserDefaults.standard.set(true, forKey: SetupCompleteTrialOfferLogic.cardOfferDeclinedKey)
        isCompletedOfferDeclined = true
    }

    /// Check if the card should re-expand (called on panel appear).
    func checkReExpand() {
        guard isCollapsed, !isAllComplete else { return }

        let collapsedAt = UserDefaults.standard.integer(forKey: Keys.collapsedAtSession)
        let currentSession = UserDefaults.standard.integer(forKey: "pro.upsell.sessionCount")

        if currentSession - collapsedAt >= reExpandInterval {
            isCollapsed = false
            UserDefaults.standard.set(false, forKey: Keys.collapsed)
        }
    }

    /// Reset all checklist state (for DataWipeService).
    func resetAll() {
        let defaults = UserDefaults.standard
        for step in SetupStepID.allCases {
            defaults.removeObject(forKey: step.storageKey)
            defaults.removeObject(forKey: step.skippedStorageKey)
        }
        defaults.removeObject(forKey: Keys.collapsed)
        defaults.removeObject(forKey: Keys.collapsedAtSession)
        defaults.removeObject(forKey: Keys.completedAll)
        defaults.removeObject(forKey: Keys.completedAllDate)
        defaults.removeObject(forKey: Keys.completedDismissed)
        defaults.removeObject(forKey: SetupCompleteTrialOfferLogic.cardOfferDeclinedKey)
        defaults.removeObject(forKey: Keys.recordTutorialRunning)
        defaults.removeObject(forKey: Keys.importedRecords)
        defaults.removeObject(forKey: Keys.planningShownInPanel)
        defaults.removeObject(forKey: Keys.sectionsOpenedByHand)
        // Keep isNewInstall — a new install remains new after wipe

        isRecordTutorialRunning = false
        isPlanningShownInPanel = false
        sectionsOpenedByHand = []
        RecordTutorialSession.shared.reset()
        MoreTabNews.shared.clear()
        stepCompleted = [:]
        stepSkipped = [:]
        isCollapsed = false
        isAllComplete = false
        isCompletedDismissed = false
        isCompletedOfferDeclined = false
        completedAllDate = nil
    }

    // MARK: - Private

    private func loadState() {
        let defaults = UserDefaults.standard

        for step in SetupStepID.allCases {
            stepCompleted[step] = defaults.bool(forKey: step.storageKey)
            stepSkipped[step] = defaults.bool(forKey: step.skippedStorageKey)
        }

        isCollapsed = defaults.bool(forKey: Keys.collapsed)
        isAllComplete = defaults.bool(forKey: Keys.completedAll)
        isCompletedDismissed = defaults.bool(forKey: Keys.completedDismissed)
        isCompletedOfferDeclined = defaults.bool(forKey: SetupCompleteTrialOfferLogic.cardOfferDeclinedKey)
        isRecordTutorialRunning = defaults.bool(forKey: Keys.recordTutorialRunning)
        isPlanningShownInPanel = defaults.bool(forKey: Keys.planningShownInPanel)
        sectionsOpenedByHand = Set((defaults.stringArray(forKey: Keys.sectionsOpenedByHand) ?? [])
            .compactMap(PanelSectionKind.init(rawValue:)))

        let timestamp = defaults.double(forKey: Keys.completedAllDate)
        if timestamp > 0 {
            completedAllDate = Date(timeIntervalSince1970: timestamp)
        }
    }

    private func checkAllComplete() {
        guard !isAllComplete else { return }

        let allDone = SetupStepID.deck.allSatisfy { isResolved($0) }
        if allDone {
            isAllComplete = true
            completedAllDate = .now
            isCollapsed = false

            UserDefaults.standard.set(true, forKey: Keys.completedAll)
            UserDefaults.standard.set(Date.now.timeIntervalSince1970, forKey: Keys.completedAllDate)

            #if DEBUG
            print("SetupChecklist: All steps completed! 🎉")
            #endif

            MetricsService.used(.primerosPasosCompleta)
            onAllStepsCompleted()
        }
    }
}

/// Si los registros que hay ya dan por hecho «Aprende a registrar». Los que entraron importando el último estado de cuenta
/// no cuentan: el criterio 5 de Tutoriales y guías 2.4 pide llegar al Panel con Primeros pasos en «2 de 7» (la cuenta
/// hecha, el paso de registrar por hacer). Con uno más que los importados, sí.
enum SetupImportedRecordsLogic {
    static func countsAsFirstRecord(transactionCount: Int, importedRecords: Int) -> Bool {
        transactionCount > max(0, importedRecords)
    }
}
