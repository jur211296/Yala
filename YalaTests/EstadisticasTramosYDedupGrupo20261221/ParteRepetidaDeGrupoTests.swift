//
//  ParteRepetidaDeGrupoTests.swift
//  YalaTests / EstadisticasTramosYDedupGrupo20261221
//
//  Card YAL-123 (ticket `group-case-b-two-pointer-drafts-classify-both-virtual-legs`) · un gasto de grupo que pagó otra
//  persona, puenteado por dos dispositivos antes de cruzarse por el espejo, deja mi parte dos veces en «Grupos» y dos
//  borradores que piden la categoría. Aprobar los dos la contaba dos veces.
//
//  Mutantes que tumba: no conciliar al aprobar, no retirar el borrador hermano, dejar en la pata que queda la categoría
//  vieja, y que el lote siga leyendo el borrador que la aprobación anterior retiró.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("YAL-123 · mi parte de un gasto de grupo repetida por dos dispositivos", .serialized,
       .privateSessionMarksIsolated)
@MainActor
struct ParteRepetidaDeGrupoTests {

    // MARK: - Aprobar

    @Test("Dos patas y dos borradores: aprobar uno deja una pata clasificada y ningún borrador", arguments: [0, 1])
    func aprobarUno_dejaUnaPataYNingunBorrador(cual: Int) throws {
        try conEscena { e in
            try e.repetir()
            #expect(try e.patas().map(\.amount) == [-30, -30], "control: la carrera dejó mi parte repetida")
            let borradores = try e.borradores()
            #expect(borradores.count == 2)

            let elegido = borradores[cual]
            elegido.subcategory = e.comida
            let quedo = try DraftService.shared.approveDraft(elegido, currencyConverter: CurrencyConverter())

            let patas = try e.patas()
            #expect(patas.map(\.amount) == [-30], "mi parte sigue contada dos veces")
            #expect(patas.first?.subcategory?.persistentModelID == e.comida.persistentModelID)
            #expect(patas.first?.category?.persistentModelID == e.comida.safeCategory.persistentModelID)
            #expect(patas.first?.persistentModelID == quedo.persistentModelID, "devuelve una pata que ya no está")
            #expect(try e.borradores().isEmpty, "la Bandeja vuelve a pedir la categoría del mismo gasto")
        }
    }

    @Test("Si la segunda pata llega después de aprobar, aprobar el segundo borrador la concilia con la última categoría")
    func segundaPataTardia_seConciliaAlAprobarElSegundo() throws {
        try conEscena { e in
            try e.repetir(conPata: false)
            let borradores = try e.borradores()
            borradores[0].subcategory = e.comida
            _ = try DraftService.shared.approveDraft(borradores[0], currencyConverter: CurrencyConverter())
            #expect(try e.borradores().count == 1, "sin parte repetida no se toca el otro borrador: su pata está por llegar")

            try e.insertarOtraPata()
            borradores[1].subcategory = e.taxi
            _ = try DraftService.shared.approveDraft(borradores[1], currencyConverter: CurrencyConverter())

            let patas = try e.patas()
            #expect(patas.map(\.amount) == [-30])
            #expect(patas.first?.subcategory?.persistentModelID == e.taxi.persistentModelID)
            #expect(try e.borradores().isEmpty)
        }
    }

    @Test("Con los borradores ya fundidos en uno, aprobarlo también concilia y conserva las etiquetas de la otra pata")
    func unSoloBorrador_conciliaYConservaEtiquetas() throws {
        try conEscena { e in
            try e.repetir()
            let sobrante = try #require(try e.borradores().last)
            e.context.delete(sobrante)
            let viaje = YalaTag(name: "Viaje", colorHex: "#00FF00")
            e.context.insert(viaje)
            try #require(try e.patas().last).setTags(from: [viaje])
            try e.context.save()

            let borrador = try #require(try e.borradores().first)
            borrador.subcategory = e.comida
            _ = try DraftService.shared.approveDraft(borrador, currencyConverter: CurrencyConverter())

            let patas = try e.patas()
            #expect(patas.map(\.amount) == [-30])
            #expect(patas.first?.resolvedTagIDs() == [viaje.id], "la pata que quedó no es la que llevaba tu etiqueta")
            #expect(patas.first?.subcategory?.persistentModelID == e.comida.persistentModelID)
            #expect(try e.borradores().isEmpty)
        }
    }

    @Test("Guardar los dos de un toque cuenta un solo gasto")
    func enBloque_cuentaUno() throws {
        try conEscena { e in
            try e.repetir()
            let borradores = try e.borradores()
            // Como lo deja «Asignar categoría» a varios: la categoría puesta y nada pendiente de elegir.
            DraftService.shared.setContext(e.context)
            try DraftService.shared.bulkUpdateSubcategory(borradores, subcategory: e.comida)

            let resultado = try DraftService.shared.bulkApproveOutcome(borradores, currencyConverter: CurrencyConverter())

            #expect(resultado.transactions.map(\.amount) == [-30], "la pantalla final suma el gasto dos veces")
            #expect(try e.patas().map(\.amount) == [-30])
            #expect(try e.borradores().isEmpty)
        }
    }

    @Test("Sin repetir, aprobar clasifica la pata de siempre")
    func sinRepetir_comoSiempre() throws {
        try conEscena { e in
            let pata = try #require(try e.patas().first)
            let borrador = try #require(try e.borradores().first)
            borrador.subcategory = e.comida
            let quedo = try DraftService.shared.approveDraft(borrador, currencyConverter: CurrencyConverter())
            #expect(quedo.persistentModelID == pata.persistentModelID)
            #expect(try e.patas().map(\.amount) == [-30])
            #expect(try e.borradores().isEmpty)
        }
    }

    @Test("Si el puente no puede conciliar, la aprobación sale y el borrador hermano se queda para después")
    func sinPuente_seQuedaElHermano() throws {
        try conEscena { e in
            try e.repetir()
            e.group.isHiddenForAll = true
            let borradores = try e.borradores()
            borradores[0].subcategory = e.comida
            _ = try DraftService.shared.approveDraft(borradores[0], currencyConverter: CurrencyConverter())
            #expect(try e.patas().filter { $0.subcategory != nil }.count == 1)
            #expect(try e.borradores().count == 1)
        }
    }

    // MARK: - La regla

    @Test("Solo se concilia con la parte repetida, y nunca si el gasto pagado por mí lleva su par real")
    func regla() {
        func concilia(_ n: Int, pago: Bool, _ path: BridgeBranchLogic.CaseAPath) -> Bool {
            BridgeBranchLogic.reconcilesRepeatedShare(classifiableLegs: n, isPayer: pago, caseAPath: path)
        }
        #expect(!concilia(1, pago: false, .fullPair))
        #expect(concilia(2, pago: false, .fullPair))
        #expect(!concilia(2, pago: true, .fullPair))
        #expect(concilia(2, pago: true, .optoutVirtualOnly))
        #expect(concilia(2, pago: true, .virtualPairWithoutAccounts))
    }

    // MARK: - Escena

    @MainActor
    private struct Escena {
        let context: ModelContext
        let group: SplitGroup
        let expense: SplitExpense
        let comida: Subcategory
        let taxi: Subcategory

        /// Mis patas del gasto, la más antigua primero.
        func patas() throws -> [TransactionItem] {
            let id = expense.id.uuidString
            return try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == id }, sortBy: [SortDescriptor(\.createdAt)]))
        }

        func borradores() throws -> [InboxDraft] {
            let id = expense.id.uuidString
            return try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == id }, sortBy: [SortDescriptor(\.createdAt)]))
        }

        /// Lo que el otro dispositivo puenteó por su cuenta, llegado por el espejo: otra pata y otro borrador iguales.
        func repetir(conPata: Bool = true) throws {
            let original = try #require(try borradores().first, "el puente no dejó su borrador")
            let otro = InboxDraft(
                note: original.note, amount: original.amount, date: original.date, account: original.account,
                sourceType: .groupExpense, confidenceAmount: 1.0, confidenceDate: 1.0, confidenceMerchant: 1.0,
                needsUserInput: original.needsUserInput, splitExpenseID: original.splitExpenseID,
                splitGroupZoneID: original.splitGroupZoneID)
            otro.createdAt = original.createdAt.addingTimeInterval(5)
            context.insert(otro)
            if conPata { try insertarOtraPata() }
            try context.save()
        }

        func insertarOtraPata() throws {
            let original = try #require(try patas().first, "el puente no dejó mi parte")
            let otra = TransactionItem(
                date: original.date, amount: original.amount, currencyCode: original.currencyCode, note: original.note,
                account: original.account)
            otra.splitExpenseID = original.splitExpenseID
            otra.splitGroupZoneID = original.splitGroupZoneID
            otra.splitTotalAmount = original.splitTotalAmount
            otra.splitType = original.splitType
            otra.createdAt = original.createdAt.addingTimeInterval(5)
            context.insert(otra)
            try context.save()
        }
    }

    /// Ana pagó 90 y mi parte es 30; el puente de este teléfono ya dejó su pata y su borrador.
    private func conEscena(_ body: (Escena) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ParteRepetida-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let context = ModelContext(try EstadisticasAlmacenDePrueba.contenedor(en: dir))
        context.autosaveEnabled = false
        GroupTransactionBridge.shared.setContext(context)
        DraftService.shared.setContext(context)
        let sesionAntes = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        let intentAntes = GroupsPendingBridgeIntent.defaults
        GroupsPendingBridgeIntent.defaults = makeIsolatedDefaults()
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            context.rollback()
            DraftService.shared.setContext(nil)
            GroupTransactionBridge.shared._testClearContext()
            SessionState.shared.hasPrivateSession = sesionAntes
            GroupsPendingBridgeIntent.defaults = intentAntes
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            discardTestStoreDirectory(dir)
        }

        let group = SplitGroup(name: "Viaje", currencyCode: "USD")
        context.insert(group)
        let zona = group.cloudKitZoneID
        let yo = SplitMember(groupZoneID: zona, displayName: "Yo", isCurrentUser: true)
        let ana = SplitMember(groupZoneID: zona, displayName: "Ana")
        context.insert(yo)
        context.insert(ana)
        let gastos = Yala.Category(name: "Comidas", colorHex: "#FF0000", isIncome: false)
        context.insert(gastos)
        let comida = Subcategory(name: "Restaurantes", category: gastos)
        let taxi = Subcategory(name: "Taxi", category: gastos)
        context.insert(comida)
        context.insert(taxi)
        let expense = SplitExpense(groupZoneID: zona, amount: 90, currencyCode: "USD",
                                   expenseDescription: "Cena", paidByMemberID: ana.id.uuidString)
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: yo.id.uuidString, amount: 30, groupZoneID: zona))
        context.insert(SplitShare(expenseID: expense.id, memberID: ana.id.uuidString, amount: 60, groupZoneID: zona))
        try context.save()
        try GroupTransactionBridge.shared.bridgeExpense(expense, in: group)
        try body(Escena(context: context, group: group, expense: expense, comida: comida, taxi: taxi))
    }
}
