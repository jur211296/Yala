//
//  CifraGrandeTests.swift
//  YalaTests
//
//  La cifra grande se elige una vez y vale en toda la app (opción C de Jürgen, 27-dic-2026, YAL-24): de fábrica «Tu saldo
//  hoy», la misma cifra en el Panel y en Estadísticas, con el rótulo y la marca «≈» de la que se ve.
//
//  El fixture de los saldos lleva siempre una tarjeta de crédito: sin ella «Tu saldo hoy» y «Tu dinero hoy» coinciden, y
//  una pantalla que enseñara la otra pasaría.
//

import Foundation
import SwiftData
import Testing
import UIKit

@testable import Yala

// MARK: - La preferencia

@MainActor
@Suite("Cifra grande · la elección se guarda")
struct CifraGrandeStoreTests {

    @Test("De fábrica, «Tu saldo hoy»")
    func factoryDefault_isTheBalance() {
        #expect(CifraGrande.deFabrica == .saldo)
        #expect(CifraGrandeStore(defaults: makeIsolatedDefaults(prefix: "cifraGrande")).elegida == .saldo)
    }

    @Test("Lo elegido sigue al reabrir", arguments: CifraGrande.allCases)
    func choice_survivesRelaunch(_ cifra: CifraGrande) {
        let defaults = makeIsolatedDefaults(prefix: "cifraGrande")
        CifraGrandeStore(defaults: defaults).elegir(cifra)
        #expect(CifraGrandeStore(defaults: defaults).elegida == cifra)
    }

    @Test("Un valor que esta versión no conoce vuelve al de fábrica")
    func unknownValue_fallsBack() {
        let defaults = makeIsolatedDefaults(prefix: "cifraGrande")
        defaults.set("patrimonio", forKey: CifraGrandeStore.Keys.elegida)
        #expect(CifraGrandeStore(defaults: defaults).elegida == .saldo)
    }

    @Test("En el menú, tocar otra la elige y tocar la elegida no la quita")
    func menuToggle_alwaysLeavesOneChosen() {
        let store = CifraGrandeStore(defaults: makeIsolatedDefaults(prefix: "cifraGrande"))
        store[esElegida: .queda] = true
        #expect(store.elegida == .queda && store[esElegida: .queda] && !store[esElegida: .saldo])
        store[esElegida: .queda] = false
        #expect(store.elegida == .queda, "Sin ninguna elegida, el hero no sabría qué enseñar.")
    }

    @Test("«Vaciar datos» la devuelve a la de fábrica, también con la app abierta")
    func wipe_restoresTheFactoryFigure() {
        let defaults = makeIsolatedDefaults(prefix: "cifraGrande")
        let store = CifraGrandeStore(defaults: defaults)
        store.elegir(.dinero)
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(defaults.object(forKey: CifraGrandeStore.Keys.elegida) == nil)
        store.reloadFromDisk()
        #expect(store.elegida == .saldo)
    }
}

// MARK: - Qué importe y qué marca

@MainActor
@Suite("Cifra grande · importe y marca")
struct CifraGrandeFiguraTests {

    private let saldo = CifraGrandeFigura(value: 850, isEstimate: true)
    private let dinero = CifraGrandeFigura(value: 1_150, isEstimate: false)
    private var periodo: PanelHeroPeriodData {
        var data = PanelHeroPeriodData(income: 2_500, expense: 1_800)
        data.amountsAreApproximate = true
        return data
    }

    @Test("El Panel enseña la elegida, con su propia marca «≈»")
    func panel_showsTheChosenFigureWithItsOwnMark() {
        func panel(_ cifra: CifraGrande) -> CifraGrandeFigura {
            CifraGrandeLogic.panel(cifra, saldo: saldo, dinero: dinero, periodo: periodo)
        }
        #expect(panel(.saldo) == saldo)
        #expect(panel(.dinero) == dinero)
        #expect(panel(.queda) == CifraGrandeFigura(value: 700, isEstimate: true))
    }

    @Test("Sin cuentas fuera del dinero, dinero y saldo son el mismo importe")
    func moneyWithoutExcludedAccounts_isTheBalance() {
        #expect(CifraGrandeLogic.panel(.dinero, saldo: saldo, dinero: nil, periodo: periodo) == saldo)
    }

    @Test("La línea chica enseña el saldo cuando no está en grande, y no repite el mismo importe")
    func smallLine_neverRepeatsTheBigFigure() {
        #expect(!CifraGrandeLogic.panelRepiteSaldoDebajo(.saldo, dineroEsOtroImporte: true))
        #expect(CifraGrandeLogic.panelRepiteSaldoDebajo(.dinero, dineroEsOtroImporte: true))
        #expect(!CifraGrandeLogic.panelRepiteSaldoDebajo(.dinero, dineroEsOtroImporte: false))
        #expect(CifraGrandeLogic.panelRepiteSaldoDebajo(.queda, dineroEsOtroImporte: false))
    }

    @Test("«Te queda» lleva la marca del neto, no la de sus dos lados")
    func left_usesTheMarkOfTheNet() {
        let dudoso = StatsHeroFlow(income: 10_000, expense: 9_990, netIsApproximate: true)
        #expect(CifraGrandeLogic.queda(income: dudoso.income, expense: dudoso.expense, isEstimate: dudoso.netIsApproximate)
                == CifraGrandeFigura(value: 10, isEstimate: true))
    }

    @Test("Entró lo mismo que salió: el residuo decimal no dice «Te pasaste por»")
    func floatingResidue_isZero() {
        let gastos = 50.10 + 50.20
        #expect(100.30 - gastos < 0, "control: la resta deja un residuo negativo")
        let figura = CifraGrandeLogic.queda(income: 100.30, expense: gastos, isEstimate: false)
        #expect(figura.value == 0)
        #expect(CifraGrandeLogic.queda(income: 100, expense: 100.01, isEstimate: false).value < 0)
    }

    @Test("Negativo: se pinta sin signo, porque el rótulo ya dice «Te pasaste por»; un saldo negativo conserva el suyo")
    func negativeLeft_losesTheSign_balanceKeepsIt() {
        let menos = CifraGrandeFigura(value: -320, isEstimate: true)
        #expect(CifraGrandeLogic.pintada(.queda, menos) == CifraGrandeFigura(value: 320, isEstimate: true))
        #expect(CifraGrandeLogic.pintada(.saldo, menos) == menos)
        #expect(CifraGrandeLogic.pintada(.dinero, menos) == menos)
    }
}

// MARK: - Qué rótulo

@MainActor
@Suite("Cifra grande · rótulo")
struct CifraGrandeRotuloTests {

    @Test("Con un período cerrado, Estadísticas dice «al cierre»; el Panel sigue en «hoy»")
    func closedPeriod_saysAtClose_onlyInStatistics() {
        func nombre(_ cifra: CifraGrande, enElPanel: Bool) -> String {
            CifraGrandeLogic.nombre(cifra, period: .lastMonth, isClosed: true, enElPanel: enElPanel)
        }
        #expect(nombre(.saldo, enElPanel: false) == CifraGrandeText.balanceAtClose)
        #expect(nombre(.dinero, enElPanel: false) == HeroEstadisticasText.moneyAtClose)
        #expect(nombre(.saldo, enElPanel: true) == L10n.Panel.Hero.haveToday)
        #expect(nombre(.dinero, enElPanel: true) == L10n.SaldoPanel.moneyToday)
    }

    @Test("Abierto, las dos dicen «hoy»")
    func openPeriod_saysToday() {
        #expect(CifraGrandeLogic.nombre(.saldo, period: .thisMonth, isClosed: false) == L10n.Panel.Hero.haveToday)
        #expect(CifraGrandeLogic.nombre(.dinero, period: .thisMonth, isClosed: false) == L10n.SaldoPanel.moneyToday)
    }

    @Test("«Te queda» nombra su período, y en pasado si terminó")
    func left_namesItsPeriod() {
        func nombre(_ period: DetailPeriod, isClosed: Bool = false) -> String {
            CifraGrandeLogic.nombre(.queda, period: period, isClosed: isClosed)
        }
        #expect(nombre(.thisWeek) == CifraGrandeText.leftThisWeek)
        #expect(nombre(.thisMonth) == CifraGrandeText.leftThisMonth)
        #expect(nombre(.thisYear) == CifraGrandeText.leftThisYear)
        #expect(nombre(.lastMonth, isClosed: true) == CifraGrandeText.leftLastMonth)
        #expect(nombre(.lastYear, isClosed: true) == CifraGrandeText.leftLastYear)
        #expect(nombre(.custom) == CifraGrandeText.left)
        #expect(nombre(.custom, isClosed: true) == CifraGrandeText.leftPast)
    }

    @Test("Solo «Te queda» en negativo dice «Te pasaste por», el texto de la nota de salud")
    func negativeLeft_usesTheHealthNoteText() {
        let over = L10n.SaludFinancieraDetalle.tePasastePor
        func rotulo(_ cifra: CifraGrande, _ valor: Double) -> String {
            CifraGrandeLogic.rotulo(cifra, valor: valor, period: .thisMonth, isClosed: false)
        }
        #expect(rotulo(.queda, -1) == over)
        #expect(rotulo(.queda, 0) == CifraGrandeText.leftThisMonth)
        #expect(rotulo(.saldo, -1) == L10n.Panel.Hero.haveToday)
        #expect(rotulo(.dinero, -1) == L10n.SaldoPanel.moneyToday)
    }

    @Test("El ejemplo del «?» cuadra con cada cifra", arguments: CifraGrande.allCases)
    func infoExample_addsUp(_ cifra: CifraGrande) throws {
        let rows = HeroClaroLogic.example(for: cifra)
        let result = try #require(rows.last)
        #expect(result.isResult)
        #expect(result.value == rows.dropLast().map(\.value).reduce(0, +))
    }
}

// MARK: - La misma cifra en el Panel y en Estadísticas

@MainActor
@Suite("Cifra grande · la misma en el Panel y en Estadísticas", .serialized)
struct CifraGrandeMismaCifraTests {

    /// Fecha fija en el pasado: el corte de «hoy» del Panel, que no se puede inyectar, la cuenta siempre.
    private static let day: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar.date(from: DateComponents(year: 2025, month: 6, day: 15, hour: 12)) ?? .distantPast
    }()

    private func account(_ name: String, _ type: AccountType) -> Account {
        Account(name: name, currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                type: type.rawValue, excludeFromStatistics: false)
    }

    private func movement(_ amount: Double, _ account: Account) -> TransactionItem {
        TransactionItem(date: Self.day, amount: amount, currencyCode: "PEN", note: "", account: account, tags: [],
                        amountInPreferredCurrency: amount, preferredCurrencyCode: "PEN")
    }

    private func stats(_ cifra: CifraGrande, _ accounts: [Account], _ movements: [TransactionItem], preferencia: String) -> Double {
        let session = SessionState.shared
        return StatsMoneyTodayLogic.figure(
            accounts: accounts, transactions: movements, currencyCode: "PEN", includeGroups: true,
            selectedAccountIDs: session.selectedAccountIDs, excludedAccountIDs: session.excludedAccountIDs,
            overrides: CifraGrandeLogic.cuentasQueSuman(cifra, preferencia: preferencia, cuentas: accounts.map(\.shortcutID)),
            asOf: .now, converter: MockCurrencyConverter()
        ).value
    }

    private func withoutAccountFilter(_ body: () throws -> Void) rethrows {
        let session = SessionState.shared
        let saved = (session.selectedAccountIDs, session.excludedAccountIDs)
        session.selectedAccountIDs = []
        session.excludedAccountIDs = []
        defer {
            session.selectedAccountIDs = saved.0
            session.excludedAccountIDs = saved.1
        }
        try body()
    }

    @Test("«Tu saldo hoy» de Estadísticas es el saldo grande del Panel, con la tarjeta dentro")
    func balance_matchesThePanel() {
        let savings = account("Ahorros", .savings)
        let card = account("Visa", .creditCard)
        let accounts = [savings, card]
        let movements = [movement(1_150, savings), movement(-300, card)]
        withoutAccountFilter {
            let panel = PanelViewModel().displayedBalanceInDefaultCurrency(
                accounts: accounts, transactions: movements, defaultCurrencyCode: "PEN")
            let shown = stats(.saldo, accounts, movements, preferencia: "")
            #expect(shown == 850, "Dejó la tarjeta fuera: es «Tu dinero hoy».")
            #expect(shown == (panel.convertedTotal as NSDecimalNumber).doubleValue)
        }
    }

    @Test("Las cuentas que la persona apagó en «Tu dinero hoy» no le quitan nada al saldo")
    func balance_ignoresTheMoneyPreference() {
        let savings = account("Ahorros", .savings)
        let cash = account("Efectivo", .cash)
        let card = account("Visa", .creditCard)
        let accounts = [savings, cash, card]
        let movements = [movement(1_000, savings), movement(150, cash), movement(-300, card)]
        let preferencia = PanelMoneyScopeLogic.encode([cash.shortcutID: false])
        withoutAccountFilter {
            #expect(stats(.saldo, accounts, movements, preferencia: preferencia) == 850)
            #expect(stats(.dinero, accounts, movements, preferencia: preferencia) == 1_000)
        }
    }
}

// MARK: - «Te queda» aproximado en Registros

@MainActor
@Suite("Cifra grande · la marca de «Te queda» en Registros", .serialized)
struct CifraGrandeRegistrosMarcaTests {

    /// Dos lados grandes con una duda pequeña cada uno (por debajo del umbral de su lado) y un neto diminuto: ninguna
    /// flecha lleva «≈», pero «Te queda» sí. Con la marca hecha de los dos lados, este caso saldría sin ella.
    @Test("Con un neto pequeño lleva «≈» aunque ninguna de sus flechas la lleve")
    func smallNet_isMarked_evenIfNeitherSideIs() throws {
        let session = SessionState.shared
        let saved = (session.selectedPeriod, session.isExpensesOnlyMode, session.globalFilters, session.selectedBudgetID)
        session.isExpensesOnlyMode = false
        session.clearFilters()
        session.selectedPeriod = .allTime
        defer {
            session.isExpensesOnlyMode = saved.1
            session.globalFilters = saved.2
            session.selectedBudgetID = saved.3
            session.selectedPeriod = saved.0
        }
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "Diaria", currencyCode: "PEN")
        let expense = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let income = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        let day = Date(timeIntervalSince1970: 1_750_000_000)
        func add(_ amount: Double, _ category: YalaCategory, provisional: Bool) -> TransactionItem {
            let tx = TransactionItem(date: day, amount: amount, currencyCode: "PEN", note: "", category: category,
                                     account: account, tags: [], amountInPreferredCurrency: amount)
            tx.preferredCurrencyCode = "PEN"
            tx.isExchangeRateProvisional = provisional
            context.insert(tx)
            return tx
        }
        let movements = [
            add(9_700, income, provisional: false), add(300, income, provisional: true),
            add(-9_690, expense, provisional: false), add(-300, expense, provisional: true),
        ]
        try context.save()

        let viewModel = RecordsViewModel()
        viewModel.applyFilters(transactions: movements, accounts: [account], categories: [], tags: [], context: context,
                               currencyCode: "PEN")
        let summary = viewModel.recordsSummary
        #expect(!summary.incomeIsApproximate && !summary.expenseIsApproximate, "El escenario pide dos lados sin marca.")
        let queda = CifraGrandeLogic.queda(
            income: summary.income, expense: summary.expense, isEstimate: summary.balanceIsApproximate)
        #expect(queda == CifraGrandeFigura(value: 10, isEstimate: true))
    }

    @Test("Registros le pasa a la cabecera la marca del neto")
    func records_passesTheNetMark() throws {
        let code = try CifraGrandeFuentes.code("Yala/App/Views/Statistics/RecordsTabView.swift")
        #expect(code.contains("netIsApproximate: recordsSummary.balanceIsApproximate"))
        let hero = try CifraGrandeFuentes.code("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.contains("netIsApproximate: summary.amountsAreApproximate"))
        #expect(hero.contains("isEstimate: $0.netIsApproximate"))
    }
}

// MARK: - Cableado y textos

enum CifraGrandeFuentes {
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Solo código: un comentario que nombre la pieza no cuenta.
    static func code(_ relative: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line in line.range(of: "//").map { line[..<$0.lowerBound] } ?? line }
            .joined(separator: "\n")
    }
}

@Suite("Cifra grande · cableado y textos")
struct CifraGrandeCableadoTests {

    @Test("El Panel y Estadísticas leen la misma elección y la cambian desde el rótulo", arguments: [
        "Yala/App/Views/Panel/HeroMonthView.swift", "Yala/App/Views/Statistics/StatsHeroView.swift",
    ])
    func heroes_readAndChangeTheSameChoice(_ path: String) throws {
        let code = try CifraGrandeFuentes.code(path)
        #expect(code.contains("CifraGrandeStore.shared.elegida"))
        #expect(code.contains("CifraGrandeRotulo("))
        #expect(code.contains("CifraGrandeLogic.rotulo("))
        #expect(code.contains("CifraGrandeLogic.pintada("))
    }

    @Test("En el Panel, la grande, la chica y la voz llevan la marca de la cifra que enseñan")
    func panel_marksTheFigureItShows() throws {
        let code = try CifraGrandeFuentes.code("Yala/App/Views/Panel/HeroMonthView.swift")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(code.contains("value: pintada.value, currencyCode: currencyCode, font: figureFont, secondaryFont: figureSecondaryFont, isEstimate: pintada.isEstimate,"))
        #expect(code.contains("value: figura.value, currencyCode: currencyCode, font: DS.Typography.subheadlineEmphasized, secondaryFont: DS.Typography.captionSmall, isEstimate: figura.isEstimate,"))
        #expect(code.contains("appPreferences.currency(pintada.value, currencyCode: currencyCode, isEstimate: pintada.isEstimate)"))
    }

    @Test("«Configurar Panel» la ofrece a media altura y en grande")
    func panelConfig_offersItInBothLayouts() throws {
        let code = try CifraGrandeFuentes.code("Yala/App/Views/Panel/PanelSectionsConfigView.swift")
        #expect(code.components(separatedBy: "CifraGrandeFilaDeAjuste()").count - 1 == 2)
    }

    @Test("Los iconos del menú y de la ayuda existen en el sistema", arguments: CifraGrande.allCases)
    func icons_exist(_ cifra: CifraGrande) {
        #expect(UIImage(systemName: cifra.icono) != nil)
        #expect(UIImage(systemName: cifra.iconoDeAyuda) != nil)
    }

    @Test("Cada opción del menú lleva su explicación")
    func everyOption_carriesItsHint() throws {
        let code = try CifraGrandeFuentes.code("Yala/App/Logic/CifraGrande/CifraGrandeMenu.swift")
        #expect(code.contains("Text(cifra.explicacion)"))
    }

    @Test("La hoja del «?» del Panel explica también «Te queda»")
    func panelInfoSheet_explainsLeft() throws {
        let code = try CifraGrandeFuentes.code("Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift")
        #expect(code.contains("CifraGrandeText.Info.leftBody"))
    }

    private static func table(_ name: String, _ locale: String) throws -> [String: String] {
        let url = CifraGrandeFuentes.root.appendingPathComponent("Yala/Resources/\(locale).lproj/\(name).strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    /// Los 16 idiomas, con las mismas claves, y la hoja citando «Te pasaste por» como se lee en ese idioma.
    @Test("Los textos están en los 16 idiomas", arguments: [
        "es-419", "es", "es-ES", "es-AR", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt-BR", "pt", "pt-PT", "zh-Hans",
    ])
    func strings_inEveryLanguage(_ locale: String) throws {
        let reference = try Self.table("CifraGrande", "es-419")
        let here = try Self.table("CifraGrande", locale)
        #expect(reference.count == 16)
        #expect(Set(here.keys) == Set(reference.keys), "\(locale) no tiene las mismas claves que es-419.")
        for (key, value) in here { #expect(!value.isEmpty && value != key, "\(locale): \(key)") }
        let over = try #require(try Self.table("SaludFinancieraDetalle", locale)["saludDetalle.budgets.over"])
        #expect(here["cifraGrande.info.leftBody"]?.contains(over) == true, "\(locale) no cita «\(over)».")
    }
}
