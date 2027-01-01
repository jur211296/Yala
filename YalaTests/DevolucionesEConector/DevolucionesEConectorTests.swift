//
//  DevolucionesEConectorTests.swift
//  YalaTests
//
//  Devoluciones pedidas a ChatGPT, Claude o Grok y lo que ve Yala IA (propuesta E, pieza 12; YAL-932).
//  Lo que fija, por gravedad si se rompiera:
//   - «Ana me yapeó 30 del delivery» llega a la Bandeja con el gasto elegido, y nada se une hasta que la persona lo guarda;
//   - sin el gasto en este teléfono, o si no puede recibir devoluciones, entra como un ingreso que pide categoría;
//   - si el mismo yape ya esperaba en la Bandeja, ese se queda con el gasto, sin pisar uno que la persona ya eligió;
//   - con S/ 100 y S/ 85 devueltos, Yala IA ve 15 de gasto, 0 de ingreso y, en el movimiento, el total y lo devuelto.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · conector y Yala IA", .serialized)
struct DevolucionesEConectorTests {

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let sueldo: Account
        let delivery: Subcategory
        let salario: Subcategory
        let rappi: TransactionItem
        private let recibidoMs: Double

        init() throws {
            context = try makeTestContext()
            DraftService.shared.setContext(context)
            sueldo = makeTestAccount(context: context, name: "Sueldo", currencyCode: "PEN")
            let comida = makeTestCategory(context: context, name: "Comida")
            let ingresos = makeTestCategory(context: context, name: "Ingresos", isIncome: true)
            delivery = makeTestSubcategory(context: context, name: "Delivery", category: comida)
            salario = makeTestSubcategory(context: context, name: "Salario", category: ingresos)
            rappi = TransactionItem(
                date: .now, amount: -40, currencyCode: "PEN", note: "Rappi", category: comida, subcategory: delivery,
                account: sueldo)
            rappi.syncID = UUID()
            context.insert(rappi)
            // La marca del gasto vive en `UserDefaults` y va por el instante de llegada: uno propio por prueba.
            recibidoMs = (Date.now.timeIntervalSince1970 * 1000).rounded() - Double.random(in: 1_000...3_000_000).rounded()
            try context.save()
        }

        /// La fila que deja el gateway (`commonQueuePayload` de `gateway/src/connector/store.ts`).
        func apuntado(
            tipo: String = "income", importe: Double = 30, gasto: String?, subcategoria: UUID? = nil
        ) throws -> BankEmailDraftDTO {
            var fila: [String: Any] = [
                "id": UUID().uuidString, "received_at_ms": recibidoMs, "kind": tipo, "amount": importe, "currency": "PEN",
                "merchant": "Yape de Ana", "source": "ai", "account_ref": sueldo.shortcutID.uuidString, "client": "ChatGPT",
            ]
            if let gasto {
                fila["refund_of"] = gasto
                fila["refund_of_name"] = "Rappi"
            }
            if let subcategoria { fila["subcategory_ref"] = subcategoria.uuidString }
            return try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: fila))
        }

        @discardableResult
        func recoger(_ dto: BankEmailDraftDTO) -> Int? {
            BankEmailDraftService.materialize(
                [dto], context: context, defaults: makeIsolatedDefaults(prefix: "devolucionesEConector"))
        }

        func borradores() throws -> [InboxDraft] { try context.fetch(FetchDescriptor<InboxDraft>()) }
        func elegido(_ draft: InboxDraft) -> TransactionItem? { DraftService.gastoApuntado(de: draft, in: context) }
    }

    // MARK: - De la cola a la Bandeja

    @Test func llegaConElGastoElegido_ySoloSeUneAlGuardarlo() throws {
        let e = try Escenario()
        #expect(e.recoger(try e.apuntado(gasto: e.rappi.syncID?.uuidString.lowercased())) == 1)

        let draft = try #require(try e.borradores().first)
        #expect(e.elegido(draft)?.persistentModelID == e.rappi.persistentModelID)
        #expect(draft.subcategory == nil)
        #expect(draft.camposQueFaltan.isEmpty)
        #expect(draft.status == .pending)
        // Nada cambió todavía: ni un registro nuevo ni una unión.
        #expect(try e.context.fetchCount(FetchDescriptor<TransactionItem>()) == 1)
        #expect(e.rappi.refundBagID == nil)

        let tx = try DraftService.shared.approveDraft(draft, currencyConverter: .shared)
        #expect(tx.amount == 30)
        #expect(tx.refundBagID != nil)
        #expect(tx.refundBagID == e.rappi.refundBagID)
        #expect(tx.subcategory?.name == "Delivery")
        #expect(try DevolucionesService.resumen(de: e.rappi, context: e.context)?.miParte == 10)
    }

    @Test func sinElGastoEnElTelefono_entraComoIngresoQuePideCategoria() throws {
        let e = try Escenario()
        e.recoger(try e.apuntado(gasto: UUID().uuidString, subcategoria: e.salario.shortcutID))
        let draft = try #require(try e.borradores().first)
        #expect(!draft.tieneGastoApuntado)
        #expect(draft.subcategory == nil)
        #expect(draft.camposQueFaltan == [DraftInputRequirement.subcategory])
    }

    @Test func unGastoQueNoPuedeRecibirDevoluciones_noSeElige() throws {
        let e = try Escenario()
        e.rappi.splitExpenseID = "gasto-de-grupo"
        try e.context.save()
        e.recoger(try e.apuntado(gasto: e.rappi.syncID?.uuidString))
        #expect(try #require(try e.borradores().first).tieneGastoApuntado == false)
    }

    @Test func enUnGasto_laDevolucionSeIgnora() throws {
        let e = try Escenario()
        let fields = AIConnectorDraftLogic.fields(
            from: try e.apuntado(tipo: "expense", gasto: e.rappi.syncID?.uuidString))
        #expect(fields.refundOf == nil)
    }

    @Test func unIngresoSinGasto_sigueIgual() throws {
        let e = try Escenario()
        e.recoger(try e.apuntado(gasto: nil, subcategoria: e.salario.shortcutID))
        let draft = try #require(try e.borradores().first)
        #expect(draft.subcategory?.name == "Salario")
        #expect(!draft.tieneGastoApuntado)
        #expect(draft.needsUserInput.isEmpty)
    }

    // MARK: - El yape que ya esperaba en la Bandeja

    private func yapeDelBanco(_ e: Escenario) throws -> InboxDraft {
        let draft = InboxDraft(
            note: "Yape de Ana", amount: 30, date: .now, account: e.sueldo, subcategory: e.salario,
            sourceType: .emailAlert, rawText: "BCP", evidence: "BCP")
        e.context.insert(draft)
        try e.context.save()
        return draft
    }

    @Test func siSeUneAlQueYaEsperaba_eseSeQuedaConElGasto() throws {
        let e = try Escenario()
        let banco = try yapeDelBanco(e)
        e.recoger(try e.apuntado(gasto: e.rappi.syncID?.uuidString))
        #expect(try e.borradores().count == 1)
        #expect(e.elegido(banco)?.persistentModelID == e.rappi.persistentModelID)
        #expect(banco.subcategory == nil)
        #expect(banco.camposQueFaltan.isEmpty)
    }

    @Test func siLaPersonaYaEligioOtroGasto_noSePisa() throws {
        let e = try Escenario()
        let cena = TransactionItem(
            date: .now.addingTimeInterval(-60), amount: -90, currencyCode: "PEN", note: "Cena", category: e.delivery.category,
            subcategory: e.delivery, account: e.sueldo)
        cena.syncID = UUID()
        cena.createdAt = .now.addingTimeInterval(-500)
        e.context.insert(cena)
        let banco = try yapeDelBanco(e)
        DraftService.apuntarGasto(cena, en: banco)
        e.recoger(try e.apuntado(gasto: e.rappi.syncID?.uuidString))
        #expect(try e.borradores().count == 1)
        #expect(e.elegido(banco)?.persistentModelID == cena.persistentModelID)
    }

    // MARK: - Yala IA

    private func contexto(_ e: Escenario, _ txs: [TransactionItem]) -> FullFinancialContext {
        FullFinancialContextBuilder().buildFromArrays(
            transactions: txs, budgets: [], accounts: [e.sueldo], tags: [], scheduledPayments: [], currencyCode: "PEN",
            currencyDisplay: "S/", converter: MockCurrencyConverter(fixedRate: 1.0), language: "es", country: "PE",
            includeAnomalies: false, adjustment: GroupBridgeStatsAdjustment.build(from: txs), now: .now)
    }

    @Test func yalaIA_ve15DeGasto_0DeIngreso_yElTotalConLoDevuelto() throws {
        let e = try Escenario()
        let cena = TransactionItem(
            date: .now, amount: -100, currencyCode: "PEN", note: "Cena", category: e.delivery.category,
            subcategory: e.delivery, account: e.sueldo, amountInPreferredCurrency: -100, preferredCurrencyCode: "PEN")
        let yapes = [60.0, 25.0].map {
            TransactionItem(
                date: .now, amount: $0, currencyCode: "PEN", note: "Yape", category: e.delivery.category,
                subcategory: e.delivery, account: e.sueldo, amountInPreferredCurrency: $0, preferredCurrencyCode: "PEN")
        }
        let txs = [cena] + yapes
        txs.forEach { e.context.insert($0) }
        for yape in yapes { try DevolucionesService.enlazar(yape, con: cena, context: e.context) }

        let ctx = contexto(e, txs)
        #expect(ctx.periods.currentMonth.expense == 15)
        #expect(ctx.periods.currentMonth.income == 0)
        let fila = try #require(ctx.topTxBySubcategory.first?.transactions.first)
        #expect(ctx.topTxBySubcategory.first?.transactions.count == 1)
        #expect(fila.amount == 15)
        #expect(fila.totalPaid == 100)
        #expect(fila.refunded == 85)
    }

    @Test func sinDevoluciones_elMovimientoNoLlevaClavesNuevas() throws {
        let e = try Escenario()
        let fila = try #require(contexto(e, [e.rappi]).topTxBySubcategory.first?.transactions.first)
        let claves = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(fila)) as? [String: Any]).keys
        #expect(Set(claves) == ["date", "amount", "merchant", "account"])
    }
}
