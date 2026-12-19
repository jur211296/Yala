//
//  GastoCompartidoRepartidoTests.swift
//  YalaTests
//
//  Card YAL-619 (Jürgen, 19-dic-2026): «ayer repartí este gasto compartido y hoy ha vuelto a aparecer en bandeja pero ya
//  está repartido». El gasto «SIP», S/ 510, de «Jurpi ❤️»: lo pagó Pia, la parte entera es de Jürgen y con «Partir» la
//  dejó como recarga a su tarjeta Sip. En Registros, la pata sin categoría y con el %; en Pendientes, otra vez
//  «SIP · Falta: Categoría · S/ -510».
//
//  La causa: el puente daba por contestada la categoría solo si la receta de «Partir» SE APLICABA en esa pasada. Una
//  pasada sin aplicarla —la cuenta destino que aún no bajó a este teléfono, la sesión privada que aún no está al
//  reabrir— devolvía la pata a «tu parte sin categoría» y rehacía el puntero, y nadie lo quitaba después. El arreglo:
//  una receta guardada cubre la categoría (en el puente) y la limpieza quita los punteros que ya existen.
//
//  Harness ON-DISK con los tres stores (molde `GastoCompartidoDobleTests`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Bandeja · el gasto compartido ya repartido no vuelve a Pendientes (YAL-619)", .serialized, .privateSessionMarksIsolated)
@MainActor
struct GastoCompartidoRepartidoTests {

    // MARK: - Montaje

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GastoCompartidoRepartido-\(UUID().uuidString)", isDirectory: true)
        do { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) } catch {
            Issue.record("No se pudo crear \(dir): \(error)")
        }
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "GCR-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "GCR-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "GCR-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private struct Ids {
        let group = UUID()
        let expense = UUID()
        let me = UUID()
        let pia = UUID()
        /// La tarjeta Sip: la misma identidad en los dos teléfonos (viaja por la sincronización personal).
        let sip = UUID()
    }

    /// Lo de Jürgen: «SIP», S/ 510, lo pagó Pia, la parte entera es tuya y el gasto no trae categoría.
    @discardableResult
    private func montar(_ context: ModelContext, _ ids: Ids, conTarjetaSip: Bool = true) throws -> SplitExpense {
        let group = SplitGroup(name: "Jurpi ❤️", currencyCode: "PEN")
        group.id = ids.group
        group.cloudKitZoneID = "\(SplitGroupZone.zonePrefix)\(ids.group.uuidString)"
        context.insert(group)
        let zone = group.cloudKitZoneID
        let yo = SplitMember(groupZoneID: zone, displayName: "Jür", isCurrentUser: true)
        yo.id = ids.me
        let pia = SplitMember(groupZoneID: zone, displayName: "Pia")
        pia.id = ids.pia
        context.insert(yo)
        context.insert(pia)
        if conTarjetaSip { try insertarSip(context, ids) }
        let expense = SplitExpense(groupZoneID: zone, amount: 510, currencyCode: "PEN", expenseDescription: "SIP",
                                   paidByMemberID: ids.pia.uuidString, splitType: "percentage", subcategoryName: nil)
        expense.id = ids.expense
        context.insert(expense)
        context.insert(SplitShare(expenseID: ids.expense, memberID: ids.me.uuidString, amount: 510, groupZoneID: zone))
        context.insert(SplitShare(expenseID: ids.expense, memberID: ids.pia.uuidString, amount: 0, isPaid: true,
                                  groupZoneID: zone))
        try context.save()
        return expense
    }

    private func insertarSip(_ context: ModelContext, _ ids: Ids) throws {
        let sip = Account(name: "Sip", currencyCode: "PEN", colorHex: "#222222", iconName: "tram", type: "card")
        sip.shortcutID = ids.sip
        context.insert(sip)
        try context.save()
    }

    private func conPuente<T>(_ context: ModelContext, privada: Bool = true, _ body: () throws -> T) rethrows -> T {
        GroupTransactionBridge.shared.setContext(context)
        let previa = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = privada
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            SessionState.shared.hasPrivateSession = previa
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            GroupTransactionBridge.shared._testClearContext()
        }
        return try body()
    }

    private func pasada(_ context: ModelContext, _ ids: Ids, privada: Bool = true) throws {
        _ = try conPuente(context, privada: privada) {
            try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [ids.expense])
        }
    }

    private func pendientes(_ context: ModelContext, _ ids: Ids) throws -> [InboxDraft] {
        let id = ids.expense.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate {
            $0.splitExpenseID == id && $0.statusRaw == "pending"
        }))
    }

    private func patas(_ context: ModelContext, _ ids: Ids) throws -> [TransactionItem] {
        let id = ids.expense.uuidString
        return try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == id }))
    }

    /// La receta de «Partir»: toda tu parte como recarga a Sip.
    private func receta(_ ids: Ids) -> [GroupSplitLinesRecipe.Line] {
        [.transfer(amount: 510, destinationAccountID: ids.sip)]
    }

    /// Lo que hace «Partir» en la Bandeja: la pata que el puente conserva toma la receta y el puntero se va. Va por el
    /// puente con la limpieza de borradores apagada, como `DraftService.approveGroupExpenseWithSplitLines`.
    private func partir(_ context: ModelContext, _ ids: Ids) throws {
        let pata = try #require(try patas(context, ids).first { $0.account?.isSystemAccount == true })
        pata.splitLinesRaw = GroupSplitLinesRecipe.encode(receta(ids))
        for draft in try pendientes(context, ids) { context.delete(draft) }
        try context.save()
        try pasada(context, ids)
    }

    /// Lo que la limpieza no puede tocar: el gasto, sus repartos y los registros (con su receta).
    private struct Libro: Equatable {
        var gastos: Int
        var repartos: [Double]
        var registros: [String]
    }

    private func libro(_ context: ModelContext, _ ids: Ids) throws -> Libro {
        let expenseID = ids.expense
        let gastos = try context.fetchCount(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID }))
        let repartos = try context.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.expenseID == expenseID }))
        let registros = try context.fetch(FetchDescriptor<TransactionItem>())
            .map { "\($0.amount)|\($0.account?.name ?? "-")|\($0.splitLinesRaw ?? "-")|\($0.subcategory?.name ?? "-")" }
        return Libro(gastos: gastos, repartos: repartos.map(\.amount).sorted(), registros: registros.sorted())
    }

    /// El puntero «Falta: Categoría» que el puente dejaba (o que baja de otro teléfono): tu parte entera, pide solo la
    /// categoría y nadie lo editó.
    private func punteroFantasma(_ context: ModelContext, _ ids: Ids) throws {
        let grupos = try patas(context, ids).first { $0.account?.isSystemAccount == true }?.account
        let draft = InboxDraft(
            note: "SIP", amount: -510, date: .now, account: grupos, subcategory: nil, sourceType: .groupExpense,
            confidenceAmount: 1, confidenceDate: 1, confidenceMerchant: 1, confidenceSubcategory: nil,
            needsUserInput: [DraftInputRequirement.subcategory], splitExpenseID: ids.expense.uuidString,
            splitGroupZoneID: "\(SplitGroupZone.zonePrefix)\(ids.group.uuidString)", splitSettlementID: nil,
            targetTransactionID: nil)
        context.insert(draft)
        draft.syncID = UUID()
        try context.save()
    }

    // MARK: - Control: el caso de partida

    @Test("Control: sin repartir, el gasto pide su categoría; al repartir, el puntero se va")
    func control_sinRepartirPide_alRepartirSeVa() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try pasada(context, ids)
        let antes = try pendientes(context, ids)
        #expect(antes.count == 1)
        #expect(antes.first?.needsUserInput == [DraftInputRequirement.subcategory])
        #expect(antes.first?.amount == -510)

        try partir(context, ids)
        #expect(try pendientes(context, ids).isEmpty)
        // Y la receta se aplicó: la pata de «Grupos» es la recarga, sin categoría (lo que Jürgen ve en Registros).
        #expect(try patas(context, ids).contains { GroupSplitLinesBridgeLogic.mayCarryRecipe($0.splitLinesRaw) })
    }

    // MARK: - El arreglo en el puente

    @Test("Al sincronizar: otro teléfono con la receta pero sin la tarjeta Sip todavía no rehace el «Falta: Categoría»")
    func otroTelefono_recetaSinCuentaDestino_noRehaceElPuntero() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let b = try makeContext(dir)
        defer { b.rollback() }
        // El teléfono B tiene el gasto y la pata con la receta (bajó por la nube), pero la tarjeta Sip aún no.
        try montar(b, ids, conTarjetaSip: false)
        try pasada(b, ids)
        let pata = try #require(try patas(b, ids).first { $0.account?.isSystemAccount == true })
        pata.splitLinesRaw = GroupSplitLinesRecipe.encode(receta(ids))
        for draft in try pendientes(b, ids) { b.delete(draft) }
        try b.save()

        // La sincronización vuelve a pasar el gasto por el puente.
        try pasada(b, ids)
        #expect(try pendientes(b, ids).isEmpty)

        // Y cuando la tarjeta llega, la receta se aplica sin dejar nada en la Bandeja.
        try insertarSip(b, ids)
        try pasada(b, ids)
        #expect(try pendientes(b, ids).isEmpty)
    }

    @Test("Al reabrir: una pasada antes de que la sesión privada esté lista no rehace el «Falta: Categoría»")
    func alReabrir_sinSesionPrivadaTodavia_noRehaceElPuntero() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try pasada(context, ids)
        try partir(context, ids)
        #expect(try pendientes(context, ids).isEmpty)

        try pasada(context, ids, privada: false)
        #expect(try pendientes(context, ids).isEmpty)
        try pasada(context, ids)
        #expect(try pendientes(context, ids).isEmpty)
    }

    @Test("Al día siguiente: pasadas repetidas del puente sobre el gasto ya repartido no lo devuelven a Pendientes")
    func alDiaSiguiente_pasadasRepetidas_noLoDevuelven() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try pasada(context, ids)
        try partir(context, ids)
        // La tarjeta Sip deja de leerse un rato (archivada en otro teléfono, o aún sin hidratar al arrancar).
        let sip = try #require(try context.fetch(FetchDescriptor<Account>()).first { $0.shortcutID == ids.sip })
        sip.shortcutID = UUID()
        try context.save()
        for _ in 0..<3 { try pasada(context, ids) }
        #expect(try pendientes(context, ids).isEmpty)
    }

    // MARK: - La limpieza de lo que ya existe

    @Test("Limpieza: quita el «Falta: Categoría» de SIP ya repartido, sin tocar gasto, repartos ni registros; idempotente")
    func limpieza_quitaElFantasma_sinTocarElLibro() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try pasada(context, ids)
        try partir(context, ids)
        try punteroFantasma(context, ids)
        #expect(try pendientes(context, ids).count == 1)
        let antes = try libro(context, ids)

        #expect(try GroupBridgeRaceCleaner.removePointersOfSplitExpenses(in: context) == 1)
        #expect(try pendientes(context, ids).isEmpty)
        #expect(try libro(context, ids) == antes)

        #expect(try GroupBridgeRaceCleaner.removePointersOfSplitExpenses(in: context) == 0)
        #expect(try libro(context, ids) == antes)
    }

    @Test("Limpieza: el «Falta: Categoría» de un gasto SIN repartir se queda (la persona aún tiene que contestarlo)")
    func limpieza_respetaElPunteroDeUnGastoSinRepartir() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try pasada(context, ids)
        #expect(try pendientes(context, ids).count == 1)
        #expect(try GroupBridgeRaceCleaner.removePointersOfSplitExpenses(in: context) == 0)
        #expect(try pendientes(context, ids).count == 1)
    }

    @Test("Limpieza: con el almacén a medias o la Bandeja a la vista no toca nada")
    func limpieza_respetaLasPuertas() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try pasada(context, ids)
        try partir(context, ids)
        try punteroFantasma(context, ids)
        #expect(try GroupBridgeRaceCleaner.autoRemovePointersOfSplitExpenses(in: context, isQuiet: false, inboxOnScreen: false) == 0)
        #expect(try GroupBridgeRaceCleaner.autoRemovePointersOfSplitExpenses(in: context, isQuiet: true, inboxOnScreen: true) == 0)
        #expect(try pendientes(context, ids).count == 1)
        #expect(try GroupBridgeRaceCleaner.autoRemovePointersOfSplitExpenses(in: context, isQuiet: true, inboxOnScreen: false) == 1)
        #expect(try pendientes(context, ids).isEmpty)
    }

    // MARK: - La regla, sin almacén

    private func forma(
        expense: String? = "g1", pending: Bool = true, group: Bool = true, optIn: Bool = false,
        settlement: String? = nil, needs: [String] = [DraftInputRequirement.subcategory], mismatch: Bool = false
    ) -> GroupDraftFinalizationLogic.PointerShape {
        .init(expenseID: expense, isPending: pending, isGroupExpense: group, isOptIn: optIn, settlementID: settlement,
              needs: needs, isSplitLinesMismatchNotice: mismatch)
    }

    @Test("Regla: solo sale el puntero que pide solo la categoría de un gasto repartido")
    func regla_soloElPunteroDeCategoria() {
        let drafts = [
            forma(),                                                    // 0: sale
            forma(expense: "g2"),                                       // 1: gasto sin repartir
            forma(optIn: true),                                         // 2: «Sí, registrar»
            forma(needs: [DraftInputRequirement.account]),              // 3: pide cuenta
            forma(needs: [DraftInputRequirement.account, DraftInputRequirement.subcategory]), // 4: cuenta y categoría
            forma(settlement: "s1"),                                    // 5: liquidación
            forma(mismatch: true),                                      // 6: aviso de «no cuadra»
            forma(pending: false),                                      // 7: ya aprobado
            forma(group: false),                                        // 8: otro origen
            forma(expense: nil),                                        // 9: sin gasto
        ]
        #expect(GroupDraftFinalizationLogic.pointersCoveredBySplitLines(drafts, repartidoExpenseIDs: ["g1"]) == [0])
        #expect(GroupDraftFinalizationLogic.pointersCoveredBySplitLines(drafts, repartidoExpenseIDs: []).isEmpty)
    }

    @Test("Regla del puente: una receta guardada cubre la categoría aunque esta pasada no la aplique")
    func reglaDelPuente_recetaGuardadaCubre() {
        let raw = GroupSplitLinesRecipe.encode([.transfer(amount: 10, destinationAccountID: UUID())])
        #expect(GroupDraftFinalizationLogic.splitLinesCoverSubcategory(planApplied: false, mismatch: false, storedRaw: raw))
        #expect(!GroupDraftFinalizationLogic.splitLinesCoverSubcategory(planApplied: false, mismatch: false, storedRaw: nil))
        #expect(GroupDraftFinalizationLogic.splitLinesCoverSubcategory(planApplied: true, mismatch: false, storedRaw: nil))
        #expect(GroupDraftFinalizationLogic.splitLinesCoverSubcategory(planApplied: false, mismatch: true, storedRaw: nil))
    }

    // MARK: - Cableado

    private static func codigo(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    @Test("Cableado: la limpieza corre al abrir la Bandeja y tras cada sincronización, por sus puertas")
    func cableado() throws {
        let src = try Self.codigo("Yala/Services/Groups/GroupBridgeRaceCleaner.swift")
        let abrir = try #require(src.range(of: "static func mergeTwinDraftsWhileInboxLoads("))
        let finAbrir = try #require(src.range(of: "static func removePointersOfSplitExpenses(", range: abrir.upperBound..<src.endIndex))
        #expect(src[abrir.upperBound..<finAbrir.lowerBound].contains(
            "autoRemovePointersOfSplitExpenses(in: context, isQuiet: quiet, inboxOnScreen: false)"))

        let sync = try #require(src.range(of: "static func convergeAfterSync("))
        let finSync = try #require(src.range(of: "static func autoRemoveLeftovers(", range: sync.upperBound..<src.endIndex))
        let cuerpo = src[sync.upperBound..<finSync.lowerBound]
        #expect(cuerpo.contains("autoRemovePointersOfSplitExpenses(in: context, isQuiet: quiet,"))
        #expect(cuerpo.components(separatedBy: "inboxOnScreen: ScheduledPaymentDraftService.inboxIsOnScreen()").count == 3)

        let puente = try Self.codigo("Yala/Services/Groups/GroupTransactionBridge.swift")
        #expect(puente.contains("storedRaw: transplant ?? recipeHolder?.splitLinesRaw)"))
        // Caso B, Caso A en sesión solo de grupos y Caso A con el puente apagado: los tres caminos que crean la pata de tu
        // parte sin aplicar la receta. Si uno se queda fuera, el puente rehace el puntero y la limpieza lo quita en bucle.
        #expect(puente.components(separatedBy: "optInCoversSubcategory: optInCoversSubcategory || splitLinesCoverSubcategory,").count == 4)
    }
}
