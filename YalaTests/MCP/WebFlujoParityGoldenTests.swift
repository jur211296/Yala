//
//  WebFlujoParityGoldenTests.swift
//  YalaTests / MCP
//
//  Golden de paridad del Flujo de caja para Yala web (rediseño, pieza 12): `mcp/test/golden/flujo-parity.json`.
//
//  Las entradas son filas de PostgREST escritas a mano. Este test las convierte en modelos con los mismos
//  `EntityApplyMap` del pull y las pasa por el código de producción, con el cableado de `CashFlowPlanViewModel.recalculate`:
//  `FlujoMotorMesEntrada`, `VentasEnFlujo` y `CashFlowProjectionCalculator.calculate`. `webapp/src/worker/lecturas/flujo.ts`
//  lee las mismas filas y `webapp/test/flujo.test.ts` exige las mismas cifras.
//
//  Qué NO entra: los préstamos con personas. La app guarda qué pago es un préstamo solo en el teléfono y no lo sube a la
//  nube, así que la web no los puede leer.
//
//  Todo es a las 12:00 UTC y con calendario UTC. Dos modos, como `MCPAppParityGoldenTests`: por defecto VERIFICA; con
//  `TEST_RUNNER_YALA_WRITE_MCP_GOLDENS=1` ESCRIBE los `expected`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Yala web · el Flujo de caja cuadra con la app (golden)", .serialized)
@MainActor
struct WebFlujoParityGoldenTests {

    private static var goldenURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // YalaTests/MCP/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz del repo
            .appendingPathComponent("mcp/test/golden/flujo-parity.json")
    }

    private static var writeMode: Bool {
        ProcessInfo.processInfo.environment["YALA_WRITE_MCP_GOLDENS"] == "1"
    }

    private static let tolerance = 1e-5

    private struct Golden: Decodable { let scenarios: [Scenario] }

    private struct Scenario: Decodable {
        let id: String
        let now: String
        let preferredCurrency: String
        /// «Grupos en el total» del Panel.
        let includeGroups: Bool
        /// Lo apagado en «Considerar a futuro».
        let excluded: [String]
        let rows: [String: [[String: WireValue]]]
    }

    private enum GoldenError: Error, CustomStringConvertible {
        case bad(String)
        var description: String { if case .bad(let m) = self { return m }; return "" }
    }

    // MARK: - Test

    @Test func theWebCashFlowGoldenMatchesTheApp() throws {
        let data = try Data(contentsOf: Self.goldenURL)
        let golden = try JSONDecoder().decode(Golden.self, from: data)
        guard var root = try JSONSerialization.jsonObject(with: data, options: [.mutableContainers]) as? [String: Any],
              var rawScenarios = root["scenarios"] as? [[String: Any]],
              rawScenarios.count == golden.scenarios.count
        else { throw GoldenError.bad("flujo-parity.json no tiene la forma esperada") }

        #expect(!golden.scenarios.isEmpty)
        let computed = try golden.scenarios.map(compute)

        if Self.writeMode {
            for i in rawScenarios.indices { rawScenarios[i]["expected"] = computed[i] }
            root["scenarios"] = rawScenarios
            let out = try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys, .withoutEscapingSlashes])
            try (out + Data("\n".utf8)).write(to: Self.goldenURL)
            return
        }

        for (i, scenario) in golden.scenarios.enumerated() {
            guard let expected = rawScenarios[i]["expected"], !(expected is NSNull) else {
                Issue.record("[\(scenario.id)] sin expected: genera el golden con TEST_RUNNER_YALA_WRITE_MCP_GOLDENS=1")
                continue
            }
            compare(computed[i], expected, path: scenario.id)
        }
    }

    // MARK: - Cálculo con el código de la app

    private func compute(_ scenario: Scenario) throws -> [String: Any] {
        let context = try makeTestContext()
        guard let now = ISO8601DateFormatter().date(from: scenario.now) else {
            throw GoldenError.bad("[\(scenario.id)] now no es ISO 8601")
        }
        // El de la app es `Calendar.current`, y `ScheduledPayment.dateKey` lo usa aunque se le pase otro: con UTC, los días
        // saltados se corrían uno. Las filas van a mediodía UTC, así que el día es el mismo en Lima y en el CI. La semana
        // empieza el lunes, que es lo que lee la web sin preferencia guardada.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.firstWeekday = 2

        // Orden de las referencias: primero los destinos, luego quien los apunta.
        let accounts = try apply(EntityApplyMap.account, scenario, "accounts", context)
        let categories = try apply(EntityApplyMap.category, scenario, "categories", context)
        _ = try apply(EntityApplyMap.subcategory, scenario, "subcategories", context)
        _ = try apply(EntityApplyMap.exchangeRate, scenario, "exchange_rates", context)
        let allPayments = try apply(EntityApplyMap.scheduledPayment, scenario, "scheduled_payments", context)
        let transactions = try apply(EntityApplyMap.transactionItem, scenario, "tx_items", context)
        let plans = try apply(EntityApplyMap.cashFlowPlan, scenario, "cashflow_plans", context)
        let lines = try apply(EntityApplyMap.cashFlowLine, scenario, "cashflow_lines", context)
        _ = try apply(EntityApplyMap.cashFlowOverride, scenario, "cashflow_overrides", context)
        try context.save()
        guard let plan = plans.first else { throw GoldenError.bad("[\(scenario.id)] sin plan") }

        let converter = CurrencyConverter()
        converter.setContext(context)
        let currency = scenario.preferredCurrency

        // El cableado de `CashFlowPlanViewModel.recalculate`, con el «ahora» del escenario.
        let payments = VentasEnFlujo.sinVentas(allPayments)
        let adjustment = GroupBridgeStatsAdjustment.build(from: transactions, context: context, converter: converter)
        let scope = FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: accounts, transactions: transactions, includeGroups: scenario.includeGroups)
        let balance = scope.map {
            FlujoMotorMesEntrada.FuenteSaldo(
                accounts: $0.accounts, transactions: $0.transactions, currencyCode: currency, converter: converter)
        }
        let start = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let lastMonth = calendar.date(byAdding: .month, value: plan.defaultMonthsAhead, to: start) ?? now
        let filter = scope.map {
            ProjectedFlowBuilder.PaymentFilter(accounts: EntityFilter(included: Set($0.accounts.map(\.persistentModelID))))
        } ?? .none
        let occurrences = FlujoMotorMesEntrada.ocurrencias(
            allTransactions: transactions, scheduledPayments: payments, paymentFilter: filter, currencyCode: currency,
            adjustment: adjustment, converter: converter, lastMonth: lastMonth, now: now, calendar: calendar
        ) + VentasEnFlujo.ocurrencias(
            context: context, divisa: currency, converter: converter, ahora: now, ultimoMes: lastMonth, filtro: filter,
            calendar: calendar)
        let repayments = scope == nil ? [] : VentasEnFlujo.devoluciones(
            context: context, divisa: currency, converter: converter, ahora: now, ultimoMes: lastMonth,
            cuentasDelSaldo: EntityFilter(included: Set((scope?.accounts ?? []).map(\.persistentModelID))),
            calendar: calendar)
        let projection = CashFlowProjectionCalculator.calculate(
            plan: plan, lines: lines.filter(\.isEnabled), transactions: scope?.transactions ?? transactions,
            allExpenseCategories: categories.filter { !$0.isIncome }, allIncomeCategories: categories.filter(\.isIncome),
            scheduledPayments: payments, monthsBack: plan.defaultMonthsBack, monthsAhead: plan.defaultMonthsAhead,
            currencyCode: currency, adjustment: adjustment, converter: converter, balance: balance,
            occurrences: occurrences, prestamosFechados: repayments, historyTransactions: transactions,
            excludedFutureFixed: Set(scenario.excluded), now: now, calendar: calendar)

        let categoryIDs = Dictionary(
            uniqueKeysWithValues: categories.map { ($0.persistentModelID, $0.syncID?.uuidString.lowercased() ?? "") })
        return [
            "saldo_hoy": orNull(balance?.saldoDeHoy(now)),
            "llevas": projection.months.first(where: \.isCurrent)
                .flatMap(CashFlowMonthSummaryLogic.spentShare(of:)).map { Double($0) as Any } ?? NSNull(),
            "aproximado": projection.isApproximate,
            "meses": projection.months.map { month($0, categoryIDs) },
        ]
    }

    private func month(_ m: CashFlowMonth, _ categoryIDs: [PersistentIdentifier: String]) -> [String: Any] {
        func rows(_ groups: [CashFlowCategoryGroup], _ lines: [CashFlowLineResult]) -> [String: Any] {
            var out: [String: Any] = [:]
            let grouped = Set(groups.flatMap(\.lineIDs))
            for g in groups {
                out["c:\(categoryIDs[g.categoryID] ?? "?")"] = [
                    "plan": round6(g.plannedAmount), "real": round6(g.realAmount),
                    "falta": round6(g.expectedAmount - g.realAmount),
                ]
            }
            for l in lines where !grouped.contains(l.lineID) {
                out["l:\(l.lineID.uuidString.lowercased())"] = [
                    "plan": round6(l.plannedAmount), "real": round6(l.realAmount ?? 0),
                    "falta": round6(l.expectedAmount - (l.realAmount ?? 0)),
                ]
            }
            return out
        }
        func others(_ o: CashFlowOtherResult?) -> Any {
            guard let o else { return NSNull() }
            var inside: [String: (real: Double, left: Double)] = [:]
            for item in o.items {
                let key = item.category.flatMap { categoryIDs[$0.persistentModelID] } ?? "n"
                let sum = inside[key] ?? (0, 0)
                inside[key] = (sum.real + item.realAmount, sum.left + item.scheduledAmount + item.projectedAmount)
            }
            return [
                "real": round6(o.realAmount ?? 0), "falta": round6(o.plannedAmount - (o.realAmount ?? 0)),
                "variable": round6(o.variableLeft),
                "dentro": inside.mapValues { ["real": round6($0.real), "falta": round6($0.left)] },
            ] as [String: Any]
        }
        let p = m.balanceAdjustment
        return [
            "mes": m.monthKey,
            "tipo": m.isPast ? "real" : m.isCurrent ? "hoy" : "estimado",
            "empieza": orNull(m.openingBalance),
            "entro": round6(m.realIncome), "falta_entrar": round6(m.incomeLeft),
            "salio": round6(m.realExpense), "falta_salir": round6(m.expenseLeft),
            "cierra": orNull(m.accumulatedBalance),
            "movio": p.map {
                [
                    "ajustes": round6($0.ajustes), "transferencias": round6($0.transferencias),
                    "grupos": round6($0.grupos), "ventas": round6($0.ventas), "cambio": round6($0.tipoDeCambio),
                ] as [String: Any]
            } ?? NSNull(),
            "ingresos": rows(m.incomeGroups, m.incomeLines),
            "gastos": rows(m.expenseGroups, m.expenseLines),
            "otros_ingresos": others(m.otherIncome),
            "otros_gastos": others(m.otherExpenses),
        ]
    }

    // MARK: - Filas → modelos por el camino del pull

    /// Columnas que el golden trae y que la app no aplica a propósito (como en `MCPAppParityGoldenTests`).
    private static let columnsWithoutApplier: Set<String> = ["sync_id", "local_day"]

    private func apply<M: PersistentModel>(
        _ entity: EntityApply<M>, _ scenario: Scenario, _ table: String, _ context: ModelContext
    ) throws -> [M] {
        try (scenario.rows[table] ?? []).map { row in
            guard case .string(let raw)? = row["sync_id"], let syncID = UUID(uuidString: raw) else {
                throw GoldenError.bad("[\(scenario.id)] \(table): fila sin sync_id válido")
            }
            let model = entity.make(context)
            entity.setSyncID(model, syncID)
            for (column, value) in row {
                if let applier = entity.appliers[column] {
                    try applier.apply(model, value, context)
                } else if !Self.columnsWithoutApplier.contains(column) {
                    Issue.record("[\(scenario.id)] \(table).\(column): la app no aplica esa columna")
                }
            }
            return model
        }
    }

    // MARK: - Utilidades

    private func orNull(_ v: Double?) -> Any { v.map { round6($0) as Any } ?? NSNull() }

    private func round6(_ v: Double) -> Double {
        guard v.isFinite else { return 0 }
        let r = (v * 1_000_000).rounded() / 1_000_000
        return r == 0 ? 0 : r  // sin «-0»
    }

    private func compare(_ got: Any?, _ want: Any?, path: String) {
        switch (got, want) {
        case (let g as [String: Any], let w as [String: Any]):
            for key in Set(g.keys).union(w.keys).sorted() { compare(g[key], w[key], path: "\(path).\(key)") }
        case (let g as [Any], let w as [Any]):
            guard g.count == w.count else {
                Issue.record("\(path): \(g.count) elementos, el golden tiene \(w.count)")
                return
            }
            for i in g.indices { compare(g[i], w[i], path: "\(path)[\(i)]") }
        case (let g as Bool, let w as NSNumber) where CFGetTypeID(w) == CFBooleanGetTypeID():
            #expect(g == w.boolValue, "\(path): la app da \(g), el golden \(w.boolValue)")
        case (let g as Double, let w as NSNumber):
            #expect(abs(g - w.doubleValue) <= Self.tolerance, "\(path): la app da \(g), el golden \(w.doubleValue)")
        case (let g as String, let w as String):
            #expect(g == w, "\(path): la app da \(g), el golden \(w)")
        case (is NSNull, is NSNull):
            break
        default:
            Issue.record("\(path): la app da \(String(describing: got)), el golden \(String(describing: want))")
        }
    }
}
