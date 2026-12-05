//
//  BandejaIAAvisoLogicTests.swift
//  YalaTests
//
//  Aviso de la Bandeja para aceptar el permiso de IA (opción A de Jürgen del 4-dic-2026): cuándo sale, que se cierra por
//  30 días, que se va con el permiso, los textos en los 16 idiomas y que la capa sigue exigiendo el permiso.
//

import Foundation
import Testing

@testable import Yala

@Suite("Bandeja · aviso del permiso de IA", .serialized)
@MainActor
struct BandejaIAAvisoLogicTests {

    private let now = Date(timeIntervalSince1970: 1_780_000_000)
    private let day: TimeInterval = 24 * 60 * 60

    @Test func sale_conLaCapaEncendida_ySinPermiso() {
        #expect(BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false, dismissedAt: nil, now: now))
    }

    @Test func noSale_sinLaCapa_oConElPermiso() {
        #expect(!BandejaIAAvisoLogic.shows(layerOn: false, hasCurrentConsent: false, dismissedAt: nil, now: now))
        #expect(!BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: true, dismissedAt: nil, now: now))
        #expect(!BandejaIAAvisoLogic.shows(layerOn: false, hasCurrentConsent: true, dismissedAt: nil, now: now))
    }

    @Test func cerrado_noVuelveAntesDe30Dias_yVuelveALos30() {
        let closed = now
        #expect(!BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false, dismissedAt: closed, now: now))
        #expect(!BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false, dismissedAt: closed,
                                           now: now.addingTimeInterval(29 * day)))
        #expect(!BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false, dismissedAt: closed,
                                           now: now.addingTimeInterval(30 * day - 1)))
        #expect(BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false, dismissedAt: closed,
                                          now: now.addingTimeInterval(30 * day)))
    }

    @Test func cerradoConElRelojAdelantado_noLoEscondeParaSiempre() {
        #expect(!BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false,
                                           dismissedAt: now.addingTimeInterval(10 * day), now: now))
        #expect(BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false,
                                          dismissedAt: now.addingTimeInterval(400 * day), now: now))
    }

    @Test func elCierreSeGuarda_yCeroEsNuncaCerrado() {
        let defaults = makeIsolatedDefaults()
        #expect(BandejaIAAvisoLogic.dismissedAt(in: defaults) == nil)
        BandejaIAAvisoLogic.recordDismissal(in: defaults, now: now)
        #expect(BandejaIAAvisoLogic.dismissedAt(in: defaults) == now)
        defaults.set(0.0, forKey: BandejaIAAvisoLogic.dismissedAtKey)
        #expect(BandejaIAAvisoLogic.dismissedAt(in: defaults) == nil)
    }

    @Test func showsNow_leeElPermisoVigente_noElBooleanoASecas() {
        let defaults = makeIsolatedDefaults()
        BandejaIAInterruptor.forzada = true
        defer { BandejaIAInterruptor.forzada = nil }
        #expect(BandejaIAAvisoLogic.showsNow(defaults: defaults, now: now))
        defaults.set(true, forKey: AppPreferences.Keys.aiDataConsentAccepted)
        #expect(BandejaIAAvisoLogic.showsNow(defaults: defaults, now: now),
                "aceptado con un texto anterior: el permiso vigente sigue faltando")
        defaults.set(AIConsentRevision.processing, forKey: AppPreferences.Keys.aiDataConsentVersion)
        #expect(!BandejaIAAvisoLogic.showsNow(defaults: defaults, now: now), "con el permiso vigente se va")
        BandejaIAInterruptor.forzada = false
        defaults.removeObject(forKey: AppPreferences.Keys.aiDataConsentAccepted)
        #expect(!BandejaIAAvisoLogic.showsNow(defaults: defaults, now: now), "sin la capa no hay aviso")
    }

    /// Al aceptar, los cargos nuevos pasan por la IA porque la capa mira el permiso vigente en cada tanda; el aviso no
    /// cambia esa puerta. Un scan del cuerpo de `lanzar`.
    @Test func laCapaSigueExigiendoElPermisoVigente() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Services/BandejaIAServicio.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        #expect(source.contains("static var permisoIA: @MainActor () -> Bool = { AIConsentRevision.hasCurrentProcessingConsent() }"))
        #expect(source.contains("guard !pendientes.isEmpty, permisoIA() else { return true }"))
    }

    /// El aviso abre el permiso de siempre (`.aiConsentAlert`) y al aceptarlo se vuelve a medir.
    @Test func vista_abreElPermisoDeSiempre() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Views/Inbox/BandejaIAAviso/BandejaIAAvisoView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        #expect(source.contains(".aiConsentAlert(isPresented: $showsConsent, pendingInput: $pendingInput)"))
        #expect(source.contains("isShown = BandejaIAAvisoLogic.showsNow()"))
        #expect(source.contains("BandejaIAAvisoLogic.recordDismissal(in: .standard, now: .now)"))
    }

    // MARK: - Textos

    @Test func textos_enLos16Idiomas() throws {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Resources")
        let langs = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR",
                     "pt-PT", "zh-Hans"]
        let keys = ["title", "message", "activate", "dismiss"].map { "bandejaIAAviso.\($0)" }
        for lang in langs {
            let url = resources.appendingPathComponent("\(lang).lproj/BandejaIAAviso.strings")
            let dict = try #require(NSDictionary(contentsOf: url) as? [String: String], "falta \(lang)")
            #expect(Set(dict.keys) == Set(keys), "\(lang)")
            #expect(dict.values.allSatisfy { !$0.isEmpty }, "\(lang)")
        }
    }
}
