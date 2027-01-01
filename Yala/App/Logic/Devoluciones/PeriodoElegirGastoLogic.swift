//
//  PeriodoElegirGastoLogic.swift
//  Yala
//
//  El período del buscador «Elige el gasto» (devoluciones, propuesta E, pieza 5): hoy, 7 y 30 días, este año, un mes
//  suelto o dos fechas. Es propio de esa pantalla: no lee ni escribe el período de la sesión.
//
//  Los días se cuentan enteros y el final es abierto (`fecha < fin`): un gasto a medianoche del día 1 cae en su mes y
//  solo en ese. `DateInterval.contains` no sirve aquí, porque incluye los dos extremos.
//

import Foundation

nonisolated enum PeriodoElegirGastoLogic {

    /// Un mes de un año. Sin `Date`, para que siga siendo el mismo mes si cambia la zona horaria.
    struct Mes: Hashable, Sendable, Comparable {
        let anio: Int
        let mes: Int

        static func < (a: Mes, b: Mes) -> Bool { (a.anio, a.mes) < (b.anio, b.mes) }

        init(anio: Int, mes: Int) {
            self.anio = anio
            self.mes = mes
        }

        init(_ fecha: Date, calendar: Calendar) {
            self.init(anio: calendar.component(.year, from: fecha), mes: calendar.component(.month, from: fecha))
        }

        func inicio(_ calendar: Calendar) -> Date? {
            calendar.date(from: DateComponents(year: anio, month: mes, day: 1))
        }
    }

    enum Periodo: Hashable, Sendable {
        case todo, hoy, ultimos7, ultimos30, esteAnio
        case mes(Mes)
        /// Una de las dos puede faltar («Desde 3 oct»). Sin ninguna, no filtra.
        case rango(desde: Date?, hasta: Date?)

        var estaActivo: Bool {
            switch self {
            case .todo, .rango(desde: nil, hasta: nil): false
            default: true
            }
        }
    }

    /// Desde `inicio`, incluido, hasta `fin`, sin incluirlo. `nil`: sin tope por ese lado.
    struct Tramo: Equatable, Sendable {
        var inicio: Date?
        var fin: Date?

        func contiene(_ fecha: Date) -> Bool {
            if let inicio, fecha < inicio { return false }
            if let fin, fecha >= fin { return false }
            return true
        }
    }

    static func tramo(_ periodo: Periodo, ahora: Date, calendar: Calendar) -> Tramo {
        let hoy = calendar.startOfDay(for: ahora)
        func ultimos(_ dias: Int) -> Tramo {
            Tramo(inicio: calendar.date(byAdding: .day, value: 1 - dias, to: hoy), fin: diaSiguiente(hoy, calendar))
        }
        switch periodo {
        case .todo: return Tramo()
        case .hoy: return ultimos(1)
        case .ultimos7: return ultimos(7)
        case .ultimos30: return ultimos(30)
        case .esteAnio:
            let anio = calendar.dateInterval(of: .year, for: ahora)
            return Tramo(inicio: anio?.start, fin: anio?.end)
        case .mes(let mes):
            let inicio = mes.inicio(calendar)
            return Tramo(inicio: inicio, fin: inicio.flatMap { calendar.date(byAdding: .month, value: 1, to: $0) })
        case .rango(let desde, let hasta):
            let (primera, ultima) = ordenadas(desde, hasta)
            return Tramo(
                inicio: primera.map { calendar.startOfDay(for: $0) },
                fin: ultima.flatMap { diaSiguiente(calendar.startOfDay(for: $0), calendar) })
        }
    }

    /// Las dos fechas al revés se leen bien igual: no dejan la lista vacía sin decir por qué.
    static func ordenadas(_ desde: Date?, _ hasta: Date?) -> (desde: Date?, hasta: Date?) {
        guard let desde, let hasta, desde > hasta else { return (desde, hasta) }
        return (hasta, desde)
    }

    private static func diaSiguiente(_ dia: Date, _ calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: dia)
    }

    /// Los meses que se ofrecen: el actual y todos los que tienen gastos, del más reciente al más antiguo.
    static func meses(de fechas: [Date], ahora: Date, calendar: Calendar) -> [Mes] {
        var vistos: Set<Mes> = [Mes(ahora, calendar: calendar)]
        for fecha in fechas { vistos.insert(Mes(fecha, calendar: calendar)) }
        return vistos.sorted(by: >)
    }

    /// Los que salen como ficha; los demás van en «Otro mes».
    static let mesesALaVista = 6
}
