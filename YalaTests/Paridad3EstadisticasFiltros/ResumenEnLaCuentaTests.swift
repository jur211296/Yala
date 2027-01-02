//
//  ResumenEnLaCuentaTests.swift
//  YalaTests
//
//  Qué enseña el Resumen de Estadísticas viaja en la cuenta (YAL-875, EST-34): con «Presupuestos en riesgo» apagado en el
//  iPhone, la web tampoco lo avisa. La otra mitad está en `webapp/test/paridad3-estadisticas-filtros/`.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("El Resumen en la cuenta · lo que viaja")
struct ResumenSyncTests {

    @Test("Las claves son las que ya usaba el teléfono y las que lee la web")
    func keys() {
        #expect(InsightsVisibilityUpload.keys.prefix(7).map(\.rawValue) == [
            AppPreferences.Keys.insightsShowQuickStats, AppPreferences.Keys.insightsShowPendingPayments,
            AppPreferences.Keys.insightsShowSubscriptions, AppPreferences.Keys.insightsShowBudgetsAtRisk,
            AppPreferences.Keys.insightsShowWeekday, AppPreferences.Keys.insightsShowNature,
            AppPreferences.Keys.insightsShowTexts,
        ])
        #expect(InsightsVisibilityUpload.keys.allSatisfy { $0.family == .boolPresence })
    }

    @Test("Apagado viaja como «false», el texto que entiende la web, y otro teléfono lo aplica")
    func wireTextAndMerge() {
        #expect(PrefValueCodec.encode(.bool(false)) == "false")
        #expect(PreferenceMergeLogic.decide(key: .insightsShowBudgetsAtRisk, remote: .bool(false), local: nil)
            == PrefMergeDecision(write: .set(.bool(false)), signal: nil))
        #expect(PreferenceMergeLogic.decide(key: .insightsShowBudgetsAtRisk, remote: nil, local: .bool(false)) == .skip)
    }
}

@MainActor
@Suite("El Resumen en la cuenta · subir lo que solo estaba en el teléfono")
struct ResumenUploadOnceTests {

    private func upload(_ defaults: UserDefaults, canPublish: Bool = true) -> [String: Bool] {
        var published: [String: Bool] = [:]
        InsightsVisibilityUpload.uploadOnce(defaults: defaults, canPublish: canPublish) { published[$0.rawValue] = $1 }
        return published
    }

    @Test("Sube lo que se cambió, una sola vez; lo que nadie tocó no viaja")
    func once() {
        let defaults = makeIsolatedDefaults(prefix: "resumen")
        defaults.set(false, forKey: AppPreferences.Keys.insightsShowBudgetsAtRisk)
        #expect(upload(defaults) == ["insightsShowBudgetsAtRisk": false])
        #expect(upload(defaults).isEmpty)
    }

    @Test("Sin sesión no se pierde: lo intenta en el siguiente arranque")
    func waitsForTheSession() {
        let defaults = makeIsolatedDefaults(prefix: "resumen")
        defaults.set(false, forKey: AppPreferences.Keys.insightsShowTexts)
        #expect(upload(defaults, canPublish: false).isEmpty)
        #expect(upload(defaults) == ["insightsShowTexts": false])
    }

    @Test("Uno que llega de otro aparato no se vuelve a subir, y no deja sin subir los demás")
    func arrivalResolvesOnlyItsKey() {
        let defaults = makeIsolatedDefaults(prefix: "resumen")
        defaults.set(false, forKey: AppPreferences.Keys.insightsShowTexts)
        defaults.set(false, forKey: AppPreferences.Keys.insightsShowNature)
        InsightsVisibilityUpload.note(.insightsShowTexts, defaults: defaults, resolved: true)
        #expect(upload(defaults) == ["insightsShowNature": false])
    }

    @Test("Un cambio que no salió por falta de sesión queda pendiente; otra preferencia no cuenta")
    func unsentChangeStaysPending() {
        let defaults = makeIsolatedDefaults(prefix: "resumen")
        #expect(upload(defaults).isEmpty)
        defaults.set(false, forKey: AppPreferences.Keys.insightsShowNature)
        InsightsVisibilityUpload.note(.insightsShowNature, defaults: defaults, resolved: false)
        InsightsVisibilityUpload.note(.showVariations, defaults: defaults, resolved: true)
        #expect(upload(defaults) == ["insightsShowNature": false])
        #expect(!(defaults.stringArray(forKey: InsightsVisibilityUpload.resolvedKey) ?? []).contains("showVariations"))
    }
}
