//
//  CuotasCalculo.swift
//  Yala
//
//  El cálculo de unas cuotas (Cuotas 2.4, lote P04): método francés con TEM = (1 + TEA)^(1/12) − 1, sin intereses en
//  partes iguales y la TCEA por bisección con la cuota que cobra el banco. Lo usan la compra en cuotas con tarjeta
//  (`CompraEnCuotasLogic`) y el préstamo del banco (`PrestamoBancoLogic`). Pura.
//
//  Todo va en CÉNTIMOS enteros: el interés de cada mes se redondea a céntimos y la ÚLTIMA cuota absorbe el residuo, así
//  la suma de las cuotas cuadra al céntimo con capital más interés (criterio 1 del ticket: S/ 10,000 a TEA 18.5 % en 24
//  cuotas son S/ 494.88 de cuota y S/ 1,877.09 de interés). Redondeo de colegio (0.5 sube), el del banco.
//

import Foundation

nonisolated enum CuotasCalculo {

    /// Las cuotas que se pueden elegir. Un hipotecario a 30 años son 360.
    static let cuotasRange = 1...360

    /// Una fila del calendario.
    struct Fila: Equatable, Sendable {
        /// 1…n.
        let numero: Int
        let interes: Double
        let capital: Double
        /// Capital + interés de este mes.
        let cuota: Double
        /// Lo que queda de capital después de pagar esta cuota.
        let saldo: Double
    }

    struct Plan: Equatable, Sendable {
        /// La cuota de cada mes (la última puede ser otra: absorbe el residuo).
        let cuota: Double
        let filas: [Fila]
        var interesTotal: Double { Self.sum(filas.map(\.interes)) }
        var totalPagado: Double { Self.sum(filas.map(\.cuota)) }

        fileprivate static func sum(_ values: [Double]) -> Double {
            Double(values.reduce(0) { $0 + cents($1) }) / 100
        }
    }

    /// TEM a partir de la TEA (fracción). 0 o menos = sin intereses.
    static func tasaMensual(tea: Double) -> Double {
        guard tea > 0, tea.isFinite else { return 0 }
        return pow(1 + tea, 1.0 / 12.0) - 1
    }

    /// El calendario de `cuotas` cuotas para `monto` a `tea`. `nil` si los datos no sirven.
    static func plan(monto: Double, tea: Double, cuotas: Int) -> Plan? {
        guard monto.isFinite, monto > 0, cuotasRange.contains(cuotas) else { return nil }
        let principal = cents(monto)
        guard principal > 0 else { return nil }
        let i = tasaMensual(tea: tea)
        let base: Int64
        if i > 0 {
            base = roundCents(Double(principal) * i / (1 - pow(1 + i, -Double(cuotas))))
        } else {
            base = roundCents(Double(principal) / Double(cuotas))
        }
        var saldo = principal
        var filas: [Fila] = []
        filas.reserveCapacity(cuotas)
        for k in 1...cuotas {
            let interes = i > 0 ? roundCents(Double(saldo) * i) : 0
            let capital = k == cuotas ? saldo : min(saldo, max(0, base - interes))
            saldo -= capital
            filas.append(Fila(numero: k, interes: Double(interes) / 100, capital: Double(capital) / 100,
                              cuota: Double(capital + interes) / 100, saldo: Double(saldo) / 100))
        }
        return Plan(cuota: Double(base) / 100, filas: filas)
    }

    /// La cuota que calcula Yala (la del método francés, o la parte igual sin intereses).
    static func cuotaCalculada(monto: Double, tea: Double, cuotas: Int) -> Double? {
        plan(monto: monto, tea: tea, cuotas: cuotas)?.cuota
    }

    /// La TCEA que resulta de pagar `cuota` cada mes durante `cuotas` meses por `monto` recibido (bisección sobre la tasa
    /// mensual, 80 vueltas). `nil` si la cuota no cubre el monto (no hay tasa positiva que cuadre) o los datos no sirven.
    static func tcea(monto: Double, cuota: Double, cuotas: Int) -> Double? {
        guard monto.isFinite, cuota.isFinite, monto > 0, cuota > 0, cuotasRange.contains(cuotas) else { return nil }
        guard cuota * Double(cuotas) > monto + 0.005 else { return 0 }
        func valorPresente(_ r: Double) -> Double { cuota * (1 - pow(1 + r, -Double(cuotas))) / r }
        var lo = 1e-9
        var hi = 1.0
        guard valorPresente(hi) < monto else { return nil }
        for _ in 0..<80 {
            let mid = (lo + hi) / 2
            if valorPresente(mid) > monto { lo = mid } else { hi = mid }
        }
        return pow(1 + (lo + hi) / 2, 12) - 1
    }

    // MARK: - Céntimos

    static func cents(_ value: Double) -> Int64 { roundCents(value * 100) }

    private static func roundCents(_ value: Double) -> Int64 {
        guard value.isFinite else { return 0 }
        return Int64(value.rounded(.toNearestOrAwayFromZero))
    }

    // MARK: - Meses

    /// Meses de calendario entre el mes de `desde` y el de `hasta` (puede ser negativo).
    static func meses(desde: Date, hasta: Date, calendar: Calendar) -> Int {
        guard let a = calendar.dateInterval(of: .month, for: desde)?.start,
              let b = calendar.dateInterval(of: .month, for: hasta)?.start
        else { return 0 }
        return calendar.dateComponents([.month], from: a, to: b).month ?? 0
    }

    /// La fecha de la cuota `numero` (1…n) si la primera vence en `primera`: el mismo día, `numero − 1` meses después
    /// (el calendario recorta al último día de un mes corto).
    static func fecha(cuota numero: Int, primera: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .month, value: numero - 1, to: calendar.startOfDay(for: primera))
            ?? calendar.startOfDay(for: primera)
    }
}
