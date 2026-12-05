//
//  BandejaIAParejas.swift
//  Yala
//
//  Capa de IA liviana de la Bandeja (2.3.1): lo que la IA dijo de cada cargo («este es tu pago iCloud») y el interruptor
//  que la enciende.
//
//  Las parejas viven SOLO en este teléfono, como «No es ese pago» (`InboxPlannedDistinct`): un campo sincronizado
//  pediría otra migración, y una pareja solo vale mientras el cargo espera en la Bandeja. Cada borrador se reconoce por su
//  origen, su instante de llegada, la fecha del cobro y su importe (`InboxSameExpenseDistinct.draftKey(of:)`). Las
//  retira el borrado de datos (`DataWipeService.removeRowDerivedKeys`).
//

import Foundation

@MainActor
enum BandejaIAParejas {
    nonisolated static let key = "inbox.aiPlannedPairs"
    /// Las más recientes que se guardan: un cargo viejo ya no está en la Bandeja.
    nonisolated static let limit = 300

    /// La clave del cargo: origen e instante de llegada (`InboxSameExpenseDistinct.arrivalKey`) más la fecha del cobro y su
    /// importe. Los dos primeros solos no bastan: dos cobros de Apple Pay de la misma tanda pueden nacer en el mismo
    /// milisegundo, y la pareja del segundo pisaba a la del primero (medido en XCUITest el 2026-12-02).
    /// Desde el lote nocturno A es la misma clave que usan «Son distintos» y «No es ese pago»
    /// (`InboxSameExpenseDistinct.draftKey(of:)`); el formato guardado no cambia.
    static func clave(of draft: InboxDraft) -> String {
        InboxSameExpenseDistinct.draftKey(of: draft)
    }

    nonisolated static func clave(draftKey: String, fecha: Date, importe: Double?) -> String {
        InboxSameExpenseDistinct.draftKey(arrivalKey: draftKey, date: fecha, amount: importe)
    }

    nonisolated static func entrada(draftKey: String, paymentID: UUID) -> String {
        "\(draftKey)|planned:\(paymentID.uuidString)"
    }

    /// Por clave de borrador, el planificado que propuso la IA.
    static func todas(_ defaults: UserDefaults = .standard) -> [String: UUID] {
        var out: [String: UUID] = [:]
        for item in defaults.stringArray(forKey: key) ?? [] {
            guard let range = item.range(of: "|planned:", options: .backwards),
                  let id = UUID(uuidString: String(item[range.upperBound...])) else { continue }
            out[String(item[..<range.lowerBound])] = id
        }
        return out
    }

    /// Apunta la pareja del cargo. Una nueva del mismo cargo sustituye a la anterior.
    static func apuntar(draftKey: String, paymentID: UUID, _ defaults: UserDefaults = .standard) {
        var stored = (defaults.stringArray(forKey: key) ?? []).filter { !$0.hasPrefix("\(draftKey)|planned:") }
        stored.append(entrada(draftKey: draftKey, paymentID: paymentID))
        defaults.set(Array(stored.suffix(limit)), forKey: key)
    }
}

/// ¿Está encendida la capa de IA liviana de la Bandeja? La decide el gateway (`/config` → `ai.bandejaIA`, interruptor
/// `BANDEJA_IA`), fail-closed: sin config bajada, o con una vieja sin el campo, apagada. La enciende el lote Legal de
/// 2.3.1 cuando la política de privacidad diga qué viaja; hasta entonces, en producción, nada sale del teléfono.
@MainActor
enum BandejaIAInterruptor {
    #if DEBUG
    /// Solo tests: fija el interruptor. En el host de los tests vale `false` si nadie lo fija, para que un `/config`
    /// bajado en ese simulador no encienda la IA dentro de una prueba ajena.
    static var forzada: Bool?
    #endif

    static var encendida: Bool {
        #if DEBUG
        if let forzada { return forzada }
        if UITestHooks.bandejaIAFake { return true }
        if UITestHooks.isActive || SwiftDataConfiguration.isRunningTests { return false }
        #endif
        return CloudRemoteConfigStore.readSnapshot()?.bandejaIA == true
    }
}
