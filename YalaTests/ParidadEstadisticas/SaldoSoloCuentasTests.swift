//
//  SaldoSoloCuentasTests.swift
//  YalaTests
//
//  EST-23 (YAL-829): en Estadísticas › Tendencias la curva de saldo es siempre el saldo de las cuentas, como en Yala web.
//  Solo la cambia el filtro de cuentas; con otro puesto, la tarjeta avisa «Tu saldo no cambia con este filtro».
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Tendencias · el saldo solo lo cambia el filtro de cuentas", .serialized)
struct SaldoSoloCuentasTests {

    private struct Fixture {
        let a: Account
        let b: Account
        let comida: YalaCategory
        let viaje: Yala.Tag
        let txs: [TransactionItem]
    }

    /// A: 8.300 − 300 (con «Viaje») = 8.000. B: −80. En el período, gasto de «Viaje»: 300.
    private func fixture(_ context: ModelContext) throws -> Fixture {
        let a = makeTestAccount(context: context, name: "A", currencyCode: "PEN")
        let b = makeTestAccount(context: context, name: "B", currencyCode: "PEN")
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let mercado = makeTestSubcategory(context: context, name: "Mercado", category: comida, need: .essential)
        let viaje = makeTestTag(context: context, name: "Viaje")
        func tx(_ amount: Double, _ account: Account, _ category: YalaCategory, _ sub: Subcategory? = nil,
                daysAgo: Double, tag: Yala.Tag? = nil) -> TransactionItem {
            let item = TransactionItem(
                date: Date.now.addingTimeInterval(-86_400 * daysAgo - 60), amount: amount, currencyCode: "PEN", note: "",
                category: category, subcategory: sub, account: account, tags: tag.map { [$0] } ?? [],
                amountInPreferredCurrency: amount, preferredCurrencyCode: "PEN", tagIDs: tag?.id.uuidString
            )
            context.insert(item)
            return item
        }
        let txs = [
            tx(9_000, a, sueldo, daysAgo: 60),
            tx(-700, a, comida, daysAgo: 50, tag: viaje), // fuera del período: no suma en sus totales
            tx(-300, a, comida, mercado, daysAgo: 3, tag: viaje),
            tx(-80, b, comida, mercado, daysAgo: 2),
        ]
        try context.save()
        return Fixture(a: a, b: b, comida: comida, viaje: viaje, txs: txs)
    }

    private struct Resultado {
        let points: [Double]
        let expense: Double
        let count: Int
        let avisa: Bool
    }

    private func tendencias(_ f: Fixture, metric: TrendMetric = .balance, _ apply: (SessionState) -> Void = { _ in }) -> Resultado {
        let session = SessionState.shared
        let saved = (
            session.selectedAccountIDs, session.selectedCategoryIDs, session.selectedSubcategoryIDs,
            session.selectedNeeds, session.selectedTransactionNatures, session.selectedTags,
            session.selectedCurrencies, session.amountCondition, session.searchText, session.excludedFilterSets,
            session.selectedPeriod, session.selectedTrendMetric
        )
        session.clearFilters()
        session.selectedPeriod = .last30Days
        session.selectedTransactionNatures = metric == .expense ? [.expense] : []
        apply(session)
        defer {
            session.clearFilters()
            session.selectedAccountIDs = saved.0
            session.selectedCategoryIDs = saved.1
            session.selectedSubcategoryIDs = saved.2
            session.selectedNeeds = saved.3
            session.selectedTransactionNatures = saved.4
            session.selectedTags = saved.5
            session.selectedCurrencies = saved.6
            session.amountCondition = saved.7
            session.searchText = saved.8
            session.excludedFilterSets = saved.9
            session.selectedPeriod = saved.10
            session.selectedTrendMetric = saved.11
        }
        let vm = StatisticsViewModel(context: StatisticsContext(initialMetric: metric, period: .last30Days))
        vm.calculateTrendData(accounts: [f.a, f.b], transactions: f.txs, allTags: [f.viaje], defaultCurrencyCode: "PEN")
        #expect(vm.selectedMetric == metric)
        return Resultado(points: vm.rawTrendPoints.map(\.value), expense: vm.totalExpense, count: vm.periodTransactionCount,
                         avisa: vm.balanceIgnoresActiveFilter)
    }

    @Test("Con «Viaje», «Comida» o «Esencial» la curva es la de siempre y la tarjeta avisa")
    func otherFiltersLeaveTheBalance() throws {
        let context = try makeTestContext()
        let f = try fixture(context)
        let todo = tendencias(f)
        #expect(todo.points.last == 7_920)
        #expect(!todo.avisa)

        let filtros: [(String, (SessionState) -> Void)] = [
            ("etiqueta", { $0.selectedTags = [f.viaje.persistentModelID] }),
            ("sin etiqueta", { $0.hide(.tag(f.viaje.persistentModelID)) }),
            ("categoría", { $0.selectedCategoryIDs = [f.comida.persistentModelID] }),
            ("necesidad", { $0.selectedNeeds = [.essential] }),
        ]
        for (nombre, aplicar) in filtros {
            let r = tendencias(f, aplicar)
            #expect(r.points == todo.points, "\(nombre): \(r.points)")
            #expect(r.avisa, "\(nombre)")
        }
    }

    @Test("El filtro de cuentas sí la cambia, sin aviso, también junto a una etiqueta")
    func accountFilterChangesIt() throws {
        let context = try makeTestContext()
        let f = try fixture(context)
        let soloA = tendencias(f) { $0.selectedAccountIDs = [f.a.persistentModelID] }
        #expect(soloA.points.last == 8_000)
        #expect(!soloA.avisa)

        let conEtiqueta = tendencias(f) {
            $0.selectedAccountIDs = [f.a.persistentModelID]
            $0.selectedTags = [f.viaje.persistentModelID]
        }
        #expect(conEtiqueta.points == soloA.points)
        #expect(conEtiqueta.avisa)
    }

    @Test("Los gastos y el conteo del período siguen la etiqueta, con Saldo y con Gastos")
    func totalsKeepEveryFilter() throws {
        let context = try makeTestContext()
        let f = try fixture(context)
        for metric in [TrendMetric.balance, .expense] {
            let r = tendencias(f, metric: metric) { $0.selectedTags = [f.viaje.persistentModelID] }
            #expect(r.expense == 300, "\(metric): \(r.expense)")
            #expect(r.count == 1, "\(metric)")
        }
        // La curva de gastos sí es la de la etiqueta.
        #expect(tendencias(f, metric: .expense) { $0.selectedTags = [f.viaje.persistentModelID] }.points.last == 300)
    }

    // MARK: - El aviso, en los 16 idiomas

    static let locales = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl",
                          "pt-BR", "pt-PT", "pt", "zh-Hans"]

    @Test("El aviso sale en cada idioma, no su clave", arguments: locales)
    func everyLocaleHasTheNotice(_ locale: String) throws {
        let path = try #require(Bundle.main.path(forResource: locale, ofType: "lproj"), "\(locale).lproj no está.")
        let resolution = LocaleResolution(
            bundle: try #require(Bundle(path: path)), parentBundle: nil, locale: Locale(identifier: locale))
        let value = BalanceCurveFilterText.string(BalanceCurveFilterText.noticeKey, resolution: resolution)
        #expect(value != BalanceCurveFilterText.noticeKey)
        if locale.hasPrefix("es") { #expect(value == "Tu saldo no cambia con este filtro") }
    }
}
