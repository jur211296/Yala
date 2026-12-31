//
//  AppPreferences+Formatting.swift
//  Yala
//
//  Reactive formatting helpers backed by @Observable AppPreferences.
//
//  Why this exists: SwiftUI views that call `appPreferences.currency(...)` from
//  their body register a dependency on `appPreferences.decimalPlaces` and
//  `appPreferences.currencyDisplayFormat` automatically (Observation tracking).
//  When the user changes either pref in Personalización, every view using these
//  helpers invalidates immediately — no navigation or restart required.
//
//  The actual formatting work is delegated to `CurrencyFormattingHelper` which
//  caches `NumberFormatter` instances. This file only resolves prefs and forwards.
//
//  Output is byte-identical to `YalaFormatterStatic` for the same prefs
//  (regression-guarded by parity tests in `AppPreferencesTests`).
//

import Foundation

extension AppPreferences {

    /// `true` con el ojo cerrado: la app enseña `•••••` en vez de los montos, en todas sus pantallas (decisión de Jürgen
    /// del 29-dic-2026, YAL-882; antes, solo el Panel y la lista de Compartido). En «solo grupos» no hay Panel ni ojo:
    /// quien los ocultó antes de cambiar no tendría cómo volver a verlos.
    var tapaMontos: Bool { panelAmountsHidden && !SessionState.shared.isGroupsFocusedShell }

    /// Returns the currency identifier (code or symbol) based on the user's
    /// `currencyDisplayFormat` preference.
    func currencyIdentifier(for currencyCode: String) -> String {
        currencyDisplayFormat == .symbol ? CurrencyUtils.symbol(for: currencyCode) : currencyCode
    }

    /// Formats a currency value: `PEN 20,000.00` or `S/ -20,000.00`. **Con el ojo cerrado, `S/ •••••`**: así una pantalla
    /// nueva sale tapada sin acordarse. Lo que tiene que verse igual (lo que se manda a otra persona, lo que se está
    /// escribiendo, un ejemplo) pide `currencySinTapar`.
    func currency(
        _ value: Double,
        currencyCode: String,
        forceSign: Bool = false,
        forceFullPrecision: Bool = false,
        isEstimate: Bool = false
    ) -> String {
        AmountPrivacy.text(
            currencySinTapar(value, currencyCode: currencyCode, forceSign: forceSign,
                             forceFullPrecision: forceFullPrecision, isEstimate: isEstimate),
            hidden: tapaMontos
        )
    }

    /// Para una etiqueta de VoiceOver: con el ojo cerrado dice «Monto oculto», no viñeta a viñeta.
    func currencyHablada(
        _ value: Double,
        currencyCode: String,
        forceSign: Bool = false,
        forceFullPrecision: Bool = false,
        isEstimate: Bool = false
    ) -> String {
        AmountPrivacy.spoken(
            currencySinTapar(value, currencyCode: currencyCode, forceSign: forceSign,
                             forceFullPrecision: forceFullPrecision, isEstimate: isEstimate),
            hidden: tapaMontos
        )
    }

    /// El monto con su cifra, también con el ojo cerrado. Ver `currency(_:currencyCode:…)`.
    func currencySinTapar(
        _ value: Double,
        currencyCode: String,
        forceSign: Bool = false,
        forceFullPrecision: Bool = false,
        isEstimate: Bool = false
    ) -> String {
        CurrencyFormattingHelper.currency(
            value,
            decimals: forceFullPrecision ? 2 : decimalPlaces,
            identifier: currencyIdentifier(for: currencyCode),
            forceSign: forceSign,
            isEstimate: isEstimate
        )
    }

    /// Formats a number with `decimalPlaces`: `20,000.00` or `-20,000.00`. Con el ojo cerrado, `•••••`.
    func number(_ value: Double, forceFullPrecision: Bool = false) -> String {
        AmountPrivacy.text(numberSinTapar(value, forceFullPrecision: forceFullPrecision), hidden: tapaMontos)
    }

    /// La cifra, también con el ojo cerrado: para lo que se está escribiendo.
    func numberSinTapar(_ value: Double, forceFullPrecision: Bool = false) -> String {
        CurrencyFormattingHelper.number(value, decimals: forceFullPrecision ? 2 : decimalPlaces)
    }

    /// Compact currency for table cells: uses abbreviation (1.2k) for large values.
    func currencyCompact(_ value: Double, currencyCode: String) -> String {
        if abs(value) >= 10_000, !tapaMontos {
            return String(format: "%.1fk", value / 1000)
        }
        return currency(value, currencyCode: currencyCode)
    }

    /// Cash flow table cell: currency prefix + compact abbreviation. `S/ 9,999` / `PEN 10.5k`.
    func amountCashFlowCell(_ value: Double, currencyCode: String) -> String {
        let sym = currencyIdentifier(for: currencyCode)
        // Sin signo: delante del símbolo delataría de qué lado está.
        if tapaMontos { return "\(sym) \(AmountPrivacy.mask)" }
        let compact = YalaFormatter.amountCompactTable(value: abs(value))
        // Lo que se pinta como cero no lleva signo («-S/ 0» de un saldo que suma cero en coma flotante).
        let sign = value < 0 && compact != YalaFormatter.amountCompactTable(value: 0) ? "-" : ""
        return "\(sign)\(sym) \(compact)"
    }
}
