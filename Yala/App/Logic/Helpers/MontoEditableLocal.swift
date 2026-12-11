//
//  MontoEditableLocal.swift
//  Yala
//
//  Texto con que un editor rellena un campo de número (precio, monto, TEA) al abrir algo ya guardado.
//
//  Los campos se leen con `AmountInputHelper.parseDecimal`, que usa la región del teléfono: quita el separador de
//  miles y cambia el decimal por punto. Rellenarlos con `String(format: "%.2f", locale: en_US_POSIX)` («1000.00») los
//  rompía en las regiones de punto de miles (es-ES, pt-BR, de-DE…): el punto se tomaba por miles y, al guardar sin
//  tocar nada, el valor quedaba ×100 (barrido QA 2.4 parte B, 11-dic-2026).
//
//  Aquí se escribe con el separador decimal de la misma región que va a leerlo, sin separador de miles y con dígitos
//  latinos, para que la ida y vuelta devuelva el mismo número.
//

import Foundation

enum MontoEditableLocal {

    /// Texto para un campo que luego lee `AmountInputHelper.parseDecimal(_:locale:)` con el mismo `locale`.
    static func texto(_ valor: Double, decimales: Int = 2, locale: Locale = .current) -> String {
        let posix = String(format: "%.\(max(0, decimales))f", locale: Locale(identifier: "en_US_POSIX"), valor)
        let decimal = locale.decimalSeparator ?? "."
        guard decimal != "." else { return posix }
        return posix.replacing(".", with: decimal)
    }

    /// Lectura del campo, la misma que usan los editores.
    static func valor(_ texto: String, locale: Locale = .current) -> Double {
        AmountInputHelper.parseDecimal(texto, locale: locale)
    }
}
