//
//  EditorDesdeElAviso.swift
//  Yala
//
//  «Ajustar a S/ X» del aviso «a punto de pasarte» (Presupuestos y avisos con IA 2.4, lote 4): el botón de la
//  notificación abre el editor del presupuesto con el monto y la regla escritos. No guarda nada solo: guarda la persona.
//

import Foundation

/// La petición del botón «Ajustar a S/ X», apuntada al tocarlo y consumida por el detalle del presupuesto al aparecer.
/// El detalle lo abre el enlace del aviso (`budgets/<uuid>`), como siempre; esto solo añade el editor encima.
@MainActor
final class EditorDesdeElAviso {
    static let shared = EditorDesdeElAviso()

    /// Como `BudgetAlertRouting.maxAge`: si el detalle no llega a abrirse (shell de solo grupos, intent caducado), la
    /// petición no puede abrir el editor horas después sin venir a cuento.
    static let maxAge: TimeInterval = 10 * 60

    private(set) var pendingBudgetID: UUID?
    private var requestedAt: Date?

    func pedir(_ budgetID: UUID, now: Date = .now) {
        pendingBudgetID = budgetID
        requestedAt = now
    }

    /// `true` una sola vez si la petición es de ESE presupuesto y no caducó. Una petición de otro presupuesto se queda.
    func consumir(para budgetID: UUID, now: Date = .now) -> Bool {
        guard let pendingBudgetID, pendingBudgetID == budgetID else { return false }
        defer {
            self.pendingBudgetID = nil
            requestedAt = nil
        }
        guard let requestedAt, now.timeIntervalSince(requestedAt) <= Self.maxAge else { return false }
        return true
    }

    /// Lo que el editor trae escrito: el monto del ajuste y la regla fija («Ajustar a S/ X» es un monto). Sobre un
    /// presupuesto que ya existe el editor solo lee el límite y la regla del prefill (`applyLimitPrefill`).
    /// `nil` sin ajuste vigente: el aviso no trae datos y el detalle se queda como hoy.
    nonisolated static func prefill(
        ajuste: Double?, nombre: String, periodo: BudgetPeriodType, now: Date = .now
    ) -> BudgetEditorPrefill? {
        guard let ajuste, ajuste.isFinite, ajuste > 0 else { return nil }
        return BudgetEditorPrefill(
            name: nombre, limit: ajuste, periodType: periodo, startDate: now, endDate: now,
            subcategoryIDs: [], alertThresholds: [],
            limitRule: LimiteDelPresupuesto.Regla.fijo.rawValue, limitRulePercent: nil)
    }
}
