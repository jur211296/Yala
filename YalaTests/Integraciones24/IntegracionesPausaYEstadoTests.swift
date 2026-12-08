//
//  IntegracionesPausaYEstadoTests.swift
//  YalaTests
//
//  Integraciones 2.4 (parte 1): la pausa de Apple Pay en la cola de la acción, el estado y la pausa por app de Avisos,
//  lo que el teléfono recuerda de las IA y la semilla de XCUITest.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite(.serialized)
struct IntegracionesPausaYEstadoTests {
    private let ahora = Date(timeIntervalSince1970: 1_765_200_000)

    private func pago(_ monto: String = "S/ 18.50") -> ApplePayPendingExpense {
        ApplePayPendingExpense(rawAmount: monto, merchant: "Starbucks", savedAt: ahora.timeIntervalSince1970)
    }

    // MARK: Apple Pay

    @Test func applePay_sinPausa_encolaYApuntaLaLlegada() {
        let defaults = makeIsolatedDefaults()
        #expect(ApplePayPendingStore.append(pago(), defaults: defaults))
        #expect(ApplePayPendingStore.peekAll(defaults: defaults).count == 1)
        #expect(ApplePayPendingStore.lastArrival(defaults: defaults) == ahora)
    }

    @Test func applePay_enPausa_noEncola_peroSabeQueLlego() {
        let defaults = makeIsolatedDefaults()
        ApplePayPendingStore.setPaused(true, defaults: defaults)
        #expect(!ApplePayPendingStore.append(pago(), defaults: defaults))
        #expect(ApplePayPendingStore.peekAll(defaults: defaults).isEmpty, "Con la pausa puesta, el pago se ignora.")
        #expect(ApplePayPendingStore.lastArrival(defaults: defaults) == ahora, "La llegada se apunta igual: sigue conectado.")
    }

    @Test func applePay_alReanudar_vuelveAEncolar() {
        let defaults = makeIsolatedDefaults()
        ApplePayPendingStore.setPaused(true, defaults: defaults)
        ApplePayPendingStore.append(pago(), defaults: defaults)
        ApplePayPendingStore.setPaused(false, defaults: defaults)
        #expect(ApplePayPendingStore.append(pago("S/ 5.00"), defaults: defaults))
        #expect(ApplePayPendingStore.peekAll(defaults: defaults).map(\.expense.rawAmount) == ["S/ 5.00"])
    }

    @Test func applePay_laPausaNoEsUnPagoDeLaCola() {
        let defaults = makeIsolatedDefaults()
        ApplePayPendingStore.setPaused(true, defaults: defaults)
        ApplePayPendingStore.setPaused(false, defaults: defaults)
        #expect(!ApplePayPendingStore.pausedKey.hasPrefix(ApplePayPendingStore.keyPrefix))
        #expect(!ApplePayPendingStore.lastArrivalKey.hasPrefix(ApplePayPendingStore.keyPrefix))
        #expect(ApplePayPendingStore.peekAll(defaults: defaults).isEmpty)
    }

    // MARK: Avisos por app y Apple Pay en el estado

    @Test func estado_leeLasAppsConSuEstado_yPausaUna() throws {
        let appGroup = makeIsolatedDefaults()
        let local = makeIsolatedDefaults()
        let argumentos = makeIsolatedDefaults()
        argumentos.set("yape,bcp", forKey: "uitest-integraciones-avisos")
        argumentos.set("bcp", forKey: "uitest-integraciones-avisos-callada")
        IntegracionesSemillaUITest.sembrar(appGroup, argumentos: argumentos, now: ahora)
        let context = try makeTestContext()
        let estado = IntegracionesEstado(appGroup: appGroup, local: local)
        estado.refrescarLocal(context: context, now: ahora)

        #expect(estado.apps.map(\.bank) == [.bcp, .yape])
        let yape = try #require(estado.apps.first { $0.bank == .yape })
        #expect(yape.status == .working(lastArrival: ahora.addingTimeInterval(-300)))
        let bcp = try #require(estado.apps.first { $0.bank == .bcp })
        if case .silent = bcp.status {} else { Issue.record("BCP lleva 30 días callada: \(bcp.status)") }
        let foto = estado.foto(correosTieneCuenta: false, iaTieneCuenta: false, cuenta: nil)
        #expect(IntegracionChipLogic.chip(.avisos, foto: foto) == .revisar)

        estado.pausarApp(.bcp, true, context: context)
        #expect(BankNoticeActivityStore.isPaused(.bcp, defaults: appGroup))
        #expect(!BankNoticeActivityStore.isPaused(.yape, defaults: appGroup), "Cada app se pausa por separado.")
        estado.pausarApp(.yape, true, context: context)
        #expect(IntegracionChipLogic.chip(.avisos, foto: estado.foto(correosTieneCuenta: false, iaTieneCuenta: false, cuenta: nil)) == .enPausa)
    }

    @Test func estado_applePay_conectadoPorLaLlegada_yPausaDesdeElDetalle() throws {
        let appGroup = makeIsolatedDefaults()
        let argumentos = makeIsolatedDefaults()
        argumentos.set(true, forKey: "uitest-integraciones-applepay")
        IntegracionesSemillaUITest.sembrar(appGroup, argumentos: argumentos, now: ahora)
        let context = try makeTestContext()
        let estado = IntegracionesEstado(appGroup: appGroup, local: makeIsolatedDefaults())
        estado.refrescarLocal(context: context, now: ahora)
        #expect(IntegracionChipLogic.chip(.applePay, foto: estado.foto(correosTieneCuenta: false, iaTieneCuenta: false, cuenta: nil)) == .conectado)
        estado.pausarApplePay(true, context: context)
        #expect(ApplePayPendingStore.isPaused(defaults: appGroup))
        #expect(IntegracionChipLogic.chip(.applePay, foto: estado.foto(correosTieneCuenta: false, iaTieneCuenta: false, cuenta: nil)) == .enPausa)
    }

    @Test func estado_correos_cuentaSoloLosBorradoresDeCorreoDe30Dias() throws {
        let local = makeIsolatedDefaults()
        BankEmailSetupStore.markSetUp(defaults: local)
        let context = try makeTestContext()
        for (dias, fuente) in [(1, DraftSourceType.emailAlert), (10, .emailAlert), (40, .emailAlert), (1, .applePay)] {
            let draft = InboxDraft(note: "x", amount: 10, date: ahora, sourceType: fuente)
            draft.createdAt = ahora.addingTimeInterval(-Double(dias) * 86_400)
            context.insert(draft)
        }
        try context.save()
        let estado = IntegracionesEstado(appGroup: makeIsolatedDefaults(), local: local)
        estado.refrescarLocal(context: context, now: ahora)
        #expect(estado.correosPreparados)
        #expect(estado.correosLeidos == 2)
        #expect(estado.applePayBorradores == 1)
    }

    // MARK: IA vistas

    @Test func iaVistas_vanPorCuenta_yOlvidarLasQuita() {
        let defaults = makeIsolatedDefaults()
        IntegracionesIAVistas.apuntar([.claude, .chatgpt], cuenta: "ana", defaults: defaults)
        #expect(IntegracionesIAVistas.leer(cuenta: "ana", defaults: defaults) == [.claude, .chatgpt])
        #expect(IntegracionesIAVistas.leer(cuenta: "beto", defaults: defaults).isEmpty, "Otra cuenta no hereda lo visto.")
        #expect(IntegracionesIAVistas.leer(cuenta: nil, defaults: defaults).isEmpty)
        IntegracionesIAVistas.apuntar([.claude], cuenta: "ana", defaults: defaults)
        #expect(IntegracionesIAVistas.leer(cuenta: "ana", defaults: defaults) == [.claude, .chatgpt], "Lo visto no se borra solo.")
        IntegracionesIAVistas.olvidar(.chatgpt, cuenta: "ana", defaults: defaults)
        #expect(IntegracionesIAVistas.leer(cuenta: "ana", defaults: defaults) == [.claude])
    }

    @Test func iaVistas_proveedorPorElNombreDelConector() {
        func conexion(_ ia: String?) -> AIConnection {
            AIConnection(id: "x", ia: ia, vuelta: nil, local: false, conectadaEl: 0)
        }
        #expect(IntegracionesIAVistas.proveedor(de: conexion("Claude")) == .claude)
        #expect(IntegracionesIAVistas.proveedor(de: conexion("ChatGPT")) == .chatgpt)
        #expect(IntegracionesIAVistas.proveedor(de: conexion("Grok")) == .grok)
        #expect(IntegracionesIAVistas.proveedor(de: conexion(nil)) == nil)
    }

    // MARK: Guías de la web

    @Test func guiasWeb_unaTabla_ySiriVaAlIndice() {
        #expect(IntegracionesGuiasWeb.guia(.avisos)?.absoluteString == "https://yala-app.pe/guias/aviso-del-banco/")
        #expect(IntegracionesGuiasWeb.guia(.applePay)?.absoluteString == "https://yala-app.pe/guias/apple-pay/")
        #expect(IntegracionesGuiasWeb.guia(.correos)?.absoluteString == "https://yala-app.pe/guias/correo-del-banco/")
        for ia in [IntegracionKind.claude, .chatgpt, .grok] {
            #expect(IntegracionesGuiasWeb.guia(ia)?.absoluteString == "https://yala-app.pe/guias/conecta-tu-ia/")
        }
        #expect(IntegracionesGuiasWeb.guia(.siri)?.absoluteString == "https://yala-app.pe/guias/")
        #expect(IntegracionesGuiasWeb.pdf(.siri) == nil)
        #expect(IntegracionesGuiasWeb.pdf(.avisos)?.absoluteString == "https://yala-app.pe/guias/aviso-del-banco-es.pdf")
    }

    // MARK: Plurales

    @Test(arguments: [
        (1, "es", "one"), (2, "es", "other"), (0, "es", "other"),
        (0, "fr", "one"), (1, "fr", "one"), (2, "fr", "other"),
        (1, "pl", "one"), (3, "pl", "few"), (5, "pl", "other"), (12, "pl", "other"), (22, "pl", "few"),
        (1, "ja", "other"), (1, "zh", "other"),
    ])
    func plurales(n: Int, idioma: String, forma: String) {
        #expect(IntegracionesPlural.forma(n, idioma: idioma) == forma)
    }
}
