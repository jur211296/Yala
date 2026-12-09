//
//  SemillaDeCapturasTests.swift
//  YalaTests
//
//  Las capturas de la web rediseñada (4-dic-2026) se grabaron con la semilla `realista` y dejaron tres detalles raros:
//  los dos borradores de la Bandeja en «Accesorios y juguetes», un presupuesto con el nombre de una mascota real y el
//  aviso «Cuenta Principal en negativo». Aquí se fijan los tres sobre la semilla entera, como la siembra el simulador.
//  Los nombres se comparan contra el mismo L10n, así que valen en el idioma que tenga el simulador.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

#if DEBUG

@Suite("Semilla de las capturas · borradores, presupuesto y saldo", .serialized)
@MainActor
struct SemillaDeCapturasTests {

    /// Siembra un perfil entero en un contexto limpio. El centinela de categorías vive en `UserDefaults.standard` y
    /// sobrevive entre corridas: puesto, la semilla saldría sin categorías. Se baja para sembrar y se devuelve.
    private func sembrar(_ profile: DevSeedProfile) async throws -> ModelContext {
        let sentinelKey = CategorySeedSentinel.currentKey
        let previousSentinel = UserDefaults.standard.object(forKey: sentinelKey)
        UserDefaults.standard.removeObject(forKey: sentinelKey)
        defer { UserDefaults.standard.set(previousSentinel, forKey: sentinelKey) }

        let context = try makeTestContext()
        await DevSeedService().seed(in: context, profile: profile)
        #expect(try context.fetchCount(FetchDescriptor<Yala.Category>()) > 0, "la semilla salió sin categorías")
        return context
    }

    @Test func borradores_llevanLaSubcategoriaDeSuComercio() async throws {
        let context = try await sembrar(.realista)
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>())
        let almuerzo = try #require(drafts.first { $0.note == DevSeedDrafts.draftNoteA })
        let taxi = try #require(drafts.first { $0.note == DevSeedDrafts.draftNoteB })

        #expect(almuerzo.subcategory?.name == L10n.Subcategory.restaurants, "\(almuerzo.subcategory?.name ?? "nil")")
        #expect(taxi.subcategory?.name == L10n.Subcategory.rideshare, "\(taxi.subcategory?.name ?? "nil")")
        #expect(drafts.allSatisfy { $0.subcategory?.name != L10n.Subcategory.petAccessories },
                "Ningún borrador sembrado cae en «Accesorios y juguetes»")
    }

    @Test func presupuestoDeMascota_llevaElNombreDeLaCategoria() async throws {
        let context = try await sembrar(.realista)
        let nombres = try context.fetch(FetchDescriptor<Budget>()).map(\.name)

        #expect(nombres.contains(L10n.Category.pets), "\(nombres)")
        #expect(!nombres.contains { $0.contains("Maia") }, "El nombre propio de la mascota no sale: \(nombres)")
    }

    @Test func elPiso_subeLoJustoYRedondeaALaCentena() {
        #expect(DevSeedService.balanceLift(currentBalance: -36_354.5) == 37_900)
        #expect(DevSeedService.balanceLift(currentBalance: 1_499.99) == 100)
        #expect(DevSeedService.balanceLift(currentBalance: 1_500) == 0)
        #expect(DevSeedService.balanceLift(currentBalance: 8_000) == 0)
    }

    /// El aviso de la nota de salud mira el saldo de HOY de cada cuenta (`FinancialScoreAlertsLogic.negativeAccounts`).
    /// La semilla escribe hasta hoy con un generador de semilla fija, así que el saldo cambia con la fecha: se mide con
    /// la regla del propio aviso y con la fecha de hoy, que es la de cualquier captura.
    @Test(arguments: [DevSeedProfile.realista, .ficha])
    func cuentaPrincipal_noQuedaEnNegativo(_ profile: DevSeedProfile) async throws {
        let context = try await sembrar(profile)
        let converter = CurrencyConverter()
        converter.setContext(context)
        let accounts = try context.fetch(FetchDescriptor<Account>())
        let main = try #require(accounts.first { $0.name == L10n.DevSeed.accountMain })
        let now = Date.now
        let cutoff = LiveBalanceCalculator.TodayCutoff(asOf: now)
        let saldo = (main.transactions ?? []).filter { cutoff.counts($0.date) }.reduce(0) { $0 + $1.amount }

        let enRojo = FinancialScoreAlertsLogic.negativeAccounts(
            accounts: accounts,
            transactions: try context.fetch(FetchDescriptor<TransactionItem>()),
            now: now,
            converter: converter
        )
        #expect(!enRojo.contains(L10n.DevSeed.accountMain), "«\(L10n.DevSeed.accountMain)» en negativo: \(saldo)")
        #expect(saldo >= 0, "saldo de hoy: \(saldo)")
    }
}

#endif
