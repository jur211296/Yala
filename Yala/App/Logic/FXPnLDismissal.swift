//
//  FXPnLDismissal.swift
//  Yala
//
//  La «X» de la tarjeta de ganancia o pérdida por tipo de cambio (Jürgen, 2026-12-28, YAL-794): cerrada, no vuelve hasta que
//  el tipo de cambio se mueve de verdad. Lo que se guarda es la tasa de cada divisa al cerrar, no el resultado: la ganancia
//  también cambia al comprar, gastar o pasar dólares, y eso no es que el tipo de cambio haya variado.
//

import Foundation
import Observation

/// Las tasas que había cuando la persona cerró la tarjeta.
struct FXPnLDismissal: Codable, Equatable, Sendable {

    /// Cuánto tiene que moverse la tasa, en cualquier sentido, para que la tarjeta vuelva: un 2 %. Por debajo es el vaivén de
    /// unos días de un dólar tranquilo.
    static let relevantVariation: Decimal = Decimal(2) / Decimal(100)

    /// Contra qué moneda están medidas las tasas. Con otra preferida no se comparan.
    let preferredCurrencyCode: String
    private(set) var rates: [String: Decimal]

    /// Cierra `summary`. Conserva las divisas cerradas antes que hoy no salen: con el Panel filtrado a una cuenta en euros,
    /// cerrar los euros no puede devolver los dólares que ya se cerraron.
    static func closing(_ summary: FXPnLLogic.Summary, after previous: FXPnLDismissal?) -> FXPnLDismissal {
        var rates = previous?.preferredCurrencyCode == summary.preferredCurrencyCode ? previous?.rates ?? [:] : [:]
        for row in summary.rows { rates[row.code] = row.currentRate }
        return FXPnLDismissal(preferredCurrencyCode: summary.preferredCurrencyCode, rates: rates)
    }

    /// Si la tarjeta sigue oculta. Mira la divisa que la protagoniza: es de la que habla su frase.
    func hides(_ summary: FXPnLLogic.Summary) -> Bool {
        guard preferredCurrencyCode == summary.preferredCurrencyCode, let row = summary.dominant,
            let closedRate = rates[row.code], closedRate > 0
        else { return false }
        return abs(row.currentRate - closedRate) < Self.relevantVariation * closedRate
    }

    /// Lo que queda del cierre cuando la tarjeta vuelve a verse con `summary`: la divisa que la trajo se olvida. Sin esto, una
    /// tasa que ronda el 2 % haría entrar y salir la tarjeta sola.
    func afterShowing(_ summary: FXPnLLogic.Summary) -> FXPnLDismissal? {
        guard preferredCurrencyCode == summary.preferredCurrencyCode else { return nil }
        var remaining = self
        if let code = summary.dominant?.code { remaining.rates[code] = nil }
        return remaining.rates.isEmpty ? nil : remaining
    }
}

/// El cierre guardado en este teléfono. No viaja por la sincronización de preferencias.
@MainActor
@Observable
final class FXPnLDismissalStore {

    static let shared = FXPnLDismissalStore()

    enum Keys {
        static let dismissal = "panel.fxPnL.dismissal"
        /// Toda clave de este fichero: «Vaciar datos» las borra (`DataWipeService.removeUserPreferenceKeys`).
        static let all = [dismissal]
    }

    private let defaults: UserDefaults

    private(set) var dismissal: FXPnLDismissal?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        dismissal = Self.read(defaults)
    }

    func hides(_ summary: FXPnLLogic.Summary) -> Bool { dismissal?.hides(summary) ?? false }

    /// La persona tocó la «X».
    func close(_ summary: FXPnLLogic.Summary) { save(.closing(summary, after: dismissal)) }

    /// La tarjeta se está viendo con `summary`.
    func noteShown(_ summary: FXPnLLogic.Summary) {
        guard let dismissal, !dismissal.hides(summary) else { return }
        save(dismissal.afterShowing(summary))
    }

    /// Vuelve a leer del disco. La llama «Vaciar datos» tras borrar la clave, con la app aún abierta.
    func reloadFromDisk() { dismissal = Self.read(defaults) }

    private func save(_ new: FXPnLDismissal?) {
        guard new != dismissal else { return }
        dismissal = new
        guard let new else {
            defaults.removeObject(forKey: Keys.dismissal)
            return
        }
        do {
            defaults.set(try JSONEncoder().encode(new), forKey: Keys.dismissal)
        } catch {
            #if DEBUG
            print("FXPnLDismissalStore: Error: \(error)")
            #endif
        }
    }

    private static func read(_ defaults: UserDefaults) -> FXPnLDismissal? {
        guard let data = defaults.data(forKey: Keys.dismissal) else { return nil }
        do {
            return try JSONDecoder().decode(FXPnLDismissal.self, from: data)
        } catch {
            #if DEBUG
            print("FXPnLDismissalStore: Error: \(error)")
            #endif
            return nil
        }
    }
}
