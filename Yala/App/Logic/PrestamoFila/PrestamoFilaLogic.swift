//
//  PrestamoFilaLogic.swift
//  Yala
//
//  Lo que dice la fila de un préstamo del banco en la lista de Planificados (opción 1A de las maquetas del 11-dic-2026,
//  ticket `2026-12-11-prestamo-como-recurrente`): la etiqueta «Préstamo», qué cuota es la de esa fecha, cuánto debes hoy
//  y la barra de avance. Antes el préstamo salía dos veces: arriba, en su sección, y en la lista.
//
//  La cuota es la de la FECHA de la fila (en un mes futuro, la que vencerá ese mes); lo que debes y el avance son los de
//  HOY (los da `nextDueDate`), como en la pantalla del préstamo: «Debes» es lo que debes ahora, no una proyección.
//
//  Pura.
//

import Foundation

nonisolated enum PrestamoFilaLogic {

    struct Fila: Equatable, Sendable {
        /// La cuota que vence en la fecha de la fila (1…n); `nil` si la fecha cae fuera del préstamo.
        let cuota: Int?
        let cuotas: Int
        /// Capital que aún se debe hoy.
        let debes: Double
        /// Cuotas pagadas sobre el total (0…1), para la barra.
        let fraccion: Double
        /// Todas las cuotas pagadas.
        let terminado: Bool
    }

    /// `nil` si el pago no es un préstamo del banco (le faltan los datos `loan*`) o sus datos no sirven.
    static func fila(principal: Double?, annualRate: Double?, count: Int?, firstDue: Date?, amount: Double,
                     dueDate: Date, nextDueDate: Date, calendar: Calendar) -> Fila? {
        guard let datos = PrestamoBancoLogic.datos(principal: principal, annualRate: annualRate, count: count,
                                                   firstDue: firstDue, amount: amount),
              let avance = PrestamoBancoLogic.avance(datos, nextDueDate: nextDueDate, calendar: calendar)
        else { return nil }
        return Fila(cuota: PrestamoBancoLogic.numeroDeCuota(datos, vencimiento: dueDate, calendar: calendar),
                    cuotas: avance.cuotas,
                    debes: avance.debes,
                    fraccion: avance.fraccion,
                    terminado: avance.terminado)
    }
}
