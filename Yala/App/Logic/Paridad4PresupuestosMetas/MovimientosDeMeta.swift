//
//  MovimientosDeMeta.swift
//  Yala
//
//  Los movimientos de una meta (PRE-45, YAL-889): lo que decidió la persona y lo que le tocó cada mes de lo que entró. La
//  misma lista que Yala web (`movs` de `webapp/src/worker/lecturas/metas.ts`).
//

import Foundation
import SwiftData

struct MovimientoDeMeta: Identifiable, Equatable {
    enum Tipo: Equatable {
        case ajuste(MetasCalculo.Ajuste.Tipo)
        /// Lo que el reparto le dio en un mes. No es de una cuenta: puede salir de varias.
        case entro(MetasCalculo.Mes)
    }

    /// Su puesto en la lista: un ajuste no lleva identificador y puede repetirse igual.
    let id: Int
    let tipo: Tipo
    let fecha: Date
    /// `nil`: el importe va en la divisa de la meta.
    let cuenta: UUID?
    /// Con signo.
    let importe: Double
}

enum MovimientosDeMeta {
    /// Cuántos se ven antes de «Ver todos».
    static let aLaVista = 6

    /// Lo que la fila dice de la cuenta de un movimiento.
    struct Cuenta: Equatable {
        let nombre: String
        let divisa: String
    }

    static func de(_ metaID: UUID, en foto: MetasServicio.Foto) -> [MovimientoDeMeta] {
        guard let meta = foto.metas.first(where: { $0.id == metaID }) else { return [] }
        return calcular(meta: meta, repartidoPorMes: foto.estado.repartidoPorMes[metaID] ?? [:])
    }

    /// Las cuentas de esos movimientos, también las archivadas: el importe va en su divisa.
    static func cuentas(de movimientos: [MovimientoDeMeta], context: ModelContext) -> [UUID: Cuenta] {
        let ids = Set(movimientos.compactMap(\.cuenta))
        guard !ids.isEmpty else { return [:] }
        do {
            return try context.fetch(FetchDescriptor<Account>()).reduce(into: [:]) { mapa, cuenta in
                guard ids.contains(cuenta.shortcutID) else { return }
                mapa[cuenta.shortcutID] = Cuenta(nombre: cuenta.name, divisa: cuenta.currencyCode)
            }
        } catch {
            #if DEBUG
            print("MovimientosDeMeta: Error: \(error)")
            #endif
            return [:]
        }
    }

    /// Del más reciente al más antiguo, por día. Lo que entró en un mes va en su día 1.
    static func calcular(
        meta: MetasCalculo.Meta,
        repartidoPorMes: [MetasCalculo.Mes: Int64],
        calendar: Calendar = .current
    ) -> [MovimientoDeMeta] {
        var filas = meta.ajustes.map {
            (tipo: MovimientoDeMeta.Tipo.ajuste($0.tipo), fecha: $0.fecha, cuenta: Optional($0.cuenta), monto: $0.monto)
        }
        for (mes, monto) in repartidoPorMes.sorted(by: { $0.key < $1.key }) where monto > 0 {
            guard let inicio = mes.inicio(calendar: calendar) else { continue }
            filas.append((tipo: .entro(mes), fecha: inicio, cuenta: nil, monto: monto))
        }
        // El orden de llegada desempata dentro del día: `sorted` no promete conservarlo.
        return filas.enumerated()
            .sorted {
                let (a, b) = (calendar.startOfDay(for: $0.element.fecha), calendar.startOfDay(for: $1.element.fecha))
                return a == b ? $0.offset < $1.offset : a > b
            }
            .enumerated()
            .map { puesto, fila in
                MovimientoDeMeta(id: puesto, tipo: fila.element.tipo, fecha: fila.element.fecha,
                                 cuenta: fila.element.cuenta, importe: MetasCalculo.importe(fila.element.monto))
            }
    }
}
