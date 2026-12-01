//
//  MontoDelBotonGuardar.swift
//  Yala
//
//  Pulido de la build 14 (1-dic-2026): «Guardar S/ 1049.50» con el campo diciendo «1,049.50». El botón formateaba con
//  el `NumberFormatter` del idioma, y en español un número de 4 cifras no lleva separador de miles (regla de CLDR); el
//  campo agrupa cada 3 cifras siempre (`AmountInputHelper.filterAmountInput`). Mismo número, dos formas en la misma
//  pantalla. Aquí el botón arma el número con la regla del campo: separador de miles cada 3 cifras y 2 decimales, con
//  los separadores del idioma.
//

import Foundation

nonisolated enum MontoDelBotonGuardar {

    /// «1,049.50», «10,495.00», «1,049,500.00»: el número como lo deja el campo del monto al terminar de escribirlo.
    static func numero(_ value: Double, locale: Locale = .current) -> String {
        let decimal = locale.decimalSeparator ?? "."
        let grouping = locale.groupingSeparator ?? ","
        let fixed = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), abs(value))
        let parts = fixed.split(separator: ".", maxSplits: 1)
        let integerPart = String(parts.first ?? "0")
        let decimals = parts.count > 1 ? String(parts[1]) : "00"

        var grouped = ""
        for (index, digit) in integerPart.reversed().enumerated() {
            if index > 0 && index % 3 == 0 { grouped.append(contentsOf: String(grouping.reversed())) }
            grouped.append(digit)
        }
        return String(grouped.reversed()) + decimal + decimals
    }

    /// «S/ 1,049.50»: el identificador de la moneda (símbolo o código, según la preferencia) y el número del campo.
    static func importe(_ value: Double, identificador: String, locale: Locale = .current) -> String {
        "\(identificador) \(numero(value, locale: locale))"
    }
}
