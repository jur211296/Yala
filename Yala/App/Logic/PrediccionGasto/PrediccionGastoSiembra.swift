//
//  PrediccionGastoSiembra.swift
//  Yala
//
//  Solo XCUITest. `-uitest-prediccion <comida|cero|uno|tres|doce|bajo>` siembra el escenario de las maquetas
//  (`PrediccionGastoEscenario`) sin tocar `UITestHooks` ni `AppBootstrapper`: la llama la predicción de la fila de un
//  presupuesto al aparecer (`PrediccionPresupuestoFila`), una vez por proceso; `minimal` trae presupuestos, así que basta
//  con abrir Planificación (deeplink `budgets`). Crea «Comida fuera › Restaurantes», los gastos (0, 1, 3 o 12 meses de
//  historia y el mes en curso hasta hoy), el plan del Flujo de caja si no hay (con `minimal` «Crear mi plan» no tiene
//  sugerencias que crear), su línea «Comida fuera» a monto fijo de S/ 900 y el
//  presupuesto mensual «Comida fuera» de S/ 900 filtrado por esa subcategoría. `comida` es el de las maquetas: 12 meses;
//  `bajo`, 3 meses y un mes en curso con solo los días corrientes (cierra por debajo de lo planeado).
//  Va sobre `-uitest-seed minimal` (7 días): la historia de antes de este mes es solo la sembrada.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum PrediccionGastoSiembra {
    static let argumento = "-uitest-prediccion"
    static let nombre = "Comida fuera"
    static let subcategoria = "Restaurantes"

    private static var yaSembrado = false

    /// Hay escenario que sembrar y aún no se sembró (el marcador de la fila existe solo entonces).
    static var pendiente: Bool { !yaSembrado && escenario != nil }

    static var escenario: String? {
        guard UITestHooks.isActive else { return nil }
        return UITestHooks.parseValue(after: argumento, from: ProcessInfo.processInfo.arguments)
    }

    static func meses(de escenario: String) -> Int {
        switch escenario {
        case "cero": return 0
        case "uno": return 1
        case "tres", "bajo": return 3
        default: return 12
        }
    }

    /// Una vez por proceso. Sin el argumento no hace nada.
    static func sembrarSiHaceFalta(context: ModelContext, now: Date = .now) {
        guard !yaSembrado, let escenario else { return }
        yaSembrado = true
        let calendar = Calendar.current
        let preferida = CurrencyDefaults.currentPreferred
        let cuentas: [Account]
        let categorias: [Category]
        let planes: [CashFlowPlan]
        do {
            cuentas = try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)]))
            categorias = try context.fetch(FetchDescriptor<Category>())
            planes = try context.fetch(FetchDescriptor<CashFlowPlan>())
        } catch {
            print("PrediccionGastoSiembra: Error: \(error)")
            return
        }
        let elegibles = cuentas.filter { !$0.isSystemAccount && !$0.excludeFromStatistics }
        guard let cuenta = elegibles.first(where: { $0.currencyCode == preferida }) ?? elegibles.first ?? cuentas.first
        else { return }
        let categoria = categorias.first { $0.name == nombre && !$0.isIncome } ?? {
            let nueva = Category(name: nombre, colorHex: "FF8A3D", isIncome: false, isDefaultSeed: false,
                                 iconName: "fork.knife")
            context.insert(nueva)
            return nueva
        }()
        let sub = (categoria.subcategories ?? []).first { $0.name == subcategoria } ?? {
            let nueva = Subcategory(name: subcategoria, isDefaultSeed: false, iconName: "fork.knife", category: categoria)
            context.insert(nueva)
            return nueva
        }()

        var gastos = PrediccionGastoEscenario.gastos(hoy: now, meses: meses(de: escenario), calendar: calendar)
        if escenario == "bajo", let mes = calendar.dateInterval(of: .month, for: now)?.start {
            gastos.removeAll { $0.fecha >= mes && $0.nota != "Almuerzo" }
        }
        for gasto in gastos {
            context.insert(TransactionItem(
                date: gasto.fecha,
                amount: -gasto.importe,
                currencyCode: cuenta.currencyCode,
                note: gasto.nota,
                category: categoria,
                subcategory: sub,
                account: cuenta,
                amountInPreferredCurrency: -gasto.importe,
                preferredCurrencyCode: preferida,
                isExchangeRateProvisional: false
            ))
        }
        let inicioDelAño = calendar.date(byAdding: .year, value: -1, to: now) ?? now
        context.insert(Budget(
            currencyCode: cuenta.currencyCode,
            limitAmount: PrediccionGastoEscenario.limite,
            name: nombre,
            periodType: BudgetPeriodType.monthly.rawValue,
            subcategories: [sub],
            createdAt: inicioDelAño
        ))
        let plan = planes.first ?? {
            let nuevo = CashFlowPlan(name: "", startingBalance: 0)
            context.insert(nuevo)
            return nuevo
        }()
        let linea = CashFlowLine(
            name: nombre, isIncome: false, sortOrder: (plan.lines ?? []).count, estimationMethod: .manual,
            manualAmount: PrediccionGastoEscenario.limite, category: categoria
        )
        context.insert(linea)
        linea.plan = plan
        do {
            try context.save()
        } catch {
            print("PrediccionGastoSiembra: Error: \(error)")
        }
        CashFlowPlanViewModel.announcePlanChange(context)
    }
}
#endif
