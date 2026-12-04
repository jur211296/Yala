//
//  ApplePayIASinPermisoTests.swift
//  YalaTests
//
//  Lote Legal y privacidad 2.3.1 (3-dic-2026): Apple Pay con Pro mandaba a la IA importe, comercio y el texto de la
//  tarjeta aunque la persona no hubiera aceptado el permiso de IA. Ahora, sin ese permiso aceptado en su texto vigente
//  (`AIConsentRevision.processing`), no sale nada y el borrador queda como lo dejó la lectura local.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Legal 2.3.1 · Apple Pay no llama a la IA sin el permiso", .serialized)
@MainActor
struct ApplePayIASinPermisoTests {

    /// Lo que la lectura recibió: una frase por llamada.
    private final class Registro { var frases: [String] = [] }

    private func pendiente(_ context: ModelContext) throws -> ApplePayIASugerencia.Pendiente {
        let draft = InboxDraft(note: "Tambo", amount: -25.90, date: .now, sourceType: .applePay)
        context.insert(draft)
        try context.save()
        return ApplePayIASugerencia.Pendiente(draft: draft, tarjeta: "BCP Visa", comercio: "Tambo", importe: "S/ 25.90")
    }

    /// Corre `sugerir` con el permiso dado y una lectura falsa que apunta cada frase. Deja las costuras como estaban.
    private func sugerir(permiso: Bool) async throws -> (cambio: Bool, frases: [String], draft: InboxDraft) {
        let context = try makeTestContext()
        let p = try pendiente(context)
        let registro = Registro()
        let permisoAntes = ApplePayIASugerencia.permisoIA
        let leerAntes = ApplePayIASugerencia.leer
        defer {
            ApplePayIASugerencia.permisoIA = permisoAntes
            ApplePayIASugerencia.leer = leerAntes
        }
        ApplePayIASugerencia.permisoIA = { permiso }
        ApplePayIASugerencia.leer = { frase, _, _, _ in
            registro.frases.append(frase)
            return []
        }
        let cambio = await ApplePayIASugerencia.sugerir(p, context: context)
        return (cambio, registro.frases, p.draft)
    }

    @Test func sinPermiso_noSaleNada_yElBorradorQuedaIgual() async throws {
        let r = try await sugerir(permiso: false)
        #expect(r.frases.isEmpty)
        #expect(!r.cambio)
        #expect(r.draft.account == nil)
        #expect(r.draft.subcategory == nil)
        #expect(r.draft.status == .pending)
    }

    @Test func conPermiso_saleUnaFrase_conImporteComercioYTarjeta() async throws {
        let r = try await sugerir(permiso: true)
        #expect(r.frases == ["Apple Pay: S/ 25.90 en Tambo, pagado con BCP Visa"])
    }

    @Test func laRegla_exigeElPermiso_ademasDePro() {
        #expect(!AvisoBancoIALogica.applePayPideIA(
            esPro: true, permisoIA: false, tieneCuenta: false, tieneCategoria: false, tieneComercio: true))
        #expect(AvisoBancoIALogica.applePayPideIA(
            esPro: true, permisoIA: true, tieneCuenta: false, tieneCategoria: false, tieneComercio: true))
        #expect(!AvisoBancoIALogica.applePayPideIA(
            esPro: false, permisoIA: true, tieneCuenta: false, tieneCategoria: false, tieneComercio: true))
    }

    /// El permiso que mira Apple Pay es el mismo que la voz y la foto: aceptado Y con el texto vigente.
    @Test func elPermiso_esElDeVozYFoto_conSuVersionVigente() {
        let defaults = makeIsolatedDefaults(prefix: "applePayPermisoIA")
        #expect(!AIConsentRevision.hasCurrentProcessingConsent(defaults))
        defaults.set(true, forKey: AppPreferences.Keys.aiDataConsentAccepted)
        defaults.set(AIConsentRevision.processing - 1, forKey: AppPreferences.Keys.aiDataConsentVersion)
        #expect(!AIConsentRevision.hasCurrentProcessingConsent(defaults))
        defaults.set(AIConsentRevision.processing, forKey: AppPreferences.Keys.aiDataConsentVersion)
        #expect(AIConsentRevision.hasCurrentProcessingConsent(defaults))
    }
}
