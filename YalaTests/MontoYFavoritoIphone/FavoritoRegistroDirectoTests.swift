//
//  FavoritoRegistroDirectoTests.swift
//  YalaTests
//
//  «Registrar» al deslizar un favorito (YAL-940): qué favoritos lo ofrecen, qué guarda y que «Deshacer» lo borra.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Registrar un favorito deslizando", .serialized)
struct FavoritoRegistroDirectoTests {
    private let context: ModelContext
    private let cuenta: Account
    private let ahorros: Account
    private let taxi: Subcategory

    init() throws {
        context = try makeTestContext()
        cuenta = makeTestAccount(context: context, name: "Sueldo", currencyCode: "PEN")
        ahorros = makeTestAccount(context: context, name: "Ahorros", currencyCode: "PEN")
        let transporte = Yala.Category(name: "Transporte", colorHex: "#0EA5E9", isIncome: false)
        context.insert(transporte)
        taxi = Subcategory(name: "Taxi", category: transporte)
        context.insert(taxi)
        try context.save()
    }

    private func favorito(
        _ tipo: TransactionType = .expense, monto: Double? = 2.5, nota: String? = nil, cuenta: Account?,
        destino: Account? = nil, categoria: Subcategory? = nil
    ) -> FavoritePayment {
        let favorite = FavoritePayment(
            name: "Pasaje", transactionType: tipo.rawValue, amount: monto, note: nota, account: cuenta,
            destinationAccount: destino, subcategory: categoria, currencyCode: "PEN")
        context.insert(favorite)
        return favorite
    }

    private func registros() throws -> [TransactionItem] { try context.fetch(FetchDescriptor<TransactionItem>()) }

    @Test func soloSeOfrece_siNoFaltaNada() {
        #expect(FavoritoRegistroDirecto.estaListo(favorito(cuenta: cuenta, categoria: taxi)))
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(monto: nil, cuenta: cuenta, categoria: taxi)))
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(monto: 0, cuenta: cuenta, categoria: taxi)))
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(cuenta: nil, categoria: taxi)))
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(cuenta: cuenta)), "Sin categoría tampoco, como en la web.")
        #expect(FavoritoRegistroDirecto.estaListo(favorito(.transfer, cuenta: cuenta, destino: ahorros)))
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(.transfer, cuenta: cuenta)))
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(.transfer, cuenta: cuenta, destino: cuenta)))
        cuenta.isArchived = true
        #expect(!FavoritoRegistroDirecto.estaListo(favorito(cuenta: cuenta, categoria: taxi)))
    }

    @Test func registra_yDeshacerLoBorra() async throws {
        let guardado = try #require(
            await FavoritoRegistroDirecto.registrar(favorito(cuenta: cuenta, categoria: taxi), context: context))

        let tx = try #require(guardado.first)
        #expect(guardado.count == 1)
        #expect(tx.amount == -2.5)
        #expect(tx.currencyCode == "PEN")
        #expect(tx.account?.persistentModelID == cuenta.persistentModelID)
        #expect(tx.subcategory?.persistentModelID == taxi.persistentModelID)
        #expect(tx.note == "Pasaje", "Sin descripción, el nombre del favorito.")
        #expect(Calendar.current.isDateInToday(tx.date))
        #expect(!context.hasChanges)

        SavedRecordUndo.undo(recordIDs: guardado.map(\.persistentModelID), scheduledPaymentID: nil, context: context)
        #expect(try registros().isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<FavoritePayment>()) == 1, "El favorito sigue.")
    }

    @Test func laDescripcionDelFavoritoManda() async throws {
        let favorite = favorito(nota: "Micro al centro", cuenta: cuenta, categoria: taxi)
        let guardado = try #require(await FavoritoRegistroDirecto.registrar(favorite, context: context))
        #expect(guardado.first?.note == "Micro al centro")
    }

    @Test func unaTransferencia_guardaLasDosPatas_yDeshacerLasBorra() async throws {
        let favorite = favorito(.transfer, monto: 200, cuenta: cuenta, destino: ahorros)
        let guardado = try #require(await FavoritoRegistroDirecto.registrar(favorite, context: context))
        #expect(guardado.map(\.amount) == [-200, 200])
        #expect(guardado.map { $0.account?.name } == ["Sueldo", "Ahorros"])

        SavedRecordUndo.undo(recordIDs: guardado.map(\.persistentModelID), scheduledPaymentID: nil, context: context)
        #expect(try registros().isEmpty)
    }

    @Test func incompleto_noGuardaNada() async throws {
        #expect(await FavoritoRegistroDirecto.registrar(favorito(monto: nil, cuenta: cuenta, categoria: taxi), context: context) == nil)
        #expect(try registros().isEmpty)
    }
}
