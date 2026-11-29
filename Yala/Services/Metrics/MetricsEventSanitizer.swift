//
//  MetricsEventSanitizer.swift
//  Yala
//
//  Lote 4 de 2.3 · card «Telemetría: algunos eventos se apuntan como enviados y no llegan a Analytics Engine».
//
//  La causa MEDIDA de esa card fue el muestreo de Analytics Engine por instalación (se arregló en el gateway: índice por
//  evento, `gateway/src/metrics.ts`). Esto cierra el otro camino por el que un lote entero se perdía sin que nadie lo viera:
//  un solo evento inválido hacía que el gateway respondiera 400 y el cliente retirara el lote como `.dropped`, con los
//  buenos dentro (el gateway ya acepta los válidos, pero uno viejo no), y un `x` no finito tumbaba el lote en el
//  `JSONEncoder` antes de salir. El cliente deja cada evento en la forma que el gateway acepta ANTES de enviar, con las
//  mismas reglas (`eventRejection` del gateway; si cambian allí, cambian aquí):
//
//   · `e` fuera de {ping, register, canary, use}            → el evento no viaja
//   · `n` fuera de `[A-Za-z0-9_.-]{1,64}`, o `use` sin `n`  → el evento no viaja
//   · `d` vacío                                             → viaja sin detalle
//   · `d` de más de 128 (unidades UTF-16, como `length` JS) → viaja recortado
//   · `x` no finito                                         → el evento no viaja (además rompía el `JSONEncoder`
//                                                             y tiraba el lote entero como `encode`)
//   · `app` de más de 32                                    → el lote viaja sin versión
//
//  Cada arreglo deja un rastro sin PII en Console (`Metrics sanitized …`) con el motivo y el nombre del evento.
//

import Foundation

nonisolated enum MetricsEventSanitizer {

    static let kinds: Set<String> = ["ping", "register", "canary", "use"]
    static let maxNameLength = 64
    static let maxDetailLength = 128
    static let maxAppLength = 32

    /// Lo que se hizo con un evento para que el gateway lo acepte.
    enum Fix: String, Equatable {
        case droppedUnknownKind = "unknown_kind"
        case droppedBadName = "bad_name"
        case droppedUseWithoutName = "use_without_name"
        case droppedBadValue = "bad_value"
        case emptyDetailRemoved = "empty_detail"
        case longDetailTrimmed = "long_detail"
    }

    struct Outcome: Equatable {
        /// Los eventos que viajan, en el orden de entrada.
        var events: [MetricsEvent]
        /// Un arreglo por evento tocado: `(índice en la entrada, arreglo, nombre del evento)`.
        var fixes: [(index: Int, fix: Fix, name: String)]

        static func == (lhs: Outcome, rhs: Outcome) -> Bool {
            lhs.events == rhs.events
                && lhs.fixes.map { "\($0.index)|\($0.fix.rawValue)|\($0.name)" }
                    == rhs.fixes.map { "\($0.index)|\($0.fix.rawValue)|\($0.name)" }
        }
    }

    static func isValidName(_ name: String) -> Bool {
        guard (1...maxNameLength).contains(name.utf16.count) else { return false }
        return name.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar) || "_.-".unicodeScalars.contains(scalar))
        }
    }

    /// Recorta a `limit` unidades UTF-16 sin partir un carácter (un emoji o una letra con tilde no quedan a medias).
    static func trimmed(_ text: String, toUTF16 limit: Int) -> String {
        guard text.utf16.count > limit else { return text }
        var out = ""
        for character in text {
            if out.utf16.count + String(character).utf16.count > limit { break }
            out.append(character)
        }
        return out
    }

    static func sanitize(_ events: [MetricsEvent]) -> Outcome {
        var kept: [MetricsEvent] = []
        var fixes: [(index: Int, fix: Fix, name: String)] = []
        for (index, original) in events.enumerated() {
            var event = original
            let name = event.n ?? ""
            guard kinds.contains(event.e) else { fixes.append((index, .droppedUnknownKind, name)); continue }
            if let n = event.n, !isValidName(n) { fixes.append((index, .droppedBadName, name)); continue }
            if event.e == "use", event.n == nil { fixes.append((index, .droppedUseWithoutName, name)); continue }
            if let x = event.x, !x.isFinite { fixes.append((index, .droppedBadValue, name)); continue }
            if let d = event.d {
                if d.isEmpty {
                    event.d = nil
                    fixes.append((index, .emptyDetailRemoved, name))
                } else if d.utf16.count > maxDetailLength {
                    event.d = trimmed(d, toUTF16: maxDetailLength)
                    fixes.append((index, .longDetailTrimmed, name))
                }
            }
            kept.append(event)
        }
        return Outcome(events: kept, fixes: fixes)
    }

    /// La versión de la app solo viaja si el gateway la acepta; si no, el lote viaja sin ella.
    static func sanitizedApp(_ app: String?) -> String? {
        guard let app, app.utf16.count <= maxAppLength else { return nil }
        return app
    }
}
