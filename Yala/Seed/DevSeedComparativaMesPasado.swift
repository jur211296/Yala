//
//  DevSeedComparativaMesPasado.swift
//  Yala
//
//  Fixture de QA de la frase de Comparativa en Tendencias (`-uitest-seed-comparativa-mes-pasado`, card YAL-418): un
//  ingreso de 150.000 el día 10 del mes pasado en la cuenta principal. Con él, el saldo al cierre del mes pasado queda
//  muy por encima del de dos meses atrás, sea el día que sea.
//
//  Por qué existe: `TrendsInsightCardUITests.test_free_lastMonth_addsTheComparisonBullet` daba por hecho que el saldo de
//  la semilla `realista` cambiaba más de un 5 % entre el mes pasado y el anterior. El 12-dic-2026 noviembre dio
//  S/ 103.981 frente a S/ 100.231 de octubre (+3,7 %): la comparación salía «estable», con una racha de tendencia se
//  callaba (`TrendInsightLogic.bullets`), y la prueba caía según el día.
//
//  Discriminante: con la frase de Comparativa rota para una variación grande, la prueba cae; sin este ingreso, la
//  variación la ponía la semilla del día.
//
//  Aditivo al perfil de `-uitest-seed`, y solo en DEBUG.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedComparativaMesPasado {

    static let argumento = "-uitest-seed-comparativa-mes-pasado"
    static let importe: Double = 150_000
    static let nota = "PRUEBA-Ingreso extraordinario"

    static var pedido: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argumento)
    }

    /// El día 10 del mes pasado, a mediodía.
    static func fecha(now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard let mesActual = calendar.dateInterval(of: .month, for: now)?.start,
              let mesPasado = calendar.date(byAdding: .month, value: -1, to: mesActual) else { return nil }
        return calendar.date(byAdding: DateComponents(day: 9, hour: 12), to: mesPasado)
    }

    @MainActor
    static func create(in context: ModelContext, now: Date = .now) {
        let accounts: [Account]
        let subcategories: [Subcategory]
        do {
            accounts = try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)]))
            subcategories = try context.fetch(FetchDescriptor<Subcategory>())
        } catch {
            print("DevSeedComparativaMesPasado: Error: \(error)")
            return
        }
        let preferred = CurrencyDefaults.currentPreferred
        guard let account = accounts.first(where: {
            !$0.isSystemAccount && !$0.excludeFromStatistics && $0.currencyCode == preferred
        }) ?? accounts.first(where: { !$0.isSystemAccount }),
              let salary = subcategories.first(where: { $0.name == L10n.Subcategory.salary }),
              let date = fecha(now: now) else { return }
        let item = TransactionItem(
            date: date,
            amount: importe,
            currencyCode: account.currencyCode,
            note: nota,
            category: salary.category,
            subcategory: salary,
            account: account,
            amountInPreferredCurrency: account.currencyCode == preferred ? importe : 0,
            preferredCurrencyCode: preferred,
            isExchangeRateProvisional: false
        )
        context.insert(item)
        if account.currencyCode != preferred { item.recalculatePreferredCurrency(context: context) }
        do {
            try context.save()
        } catch {
            print("DevSeedComparativaMesPasado: Error: \(error)")
        }
        SessionState.shared.incrementDataVersion()
    }
}
#endif
