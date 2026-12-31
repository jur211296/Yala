//
//  TotalDePresupuestos.swift
//  Yala
//
//  Lo que queda entre todos los presupuestos del período (PRE-21, YAL-889): la tarjeta de arriba de la lista. Las mismas
//  condiciones que Yala web (`totalDePresupuestos` de `webapp/src/client/app/PresupuestoDetalle.tsx`).
//

import Foundation
import SwiftData

struct TotalDePresupuestos: Equatable {
    let gastado: Double
    let limite: Double
    let divisa: String
    /// Como `BudgetSummary.daysRemaining`: -1 cerrado, 0 aún no empieza, > 0 en curso.
    let diasRestantes: Int
    /// Lo gastado y lo del límite que salieron de una tasa aproximada (suma de magnitudes).
    var gastadoAproximado: Double = 0
    var limiteAproximado: Double = 0

    var porcentaje: Double { limite > 0 ? gastado / limite * 100 : 0 }

    /// Lo que hace falta saber de cada presupuesto para decidir si se pueden sumar.
    struct Parte: Equatable {
        let activo: Bool
        let gastado: Double
        let limite: Double
        let divisa: String
        let periodo: DateInterval
        /// Elige subcategorías. Uno que no elige cuenta también el gasto de los demás.
        let eligeSubcategorias: Bool
        let diasRestantes: Int
        var gastadoAproximado: Double = 0
        var limiteAproximado: Double = 0
    }

    /// Solo si se pueden sumar: dos o más activos con límite, de la misma divisa y el mismo período, y ninguno que cuente
    /// todos los gastos (contaría dos veces los de los demás).
    static func de(_ partes: [Parte]) -> TotalDePresupuestos? {
        let cuentan = partes.filter { $0.activo && $0.limite > 0 }
        guard cuentan.count >= 2, let primera = cuentan.first else { return nil }
        guard cuentan.allSatisfy({
            $0.divisa == primera.divisa && $0.periodo == primera.periodo && $0.eligeSubcategorias
        }) else { return nil }
        return TotalDePresupuestos(
            gastado: aCentimos(cuentan.reduce(0) { $0 + $1.gastado }),
            limite: aCentimos(cuentan.reduce(0) { $0 + $1.limite }),
            divisa: primera.divisa,
            diasRestantes: primera.diasRestantes,
            gastadoAproximado: cuentan.reduce(0) { $0 + $1.gastadoAproximado },
            limiteAproximado: cuentan.reduce(0) { $0 + $1.limiteAproximado }
        )
    }

    private static func aCentimos(_ valor: Double) -> Double { (valor * 100).rounded() / 100 }
}

extension BudgetsViewModel {
    /// El total de los presupuestos que enseña la lista, o `nil` si no se pueden sumar.
    var totalDeLaLista: TotalDePresupuestos? {
        // Sin los ya borrados: la lista recarga 150 ms después de borrar y leer uno aborta en iOS 27.x (`BudgetRowView`).
        let resumenes = groupedBudgets.flatMap(\.budgets)
            .filter { !$0.budget.isDeleted && $0.budget.modelContext != nil }
        return TotalDePresupuestos.de(resumenes.map { resumen in
            TotalDePresupuestos.Parte(
                activo: resumen.budget.isActive,
                gastado: resumen.spent,
                limite: resumen.limit,
                divisa: resumen.budget.currencyCode,
                periodo: getBudgetDateInterval(budget: resumen.budget),
                eligeSubcategorias: resumen.budget.resolvedSubcategoryIDs()?.isEmpty == false,
                diasRestantes: resumen.daysRemaining,
                gastadoAproximado: spentApproximateMagnitudes[resumen.budget.persistentModelID] ?? 0,
                limiteAproximado: resumen.limitResult?.magnitudAproximada ?? 0
            )
        })
    }
}
