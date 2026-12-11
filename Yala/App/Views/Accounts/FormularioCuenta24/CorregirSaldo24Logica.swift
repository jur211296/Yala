//
//  CorregirSaldo24Logica.swift
//  Yala
//
//  «Corregir el saldo» explicado (cuentas 2.4, punto 6, pantalla 8 del diseño del 3-oct): bajo la diferencia, una frase
//  que dice qué quiere decir. Si tienes menos de lo que Yala cree, lo normal es un gasto sin anotar; si tienes más, un
//  ingreso. La diferencia sale de `AccountBalanceCorrectionLogic` (lo escrito menos lo que dice Yala).
//

import Foundation

enum CorregirSaldo24Logica {

    enum Sentido: Equatable {
        /// Tienes menos de lo que Yala cree: quizá falta anotar un gasto.
        case menos
        /// Tienes más de lo que Yala cree: quizá falta anotar un ingreso.
        case mas
        /// Cuadra al céntimo: no hay nada que corregir.
        case cuadra
    }

    static func sentido(diferencia: Double) -> Sentido {
        guard abs((diferencia * 100).rounded()) >= 1 else { return .cuadra }
        return diferencia < 0 ? .menos : .mas
    }

    /// La frase bajo la diferencia. Con «cuadra», el formulario ya enseña su propio texto: aquí no se usa.
    static func explicacion(diferencia: Double) -> String {
        switch sentido(diferencia: diferencia) {
        case .menos: return L10n.Cuentas24.tienesMenos
        case .mas, .cuadra: return L10n.Cuentas24.tienesMas
        }
    }
}
