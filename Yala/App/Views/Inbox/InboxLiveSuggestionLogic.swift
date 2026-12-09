//
//  InboxLiveSuggestionLogic.swift
//  Yala
//
//  Lote L09 (card «Bandeja: sugerir subcategoría y cuenta mientras editas la descripción de un pendiente», Jürgen 2-dic).
//  La hoja de edición de la Bandeja solo consultaba la memoria de comercios al abrir: si la persona borraba la
//  descripción del correo y escribía la suya, no había sugerencia nueva. Aquí se decide qué cambia cuando la descripción
//  cambia. Pura: la hoja lee la memoria y aplica.
//
//  - Se mira 350 ms después de la última tecla (`debounce`): nada corre por tecla.
//  - Subcategoría: la sugerida reemplaza a la que haya, salvo que la persona la eligiera a mano en esta hoja.
//  - Cuenta: solo donde no hay cuenta, o donde la puso esta misma sugerencia. La cuenta con la que llegó el pendiente
//    (Apple Pay, el aviso o el correo del banco) no se toca, y una elegida a mano tampoco.
//  - La memoria de cuentas son tus registros con esa misma descripción: al menos 2, y los 3 más recientes en la misma
//    cuenta (`accountFromHistory`).
//

import Foundation

enum InboxLiveSuggestionLogic {

    /// Lo que se espera tras la última tecla antes de mirar la memoria.
    static let debounce: Duration = .milliseconds(350)

    /// Registros con esa descripción que hacen falta para sugerir su cuenta.
    static let minimumRecordsForAccount = 2
    /// Los más recientes que tienen que coincidir en la cuenta.
    static let recentRecordsThatMustAgree = 3
    /// Registros que se leen al abrir para la memoria de cuentas: los más recientes con descripción.
    static let historyFetchLimit = 1_500

    /// La subcategoría que hay que poner, o `nil` si se queda la que está.
    static func subcategoryToApply<ID: Equatable>(suggested: ID?, current: ID?, chosenByHand: Bool) -> ID? {
        guard let suggested, !chosenByHand, suggested != current else { return nil }
        return suggested
    }

    /// La cuenta que hay que poner, o `nil` si se queda la que está.
    static func accountToApply<ID: Equatable>(
        suggested: ID?, current: ID?, currentCameFromSuggestion: Bool, chosenByHand: Bool
    ) -> ID? {
        guard let suggested, !chosenByHand, suggested != current else { return nil }
        guard current == nil || currentCameFromSuggestion else { return nil }
        return suggested
    }

    /// La cuenta de tus registros con esa descripción, del más reciente al más viejo; `nil` si no hay bastantes o los
    /// recientes no coinciden.
    static func accountFromHistory<ID: Equatable>(_ newestFirst: [ID]) -> ID? {
        guard newestFirst.count >= minimumRecordsForAccount, let latest = newestFirst.first else { return nil }
        let recent = newestFirst.prefix(recentRecordsThatMustAgree)
        return recent.allSatisfy { $0 == latest } ? latest : nil
    }

    /// La clave con que se agrupan las descripciones: la del comercio canónico (sin mayúsculas, símbolos ni prefijos de
    /// pasarela), la misma que usa la memoria de subcategorías.
    static func historyKey(_ note: String) -> String {
        MerchantCanonicalizer.canonicalize(note)
    }

    /// Un registro guardado, visto por la memoria de cuentas.
    struct Record<ID: Equatable>: Equatable {
        let note: String
        let accountID: ID
        let date: Date
    }

    /// Las cuentas por descripción, del registro más reciente al más viejo. Se arma una vez al abrir la hoja.
    static func history<ID: Equatable>(_ records: [Record<ID>]) -> [String: [ID]] {
        var byKey: [String: [Record<ID>]] = [:]
        for record in records {
            let key = historyKey(record.note)
            guard !key.isEmpty else { continue }
            byKey[key, default: []].append(record)
        }
        return byKey.mapValues { $0.sorted { $0.date > $1.date }.map(\.accountID) }
    }
}
