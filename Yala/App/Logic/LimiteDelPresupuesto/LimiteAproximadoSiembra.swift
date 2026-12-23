//
//  LimiteAproximadoSiembra.swift
//  Yala
//
//  Solo XCUITest. `-uitest-limite-aproximado` siembra un presupuesto «según lo que ganas» cuyo único ingreso del mes
//  llegó en dólares a una tasa aproximada: su límite sale con «≈» en la fila, el Panel y la gráfica (lote 4 de
//  Presupuestos y avisos con IA 2.4). Molde de `PrediccionGastoSiembra`: la dispara la predicción de la fila de un
//  presupuesto al aparecer, una vez por proceso; va sobre `-uitest-seed minimal` y se abre Planificación
//  (deeplink `budgets`). Datos inventados.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum LimiteAproximadoSiembra {
    static let argumento = "-uitest-limite-aproximado"
    static let nombre = "PRUEBA Aproximado"
    /// Además, como si la persona hubiera tocado «Ajustar a S/ 1,350» en el aviso «a punto» de ese presupuesto: el
    /// detalle abre el editor con el monto puesto. Es la misma entrada que `NotificationService.noteAction`.
    static let argumentoAviso = "-uitest-limite-aviso-ajustar"
    static let ajusteDelAviso: Double = 1_350
    /// Además, el presupuesto avisa al 100 % y se comprueba al sembrarlo: el aviso queda en Bandeja › Avisos (YAL-698).
    static let argumentoAvisar = "-uitest-limite-aproximado-avisar"

    private static var yaSembrado = false

    static var pendiente: Bool { !yaSembrado && activo }

    static var activo: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argumento)
    }

    static func sembrarSiHaceFalta(context: ModelContext, now: Date = .now) {
        guard pendiente else { return }
        yaSembrado = true
        let calendar = Calendar.current
        let preferida = CurrencyDefaults.currentPreferred
        let cuentas: [Account]
        do {
            cuentas = try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)]))
        } catch {
            print("LimiteAproximadoSiembra: Error: \(error)")
            return
        }
        let elegibles = cuentas.filter { !$0.isSystemAccount && !$0.excludeFromStatistics }
        guard let cuenta = elegibles.first(where: { $0.currencyCode == preferida }) ?? elegibles.first,
              let inicioDelMes = calendar.dateInterval(of: .month, for: now)?.start else { return }
        // El día 1 a mediodía, o ahora si hoy es día 1 antes de mediodía: lo cobrado es lo que ya llegó.
        let fecha = min(calendar.date(byAdding: .hour, value: 12, to: inicioDelMes) ?? inicioDelMes, now)

        let sueldo = Category(name: "Sueldo en dólares", colorHex: "#00C2CB", isIncome: true, isDefaultSeed: false,
                              iconName: "dollarsign.circle")
        context.insert(sueldo)
        // USD 1,000 a una tasa provisional: los S/ 3,700 guardados son aproximados enteros.
        context.insert(TransactionItem(
            date: fecha,
            amount: 1_000,
            currencyCode: "USD",
            note: "Sueldo (prueba)",
            category: sueldo,
            account: cuenta,
            exchangeRate: 3.7,
            amountInPreferredCurrency: 3_700,
            preferredCurrencyCode: preferida,
            isExchangeRateProvisional: true
        ))
        let presupuesto = Budget(
            currencyCode: preferida,
            limitAmount: 900,
            name: nombre,
            periodType: BudgetPeriodType.monthly.rawValue,
            createdAt: calendar.date(byAdding: .month, value: -3, to: inicioDelMes) ?? inicioDelMes,
            isFavorite: true,
            favoriteOrder: 0
        )
        presupuesto.limitRule = LimiteDelPresupuesto.Regla.segunIngresos.rawValue
        // 15 %: el límite que se ve (≈ S/ 800 con lo que cobra la semilla) queda por debajo del ajuste del aviso
        // (S/ 1,350). Con un límite visible mayor, «el límite ya lo cubre» y el aviso no abre el editor.
        presupuesto.limitRulePercent = 15
        let avisa = ProcessInfo.processInfo.arguments.contains(argumentoAvisar)
        if avisa {
            presupuesto.alertEnabled = true
            // Con los avisos inteligentes, a un presupuesto mensual solo le queda el 100 %: el sembrado ya va por encima.
            presupuesto.alertThresholds = "50,100"
        }
        context.insert(presupuesto)
        do {
            try context.save()
        } catch {
            print("LimiteAproximadoSiembra: Error: \(error)")
        }
        if avisa { Task { await BudgetAlertService.shared.checkBudgetsAndNotify() } }
        if ProcessInfo.processInfo.arguments.contains(argumentoAviso) {
            AjustesAPuntoPendientes().guardar(
                .init(prediccion: 1_300, ajuste: ajusteDelAviso,
                      hasta: calendar.date(byAdding: .day, value: 1, to: now) ?? now),
                para: presupuesto.id)
            EditorDesdeElAviso.shared.pedir(presupuesto.id, now: now)
        }
    }
}
#endif
