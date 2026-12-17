//
//  VolverAProTests.swift
//  YalaTests
//
//  Lote P15 · «Volver a Pro» (opción A de Jürgen: con el precio y sin prueba). Quién ve «Volver a Pro» y quién
//  «Suscribirse»: nunca tuvo, tiene hoy, venció, reembolsado. Cada caso con el vecino que NO debe dar lo mismo.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Volver a Pro · quién ve qué")
struct VolverAProTests {

    typealias L = ProPlanStatusLogic
    private static let paid = L.PastProTransaction(isRevoked: false)
    private static let refundedOne = L.PastProTransaction(isRevoked: true)

    // MARK: El historial

    @Test("Nunca tuvo Pro: sin historial y sin rastro en el dispositivo")
    func never() {
        #expect(L.proHistory(pastTransactions: [], deviceSawPro: false) == .never)
    }

    @Test("Venció: una suscripción pasada sin reembolso basta")
    func expired() {
        #expect(L.proHistory(pastTransactions: [Self.paid], deviceSawPro: false) == .returning)
        #expect(L.proHistory(pastTransactions: [Self.refundedOne, Self.paid], deviceSawPro: false) == .returning)
    }

    @Test("Reembolsado: si todo lo que tuvo se lo devolvió Apple, no es «ya estuvo», aunque el dispositivo lo viera")
    func refunded() {
        #expect(L.proHistory(pastTransactions: [Self.refundedOne], deviceSawPro: false) == .refunded)
        #expect(L.proHistory(pastTransactions: [Self.refundedOne, Self.refundedOne], deviceSawPro: true) == .refunded)
    }

    @Test("Sin historial en este Apple ID, decide lo que vio el dispositivo (Pro de la cuenta u otro Apple ID)")
    func deviceFallback() {
        #expect(L.proHistory(pastTransactions: [], deviceSawPro: true) == .returning)
    }

    // MARK: La página de Pro

    @Test("Ve «Volver a Pro» solo quien ya estuvo, no lo tiene hoy y no tiene prueba")
    func comeBack() {
        #expect(L.showsComeBack(isPro: false, history: .returning, trialOffered: false))
        // Tiene Pro hoy: la página es la de su plan, no la de compra.
        #expect(!L.showsComeBack(isPro: true, history: .returning, trialOffered: false))
        // Nunca tuvo: «Suscribirse».
        #expect(!L.showsComeBack(isPro: false, history: .never, trialOffered: false))
        // Reembolsado: «Suscribirse».
        #expect(!L.showsComeBack(isPro: false, history: .refunded, trialOffered: false))
        // Si la App Store aún le da la prueba, manda la prueba.
        #expect(!L.showsComeBack(isPro: false, history: .returning, trialOffered: true))
    }

    // MARK: Los botones que llevan a Pro

    @Test("Los avisos dicen «Volver a Pro» a quien ya estuvo y no tiene prueba")
    func upgradeLabel() {
        #expect(L.upgradeLabel(eligibilityKnown: true, isEligible: false, isReturning: true) == .comeBack)
        #expect(L.upgradeLabel(eligibilityKnown: false, isEligible: false, isReturning: true) == .comeBack)
        #expect(L.upgradeLabel(eligibilityKnown: true, isEligible: true, isReturning: true) == .tryFree)
        #expect(L.upgradeLabel(eligibilityKnown: true, isEligible: false, isReturning: false) == .switchToPro)
    }

    // MARK: El momento de la oferta

    @Test("En el momento de la oferta, a quien ya estuvo se le invita a volver en vez de callar")
    func offerMoment() {
        #expect(L.trialOfferDecision(eligibilityKnown: true, isEligible: false, isReturning: true) == .presentComeBack)
        #expect(L.trialOfferDecision(eligibilityKnown: true, isEligible: false, isReturning: false) == .dropForever)
        #expect(L.trialOfferDecision(eligibilityKnown: true, isEligible: true, isReturning: true) == .present)
        #expect(L.trialOfferDecision(eligibilityKnown: false, isEligible: false, isReturning: true) == .holdForLater)
    }

    // MARK: Cableado

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("La página de Pro y la oferta piden su texto a «Volver a Pro», y ContentView presenta la invitación")
    func wiring() throws {
        let parts = try Self.source("Yala/App/Views/Subscription/ProPurchaseComponents.swift")
        #expect(parts.contains("return ProPresentation.subscribeButtonTitle"))
        #expect(parts.contains("comesBack ? VolverAProText.headerTitle : L10n.Subscription.title"))
        #expect(parts.contains("case .comeBack: return VolverAProText.cta"))
        let content = try Self.source("Yala/App/ContentView.swift")
        #expect(content.contains("isReturning: store.currentProHistory == .returning"))
        #expect(content.contains("case .presentComeBack:"))
        let store = try Self.source("Yala/App/Services/StoreKitManager.swift")
        #expect(store.contains("await refreshProHistory()"))
    }

    // MARK: Textos

    private static let locales = [
        "es-419", "es", "es-ES", "es-AR", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt-BR", "pt", "pt-PT", "zh-Hans",
    ]

    @Test("La tabla VolverAPro, con las mismas claves en los 16 idiomas", arguments: locales)
    func strings(_ locale: String) throws {
        func table(_ l: String) throws -> [String: String] {
            let url = Self.root.appendingPathComponent("Yala/Resources/\(l).lproj/VolverAPro.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String])
        }
        let reference = try table("es")
        let here = try table(locale)
        #expect(reference.count == 3)
        #expect(Set(here.keys) == Set(reference.keys))
        for (key, value) in here { #expect(!value.isEmpty && value != key, "\(locale): \(key)") }
    }
}
