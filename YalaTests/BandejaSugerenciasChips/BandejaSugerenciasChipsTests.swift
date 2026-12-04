//
//  BandejaSugerenciasChipsTests.swift
//  YalaTests
//
//  Bandeja · chips de descripciones anteriores al editar un pendiente, como en Nuevo registro (pedido de Jürgen,
//  3-dic-2026): salen y se ordenan igual que en Nuevo registro, solo del lado del pendiente; un chip elegido no vuelve a
//  proponerse; tocarlo pone su texto y la subcategoría en que coinciden tus registros; transferencias y ajustes de saldo
//  nunca salen. Y el índice, leído una vez al abrir, no frena la escritura (medido).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Bandeja · chips de descripción", .serialized)
struct BandejaSugerenciasChipsTests {

    private typealias Chips = InboxDescriptionChipsLogic

    private let base = Date(timeIntervalSince1970: 1_780_000_000)
    private func at(_ days: Int) -> Date { base.addingTimeInterval(Double(days) * 86_400) }

    private var rows: [(note: String, date: Date, isIncome: Bool)] {
        [
            ("Junta: Reserva Campo", at(1), false), ("Junta: Reserva Campo", at(2), false),
            ("Junta: Adelanto Parrillero", at(5), false),
            ("Junta: Pelota", at(3), false),
            ("Uber", at(1), false), ("Uber Eats", at(9), false),
            ("Junta: cuota recibida", at(4), true),
            ("Sueldo", at(7), true),
        ]
    }

    private var index: [DescriptionSuggestionEntry] { DescriptionSuggestionLogic.buildIndex(rows: rows) }

    // MARK: - Los mismos chips que Nuevo registro

    @Test("Salen y se ordenan igual que en Nuevo registro: empieza-por, lo más usado y lo más reciente")
    func chips_sameAsNewRecord() {
        for query in ["ju", "Junta:", "junta: a", "ub", "pel", "ta", "x"] {
            // Lo que pinta Nuevo registro para un gasto (`NewTransactionViewModel.descriptionSuggestions`).
            let newRecord = DescriptionSuggestionLogic.suggestions(for: query, isIncome: false, in: index)
            #expect(Chips.chips(note: query, isExpense: true, picked: nil, index: index) == newRecord, "«\(query)»")
            let newRecordIncome = DescriptionSuggestionLogic.suggestions(for: query, isIncome: true, in: index)
            #expect(Chips.chips(note: query, isExpense: false, picked: nil, index: index) == newRecordIncome)
        }
        // El caso de la captura de Jürgen: «Junta: Reserva Campo» (2 veces) antes que las de 1 vez, y entre esas la
        // más reciente primero.
        #expect(Chips.chips(note: "Junta:", isExpense: true, picked: nil, index: index)
                == ["Junta: Reserva Campo", "Junta: Adelanto Parrillero", "Junta: Pelota"])
    }

    @Test("Solo del lado del pendiente: un gasto no propone ingresos ni al revés")
    func chips_onlyTheDraftsSide() {
        #expect(Chips.chips(note: "junta", isExpense: true, picked: nil, index: index)
                .allSatisfy { $0 != "Junta: cuota recibida" })
        #expect(Chips.chips(note: "junta", isExpense: false, picked: nil, index: index) == ["Junta: cuota recibida"])
    }

    @Test("Sin coincidencias, o con una letra, no hay chips")
    func chips_noneWithoutMatches() {
        #expect(Chips.chips(note: "zz", isExpense: true, picked: nil, index: index).isEmpty)
        #expect(Chips.chips(note: "j", isExpense: true, picked: nil, index: index).isEmpty)
        #expect(Chips.chips(note: "ju", isExpense: true, picked: nil, index: []).isEmpty)
    }

    @Test("El chip elegido no vuelve a proponerse mientras la descripción siga siendo ese texto")
    func chips_pickedHidesUntilTheTextChanges() {
        let picked = "Junta: Reserva"
        #expect(Chips.chips(note: picked, isExpense: true, picked: picked, index: index).isEmpty)
        // Si sigue escribiendo, vuelven las que casan con lo nuevo.
        #expect(!Chips.chips(note: "Junta: Res", isExpense: true, picked: picked, index: index).isEmpty)
    }

    @Test("Transferencias y ajustes de saldo nunca salen")
    func chips_neverTransfersOrAdjustments() {
        let account = Account(name: "A", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "bank")
        let expense = TransactionItem(date: at(1), amount: -10, currencyCode: "PEN", note: "Pasaje Lima", account: account)
        var records = [expense]
        for (type, note) in [(TransactionItem.adjustmentTypeTransfer, "Pasar a ahorros"),
                             ("adjustment", "Pasaje ajuste"), ("initial_balance", "Pasaje inicial"),
                             (TransactionItem.adjustmentTypeReceivable, "Pasaje por cobrar")] {
            let tx = TransactionItem(date: at(2), amount: -10, currencyCode: "PEN", note: note, account: account)
            tx.balanceAdjustmentType = type
            records.append(tx)
        }
        let idx = DescriptionSuggestionLogic.buildIndex(from: records)
        #expect(Chips.chips(note: "pas", isExpense: true, picked: nil, index: idx) == ["Pasaje Lima"])
        #expect(Chips.chips(note: "pas", isExpense: false, picked: nil, index: idx).isEmpty)
    }

    // MARK: - Lo que pone un chip

    @Test("Un chip aplicado deja la misma descripción y la subcategoría en que coinciden tus registros")
    func pick_fillsTheTextAndTheRecordsSubcategory() {
        let consensus: [String: DescriptionAutofillConsensus<String>] = DescriptionAutofillLogic.index(rows: [
            ("Junta: Reserva Campo", false, DescriptionAutofillSample(account: "bcp", subcategory: "deporte", tags: [])),
            ("junta: reserva campo", false, DescriptionAutofillSample(account: "bcp", subcategory: "deporte", tags: [])),
            ("Junta: Pelota", false, DescriptionAutofillSample(account: "bcp", subcategory: "deporte", tags: [])),
            ("Junta: Pelota", false, DescriptionAutofillSample(account: "bcp", subcategory: "regalos", tags: [])),
        ])
        let chip = Chips.chips(note: "Junta:", isExpense: true, picked: nil, index: index)[0]
        #expect(chip == "Junta: Reserva Campo")
        // Mismo texto exacto, con su grafía.
        #expect(Chips.subcategoryFromRecords(note: chip, isExpense: true, in: consensus) == "deporte")
        // Sin acuerdo, nada; y del otro lado, tampoco.
        #expect(Chips.subcategoryFromRecords(note: "Junta: Pelota", isExpense: true, in: consensus) == nil)
        #expect(Chips.subcategoryFromRecords(note: chip, isExpense: false, in: consensus) == nil)
        // La regla del lote L09 manda sobre lo que se pone: lo elegido a mano no se pisa.
        #expect(InboxLiveSuggestionLogic.subcategoryToApply(suggested: "deporte", current: nil, chosenByHand: false)
                == "deporte")
        #expect(InboxLiveSuggestionLogic.subcategoryToApply(suggested: "deporte", current: "comida", chosenByHand: true)
                == nil)
    }

    @Test("La cuenta de un chip sigue la regla del L09: la de la fuente no se toca")
    func pick_keepsTheSourceAccount() {
        let history = InboxLiveSuggestionLogic.history([
            .init(note: "Junta: Reserva Campo", accountID: "bcp", date: at(3)),
            .init(note: "Junta: Reserva Campo", accountID: "bcp", date: at(2)),
        ])
        let remembered = InboxLiveSuggestionLogic.accountFromHistory(
            history[InboxLiveSuggestionLogic.historyKey("Junta: Reserva Campo")] ?? [])
        #expect(remembered == "bcp")
        #expect(InboxLiveSuggestionLogic.accountToApply(
            suggested: remembered, current: nil, currentCameFromSuggestion: false, chosenByHand: false) == "bcp")
        #expect(InboxLiveSuggestionLogic.accountToApply(
            suggested: remembered, current: "apple-card", currentCameFromSuggestion: false, chosenByHand: false) == nil)
    }

    @Test("La lectura al abrir cubre los chips (1.000, como Nuevo registro) y la memoria de cuentas del L09")
    func fetch_coversBothIndexes() {
        #expect(Chips.indexRecordLimit == 1_000)
        #expect(Chips.fetchLimit >= InboxLiveSuggestionLogic.historyFetchLimit)
        #expect(Chips.fetchLimit >= Chips.indexRecordLimit)
    }

    // MARK: - Medido: no frena la escritura

    @Test("Con 1.500 registros, leer y armar el índice cabe al abrir y cada tecla tarda menos de un fotograma")
    func performance_indexOnceAndCheapPerKeystroke() throws {
        let context = try makeTestContext()
        let account = Account(name: "BCP", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "bank")
        context.insert(account)
        let words = ["Junta", "Uber", "Mercado", "Farmacia", "Café", "Pasaje", "Cine", "Luz", "Agua", "Gym"]
        for i in 0..<1_500 {
            let note = "\(words[i % words.count]) \(i % 700)"
            context.insert(TransactionItem(date: at(-i), amount: -Double(i % 90 + 1), currencyCode: "PEN",
                                           note: note, account: account))
        }
        try context.save()

        let clock = ContinuousClock()
        var index: [DescriptionSuggestionEntry] = []
        let openCost = try clock.measure {
            var descriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate<TransactionItem> { $0.note != nil },
                sortBy: [SortDescriptor(\.date, order: .reverse)])
            descriptor.fetchLimit = Chips.fetchLimit
            let fetched = try context.fetch(descriptor)
            let recent = Array(fetched.prefix(Chips.indexRecordLimit))
            index = DescriptionSuggestionLogic.buildIndex(from: recent)
            _ = NewTransactionViewModel.buildDescriptionAutofillIndex(from: recent)
        }
        #expect(index.count > 600, "el índice tiene que tener las descripciones distintas de los 1.000 más recientes")

        // Lo que corre por tecla: el cálculo de los chips sobre el índice ya armado.
        let typed = ["J", "Ju", "Jun", "Junt", "Junta", "Junta ", "Junta 1", "Junta 12", "Junta 123"]
        let keystrokes = 200
        let typingCost = clock.measure {
            for k in 0..<keystrokes {
                _ = Chips.chips(note: typed[k % typed.count], isExpense: true, picked: nil, index: index)
            }
        }
        let perKeystroke = typingCost / keystrokes
        print("BandejaSugerenciasChips: abrir \(openCost) · por tecla \(perKeystroke)")
        // Un fotograma son 16 ms; el simulador del CI va cargado, así que el techo deja margen sin dejar de medir.
        #expect(perKeystroke < .milliseconds(8), "cada tecla tarda \(perKeystroke)")
        #expect(openCost < .seconds(2), "abrir tarda \(openCost)")
    }

    // MARK: - Cableado

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("Nuevo registro y la Bandeja pintan la misma fila, con la misma etiqueta de accesibilidad")
    func wiring_sharedRowInBothPlaces() throws {
        let row = try source("Yala/App/Views/Shared/DescriptionSuggestionChipsRow.swift")
        #expect(row.contains(".accessibilityLabel(L10n.Transaction.descriptionSuggestions)"))
        let newRecord = try source("Yala/App/Views/Transactions/NewTransactionView.swift")
        #expect(newRecord.contains("DescriptionSuggestionChipsRow("))
        #expect(newRecord.contains("\"new_transaction_description_suggestions\""))
        #expect(newRecord.contains("\"new_transaction_description_suggestion\""))
        #expect(!newRecord.contains(".glassEffect(.regular.interactive(), in: .capsule)\n                .accessibilityIdentifier(\"new_transaction_description_suggestion\")"),
                "la cápsula vive en la fila compartida, no copiada en Nuevo registro")
        let sheet = try source("Yala/App/Views/Inbox/InboxDraftEditSheet.swift")
        #expect(sheet.contains("DescriptionSuggestionChipsRow("))
        #expect(sheet.contains("onPick: pickDescription"))
    }

    @Test("Tocar un chip pide la sugerencia en el acto, sin esperar la pausa de 350 ms")
    func wiring_pickAppliesTheSuggestionNow() throws {
        let sheet = try source("Yala/App/Views/Inbox/InboxDraftEditSheet.swift")
        guard let start = sheet.range(of: "private func pickDescription(") else {
            Issue.record("No está `pickDescription`.")
            return
        }
        let body = sheet[start.upperBound...].prefix(300)
        #expect(body.contains("note = text"))
        #expect(body.contains("applyLiveSuggestion()"))
    }
}
