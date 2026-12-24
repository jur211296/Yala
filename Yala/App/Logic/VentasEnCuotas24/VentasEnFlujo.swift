//
//  VentasEnFlujo.swift
//  Yala
//
//  Ventas en cuotas 2.4 en el Flujo de caja: cada cuota que falta cobrar es una entrada en su fecha, con lo que falta
//  de ella. El pago planificado de la venta lleva solo la cuota que toca (`amount` es lo que falta de ESA cuota), así
//  que proyectarlo como un pago mensual más repetiría ese importe en todos los meses: la venta sale de la proyección
//  genérica (`sinVentas`) y entra aquí. Una cuota atrasada se espera hoy: el dinero sigue por llegar.
//
//  «Me están devolviendo» sube la cuenta y no es ingreso, tampoco antes de cobrarse: sus cuotas van aparte
//  (`devoluciones`), como un préstamo con fecha por delante (`PrestamosEnFlujo.Fechado`). Mueven el cierre del mes y la
//  partida de saldo (`ventas`), donde ya cae la cuota cobrada.
//

import Foundation
import SwiftData

@MainActor
enum VentasEnFlujo {

    /// Los pagos planificados sin las ventas en cuotas.
    nonisolated static func sinVentas(_ payments: [ScheduledPayment]) -> [ScheduledPayment] {
        payments.filter { $0.saleTotal == nil }
    }

    /// Las cuotas por cobrar que cuentan como ingreso, dentro de `[desde, hasta]` y en la divisa del plan. Puro.
    static func ocurrencias(
        _ ventas: [VentaCuotasLogic.Venta], divisa: String, converter: any CurrencyConverting,
        hoy: Date, desde: Date, hasta: Date, calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        cuotas(ventas.filter { $0.modo == .ingreso }, divisa: divisa, converter: converter, hoy: hoy, desde: desde,
               hasta: hasta, calendar: calendar)
    }

    /// Las cuotas por cobrar de «Me están devolviendo»: entran al saldo, nunca a ingresos. Puro.
    static func devoluciones(
        _ ventas: [VentaCuotasLogic.Venta], divisa: String, converter: any CurrencyConverting,
        hoy: Date, desde: Date, hasta: Date, calendar: Calendar
    ) -> [PrestamosEnFlujo.Fechado] {
        cuotas(ventas.filter { $0.modo == .devolucion }, divisa: divisa, converter: converter, hoy: hoy, desde: desde,
               hasta: hasta, calendar: calendar).map {
            PrestamosEnFlujo.Fechado(dia: $0.day, importe: $0.flow.income, esAproximado: $0.isApproximate, esVenta: true)
        }
    }

    private static func cuotas(
        _ ventas: [VentaCuotasLogic.Venta], divisa: String, converter: any CurrencyConverting,
        hoy: Date, desde: Date, hasta: Date, calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        let inicioHoy = calendar.startOfDay(for: hoy)
        var out: [ProjectedFlowBuilder.Occurrence] = []
        for venta in ventas {
            for cuota in VentaCuotasLogic.calendario(venta, hoy: hoy, calendar: calendar) {
                guard VentaCuotasLogic.centimos(cuota.falta) > 0 else { continue }
                let dia = max(calendar.startOfDay(for: cuota.fecha), inicioHoy)
                guard dia >= desde, dia <= hasta, let mes = calendar.dateInterval(of: .month, for: dia)?.start
                else { continue }
                let importe = venta.moneda == divisa ? cuota.falta : NSDecimalNumber(
                    decimal: converter.convert(Decimal(cuota.falta), from: venta.moneda, to: divisa, on: dia)).doubleValue
                out.append(ProjectedFlowBuilder.Occurrence(
                    paymentID: venta.id, subcategoryID: nil, categoryID: nil, monthStart: mes, day: dia,
                    flow: ProjectedFlowCalculator.DayFlow(income: importe, expense: 0),
                    isApproximate: venta.moneda != divisa))
            }
        }
        return out
    }

    /// Lee las ventas y devuelve sus cuotas del horizonte: del inicio del mes en curso al último instante de `ultimoMes`.
    /// `filtro` es el de los demás pagos del plan, el mismo de «Al 30 tendrías»: cobrada en una cuenta que no suma, la
    /// cuota no mueve el saldo.
    static func ocurrencias(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting,
        ahora: Date, ultimoMes: Date, filtro: ProjectedFlowBuilder.PaymentFilter, calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        guard let (ventas, desde, hasta) = leer(
            context, ahora: ahora, ultimoMes: ultimoMes, calendar: calendar, cuenta: filtro.matches) else { return [] }
        return ocurrencias(ventas, divisa: divisa, converter: converter, hoy: ahora, desde: desde, hasta: hasta,
                           calendar: calendar)
    }

    /// Lo mismo para «Me están devolviendo», solo las que se cobran en una cuenta del saldo: solo mueven eso.
    static func devoluciones(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting, ahora: Date, ultimoMes: Date,
        cuentasDelSaldo: EntityFilter<PersistentIdentifier>, calendar: Calendar
    ) -> [PrestamosEnFlujo.Fechado] {
        guard let (ventas, desde, hasta) = leer(
            context, ahora: ahora, ultimoMes: ultimoMes, calendar: calendar,
            cuenta: { $0.account.map { cuentasDelSaldo.matches($0.persistentModelID) } ?? false })
        else { return [] }
        return devoluciones(ventas, divisa: divisa, converter: converter, hoy: ahora, desde: desde, hasta: hasta,
                            calendar: calendar)
    }

    private static func leer(
        _ context: ModelContext?, ahora: Date, ultimoMes: Date, calendar: Calendar,
        cuenta: (ScheduledPayment) -> Bool
    ) -> (ventas: [VentaCuotasLogic.Venta], desde: Date, hasta: Date)? {
        guard let context,
              let desde = calendar.dateInterval(of: .month, for: ahora)?.start,
              let fin = calendar.dateInterval(of: .month, for: ultimoMes)?.end else { return nil }
        let ventas = VentaCuotasService.ventas(context: context).filter { cuenta($0.payment) }.map(\.venta)
        return ventas.isEmpty ? nil : (ventas, desde, fin.addingTimeInterval(-1))
    }
}
