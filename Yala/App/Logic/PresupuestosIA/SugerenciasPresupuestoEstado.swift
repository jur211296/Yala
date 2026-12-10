//
//  SugerenciasPresupuestoEstado.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (punto 6): «Ahora no» y «Usar S/ X». La IA solo sugiere: nada cambia sin el
//  toque de la persona, y lo que se pospone no vuelve hasta el mes siguiente («No te lo vuelvo a proponer hasta enero»).
//

import Foundation
import SwiftData

/// Lo pospuesto con «Ahora no», por id de candidata (`CandidataPresupuesto.id`). En este teléfono (App Group).
struct SugerenciasPospuestas {
    static let clave = "presupuestosIA.pospuestas"

    var defaults: UserDefaults = Ajustes24Almacen.defaults

    private func leer() -> [String: Date] {
        (defaults.dictionary(forKey: Self.clave) as? [String: Date]) ?? [:]
    }

    /// «Ahora no»: no se vuelve a proponer hasta el día 1 del mes siguiente a `now`.
    func posponer(_ id: String, now: Date = .now, calendar calendarioPedido: Calendar? = nil) {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        var todas = leer()
        todas[id] = Self.hasta(now: now, calendar: calendar)
        // Lo ya vencido se va: la lista no crece.
        todas = todas.filter { $0.value > now }
        defaults.set(todas, forKey: Self.clave)
    }

    func estaPospuesta(_ id: String, now: Date = .now) -> Bool {
        guard let hasta = leer()[id] else { return false }
        return now < hasta
    }

    /// El primer instante del mes siguiente: el mes de «hasta enero».
    static func hasta(now: Date, calendar calendarioPedido: Calendar? = nil) -> Date {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        let inicio = calendar.dateInterval(of: .month, for: now)?.start ?? now
        return calendar.date(byAdding: .month, value: 1, to: inicio) ?? now
    }
}

/// Aplicar una propuesta. Es lo ÚNICO que cambia un límite o crea un presupuesto en este lote, y solo lo llama un toque
/// de la persona («Usar», «Crear N y ajustar M»).
enum AplicarSugerencia {

    /// «Usar S/ X»: el límite cambia desde el mes en curso. El de antes queda apuntado para los meses pasados
    /// (`LimitesAnterioresDelPresupuesto`), que así no cambian en lo que calcula este lote.
    static func usar(_ monto: Double, en budget: Budget, context: ModelContext, now: Date = .now,
                     calendar calendarioPedido: Calendar? = nil,
                     limites limitesPedidos: LimitesAnterioresDelPresupuesto? = nil) -> Bool {
        let limites = limitesPedidos ?? LimitesAnterioresDelPresupuesto()
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard monto > 0, monto.isFinite, !budget.isDeleted else { return false }
        let anterior = budget.limitAmount
        guard anterior != monto else { return true }
        budget.limitAmount = monto
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("AplicarSugerencia: Error: \(error)")
            #endif
            budget.limitAmount = anterior
            return false
        }
        limites.apuntar(budget.id, anterior: anterior, cambiaDesde: now, calendar: calendar)
        return true
    }

    /// «Crear N y ajustar M»: crea los presupuestos nuevos marcados (mensuales, de su subcategoría) y ajusta los
    /// límites marcados. Devuelve cuántos de cada uno salieron.
    static func aplicar(_ marcadas: [CandidataPresupuesto], context: ModelContext, now: Date = .now,
                        calendar calendarioPedido: Calendar? = nil,
                        limites limitesPedidos: LimitesAnterioresDelPresupuesto? = nil) -> (creados: Int, ajustados: Int) {
        let limites = limitesPedidos ?? LimitesAnterioresDelPresupuesto()
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        var creados = 0
        var ajustados = 0
        for c in marcadas {
            switch c.clase {
            case .ajuste:
                guard let id = c.budgetID else { continue }
                let descriptor = FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.id == id })
                do {
                    if let budget = try context.fetch(descriptor).first,
                       usar(c.monto, en: budget, context: context, now: now, calendar: calendar, limites: limites) {
                        ajustados += 1
                    }
                } catch {
                    #if DEBUG
                    print("AplicarSugerencia: Error: \(error)")
                    #endif
                }
            case .nuevo:
                guard let subID = c.subcategoryID else { continue }
                let descriptor = FetchDescriptor<Subcategory>(predicate: #Predicate<Subcategory> { $0.shortcutID == subID })
                do {
                    guard let sub = try context.fetch(descriptor).first else { continue }
                    let budget = Budget(currencyCode: c.currencyCode, limitAmount: c.monto, name: c.nombre,
                                        periodType: BudgetPeriodType.monthly.rawValue, createdAt: now)
                    context.insert(budget)
                    budget.setFilters(accounts: [], subcategories: [sub], tags: [])
                    try context.save()
                    creados += 1
                } catch {
                    #if DEBUG
                    print("AplicarSugerencia: Error: \(error)")
                    #endif
                }
            }
        }
        return (creados, ajustados)
    }
}
