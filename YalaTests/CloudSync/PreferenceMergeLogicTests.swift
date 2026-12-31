//
//  PreferenceMergeLogicTests.swift
//  YalaTests / CloudSync
//
//  Goldens ORÁCULO-PRIMERO del merge de prefs (I13). El oráculo es el comportamiento ACTUAL de
//  `PreferenceSyncService.applyRemoteValues()` (rama iKV): estos tests fijan la semántica por familia y
//  garantizan que el refactor a `PreferenceMergeLogic.decide` NO la cambia.
//

import Foundation
import Testing

@testable import Yala

@Suite("PreferenceMergeLogic · I13")
struct PreferenceMergeLogicTests {

    private typealias Decision = PrefMergeDecision

    // MARK: - Familia 1: strings guard no-vacío (12)

    @Test func stringGuard_presentNonEmpty_differs_sets() {
        let d = PreferenceMergeLogic.decide(key: .userName, remote: .string("Ana"), local: .string("Bea"))
        #expect(d == Decision(write: .set(.string("Ana")), signal: nil))
    }

    @Test func stringGuard_localAbsent_sets() {
        let d = PreferenceMergeLogic.decide(key: .userName, remote: .string("Ana"), local: nil)
        #expect(d == Decision(write: .set(.string("Ana")), signal: nil))
    }

    @Test func stringGuard_empty_skips() {
        // Guard no-vacío: remoto "" NUNCA aplica (aunque el local difiera).
        let d = PreferenceMergeLogic.decide(key: .userName, remote: .string(""), local: .string("Bea"))
        #expect(d == .skip)
    }

    @Test func stringGuard_equal_skips() {
        let d = PreferenceMergeLogic.decide(key: .userName, remote: .string("Ana"), local: .string("Ana"))
        #expect(d == .skip)
    }

    @Test func stringGuard_remoteAbsent_skips() {
        let d = PreferenceMergeLogic.decide(key: .userName, remote: nil, local: .string("Bea"))
        #expect(d == .skip)
    }

    @Test func stringGuard_currencyDisplayFormat_emitsFormattingSignal() {
        let d = PreferenceMergeLogic.decide(
            key: .currencyDisplayFormat, remote: .string("symbol"), local: .string("code"))
        #expect(d == Decision(write: .set(.string("symbol")), signal: .formatting))
    }

    @Test func stringGuard_otherKeys_noSignal() {
        // Solo currencyDisplayFormat de la familia string dispara señal.
        for key: PrefSyncKey in [.defaultCurrencyCode, .defaultPeriod, .financialMindset, .insightsTone] {
            let d = PreferenceMergeLogic.decide(key: key, remote: .string("x"), local: nil)
            #expect(d.signal == nil, "\(key) no debe emitir señal")
            #expect(d.write == .set(.string("x")))
        }
    }

    // MARK: - Familia 2: Panel (8) — vacío es válido

    @Test func panel_emptyRemote_localAbsent_setsEmpty() {
        // "" es estado válido: se escribe aunque el local esté ausente (nil != "").
        let d = PreferenceMergeLogic.decide(key: .panelTendenciasHidden, remote: .string(""), local: nil)
        #expect(d == Decision(write: .set(.string("")), signal: nil))
    }

    @Test func panel_emptyRemote_equalEmptyLocal_skips() {
        let d = PreferenceMergeLogic.decide(
            key: .panelTendenciasHidden, remote: .string(""), local: .string(""))
        #expect(d == .skip)
    }

    @Test func panel_presentDiffers_sets() {
        let d = PreferenceMergeLogic.decide(
            key: .panelSectionsOrder, remote: .string("a,b,c"), local: .string("a,b"))
        #expect(d == Decision(write: .set(.string("a,b,c")), signal: nil))
    }

    @Test func panel_remoteAbsent_skips() {
        let d = PreferenceMergeLogic.decide(key: .panelSectionsOrder, remote: nil, local: .string("a,b"))
        #expect(d == .skip)
    }

    @Test func panel_allEightKeys_emptyValid() {
        let panelKeys: [PrefSyncKey] = [
            .panelTendenciasOrder, .panelTendenciasHidden, .panelDistribucionOrder,
            .panelDistribucionHidden, .panelPlanificacionOrder, .panelPlanificacionHidden,
            .panelSectionsHidden, .panelSectionsOrder,
        ]
        for key in panelKeys {
            #expect(key.family == .panelPresenceEmptyValid, "\(key) debe ser familia Panel")
            let d = PreferenceMergeLogic.decide(key: key, remote: .string(""), local: nil)
            #expect(d.write == .set(.string("")), "\(key): '' válido")
        }
    }

    // MARK: - Familia 3: bools por presencia (9) — set INCONDICIONAL

    @Test func bool_present_setsUnconditionally_evenIfEqual() {
        // Oráculo: hoy NO hay diff-check para bools → set aunque el valor coincida.
        let d = PreferenceMergeLogic.decide(key: .colorfulIcons, remote: .bool(true), local: .bool(true))
        #expect(d == Decision(write: .set(.bool(true)), signal: nil))
    }

    @Test func bool_present_localAbsent_sets() {
        let d = PreferenceMergeLogic.decide(key: .budgetAlertsEnabled, remote: .bool(false), local: nil)
        #expect(d == Decision(write: .set(.bool(false)), signal: nil))
    }

    @Test func bool_remoteAbsent_skips() {
        let d = PreferenceMergeLogic.decide(key: .colorfulIcons, remote: nil, local: .bool(true))
        #expect(d == .skip)
    }

    // MARK: - Familia 4: ints por presencia (3)

    @Test func int_present_differs_sets() {
        let d = PreferenceMergeLogic.decide(key: .averageLineMode, remote: .int(2), local: .int(1))
        #expect(d == Decision(write: .set(.int(2)), signal: nil))
    }

    @Test func int_equal_skips() {
        let d = PreferenceMergeLogic.decide(key: .averageLineMode, remote: .int(2), local: .int(2))
        #expect(d == .skip)
    }

    @Test func int_localAbsentTreatedAsZero() {
        // El caller pasa `.int(0)` para una key ausente (paridad con UserDefaults.integer).
        let d = PreferenceMergeLogic.decide(key: .averageLineMode, remote: .int(0), local: .int(0))
        #expect(d == .skip)  // 0 == 0 → no aplica
        let d2 = PreferenceMergeLogic.decide(key: .averageLineMode, remote: .int(3), local: .int(0))
        #expect(d2.write == .set(.int(3)))
    }

    @Test func int_decimalPlaces_emitsFormattingSignal() {
        let d = PreferenceMergeLogic.decide(key: .decimalPlaces, remote: .int(0), local: .int(2))
        #expect(d == Decision(write: .set(.int(0)), signal: .formatting))
    }

    @Test func int_firstWeekday_emitsWeekdaySignal() {
        let d = PreferenceMergeLogic.decide(key: .firstWeekday, remote: .int(2), local: .int(1))
        #expect(d == Decision(write: .set(.int(2)), signal: .weekday))
    }

    @Test func int_remoteAbsent_skips() {
        let d = PreferenceMergeLogic.decide(key: .decimalPlaces, remote: nil, local: .int(2))
        #expect(d == .skip)
    }

    // MARK: - appLanguageOverride: suite + remove-on-empty + señal language

    @Test func appLanguage_setValue_differs_setsAndSignalsLanguage() {
        let d = PreferenceMergeLogic.decide(
            key: .appLanguageOverride, remote: .string("es-419"), local: nil)
        #expect(d == Decision(write: .set(.string("es-419")), signal: .language))
    }

    @Test func appLanguage_emptyRemote_removesAndSignals() {
        // Vacío = quitar el override. current="es" → remove.
        let d = PreferenceMergeLogic.decide(
            key: .appLanguageOverride, remote: .string(""), local: .string("es-419"))
        #expect(d == Decision(write: .remove, signal: .language))
    }

    @Test func appLanguage_equal_skips() {
        let d = PreferenceMergeLogic.decide(
            key: .appLanguageOverride, remote: .string("es-419"), local: .string("es-419"))
        #expect(d == .skip)
    }

    @Test func appLanguage_bothEmpty_skips() {
        let d = PreferenceMergeLogic.decide(
            key: .appLanguageOverride, remote: .string(""), local: .string(""))
        #expect(d == .skip)
    }

    @Test func appLanguage_remoteAbsent_skips() {
        let d = PreferenceMergeLogic.decide(
            key: .appLanguageOverride, remote: nil, local: .string("es-419"))
        #expect(d == .skip)
    }

    // MARK: - Taxonomía completa (guardas de conteo/kind)

    @Test func taxonomy_38Keys() {
        // 38 hasta D1; +1 = usageFocus (retención «Seguir con mis grupos», familia .stringGuardNonEmpty);
        // −2 en C1 = las dos del consent de GRUPOS, que SALIERON del enum. No fue limpieza: su destino lo
        // decidía el `behavior` del instante de escritura y con `.icloud` —el default del parque— acababan
        // en el iCloud KV del Apple ID sin llegar nunca a Yala. Ahora el registro vive en la cuenta
        // (`groups_consents`) y la copia local es un snapshot sellado (`GroupsConsentState`).
        // +1 el 2026-09-07 = groupSettlementRemindersEnabled (nudge de deuda parada, .boolPresence).
        // −2 el 2026-09-13 = las dos del modelo viejo de sesiones. No fue limpieza tampoco: describían
        // el DISPOSITIVO y no a la persona, y viajar por este canal era el mecanismo por el que un móvil
        // le recortaba la shell a otro del mismo Apple ID.
        // +1 el 2026-11-05 = timeZoneIdentifier (la zona del teléfono para el conector de Claude, .stringGuardNonEmpty).
        // +1 el 2026-11-16 = panelMoneyAccountOverrides (qué cuentas suman en «Tu dinero hoy», .panelPresenceEmptyValid).
        // +1 el 2026-11-16 = accountCardDesigns (el diseño de la tarjeta de cada cuenta, .panelPresenceEmptyValid).
        // +1 el 2026-11-18 = userProfileStyle (la personalización del perfil, .panelPresenceEmptyValid).
        // +1 el 2026-11-19 = cashFlowFutureExcludedFixed («Considerar a futuro» del flujo de caja, .panelPresenceEmptyValid).
        // +3 el 2026-12-30 = las de «Mi mes» (YAL-858): el día (.intPresence), el predeterminado (.panelPresenceEmptyValid) y
        // Presupuestos (.boolPresence).
        // +1 el 2026-12-30 = tagsSortOrderNames (el orden de las etiquetas, .stringGuardNonEmpty; YAL-871).
        // +1 el 2026-12-30 = bandejaSugeridosIA («Sugerido por Yala IA» en la Bandeja, .panelPresenceEmptyValid).
        // +7 el 2026-12-30 = los `insightsShow…` (qué enseña el Resumen, .boolPresence; YAL-875).
        // +1 el 2026-12-30 = mainFigure (la cifra que se ve en grande, .stringGuardNonEmpty; YAL-881).
        // +6 el 2026-12-31 = los cuatro de la mascota y `showWidgetHints` (.boolPresence) y `temaDeLaApp`, que solo lee la web
        // (.stringGuardNonEmpty; YAL-883).
        // +7 el 2026-12-31 = los ajustes de avisos: seis interruptores (.boolPresence) y las horas de silencio
        // (.stringGuardNonEmpty; YAL-884).
        #expect(PrefSyncKey.allCases.count == 67)
        // Y no pueden volver por la puerta de atrás: el canal de prefs no debe transportar este consent.
        #expect(!PrefSyncKey.allCases.contains { $0.rawValue.hasPrefix("groupsConsent") })
    }

    // MARK: - Zona horaria del teléfono

    @Test func timeZone_isAStringThatNeverClearsTheRemote() {
        #expect(PrefSyncKey.timeZoneIdentifier.rawValue == "timeZoneIdentifier")
        #expect(PrefSyncKey.timeZoneIdentifier.family == .stringGuardNonEmpty)
        #expect(PrefSyncKey.timeZoneIdentifier.signal == nil)
        // Una zona vacía de otro teléfono no borra la local.
        #expect(PreferenceMergeLogic.decide(key: .timeZoneIdentifier, remote: .string(""), local: .string("Europe/Madrid")) == .skip)
    }

    @Test func timeZoneReport_firstTime_uploads() {
        #expect(DeviceTimeZoneReport.valueToReport(current: "America/Lima", stored: nil, lastReport: nil, owner: "u1") == "America/Lima")
    }

    @Test func timeZoneReport_unchangedAndAlreadyUploaded_doesNothing() {
        let marker = DeviceTimeZoneReport.marker(owner: "u1", identifier: "America/Lima")
        #expect(DeviceTimeZoneReport.valueToReport(current: "America/Lima", stored: "America/Lima", lastReport: marker, owner: "u1") == nil)
    }

    @Test func timeZoneReport_phoneChangedZone_uploads() {
        let marker = DeviceTimeZoneReport.marker(owner: "u1", identifier: "America/Lima")
        #expect(DeviceTimeZoneReport.valueToReport(current: "Europe/Madrid", stored: "America/Lima", lastReport: marker, owner: "u1") == "Europe/Madrid")
    }

    @Test func timeZoneReport_anotherPhonesZoneArrived_thePhoneInUseTakesItBack() {
        let marker = DeviceTimeZoneReport.marker(owner: "u1", identifier: "America/Lima")
        #expect(DeviceTimeZoneReport.valueToReport(current: "America/Lima", stored: "Europe/Madrid", lastReport: marker, owner: "u1") == "America/Lima")
    }

    @Test func timeZoneReport_sameZoneButNewDestination_uploads() {
        // Subida al iCloud KV y luego se activó la nube (u otra cuenta): esa cuenta aún no la tiene.
        let marker = DeviceTimeZoneReport.marker(owner: "icloud", identifier: "America/Lima")
        #expect(DeviceTimeZoneReport.valueToReport(current: "America/Lima", stored: "America/Lima", lastReport: marker, owner: "u1") == "America/Lima")
    }

    @Test func timeZoneReport_emptyIdentifier_neverUploads() {
        #expect(DeviceTimeZoneReport.valueToReport(current: "", stored: nil, lastReport: nil, owner: "u1") == nil)
    }

    @Test func taxonomy_kindMatchesFamily() {
        for key in PrefSyncKey.allCases {
            switch key.family {
            case .stringGuardNonEmpty, .panelPresenceEmptyValid, .appLanguageOverride:
                #expect(key.kind == .string, "\(key) debe ser .string")
            case .boolPresence:
                #expect(key.kind == .bool, "\(key) debe ser .bool")
            case .intPresence:
                #expect(key.kind == .int, "\(key) debe ser .int")
            }
        }
    }

    @Test func taxonomy_signalsExact() {
        #expect(PrefSyncKey.currencyDisplayFormat.signal == .formatting)
        #expect(PrefSyncKey.decimalPlaces.signal == .formatting)
        #expect(PrefSyncKey.firstWeekday.signal == .weekday)
        #expect(PrefSyncKey.appLanguageOverride.signal == .language)
        #expect(PrefSyncKey.userName.signal == nil)
        #expect(PrefSyncKey.colorfulIcons.signal == nil)
    }
}
