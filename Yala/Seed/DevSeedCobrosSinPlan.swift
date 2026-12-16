//
//  DevSeedCobrosSinPlan.swift
//  Yala
//
//  Fixture de QA de «Pagos que se repiten» (`-uitest-seed-cobros-sin-plan`, card YAL-34): tres cobros mensuales de Netflix
//  en soles y tres de ChatGPT en dólares, sin ningún pago planificado. Es lo mínimo para que Pagos planificados enseñe el
//  banner «Encontramos 2 pagos que se repiten…».
//
//  Por qué existe: las semillas de siempre enlazan sus cobros fijos a un pago planificado, así que el banner no salía
//  nunca en XCUITest.
//
//  Aditivo. Va con `-uitest-seed cuenta-con-movimientos`, que trae cuentas en soles y en dólares y ningún pago
//  planificado; `minimal` y `realista` ya planifican un Netflix y su propuesta no saldría.
//
//  Discriminante: sin la detección no hay banner, y con dos cobros en vez de tres tampoco. Las fechas se cuentan desde
//  hoy (el último cobro, hace 10 y 20 días), así que el resultado no depende del día del mes.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedCobrosSinPlan {

    static let argumento = "-uitest-seed-cobros-sin-plan"

    struct Serie {
        let nota: String
        let importe: Double
        let divisa: String
        let diasDesdeElUltimo: Int
    }

    static let series = [
        Serie(nota: "Netflix", importe: 44.90, divisa: "PEN", diasDesdeElUltimo: 10),
        Serie(nota: "ChatGPT", importe: 20, divisa: "USD", diasDesdeElUltimo: 20),
    ]
    static let cobrosPorSerie = 3

    static var pedido: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argumento)
    }

    /// Los cobros de una serie, del último hacia atrás: uno por mes, a mediodía.
    static func fechas(_ serie: Serie, now: Date = .now, calendar: Calendar = .current) -> [Date] {
        let mediodia = calendar.startOfDay(for: now).addingTimeInterval(12 * 3600)
        guard let ultimo = calendar.date(byAdding: .day, value: -serie.diasDesdeElUltimo, to: mediodia) else { return [] }
        return (0..<cobrosPorSerie).compactMap { calendar.date(byAdding: .month, value: -$0, to: ultimo) }
    }

    @MainActor
    static func create(in context: ModelContext, now: Date = .now) {
        let accounts: [Account]
        let subcategories: [Subcategory]
        do {
            accounts = try context.fetch(FetchDescriptor<Account>(
                predicate: #Predicate { $0.isSystemAccount == false }, sortBy: [SortDescriptor(\.name)]))
            subcategories = try context.fetch(FetchDescriptor<Subcategory>())
        } catch {
            print("DevSeedCobrosSinPlan: Error: \(error)")
            return
        }
        let streaming = subcategories.first { $0.name == L10n.Subcategory.streaming }
        for serie in series {
            guard let account = accounts.first(where: { $0.currencyCode == serie.divisa }) else {
                print("DevSeedCobrosSinPlan: no hay cuenta en \(serie.divisa): usa -uitest-seed cuenta-con-movimientos")
                continue
            }
            for fecha in fechas(serie, now: now) {
                let cobro = TransactionItem(
                    date: fecha, amount: -serie.importe, currencyCode: serie.divisa, note: serie.nota,
                    category: streaming?.category, subcategory: streaming, account: account)
                cobro.createdAt = fecha
                context.insert(cobro)
                cobro.recalculatePreferredCurrency(context: context)
            }
        }
        do {
            try context.save()
        } catch {
            print("DevSeedCobrosSinPlan: Error: \(error)")
        }
        SessionState.shared.incrementDataVersion()
    }
}
#endif
