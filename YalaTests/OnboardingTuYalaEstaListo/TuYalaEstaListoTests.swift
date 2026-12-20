//
//  TuYalaEstaListoTests.swift
//  YalaTests
//
//  «Tu Yala está listo» al final de Primeros pasos (card YAL-639): lo que cuenta la tarjeta de lo configurado, la
//  vuelta a la hoja de siempre cuando no hizo nada, «Hoy pagas S/ 0.00» con el formato del precio de la tienda, la
//  línea de tiempo en orden de calendario y los textos en su tabla en los 16 idiomas.
//

import Foundation
import Testing
@testable import Yala

private typealias Logic = TuYalaEstaListoLogic

// MARK: - Lo que configuró

@Suite("Tu Yala está listo · lo configurado y el respaldo")
struct TuYalaEstaListoResumenTests {

    @Test("sin pasos hechos ni nada probado, la hoja vuelve a la de siempre")
    func nothingDone_fallsBack() {
        let items = Logic.items(completedSteps: [], triedMethods: [])
        #expect(items.isEmpty)
        #expect(!Logic.showsReady(items))
    }

    @Test("probar a mano no cuenta como una manera de Pro")
    func manualOnly_fallsBack() {
        #expect(Logic.items(completedSteps: [], triedMethods: [.manual]).isEmpty)
    }

    @Test("tras el paso 2: la cuenta, registrar y lo que probó, en ese orden")
    func afterStepTwo() {
        let items = Logic.items(completedSteps: [.firstExpense, .firstAccount], triedMethods: [.ai, .voice])
        #expect(items == [.account, .records, .voice, .ai])
        #expect(Logic.showsReady(items))
    }

    @Test("los siete pasos hechos salen en el orden del mazo")
    func allSteps_inDeckOrder() {
        let items = Logic.items(completedSteps: Set(SetupStepID.deck), triedMethods: [])
        #expect(items == [.account, .records, .budget, .payments, .group, .whereMoneyGoes, .homeScreen])
        #expect(items.compactMap(\.step) == SetupStepID.deck)
    }

    @Test("las prácticas de voz y foto (que no son pasos del mazo) no cuentan como pasos")
    func practiceSteps_dontCount() {
        #expect(Logic.items(completedSteps: [.tryVoiceInput, .tryImageInput], triedMethods: []).isEmpty)
    }

    @Test("con solo una manera probada ya cuenta: la tarjeta la nombra")
    func onlyTriedMethod() {
        #expect(Logic.items(completedSteps: [], triedMethods: [.photo]) == [.photo])
    }

    @Test("la fila de ejemplo usa la manera probada primero; sin ninguna, la voz")
    func demoMethod() {
        #expect(Logic.demoMethod([]) == .voice)
        #expect(Logic.demoMethod([.manual]) == .voice)
        #expect(Logic.demoMethod([.ai, .photo]) == .photo)
        #expect(Logic.demoMethod([.ai]) == .ai)
    }
}

// MARK: - Hoy pagas

@Suite("Tu Yala está listo · «Hoy pagas S/ 0.00»")
struct TuYalaEstaListoHoyPagasTests {

    @Test("el cero lleva el formato del precio de la tienda", arguments: [
        ("S/ 99.90", "S/ 0.00"),
        ("$29.99", "$0.00"),
        ("29,99 €", "0,00 €"),
        ("US$ 4.99", "US$ 0.00"),
        ("¥1,200", "¥0"),
        ("$1.200", "$0"),
        ("R$ 9,9", "R$ 0,0"),
        ("CHF 12", "CHF 0"),
    ])
    func zeroLikeThePrice(price: String, zero: String) {
        #expect(Logic.zeroAmount(like: price) == zero)
    }

    @Test("un precio sin cifras no da cero")
    func noDigits() {
        #expect(Logic.zeroAmount(like: "Gratis") == nil)
    }

    @Test("solo con prueba y fecha de cobro")
    func onlyWithTrial() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(Logic.showsTodayCard(trialDays: 30, firstChargeDate: date))
        #expect(!Logic.showsTodayCard(trialDays: nil, firstChargeDate: date))
        #expect(!Logic.showsTodayCard(trialDays: 30, firstChargeDate: nil))
    }

    @Test("los textos de «Hoy pagas» en es-419")
    func spanishTexts() throws {
        let table = try TuYalaTabla.table("es-419")
        #expect(table["tuYalaListo.today.pay"] == "Hoy pagas")
        #expect(table["tuYalaListo.title"] == "Tu Yala está listo")
        let yearly = try #require(table["tuYalaListo.today.chargeYearly"])
        #expect(String(format: yearly, "20 de enero", "S/ 99.90") == "El 20 de enero pagas S/ 99.90 al año")
        let reminder = try #require(table["tuYalaListo.today.reminder"])
        #expect(String(format: reminder, SetupCompleteTrialOfferLogic.reminderDaysBeforeCharge)
                == "Te avisamos 2 días antes")
    }
}

// MARK: - Línea de tiempo

@Suite("Tu Yala está listo · línea de tiempo en orden de calendario")
struct TuYalaEstaListoLineaDeTiempoTests {

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }

    private static let now = Date(timeIntervalSince1970: 1_797_800_000) // 20-dic-2026
    private static var charge: Date { calendar.date(byAdding: .month, value: 1, to: now) ?? now }

    @Test("con permiso de avisos: hoy, el aviso y el cobro, en orden")
    func withReminder() throws {
        let steps = Logic.timeline(chargeDate: Self.charge, canRemind: true, now: Self.now, calendar: Self.calendar)
        #expect(steps.count == 3)
        #expect(steps.first == .today)
        #expect(steps.last == .charge(Self.charge))
        guard case .reminder(let reminder) = steps[1] else {
            Issue.record("El segundo punto no es el aviso: \(steps)")
            return
        }
        #expect(reminder > Self.now)
        #expect(reminder < Self.charge)
        #expect(Logic.promisesReminder(chargeDate: Self.charge, canRemind: true, now: Self.now,
                                       calendar: Self.calendar))
    }

    @Test("sin permiso de avisos no se promete el aviso")
    func withoutPermission() {
        let steps = Logic.timeline(chargeDate: Self.charge, canRemind: false, now: Self.now, calendar: Self.calendar)
        #expect(steps == [.today, .charge(Self.charge)])
        #expect(!Logic.promisesReminder(chargeDate: Self.charge, canRemind: false, now: Self.now,
                                        calendar: Self.calendar))
    }

    @Test("un aviso que ya pasó (Sandbox) no se promete")
    func reminderInThePast() {
        let soon = Self.now.addingTimeInterval(3600)
        let steps = Logic.timeline(chargeDate: soon, canRemind: true, now: Self.now, calendar: Self.calendar)
        #expect(steps == [.today, .charge(soon)])
    }
}

// MARK: - Textos y cableado

enum TuYalaTabla {
    static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // OnboardingTuYalaEstaListo/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz del repo
    }

    static let locales = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl",
                          "pt", "pt-BR", "pt-PT", "zh-Hans"]

    static func table(_ locale: String) throws -> [String: String] {
        let url = repoRoot.appendingPathComponent("Yala/Resources/\(locale).lproj/TuYalaEstaListo.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String], "\(locale) sin tabla")
    }

    static func code(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    static func specifiers(_ text: String) -> [String] {
        text.matches(of: /%(\d\$)?[@d]/).map { String($0.output.0) }.sorted()
    }
}

@Suite("Tu Yala está listo · textos en su tabla y cableado de la hoja")
struct TuYalaEstaListoTextosTests {

    @Test("las mismas claves y formatos que es-419, en su tabla y no en Localizable", arguments: TuYalaTabla.locales)
    func everyLocaleMatchesTheBase(locale: String) throws {
        let base = try TuYalaTabla.table("es-419")
        let table = try TuYalaTabla.table(locale)
        #expect(Set(table.keys) == Set(base.keys), "\(locale): claves distintas")
        for (key, value) in base {
            let translated = try #require(table[key], "\(locale): falta \(key)")
            #expect(!translated.isEmpty)
            #expect(TuYalaTabla.specifiers(translated) == TuYalaTabla.specifiers(value),
                    "\(locale): \(key) cambia los formatos")
        }
        let localizable = try String(
            contentsOf: TuYalaTabla.repoRoot.appendingPathComponent("Yala/Resources/\(locale).lproj/Localizable.strings"),
            encoding: .utf8)
        #expect(!localizable.contains("tuYalaListo."), "\(locale): textos nuevos en Localizable")
    }

    @Test("cada cosa configurada y cada manera de la fila de ejemplo tienen su texto")
    func everyItemHasItsText() throws {
        let base = try TuYalaTabla.table("es-419")
        for item in Logic.Item.allCases {
            #expect(base["tuYalaListo.item.\(item.rawValue)"] != nil, "falta el texto de \(item)")
        }
        for method in RecordTutorialLogic.Method.allCases where method.isCourtesyTrial {
            for part in ["input", "record", "category", "via"] {
                #expect(base["tuYalaListo.demo.\(method.rawValue).\(part)"] != nil, "falta demo.\(method).\(part)")
            }
        }
    }

    @Test("la hoja: «Tu Yala está listo» con respaldo, «Hoy pagas» junto al botón y la línea de tiempo nueva")
    func sheetWiring() throws {
        let sheet = try TuYalaTabla.code("Yala/App/Views/Subscription/SetupCompleteTrialOfferSheet.swift")
        #expect(sheet.contains("if TuYalaEstaListoLogic.showsReady(items) {"))
        #expect(sheet.contains("TuYalaListoCard(items: items)"))
        #expect(sheet.contains("TuYalaDemoProCard(method: TuYalaEstaListoLogic.demoMethod(triedMethods))"))
        #expect(sheet.contains("OfertaProBeneficiosCard { showsAllBenefits = true }"), "El respaldo, la de siempre.")
        #expect(sheet.contains("TuYalaHoyPagasCard(offer: selectedOffer, canRemind: canRemind)"))
        #expect(sheet.contains("TuYalaCalendarTimeline(offer: selectedOffer, chargeDate: charge, canRemind: canRemind)"))
        #expect(!sheet.contains("SetupOfferTimeline("), "La línea de una sola fila salió.")
        // «Hoy pagas» va en la barra de abajo, fuera de `bottomButton` (que es un botón por estado).
        let bar = try #require(sheet.range(of: ".safeAreaBar(edge: .bottom"))
        let today = try #require(sheet.range(of: "TuYalaHoyPagasCard("))
        let button = try #require(sheet.range(of: "private var bottomButton: some View {"))
        #expect(bar.lowerBound < today.lowerBound && today.lowerBound < button.lowerBound)
    }

    @Test("la mascota se usa sin tocarla y respeta «Reducir movimiento»")
    func mascotAndReduceMotion() throws {
        let pieces = try TuYalaTabla.code("Yala/App/Views/Subscription/TuYalaEstaListo/TuYalaEstaListoPiezas.swift")
        #expect(pieces.contains("MascotaProFuncion()"))
        #expect(pieces.contains("guard !reduceMotion, !recorded else { return }"))
        #expect(pieces.contains("reduceMotion ? nil : DS.Animation.appear"))
        #expect(!pieces.contains("try?"))
    }
}
