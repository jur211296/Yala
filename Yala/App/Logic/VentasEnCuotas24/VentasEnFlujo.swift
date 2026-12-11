//
//  VentasEnFlujo.swift
//  Yala
//
//  Ventas en cuotas 2.4 en el Flujo de caja: cada cuota que falta cobrar es una entrada en su fecha, con lo que falta
//  de ella. El pago planificado de la venta lleva solo la cuota que toca (`amount` es lo que falta de ESA cuota), así
//  que proyectarlo como un pago mensual más repetiría ese importe en todos los meses: la venta sale de la proyección
//  genérica (`sinVentas`) y entra aquí. Una cuota atrasada se espera hoy: el dinero sigue por llegar.
//

import Foundation
import SwiftData

@MainActor
enum VentasEnFlujo {

    /// Los pagos planificados sin las ventas en cuotas.
    nonisolated static func sinVentas(_ payments: [ScheduledPayment]) -> [ScheduledPayment] {
        payments.filter { $0.saleTotal == nil }
    }

    /// Las cuotas por cobrar dentro de `[desde, hasta]`, en la divisa del plan. Puro.
    static func ocurrencias(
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
    static func ocurrencias(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting,
        ahora: Date, ultimoMes: Date, calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        guard let context,
              let desde = calendar.dateInterval(of: .month, for: ahora)?.start,
              let fin = calendar.dateInterval(of: .month, for: ultimoMes)?.end else { return [] }
        let ventas = VentaCuotasService.ventas(context: context).map(\.venta)
        guard !ventas.isEmpty else { return [] }
        return ocurrencias(ventas, divisa: divisa, converter: converter, hoy: ahora, desde: desde,
                           hasta: fin.addingTimeInterval(-1), calendar: calendar)
    }
}
