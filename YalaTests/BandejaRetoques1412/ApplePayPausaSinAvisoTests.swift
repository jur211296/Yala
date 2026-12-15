//
//  ApplePayPausaSinAvisoTests.swift
//  YalaTests
//
//  YAL-56 · Con Apple Pay en pausa (Integraciones) el pago no llega a la Bandeja, y la acción de Atajos ya no avisa
//  «Pago de S/ … por revisar». Si no encoló por otro motivo, el aviso es el de error.
//

import Foundation
import Testing
@testable import Yala

@Suite(.serialized)
struct ApplePayPausaSinAvisoTests {

    // MARK: - Lógica

    @Test func encolado_avisaComoSiempre() {
        #expect(ApplePayQueuedNoticeLogic.decide(enqueued: true, paused: false) == .reviewNotice)
    }

    @Test func enPausa_noSaleNada() {
        #expect(ApplePayQueuedNoticeLogic.decide(enqueued: false, paused: true) == .silence)
    }

    @Test func sinEncolarYSinPausa_avisaDelError() {
        #expect(ApplePayQueuedNoticeLogic.decide(enqueued: false, paused: false) == .failure)
    }

    /// La pausa de verdad deja `append` en `false` y `isPaused` en `true`: la entrada que lee la acción da silencio.
    @Test func conLaPausaDelAlmacen_daSilencio() {
        let defaults = makeIsolatedDefaults()
        ApplePayPendingStore.setPaused(true, defaults: defaults)
        let pago = ApplePayPendingExpense(rawAmount: "S/ 25,90", merchant: "PRUEBA-Tambo", savedAt: 1_765_700_000)
        let encolado = ApplePayPendingStore.append(pago, defaults: defaults)
        #expect(!encolado)
        #expect(ApplePayPendingStore.peekAll(defaults: defaults).isEmpty)
        #expect(ApplePayQueuedNoticeLogic.decide(
            enqueued: encolado, paused: ApplePayPendingStore.isPaused(defaults: defaults)) == .silence)

        ApplePayPendingStore.setPaused(false, defaults: defaults)
        let otra = ApplePayPendingStore.append(pago, defaults: defaults)
        #expect(otra)
        #expect(ApplePayQueuedNoticeLogic.decide(
            enqueued: otra, paused: ApplePayPendingStore.isPaused(defaults: defaults)) == .reviewNotice)
    }

    // MARK: - Cableado (source-scan): la decisión va antes de todo lo que avisa

    private static func cuerpoDelIntent() throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Intents/QuickExpenseIntent.swift"),
                                encoding: .utf8)
        let codigo = fuente.split(separator: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? String(linea) }
            .joined()
            .filter { !$0.isWhitespace }
        let inicio = try #require(codigo.range(of: "structApplePayTransactionIntent:AppIntent"))
        return String(codigo[inicio.lowerBound...])
    }

    @Test func cableado_usaLoQueDevuelveAppendYLaPausa() throws {
        let cuerpo = try Self.cuerpoDelIntent()
        #expect(cuerpo.contains("letenqueued=ApplePayPendingStore.append(pendingExpense)"))
        #expect(cuerpo.contains("ApplePayQueuedNoticeLogic.decide(enqueued:enqueued,paused:ApplePayPendingStore.isPaused())"))
        #expect(cuerpo.contains("case.silence:return.result()"))
        #expect(cuerpo.contains("case.failure:awaitnotifyFailure()return.result()"))
    }

    /// Con la pausa no sale la tarjeta, ni el aviso «por revisar», ni el registro en el gateway: los tres van después.
    @Test func cableado_laDecisionVaAntesDeAvisar() throws {
        let cuerpo = try Self.cuerpoDelIntent()
        let decision = try #require(cuerpo.range(of: "ApplePayQueuedNoticeLogic.decide("))
        for despues in ["ApplePayPendienteServidor.debeRegistrarAhora()", "LiveActivities24ApplePay.abrirConRespaldo(",
                        "title:joined?.titulo??notifTitle"] {
            let sitio = try #require(cuerpo.range(of: despues), "\(despues)")
            #expect(decision.lowerBound < sitio.lowerBound, "\(despues)")
        }
    }
}
