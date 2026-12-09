//
//  InboxDescriptionChipsLogic.swift
//  Yala
//
//  Bandeja · las sugerencias de descripción de Nuevo registro también al editar un pendiente (pedido de Jürgen,
//  3-dic-2026). Pura: la hoja lee los registros una vez al abrir y pinta lo que esto decide.
//
//  - Los chips son los de Nuevo registro: mismo índice (`DescriptionSuggestionLogic`, los 1.000 registros más recientes
//    con descripción), mismo orden y mismo lado (gasto o ingreso) que el pendiente. Transferencias y ajustes de saldo
//    nunca entran en el índice.
//  - Tras tocar uno, no salen más mientras la descripción siga siendo ese texto.
//  - Tocar un chip pone su texto y dispara la sugerencia en vivo del lote L09 (`InboxLiveSuggestionLogic`) en el acto.
//    Si la memoria de comercios no conoce esa descripción, la subcategoría sale del acuerdo de tus registros con el mismo
//    texto (`DescriptionAutofillLogic`, la regla de Nuevo registro): los chips vienen de tus registros, y la memoria de
//    comercios solo aprende de la Bandeja y de la voz.
//

import Foundation

enum InboxDescriptionChipsLogic {

    /// Registros con descripción que entran en el índice de chips: los mismos que lee Nuevo registro.
    static let indexRecordLimit = 1_000

    /// Lo que la hoja lee al abrir: cubre los chips y la memoria de cuentas del lote L09.
    static var fetchLimit: Int { max(indexRecordLimit, InboxLiveSuggestionLogic.historyFetchLimit) }

    /// Los chips para lo escrito. Vacío si lo escrito es lo último que se eligió de un chip.
    static func chips(
        note: String, isExpense: Bool, picked: String?, index: [DescriptionSuggestionEntry]
    ) -> [String] {
        guard note != picked else { return [] }
        return DescriptionSuggestionLogic.suggestions(for: note, isIncome: !isExpense, in: index)
    }

    /// La subcategoría que sugieren tus registros con esa misma descripción (todos de acuerdo), del lado del pendiente.
    static func subcategoryFromRecords<ID: Hashable>(
        note: String, isExpense: Bool, in index: [String: DescriptionAutofillConsensus<ID>]
    ) -> ID? {
        index[DescriptionAutofillLogic.key(note: note, isIncome: !isExpense)]?.subcategory
    }
}
