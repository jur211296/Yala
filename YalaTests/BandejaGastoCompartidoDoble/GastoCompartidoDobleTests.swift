//
//  GastoCompartidoDobleTests.swift
//  YalaTests
//
//  Card YAL-442 (Jürgen, 14-dic-2026, 2.4 build 2): en la Bandeja salían DOS filas «sip», S/ -510, «Gasto compartido»,
//  falta Categoría, de un único gasto del grupo «Jurpi ❤️» que pagó Pia.
//
//  Lo medido aquí: en un teléfono el puente deja UN borrador aunque el gasto le llegue dos veces (borra lo que ve y
//  rehace). Con DOS teléfonos de la misma cuenta, cada uno puentea el gasto antes de ver el borrador del otro; los dos
//  bajan por la sincronización con identidad distinta y nadie los junta, porque el puente solo vuelve a pasar por un
//  gasto cuando el gasto cambia. El arreglo funde los repetidos al abrir la Bandeja y tras cada sincronización, con una
//  regla que eligen igual los dos teléfonos.
//
//  Harness ON-DISK con los tres stores, uno por «teléfono» (molde `GroupBridgeRemotePassBlindTests`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Bandeja · el mismo gasto de grupo, dos borradores (YAL-442)", .serialized, .privateSessionMarksIsolated)
@MainActor
struct GastoCompartidoDobleTests {

    // MARK: - Montaje

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GastoCompartidoDoble-\(UUID().uuidString)", isDirectory: true)
        do { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) } catch {
            Issue.record("No se pudo crear \(dir): \(error)")
        }
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "GCD-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "GCD-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "GCD-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    /// Las identidades del grupo son las mismas en los dos teléfonos: el canal de Grupos las trae del servidor.
    private struct Ids {
        let group = UUID()
        let expense = UUID()
        let me = UUID()
        let pia = UUID()
    }

    /// Lo de Jürgen: «sip», S/ 510, lo pagó Pia y la parte entera es tuya; sin categoría, así que el borrador pide una.
    @discardableResult
    private func montar(_ context: ModelContext, _ ids: Ids) throws -> SplitExpense {
        let group = SplitGroup(name: "Jurpi", currencyCode: "PEN")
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
        let expense = SplitExpense(groupZoneID: zone, amount: 510, currencyCode: "PEN", expenseDescription: "sip",
                                   paidByMemberID: ids.pia.uuidString, splitType: "exact", subcategoryName: nil)
        expense.id = ids.expense
        context.insert(expense)
        context.insert(SplitShare(expenseID: ids.expense, memberID: ids.me.uuidString, amount: 510, groupZoneID: zone))
        context.insert(SplitShare(expenseID: ids.expense, memberID: ids.pia.uuidString, amount: 0, isPaid: true,
                                  groupZoneID: zone))
        try context.save()
        return expense
    }

    private func conPuente<T>(_ context: ModelContext, _ body: () throws -> T) rethrows -> T {
        GroupTransactionBridge.shared.setContext(context)
        let previa = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            SessionState.shared.hasPrivateSession = previa
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            GroupTransactionBridge.shared._testClearContext()
        }
        return try body()
    }

    private func pendientes(_ context: ModelContext, _ ids: Ids) throws -> [InboxDraft] {
        let id = ids.expense.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate {
            $0.splitExpenseID == id && $0.statusRaw == "pending"
        })).sorted { $0.createdAt < $1.createdAt }
    }

    /// Lo que la reparación no puede tocar: el gasto, sus repartos y tus registros de ese gasto.
    private struct Libro: Equatable {
        var gastos: Int
        var repartos: [Double]
        var registros: [Double]
    }

    private func libro(_ context: ModelContext, _ ids: Ids) throws -> Libro {
        let expenseID = ids.expense
        let id = ids.expense.uuidString
        let gastos = try context.fetchCount(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID }))
        let repartos = try context.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.expenseID == expenseID }))
        let registros = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == id }))
        return Libro(gastos: gastos, repartos: repartos.map(\.amount).sorted(), registros: registros.map(\.amount).sorted())
    }

    /// Lo que hace la sincronización con un borrador: lo copia tal cual, con su identidad y sus fechas.
    private func bajar(_ draft: InboxDraft, a context: ModelContext) throws {
        let id = draft.splitExpenseID
        let cuentaGrupos = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate {
            $0.splitExpenseID == id
        })).first?.account
        let copia = InboxDraft(
            note: draft.note, amount: draft.amount, date: draft.date, account: cuentaGrupos, subcategory: nil,
            sourceType: .groupExpense, needsUserInput: draft.needsUserInput,
            splitExpenseID: draft.splitExpenseID, splitGroupZoneID: draft.splitGroupZoneID,
            originReasonKey: draft.originReasonKey, originActorName: draft.originActorName,
            originGroupName: draft.originGroupName)
        context.insert(copia)
        copia.createdAt = draft.createdAt
        copia.updatedAt = draft.updatedAt
        copia.syncID = draft.syncID
        try context.save()
    }

    /// Dos teléfonos de la misma cuenta puentean el gasto de Pia antes de verse, y cada uno baja el borrador del otro.
    private struct DosTelefonos {
        let a: ModelContext
        let b: ModelContext
        let dirs: [URL]
    }

    private func dosTelefonos(_ ids: Ids, editaA: Bool = false, editaB: Bool = false) throws -> DosTelefonos {
        let dirA = freshDir(), dirB = freshDir()
        let a = try makeContext(dirA), b = try makeContext(dirB)
        try montar(a, ids)
        try montar(b, ids)
        _ = try conPuente(a) { try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [ids.expense]) }
        _ = try conPuente(b) { try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [ids.expense]) }
        let deA = try #require(try pendientes(a, ids).first)
        let deB = try #require(try pendientes(b, ids).first)
        // El de B nace después (el otro teléfono puentea un poco más tarde) y lleva su propia identidad.
        deB.createdAt = deA.createdAt.addingTimeInterval(45)
        deB.updatedAt = deB.createdAt
        if editaA { deA.updatedAt = deA.createdAt.addingTimeInterval(120); deA.note = "sip (cena)" }
        if editaB { deB.updatedAt = deB.createdAt.addingTimeInterval(120); deB.note = "sip con Pia" }
        // La identidad la acuña el canal de la nube al drenar (en este almacén nace sin ella): cada teléfono la suya.
        if deA.syncID == nil { deA.syncID = UUID() }
        if deB.syncID == nil { deB.syncID = UUID() }
        try a.save()
        try b.save()
        #expect(deA.syncID != deB.syncID)
        try bajar(deB, a: a)
        try bajar(deA, a: b)
        return DosTelefonos(a: a, b: b, dirs: [dirA, dirB])
    }

    private func retirar(_ t: DosTelefonos) {
        t.a.rollback()
        t.b.rollback()
        t.dirs.forEach(discardTestStoreDirectory)
    }

    // MARK: - Un teléfono: el puente ya no repite

    @Test("Control: en un teléfono, el gasto que llega dos veces deja un solo borrador")
    func unTelefono_dobleLlegada_unBorrador() throws {
        let ids = Ids()
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        defer { context.rollback() }
        try montar(context, ids)
        try conPuente(context) {
            _ = try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [ids.expense])
            _ = try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [ids.expense])
        }
        let drafts = try pendientes(context, ids)
        #expect(drafts.count == 1)
        #expect(drafts.first?.needsUserInput.contains(DraftInputRequirement.subcategory) == true)
        #expect(try libro(context, ids).registros == [-510])
    }

    // MARK: - Dos teléfonos: la reproducción y el arreglo

    @Test("La reproducción: dos teléfonos de la cuenta dejan dos borradores del mismo gasto en cada uno")
    func dosTelefonos_dejanDosBorradores() throws {
        let t = try dosTelefonos(Ids())
        defer { retirar(t) }
        let ids = try #require(try t.a.fetch(FetchDescriptor<SplitExpense>()).first?.id)
        let id = ids.uuidString
        let enA = try t.a.fetchCount(FetchDescriptor<InboxDraft>(predicate: #Predicate {
            $0.splitExpenseID == id && $0.statusRaw == "pending" }))
        #expect(enA == 2)
    }

    @Test("Al abrir la Bandeja queda uno, el más nuevo, y el gasto, sus repartos y tu registro no cambian")
    func dosTelefonos_alAbrirLaBandeja_quedaUno() throws {
        let ids = Ids()
        let t = try dosTelefonos(ids)
        defer { retirar(t) }
        let antes = try libro(t.a, ids)
        let masNuevo = try #require(try pendientes(t.a, ids).last?.syncID)

        let quitados = try GroupBridgeRaceCleaner.autoMergeTwinDrafts(in: t.a, isQuiet: true, inboxOnScreen: false)

        #expect(quitados == 1)
        let quedan = try pendientes(t.a, ids)
        #expect(quedan.count == 1)
        #expect(quedan.first?.syncID == masNuevo)
        #expect(try libro(t.a, ids) == antes)
        #expect(antes == Libro(gastos: 1, repartos: [0, 510], registros: [-510]))
    }

    @Test("Los dos teléfonos se quedan con el MISMO borrador: entre los dos no lo borran")
    func dosTelefonos_eligenElMismo() throws {
        let ids = Ids()
        let t = try dosTelefonos(ids)
        defer { retirar(t) }
        try GroupBridgeRaceCleaner.mergeTwinDrafts(in: t.a)
        try GroupBridgeRaceCleaner.mergeTwinDrafts(in: t.b)
        let enA = try pendientes(t.a, ids).map(\.syncID)
        let enB = try pendientes(t.b, ids).map(\.syncID)
        #expect(enA.count == 1)
        #expect(enA == enB)
    }

    @Test("Idempotente: la segunda pasada no quita nada")
    func reparacion_esIdempotente() throws {
        let ids = Ids()
        let t = try dosTelefonos(ids)
        defer { retirar(t) }
        #expect(try GroupBridgeRaceCleaner.mergeTwinDrafts(in: t.a) == 1)
        #expect(try GroupBridgeRaceCleaner.mergeTwinDrafts(in: t.a) == 0)
        #expect(try pendientes(t.a, ids).count == 1)
    }

    @Test("Si uno está editado se queda el editado, aunque sea el más viejo")
    func reparacion_conservaElEditado() throws {
        let ids = Ids()
        let t = try dosTelefonos(ids, editaA: true)
        defer { retirar(t) }
        try GroupBridgeRaceCleaner.mergeTwinDrafts(in: t.a)
        let quedan = try pendientes(t.a, ids)
        #expect(quedan.count == 1)
        #expect(quedan.first?.note == "sip (cena)")
    }

    @Test("Si los dos están editados no se pierde ninguna edición: se quedan los dos")
    func reparacion_dosEditados_seQuedanLosDos() throws {
        let ids = Ids()
        let t = try dosTelefonos(ids, editaA: true, editaB: true)
        defer { retirar(t) }
        #expect(try GroupBridgeRaceCleaner.mergeTwinDrafts(in: t.a) == 0)
        #expect(Set(try pendientes(t.a, ids).map(\.note)) == ["sip (cena)", "sip con Pia"])
    }

    @Test("Tras sincronizar espera si el almacén no está quieto o la Bandeja está a la vista")
    func trasSincronizar_esperaSiNoToca() throws {
        let ids = Ids()
        let t = try dosTelefonos(ids)
        defer { retirar(t) }
        #expect(try GroupBridgeRaceCleaner.autoMergeTwinDrafts(in: t.a, isQuiet: false, inboxOnScreen: false) == 0)
        #expect(try GroupBridgeRaceCleaner.autoMergeTwinDrafts(in: t.a, isQuiet: true, inboxOnScreen: true) == 0)
        #expect(try pendientes(t.a, ids).count == 2)
    }

    // MARK: - La regla, sin almacén

    private static let t0 = Date(timeIntervalSince1970: 1_797_000_000)

    private func borrador(
        expense: String? = "E", pending: Bool = true, group: Bool = true, optIn: Bool = false,
        settlement: String? = nil, reason: String? = "remoteCreate", needs: [String] = ["subcategory"],
        amount: Double? = -510, createdAt: TimeInterval = 0, editedAfter: TimeInterval = 0, tiebreak: String = "b"
    ) -> GroupExpenseTwinDraftLogic.Draft {
        .init(expenseID: expense, isPending: pending, isGroupExpense: group, isOptIn: optIn, settlementID: settlement,
              reasonKey: reason, needs: needs, amount: amount,
              createdAt: Self.t0.addingTimeInterval(createdAt),
              updatedAt: Self.t0.addingTimeInterval(createdAt + editedAfter), tiebreak: tiebreak)
    }

    @Test("Con la misma fecha gana el menor desempate, en cualquier orden de llegada")
    func regla_empate_menorDesempate() {
        let x = borrador(tiebreak: "a"), y = borrador(tiebreak: "b")
        #expect(GroupExpenseTwinDraftLogic.indicesToRemove([x, y]) == [1])
        #expect(GroupExpenseTwinDraftLogic.indicesToRemove([y, x]) == [0])
    }

    @Test("Formas distintas, otro gasto, el «Sí, registrar», liquidaciones y no pendientes no se tocan")
    func regla_soloLoRepetidoDeVerdad() {
        let base = borrador(createdAt: 10)
        let casos: [GroupExpenseTwinDraftLogic.Draft] = [
            borrador(expense: "F"), borrador(amount: -500), borrador(reason: "remoteEdit"),
            borrador(needs: ["account"]), borrador(optIn: true), borrador(settlement: "S"),
            borrador(pending: false), borrador(group: false), borrador(expense: nil),
        ]
        for caso in casos {
            #expect(GroupExpenseTwinDraftLogic.indicesToRemove([base, caso]).isEmpty)
        }
    }

    @Test("El orden de lo que se pide no cambia la forma, y un segundo de margen no es una edición")
    func regla_formaYMargen() {
        let x = borrador(needs: ["subcategory", "account"], createdAt: 0, editedAfter: 1)
        let y = borrador(needs: ["account", "subcategory"], createdAt: 5)
        #expect(GroupExpenseTwinDraftLogic.indicesToRemove([x, y]) == [0])
    }

    // MARK: - Cableado

    private static func codigo(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let raw = try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
        return raw.split(separator: "\n").map { line in
            line.range(of: "//").map { String(line[..<$0.lowerBound]) } ?? String(line)
        }.joined(separator: "\n")
    }

    @Test("Cableado: la Bandeja funde al abrirse, antes de cargar sus filas")
    func cableado_alAbrirLaBandeja() throws {
        let src = try Self.codigo("Yala/App/ViewModels/InboxViewModel.swift")
        let llamada = try #require(src.range(of: "GroupBridgeRaceCleaner.mergeTwinDraftsWhileInboxLoads(in: context)"))
        let carga = try #require(src.range(of: "loadData()", range: llamada.upperBound..<src.endIndex))
        let setContext = try #require(src.range(of: "func setContext("))
        #expect(setContext.upperBound < llamada.lowerBound && llamada.upperBound < carga.lowerBound)
    }

    @Test("Cableado: tras cada sincronización, la fusión corre con la Bandeja fuera de la vista")
    func cableado_trasSincronizar() throws {
        let src = try Self.codigo("Yala/Services/Groups/GroupBridgeRaceCleaner.swift")
        let inicio = try #require(src.range(of: "static func convergeAfterSync("))
        let fin = try #require(src.range(of: "static func autoRemoveLeftovers(", range: inicio.upperBound..<src.endIndex))
        let cuerpo = src[inicio.upperBound..<fin.lowerBound]
        #expect(cuerpo.contains("autoMergeTwinDrafts(in: context, isQuiet: quiet,"))
        #expect(cuerpo.contains("inboxOnScreen: ScheduledPaymentDraftService.inboxIsOnScreen()"))
    }
}
