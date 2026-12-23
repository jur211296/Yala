//
//  BreakdownSide.swift
//  Yala
//
//  Cómo se lee un trozo de un desglose por categoría o subcategoría: con el signo de su lado, como los totales
//  (`ingreso-gasto.md`, «Cómo se suma: con signo»). En gastos, lo gastado es positivo; una categoría en la que te
//  devolvieron más de lo que gastaste queda en negativo, no es parte del gasto (0 %) y no infla el porcentaje de las demás.
//  La misma regla que Yala web (`trozos` en `webapp/src/worker/lecturas/estadisticas.ts`).
//

import Foundation

nonisolated enum BreakdownSide {

    /// El neto con signo de un trozo, visto desde su lado. Por debajo de medio céntimo a favor es el redondeo de un gasto y
    /// su devolución: cero, no «−0.00».
    static func amount(signed: Double, isIncome: Bool) -> Double {
        let amount = isIncome ? signed : 0 - signed
        return amount < 0 && amount > -0.005 ? 0 : amount
    }

    /// Lo que se reparte: la suma de los trozos que suman.
    static func base(_ amounts: some Sequence<Double>) -> Double {
        amounts.reduce(0) { $0 + max(0, $1) }
    }

    /// El porcentaje de un trozo, entre 0 y 100.
    static func percentage(_ amount: Double, of base: Double) -> Double {
        base > 0 ? max(0, amount) / base * 100 : 0
    }
}
