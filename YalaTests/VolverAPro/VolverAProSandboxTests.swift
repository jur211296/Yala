//
//  VolverAProSandboxTests.swift
//  YalaTests
//
//  Lote P15 · la prueba real en el sandbox local de StoreKit (StoreKit Testing, `SKTestSession` sobre
//  `Yala/Configuration.storekit`): la señal «ya estuvo» que usa «Volver a Pro» sale de verdad de `Transaction.all`.
//  Compra con el mes gratis, la deja vencer y comprueba que la cuenta (1) pierde el derecho a la prueba y (2) conserva
//  la suscripción pasada sin reembolso; con un reembolso, la transacción lleva `revocationDate`. Ninguna compra real.
//

import Foundation
import StoreKit
import StoreKitTest
import Testing

@testable import Yala

@MainActor
@Suite("Volver a Pro · sandbox de StoreKit", .serialized)
struct VolverAProSandboxTests {

    private static let configURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Yala/Configuration.storekit")

    private func freshSession() throws -> SKTestSession {
        let session = try SKTestSession(contentsOf: Self.configURL)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.timeRate = .monthlyRenewalEveryThirtySeconds
        return session
    }

    private func pastPro() async -> [ProPlanStatusLogic.PastProTransaction] {
        var past: [ProPlanStatusLogic.PastProTransaction] = []
        for await result in StoreKit.Transaction.all {
            guard case .verified(let transaction) = result,
                  transaction.productID == StoreKitManager.proMonthlyID
                    || transaction.productID == StoreKitManager.proYearlyID else { continue }
            past.append(.init(isRevoked: transaction.revocationDate != nil))
        }
        return past
    }

    @Test("Nunca tuvo: sin historial y con derecho a la prueba")
    func neverHad() async throws {
        let session = try freshSession()
        defer { session.clearTransactions() }
        let product = try #require(try await Product.products(for: [StoreKitManager.proMonthlyID]).first)
        #expect(await product.subscription?.isEligibleForIntroOffer == true)
        #expect(ProPlanStatusLogic.proHistory(pastTransactions: await pastPro(), deviceSawPro: false) == .never)
    }

    @Test("Venció la prueba: sin derecho a otra y con la suscripción pasada en el historial → «Volver a Pro»")
    func trialExpired() async throws {
        let session = try freshSession()
        defer { session.clearTransactions() }
        let transaction = try await session.buyProduct(identifier: StoreKitManager.proMonthlyID)
        try session.expireSubscription(productIdentifier: StoreKitManager.proMonthlyID)
        #expect(transaction.offer?.type == .introductory)
        // El producto se lee DESPUÉS de la compra: el derecho a la prueba es del grupo, no del producto ya cargado.
        let product = try #require(try await Product.products(for: [StoreKitManager.proMonthlyID]).first)
        let eligible = await product.subscription?.isEligibleForIntroOffer
        #expect(eligible == false)
        #expect(ProPlanStatusLogic.proHistory(pastTransactions: await pastPro(), deviceSawPro: false) == .returning)
    }

    @Test("Reembolsado: la transacción lleva su revocación y no cuenta como «ya estuvo»")
    func refunded() async throws {
        let session = try freshSession()
        defer { session.clearTransactions() }
        let transaction = try await session.buyProduct(identifier: StoreKitManager.proYearlyID)
        try session.refundTransaction(identifier: UInt(transaction.id))
        // El reembolso llega a `Transaction.all` un instante después (medido: la primera lectura aún sin revocar). Se
        // espera a la señal, con techo de 3 s, en vez de un plazo fijo.
        var past = await pastPro()
        for _ in 0..<60 where !past.contains(where: \.isRevoked) {
            try await Task.sleep(for: .milliseconds(50))
            past = await pastPro()
        }
        #expect(ProPlanStatusLogic.proHistory(pastTransactions: past, deviceSawPro: false) == .refunded)
    }
}
