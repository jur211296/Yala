//
//  PrestamoTerminarLogic.swift
//  Yala
//
//  «Terminar el préstamo» y las cifras de la pantalla propia del préstamo (YAL-394, punto 3 del ticket
//  `2026-12-11-prestamo-como-recurrente`, opción A). Lee `PrestamoBancoLogic` sin cambiarla.
//
//  Terminar es pagar hoy TODO lo que se debe: un gasto por el capital pendiente (el saldo tras la última cuota pagada,
//  el mismo «Debes» de la pantalla) y el préstamo terminado y apagado. Terminado se escribe como lo escribe pagar la
//  última cuota: `nextDueDate` en la fecha que seguiría a la última y `isActive = false`
//  (`ScheduledPaymentListLogic.isFinished`). Así no hace falta ningún campo nuevo, y el editor no lo reactiva: si el
//  calendario no cambia conserva la próxima fecha y el estado (`PrestamoBancoLogic.alGuardar`). El interés de las
//  cuotas que faltan no se paga: es lo que se ahorra.
//
//  Pura.
//

import Foundation

nonisolated enum PrestamoTerminarLogic {

    /// Lo que hace «Terminar el préstamo» si se confirma.
    struct Plan: Equatable, Sendable {
        /// El gasto que se registra: el capital que aún se debe.
        let capital: Double
        /// El interés de las cuotas que faltan, que ya no se paga.
        let interesQueSeAhorra: Double
        /// Las cuotas que dejan de venir.
        let cuotasQueFaltan: Int
        /// La fecha que queda en `nextDueDate`: la que seguiría a la última cuota. Lo da por terminado.
        let proximaTrasLaUltima: Date
    }

    /// El plan de terminar, o `nil` si no hay nada que terminar (ya terminado o sin capital pendiente).
    static func plan(_ d: PrestamoBancoLogic.Datos, nextDueDate: Date, calendar: Calendar) -> Plan? {
        guard let avance = PrestamoBancoLogic.avance(d, nextDueDate: nextDueDate, calendar: calendar),
              !avance.terminado, CuotasCalculo.cents(avance.debes) > 0
        else { return nil }
        return Plan(
            capital: avance.debes,
            interesQueSeAhorra: avance.interesQueFalta,
            cuotasQueFaltan: avance.cuotas - avance.pagadas,
            proximaTrasLaUltima: CuotasCalculo.fecha(cuota: d.cuotas + 1, primera: d.primerVencimiento,
                                                     calendar: calendar)
        )
    }

    // MARK: - Cifras de la pantalla

    /// Lo que se ha pagado en cuotas: la suma de lo que se pagó cada mes (con la cuota del banco, si es otra).
    static func pagado(_ d: PrestamoBancoLogic.Datos, pagadas: Int, calendar: Calendar) -> Double {
        let filas = PrestamoBancoLogic.calendario(d, calendar: calendar)
        let cents = filas.prefix(max(0, pagadas)).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.pago) }
        return Double(cents) / 100
    }

    /// Las filas del calendario que se ven en la pantalla: las dos últimas pagadas, la que toca y las siguientes, hasta
    /// `cuantas`. Terminado, las últimas. El resto, en «Ver las N cuotas».
    static func ventana(total: Int, pagadas: Int, cuantas: Int = 4) -> Range<Int> {
        guard total > 0, cuantas > 0 else { return 0..<0 }
        let cuantas = min(cuantas, total)
        let inicio = min(max(0, pagadas - 2), total - cuantas)
        return inicio..<(inicio + cuantas)
    }

    /// Las fechas del historial que enseña la pantalla del préstamo: las que ya llegaron desde la primera cuota, más
    /// cualquier fecha con un pago enlazado (el pago final de «Terminar el préstamo» cae hoy, quizá antes de la
    /// primera cuota). Sin esto, el historial de un préstamo que empieza el mes que viene decía «Vence hoy» en una fecha
    /// en la que no se debe nada: el calendario del pago es mensual y no sabe cuándo empieza el préstamo.
    static func historial(_ fechas: [Date], primera: Date, conPago: (Date) -> Bool, calendar: Calendar) -> [Date] {
        let inicio = calendar.startOfDay(for: primera)
        return fechas.filter { calendar.startOfDay(for: $0) >= inicio || conPago($0) }
    }

    /// El estado de una fila del calendario.
    enum EstadoFila: Equatable, Sendable { case pagada, proxima, pendiente }

    static func estado(numero: Int, pagadas: Int) -> EstadoFila {
        if numero <= pagadas { return .pagada }
        return numero == pagadas + 1 ? .proxima : .pendiente
    }
}
