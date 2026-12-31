//
//  RecordarYMarcarTodoTests.swift
//  YalaTests
//
//  Saldos de un grupo como en Yala web (YAL-892, GRU-30): cuándo se ofrece «Marcar todo como pagado», qué suma, que apunta
//  todos los pagos o ninguno y que «Deshacer» los quita; y el mensaje de «Recordar».
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Marcar todo como pagado · cuándo sale y qué suma")
struct MarcarTodoLogicTests {

    private func debt(_ from: String, _ to: String, _ amount: Double, _ code: String = "PEN") -> Debt {
        Debt(fromMemberID: from, toMemberID: to, amount: amount, currencyCode: code)
    }

    private func pagos(
        _ debts: [Debt], yo: String? = "yo", activos: Set<String> = ["yo", "ana", "beto"],
        payments: [GroupPendingSettlementLogic.Payment] = [], convertidas: Bool = false
    ) -> [Debt] {
        RecordarYMarcarTodoLogic.pagosPorMarcar(
            debts: debts, currentUserMemberID: yo, activeMemberIDs: activos, payments: payments,
            debtsWereConverted: convertidas)
    }

    @Test func conDosDeudasAMiFavor_salenLasMias_yNoLasDeOtros() {
        let mias = [debt("ana", "yo", 80), debt("beto", "yo", 40, "USD")]
        #expect(pagos(mias + [debt("beto", "ana", 30)]) == mias)
    }

    @Test func noSale_siDeboAlgo_oSiSoloHayUna_oSiNoEstoy() {
        #expect(pagos([debt("ana", "yo", 80), debt("beto", "yo", 40), debt("yo", "ana", 5, "USD")]).isEmpty)
        #expect(pagos([debt("ana", "yo", 80)]).isEmpty)
        #expect(pagos([debt("ana", "yo", 80), debt("beto", "yo", 40)], yo: nil).isEmpty)
        #expect(pagos([]).isEmpty)
    }

    @Test func noSale_siAlguienYaNoEstaEnElGrupo() {
        #expect(pagos([debt("ana", "yo", 80), debt("beto", "yo", 40)], activos: ["yo", "ana"]).isEmpty)
    }

    @Test func noSale_conUnPagoPorConfirmar_deEsaDeuda() {
        let pendiente = GroupPendingSettlementLogic.Payment(
            fromMemberID: "ana", toMemberID: "yo", amount: 20, currencyCode: "PEN", isConfirmed: false)
        let deudas = [debt("ana", "yo", 80), debt("beto", "yo", 40)]
        #expect(pagos(deudas, payments: [pendiente]).isEmpty)
        let ajeno = GroupPendingSettlementLogic.Payment(
            fromMemberID: "beto", toMemberID: "ana", amount: 20, currencyCode: "PEN", isConfirmed: false)
        #expect(pagos(deudas, payments: [ajeno]) == deudas)
    }

    @Test func noSale_conLasDeudasConvertidasAUnaMoneda() {
        #expect(pagos([debt("ana", "yo", 80), debt("beto", "yo", 40)], convertidas: true).isEmpty)
    }

    @Test func totales_sinMezclarMonedas_enElOrdenEnQueSalen() {
        let t = RecordarYMarcarTodoLogic.totales([
            debt("ana", "yo", 80), debt("ana", "yo", 6.67, "USD"), debt("beto", "yo", 110), debt("beto", "yo", 40, "USD"),
        ])
        #expect(t.map(\.currencyCode) == ["PEN", "USD"])
        #expect(abs(t[0].amount - 190) < 0.001 && abs(t[1].amount - 46.67) < 0.001)
    }

    @Test func siguenIgual_soloSiNingunaCambio() {
        let a = debt("ana", "yo", 80), b = debt("beto", "yo", 40)
        #expect(RecordarYMarcarTodoLogic.siguenIgual([a, b], ahora: [b, a]))
        #expect(!RecordarYMarcarTodoLogic.siguenIgual([a, b], ahora: [a, debt("beto", "yo", 39)]))
        #expect(!RecordarYMarcarTodoLogic.siguenIgual([a], ahora: [a, b]), "entró una deuda nueva")
        #expect(!RecordarYMarcarTodoLogic.siguenIgual([], ahora: [a]))
    }

    @Test func elMensaje_nombraAQuienDebe_elGrupoYElImporte() {
        let texto = L10n.SaldosDeGrupo.mensaje(nombre: "Ana", importe: "S/ 80.00", grupo: "Viaje")
        #expect(texto.contains("Ana") && texto.contains("S/ 80.00") && texto.contains("Viaje"))
        #expect(!texto.contains("%"))
    }
}

/// Harness en disco con los tres almacenes (molde de `SettlementRetryDuplicateTests`).
@Suite("Marcar todo como pagado · apunta todos o ninguno", .serialized, .privateSessionCellPinned)
@MainActor
struct MarcarTodoGuardadoTests {

    private struct Fixture {
        let context: ModelContext
        let group: SplitGroup
        let model: GroupDetailViewModel
    }

    private func conDosQueMeDeben(_ body: (Fixture) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MarcarTodo-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: ModelConfiguration(
                "MT-Personal", schema: SwiftDataConfiguration.personalSchema,
                url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none),
            ModelConfiguration(
                "MT-Groups", schema: SwiftDataConfiguration.groupsSchema,
                url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none),
            ModelConfiguration(
                "MT-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none))
        let context = ModelContext(container)
        context.autosaveEnabled = false

        let group = SplitGroup(name: "Viaje", currencyCode: "PEN", isOwner: true)
        context.insert(group)
        let yo = SplitMember(
            groupZoneID: group.cloudKitZoneID, displayName: "Yo", role: "admin", isGroupOwner: true, isCurrentUser: true)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        let beto = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Beto")
        [yo, ana, beto].forEach { context.insert($0) }
        // Dinero mío que cada uno tiene: les deja debiéndome 80 y 110.
        for (quien, cuanto) in [(ana, 80.0), (beto, 110.0)] {
            let pago = SplitSettlement(
                groupZoneID: group.cloudKitZoneID, fromMemberID: yo.id.uuidString, toMemberID: quien.id.uuidString,
                amount: cuanto, currencyCode: "PEN", note: nil, date: Date(timeIntervalSince1970: 1_793_000_000))
            pago.isConfirmed = true
            context.insert(pago)
        }
        try context.save()

        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            GroupExpenseService.shared._testResetContext()
            GroupService.shared._testResetContext()
            GroupTransactionBridge.shared._testClearContext()
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        }
        let model = GroupDetailViewModel(group: group)
        model.setContext(context)
        try body(Fixture(context: context, group: group, model: model))
    }

    private func enDisco(_ f: Fixture) throws -> [SplitSettlement] {
        let zona = f.group.cloudKitZoneID
        return try ModelContext(f.context.container)
            .fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.groupZoneID == zona }))
    }

    @Test func apuntaLosDos_confirmados_yQuedanAMano_yDeshacerLosQuita() throws {
        try conDosQueMeDeben { f in
            let deudas = f.model.debts
            try #require(deudas.count == 2)
            let pagos = try #require(f.model.marcarTodoComoPagado(deudas))
            #expect(pagos.count == 2)
            try #expect(enDisco(f).count == 4)
            try #expect(enDisco(f).allSatisfy(\.isConfirmed))
            #expect(f.model.debts.isEmpty)

            f.model.deshacerMarcarTodo(pagos)
            try #expect(enDisco(f).count == 2)
            #expect(f.model.debts.count == 2)
        }
    }

    @Test func siFallaElSegundo_noQuedaNinguno_yAvisa() throws {
        try conDosQueMeDeben { f in
            var veces = 0
            let pagos = f.model.marcarTodoComoPagado(f.model.debts) { debt in
                veces += 1
                guard veces < 2 else { throw GroupExpenseServiceError.saveFailed(CocoaError(.fileWriteUnknown)) }
                return try f.model.apuntarPago(debt)
            }
            #expect(pagos == nil)
            #expect(veces == 2)
            try #expect(enDisco(f).count == 2)
            #expect(f.model.debts.count == 2)
            #expect(f.model.showActionError)
        }
    }

    /// Con la pregunta abierta, Ana avisa desde su teléfono de que ya pagó: las deudas no cambian, pero marcar todo lo
    /// contaría dos veces.
    @Test func siLlegaUnPagoPorConfirmar_noApuntaNada() throws {
        try conDosQueMeDeben { f in
            let deudas = f.model.debts
            let ana = try #require(deudas.first)
            let aviso = SplitSettlement(
                groupZoneID: f.group.cloudKitZoneID, fromMemberID: ana.fromMemberID, toMemberID: ana.toMemberID,
                amount: ana.amount, currencyCode: "PEN", note: nil, date: .now)
            aviso.isConfirmed = false
            f.context.insert(aviso)
            try f.context.save()
            #expect(f.model.marcarTodoComoPagado(deudas) == nil)
            #expect(f.model.debts == deudas, "un pago por confirmar no cambia las deudas")
            try #expect(enDisco(f).filter(\.isConfirmed).count == 2)
            #expect(f.model.showActionError)
        }
    }

    @Test func siLosSaldosCambiaron_noApuntaNada() throws {
        try conDosQueMeDeben { f in
            let primera = try #require(f.model.debts.first)
            let vieja = Debt(
                fromMemberID: primera.fromMemberID, toMemberID: primera.toMemberID, amount: primera.amount + 5,
                currencyCode: primera.currencyCode)
            #expect(f.model.marcarTodoComoPagado([vieja, f.model.debts[1]]) == nil)
            try #expect(enDisco(f).count == 2)
            #expect(f.model.showActionError)
        }
    }
}
