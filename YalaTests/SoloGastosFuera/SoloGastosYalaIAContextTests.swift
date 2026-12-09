//
//  SoloGastosYalaIAContextTests.swift
//  YalaTests
//
//  Lote D de «Solo gastos» (C6, auditoría 2.4). Con el modo, Yala IA sabe que la persona solo sigue sus gastos y no
//  recibe ingresos ni saldos: el contexto los quita (no los pone a cero, que el modelo leería como «no ganas nada») y
//  el prompt lleva una regla propia. Sin el modo, el JSON y el prompt salen como siempre.
//

import Foundation
import OpenAI
import SwiftData
import Testing

@testable import Yala

#if DEBUG

@Suite("Solo gastos · Yala IA sin ingresos ni saldos", .serialized)
@MainActor
struct SoloGastosYalaIAContextTests {

    private let calendar = Calendar.current

    /// Un mediodía de un día 15, fijo: lejos de los bordes de mes y de día, y sin depender del reloj.
    private var midMonthNoon: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12)) ?? .distantPast
    }

    /// Un sueldo, dos gastos y un pago programado de ingreso y otro de gasto, en el mes en curso.
    private func seed(_ ctx: ModelContext, now: Date) throws {
        let account = makeTestAccount(context: ctx, name: "Principal")
        let food = makeTestCategory(context: ctx, name: "Comida")
        let market = makeTestSubcategory(context: ctx, name: "Mercado", category: food)
        let salary = makeTestCategory(context: ctx, name: "Sueldo", isIncome: true)
        let payroll = makeTestSubcategory(context: ctx, name: "Planilla", category: salary)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        _ = makeTestTransaction(
            context: ctx, amount: 4200, date: yesterday, account: account, category: salary, subcategory: payroll)
        _ = makeTestTransaction(
            context: ctx, amount: -120, date: yesterday, account: account, category: food, subcategory: market)
        _ = makeTestTransaction(
            context: ctx, amount: -80, date: now, account: account, category: food, subcategory: market)
        try ctx.save()
    }

    private func build(_ ctx: ModelContext, now: Date, expensesOnly: Bool?) -> FullFinancialContext {
        let builder = FullFinancialContextBuilder()
        if let expensesOnly {
            return builder.build(
                modelContext: ctx, currencyCode: "PEN", currencyDisplay: "S/", converter: MockCurrencyConverter(),
                language: "es-419", country: "PE", includeAnomalies: false, includeGroupsInTotal: true,
                includeGroupTransactionsInStats: true, expensesOnly: expensesOnly, now: now)
        }
        return builder.build(
            modelContext: ctx, currencyCode: "PEN", currencyDisplay: "S/", converter: MockCurrencyConverter(),
            language: "es-419", country: "PE", includeAnomalies: false, includeGroupsInTotal: true,
            includeGroupTransactionsInStats: true, now: now)
    }

    private func object(_ json: String) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    /// Todas las claves del JSON, a cualquier profundidad.
    private func allKeys(_ value: Any) -> Set<String> {
        if let dict = value as? [String: Any] {
            return dict.reduce(into: Set(dict.keys)) { $0.formUnion(allKeys($1.value)) }
        }
        if let array = value as? [Any] {
            return array.reduce(into: Set<String>()) { $0.formUnion(allKeys($1)) }
        }
        return []
    }

    // MARK: - Con el modo

    @Test func expensesOnly_leavesNoIncomeNorBalanceKeyAnywhere() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)

        let json = try build(ctx, now: now, expensesOnly: true).toJSONString()
        let keys = allKeys(try object(json))

        let leaked = keys.filter { key in
            ["income", "balance", "saving"].contains { key.contains($0) }
        }
        #expect(leaked.isEmpty, "claves de ingresos o saldos con el modo: \(leaked.sorted())")
        #expect(!json.contains("Sueldo"), "el nombre de la categoría de ingreso no viaja")
        #expect(!json.contains("Planilla"))
    }

    @Test func expensesOnly_keepsTheSpendingUntouched() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)

        let normal = build(ctx, now: now, expensesOnly: false)
        let onlyExpenses = build(ctx, now: now, expensesOnly: true)

        #expect(onlyExpenses.periods.currentMonth.expense == 200)
        #expect(onlyExpenses.periods.currentMonth.expense == normal.periods.currentMonth.expense)
        #expect(onlyExpenses.categories.map(\.name) == normal.categories.map(\.name))
        let month = try #require(
            try object(onlyExpenses.toJSONString())["periods"] as? [String: Any])["current_month"] as? [String: Any]
        #expect((month?["expense"] as? Double) == 200)
    }

    @Test func expensesOnly_saysSoInTheMetadata() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)

        let metadata = try #require(
            try object(build(ctx, now: now, expensesOnly: true).toJSONString())["metadata"] as? [String: Any])
        #expect((metadata["expenses_only"] as? Bool) == true)
    }

    /// La caché de 60 s no puede devolver el contexto de un modo al otro: la persona cambia el modo y pregunta.
    @Test func cache_doesNotServeOneModeToTheOther() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)
        let builder = FullFinancialContextBuilder()
        func run(_ expensesOnly: Bool) -> FullFinancialContext {
            builder.build(
                modelContext: ctx, currencyCode: "PEN", currencyDisplay: "S/", converter: MockCurrencyConverter(),
                language: "es-419", country: "PE", includeAnomalies: false, includeGroupsInTotal: true,
                includeGroupTransactionsInStats: true, expensesOnly: expensesOnly, now: now)
        }

        #expect(run(false).metadata.expensesOnly != true)
        #expect(run(true).metadata.expensesOnly == true)
        #expect(run(false).metadata.expensesOnly != true)
    }

    // MARK: - Sin el modo, nada cambia

    @Test func normalMode_isTheSameJSONAsWithoutTheParameter() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)

        let implicit = try build(ctx, now: now, expensesOnly: nil).toJSONString()
        let explicit = try build(ctx, now: now, expensesOnly: false).toJSONString()

        #expect(implicit == explicit)
        #expect(!implicit.contains("expenses_only"), "sin el modo la clave no aparece")
        let root = try object(implicit)
        #expect(root["balances"] != nil)
        #expect(root["income_categories"] != nil)
        let month = (root["periods"] as? [String: Any])?["current_month"] as? [String: Any]
        #expect((month?["income"] as? Double) == 4200)
        #expect(month?["balance"] != nil)
        #expect(implicit.contains("Sueldo"))
    }

    // MARK: - El prompt

    @Test func prompt_carriesTheRuleOnlyWithTheMode() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)
        let service = ChatAssistantService.shared
        func systemPrompt(_ expensesOnly: Bool) throws -> String {
            let query = try service.makeAskQuery(
                context: build(ctx, now: now, expensesOnly: expensesOnly), turns: [], question: "¿Cuánto dinero tengo?",
                language: "es-419", country: "PE", currencyCode: "PEN", currencyDisplay: "S/", now: now)
            let body = try #require(
                try JSONSerialization.jsonObject(with: JSONEncoder().encode(query)) as? [String: Any])
            let messages = try #require(body["messages"] as? [[String: Any]])
            return try #require(messages.first?["content"] as? String)
        }

        let withMode = try systemPrompt(true)
        let without = try systemPrompt(false)
        #expect(withMode.contains(ChatAssistantService.expensesOnlyRuleMarker))
        #expect(!without.contains(ChatAssistantService.expensesOnlyRuleMarker))
        #expect(!without.contains("Solo gastos"))
    }

    /// H1 del barrido de 2.3.1: a «¿Cuánto dinero tengo?» con el modo, Yala IA explicaba el modo y no daba lo gastado.
    /// La regla pide empezar por lo gastado del mes y nombra el campo, y ese campo viaja en el mismo prompt con su cifra.
    @Test func cuantoDineroTengo_laReglaPideLoGastadoYLaCifraViaja() throws {
        let ctx = try makeTestContext()
        let now = midMonthNoon
        try seed(ctx, now: now)
        let query = try ChatAssistantService.shared.makeAskQuery(
            context: build(ctx, now: now, expensesOnly: true), turns: [], question: "¿Cuánto dinero tengo?",
            language: "es-419", country: "PE", currencyCode: "PEN", currencyDisplay: "S/", now: now)
        let body = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(query)) as? [String: Any])
        let prompt = try #require((body["messages"] as? [[String: Any]])?.first?["content"] as? String)

        let rule = ChatAssistantService.expensesOnlyRule
        #expect(prompt.contains(rule))
        #expect(rule.contains("cuánto dinero tiene"))
        #expect(rule.contains("`periods.current_month.expense`"))
        #expect(rule.contains("Nunca contestes solo con la explicación del modo"))
        // La pregunta del saldo empieza por la cifra, y la explicación del modo va después.
        let spent = try #require(rule.range(of: "lo que lleva gastado este mes"))
        let explain = try #require(rule.range(of: "su saldo lo ve desactivando el modo"))
        #expect(spent.lowerBound < explain.lowerBound)

        let month = try #require(
            try object(build(ctx, now: now, expensesOnly: true).toJSONString())["periods"] as? [String: Any])["current_month"]
            as? [String: Any]
        #expect((month?["expense"] as? Double) == 200)
        #expect(month?["income"] == nil)
    }

    // MARK: - Cableado

    /// El chat lee el modo del mismo sitio que el registro por chat (App Group) y se lo pasa al contexto.
    @Test func askFlow_passesTheModeToTheContext() throws {
        let source = try String(contentsOf: Self.repoFile("Yala/Services/ChatAssistantService.swift"), encoding: .utf8)
        let start = try #require(source.range(of: "private func runAskFlow("))
        let end = try #require(source.range(of: "func makeAskQuery(", range: start.upperBound..<source.endIndex))
        let body = String(source[start.upperBound..<end.lowerBound])
        #expect(body.contains("AppPreferences.Keys.expensesOnlyMode"))
        #expect(body.contains("expensesOnly: expensesOnly"))
    }

    private static func repoFile(_ path: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(path)
    }
}

#endif
