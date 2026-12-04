//
//  BandejaSugerenciaEnVivoTests.swift
//  YalaTests
//
//  Lote L09 (card «Bandeja: sugerir subcategoría y cuenta mientras editas la descripción de un pendiente», Jürgen
//  2-dic): escribir una descripción nueva cambia la sugerencia, una subcategoría elegida a mano no se pisa, la cuenta con
//  la que llegó el pendiente se conserva, y mientras se escribe no corre nada (medido).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct BandejaSugerenciaEnVivoTests {

    private typealias Logic = InboxLiveSuggestionLogic

    // MARK: - Subcategoría

    @Test("Una descripción nueva cambia la subcategoría deducida; una elegida a mano no se pisa")
    func subcategory_replacesTheDeduced_neverTheHandPicked() {
        #expect(Logic.subcategoryToApply(suggested: "farmacia", current: "suscripciones", chosenByHand: false) == "farmacia")
        #expect(Logic.subcategoryToApply(suggested: "farmacia", current: nil, chosenByHand: false) == "farmacia")
        #expect(Logic.subcategoryToApply(suggested: "farmacia", current: "regalos", chosenByHand: true) == nil)
        #expect(Logic.subcategoryToApply(suggested: "farmacia", current: "farmacia", chosenByHand: false) == nil)
        // Sin memoria para lo nuevo, se queda la que había.
        #expect(Logic.subcategoryToApply(suggested: String?.none, current: "suscripciones", chosenByHand: false) == nil)
    }

    // MARK: - Cuenta

    @Test("La cuenta de la fuente se conserva; solo se sugiere donde no hay cuenta o la puso la sugerencia")
    func account_onlyWhereThereIsNone() {
        #expect(Logic.accountToApply(suggested: "bcp", current: "apple-card", currentCameFromSuggestion: false,
                                     chosenByHand: false) == nil, "la cuenta con la que llegó el pendiente no se toca")
        #expect(Logic.accountToApply(suggested: "bcp", current: nil, currentCameFromSuggestion: false,
                                     chosenByHand: false) == "bcp")
        #expect(Logic.accountToApply(suggested: "bbva", current: "bcp", currentCameFromSuggestion: true,
                                     chosenByHand: false) == "bbva", "lo que puso la sugerencia lo cambia la siguiente")
        #expect(Logic.accountToApply(suggested: "bbva", current: "bcp", currentCameFromSuggestion: true,
                                     chosenByHand: true) == nil)
        #expect(Logic.accountToApply(suggested: String?.none, current: nil, currentCameFromSuggestion: false,
                                     chosenByHand: false) == nil)
    }

    @Test("La memoria de cuentas: al menos 2 registros y los 3 más recientes en la misma cuenta")
    func accountFromHistory_needsAgreement() {
        #expect(Logic.accountFromHistory(["bcp"]) == nil, "uno solo no es memoria")
        #expect(Logic.accountFromHistory(["bcp", "bcp"]) == "bcp")
        #expect(Logic.accountFromHistory(["bcp", "bcp", "bcp", "bbva"]) == "bcp", "lo viejo no cuenta")
        #expect(Logic.accountFromHistory(["bcp", "bbva", "bcp"]) == nil, "los recientes no coinciden")
        #expect(Logic.accountFromHistory([String]()) == nil)
    }

    @Test("Las descripciones se agrupan como la memoria de comercios, del registro más reciente al más viejo")
    func history_groupsByCanonicalNote_newestFirst() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let records: [Logic.Record<String>] = [
            .init(note: "Tambo", accountID: "bbva", date: now.addingTimeInterval(-3 * 86_400)),
            .init(note: "TAMBO+", accountID: "bcp", date: now),
            .init(note: "tambo ", accountID: "bcp", date: now.addingTimeInterval(-86_400)),
            .init(note: "  ", accountID: "bcp", date: now),
        ]
        let history = Logic.history(records)
        #expect(history[Logic.historyKey("Tambo")] == ["bcp", "bcp", "bbva"])
        #expect(history.count == 1, "una descripción vacía no entra")
        #expect(Logic.accountFromHistory(history[Logic.historyKey("tambo")] ?? []) == nil,
                "el tercero más reciente fue a otra cuenta: no hay memoria clara")
    }

    // MARK: - No frena la escritura

    @Test("Mientras se escribe no corre nada: la hoja espera a que la descripción quede quieta")
    func wiring_waitsForTheTypingToStop() throws {
        let observers = try source("Yala/App/Views/Inbox/InboxLiveSuggestionObservers.swift")
        #expect(observers.contains(".task(id: note) { await settle() }"), "cada tecla cancela la espera anterior")
        #expect(observers.contains("try await Task.sleep(for: InboxLiveSuggestionLogic.debounce)"))
        let sheet = try source("Yala/App/Views/Inbox/InboxDraftEditSheet.swift")
        #expect(!sheet.contains("onChange(of: note)"), "nada mira la memoria por tecla")
        #expect(sheet.contains("onSettled: applyLiveSuggestion"))
        #expect(Logic.debounce >= .milliseconds(250) && Logic.debounce <= .milliseconds(600))
    }

    /// Medido: lo que corre al quedarse quieta la descripción (la memoria de comercios con 500 comercios aprendidos, que
    /// es su tope de lectura, y la búsqueda de la cuenta) y lo que corre una vez al abrir (1.500 registros, el tope).
    @Test("La sugerencia tarda poco con la memoria llena (medido)")
    func measured_withAFullMemory() throws {
        let context = try makeTestContext()
        let category = Category(name: "Compras", colorHex: "#00FF00", isIncome: false)
        let subcategory = Subcategory(name: "Supermercado", category: category)
        context.insert(category)
        context.insert(subcategory)
        for index in 0..<500 {
            context.insert(MerchantMemory(merchantCanonical: "COMERCIO NUMERO \(index)", subcategory: subcategory,
                                          countApproved: 5, aliases: ["Comercio número \(index)"]))
        }
        try context.save()
        let service = MerchantMemoryService(modelContext: context)

        let clock = ContinuousClock()
        // Sin coincidencia exacta: el camino más caro (recorre los 500 con similitud).
        var lookups: [Duration] = []
        for text in ["Panaderia del barrio", "Ferreteria central", "Comercio numero 42x"] {
            lookups.append(clock.measure { _ = service.suggest(for: text, isExpense: true) })
        }

        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let records = (0..<Logic.historyFetchLimit).map { index in
            Logic.Record(note: "Comercio \(index % 300)", accountID: index % 4, date: now.addingTimeInterval(Double(-index) * 3_600))
        }
        var history: [String: [Int]] = [:]
        let build = clock.measure { history = Logic.history(records) }
        let accountLookup = clock.measure { _ = Logic.accountFromHistory(history[Logic.historyKey("Comercio 7")] ?? []) }

        print("BandejaSugerenciaEnVivo: memoria de comercios \(lookups) · armar memoria de cuentas \(build) · buscar cuenta \(accountLookup)")
        // Holgura para el runner del CI: lo que importa es que no corre por tecla (test de arriba).
        #expect(lookups.allSatisfy { $0 < .seconds(1) })
        #expect(build < .seconds(2))
        #expect(accountLookup < .milliseconds(50))
    }

    private func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }
}
