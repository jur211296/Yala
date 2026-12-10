//
//  PrestamosEnFlujo.swift
//  Yala
//
//  Préstamos con personas (2.4), criterio 7: el Flujo de caja enseña lo que falta devolver de un préstamo en su fecha
//  acordada, como un pago pendiente más, y deja de enseñarlo al saldarse. «Le presté» es dinero que entra; «Me prestó»,
//  dinero que sale. Sin fecha acordada no se proyecta (la maqueta lo deja fuera del «te queda»), y una fecha de un mes
//  ya cerrado tampoco: el préstamo sigue en «por cobrar», pero ese mes no proyecta nada.
//

import Foundation
import SwiftData

@MainActor
enum PrestamosEnFlujo {

    /// Las ocurrencias de los préstamos abiertos con fecha dentro del horizonte `[desde, hasta]` (los dos incluidos),
    /// en la divisa del plan. Puro: recibe los préstamos ya calculados.
    static func ocurrencias(
        _ prestamos: [PrestamosLogic.Prestamo], divisa: String, converter: any CurrencyConverting,
        desde: Date, hasta: Date, calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        prestamos.compactMap { prestamo in
            guard !prestamo.estaLiquidado, let fecha = prestamo.fechaAcordada, fecha >= desde, fecha <= hasta,
                  let mes = calendar.dateInterval(of: .month, for: fecha)?.start else { return nil }
            let enSuDivisa = PrestamosLogic.monto(prestamo.pendienteCentimos)
            let importe = prestamo.divisa == divisa ? enSuDivisa : NSDecimalNumber(
                decimal: converter.convert(Decimal(enSuDivisa), from: prestamo.divisa, to: divisa, on: fecha)).doubleValue
            let flujo = prestamo.sentido == .lePreste
                ? ProjectedFlowCalculator.DayFlow(income: importe, expense: 0)
                : ProjectedFlowCalculator.DayFlow(income: 0, expense: importe)
            return ProjectedFlowBuilder.Occurrence(
                paymentID: prestamo.id, subcategoryID: nil, categoryID: nil, monthStart: mes,
                day: calendar.startOfDay(for: fecha), flow: flujo, isApproximate: prestamo.divisa != divisa)
        }
    }

    /// Lee los préstamos del almacén (solo los grupos que tienen alguno) y devuelve sus ocurrencias del horizonte: del
    /// inicio del mes en curso al último instante de `ultimoMes`.
    static func ocurrencias(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting,
        ahora: Date, ultimoMes: Date, calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        guard let context,
              let desde = calendar.dateInterval(of: .month, for: ahora)?.start,
              let fin = calendar.dateInterval(of: .month, for: ultimoMes)?.end else { return [] }
        let hasta = fin.addingTimeInterval(-1)
        do {
            let marcados = try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.isLoan }))
                .filter { !$0.isDeleted }
            guard !marcados.isEmpty else { return [] }
            var prestamos: [PrestamosLogic.Prestamo] = []
            for zona in Set(marcados.map(\.groupZoneID)) {
                let delGrupo = try context.fetch(FetchDescriptor<SplitSettlement>(
                    predicate: #Predicate { $0.groupZoneID == zona }))
                let miembros = try context.fetch(FetchDescriptor<SplitMember>(
                    predicate: #Predicate { $0.groupZoneID == zona }, sortBy: [SortDescriptor(\.joinedAt)]))
                // Vistos desde el usuario (identidad resuelta), con la fecha acordada: el sentido y la fecha deciden
                // si es entrada o salida y en qué día cae.
                guard let yo = GroupExpenseService.resolveCurrentUserMember(from: miembros) else { continue }
                let persona = Set(miembros.filter { $0.id != yo.id }.map { $0.id.uuidString })
                prestamos += PrestamosLogic.prestamos(PrestamosFichaDatos.pagos(
                    settlements: delGrupo, myMemberID: yo.id.uuidString, personMemberIDs: persona))
            }
            return ocurrencias(prestamos, divisa: divisa, converter: converter, desde: desde, hasta: hasta,
                               calendar: calendar)
        } catch {
            #if DEBUG
            print("PrestamosEnFlujo: Error fetching settlements: \(error)")
            #endif
            return []
        }
    }
}
