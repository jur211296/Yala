//
//  GroupTransactionBridge.swift
//  Yala
//
//  Bridge between shared expenses and personal TransactionItem/InboxDraft.
//  Creates/updates/removes personal records when group expenses change.
//

import Foundation
import OSLog
import SwiftData

@MainActor
@Observable
final class GroupTransactionBridge {

    // MARK: - Singleton

    static let shared = GroupTransactionBridge()

    // MARK: - Properties

    private var modelContext: ModelContext?
    private static let logger = Logger(subsystem: "com.yala", category: "GroupBridge")

    /// Whether the bridge has been initialized with a context.
    var isReady: Bool { modelContext != nil }

    /// M6: Flag interno para que `withSkippedDraftCleanup` permita que
    /// `DraftService.approveGroupExpenseAccountDraft` invoque `bridgeExpense` sin que el
    /// bridge borre el draft activo. NO setear directamente — usar el closure helper.
    private(set) var skipDraftCleanup: Bool = false

    /// Grupos B · card 10: dentro de un lote (`batchingReceivables`), las zonas cuyo repaso de lo cobrado espera al final
    /// del lote. `nil` fuera de un lote: el repaso es inmediato. Solo lo tocan `batchingReceivables` y
    /// `reconcileReceivablesOrDefer`.
    @ObservationIgnored var receivableBatchZones: Set<String>?

    /// Ejecuta `body` con `skipDraftCleanup=true` y resetea garantizado vía `defer`,
    /// incluso si `body` lanza. Único path autorizado para mutar el flag.
    /// `@discardableResult` porque el `T` puede venir de una función que ya lo es (`bridgeExpense` devuelve
    /// si atendió el gasto): sin esto, envolverla aquí resucita el warning que su propio atributo silencia.
    @discardableResult
    func withSkippedDraftCleanup<T>(_ body: () throws -> T) rethrows -> T {
        skipDraftCleanup = true
        defer { skipDraftCleanup = false }
        return try body()
    }

    // MARK: - Init

    private init() {}

    // MARK: - Context Injection

    func setContext(_ context: ModelContext?) {
        self.modelContext = context
    }

    #if DEBUG
    /// Devuelve el bridge al estado «todavía sin contexto» del arranque, que es el ÚNICO en el que
    /// `isReady` es `false`. Lo necesita la celda del gemelo: ese `false` hace que `scheduleBridge` retorne
    /// ANTES de cualquier acumulación, y el intent tiene que quedar armado igual o esos IDs se pierden sin
    /// dejar rastro. Producción nunca lo llama (`AppBootstrapper` inyecta el contexto y no lo retira).
    func _testClearContext() {
        self.modelContext = nil
    }
    #endif

    /// El contexto del puente para el repaso de lo cobrado al volver a primer plano (`reconcileAllReceivables`).
    var contextForReceivables: ModelContext? { modelContext }

    private func requireContext() throws -> ModelContext {
        guard let context = modelContext else {
            throw GroupTransactionBridgeError.noContext
        }
        return context
    }

    // MARK: - Gate de dominio (handover de dispositivo)

    /// Adaptador runtime de `GroupsDomainAdoptionLogic.isBridgeAllowed`. En un dispositivo normal
    /// devuelve SIEMPRE `true` (byte-idéntico al comportamiento anterior al fix); solo cambia en el
    /// que pasó por «empiezo de cero» en el Welcome, donde lo que decide si el bridge escribe es si
    /// el dueño NUEVO adoptó Grupos con un acto deliberado (entrar al tab, aceptar una invitación o
    /// darse de alta en solo-grupos).
    ///
    /// Con el sello puesto y la puerta cerrada, el bridge no materializa NADA en el corpus
    /// personal: es lo que impide que los gastos de grupo del usuario ANTERIOR de este dispositivo
    /// (mismo Apple ID, corpus personal ya vaciado) reaparezcan en Panel, Inbox, presupuestos,
    /// reportes y widgets cuando el motor re-descarga las zonas. Ver el doc-comment de
    /// `isBridgeAllowed` para por qué la identidad de CloudKit NO sirve aquí.
    ///
    /// SOLO gatea la CREACIÓN. Los caminos que BORRAN o limpian lo bridgeado siguen abiertos:
    /// cerrar la puerta jamás debe dejar filas huérfanas que nadie pueda recoger.
    ///
    /// **El sello no aplica bajo el runner de unit tests** (`isRunningTests`, mismo seam que abre
    /// `SwiftDataConfiguration.performSignOutWipeIfArmed`). Razón concreta, no cosmética: el host de
    /// los tests es la propia app, así que su `UserDefaults.standard` es el del simulador — y
    /// verificar el handover A MANO en ese simulador deja el sello escrito, cerrando el bridge para
    /// las 14 pruebas de comportamiento del bridge que sí lo necesitan abierto. Sin este guard, QA
    /// manual y suite unitaria se pisan. Los tests del gate NO pierden cobertura: ejercitan
    /// `GroupsDomainAdoptionLogic.isBridgeAllowed` directamente y este adaptador con `defaults` inyectado.
    ///
    /// `defaults` inyectable por la misma razón en la otra dirección: un test que escriba estas keys
    /// en `UserDefaults.standard` afectaría a las suites que se interleavan con él.
    static func isDomainOpenForBridge(defaults: UserDefaults = .standard) -> Bool {
        let sealed = !SwiftDataConfiguration.isRunningTests
            && defaults.bool(forKey: AppPreferences.Keys.groupsDomainSealedForFreshStart)
        // **Paso 8 · con una activación privada de Yala completo a medias, la puerta está cerrada.** Entre el
        // relanzamiento que adjunta el espejo y el final de la activación, la sesión sigue siendo solo-grupos y
        // el espejo puede estar bajando un corpus RESTAURADO: re-puentear así borra la transacción real de
        // cada gasto y de cada liquidación (`createGroupsOnlyCaseAVirtualPair`, `bridgeSettlement`), o sea lo
        // que la persona había clasificado en su vida anterior. Cerrar no pierde nada: lo no atendido queda en
        // `GroupsPendingBridgeIntent` y la activación converge al terminar. Mismo seam de tests que el sello.
        let activationInFlight = !SwiftDataConfiguration.isRunningTests
            && FullModeActivationResumeStore.isPrivateActivationInFlight(
                pending: WelcomePendingDestinationStore.peek(defaults),
                current: FullModeActivationResumeStore.peek(defaults))
        guard !activationInFlight else { return false }
        return GroupsDomainAdoptionLogic.isBridgeAllowed(
            sealedForFreshStart: sealed,
            isUnlocked: defaults.bool(forKey: AppPreferences.Keys.groupsBetaUnlocked),
            hasPrivateSession: SessionState.shared.hasPrivateSession
        )
    }

    // MARK: - Bridge Operations

    /// M6: Bridge SplitExpense ↔ TransactionItem con preserve+update Caso A.
    ///
    /// **Caso A** (yo pago, modo `.full/.completed`):
    /// - **TX cuenta REAL** (`-totalAmount` con subcat manual): refleja "salió de mi bolsillo"
    ///   en mi cuenta personal. Si ya existe Y currency compatible → **preserve+update** (solo
    ///   monto/fecha/splitTotalAmount/splitType; cuenta/subcat/note/tags/category INTACTOS).
    ///   Si currency incompatible → delete + draft con hint "currencyChanged".
    /// - **TX virtual lent** (`+lentAmount` sistema "Préstamo a grupos"): siempre derivada,
    ///   delete+recreate. Skip si `lentAmount == 0` (yo solo en split).
    ///
    /// **Caso A en sesión solo-grupos** (sin cuentas reales): fallback a M5 puro — TX1 virtual
    /// `-myShare` con subcat manual + TX2 virtual `+totalAmount` sistema. Sin TX cuenta real.
    ///
    /// **Caso B** (paga otro): TX1 virtual `-myShare` con subcat manual o nil. Sin cambios M5.
    ///
    /// **Auto-match subcat**: si falla Y Caso B (o A en solo-grupos): draft con TX-puntero. En
    /// Caso A `.full/.completed` la TX cuenta real se crea con subcat=nil + draft con puntero
    /// (path heredado M5 para subcat assignment via Inbox).
    ///
    /// **Idempotency Caso A `.full/.completed`**: TX cuenta real preservada cross-reinvocación.
    /// **Idempotency demás**: delete+recreate normal (todas las TX son derivadas).
    ///
    /// **Race race con DraftService.approve**: si `skipDraftCleanup == true`, el cleanup de
    /// `existingPendingDrafts` se omite (DraftService gestiona el draft activo).
    ///
    /// - Parameters:
    ///   - expense: The shared expense to bridge.
    ///   - group: The group containing the expense.
    ///   - accountForCurrentUser: Cuenta real para Caso A `.full/.completed` (form/draft input).
    ///     `nil` cuando el bridge se invoca por sync remoto o cuando user no proveyó (groupInvite, draft pending).
    ///   - isRemoteSync: `true` cuando se invoca desde `bridgeRemoteExpenses` (sync de grupos).
    ///     Distingue path local vs sync para guard defensivo.
    ///   - shouldSave: Whether to save the context (false when called from sync batch).
    ///
    /// Devuelve si el gasto quedó **ATENDIDO**: o se puenteó, o esta función decidió CONSCIENTEMENTE que no
    /// hay nada que crear (grupo oculto, gasto de terceros en el que no participo). `false` significa
    /// «todavía no se puede decidir» — un estado INCOMPLETO que puede resolverse más tarde: el `SplitMember`
    /// propio aún sin marcar (`isCurrentUser` es local-only y `refreshCurrentUserFlags` puede tardar o
    /// fallar), o las `SplitShare` del gasto todavía sin bajar. La distinción existe para
    /// `GroupsPendingBridgeIntent`: sin ella, un early-return silencioso de esos dos casos contaba como
    /// puenteado y DESARMABA la intención de un gasto que nunca obtuvo su transacción personal — la misma
    /// pérdida permanente que el intent existe para cerrar, y por un camino que ni siquiera necesita que el
    /// proceso muera. Los callers que no persisten intención pueden ignorarlo.
    @discardableResult
    func bridgeExpense(
        _ expense: SplitExpense,
        in group: SplitGroup,
        accountForCurrentUser: Account? = nil,
        isRemoteSync: Bool = false,
        isBulkImport: Bool = false,
        shouldSave: Bool = true
    ) throws -> Bool {
        let context = try requireContext()

        // Gate de dominio (handover): con Grupos cerrado en este dispositivo, ningún gasto de
        // grupo entra al corpus personal. Único punto de corte del path de CREACIÓN — todos los
        // callers (user-action, sync remoto, retry de boot, import del activation sheet) pasan
        // por aquí. Sin `bridgePending`: no es un fallo a reintentar, es una puerta cerrada.
        //
        // El log va FUERA de `#if DEBUG` a propósito (misma excepción consciente que el resto del
        // logging de Grupos): esta rama es la explicación de un síntoma que el usuario reportaría
        // como «no veo mis gastos de grupo», y en release no hay otra forma de distinguirla de un
        // bug del bridge. Mensaje fijo, sin PII.
        guard Self.isDomainOpenForBridge() else {
            Self.logger.info("bridgeExpense: skip — groups domain closed (sealed for a new user, or a full activation in flight)")
            return false
        }

        // Paso 10 · **este gasto ya está en el Panel como movimiento personal**, porque el usuario
        // desasoció esta misma cuenta y eligió conservarlo. Volver a puentearlo lo duplicaría: una vez el
        // movimiento que conservó y otra la transacción que el puente crearía ahora.
        //
        // Va DESPUÉS del gate de dominio y ANTES de todo lo demás por el mismo criterio que aquél: es una
        // puerta cerrada, no un fallo a reintentar. Y devuelve `true` (atendido) a propósito — `false`
        // dejaría el gasto en `GroupsPendingBridgeIntent` reintentándose para siempre.
        //
        // El libro está SELLADO con el `sub` de la cuenta que se fue: con otra cuenta asociada no frena
        // nada, que es lo que hace que «asociar otra cuenta» reciba sus gastos limpios.
        //
        // Y solo frena **mientras el movimiento conservado siga en el Panel** (ticket
        // `groups-detach-ledger-has-no-exit`): si la persona lo borró, el libro retira la entrada y el gasto
        // sigue por aquí abajo como cualquier otro. Es también lo que desbloquea una edición remota del gasto.
        guard !GroupsDetachedBridgeLedger.stillHoldsBridge(
            expenseID: expense.id.uuidString,
            associatedSub: GroupsAccountAssociation.shared.associatedSub,
            context: context) else {
            Self.logger.info("bridgeExpense: skip — expense kept as a personal movement on a previous detach")
            return true
        }

        // Defensa-en-profundidad: si el grupo está hidden (soft-deleted), no bridgear
        // expenses — el cleanup observer ya corrió o correrá. Previene bridging en el
        // device del invitado fresh-install que recibe el SplitGroup ya hidden vía sync.
        guard Self.shouldBridgeExpense(groupIsHidden: group.isHiddenForAll) else {
            #if DEBUG
            Self.logger.info("bridgeExpense: skip hidden group \(group.cloudKitZoneID, privacy: .public)")
            #endif
            return true  // decidido y permanente: un grupo oculto no vuelve a puentear.
        }

        // Find current user's member in this group.
        // pending/rejected members no triguean bridge.
        let zoneID = group.cloudKitZoneID
        // Identidad RESUELTA, no el flag pelado. Con el `#Predicate` sobre `isCurrentUser == true` que
        // había aquí, al recién llegado a un grupo del canal backend NO se le encontraba: su `SplitMember`
        // baja del pull con el flag apagado y solo lo enciende `refreshCurrentUserFlags` en el arranque
        // SIGUIENTE. Consecuencia con dinero de por medio: su gasto no llegaba a sus cuentas personales
        // hasta relanzar la app, y al repescarlo `GroupsPendingBridgeResume` (que corre con
        // `accountForCurrentUser: nil`) aterrizaba en la cuenta virtual «Grupos» en vez de en la cuenta
        // real que había elegido en el formulario. Resolviendo aquí, el gasto se puentea en el mismo
        // gesto que lo crea y conserva su cuenta.
        //
        // NO atendido cuando tampoco resuelve así: ninguna de las tres identidades está disponible
        // todavía (primer arranque sin sesión ni recordName). Un `pendingApproval` que el admin acepta
        // después cae aquí igual. En los dos casos el gasto SÍ tendrá que puentearse cuando el estado se
        // resuelva, y devolver `false` es lo que mantiene viva la intención de `GroupsPendingBridgeIntent`.
        guard let currentMember = try GroupExpenseService.resolveCurrentUserMember(
                  inZone: zoneID, context: context),
              currentMember.isActive else { return false }
        let currentMemberID = currentMember.id.uuidString

        // Saldo inicial (deuda de apertura): bridge virtual-only, independiente del modo
        // del bridge, de la sesión solo-grupos y del toggle ON-OFF. Va ANTES del `guard let myShare`
        // porque el acreedor (es `paidByMemberID` pero NO tiene share propio) también debe
        // reflejar su +Z en la cuenta virtual.
        if expense.isOpeningBalance {
            try bridgeOpeningBalance(expense, in: group, currentMemberID: currentMemberID, context: context)
            try finishExpensePass(expense, shouldSave: shouldSave, context: context)
            return true
        }

        // Find current user's share in this expense.
        let expenseID = expense.id
        let shareDescriptor = FetchDescriptor<SplitShare>(
            predicate: #Predicate { $0.expenseID == expenseID && $0.memberID == currentMemberID }
        )
        let myShareRecord = try context.fetch(shareDescriptor).first

        // Identidad y cantidades.
        let isCaseA = expense.paidByMemberID == currentMemberID

        // El pagador SIEMPRE participa (modelo Splitwise): pagar algo cuya parte propia es 0
        // (otro lo devuelve todo) = prestar el total, y ese préstamo DEBE reflejarse en la cuenta
        // virtual "Grupos". Solo un NO-pagador sin share queda fuera del gasto → nada que bridgear.
        //
        // Atendido SOLO si las shares del gasto YA bajaron: sin ninguna en el store, «no participo» es
        // indistinguible de «las `SplitShare` viajan en un batch posterior», y darlo por decidido dejaría
        // el gasto sin puentear para siempre (aplicar una share remota no re-clasifica su gasto). Con
        // shares presentes y ninguna mía, la decisión sí es firme y permanente.
        guard isCaseA || myShareRecord != nil else {
            let anySharesArrived = try context.fetchCount(FetchDescriptor<SplitShare>(
                predicate: #Predicate { $0.expenseID == expenseID })) > 0
            // Grupos B · card 10: ya no estás en este gasto (te quitaron, o cambió el pagador de tu venta): tu saldo cambió y
            // lo cobrado de tus ventas se repasa, también las patas de una venta que dejó de ser tuya.
            if anySharesArrived {
                try reconcileReceivablesOrDefer(zoneID: expense.groupZoneID, context: context)
                try saveIfNeeded(shouldSave: shouldSave && context.hasChanges, context: context)
            }
            return anySharesArrived
        }

        let expenseIDStr = expense.id.uuidString
        let isGroupsOnlySession = !SessionState.shared.hasPrivateSession
        let totalAmount = expense.amount
        let mySharedAmount = myShareRecord?.amount ?? 0
        let lentAmount = totalAmount - mySharedAmount

        // Resolver decide si crear TX real para el Caso A de quien tiene cuentas personales. Cuando OFF,
        // redirige al path "virtual-only" idéntico al Caso B. El Caso B y una sesión solo-grupos son
        // siempre virtuales (no afectados por el modo del bridge).
        let effectiveBridgeEnabled = BridgeModeResolver.shared.isBridgeEnabled(
            for: group, context: context
        )

        // Fetch existing entities.
        let allExistingTxs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == expenseIDStr }
        ))
        // Grupos B · card 10: las patas cobradas de una venta las escribe `reconcileReceivables` y no compiten en la partición.
        let collectedLegs = allExistingTxs.filter { GroupCollectedLegLogic.isCollected($0.splitLinesRaw) }
        let existingVirtualTxs = allExistingTxs.filter {
            $0.account?.isSystemAccount == true && !GroupCollectedLegLogic.isCollected($0.splitLinesRaw)
        }
        // Una pata derivada de una línea (Grupos B) nunca es «la real», aunque la lleve una cuenta real.
        var existingRealTx = allExistingTxs.first {
            $0.account?.isSystemAccount == false && !GroupSplitLinesBridgeLogic.isDerivedMarker($0.splitLinesRaw)
        }
        // Las derivadas que no están en «Grupos»: fuera de sitio, o con la cuenta aún sin hidratar (ventana CloudKit-lazy):
        // se reutilizan en vez de crear otra al lado.
        let derivedRealLegs = allExistingTxs.filter {
            $0.account?.isSystemAccount != true && GroupSplitLinesBridgeLogic.isDerivedMarker($0.splitLinesRaw)
        }

        let existingPendingDrafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitExpenseID == expenseIDStr }
        ))

        // Un draft opt-in pendiente con sheet combinado ya pide la subcategoría de este
        // gasto. Los paths virtual-only NO deben (re)crear el puntero [.subcategory] en
        // ese caso — el cleanup de abajo preserva el opt-in, y recrear el puntero en cada
        // re-bridge duplicaba el draft en el Inbox (B6-26 parte 2). Computado pre-cleanup:
        // los opt-in nunca se borran ahí.
        let optInCoversSubcategory = existingPendingDrafts.contains {
            $0.optInPersonalOnly && $0.needsUserInput.contains(DraftInputRequirement.subcategory)
        }

        // Cleanup: las TX virtuales derivadas (lent, opening balance — subcat de sistema)
        // son delete+recreate; la ÚNICA virtual clasificable (la `-myShare` del Caso B, con
        // subcat nil o de usuario) se PRESERVA para no perder subcat manual / tags entre
        // re-bridges (paridad con el preserve+update del Caso A real). La partición es
        // determinista ante duplicadas históricas (gana la que porte metadatos, empate → la
        // más antigua). El path terminal (Caso B / groupInvite / Caso A) la consume o la borra.
        let partition = BridgeBranchLogic.partitionVirtualTxs(existingVirtualTxs.map { tx in
            let sub = tx.subcategory
            let hasUserSubcat = sub != nil && sub?.isAnySystem != true
            let hasTags = !(tx.resolvedTagIDs()?.isEmpty ?? true)
            return BridgeBranchLogic.VirtualTxShape(
                subcategoryIsNil: sub == nil,
                subcategoryIsSystem: sub?.isAnySystem == true,
                hasUserMetadata: hasUserSubcat || hasTags || tx.needOverride != nil,
                date: tx.date,
                createdAt: tx.createdAt,
                isDerivedLine: GroupSplitLinesBridgeLogic.isDerivedMarker(tx.splitLinesRaw),
                carriesRecipe: GroupSplitLinesBridgeLogic.mayCarryRecipe(tx.splitLinesRaw)
            )
        })
        let preservedClassifiable: TransactionItem? = partition.preservedIndex.map { existingVirtualTxs[$0] }
        // Una copia duplicada de la pata con la receta sale sin llevarse las recargas que la superviviente reutiliza.
        let holdersRecipeTransfers = Self.transferLineIDs(in: existingRealTx?.splitLinesRaw)
            .union(Self.transferLineIDs(in: preservedClassifiable?.splitLinesRaw))
        for idx in partition.deletedIndices {
            try deleteLegWithEntries(existingVirtualTxs[idx], keep: holdersRecipeTransfers, context: context)
        }
        // Grupos B: las patas derivadas de una línea las decide `reconcileDerivedLegs` al final de cada camino.
        let derivedLegs = partition.derivedLineIndices.map { existingVirtualTxs[$0] } + derivedRealLegs
        // Drafts pendientes: cleanup salvo si DraftService los está procesando (race).
        // Opt-in drafts (`optInPersonalOnly==true`) NUNCA se borran aquí — representan
        // intent del user pendiente de aprobación que sobrevive cualquier re-bridge.
        if !skipDraftCleanup {
            for draft in existingPendingDrafts where !draft.optInPersonalOnly {
                context.delete(draft)
            }
        }

        // Resolve cuenta virtual + subcat.
        let virtualAccount = try GroupBridgeSystemEntities.ensureSystemAccount(
            currencyCode: expense.currencyCode,
            colorHint: group.colorHex,
            context: context
        )
        let matchedSubcat = GroupTransactionBridge.matchSubcategory(name: expense.subcategoryName, context: context)
        // Grupos B · card 8: pagaste tú y la categoría es de ingreso ⇒ una venta, que queda «por cobrar» en «Grupos».
        // Fuera de una venta (pagó otro), una categoría de ingreso no clasifica tu parte: contaría como ingreso.
        let matchedIsIncome = matchedSubcat.map { $0.safeCategory.isIncome }
        let isSale = GroupSaleBridgeLogic.isSale(
            isCaseA: isCaseA, subcategoryIsIncome: matchedIsIncome,
            subcategoryIsSystem: matchedSubcat?.isAnySystem == true)
        // Un gasto que no es una venta no tiene nada cobrado (dejó de ser venta, o cambió el pagador).
        if !isSale { for leg in collectedLegs where !leg.isDeleted { context.delete(leg) } }
        let realSubcat: Subcategory? = (matchedSubcat?.isAnySystem == true)
            || !GroupSaleBridgeLogic.classifiesShare(isSale: isSale, subcategoryIsIncome: matchedIsIncome)
            ? nil : matchedSubcat

        // Grupos B: la receta de líneas vive en la pata que el puente conserva (la real en el Caso A, la virtual
        // clasificable en el Caso B) y solo se aplica con el puente activo y vida personal (D5). Si no se aplica, tu
        // parte va en una línea y la receta se queda donde está.
        let recipeHolder: TransactionItem? = isCaseA ? existingRealTx : preservedClassifiable
        // Card sbvw: si el gasto cambió de pagador, la receta está en la pata del OTRO caso, que esta pasada se va. Se
        // trasplanta a la pata nueva cuando nace aquí mismo: la de «Grupos» al pasar a pagar otro (con el puente
        // activo), la real al pasar a pagar tú con una cuenta (la edición local). Si no nace —el pagador pasa a ti desde
        // otro aparato, o la pata real cambia de divisa—, el borrador de la Bandeja que ya sale ofrece «Partir».
        let transplant = GroupSplitLinesTransplantLogic.inheritedRecipe(
            holderRaw: recipeHolder?.splitLinesRaw,
            donorRaw: (isCaseA ? preservedClassifiable : existingRealTx)?.splitLinesRaw,
            donorLeaves: isCaseA ? effectiveBridgeEnabled && !isGroupsOnlySession && !isSale : effectiveBridgeEnabled,
            newHolderAppears: isCaseA
                ? existingRealTx.map { $0.currencyCode == expense.currencyCode }
                    ?? (accountForCurrentUser?.currencyCode == expense.currencyCode)
                : mySharedAmount > 0)
        // Con la receta viajan también tus etiquetas y la necesidad de tu parte (las derivadas las heredan de la pata que la
        // lleva): sin ellas, un presupuesto por etiqueta dejaba de contar las líneas (review de sbvw). Leídas ANTES de que
        // la pata que se va se borre.
        let transplantDonor: TransactionItem? = transplant == nil ? nil : (isCaseA ? preservedClassifiable : existingRealTx)
        let transplantedTagIDs = transplantDonor?.resolvedTagIDs() ?? []
        let transplantedNeed = transplantDonor?.needOverride
        let recipeStored = GroupSplitLinesRecipe.parse(transplant ?? recipeHolder?.splitLinesRaw)
        let recipeDestinations = try Self.splitLineDestinations(for: recipeStored, context: context)
        let splitLines = GroupSplitLinesBridgeLogic.decide(
            stored: recipeStored,
            // En el Caso B la pata que se conserva puede rehacerse en la divisa nueva en esta misma pasada (con la receta
            // dentro), así que la divisa no cierra la puerta: si no cuadra, la Bandeja avisa ya. En el Caso A una pata
            // real en otra divisa se borra y deja su borrador; la que hereda la receta nace en la divisa del gasto
            // (`newHolderAppears`), así que con trasplante tampoco la cierra.
            gateOpen: effectiveBridgeEnabled && !isGroupsOnlySession && !isSale
                && (!isCaseA || transplant != nil || recipeHolder?.currencyCode == expense.currencyCode),
            isCaseA: isCaseA,
            share: mySharedAmount,
            currencyCode: expense.currencyCode,
            destinations: recipeDestinations.mapValues {
                .init(currencyCode: $0.currencyCode, isSystemAccount: $0.isSystemAccount)
            }
        )
        let splitPlan: GroupSplitLinesBridgeLogic.Plan?
        if case let .apply(plan) = splitLines { splitPlan = plan } else { splitPlan = nil }
        var splitLinesMismatch = false
        if case .mismatch = splitLines { splitLinesMismatch = true }
        // El aviso de «no cuadra» ya pide la clasificación de tu parte: ningún otro puntero `[.subcategory]` encima. Y una
        // receta guardada que esta pasada no aplica tampoco lo pide: la parte ya está repartida (card YAL-619).
        let splitLinesCoverSubcategory = GroupDraftFinalizationLogic.splitLinesCoverSubcategory(
            planApplied: splitPlan != nil, mismatch: splitLinesMismatch,
            storedRaw: transplant ?? recipeHolder?.splitLinesRaw)

        // Una pata conservada del Caso B que quedó como recarga (la ancla era una recarga) vuelve a ser tu parte en una
        // línea si esta pasada no la necesita así. Y la de una venta, si dejó de serlo. No compares con `!= nil`: una
        // pata por cobrar también lleva tipo (`GroupSaleBridgeLogic.revertsKeptLeg`).
        let planTransfers = Self.transferLineIDs(in: splitPlan)
        if let holder = preservedClassifiable, GroupSaleBridgeLogic.revertsKeptLeg(
            currentType: holder.balanceAdjustmentType, isSale: isSale, isCaseA: isCaseA,
            anchorIsTransfer: splitPlan?.anchor?.kind == .transfer) {
            try revertTransferShape(of: holder, keep: planTransfers, context: context)
        }

        // Path Caso B (otro pagó): virtual-only. Con bridge ON la TX real residual se borra
        // (solo tiene sentido en Caso A). Con bridge OFF se preserva — pudo ser opt-in
        // user-driven cuando aún era payer (Caso A); un cambio de payer no debería destruir
        // el intent. Si el real sobrevive, el virtual se reconcilia a +lent (no -myShare)
        // para no duplicar (B6-25). `bridgeVirtualOnly` centraliza la regla.
        if !isCaseA {
            // DIAG (caso "registro de grupo desaparece al clasificar"): timeline del
            // delete+recreate de la TX virtual. Sin PII (solo id + counts). Quitar tras QA.
            Self.logger.info("caseB start expense=\(expenseIDStr, privacy: .public) existingVirtual=\(existingVirtualTxs.count, privacy: .public) existingDrafts=\(existingPendingDrafts.count, privacy: .public) matchedSubcat=\(realSubcat != nil, privacy: .public) remote=\(isRemoteSync, privacy: .public)")
            let keptLeg = try bridgeVirtualOnly(
                expense: expense,
                existingRealTx: existingRealTx,
                preservedVirtual: preservedClassifiable,
                deleteStaleReal: effectiveBridgeEnabled,
                // Las recargas de la receta que se trasplanta se conservan con la pata real que se va (card sbvw).
                keepTransfers: planTransfers,
                inheritedSplitLines: transplant,
                // Con receta, la pata conservada lleva la línea ancla; las demás líneas, sus patas derivadas.
                myShareAmount: splitPlan?.anchor.map { GroupSplitLinesBridgeLogic.double($0.amount) } ?? mySharedAmount,
                lentAmount: lentAmount,
                totalAmount: totalAmount,
                realSubcat: realSubcat,
                optInCoversSubcategory: optInCoversSubcategory || splitLinesCoverSubcategory,
                virtualAccount: virtualAccount,
                groupName: group.name,
                context: context
            )
            // La pata que el Caso B deja: la conservada, la rehecha en otra divisa o la nueva (con la receta trasplantada).
            if transplant != nil, let holder = keptLeg, !holder.isDeleted {
                Self.carryTransplantedMetadata(
                    to: holder, tagIDs: transplantedTagIDs, needOverride: transplantedNeed, context: context)
            }
            if let plan = splitPlan, let holder = keptLeg, !holder.isDeleted {
                try applyAnchor(plan.anchor, toCaseBHolder: holder, keep: planTransfers, expense: expense,
                                destinations: recipeDestinations, context: context)
            }
            try reconcileDerivedLegs(
                expense: expense, plan: splitPlan, existing: derivedLegs, holder: keptLeg,
                virtualAccount: virtualAccount, destinations: recipeDestinations, context: context)
            if splitLinesMismatch {
                createSplitLinesMismatchDraft(
                    expense: expense, holder: keptLeg, myShareAmount: mySharedAmount,
                    groupName: group.name, existingPendingDrafts: existingPendingDrafts, context: context)
            }
            try finishExpensePass(expense, shouldSave: shouldSave, context: context)
            Self.logger.info("caseB saved expense=\(expenseIDStr, privacy: .public) shouldSave=\(shouldSave, privacy: .public)")
            return true
        }

        // Path Caso A con categoría de ingreso: una venta. No salió dinero de ninguna cuenta; lo que te deben queda «por
        // cobrar» en «Grupos» (Grupos B · card 8). Vale con el puente activo, apagado y en solo-grupos.
        if isSale {
            try bridgeSale(
                expense: expense,
                existingRealTx: existingRealTx,
                // También la del «Sí, registrar» con el puente apagado, y su borrador si sigue pendiente: decir que es
                // una venta es decir que no salió dinero. Conservarla dejaba un `-total` contado como gasto (review).
                optInDrafts: existingPendingDrafts.filter(\.optInPersonalOnly),
                keptLeg: preservedClassifiable,
                derivedLegs: derivedLegs,
                saleSubcategory: realSubcat,
                myShareAmount: mySharedAmount,
                virtualAccount: virtualAccount,
                context: context
            )
            try finishExpensePass(expense, shouldSave: shouldSave, context: context)
            return true
        }

        // Path Caso A sin cuentas personales: par virtual puro (TX1 -myShare + TX2 +totalAmount).
        if isGroupsOnlySession {
            if let stale = existingRealTx { try deleteLegWithEntries(stale, context: context) }
            createGroupsOnlyCaseAVirtualPair(
                expense: expense,
                preservedVirtual: preservedClassifiable,
                myShareAmount: mySharedAmount,
                lentAmount: lentAmount,
                totalAmount: totalAmount,
                realSubcat: realSubcat,
                optInCoversSubcategory: optInCoversSubcategory || splitLinesCoverSubcategory,
                virtualAccount: virtualAccount,
                context: context
            )
            // Sin cuentas personales la receta no se aplica (D5): fuera las patas derivadas.
            try reconcileDerivedLegs(
                expense: expense, plan: nil, existing: derivedLegs, holder: nil,
                virtualAccount: virtualAccount, destinations: [:], context: context)
            try finishExpensePass(expense, shouldSave: shouldSave, context: context)
            return true
        }

        // Path Caso A bridge effective OFF: virtual-only. Sin opt-in (no hay TX real) el
        // virtual es -myShare = mi costo directo. Si el user aprobó el opt-in (TX real
        // -total existe) el virtual pasa a +lent para NO duplicar (B6-25): net = -myShare,
        // idéntico a bridge-ON Caso A. La TX real se PRESERVA — su cleanup destructivo es
        // responsabilidad de `BridgeDeactivationSheet` (freeze vs delete), no del bridge
        // automático — pero sí se preserve+update (monto/fecha) dentro de `bridgeVirtualOnly`.
        if !effectiveBridgeEnabled {
            try bridgeVirtualOnly(
                expense: expense,
                existingRealTx: existingRealTx,
                preservedVirtual: preservedClassifiable,
                deleteStaleReal: false,
                myShareAmount: mySharedAmount,
                lentAmount: lentAmount,
                totalAmount: totalAmount,
                realSubcat: realSubcat,
                optInCoversSubcategory: optInCoversSubcategory || splitLinesCoverSubcategory,
                virtualAccount: virtualAccount,
                groupName: group.name,
                context: context
            )
            // Puente apagado: la receta no se aplica (D5).
            try reconcileDerivedLegs(
                expense: expense, plan: nil, existing: derivedLegs, holder: nil,
                virtualAccount: virtualAccount, destinations: [:], context: context)
            try finishExpensePass(expense, shouldSave: shouldSave, context: context)
            return true
        }

        // Path Caso A modo .full/.completed: la virtual clasificable superviviente (p.ej. de
        // cuando yo era NO-pagador, Caso B) ya no aplica — aquí mi costo lo lleva la TX real
        // `-total` + la virtual lent derivada. Borrarla evita una virtual `-myShare` huérfana.
        if let stale = preservedClassifiable { try deleteLegWithEntries(stale, keep: planTransfers, context: context) }

        // Card 8933: la cuenta que eligió la persona AL EDITAR mueve el registro (`GroupBridgeEditedAccountLogic`). Con otra
        // moneda y una cuenta elegida de esa moneda, el registro se rehace en ella: se retira aquí y lo crea la rama de
        // «primera vez» de abajo con la cuenta elegida, en vez de dejar un borrador en la Bandeja.
        let editedAccount = existingRealTx.map { realTx in
            GroupBridgeEditedAccountLogic.decide(
                isRemoteSync: isRemoteSync,
                recordAccountID: realTx.account?.shortcutID,
                recordCurrency: realTx.currencyCode,
                chosenAccountID: accountForCurrentUser?.shortcutID,
                chosenAccountCurrency: accountForCurrentUser?.currencyCode,
                expenseCurrency: expense.currencyCode)
        }
        // Lo que la persona le puso al registro viejo viaja al nuevo (nota, etiquetas, necesidad): rehacerlo es cambiar de
        // cuenta, no empezar de cero (review adversarial del 2026-11-02).
        var recreatedNote: String?
        var recreatedTagIDs: Set<UUID> = []
        var recreatedNeed: String?
        var recreatedSubcat: Subcategory?
        var recreatedFromGroup: String?
        if editedAccount == .recreateInChosenAccount, let stale = existingRealTx {
            // La categoría viaja solo si la elegiste tú; si la puso el grupo, la nueva nace con la del gasto.
            if GroupBridgeChosenCategoryLogic.decide(
                currentSubcategoryID: stale.subcategory?.shortcutID,
                groupSubcategoryID: realSubcat?.shortcutID,
                fromGroupRaw: stale.subcategoryFromGroupID) == .keep, let chosen = stale.subcategory {
                recreatedSubcat = chosen
                recreatedFromGroup = stale.subcategoryFromGroupID
            }
            recreatedNote = stale.note
            recreatedTagIDs = stale.resolvedTagIDs() ?? []
            recreatedNeed = stale.needOverride
            try deleteLegWithEntries(stale, context: context)
            existingRealTx = nil
        }

        // Path Caso A modo .full/.completed: gestionar TX cuenta real con preserve+update.
        if let realTx = existingRealTx {
            if realTx.currencyCode == expense.currencyCode {
                // PRESERVE+UPDATE: actualizar SOLO campos del grupo.
                realTx.amount = -totalAmount
                realTx.date = FechaDeRegistro.guardable(expense.date)
                realTx.splitTotalAmount = totalAmount
                realTx.splitType = expense.splitType
                // Card 8933: la única excepción a «nunca pisar la cuenta» es la cuenta que la persona eligió al editar.
                if editedAccount == .move, let chosen = accountForCurrentUser { realTx.account = chosen }
                // NUNCA pisar account (salvo esa)/note/tags/currencyCode. La categoría sigue la del gasto solo si
                // la que tiene el registro la puso el grupo (no la tocaste), y una vacía se rellena: la regla A de
                // «la categoría elegida por ti se respeta» (`GroupBridgeChosenCategoryLogic`).
                Self.applyGroupCategory(realSubcat, to: realTx)
                // Recalcular conversión a moneda preferida: amount/date cambiaron.
                realTx.recalculatePreferredCurrency(context: context)
            } else {
                // INCOMPATIBLE currency: delete TX real + draft hint impersonal.
                try deleteLegWithEntries(realTx, context: context)
                existingRealTx = nil
                createDraftCaseA(
                    expense: expense,
                    reason: .currencyChanged,
                    actorName: nil,  // sync remoto no expone "modifiedBy" → impersonal.
                    groupName: group.name,
                    needsSubcategory: realSubcat == nil,
                    context: context
                )
            }
        } else if let providedAccount = accountForCurrentUser,
                  providedAccount.currencyCode == expense.currencyCode {
            // PRIMERA VEZ con cuenta proveída (form local crea, o DraftService.approve).
            let realTx = TransactionItem(
                date: expense.date,
                amount: -totalAmount,
                currencyCode: expense.currencyCode,
                note: expense.expenseDescription.isEmpty ? nil : expense.expenseDescription,
                category: realSubcat?.safeCategory,
                subcategory: realSubcat,
                account: providedAccount
            )
            realTx.splitExpenseID = expenseIDStr
            realTx.splitGroupZoneID = expense.groupZoneID
            realTx.splitTotalAmount = totalAmount
            realTx.splitType = expense.splitType
            // Nace con la categoría del grupo: se apunta para que la siga mientras no la toques.
            realTx.subcategoryFromGroupID = realSubcat?.shortcutID.uuidString
            context.insert(realTx)
            if editedAccount == .recreateInChosenAccount {
                // La categoría que elegiste en el registro viejo viaja al nuevo, con su apunte (regla A).
                if let recreatedSubcat {
                    realTx.subcategory = recreatedSubcat
                    realTx.category = recreatedSubcat.safeCategory
                    realTx.subcategoryFromGroupID = recreatedFromGroup
                }
                if let recreatedNote { realTx.note = recreatedNote }
                Self.carryTransplantedMetadata(
                    to: realTx, tagIDs: recreatedTagIDs, needOverride: recreatedNeed, context: context)
            }
            realTx.recalculatePreferredCurrency(context: context)
            // Enfoque B: exponer la TX real recién creada al bloque fallback de abajo
            // (si su subcat quedó nil, ofrecerá clasificarla vía draft [.subcategory]).
            existingRealTx = realTx
        } else if isRemoteSync {
            // Sync remoto sin cuenta local: draft pendiente con hint contextual.
            let payerName = resolveMemberDisplayName(memberID: expense.paidByMemberID, in: group, context: context)
            createDraftCaseA(
                expense: expense,
                reason: .remoteCreate,
                actorName: payerName,
                groupName: group.name,
                needsSubcategory: realSubcat == nil,
                context: context
            )
        } else {
            // Path local sin cuenta: F4.canSave debió bloquear el form salvo bulk import.
            // `isBulkImport=true` viene del `BridgeActivationSheet` "Importar todo el
            // historial" donde el user intencionalmente itera expenses históricos sin
            // cuenta — el resultado es draft pendiente esperando finalización por user.
            #if DEBUG
            if !isBulkImport {
                assertionFailure("Caso A local sin cuenta — F4 canSave debió bloquear el form")
            }
            #endif
            createDraftCaseA(
                expense: expense,
                reason: .remoteCreate,
                actorName: nil,
                groupName: group.name,
                needsSubcategory: realSubcat == nil,
                context: context
            )
        }

        // Grupos B: con receta, la pata real lleva la categoría de la línea ancla (la primera de gasto). También la que
        // nace en esta pasada con la receta trasplantada del Caso B (card sbvw).
        if let realTx = existingRealTx, !realTx.isDeleted {
            if let transplant {
                realTx.splitLinesRaw = transplant
                Self.carryTransplantedMetadata(
                    to: realTx, tagIDs: transplantedTagIDs, needOverride: transplantedNeed, context: context)
            }
            if let anchor = splitPlan?.anchor, anchor.kind == .expense,
               let subcategoryID = anchor.subcategoryID,
               let anchorSubcat = try Self.subcategory(shortcutID: subcategoryID, context: context) {
                realTx.subcategory = anchorSubcat
                realTx.category = anchorSubcat.safeCategory
            }
        }

        // TX virtual lent (+lentAmount) — siempre regenerada en Caso A `.full/.completed`.
        // `createVirtualLent` es no-op si lent <= 0 (yo solo en el split).
        // Con receta, el préstamo engorda en lo que las líneas derivadas apuntan en «Grupos» (D3): así la pata real
        // netea a la línea ancla en Estadísticas sin tocar el ajuste.
        try createVirtualLent(
            expense: expense,
            lentAmount: lentAmount + (splitPlan.map { GroupSplitLinesBridgeLogic.double($0.extraLoan) } ?? 0),
            totalAmount: totalAmount,
            virtualAccount: virtualAccount,
            context: context
        )
        try reconcileDerivedLegs(
            expense: expense, plan: splitPlan, existing: derivedLegs, holder: existingRealTx,
            virtualAccount: virtualAccount, destinations: recipeDestinations, context: context)
        if splitLinesMismatch {
            createSplitLinesMismatchDraft(
                expense: expense, holder: existingRealTx, myShareAmount: mySharedAmount,
                groupName: group.name, existingPendingDrafts: existingPendingDrafts, context: context)
        }

        // Enfoque B: si la TX real quedó sin subcategoría y el auto-match falla, (re)crear draft
        // [.subcategory] (TX-puntero, mismo mecanismo que Caso B) para clasificar desde el Inbox.
        // Aplica a preserve+update y first-create — las únicas sub-ramas de este path (.full/
        // .completed bridge-ON) que dejan una TX real con subcat=nil; las que crean draft
        // [.account(+subcategory)] ya cubren el ask vía createDraftCaseA. Skip durante
        // DraftService.approve (skipDraftCleanup): ahí el user ya asignó subcat. El cleanup de
        // drafts pendientes (arriba) ya corrió → no duplica; el re-bridge lo recrea (igual que
        // Caso B recrea su draft cada pasada).
        if !splitLinesCoverSubcategory, GroupDraftFinalizationLogic.shouldOfferCaseASubcategoryFallback(
            skipDraftCleanup: skipDraftCleanup,
            hasRealTx: existingRealTx != nil,
            realTxSubcategoryIsNil: existingRealTx?.subcategory == nil,
            autoMatchFailed: realSubcat == nil
        ) {
            createCaseASubcategoryDraft(expense: expense, account: existingRealTx?.account, context: context)
        }

        try finishExpensePass(expense, shouldSave: shouldSave, context: context)
        return true
    }

    // MARK: - La categoría de tu registro (regla A, 3-dic-2026)

    /// Aplica a un registro que el puente CONSERVA la categoría que resuelve el gasto: la pone si el registro no tenía o si
    /// tenía justo la que había puesto el grupo, y en esos casos la apunta en `subcategoryFromGroupID`. La que elegiste tú
    /// se queda. La decisión es `GroupBridgeChosenCategoryLogic`; aquí solo se escribe, y solo lo que cambia (una
    /// reescritura idéntica dejaría el contexto sucio sin motivo).
    static func applyGroupCategory(_ groupSubcategory: Subcategory?, to tx: TransactionItem) {
        let decision = GroupBridgeChosenCategoryLogic.decide(
            currentSubcategoryID: tx.subcategory?.shortcutID,
            groupSubcategoryID: groupSubcategory?.shortcutID,
            fromGroupRaw: tx.subcategoryFromGroupID)
        guard let groupSubcategory else { return }
        if GroupBridgeChosenCategoryLogic.setsGroupSubcategory(decision) {
            tx.subcategory = groupSubcategory
            tx.category = groupSubcategory.safeCategory
        }
        if GroupBridgeChosenCategoryLogic.stampsFromGroup(decision) {
            let raw = groupSubcategory.shortcutID.uuidString
            if tx.subcategoryFromGroupID != raw { tx.subcategoryFromGroupID = raw }
        }
    }

    // MARK: - Venta por cobrar (Grupos B · card 8)

    /// Una venta: sin pata real (tampoco la de un «Sí, registrar» con el puente apagado, ni su borrador pendiente), sin
    /// préstamo y sin líneas de tu parte. Una sola pata en «Grupos» por lo que te deben,
    /// con la categoría de ingreso y `balanceAdjustmentType = "receivable"`, que Estadísticas no cuenta. Reutiliza la
    /// pata clasificable que el puente conserva (así guarda sus etiquetas y su identidad entre pasadas). Si nadie te debe
    /// nada, no hay pata.
    private func bridgeSale(
        expense: SplitExpense,
        existingRealTx: TransactionItem?,
        optInDrafts: [InboxDraft],
        keptLeg: TransactionItem?,
        derivedLegs: [TransactionItem],
        saleSubcategory: Subcategory?,
        myShareAmount: Double,
        virtualAccount: Account,
        context: ModelContext
    ) throws {
        if let real = existingRealTx { try deleteLegWithEntries(real, context: context) }
        for draft in optInDrafts where !draft.isDeleted { context.delete(draft) }
        try reconcileDerivedLegs(
            expense: expense, plan: nil, existing: derivedLegs, holder: nil,
            virtualAccount: virtualAccount, destinations: [:], context: context)

        var leg = keptLeg
        if let current = leg, current.currencyCode != expense.currencyCode {
            try deleteLegWithEntries(current, context: context)
            leg = nil
        }
        guard let amount = GroupSaleBridgeLogic.receivableAmount(total: expense.amount, myShare: myShareAmount)
        else {
            if let leg { try deleteLegWithEntries(leg, context: context) }
            return
        }
        let note = expense.expenseDescription.isEmpty ? nil : expense.expenseDescription
        let receivable: TransactionItem
        if let leg {
            receivable = leg
        } else {
            receivable = TransactionItem(
                date: expense.date, amount: amount, currencyCode: expense.currencyCode, note: note,
                category: saleSubcategory?.safeCategory, subcategory: saleSubcategory, account: virtualAccount)
            context.insert(receivable)
        }
        receivable.amount = amount
        receivable.date = FechaDeRegistro.guardable(expense.date)
        receivable.note = note
        receivable.account = virtualAccount
        receivable.subcategory = saleSubcategory
        receivable.category = saleSubcategory?.safeCategory
        receivable.balanceAdjustmentType = TransactionItem.adjustmentTypeReceivable
        receivable.transferPairID = nil
        receivable.splitLinesRaw = nil
        receivable.splitExpenseID = expense.id.uuidString
        receivable.splitGroupZoneID = expense.groupZoneID
        receivable.splitTotalAmount = expense.amount
        receivable.splitType = expense.splitType
        receivable.recalculatePreferredCurrency(context: context)
    }

    // MARK: - Helpers (M6)

    /// Path "virtual-only" (Caso B y Caso A bridge-OFF): el bridge NO crea TX real
    /// automáticamente, pero reconcilia el virtual con cualquier TX real coexistente
    /// (opt-in user-driven aprobado, o legacy de cuando el bridge estaba ON):
    ///   - Hay TX real `-total` que sobrevive → virtual `+lent` (compensa; net = -myShare).
    ///     Idéntico a bridge-ON Caso A. Si `lent == 0` → sin virtual (el real ya es mi costo).
    ///   - NO hay TX real → virtual `-myShare` (mi costo directo).
    /// Resuelve el doble conteo B6-25 (virtual `-myShare` + real `-total`, mismo signo).
    /// - Parameter deleteStaleReal: `true` solo en Caso B bridge-ON (la TX real solo tiene
    ///   sentido cuando yo soy payer; un cambio de payer con bridge ON la vuelve obsoleta).
    /// - Parameter preservedVirtual: la TX virtual clasificable `-myShare` superviviente del
    ///   cleanup (con subcat manual / tags del usuario). En la rama `.myShareCost` se hace
    ///   upsert (preserva su identidad y metadatos); en `.lendingToCompensateReal`/`.noVirtual`
    ///   se BORRA (el usuario tiene TX real → la virtual `-myShare` sobra).
    /// Card sbvw: la pata que hereda la receta hereda también las etiquetas y la necesidad de la que se va, si no tiene
    /// propias. Tags CSV-first (regla del CSV mirror), como el trasplante por cambio de divisa.
    static func carryTransplantedMetadata(
        to leg: TransactionItem, tagIDs: Set<UUID>, needOverride: String?, context: ModelContext
    ) {
        if !tagIDs.isEmpty, leg.resolvedTagIDs()?.isEmpty ?? true {
            leg.setTags(from: TagResolver.fetchOrEmpty(
                ids: tagIDs, in: context, errorContext: "GroupTransactionBridge/splitLinesTransplant"))
        }
        if leg.needOverride == nil, let needOverride { leg.needOverride = needOverride }
    }

    /// Devuelve la pata `-myShare` que queda en «Grupos» (la que lleva la receta en el Caso B), o `nil` si no queda ninguna.
    /// - Parameters:
    ///   - keepTransfers: recargas de una receta que sigue viva: su entrada no se va con la pata real que se borra.
    ///   - inheritedSplitLines: la receta que la pata NUEVA hereda de la pata real que se va (card sbvw).
    @discardableResult
    private func bridgeVirtualOnly(
        expense: SplitExpense,
        existingRealTx: TransactionItem?,
        preservedVirtual: TransactionItem?,
        deleteStaleReal: Bool,
        keepTransfers: Set<UUID> = [],
        inheritedSplitLines: String? = nil,
        myShareAmount: Double,
        lentAmount: Double,
        totalAmount: Double,
        realSubcat: Subcategory?,
        optInCoversSubcategory: Bool,
        virtualAccount: Account,
        groupName: String,
        context: ModelContext
    ) throws -> TransactionItem? {
        var realTx = existingRealTx
        if deleteStaleReal, let stale = realTx {
            try deleteLegWithEntries(stale, keep: keepTransfers, context: context)
            realTx = nil
        }

        // Preserve+update del real superviviente: SOLO monto/fecha/grupo (jamás cuenta/
        // note/tags ni una subcat ya puesta). Con la divisa cambiada no se toca: se conserva y se avisa.
        if let realTx, realTx.currencyCode != expense.currencyCode {
            // Decisión B de Jürgen (8-dic-2026, ticket `bridge-virtual-only-currency-mismatch-is-silent`): con el puente
            // apagado, un gasto cuya divisa ya no es la del registro real CONSERVA el registro (es de la persona, y el
            // puente apagado no borra nada suyo), NO crea la pata virtual en la divisa nueva (compensaría un registro que
            // no cuadra) y deja en la Bandeja el mismo aviso «cambió de divisa» que el puente encendido.
            if let preservedVirtual { try deleteLegWithEntries(preservedVirtual, context: context) }
            createDraftCaseA(
                expense: expense,
                reason: .currencyChanged,
                actorName: nil,  // sync remoto no expone "modifiedBy" → impersonal.
                groupName: groupName,
                needsSubcategory: realSubcat == nil,
                context: context
            )
            return nil
        }
        if let realTx {
            realTx.amount = -totalAmount
            realTx.date = FechaDeRegistro.guardable(expense.date)
            realTx.splitTotalAmount = totalAmount
            realTx.splitType = expense.splitType
            // La categoría, con la misma regla que `bridgeExpense`: sigue la del gasto si no la tocaste.
            Self.applyGroupCategory(realSubcat, to: realTx)
            realTx.recalculatePreferredCurrency(context: context)
        }

        switch BridgeBranchLogic.decideVirtualReconciliation(
            hasRealTx: realTx != nil,
            lentAmount: lentAmount
        ) {
        case .myShareCost:
            let kept = createCaseBVirtualMyShare(
                expense: expense,
                existing: preservedVirtual,
                myShareAmount: myShareAmount,
                realSubcat: realSubcat,
                optInCoversSubcategory: optInCoversSubcategory,
                virtualAccount: virtualAccount,
                context: context
            )
            if let kept, let inheritedSplitLines, !GroupSplitLinesBridgeLogic.mayCarryRecipe(kept.splitLinesRaw) {
                kept.splitLinesRaw = inheritedSplitLines
            }
            return kept
        case .lendingToCompensateReal:
            // El usuario tiene TX real -total → la virtual `-myShare` clasificable sobra.
            if let preservedVirtual { try deleteLegWithEntries(preservedVirtual, context: context) }
            try createVirtualLent(
                expense: expense,
                lentAmount: lentAmount,
                totalAmount: totalAmount,
                virtualAccount: virtualAccount,
                context: context
            )
        case .noVirtual:
            // real -total ya es mi costo total (yo solo en el split) → sin virtual.
            if let preservedVirtual { try deleteLegWithEntries(preservedVirtual, context: context) }
        }
        return nil
    }

    /// Crea la TX virtual `+lent` (sistema "Préstamo a grupos") que compensa una TX real
    /// `-total`: net (real `-total` + virtual `+lent`) = `-myShare`. No-op si `lent <= 0`.
    /// Reusada por bridge-ON Caso A (`bridgeExpense`) y por `bridgeVirtualOnly`.
    /// Saldo inicial (deuda de apertura): crea SOLO una TX virtual en la cuenta "Grupos"
    /// reflejando la obligación heredada (+ si me deben, − si debo), con una subcategoría
    /// de sistema dedicada. NUNCA toca cuenta real ni crea drafts — no hubo movimiento de
    /// dinero real hoy. Idempotente: delete+recreate de las TX por `splitExpenseID`.
    private func bridgeOpeningBalance(
        _ expense: SplitExpense,
        in group: SplitGroup,
        currentMemberID: String,
        context: ModelContext
    ) throws {
        let expenseIDStr = expense.id.uuidString

        // Cleanup idempotente: borrar TODAS las TX previas de este saldo inicial (son
        // derivadas). No hay drafts asociados (un saldo inicial nunca los crea).
        let existing = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == expenseIDStr }
        ))
        for tx in existing { context.delete(tx) }

        // Mi share en esta arista (0 si soy el acreedor, que no tiene share propio).
        let expenseID = expense.id
        let myShare = try context.fetch(FetchDescriptor<SplitShare>(
            predicate: #Predicate { $0.expenseID == expenseID && $0.memberID == currentMemberID }
        )).first?.amount ?? 0

        let isCreditor = expense.paidByMemberID == currentMemberID
        guard let plan = OpeningBalanceBridgeLogic.plan(
            isCreditor: isCreditor, myShare: myShare, amount: expense.amount
        ) else {
            // No involucrado en esta arista → ninguna TX personal.
            return
        }

        let role: GroupBridgeSystemEntities.SystemSubcategoryRole = plan.role == .owed ? .openingBalanceOwed : .openingBalanceDebt
        let subcat = try GroupBridgeSystemEntities.systemSubcategory(role: role, context: context)
        let virtualAccount = try GroupBridgeSystemEntities.ensureSystemAccount(
            currencyCode: expense.currencyCode,
            colorHint: group.colorHex,
            context: context
        )

        let tx = TransactionItem(
            date: expense.date,
            amount: plan.txAmount,
            currencyCode: expense.currencyCode,
            note: expense.expenseDescription.isEmpty ? nil : expense.expenseDescription,
            category: subcat.safeCategory,
            subcategory: subcat,
            account: virtualAccount
        )
        tx.splitExpenseID = expenseIDStr
        tx.splitGroupZoneID = expense.groupZoneID
        tx.splitTotalAmount = expense.amount
        tx.splitType = expense.splitType
        context.insert(tx)
        tx.recalculatePreferredCurrency(context: context)
    }

    private func createVirtualLent(
        expense: SplitExpense,
        lentAmount: Double,
        totalAmount: Double,
        virtualAccount: Account,
        context: ModelContext
    ) throws {
        guard lentAmount > 0 else { return }
        let loanSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .loanToGroups, context: context)
        let virtualLent = TransactionItem(
            date: expense.date,
            amount: lentAmount,  // M6: lent (no totalAmount como M5).
            currencyCode: expense.currencyCode,
            note: expense.expenseDescription.isEmpty ? nil : expense.expenseDescription,
            category: loanSubcat.safeCategory,
            subcategory: loanSubcat,
            account: virtualAccount
        )
        virtualLent.splitExpenseID = expense.id.uuidString
        virtualLent.splitGroupZoneID = expense.groupZoneID
        virtualLent.splitTotalAmount = totalAmount  // ref al gasto total origen.
        virtualLent.splitType = expense.splitType
        context.insert(virtualLent)
        virtualLent.recalculatePreferredCurrency(context: context)
    }

    /// Caso B (otro pagó): TX virtual -myShare con subcat manual o draft TX-puntero.
    /// **Upsert** con preserve+update: si `existing != nil` se preserva su identidad (y su
    /// subcat manual / tags / needOverride / cuenta), actualizando SOLO los campos derivados
    /// del grupo (monto/fecha/nota/split*). A diferencia del Caso A real, la NOTA aquí SÍ se
    /// deriva de `expenseDescription` — no es editable en la UI (vive en `centralContent`,
    /// bloqueada) y es el título visible del gasto.
    /// No-op de CREACIÓN si `myShareAmount <= 0` (no participo en la división → sin costo
    /// personal); en ese caso, si había una `existing`, se BORRA (evita una TX huérfana con
    /// monto stale). Simétrico con `createVirtualLent` (`lent > 0`).
    /// Devuelve la pata que queda (actualizada, rehecha o nueva), o `nil` si tu parte es 0.
    @discardableResult
    private func createCaseBVirtualMyShare(
        expense: SplitExpense,
        existing: TransactionItem?,
        myShareAmount: Double,
        realSubcat: Subcategory?,
        optInCoversSubcategory: Bool,
        virtualAccount: Account,
        context: ModelContext
    ) -> TransactionItem? {
        let expenseIDStr = expense.id.uuidString
        let derivedNote = expense.expenseDescription.isEmpty ? nil : expense.expenseDescription

        guard myShareAmount > 0 else {
            // Con preserve, dejar la TX existente la volvería huérfana (monto stale) → borrar.
            if let existing { context.delete(existing) }
            return nil
        }

        let tx: TransactionItem
        if let existing, existing.currencyCode == expense.currencyCode {
            // UPDATE preserve: SOLO campos del grupo (jamás cuenta/tags/subcat ya puesta/
            // needOverride). Nota derivada del gasto (no editable en Caso B).
            existing.amount = -myShareAmount
            existing.date = FechaDeRegistro.guardable(expense.date)
            existing.note = derivedNote
            existing.splitTotalAmount = expense.amount
            existing.splitType = expense.splitType
            // La categoría sigue la del gasto si no la tocaste; una vacía se rellena (`GroupBridgeChosenCategoryLogic`).
            // Residual documentado: `subcategory` es to-one CloudKit-lazy
            // SIN mirror CSV — en la ventana de hidratación multi-device puede leerse nil y
            // este fill pisar una subcat manual aún no hidratada con el auto-match. NO es
            // regresión (el delete+recreate previo la pisaba SIEMPRE); el cierre real exige
            // un mirror de subcat en TransactionItem (cambio de schema, fuera de este fix).
            Self.applyGroupCategory(realSubcat, to: existing)
            existing.recalculatePreferredCurrency(context: context)
            tx = existing
        } else if let existing {
            // Currency INCOMPATIBLE (el gasto cambió de moneda): delete + recreate CON
            // trasplante de los metadatos del usuario (independientes de la moneda).
            // La categoría viaja si la elegiste tú; si la puso el grupo, la nueva lleva la de ahora (`GroupBridgeChosenCategoryLogic`).
            let categoryDecision = GroupBridgeChosenCategoryLogic.decide(
                currentSubcategoryID: existing.subcategory?.shortcutID,
                groupSubcategoryID: realSubcat?.shortcutID,
                fromGroupRaw: existing.subcategoryFromGroupID)
            let carriedSubcat = GroupBridgeChosenCategoryLogic.setsGroupSubcategory(categoryDecision)
                ? realSubcat : existing.subcategory
            let carriedFromGroup = GroupBridgeChosenCategoryLogic.stampsFromGroup(categoryDecision)
                ? realSubcat?.shortcutID.uuidString : existing.subcategoryFromGroupID
            // Tags CSV-first (regla CSV mirror): la relación M2M puede venir nil en ventana
            // lazy con sync activo — leerla directo perdería las etiquetas del usuario.
            let carriedTags = TagResolver.fetchOrEmpty(
                ids: existing.resolvedTagIDs() ?? [],
                in: context,
                errorContext: "GroupTransactionBridge/currencyTransplant"
            )
            let carriedNeedOverride = existing.needOverride
            // La receta de líneas (Grupos B) viaja con la pata: la nueva divisa la deja sin cuadrar y la pasada lo avisa.
            let carriedSplitLines = existing.splitLinesRaw
            context.delete(existing)
            let newTx = insertVirtualMyShareTx(
                expense: expense, myShareAmount: myShareAmount, note: derivedNote,
                subcategory: carriedSubcat ?? realSubcat, virtualAccount: virtualAccount,
                context: context
            )
            newTx.needOverride = carriedNeedOverride
            newTx.splitLinesRaw = carriedSplitLines
            newTx.subcategoryFromGroupID = carriedSubcat == nil ? nil : carriedFromGroup
            newTx.setTags(from: carriedTags)
            tx = newTx
        } else {
            // CREATE (primera vez): sin `existing`, no hay metadatos que preservar.
            tx = insertVirtualMyShareTx(
                expense: expense, myShareAmount: myShareAmount, note: derivedNote,
                subcategory: realSubcat, virtualAccount: virtualAccount,
                context: context
            )
            // Nace con la categoría del grupo: se apunta para que la siga mientras no la toques.
            tx.subcategoryFromGroupID = realSubcat?.shortcutID.uuidString
        }

        // Draft TX-puntero para asignar subcat si la TX quedó sin clasificar (path heredado
        // M5). Se decide por el estado FINAL de la TX (`tx.subcategory == nil`) — no por el
        // auto-match — para no recrear el puntero sobre una TX ya clasificada manualmente.
        // Skip si un draft opt-in pendiente ya pide la subcategoría (B6-26 parte 2).
        if GroupDraftFinalizationLogic.shouldCreateVirtualSubcategoryPointer(
            autoMatchFailed: tx.subcategory == nil,
            optInDraftCoversSubcategory: optInCoversSubcategory
        ) {
            let draft = InboxDraft(
                note: expense.expenseDescription,
                amount: -myShareAmount,
                date: expense.date,
                account: virtualAccount,
                subcategory: nil,
                sourceType: .groupExpense,
                confidenceAmount: 1.0,
                confidenceDate: 1.0,
                confidenceMerchant: 1.0,
                confidenceSubcategory: nil,
                needsUserInput: [DraftInputRequirement.subcategory],
                splitExpenseID: expenseIDStr,
                splitGroupZoneID: expense.groupZoneID,
                splitSettlementID: nil,
                targetTransactionID: nil
            )
            context.insert(draft)
        }
        return tx
    }

    /// Construye e inserta la TX virtual `-myShare` con los campos derivados del gasto.
    /// Compartido por las ramas recreate-con-trasplante y create del upsert de Caso B —
    /// un campo `split*` nuevo se añade en UN solo sitio.
    private func insertVirtualMyShareTx(
        expense: SplitExpense,
        myShareAmount: Double,
        note: String?,
        subcategory: Subcategory?,
        virtualAccount: Account,
        context: ModelContext
    ) -> TransactionItem {
        let newTx = TransactionItem(
            date: expense.date,
            amount: -myShareAmount,
            currencyCode: expense.currencyCode,
            note: note,
            category: subcategory?.safeCategory,
            subcategory: subcategory,
            account: virtualAccount
        )
        newTx.splitExpenseID = expense.id.uuidString
        newTx.splitGroupZoneID = expense.groupZoneID
        newTx.splitTotalAmount = expense.amount
        newTx.splitType = expense.splitType
        context.insert(newTx)
        newTx.recalculatePreferredCurrency(context: context)
        return newTx
    }

    /// Caso A en sesión solo-grupos: M5 puro (TX1 virtual -myShare + TX2 virtual +totalAmount sistema).
    /// TX1 reusa el upsert de Caso B → preserva la subcat manual / tags entre re-bridges.
    private func createGroupsOnlyCaseAVirtualPair(
        expense: SplitExpense,
        preservedVirtual: TransactionItem?,
        myShareAmount: Double,
        lentAmount: Double,
        totalAmount: Double,
        realSubcat: Subcategory?,
        optInCoversSubcategory: Bool,
        virtualAccount: Account,
        context: ModelContext
    ) {
        let expenseIDStr = expense.id.uuidString
        // TX1 virtual -myShare (idéntica a Caso B): reusa el helper de Caso B (upsert) en vez de
        // duplicar la TX + su draft puntero. El propio helper borra `preservedVirtual` si
        // myShare==0 (pagador sin parte: prestó el total → solo se crea la TX2 +total de abajo).
        createCaseBVirtualMyShare(
            expense: expense,
            existing: preservedVirtual,
            myShareAmount: myShareAmount,
            realSubcat: realSubcat,
            optInCoversSubcategory: optInCoversSubcategory,
            virtualAccount: virtualAccount,
            context: context
        )

        // TX2 virtual +totalAmount sistema (préstamo). Skip si lent==0.
        if lentAmount > 0 {
            do {
                let loanSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .loanToGroups, context: context)
                let tx2 = TransactionItem(
                    date: expense.date,
                    amount: totalAmount,
                    currencyCode: expense.currencyCode,
                    note: expense.expenseDescription.isEmpty ? nil : expense.expenseDescription,
                    category: loanSubcat.safeCategory,
                    subcategory: loanSubcat,
                    account: virtualAccount
                )
                tx2.splitExpenseID = expenseIDStr
                tx2.splitGroupZoneID = expense.groupZoneID
                tx2.splitTotalAmount = totalAmount
                tx2.splitType = expense.splitType
                context.insert(tx2)
                tx2.recalculatePreferredCurrency(context: context)
            } catch {
                // Falla degradada (decisión D-A): la TX1 ya insertada sobrevive — abortar
                // aquí perdería el gasto completo. El saldo virtual queda desbalanceado
                // hasta el próximo re-bridge; la telemetría mide si ocurre en producción.
                #if DEBUG
                print("GroupTransactionBridge: TX2 virtual lent falló: \(error)")
                #endif
                MetricsService.canary(.bridgeVirtualLentTxFailed, detail: "loanToGroups")
            }
        }
    }

    /// M6: Crea InboxDraft pendiente de cuenta para Caso A cuando bridge no puede crear TX real.
    /// Enfoque B: `needsSubcategory` pide además clasificar (sheet combinado) si el auto-match
    /// de subcategoría falló.
    private func createDraftCaseA(
        expense: SplitExpense,
        reason: DraftOriginReason,
        actorName: String?,
        groupName: String,
        needsSubcategory: Bool,
        context: ModelContext
    ) {
        let draft = InboxDraft(
            note: expense.expenseDescription,
            amount: -expense.amount,
            date: expense.date,
            account: nil,
            subcategory: nil,
            sourceType: .groupExpense,
            confidenceAmount: 1.0,
            confidenceDate: 1.0,
            confidenceMerchant: 1.0,
            confidenceSubcategory: nil,
            needsUserInput: GroupDraftFinalizationLogic.caseADraftNeedsUserInput(needsSubcategory: needsSubcategory),
            splitExpenseID: expense.id.uuidString,
            splitGroupZoneID: expense.groupZoneID,
            splitSettlementID: nil,
            targetTransactionID: nil,
            originReasonKey: reason.rawValue,
            originActorName: actorName,
            originGroupName: groupName
        )
        context.insert(draft)
    }

    /// Enfoque B: draft TX-puntero `[.subcategory]` para clasificar una TX real Caso A cuyo
    /// auto-match de subcategoría falló. Mismo mecanismo que Caso B (`createCaseBVirtualMyShare`):
    /// el dispatch de `approveDraft` localiza la TX por `splitExpenseID && subcategory == nil` y
    /// le asigna la subcat (no crea TX nueva). `account` es el de la TX real (solo display).
    private func createCaseASubcategoryDraft(expense: SplitExpense, account: Account?, context: ModelContext) {
        let draft = InboxDraft(
            note: expense.expenseDescription,
            amount: -expense.amount,
            date: expense.date,
            account: account,
            subcategory: nil,
            sourceType: .groupExpense,
            confidenceAmount: 1.0,
            confidenceDate: 1.0,
            confidenceMerchant: 1.0,
            confidenceSubcategory: nil,
            needsUserInput: [DraftInputRequirement.subcategory],
            splitExpenseID: expense.id.uuidString,
            splitGroupZoneID: expense.groupZoneID,
            splitSettlementID: nil,
            targetTransactionID: nil
        )
        context.insert(draft)
    }

    /// Resolver displayName del miembro pagador (snapshot al crear draft).
    private func resolveMemberDisplayName(memberID: String, in group: SplitGroup, context: ModelContext) -> String? {
        // SwiftData no soporta `$0.id.uuidString == String` con tipos valor — convertir antes.
        // Si `memberID` no es UUID válido, retorna nil (degrade graceful para snapshot opcional).
        guard let memberUUID = UUID(uuidString: memberID) else { return nil }
        let zoneID = group.cloudKitZoneID
        let descriptor = FetchDescriptor<SplitMember>(
            predicate: #Predicate { $0.groupZoneID == zoneID && $0.id == memberUUID }
        )
        do {
            return try context.fetch(descriptor).first?.displayName
        } catch {
            Self.logger.error("resolveMemberDisplayName: fetch failed for \(memberID, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// El cierre de cada camino de `bridgeExpense`: lo por cobrar y lo cobrado de las ventas del grupo dependen de este gasto
    /// (Grupos B · card 10), y van en el mismo `save()`.
    private func finishExpensePass(_ expense: SplitExpense, shouldSave: Bool, context: ModelContext) throws {
        try reconcileReceivablesOrDefer(zoneID: expense.groupZoneID, context: context)
        try saveIfNeeded(shouldSave: shouldSave, context: context)
    }

    private func saveIfNeeded(shouldSave: Bool, context: ModelContext) throws {
        guard shouldSave else { return }
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        Task { await BudgetAlertService.shared.checkBudgetsAndNotify() }
    }

    /// Bridge remote expenses received in a sync batch. Called after context.save().
    /// `ids`: re-fetch en ESTE context (mainContext) en lugar de pasar objetos `SplitExpense` —
    /// el sync persiste los expenses y luego invoca esto con sus IDs; re-fetchear evita objetos stale.
    ///
    /// Devuelve los IDs ATENDIDOS DE VERDAD: fila encontrada, grupo resuelto y `bridgeExpense` devolviendo
    /// `true`. Quedan fuera los que este método salta (fila que ya no existe, grupo que aún no ha bajado),
    /// los que su `catch` por gasto se traga y —la parte que no se ve— los que `bridgeExpense` deja en
    /// estado INCOMPLETO sin lanzar: el member propio todavía sin marcar, las shares que no han bajado. Es
    /// lo que permite a `GroupsPendingBridgeIntent` desarmarse POR ID en vez de por lote: sin esta
    /// distinción, un gasto que nunca obtuvo su transacción personal desaparecía en silencio junto a los
    /// que sí. **Precondición del llamador:** haber comprobado `isDomainOpenForBridge()`.
    @discardableResult
    func bridgeRemoteExpenses(ids: [UUID]) throws -> Set<UUID> {
        let context = try requireContext()
        guard !ids.isEmpty else { return [] }
        let idSet = Set(ids)
        let expenses = try context.fetch(FetchDescriptor<SplitExpense>()).filter { idSet.contains($0.id) }
        // DIAG: re-bridge por sync remoto (distingue del edit local). Quitar tras QA.
        Self.logger.info("bridgeRemoteExpenses count=\(expenses.count, privacy: .public)")

        var bridged: Set<UUID> = []
        // Grupos B · card 10: lo cobrado se repasa una vez por grupo al final del lote, no en cada gasto.
        try batchingReceivables(context: context) {
        for expense in expenses {
            // Find the group for this expense
            let zoneID = expense.groupZoneID
            let groupDescriptor = FetchDescriptor<SplitGroup>(
                predicate: #Predicate { $0.cloudKitZoneID == zoneID }
            )
            guard let group = try context.fetch(groupDescriptor).first else { continue }

            do {
                // M6: isRemoteSync=true marca path remoto. Sin accountForCurrentUser local
                // → bridge crea draft pendiente con hint si Caso A y no existe TX real.
                if try bridgeExpense(expense, in: group, accountForCurrentUser: nil, isRemoteSync: true, shouldSave: false) {
                    bridged.insert(expense.id)
                }
            } catch {
                #if DEBUG
                print("GroupTransactionBridge: Failed to bridge expense \(expense.id): \(error)")
                #endif
            }
        }
        }

        // El `save()` va ANTES del return a propósito: si lanza, el llamador no recibe ningún ID y la
        // intención sigue armada entera — lo puenteado en memoria no llegó a disco.
        try context.save()
        // UI refresh handled by SplitSyncManager's deferred markRemoteChangePending()
        return bridged
    }

    // MARK: - Settlement Bridge (A0-Bridge: Caso C + D)

    /// A0-Bridge: bridge para settlements. Solo procesa si `settlement.isConfirmed == true`.
    ///
    /// **Caso C** (yo `from`): TX1 virtual `+amount` con sistema "Pago de liquidación" (income).
    /// Si `userType ∈ .full|.completed` Y `accountForCurrentUser != nil`:
    ///   TX2 cuenta real `-amount` con sistema "Liquidación enviada" (expense).
    ///   + persiste defaultSettlementAccount preference.
    /// Si cuenta proveída es nil (form skipped): InboxDraft `groupSettlement` con
    ///   subcategory="Liquidación enviada", account=nil, splitSettlementID.
    /// Sin sesión privada (solo-grupos): solo TX1 virtual; NO draft. UI muestra toast upsell.
    ///
    /// **Caso D** (yo `to`, reactivo): TX1 virtual `-amount` con sistema "Cobro de préstamo" (expense).
    /// Si `.full|.completed`: InboxDraft `groupSettlement` con subcategory="Liquidación recibida",
    ///   amount=+amount, splitSettlementID. User finaliza desde Inbox para crear TX cuenta real.
    /// Si es solo-grupos: solo TX1 virtual; NO draft.
    ///
    /// Idempotency: delete + recreate (mismo patrón que bridgeExpense).
    ///
    /// Devuelve si la liquidación quedó **ATENDIDA**, con el mismo contrato que `bridgeExpense`: `false`
    /// solo para los estados INCOMPLETOS que pueden resolverse después (todavía sin confirmar, o el
    /// `SplitMember` propio aún sin marcar). Una liquidación entre terceros SÍ está atendida — es una
    /// decisión firme, no un estado a medias.
    @discardableResult
    func bridgeSettlement(
        _ settlement: SplitSettlement,
        in group: SplitGroup,
        accountForCurrentUser: Account? = nil,
        shouldSave: Bool = true
    ) throws -> Bool {
        let context = try requireContext()

        // Gate de dominio (handover) — gemelo del de `bridgeExpense`, mismo racional (incluido el
        // del log fuera de `#if DEBUG`).
        guard Self.isDomainOpenForBridge() else {
            Self.logger.info("bridgeSettlement: skip — groups domain sealed for a new user on this device")
            return false
        }

        // Paso 10 · gemelo del de `bridgeExpense`: esta liquidación ya está en el Panel como movimiento
        // personal conservado en una desasociación anterior de ESTA misma cuenta. Ver allí el racional,
        // incluido que deja de frenar cuando el movimiento conservado ya no está.
        guard !GroupsDetachedBridgeLedger.stillHoldsBridge(
            settlementID: settlement.id.uuidString,
            associatedSub: GroupsAccountAssociation.shared.associatedSub,
            context: context) else {
            Self.logger.info("bridgeSettlement: skip — settlement kept as a personal movement on a previous detach")
            return true
        }

        // Solo bridge si confirmed. NO atendida: confirmarla es una edición REMOTA de una fila que este
        // device ya tiene, y esas no se re-clasifican en `newSettlements` ⇒ darla por decidida aquí la
        // dejaría sin puentear cuando la confirmen.
        guard settlement.isConfirmed else { return false }

        // Find current user.
        // pending/rejected members no triguean bridge.
        let zoneID = group.cloudKitZoneID
        // Identidad RESUELTA — gemelo del de `bridgeExpense`, mismo racional: con el flag pelado, a quien
        // acaba de entrar al grupo no se le reconoce como parte de la liquidación hasta el arranque
        // siguiente, y su cobro o su pago no llega a sus cuentas.
        guard let currentMember = try GroupExpenseService.resolveCurrentUserMember(
                  inZone: zoneID, context: context),
              currentMember.isActive else { return false }
        let currentMemberID = currentMember.id.uuidString

        // Determinar caso C/D. Skip si user no es from ni to (settlement entre otros).
        let isCaseC = settlement.fromMemberID == currentMemberID
        let isCaseD = settlement.toMemberID == currentMemberID
        guard isCaseC || isCaseD else {
            // Grupos B · card 10: una liquidación que dejó de incluirte (la editaron) ya no cubre tus ventas.
            try reconcileReceivablesOrDefer(zoneID: zoneID, context: context)
            try saveIfNeeded(shouldSave: shouldSave && context.hasChanges, context: context)
            return true
        }

        // Idempotency: delete previous TX/Drafts.
        let settlementIDStr = settlement.id.uuidString
        let existingTxs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitSettlementID == settlementIDStr }
        ))
        for tx in existingTxs { context.delete(tx) }

        let existingDrafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitSettlementID == settlementIDStr }
        ))
        // Solo se sustituyen los borradores PENDIENTES. Los opt-in se preservan (mismo razonamiento que
        // bridgeExpense), y los ya RESUELTOS también: el aprobado es la marca de que esta liquidación ya se
        // registró en una cuenta, y el rechazado, la de que la persona no quiere registrarla. Borrarlos aquí
        // era lo que hacía volver a preguntar tras un borrado tardío (ticket
        // `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`).
        //
        // Los avisos de importe cambiado (`isSettlementAmountChangeNotice`) no cuentan aquí ni se sustituyen: no dicen
        // si la liquidación se registró, y los gestiona `reconcileAmountChangeNotices` al final.
        let resolution = GroupSettlementDraftResolutionLogic.resolution(
            of: existingDrafts.filter { !$0.isSettlementAmountChangeNotice }.map(\.status))
        // Lo que baja por el espejo de otro dispositivo puede traer un pendiente junto a la marca: el re-puente ya lo
        // sustituye arriba; en frío lo poda `pruneSettlementDraftsAlreadyResolved`.
        for draft in existingDrafts where !draft.isSettlementAmountChangeNotice
            && GroupSettlementDraftResolutionLogic.isReplacedOnReBridge(
                status: draft.status, optInPersonalOnly: draft.optInPersonalOnly) {
            context.delete(draft)
        }

        let amount = settlement.amount
        let currencyCode = settlement.currencyCode
        let hasPrivateSession = SessionState.shared.hasPrivateSession

        // Caso C: si bridge OFF se omiten TX2 cuenta real + draft auto. La creación
        // queda diferida al alert opt-in del form que crea draft Inbox bajo demanda.
        // Caso D mantiene draft auto (entrante via sync — el draft en Inbox actúa como
        // opt-in natural; user aprueba o ignora).
        let effectiveBridgeEnabled = BridgeModeResolver.shared.isBridgeEnabled(
            for: group, context: context
        )

        // Cuenta virtual SIEMPRE se crea (representa saldo del grupo).
        let virtualAccount = try GroupBridgeSystemEntities.ensureSystemAccount(
            currencyCode: currencyCode,
            colorHint: group.colorHex,
            context: context
        )

        if isCaseC {
            // TX1 virtual: +amount sistema "Pago de liquidación" (income).
            let payoffSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .settlementPayment, context: context)
            let tx1 = TransactionItem(
                date: settlement.date,
                amount: amount,
                currencyCode: currencyCode,
                note: settlement.note,
                category: payoffSubcat.safeCategory,
                subcategory: payoffSubcat,
                account: virtualAccount
            )
            tx1.splitSettlementID = settlementIDStr
            tx1.splitGroupZoneID = zoneID
            context.insert(tx1)
            tx1.recalculatePreferredCurrency(context: context)

            // TX2 en cuenta real solo con vida personal en este teléfono Y bridge effective ON, y nunca si el
            // pago ya se registró en una cuenta (marca de aprobación): sería el mismo dinero dos veces.
            if hasPrivateSession && effectiveBridgeEnabled && resolution != .approved {
                if let account = accountForCurrentUser {
                    let sentSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .settlementSent, context: context)
                    let tx2 = TransactionItem(
                        date: settlement.date,
                        amount: -amount,
                        currencyCode: currencyCode,
                        note: settlement.note,
                        category: sentSubcat.safeCategory,
                        subcategory: sentSubcat,
                        account: account
                    )
                    tx2.splitSettlementID = settlementIDStr
                    tx2.splitGroupZoneID = zoneID
                    context.insert(tx2)
                    tx2.recalculatePreferredCurrency(context: context)
                    // M6: NO defaults — eliminada persistencia de defaultSettlementAccount.
                } else if resolution == nil {
                    // Sin cuenta proveída: draft pendiente. La subcat sistema es opcional (el user
                    // la completa en Inbox); do/catch para no tragar un error real con try?.
                    let sentSubcat: Subcategory?
                    do {
                        sentSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .settlementSent, context: context)
                    } catch {
                        Self.logger.error("bridgeSettlement: systemSubcategory(settlementSent) failed: \(error.localizedDescription, privacy: .public)")
                        sentSubcat = nil
                    }
                    let draft = InboxDraft(
                        note: settlement.note ?? "",
                        amount: -amount,
                        date: settlement.date,
                        account: nil,
                        subcategory: sentSubcat,
                        sourceType: .groupSettlement,
                        confidenceAmount: 1.0,
                        confidenceDate: 1.0,
                        confidenceMerchant: 1.0,
                        confidenceSubcategory: 1.0,
                        needsUserInput: [DraftInputRequirement.account],
                        splitExpenseID: nil,
                        splitGroupZoneID: zoneID,
                        splitSettlementID: settlementIDStr,
                        targetTransactionID: nil
                    )
                    context.insert(draft)
                }
            }
        } else if isCaseD {
            // TX1 virtual: -amount sistema "Cobro de préstamo" (expense).
            let collectSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .loanCollection, context: context)
            let tx1 = TransactionItem(
                date: settlement.date,
                amount: -amount,
                currencyCode: currencyCode,
                note: settlement.note,
                category: collectSubcat.safeCategory,
                subcategory: collectSubcat,
                account: virtualAccount
            )
            tx1.splitSettlementID = settlementIDStr
            tx1.splitGroupZoneID = zoneID
            context.insert(tx1)
            tx1.recalculatePreferredCurrency(context: context)

            // Con vida personal: draft groupSettlement para asignar cuenta real, salvo que la persona ya lo
            // resolviera (aprobado o rechazado): ese borrador sigue ahí y no se vuelve a preguntar.
            // M6: NO defaults universales — sin preselect, user siempre elige cuenta.
            if hasPrivateSession && resolution == nil {
                let receivedSubcat: Subcategory?
                do {
                    receivedSubcat = try GroupBridgeSystemEntities.systemSubcategory(role: .settlementReceived, context: context)
                } catch {
                    Self.logger.error("bridgeSettlement: systemSubcategory(settlementReceived) failed: \(error.localizedDescription, privacy: .public)")
                    receivedSubcat = nil
                }
                let draft = InboxDraft(
                    note: settlement.note ?? "",
                    amount: amount,
                    date: settlement.date,
                    account: nil,
                    subcategory: receivedSubcat,
                    sourceType: .groupSettlement,
                    confidenceAmount: 1.0,
                    confidenceDate: 1.0,
                    confidenceMerchant: 1.0,
                    confidenceSubcategory: 1.0,
                    needsUserInput: [DraftInputRequirement.account],
                    splitExpenseID: nil,
                    splitGroupZoneID: zoneID,
                    splitSettlementID: settlementIDStr,
                    targetTransactionID: nil
                )
                context.insert(draft)
            }
        }

        // Ticket `settlement-amount-edited-after-approval-leaves-the-bank-stale`: si el importe cambió y la persona ya lo
        // registró en una cuenta real, el Inbox avisa. La transacción real no se toca aquí (D7): solo si acepta el aviso.
        if hasPrivateSession {
            let counterpartID = isCaseC ? settlement.toMemberID : settlement.fromMemberID
            Self.reconcileAmountChangeNotices(
                for: settlement,
                expectsOutflow: isCaseC,
                drafts: existingDrafts.filter { $0.isSettlementAmountChangeNotice || $0.status != .pending },
                counterpartName: resolveMemberDisplayName(memberID: counterpartID, in: group, context: context),
                groupName: group.name,
                context: context)
        }

        // Grupos B · card 10: un pago que te hacen (o que haces) mueve tu saldo, y con él lo cobrado de tus ventas.
        try reconcileReceivablesOrDefer(zoneID: zoneID, context: context)

        if shouldSave {
            try context.save()
            SessionState.shared.incrementDataVersion()
            WidgetDataCache.updateCache(context: context)
        }
        return true
    }

    // MARK: - Aviso de importe cambiado tras aprobar

    /// **Aplica `GroupSettlementAmountChangeLogic` a una liquidación**: pone al día el aviso pendiente, lo crea o retira los
    /// que sobran. No guarda. `drafts` son los borradores de esa liquidación que siguen vivos (las marcas y los avisos; los
    /// pendientes de «¿a qué cuenta llegó?» no cuentan). `expectsOutflow` es el sentido que la liquidación tiene HOY para
    /// mí (yo pago ⇒ `true`), `nil` si no se pudo resolver. Devuelve si escribió algo.
    ///
    /// El aviso NO lleva cuenta ni subcategoría (Jürgen, 8-dic-2026): la fila y la hoja las leen de la transacción real a
    /// través de la marca (`InboxDraft.settlementAmountChangeTarget(in:)`), que es lo único que el ajuste toca. Copiarlas
    /// al aviso hacía que un dispositivo anterior a la marca lo tomara por un borrador listo y lo registrara en esa cuenta.
    /// Tampoco se enlaza a la transacción (`InboxDraft.isSettlementAmountChangeNotice` dice por qué): ajustar la resuelve
    /// por la marca. Un aviso pendiente de antes de este cambio pierde las dos en la siguiente pasada.
    @discardableResult
    static func reconcileAmountChangeNotices(
        for settlement: SplitSettlement,
        expectsOutflow: Bool?,
        drafts: [InboxDraft],
        counterpartName: String?,
        groupName: String,
        context: ModelContext
    ) -> Bool {
        let marks = drafts.filter {
            $0.sourceType == .groupSettlement && $0.status == .approved && !$0.isSettlementAmountChangeNotice
        }
        // Orden estable, el más antiguo primero: dos dispositivos con los mismos avisos conservan el mismo.
        let notices = drafts.filter(\.isSettlementAmountChangeNotice).sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
            return ($0.syncID?.uuidString ?? "") < ($1.syncID?.uuidString ?? "")
        }
        guard !marks.isEmpty || !notices.isEmpty else { return false }

        let plan = GroupSettlementAmountChangeLogic.plan(
            settlementAmount: settlement.amount,
            settlementCurrency: settlement.currencyCode,
            expectsOutflow: expectsOutflow,
            marks: marks.map {
                .init(amount: $0.amount,
                      transactionAmount: $0.approvedTransaction?.amount,
                      transactionCurrency: $0.approvedTransaction?.currencyCode)
            },
            notices: notices.map { .init(status: $0.status, amount: $0.amount) })

        var wrote = false
        if let amount = plan.pendingAmount,
           let mark = marks.first(where: { $0.approvedTransaction != nil }) {
            if let index = plan.keepPendingIndex {
                // Solo lo que cambia: el arranque pasa por aquí cada vez, y una reescritura idéntica guardaría para nada.
                let notice = notices[index]
                var changed = false
                if notice.amount != amount { notice.amount = amount; changed = true }
                if notice.account != nil { notice.account = nil; changed = true }
                if notice.subcategory != nil { notice.subcategory = nil; changed = true }
                if let counterpartName, notice.originActorName != counterpartName {
                    notice.originActorName = counterpartName
                    changed = true
                }
                if !groupName.isEmpty, notice.originGroupName != groupName {
                    notice.originGroupName = groupName
                    changed = true
                }
                if changed {
                    notice.updatedAt = Date.now
                    wrote = true
                }
            } else {
                let notice = InboxDraft(
                    note: settlement.note ?? mark.note,
                    amount: amount,
                    date: settlement.date,
                    account: nil,
                    subcategory: nil,
                    sourceType: .groupSettlement,
                    confidenceAmount: 1.0,
                    confidenceDate: 1.0,
                    confidenceMerchant: 1.0,
                    confidenceSubcategory: 1.0,
                    needsUserInput: [],
                    splitGroupZoneID: settlement.groupZoneID,
                    splitSettlementID: settlement.id.uuidString,
                    originReasonKey: DraftOriginReason.settlementAmountChanged.rawValue,
                    originActorName: counterpartName,
                    originGroupName: groupName
                )
                context.insert(notice)
                logger.notice("settlementAmountChange: notice created")
                wrote = true
            }
        }
        for index in plan.deleteIndices {
            InboxRowPruneCoordinator.shared.pruneRow(notices[index].persistentModelID)
            context.delete(notices[index])
            wrote = true
        }
        return wrote
    }

    /// **En frío, pone al día los avisos de importe cambiado de todas las liquidaciones con marca o aviso.** Cubre lo que el
    /// re-puente no ve: la transacción real que llega por CloudKit después de la marca, el aviso duplicado que creó otro
    /// dispositivo y el que borró una versión anterior de la app. Corre en `AppBootstrapper.retryPendingBridges`, detrás de
    /// sus gates, y solo con vida personal en este teléfono. Una liquidación que ya no existe retira sus avisos pendientes.
    @discardableResult
    static func reconcileSettlementAmountChangeNotices(context: ModelContext) throws -> Int {
        guard SessionState.shared.hasPrivateSession else { return 0 }
        let settlementRaw = DraftSourceType.groupSettlement.rawValue
        let approvedRaw = DraftStatus.approved.rawValue
        let noticeKey = DraftOriginReason.settlementAmountChanged.rawValue
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate {
                $0.sourceTypeRaw == settlementRaw && $0.splitSettlementID != nil
                    && ($0.statusRaw == approvedRaw || $0.originReasonKey == noticeKey)
            }))
        guard !drafts.isEmpty else { return 0 }
        let byID = Dictionary(grouping: drafts) { $0.splitSettlementID ?? "" }

        var touched = 0
        for (idString, group) in byID {
            guard let uuid = UUID(uuidString: idString) else { continue }
            var descriptor = FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == uuid })
            descriptor.fetchLimit = 1
            guard let settlement = try context.fetch(descriptor).first else {
                for notice in group where notice.isSettlementAmountChangeNotice && notice.status == .pending {
                    InboxRowPruneCoordinator.shared.pruneRow(notice.persistentModelID)
                    context.delete(notice)
                    touched += 1
                }
                continue
            }
            let zoneID = settlement.groupZoneID
            var groupDescriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.cloudKitZoneID == zoneID })
            groupDescriptor.fetchLimit = 1
            // Sin grupo, u oculto, no hay a quién seguir: se retiran los pendientes, como el re-puente que no corre.
            guard let splitGroup = try context.fetch(groupDescriptor).first, !splitGroup.isHiddenForAll else {
                for notice in group where notice.isSettlementAmountChangeNotice && notice.status == .pending {
                    InboxRowPruneCoordinator.shared.pruneRow(notice.persistentModelID)
                    context.delete(notice)
                    touched += 1
                }
                continue
            }
            let me = try GroupExpenseService.resolveCurrentUserMember(inZone: zoneID, context: context)
            let myID = me?.id.uuidString
            // Ya no soy parte de la liquidación (la editaron a otros dos): nada que ajustar, fuera los pendientes.
            if let myID, myID != settlement.fromMemberID, myID != settlement.toMemberID {
                for notice in group where notice.isSettlementAmountChangeNotice && notice.status == .pending {
                    InboxRowPruneCoordinator.shared.pruneRow(notice.persistentModelID)
                    context.delete(notice)
                    touched += 1
                }
                continue
            }
            let expectsOutflow = myID.map { $0 == settlement.fromMemberID }
            let counterpartID = myID.map { $0 == settlement.fromMemberID
                ? settlement.toMemberID : settlement.fromMemberID }
            let counterpartName: String?
            if let counterpartID, let memberUUID = UUID(uuidString: counterpartID) {
                var memberDescriptor = FetchDescriptor<SplitMember>(
                    predicate: #Predicate { $0.groupZoneID == zoneID && $0.id == memberUUID })
                memberDescriptor.fetchLimit = 1
                counterpartName = try context.fetch(memberDescriptor).first?.displayName
            } else {
                counterpartName = nil
            }
            if reconcileAmountChangeNotices(
                for: settlement, expectsOutflow: expectsOutflow, drafts: group, counterpartName: counterpartName,
                groupName: splitGroup.name, context: context) {
                touched += 1
            }
        }
        guard touched > 0 else { return 0 }
        try context.save()
        SessionState.shared.incrementDataVersion()
        logger.notice("reconcileSettlementAmountChangeNotices touched=\(touched, privacy: .public)")
        return touched
    }

    /// Bridge remote settlements received via sync. Llamado desde SplitSyncManager.
    /// Solo procesa settlements confirmed (skipea unconfirmed).
    /// `ids`: re-fetch en ESTE context (mainContext) — ver `bridgeRemoteExpenses(ids:)`.
    ///
    /// Devuelve los IDs atendidos, con el mismo contrato que su gemelo de gastos: una liquidación entre
    /// terceros cuenta como atendida (decisión firme), pero una todavía sin confirmar o con el member
    /// propio sin resolver NO — esos estados se resuelven después y su bridge no puede darse por hecho.
    @discardableResult
    func bridgeRemoteSettlements(ids: [UUID]) throws -> Set<UUID> {
        let context = try requireContext()
        guard !ids.isEmpty else { return [] }
        let idSet = Set(ids)
        let settlements = try context.fetch(FetchDescriptor<SplitSettlement>()).filter { idSet.contains($0.id) }

        var bridged: Set<UUID> = []
        try batchingReceivables(context: context) {
        for settlement in settlements {
            let zoneID = settlement.groupZoneID
            let groupDescriptor = FetchDescriptor<SplitGroup>(
                predicate: #Predicate { $0.cloudKitZoneID == zoneID }
            )
            guard let group = try context.fetch(groupDescriptor).first else { continue }

            do {
                if try bridgeSettlement(settlement, in: group, accountForCurrentUser: nil, shouldSave: false) {
                    bridged.insert(settlement.id)
                }
            } catch {
                #if DEBUG
                print("GroupTransactionBridge: Failed to bridge settlement \(settlement.id): \(error)")
                #endif
            }
        }
        }

        try context.save()
        return bridged
    }

    /// Remove all bridged TransactionItems and InboxDrafts vinculadas a un settlement.
    func unbridgeSettlement(settlementID: String) throws {
        let context = try requireContext()

        let txs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitSettlementID == settlementID }
        ))
        let zones = Self.zones(of: txs)
        for tx in txs { context.delete(tx) }

        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitSettlementID == settlementID }
        ))
        for draft in drafts { context.delete(draft) }

        // Grupos B · card 10: sin ese pago, lo que cubría de tus ventas vuelve a estar por cobrar.
        let excluded = UUID(uuidString: settlementID).map { Set([$0]) } ?? []
        for zone in zones { try reconcileReceivables(zoneID: zone, excludingSettlements: excluded, context: context) }

        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    /// Remove all bridged TransactionItems and InboxDrafts vinculadas a un expense.
    /// A0-Bridge: el modelo M5 puede crear 1-2 TX por expense + un draft groupExpense
    /// con targetTransactionID. Esta función borra TODAS las entidades con `splitExpenseID == X`.
    func unbridgeExpense(expenseID: String) throws {
        let context = try requireContext()

        let txs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == expenseID }
        ))
        let zones = Self.zones(of: txs)
        // Grupos B: la entrada de una recarga no lleva `splitExpenseID` (D4); se borra con su pata.
        for tx in txs { try deleteLegWithEntries(tx, context: context) }

        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitExpenseID == expenseID }
        ))
        for draft in drafts { context.delete(draft) }

        // Grupos B · card 10: sin ese gasto, tu saldo en el grupo cambia, y con él lo cobrado de tus ventas.
        let excluded = UUID(uuidString: expenseID).map { Set([$0]) } ?? []
        for zone in zones { try reconcileReceivables(zoneID: zone, excludingExpenses: excluded, context: context) }

        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    // MARK: - Transacción que ajusta un aviso de importe cambiado

    /// **La transacción real que ajusta el aviso de importe cambiado, resuelta por la marca**: la única marca viva
    /// (aprobada, con transacción) de esa liquidación. `nil` si no hay ninguna o hay dos (dos dispositivos que aprobaron el
    /// mismo pago: no se elige una a ciegas). La usan `DraftService` al ajustar, la hoja y la fila del Inbox.
    static func amountChangeTarget(
        settlementID: String?, in context: ModelContext
    ) throws -> (mark: InboxDraft, transaction: TransactionItem)? {
        guard let settlementID else { return nil }
        let settlementRaw = DraftSourceType.groupSettlement.rawValue
        let approvedRaw = DraftStatus.approved.rawValue
        let live = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate {
                $0.sourceTypeRaw == settlementRaw && $0.splitSettlementID == settlementID && $0.statusRaw == approvedRaw
            }))
            .filter { !$0.isSettlementAmountChangeNotice && $0.approvedTransaction != nil }
        guard live.count == 1, let mark = live.first, let transaction = mark.approvedTransaction else { return nil }
        return (mark, transaction)
    }

    // MARK: - Poda de borradores de liquidación ya aprobada

    /// **En frío, retira los borradores pendientes de una liquidación que la persona ya resolvió**
    /// (`GroupSettlementDraftResolutionLogic.redundantPendingDrafts`). Corre en `AppBootstrapper.retryPendingBridges`, detrás
    /// de sus gates (store listo y dominio abierto): un `save()` durante un import es el SIGTRAP que esos gates evitan.
    @discardableResult
    static func pruneSettlementDraftsAlreadyResolved(context: ModelContext) throws -> Int {
        let settlementRaw = DraftSourceType.groupSettlement.rawValue
        // Los avisos de importe cambiado no son borradores de «¿a qué cuenta llegó?»: ni resuelven ni se podan aquí.
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == settlementRaw && $0.splitSettlementID != nil }))
            .filter { !$0.isSettlementAmountChangeNotice }
        let redundant = GroupSettlementDraftResolutionLogic.redundantPendingDrafts(
            drafts.map { ($0.splitSettlementID, $0.status, $0.optInPersonalOnly) })
        guard !redundant.isEmpty else { return 0 }
        for index in redundant {
            InboxRowPruneCoordinator.shared.pruneRow(drafts[index].persistentModelID)
            context.delete(drafts[index])
        }
        try context.save()
        SessionState.shared.incrementDataVersion()
        logger.notice("pruneSettlementDraftsAlreadyResolved removed=\(redundant.count, privacy: .public)")
        return redundant.count
    }

    // MARK: - Unbridge por borrado REMOTO (tombstone de un canal de sync)

    /// Des-puentea EN LOTE los gastos y liquidaciones que un canal de sync acaba de borrar por
    /// tombstone remoto, con UN SOLO `save()` para toda la página/batch.
    ///
    /// **Por qué existe además de `unbridgeExpense`/`unbridgeSettlement`:** esos cierran con su propio
    /// `save()` + `incrementDataVersion()` + `updateCache()` por llamada, y los dos canales aplican los
    /// tombstones DENTRO de un bucle por delta. Llamarlos ahí dentro pone un `save()` del `mainContext`
    /// COMPARTIDO por fila borrada. Este acumula y cierra una sola vez, simétrico al bridge de alta
    /// (`bridgeExpenseIDs`, que también se drena al terminar la página).
    ///
    /// **Por qué unbridge y NO `freezeForSoftDelete`:** el freeze es para cuando desaparece el GRUPO
    /// ENTERO (salir, expulsión, soft-delete) y existe para preservar el rastro de gastos que SÍ
    /// ocurrieron. Un gasto SUELTO que el pagador borró no ocurrió, y aquí manda la simetría con el
    /// borrado LOCAL (`GroupExpenseService.performExpenseDeletion` → `unbridgeExpense`, y
    /// `deleteSettlement` → `unbridgeSettlement`): si el device que borra DESTRUYE su `TransactionItem`
    /// y el que recibe el tombstone la CONGELA, los dos Panel nunca convergen — se cambiaría una
    /// divergencia por otra, y la congelada además queda sin dueño (el gasto ya no existe en el grupo).
    ///
    /// Un ID cuyo gasto ya no tiene nada colgando no produce escritura: idempotente y sin `save()`
    /// espurio, que es lo que permite pasarle TODOS los tombstones de la página sin mirar si la fila
    /// local existía — un tombstone re-emitido de un gasto que este device ya no tiene sigue siendo la
    /// única señal capaz de limpiar una `TransactionItem` que quedó suelta.
    ///
    /// - Returns: cuántas `TransactionItem` y cuántos `InboxDraft` se borraron.
    @discardableResult
    func unbridgeDeletedRemotely(
        expenseIDs: Set<UUID>, settlementIDs: Set<UUID>
    ) throws -> (transactions: Int, drafts: Int) {
        guard !expenseIDs.isEmpty || !settlementIDs.isEmpty else { return (0, 0) }
        let context = try requireContext()

        var deletedTxs = 0
        var deletedDrafts = 0
        var touchedZones: Set<String> = []

        // Un fetch por ID con igualdad EXACTA sobre el opcional (el mismo `#Predicate` concreto que ya
        // usan `unbridgeExpense`/`unbridgeSettlement`, y el único patrón probado en device sobre estos
        // campos), en vez de un fetch amplio + filtro en memoria: los IDs de una página son pocos y el
        // corpus de TX bridgeadas puede ser de miles.
        for id in expenseIDs {
            let key = id.uuidString
            for tx in try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == key }
            )) {
                // Grupos B: con la pata se va la entrada de su recarga, que no lleva `splitExpenseID` (D4).
                for entry in try Self.derivedEntries(of: tx, context: context) where !entry.isDeleted {
                    context.delete(entry); deletedTxs += 1
                }
                touchedZones.formUnion(Self.zones(of: [tx]))
                context.delete(tx); deletedTxs += 1
            }
            for draft in try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == key }
            )) {
                context.delete(draft); deletedDrafts += 1
            }
        }

        for id in settlementIDs {
            let key = id.uuidString
            for tx in try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitSettlementID == key }
            )) {
                touchedZones.formUnion(Self.zones(of: [tx]))
                context.delete(tx); deletedTxs += 1
            }
            for draft in try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitSettlementID == key }
            )) {
                context.delete(draft); deletedDrafts += 1
            }
        }

        guard deletedTxs > 0 || deletedDrafts > 0 else { return (0, 0) }

        // Grupos B · card 10: lo borrado movía tu saldo en esos grupos; lo cobrado de tus ventas se rehace sin ello.
        for zone in touchedZones {
            try reconcileReceivables(
                zoneID: zone, excludingExpenses: expenseIDs, excludingSettlements: settlementIDs, context: context)
        }

        SaveBreadcrumb.willSave("GroupTransactionBridge.unbridgeDeletedRemotely")
        try context.save()
        SaveBreadcrumb.didSave("GroupTransactionBridge.unbridgeDeletedRemotely")
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)

        #if DEBUG
        Self.logger.info("unbridgeDeletedRemotely txs=\(deletedTxs, privacy: .public) drafts=\(deletedDrafts, privacy: .public)")
        #endif
        return (deletedTxs, deletedDrafts)
    }

    // MARK: - Freeze on Soft-delete / Leave / Remove

    /// Clasificación pure-logic por tipo de TX bridgeada al limpiar tras soft-delete/leave/remove.
    /// TX cuenta real → libera 3 IDs (preserva monto/fecha/cuenta/subcat/note/tags).
    /// TX virtual sistema → preserva intacta (rastro "presté X" / "me liquidaron").
    enum SoftDeleteCleanupAction {
        case releaseRealAccountTx
        case preserveVirtualSystemTx
    }

    /// Pure-logic classifier: decide qué hacer con una TX bridgeada en el cleanup.
    nonisolated static func classifyForSoftDelete(transactionAccountIsSystem: Bool) -> SoftDeleteCleanupAction {
        transactionAccountIsSystem ? .preserveVirtualSystemTx : .releaseRealAccountTx
    }

    /// Pure-logic helper: si el grupo está hidden, no bridgear sus expenses.
    /// Defensa-en-profundidad contra invitados fresh-install que reciben SplitGroup ya hidden.
    nonisolated static func shouldBridgeExpense(groupIsHidden: Bool) -> Bool { !groupIsHidden }

    /// Pure-logic plan computado a partir de fetches del context. Testeable sin context.
    struct FreezePlan {
        let txsToRelease: [TransactionItem]
        let draftsToConvert: [InboxDraft]
        /// Punteros de clasificación `[.subcategory]` redundantes: su TX se preserva en el freeze,
        /// así que el draft sobra y, convertido a manual, duplicaría la TX al aprobarlo. Se borran.
        let draftsToDelete: [InboxDraft]
    }

    /// Pure-logic: dado un array de TX/drafts ya fetcheados, devuelve qué hacer con cada uno.
    /// Idempotente: si TX/draft ya está limpio, lo excluye del plan (no se modifica).
    nonisolated static func computeFreezePlan(transactions: [TransactionItem], drafts: [InboxDraft]) -> FreezePlan {
        let txsToRelease = transactions.filter { tx in
            // Solo TX cuenta real (no system). TX ya liberadas (IDs nil) excluidas.
            guard tx.account?.isSystemAccount == false else { return false }
            return tx.splitExpenseID != nil || tx.splitSettlementID != nil || tx.splitGroupZoneID != nil
        }
        let groupExpenseRaw = DraftSourceType.groupExpense.rawValue
        let groupSettlementRaw = DraftSourceType.groupSettlement.rawValue

        var draftsToConvert: [InboxDraft] = []
        var draftsToDelete: [InboxDraft] = []
        for draft in drafts where draft.sourceTypeRaw == groupExpenseRaw || draft.sourceTypeRaw == groupSettlementRaw {
            // El aviso de importe cambiado de una liquidación ya aprobada ofrece ajustar una transacción que ya existe:
            // convertido a manual, aprobarlo crearía OTRA. Se borra, con su liquidación fuera ya no hay nada que avisar.
            if draft.isSettlementAmountChangeNotice {
                draftsToDelete.append(draft)
                continue
            }
            // Puntero de clasificación: draft `.groupExpense` que SOLO pide subcategoría (no cuenta)
            // y apunta a una TX existente vía `splitExpenseID`. Esa TX se preserva en el freeze (la
            // real, liberada arriba; o la virtual sistema, intacta), así que el user la clasifica
            // editándola directamente — el draft es redundante. Convertido a manual duplicaría la TX
            // al aprobarlo (el path genérico de `approveDraft` inserta una TransactionItem nueva). →
            // borrarlo. Si el puntero quedó huérfano (sin TX para su `splitExpenseID`), cae a convert
            // y no se pierde el rastro del gasto. Los drafts `[.account]` (Caso A pendiente de cuenta)
            // y los `.groupSettlement` NO son punteros — siguen convirtiéndose a manual.
            if draft.sourceTypeRaw == groupExpenseRaw,
               draft.needsUserInput.contains(DraftInputRequirement.subcategory),
               !draft.needsUserInput.contains(DraftInputRequirement.account),
               let splitID = draft.splitExpenseID,
               transactions.contains(where: { $0.splitExpenseID == splitID }) {
                draftsToDelete.append(draft)
            } else {
                draftsToConvert.append(draft)
            }
        }
        return FreezePlan(txsToRelease: txsToRelease, draftsToConvert: draftsToConvert, draftsToDelete: draftsToDelete)
    }

    /// Libera TX cuenta real (nilea splitExpenseID/splitSettlementID/splitGroupZoneID) +
    /// convierte drafts `groupExpense`/`groupSettlement` a `.manual` preservando cached fields.
    /// Reemplaza el destructive `unbridgeExpenses` eliminado — preserva el rastro financiero.
    /// Idempotente: TX/drafts ya limpios se excluyen del plan.
    func freezeForSoftDelete(group: SplitGroup) throws {
        try freezeForSoftDelete(zoneID: group.cloudKitZoneID)
    }

    /// Igual que `freezeForSoftDelete(group:)` pero por zona, para los caminos donde el `SplitGroup` YA no
    /// existe cuando toca soltar el puente: el tombstone remoto del grupo entero borra la fila dentro de la
    /// transacción del apply, y el drenaje corre después. Refetchear el grupo ahí devuelve `nil` y la
    /// limpieza se saltaba entera — el `SplitGroup` es solo el portador del `cloudKitZoneID`, que es lo
    /// único que esta función necesita.
    func freezeForSoftDelete(zoneID: String) throws {
        let context = try requireContext()

        let txDescriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitGroupZoneID == zoneID }
        )
        let transactions = try context.fetch(txDescriptor)

        let draftDescriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitGroupZoneID == zoneID }
        )
        let drafts = try context.fetch(draftDescriptor)

        let plan = Self.computeFreezePlan(transactions: transactions, drafts: drafts)

        // Grupos B: la entrada de una recarga (sin punteros, D4) se queda como una transferencia normal: pierde la marca
        // de línea, que la ataba al puente. Su salida en «Grupos» se conserva como el resto de patas virtuales.
        var releasedEntries = 0
        for tx in transactions {
            for entry in try Self.derivedEntries(of: tx, context: context) where entry.splitLinesRaw != nil {
                entry.splitLinesRaw = nil
                releasedEntries += 1
            }
        }

        // TX cuenta real: libera 3 IDs. Preserva monto/fecha/cuenta/subcat/note/tags.
        // Y la receta de líneas: suelta del gasto, ya no describe nada.
        for tx in plan.txsToRelease {
            tx.splitExpenseID = nil
            tx.splitSettlementID = nil
            tx.splitGroupZoneID = nil
            tx.splitLinesRaw = nil
        }

        // Drafts groupExpense/groupSettlement: convert a manual. Preserva cached fields.
        let manualRaw = DraftSourceType.manual.rawValue
        for draft in plan.draftsToConvert {
            draft.sourceTypeRaw = manualRaw
            draft.splitExpenseID = nil
            draft.splitSettlementID = nil
            draft.splitGroupZoneID = nil
            draft.needsUserInput = []
        }

        // Punteros de clasificación redundantes: su TX se preserva → el draft sobra. Borrarlo
        // evita la TX duplicada que produciría aprobarlo ya convertido a manual.
        for draft in plan.draftsToDelete {
            context.delete(draft)
        }

        guard !plan.txsToRelease.isEmpty || !plan.draftsToConvert.isEmpty || !plan.draftsToDelete.isEmpty
            || releasedEntries > 0 else { return }

        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)

        #if DEBUG
        Self.logger.info("freezeForSoftDelete zone=\(zoneID, privacy: .public) released=\(plan.txsToRelease.count, privacy: .public) converted=\(plan.draftsToConvert.count, privacy: .public) deleted=\(plan.draftsToDelete.count, privacy: .public)")
        #endif
    }

    // MARK: - Category Matching

    /// La subcategoría personal que casa con el nombre que viaja en el gasto de grupo. La regla es UNA para el puente, el
    /// formulario y «Partir» (`GroupSubcategoryMatchLogic`, card 10u2): exacto antes que «contiene»; entre homónimas, la de
    /// usuario, la visible, la de gasto y el menor `shortcutID`. Así formulario y puente deciden venta con la misma.
    static func matchSubcategory(name: String?, context: ModelContext) -> Subcategory? {
        guard let name, !name.isEmpty else { return nil }

        let descriptor = FetchDescriptor<Subcategory>()
        let all: [Subcategory]
        do {
            all = try context.fetch(descriptor)
        } catch {
            logger.error("matchSubcategory: Subcategory fetch failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        let candidates = all.map {
            GroupSubcategoryMatchLogic.Candidate(
                name: $0.name, isSystem: $0.isAnySystem, isHidden: !$0.isVisible || !$0.safeCategory.isVisible,
                isIncome: $0.safeCategory.isIncome, key: $0.shortcutID.uuidString)
        }
        return GroupSubcategoryMatchLogic.bestIndex(for: name, in: candidates).map { all[$0] }
    }

}

// MARK: - Resolución de un borrador de liquidación

/// **Qué dicen los borradores que ya existen de una liquidación sobre su lado real** (ticket
/// `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`).
///
/// Aprobar el borrador de una liquidación crea la transacción real SIN `splitSettlementID` (D7 de `DraftService`: el
/// bridge la borraría al re-puentear). Lo que queda como marca es un borrador APROBADO de esa liquidación, enlazado a la
/// transacción y creado en el mismo guardado (`DraftService.approveDraft`). El re-puente lo lee aquí:
///
/// - `.approved`: el pago ya está en una cuenta. Se rehace la pata virtual y nada más: ni borrador ni pata real del
///   Caso C, que serían el mismo dinero dos veces.
/// - `.rejected`: la persona no quiere registrarlo. Se rehace la pata virtual, y la pata real del Caso C solo si el
///   formulario trae una cuenta elegida ahora (un gesto explícito); borrador nuevo, no.
/// - `nil`: nada resuelto; el bridge pregunta como siempre.
///
/// El aprobado gana al rechazado: si conviven, el dinero ya se registró.
nonisolated enum GroupSettlementDraftResolutionLogic {

    enum Resolution: Equatable {
        case approved
        case rejected
    }

    static func resolution(of statuses: [DraftStatus]) -> Resolution? {
        if statuses.contains(.approved) { return .approved }
        if statuses.contains(.rejected) { return .rejected }
        return nil
    }

    /// El re-puente sustituye solo los borradores pendientes que creó él. El opt-in lo creó el formulario (su TX virtual ya
    /// existe y el bridge no lo recrearía), y el resuelto es la decisión de la persona.
    static func isReplacedOnReBridge(status: DraftStatus, optInPersonalOnly: Bool) -> Bool {
        status == .pending && !optInPersonalOnly
    }

    /// Los borradores que sobran en frío: los pendientes que creó el bridge para una liquidación que la persona ya resolvió
    /// (su marca de aprobación, o un rechazo). Aparecen cuando otro dispositivo re-puenteó antes de que lo resuelto le
    /// llegara por el espejo (un receptor tardío con grupos que converge, un dispositivo que puentea el mismo id). Aprobarlos
    /// ya no duplica (`DraftService` lo rechaza), pero el Inbox volvería a preguntar. Devuelve los índices.
    static func redundantPendingDrafts(
        _ drafts: [(settlementID: String?, status: DraftStatus, optInPersonalOnly: Bool)]
    ) -> [Int] {
        let resolved = Set(drafts.compactMap { $0.status != .pending ? $0.settlementID : nil })
        return drafts.indices.filter { index in
            let draft = drafts[index]
            guard let id = draft.settlementID, resolved.contains(id) else { return false }
            return isReplacedOnReBridge(status: draft.status, optInPersonalOnly: draft.optInPersonalOnly)
        }
    }
}

// MARK: - Errors

enum GroupTransactionBridgeError: LocalizedError {
    case noContext

    var errorDescription: String? {
        switch self {
        case .noContext:
            return "GroupTransactionBridge: No ModelContext available"
        }
    }
}
