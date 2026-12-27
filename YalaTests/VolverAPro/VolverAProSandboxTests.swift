//
//  VolverAProSandboxTests.swift
//  YalaTests
//
//  Lote P15 · la prueba real en el sandbox local de StoreKit (StoreKit Testing, `SKTestSession` sobre
//  `Yala/Configuration.storekit`): la señal «ya estuvo» que usa «Volver a Pro» sale de verdad de `Transaction.all`.
//  Compra con el mes gratis, la deja vencer y comprueba que la cuenta (1) tiene la suscripción vencida y (2) la conserva
//  en el historial sin reembolso; con un reembolso, la transacción lleva `revocationDate`. Ninguna compra real.
//
//  Los tres pasaban solos y a veces caían en la suite completa (YAL-658). Medido el 2026-12-22 con 360 ciclos:
//  - `Transaction.all` cuenta la compra y el reembolso un instante después (hasta 0,1 s en reposo y 0,7 s con el hilo
//    principal ocupado), así que una lectura única falla a ratos. ⇒ cada caso ESPERA su señal, con techo.
//  - Con el hilo principal ocupado, a veces queda una compra del caso anterior que la sesión nueva no lista
//    (`allTransactions()` vacío) pero `Transaction.all` sí. No se va sola; se va con otro `clearTransactions()`.
//  Medido el 2026-12-26 en los registros de `storekitd` (YAL-603). Con la app recién instalada, como en cada corrida del
//  CI, una conexión abierta antes de guardar la configuración queda ligada al Sandbox de Apple hasta que muere el proceso:
//  - El producto y el historial van por la conexión que abre `StoreKitManager.shared`. `StoreKitDePruebaAlCargar.m`
//    guarda la configuración antes; esperar más al producto no servía.
//  - El derecho a la prueba va por otra, que abre el propio `SKTestSession` antes de guardar nada: ahí responde `true`
//    pase lo que pase. ⇒ «venció» se comprueba con el estado de la suscripción, no con `isEligibleForIntroOffer == false`.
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

    /// Techo de cada espera. Solo se agota si la señal no llega: en verde se sale en cuanto se ve.
    private static let signalTimeout: Duration = .seconds(30)

    /// Relee `value` hasta que cumple `condition` o vence el techo, y devuelve lo último leído para aserirlo.
    private func settled<Value>(
        _ value: () async throws -> Value, until condition: (Value) -> Bool
    ) async throws -> Value {
        let deadline = ContinuousClock.now + Self.signalTimeout
        var latest = try await value()
        while !condition(latest), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
            latest = try await value()
        }
        return latest
    }

    private func monthlyProduct() async throws -> Product {
        try #require(
            try await Product.products(for: [StoreKitManager.proMonthlyID]).first,
            "StoreKit no trae el producto: el proceso no está ligado a la configuración de prueba.")
    }

    private func subscriptionStates() async throws -> [Product.SubscriptionInfo.RenewalState] {
        try await monthlyProduct().subscription?.status.map(\.state) ?? []
    }

    /// El producto se lee cada vez: el derecho a la prueba es del grupo, y el ya cargado puede traer el de antes.
    private func isEligibleForTrial() async throws -> Bool? {
        try await monthlyProduct().subscription?.isEligibleForIntroOffer
    }

    /// Sesión vacía, y vacía también para quien la lee: sin transacciones y con derecho a la prueba. Mientras quede algo
    /// del caso anterior, vuelve a vaciar: esperar no basta (cabecera).
    private func freshSession() async throws -> SKTestSession {
        let session = try SKTestSession(contentsOf: Self.configURL)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.timeRate = .monthlyRenewalEveryThirtySeconds
        let leftovers = try await settled({
            let past = await pastPro()
            if !past.isEmpty { session.clearTransactions() }
            return past
        }, until: \.isEmpty)
        try #require(leftovers.isEmpty, "La sesión arrancó con transacciones de otro caso.")
        let eligible = try await settled({ try await isEligibleForTrial() }, until: { $0 == true })
        try #require(eligible == true, "La sesión arrancó sin derecho a la prueba.")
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
        let session = try await freshSession()
        defer { session.clearTransactions() }
        #expect(try await isEligibleForTrial() == true)
        #expect(ProPlanStatusLogic.proHistory(pastTransactions: await pastPro(), deviceSawPro: false) == .never)
    }

    @Test("Venció la prueba: suscripción vencida y en el historial → «Volver a Pro»")
    func trialExpired() async throws {
        let session = try await freshSession()
        defer { session.clearTransactions() }
        let transaction = try await session.buyProduct(identifier: StoreKitManager.proMonthlyID)
        try session.expireSubscription(productIdentifier: StoreKitManager.proMonthlyID)
        #expect(transaction.offer?.type == .introductory)
        let states = try await settled({ try await subscriptionStates() }, until: { $0 == [.expired] })
        #expect(states == [.expired])
        let past = try await settled({ await pastPro() }, until: { !$0.isEmpty })
        #expect(ProPlanStatusLogic.proHistory(pastTransactions: past, deviceSawPro: false) == .returning)
    }

    @Test("Reembolsado: la transacción lleva su revocación y no cuenta como «ya estuvo»")
    func refunded() async throws {
        let session = try await freshSession()
        defer { session.clearTransactions() }
        let transaction = try await session.buyProduct(identifier: StoreKitManager.proYearlyID)
        try session.refundTransaction(identifier: UInt(transaction.id))
        let past = try await settled({ await pastPro() }, until: { $0.contains(where: \.isRevoked) })
        #expect(ProPlanStatusLogic.proHistory(pastTransactions: past, deviceSawPro: false) == .refunded)
    }
}
