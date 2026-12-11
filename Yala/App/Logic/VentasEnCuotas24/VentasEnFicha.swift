//
//  VentasEnFicha.swift
//  Yala
//
//  Ventas en cuotas 2.4 en la ficha de una persona (decisión «persona A»): su «Te debe» suma lo que falta cobrar de las
//  ventas en que se la eligió. La venta no es un gasto de grupo ni un préstamo: no entra en los saldos de los grupos,
//  solo en la cifra de la ficha y en su desglose («Venta: …»).
//

import Foundation

nonisolated enum VentasEnFicha {

    /// El neto de la ficha por moneda (céntimos, positivo = te debe) más lo que falta de sus ventas.
    static func netoConVentas(_ neto: [String: Int], ventas: [String: Double]) -> [String: Int] {
        var out = neto
        for (moneda, falta) in ventas {
            out[moneda, default: 0] += Int(VentaCuotasLogic.centimos(falta))
        }
        return out.filter { $0.value != 0 }
    }

    /// La cifra de la ficha a partir del neto, con el mismo orden y reparto que `CompartidoPersonDetailLogic.hero`.
    static func hero(neto: [String: Int]) -> CompartidoPersonDetailLogic.Hero {
        let sorted = neto.sorted { $0.key < $1.key }
        return CompartidoPersonDetailLogic.Hero(
            owedToMe: sorted.filter { $0.value > 0 }.map { .init(currencyCode: $0.key, amount: Double($0.value) / 100) },
            iOwe: sorted.filter { $0.value < 0 }.map { .init(currencyCode: $0.key, amount: Double(-$0.value) / 100) })
    }
}
