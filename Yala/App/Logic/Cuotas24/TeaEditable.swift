//
//  TeaEditable.swift
//  Yala
//
//  La TEA de un editor de cuotas: el texto del campo y, mientras la persona no lo toque, la tasa exacta de la que salió.
//
//  El campo enseña dos decimales. Al guardar se leía de vuelta ese texto, así que abrir «Editar cuotas» y cambiar solo la
//  primera cuota movía la cuota: S/ 20,000 en 36 cuotas de S/ 572.22 pasaban a S/ 572.18 (paridad con la web, PAGO-64,
//  29-dic-2026).
//

import Foundation

struct TeaEditable: Equatable {

    /// Lo que se ve y se escribe en el campo, en porcentaje («1.93»).
    var texto = ""

    private var textoPuesto: String?
    private var tasaPuesta = 0.0

    /// Rellena el campo con una TEA (fracción) que ya se conoce.
    mutating func poner(_ tea: Double, locale: Locale = .current) {
        texto = MontoEditableLocal.texto(tea * 100, locale: locale)
        textoPuesto = texto
        tasaPuesta = tea
    }

    /// La TEA como fracción: la exacta si el texto sigue siendo el que se puso, y si no, la escrita. Cero si no hay.
    func fraccion(locale: Locale = .current) -> Double {
        if let textoPuesto, texto == textoPuesto { return tasaPuesta }
        let porcentaje = MontoEditableLocal.valor(texto, locale: locale)
        return porcentaje.isFinite && porcentaje > 0 ? porcentaje / 100 : 0
    }

    var estaVacia: Bool { texto.trimmingCharacters(in: .whitespaces).isEmpty }
}
