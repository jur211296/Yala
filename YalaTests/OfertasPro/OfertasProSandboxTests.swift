//
//  OfertasProSandboxTests.swift
//  YalaTests
//
//  Ofertas de Yala Pro (YAL-42) en la tienda local (`SKTestSession` sobre `Yala/Configuration.storekit`): lo que la maqueta
//  dejó sin comprobar. Ninguna compra real. Las señales de StoreKit llegan un instante después de cada gesto, así que cada
//  caso espera la suya con techo (medido en `VolverAProSandboxTests`).
//

import Foundation
import StoreKit
import StoreKitTest
import Testing

@testable import Yala

@MainActor
@Suite("Ofertas de Pro · sandbox de StoreKit", .serialized)
struct OfertasProSandboxTests {

    private static let promocion = "prueba.anual.primer.ano"
    private static let recuperacion = "prueba.anual.recuperacion"
    private static let configURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Yala/Configuration.storekit")

    private func esperar<Valor>(_ valor: () async throws -> Valor, hasta vale: (Valor) -> Bool) async throws -> Valor {
        let limite = ContinuousClock.now + .seconds(20)
        var ultimo = try await valor()
        while !vale(ultimo), ContinuousClock.now < limite {
            try await Task.sleep(for: .milliseconds(50))
            ultimo = try await valor()
        }
        return ultimo
    }

    private func compras() async -> [StoreKit.Transaction] {
        var todas: [StoreKit.Transaction] = []
        for await resultado in StoreKit.Transaction.all {
            if case .verified(let compra) = resultado { todas.append(compra) }
        }
        return todas
    }

    private func derechos() async -> [StoreKit.Transaction] {
        var vigentes: [StoreKit.Transaction] = []
        for await resultado in StoreKit.Transaction.currentEntitlements {
            if case .verified(let compra) = resultado { vigentes.append(compra) }
        }
        return vigentes
    }

    private func sesionVacia() async throws -> SKTestSession {
        let sesion = try SKTestSession(contentsOf: Self.configURL)
        sesion.resetToDefaultState()
        sesion.clearTransactions()
        sesion.disableDialogs = true
        let restos = try await esperar({
            let quedan = await compras()
            if !quedan.isEmpty { sesion.clearTransactions() }
            return quedan
        }, hasta: \.isEmpty)
        try #require(restos.isEmpty, "La sesión arrancó con transacciones de otro caso.")
        return sesion
    }

    private func anual() async throws -> Product {
        try #require(try await Product.products(for: [StoreKitManager.proYearlyID]).first)
    }

    private func recuperacionesQueLeTocan() async throws -> [String] {
        try await anual().subscription?.status.flatMap { estado -> [String] in
            guard case .verified(let renovacion) = estado.renewalInfo else { return [] }
            return renovacion.eligibleWinBackOfferIDs
        } ?? []
    }

    @Test("La tienda local trae las dos ofertas del anual, y Yala lee su precio y su duración")
    func ofertas() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        let producto = try await anual()
        let suscripcion = try #require(producto.subscription)
        let promocional = try #require(suscripcion.promotionalOffers.first { $0.id == Self.promocion })
        let precio = try #require(OfertaProPrecio(promocional, via: .promocional(offerID: Self.promocion), de: producto, esAnual: true))
        #expect(precio.precio.contains("19.99") && precio.precioNormal.contains("29.99"))
        #expect(precio.esPrimerAno && precio.modo == .pagoUnico)
        #expect(suscripcion.winBackOffers.map(\.id) == [Self.recuperacion])
    }

    @Test("Pasar del mensual al anual con la oferta empieza y se cobra hoy, no en la próxima renovación")
    func mensualAAnual() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        _ = try await sesion.buyProduct(identifier: StoreKitManager.proMonthlyID)
        _ = try await esperar({ await derechos() }, hasta: { $0.map(\.productID) == [StoreKitManager.proMonthlyID] })
        let compra = try await sesion.buyProduct(
            identifier: StoreKitManager.proYearlyID, options: [.promotionalOffer(id: Self.promocion)])
        #expect(compra.productID == StoreKitManager.proYearlyID)
        #expect(compra.offer?.type == .promotional && compra.offer?.id == Self.promocion)
        #expect(compra.price == Decimal(string: "19.99"))
        let vigentes = try await esperar({ await derechos() }, hasta: { $0.map(\.productID) == [StoreKitManager.proYearlyID] })
        #expect(vigentes.map(\.productID) == [StoreKitManager.proYearlyID])
    }

    @Test("A quien se le venció, la promocional le vale; a quien nunca tuvo, Apple se la niega")
    func aQuienLeVale() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        await #expect(throws: (any Error).self) {
            _ = try await sesion.buyProduct(
                identifier: StoreKitManager.proYearlyID, options: [.promotionalOffer(id: Self.promocion)])
        }
        _ = try await sesion.buyProduct(identifier: StoreKitManager.proMonthlyID)
        try sesion.expireSubscription(productIdentifier: StoreKitManager.proMonthlyID)
        _ = try await esperar({ await derechos() }, hasta: \.isEmpty)
        let vuelta = try await sesion.buyProduct(
            identifier: StoreKitManager.proYearlyID, options: [.promotionalOffer(id: Self.promocion)])
        #expect(vuelta.offer?.type == .promotional)
    }

    /// Deja vencida una suscripción a `plan` y devuelve lo que Yala enseñaría para el anual.
    private func ofertaTrasVencer(
        _ plan: String, _ sesion: SKTestSession, publico: ProCampaignLogic.Publico, esperaRecuperacion: Bool
    ) async throws -> OfertaProPrecio? {
        _ = try await sesion.buyProduct(identifier: plan)
        try sesion.expireSubscription(productIdentifier: plan)
        _ = try await esperar({ await derechos() }, hasta: \.isEmpty)
        if !esperaRecuperacion { try await Task.sleep(for: .milliseconds(400)) }
        let ids = try await esperar({ try await recuperacionesQueLeTocan() }, hasta: { esperaRecuperacion ? !$0.isEmpty : true })
        #expect(ids == (esperaRecuperacion ? [Self.recuperacion] : []))
        return StoreKitManager.precioDeOferta(
            offerID: Self.promocion, product: try await anual(), publico: publico, eligibleWinBackOfferIDs: ids)
    }

    /// Medido el 2026-12-28 (iOS 27.2): la tienda local da la recuperación a quien solo usó la prueba, y la ayuda de Apple
    /// pide al menos un mes pagado. Quien decide en la App Store es Apple; aquí se comprueba que Yala usa lo que le diga.
    @Test("Se le venció el anual: Apple da la de recuperación, y se compra sin firma")
    func recuperar() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        let precio = try await ofertaTrasVencer(StoreKitManager.proYearlyID, sesion, publico: .estuvo, esperaRecuperacion: true)
        #expect(precio?.via == .recuperacion(offerID: Self.recuperacion))
        #expect(precio?.precio.contains("14.99") == true)
        let oferta = try #require(try await anual().subscription?.winBackOffers.first)
        let vuelta = try await sesion.buyProduct(identifier: StoreKitManager.proYearlyID, options: [.winBackOffer(oferta)])
        #expect(vuelta.offer?.type == .winBack)
        #expect(vuelta.price == Decimal(string: "14.99"))
    }

    /// Medido el 2026-12-28: la recuperación solo se da para el plan que venció, así que la del anual no le toca a quien
    /// tenía el mensual. Sin la promocional detrás, esa persona se quedaría sin la oferta de la campaña.
    @Test("Se le venció el mensual: la de recuperación del anual no le toca y va la promocional")
    func recuperarDesdeElMensual() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        let precio = try await ofertaTrasVencer(StoreKitManager.proMonthlyID, sesion, publico: .estuvo, esperaRecuperacion: false)
        #expect(precio?.via == .promocional(offerID: Self.promocion))
        #expect(precio?.precio.contains("19.99") == true)
    }

    @Test("Una oferta que no está en la App Store no tiene precio, y Pro hoy nunca usa la de recuperación")
    func sinOferta() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        let producto = try await anual()
        #expect(StoreKitManager.precioDeOferta(
            offerID: "no-existe", product: producto, publico: .estuvo, eligibleWinBackOfferIDs: []) == nil)
        let loTiene = StoreKitManager.precioDeOferta(
            offerID: Self.promocion, product: producto, publico: .loTiene, eligibleWinBackOfferIDs: [Self.recuperacion])
        #expect(loTiene?.via == .promocional(offerID: Self.promocion))
    }

    @Test("Un código le vale también a quien nunca tuvo Pro")
    func codigo() async throws {
        let sesion = try await sesionVacia()
        defer { sesion.clearTransactions() }
        let compra = try await sesion.buyProduct(
            identifier: StoreKitManager.proYearlyID, options: [.codeOffer(referenceName: "Prueba: código")])
        #expect(compra.productID == StoreKitManager.proYearlyID)
        #expect(compra.offer?.type == .code)
        #expect(compra.price == Decimal(string: "9.99"))
    }
}
