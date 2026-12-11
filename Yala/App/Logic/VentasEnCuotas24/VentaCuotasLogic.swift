//
//  VentaCuotasLogic.swift
//  Yala
//
//  Ventas en cuotas (2.4): lo que te pagan en cuotas por algo que vendiste. Lógica pura, sin SwiftData. Una venta es
//  un pago planificado de ingreso con cinco campos propios (`ScheduledPayment.sale*`); lo cobrado es la suma de los
//  registros enlazados y se reparte en cascada por las cuotas, en orden. Todo en céntimos: la última cuota absorbe el
//  residuo (1,000.00 en 3 = 333.33 · 333.33 · 333.34).
//

import Foundation

nonisolated enum VentaCuotasLogic {

    /// Cómo cuenta lo que cobras (decisión `ingreso: A` de Jürgen, 10-dic-2026).
    enum Modo: String, Equatable, Sendable, CaseIterable {
        /// Suma a ingresos y a la tasa de ahorro, cada cuota en el mes en que se cobra.
        case ingreso = "income"
        /// «Me están devolviendo»: entra a la cuenta, nunca a ingresos.
        case devolucion = "repayment"

        /// `nil` o cualquier valor desconocido se lee como ingreso, el valor por defecto.
        init(raw: String?) { self = raw == Modo.devolucion.rawValue ? .devolucion : .ingreso }
    }

    /// Una venta, leída del pago planificado.
    struct Venta: Equatable, Sendable, Identifiable {
        let id: UUID
        let titulo: String
        let moneda: String
        let total: Double
        let cuotas: Int
        let primera: Date
        /// Lo cobrado hasta hoy (suma de los registros de ingreso enlazados).
        let cobrado: Double
        let modo: Modo
        /// El `cloudKitZoneID` del grupo de dos de la persona, o `nil`.
        let personaZoneID: String?
    }

    enum EstadoCuota: Equatable, Sendable {
        case cobrada
        /// Aún por cobrar en su fecha o después; `cobrado` es lo que ya entró de ella («100.00 de 180.00»).
        case porCobrar(cobrado: Double)
        /// Su fecha ya pasó y falta algo. Yala no la da por cobrada sola.
        case atrasada(dias: Int, cobrado: Double)
    }

    struct Cuota: Equatable, Sendable, Identifiable {
        let numero: Int
        let fecha: Date
        let monto: Double
        let cobrado: Double
        let estado: EstadoCuota
        var id: Int { numero }
        var falta: Double { centimosAMonto(max(0, centimos(monto) - centimos(cobrado))) }
    }

    /// Cómo va la venta, para su fila en Cuotas.
    enum Avance: Equatable, Sendable {
        /// `numero` es la cuota que toca (la primera que no está cobrada entera).
        case enCurso(numero: Int, fecha: Date, faltan: Double, atrasada: Bool)
        case terminada
    }

    // MARK: - Reparto

    /// Los montos de cada cuota, sin intereses y con el residuo en la última. Vacío si los datos no sirven.
    static func montos(total: Double, cuotas: Int) -> [Double] {
        CuotasCalculo.plan(monto: total, tea: 0, cuotas: cuotas)?.filas.map(\.cuota) ?? []
    }

    /// El calendario de la venta con el estado de cada cuota a `hoy`. Lo cobrado llena las cuotas en orden.
    static func calendario(_ venta: Venta, hoy: Date, calendar: Calendar) -> [Cuota] {
        let montos = montos(total: venta.total, cuotas: venta.cuotas)
        var restante = max(0, centimos(venta.cobrado))
        let inicioHoy = calendar.startOfDay(for: hoy)
        return montos.enumerated().map { indice, monto in
            let numero = indice + 1
            let fecha = CuotasCalculo.fecha(cuota: numero, primera: venta.primera, calendar: calendar)
            let montoC = centimos(monto)
            let llena = min(montoC, restante)
            restante -= llena
            let cobrado = centimosAMonto(llena)
            let estado: EstadoCuota
            if llena >= montoC {
                estado = .cobrada
            } else if fecha < inicioHoy {
                estado = .atrasada(dias: dias(desde: fecha, hasta: inicioHoy, calendar: calendar), cobrado: cobrado)
            } else {
                estado = .porCobrar(cobrado: cobrado)
            }
            return Cuota(numero: numero, fecha: fecha, monto: monto, cobrado: cobrado, estado: estado)
        }
    }

    /// Lo que falta cobrar de la venta entera.
    static func faltan(_ venta: Venta) -> Double {
        let total = montos(total: venta.total, cuotas: venta.cuotas).reduce(Int64(0)) { $0 + centimos($1) }
        return centimosAMonto(max(0, total - centimos(venta.cobrado)))
    }

    /// La fracción cobrada (0…1), para la barra.
    static func fraccionCobrada(_ venta: Venta) -> Double {
        let total = centimos(venta.total)
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(centimos(venta.cobrado)) / Double(total)))
    }

    static func avance(_ venta: Venta, hoy: Date, calendar: Calendar) -> Avance {
        let cuotas = calendario(venta, hoy: hoy, calendar: calendar)
        guard let actual = cuotas.first(where: { $0.estado != .cobrada }) else { return .terminada }
        let atrasada: Bool
        if case .atrasada = actual.estado { atrasada = true } else { atrasada = false }
        return .enCurso(numero: actual.numero, fecha: actual.fecha, faltan: faltan(venta), atrasada: atrasada)
    }

    // MARK: - Lo que toca cobrar

    /// Lo que te pagan en el mes de `hoy`: todo lo pendiente de las cuotas que vencen hasta el último segundo del mes,
    /// también las atrasadas de antes. `atrasado` es la parte cuya fecha ya pasó. Una cuota del día 1 del mes siguiente a
    /// medianoche queda fuera (el mes cierra en 23:59:59).
    struct PorCobrarDelMes: Equatable, Sendable {
        var total: Double
        var atrasado: Double
    }

    static func porCobrarDelMes(_ ventas: [Venta], hoy: Date, calendar: Calendar) -> [String: PorCobrarDelMes] {
        let fin = PrestamosLogic.finDelMes(hoy, calendar: calendar)
        let inicioHoy = calendar.startOfDay(for: hoy)
        var porMoneda: [String: (Int64, Int64)] = [:]
        for venta in ventas {
            for cuota in calendario(venta, hoy: hoy, calendar: calendar) where cuota.estado != .cobrada {
                guard cuota.fecha <= fin else { continue }
                let falta = centimos(cuota.falta)
                var acumulado = porMoneda[venta.moneda] ?? (0, 0)
                acumulado.0 += falta
                if cuota.fecha < inicioHoy { acumulado.1 += falta }
                porMoneda[venta.moneda] = acumulado
            }
        }
        return porMoneda.mapValues { PorCobrarDelMes(total: centimosAMonto($0.0), atrasado: centimosAMonto($0.1)) }
    }

    /// Lo que te deben por ventas, por moneda (Panel, fuera del saldo total).
    static func teDebenPorVentas(_ ventas: [Venta]) -> [String: Double] {
        var porMoneda: [String: Int64] = [:]
        for venta in ventas {
            porMoneda[venta.moneda, default: 0] += centimos(faltan(venta))
        }
        return porMoneda.filter { $0.value > 0 }.mapValues(centimosAMonto)
    }

    /// Lo que te debe una persona por sus ventas, por moneda.
    static func faltaDePersona(_ ventas: [Venta], zoneID: String) -> [String: Double] {
        teDebenPorVentas(ventas.filter { $0.personaZoneID == zoneID })
    }

    /// Lo pendiente de cada cuota que cae en el mes de `mes` (Flujo de caja y Planificados). En el mes de hoy entran
    /// también las atrasadas: «se queda en el mes de hoy». Un mes pasado no recibe nada pendiente.
    struct LineaMes: Equatable, Sendable {
        let ventaID: UUID
        let titulo: String
        let moneda: String
        let numero: Int
        let fecha: Date
        let falta: Double
        let modo: Modo
        let atrasada: Bool
    }

    static func lineasDelMes(_ ventas: [Venta], mes: Date, hoy: Date, calendar: Calendar) -> [LineaMes] {
        let intervalo = PrestamosLogic.intervaloDelMes(mes, calendar: calendar)
        let mesDeHoy = PrestamosLogic.intervaloDelMes(hoy, calendar: calendar)
        guard intervalo.end >= mesDeHoy.start else { return [] }
        let esMesDeHoy = intervalo.start == mesDeHoy.start
        var lineas: [LineaMes] = []
        for venta in ventas {
            for cuota in calendario(venta, hoy: hoy, calendar: calendar) where cuota.estado != .cobrada {
                let atrasada: Bool
                if case .atrasada = cuota.estado { atrasada = true } else { atrasada = false }
                let entra = (cuota.fecha >= intervalo.start && cuota.fecha <= intervalo.end)
                    || (esMesDeHoy && cuota.fecha < intervalo.start)
                guard entra else { continue }
                lineas.append(LineaMes(ventaID: venta.id, titulo: venta.titulo, moneda: venta.moneda,
                                       numero: cuota.numero, fecha: cuota.fecha, falta: cuota.falta,
                                       modo: venta.modo, atrasada: atrasada))
            }
        }
        return lineas.sorted { ($0.fecha, $0.titulo, $0.numero) < ($1.fecha, $1.titulo, $1.numero) }
    }

    // MARK: - El pago planificado

    /// Lo que el pago planificado de la venta tiene que decir tras cada cobro: la cuota que toca, cuánto falta de
    /// ella y si sigue activa. La Bandeja y Planificados leen `nextDueDate` y `amount` de ahí.
    struct Pendiente: Equatable, Sendable {
        let proxima: Date
        let monto: Double
        let activa: Bool
        /// La fecha de la última cuota cobrada del todo (`nil` si ninguna). Es la «fecha pagada» del pago planificado:
        /// nunca llega a `proxima`, o el arranque de la Bandeja saltaría la cuota atrasada sin dejar su borrador.
        var ultimaCobrada: Date? = nil
    }

    static func pendiente(_ venta: Venta, calendar: Calendar) -> Pendiente {
        let cuotas = calendario(venta, hoy: .distantPast, calendar: calendar)
        let ultimaCobrada = cuotas.last(where: { $0.estado == .cobrada })?.fecha
        if let actual = cuotas.first(where: { $0.estado != .cobrada }) {
            return Pendiente(proxima: actual.fecha, monto: actual.falta, activa: true,
                             ultimaCobrada: ultimaCobrada.flatMap { $0 < actual.fecha ? $0 : nil })
        }
        let ultima = cuotas.last?.fecha ?? calendar.startOfDay(for: venta.primera)
        return Pendiente(proxima: ultima, monto: cuotas.last?.monto ?? 0, activa: false, ultimaCobrada: ultimaCobrada)
    }

    /// El aviso de la cuota: el día de su fecha a las 9:00, nunca antes. `nil` si ya está cobrada o la hora pasó.
    static func momentoDelAviso(_ cuota: Cuota, ahora: Date, calendar: Calendar) -> Date? {
        guard cuota.estado != .cobrada,
              let momento = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: cuota.fecha),
              momento > ahora else { return nil }
        return momento
    }

    // MARK: - Céntimos

    static func centimos(_ monto: Double) -> Int64 { CuotasCalculo.cents(monto) }
    static func centimosAMonto(_ centimos: Int64) -> Double { Double(centimos) / 100 }

    private static func dias(desde: Date, hasta: Date, calendar: Calendar) -> Int {
        max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: desde), to: hasta).day ?? 0)
    }
}
