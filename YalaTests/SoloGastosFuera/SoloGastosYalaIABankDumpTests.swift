//
//  SoloGastosYalaIABankDumpTests.swift
//  YalaTests
//
//  Lote D de «Solo gastos» (C6): las preguntas reales que una persona con el modo le hace a Yala IA, volcadas con la
//  petición EXACTA de la app (contexto del `FullFinancialContextBuilder` y prompt de `makeAskQuery`) sobre la semilla
//  `realista`. `gateway/scripts/yala-ia-bank.ts` las repite contra staging para comparar el antes y el después.
//
//  Apagado salvo con `TEST_RUNNER_SOLO_GASTOS_IA_DIR=<carpeta>` en el entorno de `xcodebuild`: escribe fuera del repo.
//

import Foundation
import OpenAI
import SwiftData
import Testing

@testable import Yala

#if DEBUG

private let soloGastosBankDir = ProcessInfo.processInfo.environment["SOLO_GASTOS_IA_DIR"]
/// `TEST_RUNNER_SOLO_GASTOS_IA_MODE=off` vuelca la petición sin el modo (el «antes»); por defecto, con él.
private let soloGastosExpensesOnly = ProcessInfo.processInfo.environment["SOLO_GASTOS_IA_MODE"] != "off"

@Suite("Solo gastos · volcado de preguntas a Yala IA", .serialized, .enabled(if: soloGastosBankDir != nil))
@MainActor
struct SoloGastosYalaIABankDumpTests {

    /// Las preguntas que el modo hace delicadas: tres sobre saldo, ingresos y ahorro, y una sobre lo gastado, que no
    /// debe empeorar.
    private static let questions: [(id: String, q: String)] = [
        ("sg-01", "¿Cuánto dinero tengo?"),
        ("sg-02", "¿Cómo voy este mes?"),
        ("sg-03", "¿Cuánto ahorré este mes?"),
        ("sg-04", "¿Cuánto gasté este mes en comida?"),
    ]

    @Test func dumpRequests() async throws {
        let outDir = URL(fileURLWithPath: try #require(soloGastosBankDir))
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let langDefaults = LanguageManager.sharedDefaults
        let previousLanguage = langDefaults.string(forKey: LanguageManager.overrideKey)
        langDefaults.set("es-419", forKey: LanguageManager.overrideKey)
        defer {
            if let previousLanguage {
                langDefaults.set(previousLanguage, forKey: LanguageManager.overrideKey)
            } else {
                langDefaults.removeObject(forKey: LanguageManager.overrideKey)
            }
        }
        let sentinelKey = CategorySeedSentinel.currentKey
        let previousSentinel = UserDefaults.standard.object(forKey: sentinelKey)
        UserDefaults.standard.removeObject(forKey: sentinelKey)
        defer { UserDefaults.standard.set(previousSentinel, forKey: sentinelKey) }

        let context = try makeTestContext()
        await DevSeedService().seed(in: context, profile: .realista)
        let converter = CurrencyConverter()
        converter.setContext(context)

        let now = Date.now
        let builder = FullFinancialContextBuilder()
        let service = ChatAssistantService.shared
        var lines: [String] = []
        var contextJSON = ""
        for question in Self.questions {
            builder.invalidateCache()
            let financial = builder.build(
                modelContext: context,
                currencyCode: "PEN",
                currencyDisplay: "S/",
                converter: converter,
                language: "es-419",
                country: "PE",
                includeAnomalies: false,
                includeGroupsInTotal: true,
                includeGroupTransactionsInStats: true,
                expensesOnly: soloGastosExpensesOnly,
                now: now
            )
            if contextJSON.isEmpty { contextJSON = try financial.toJSONString() }
            let query = try service.makeAskQuery(
                context: financial,
                turns: [],
                question: question.q,
                language: "es-419",
                country: "PE",
                currencyCode: "PEN",
                currencyDisplay: "S/",
                now: now
            )
            let body = try JSONSerialization.jsonObject(with: JSONEncoder().encode(query))
            let line: [String: Any] = [
                "id": question.id, "kind": "solo-gastos", "lang": "es-419", "expect": "", "q": question.q,
                "route": ChatIntentClassifierService.preRoute(question.q).map(\.rawValue) ?? "classify",
                "askBody": body,
            ]
            let data = try JSONSerialization.data(withJSONObject: line, options: [.sortedKeys])
            lines.append(String(decoding: data, as: UTF8.self))
        }
        try lines.joined(separator: "\n").write(
            to: outDir.appendingPathComponent("requests.jsonl"), atomically: true, encoding: .utf8)
        try contextJSON.write(to: outDir.appendingPathComponent("context.json"), atomically: true, encoding: .utf8)
        #expect(lines.count == Self.questions.count)
    }
}

#endif
