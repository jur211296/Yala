//
//  CuotasTarjetaLogic.swift
//  Yala
//
//  Lo que enseña el chip Cuotas (Cuotas 2.4, lote P04): las compras en cuotas agrupadas por tarjeta, cuánto suman este
//  mes al pago de cada tarjeta y lo que queda por venir. Pura: recibe las compras ya leídas.
//

import Foundation

nonisolated enum CuotasTarjetaLogic {

    struct Compra: Equatable, Sendable {
        let id: UUID
        let titulo: String
        let tarjetaID: UUID
        let tarjeta: String
        let moneda: String
        let fecha: Date
        let terminos: CompraEnCuotasLogic.Terminos
    }

    struct Fila: Equatable, Sendable, Identifiable {
        let compra: Compra
        let estado: CompraEnCuotasLogic.Estado
        var id: UUID { compra.id }
        /// La cuota de este mes (0 si este mes no lleva).
        let esteMes: Double
    }

    struct Grupo: Equatable, Sendable, Identifiable {
        let tarjetaID: UUID
        let tarjeta: String
        let moneda: String
        let filas: [Fila]
        /// Lo que suman este mes las cuotas de la tarjeta.
        let esteMes: Double
        /// Lo que falta pagar después de la cuota de este mes.
        let porVenir: Double
        var id: UUID { tarjetaID }
    }

    struct Resumen: Equatable, Sendable {
        let grupos: [Grupo]
        let terminadas: [Fila]
        /// Por moneda: lo que este mes suman las cuotas al pago de las tarjetas.
        let esteMesPorMoneda: [String: Double]
        var compras: Int { grupos.reduce(0) { $0 + $1.filas.count } }
        var vacio: Bool { grupos.isEmpty && terminadas.isEmpty }
    }

    static func resumen(_ compras: [Compra], hoy: Date, calendar: Calendar) -> Resumen {
        var vivas: [UUID: [Fila]] = [:]
        var info: [UUID: (String, String)] = [:]
        var terminadas: [Fila] = []
        for compra in compras {
            let estado = CompraEnCuotasLogic.estado(compra.terminos, hoy: hoy, calendar: calendar)
            let esteMes = CompraEnCuotasLogic.cuotaEnPago(compra.terminos, deFecha: hoy, calendar: calendar)
            let fila = Fila(compra: compra, estado: estado, esteMes: esteMes)
            if case .terminada = estado {
                terminadas.append(fila)
            } else {
                vivas[compra.tarjetaID, default: []].append(fila)
                info[compra.tarjetaID] = (compra.tarjeta, compra.moneda)
            }
        }
        var porMoneda: [String: Int64] = [:]
        let grupos: [Grupo] = vivas.map { tarjetaID, filas in
            let ordenadas = filas.sorted { $0.compra.fecha > $1.compra.fecha }
            let esteMes = ordenadas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.esteMes) }
            let porVenir = ordenadas.reduce(Int64(0)) {
                $0 + CuotasCalculo.cents(CompraEnCuotasLogic.faltaDespues($1.compra.terminos, delPagoDe: hoy,
                                                                          calendar: calendar))
            }
            let (nombre, moneda) = info[tarjetaID] ?? ("", "")
            porMoneda[moneda, default: 0] += esteMes
            return Grupo(tarjetaID: tarjetaID, tarjeta: nombre, moneda: moneda, filas: ordenadas,
                         esteMes: Double(esteMes) / 100, porVenir: Double(porVenir) / 100)
        }
        .sorted { ($0.tarjeta.localizedLowercase, $0.tarjetaID.uuidString) < ($1.tarjeta.localizedLowercase, $1.tarjetaID.uuidString) }
        return Resumen(grupos: grupos,
                       terminadas: terminadas.sorted { $0.compra.fecha > $1.compra.fecha },
                       esteMesPorMoneda: porMoneda.mapValues { Double($0) / 100 })
    }

    /// Las cuotas que se pagan en el pago de una tarjeta del mes de `fechaPago`, con su número: lo que dice el aviso.
    static func incluidas(_ compras: [Compra], enPagoDe fechaPago: Date, calendar: Calendar) -> [(Compra, Int)] {
        compras
            .compactMap { compra in
                CompraEnCuotasLogic.numeroDeCuota(compra.terminos, enPagoDe: fechaPago, calendar: calendar)
                    .map { (compra, $0) }
            }
            .sorted { $0.0.fecha < $1.0.fecha }
    }
}
