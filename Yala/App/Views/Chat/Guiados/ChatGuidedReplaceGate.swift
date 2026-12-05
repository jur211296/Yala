//
//  ChatGuidedReplaceGate.swift
//  Yala
//
//  Pulido 2.3.1, punto 4: Yala IA nunca reemplaza una deuda de antes que la persona no vio en el aviso.
//

import Foundation

/// Qué hace «Anotar deuda» con lo que se enseñó y lo que hay ahora.
///
/// La confirmación pinta «Reemplazará…» con una consulta que se hizo al pintar. Si entre ese momento y el toque llega otra
/// deuda de las mismas dos personas en esa moneda (otro teléfono, la sincronización), el guardado la fundía sin que nadie
/// la hubiera visto. Al guardar se vuelve a mirar: si hay algo que reemplazar que no estaba en el aviso, se enseña el aviso
/// nuevo y no se guarda; si la consulta falla, error y no se guarda (como `createOpeningBalance`).
enum ChatGuidedReplaceGate {
    enum Decision: Equatable {
        /// Lo que se reemplaza ya estaba en el aviso (o no hay nada que reemplazar).
        case save
        /// Hay algo que reemplazar que la persona no vio: se enseña y se pide confirmar otra vez.
        case confirmAgain
        /// No se pudo mirar: se enseña el error y no se guarda.
        case fail(String)
    }

    /// - Parameters:
    ///   - shown: los ids de lo que el aviso enseñaba al tocar. `nil`: el aviso no enseñaba ninguna lista (no se había
    ///     mirado, o la consulta había fallado).
    ///   - current: lo que hay ahora, consultado justo antes de guardar.
    static func decide(shown: Set<UUID>?, current: ChatGuidedReplaceLookup) -> Decision {
        switch current {
        case .failed(let message):
            return .fail(message)
        case .nothing:
            return .save
        case .replaces(let found):
            let ids = Set(found.map(\.id))
            guard let shown, ids.isSubset(of: shown) else { return .confirmAgain }
            return .save
        }
    }

    /// Los ids que enseña un aviso: los de la lista, ninguno si no hay nada, y `nil` si la consulta falló.
    static func shownIDs(_ lookup: ChatGuidedReplaceLookup?) -> Set<UUID>? {
        switch lookup {
        case .nothing: return []
        case .replaces(let found): return Set(found.map(\.id))
        case .failed, .none: return nil
        }
    }
}
