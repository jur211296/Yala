//
//  CuotasTarjetaLogic.swift
//  Yala
//
//  Lo que enseña el chip Cuotas (Cuotas 2.4, lote P04): las compras en cuotas agrupadas por tarjeta, cuánto suman al
//  pago de cada tarjeta y lo que queda por venir. Pura: recibe las compras ya leídas.
//
//  «Este mes» es el pago ABIERTO de la tarjeta (card YAL-397): con día de corte, el pago del último corte
//  (`CreditCardStatementLogic.cycle(...).paymentDate`), el mismo que «Pagas en el corte» de la hoja de la tarjeta. Con
//  corte el 20 y pago el 5, el 22 de diciembre la tarjeta ya cobra la cuota de enero, no la de diciembre. Sin día de
//  corte, el mes del calendario de hoy, como antes.
//

import Foundation

nonisolated enum CuotasTarjetaLogic {

    struct Compra: Equatable, Sendable {
        let id: UUID
        let titulo: String
        /// La cuenta de la compra: la tarjeta, o su línea en otra divisa.
        let tarjetaID: UUID
        let tarjeta: String
        let moneda: String
        let fecha: Date
        let terminos: CompraEnCuotasLogic.Terminos
        /// La principal de la tarjeta (la misma `tarjetaID` si la compra no es de una línea en otra divisa): es la que
        /// abre la lista desde la hoja de la tarjeta.
        var principalID: UUID? = nil
        /// El pago abierto de la tarjeta (`pagoAbierto(statementDay:paymentDay:now:calendar:)`), o `nil` si no tiene día
        /// de corte: entonces cuenta el mes del calendario de hoy.
        var pagoAbierto: Date? = nil

        var tarjetaPrincipal: UUID { principalID ?? tarjetaID }
    }

    struct Fila: Equatable, Sendable, Identifiable {
        let compra: Compra
        let estado: CompraEnCuotasLogic.Estado
        var id: UUID { compra.id }
        /// La cuota de este pago de la tarjeta (0 si este pago no lleva).
        let esteMes: Double
        /// El día de pago de la última cuota: «termina en <mes año>».
        let termina: Date
    }

    struct Grupo: Equatable, Sendable, Identifiable {
        let tarjetaID: UUID
        let tarjeta: String
        let moneda: String
        let filas: [Fila]
        /// Lo que suman en este pago las cuotas de la tarjeta.
        let esteMes: Double
        /// Lo que falta pagar después de la cuota de este pago.
        let porVenir: Double
        var id: UUID { tarjetaID }
    }

    struct Resumen: Equatable, Sendable {
        let grupos: [Grupo]
        let terminadas: [Fila]
        /// Por moneda: lo que suman las cuotas al pago abierto de las tarjetas.
        let esteMesPorMoneda: [String: Double]
        var compras: Int { grupos.reduce(0) { $0 + $1.filas.count } }
        var vacio: Bool { grupos.isEmpty && terminadas.isEmpty }
    }

    /// El pago abierto de una tarjeta a `now`: el del último corte. `nil` sin día de corte y de pago válidos.
    static func pagoAbierto(statementDay: Int?, paymentDay: Int?, now: Date, calendar: Calendar) -> Date? {
        guard let statementDay = CreditCardStatementLogic.validDay(statementDay),
              let paymentDay = CreditCardStatementLogic.validDay(paymentDay)
        else { return nil }
        return CreditCardStatementLogic.cycle(statementDay: statementDay, paymentDay: paymentDay, now: now,
                                              calendar: calendar)?.paymentDate
    }

    /// Las compras de una tarjeta (la principal y sus líneas en otra divisa). `nil` = todas.
    static func deLaTarjeta(_ compras: [Compra], principal: UUID?) -> [Compra] {
        guard let principal else { return compras }
        return compras.filter { $0.tarjetaPrincipal == principal }
    }

    static func resumen(_ compras: [Compra], hoy: Date, calendar: Calendar) -> Resumen {
        var vivas: [UUID: [(Fila, Date)]] = [:]
        var info: [UUID: (String, String)] = [:]
        var terminadas: [Fila] = []
        for compra in compras {
            let referencia = compra.pagoAbierto ?? hoy
            let estado = CompraEnCuotasLogic.estado(compra.terminos, hoy: referencia, calendar: calendar)
            let esteMes = CompraEnCuotasLogic.cuotaEnPago(compra.terminos, deFecha: referencia, calendar: calendar)
            // Con cuotas adelantadas el plan termina en la última que se paga en su mes (card YAL-598).
            let termina = CuotasCalculo.fecha(cuota: max(1, compra.terminos.ultimaCuota),
                                              primera: compra.terminos.primerPago, calendar: calendar)
            let fila = Fila(compra: compra, estado: estado, esteMes: esteMes, termina: termina)
            if case .terminada = estado {
                terminadas.append(fila)
            } else {
                vivas[compra.tarjetaID, default: []].append((fila, referencia))
                info[compra.tarjetaID] = (compra.tarjeta, compra.moneda)
            }
        }
        var porMoneda: [String: Int64] = [:]
        let grupos: [Grupo] = vivas.map { tarjetaID, filas in
            let ordenadas = filas.sorted { $0.0.compra.fecha > $1.0.compra.fecha }
            let esteMes = ordenadas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.0.esteMes) }
            let porVenir = ordenadas.reduce(Int64(0)) {
                $0 + CuotasCalculo.cents(CompraEnCuotasLogic.faltaDespues($1.0.compra.terminos, delPagoDe: $1.1,
                                                                          calendar: calendar))
            }
            let (nombre, moneda) = info[tarjetaID] ?? ("", "")
            porMoneda[moneda, default: 0] += esteMes
            return Grupo(tarjetaID: tarjetaID, tarjeta: nombre, moneda: moneda, filas: ordenadas.map(\.0),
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
