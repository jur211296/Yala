//
//  ConciliadorColores.swift
//  Yala
//
//  El ámbar del conciliador (maqueta A1): «Elige categoría» y la etiqueta «A S/ Z». La paleta trae el ámbar como
//  relleno (`essentialNeed`, #F59E0B) y no como texto: sobre la tarjeta blanca da 2,15:1. El texto va en un ámbar
//  oscuro en claro (#B45309, 5,0:1) y en el claro de siempre en oscuro (#FBBF24).
//

import SwiftUI

extension Color {
    static let conciliadorAmbarTexto = Color(uiColor: UIColor { traits in
        // A11Y-DM: ámbar legible por modo; el relleno de la paleta no llega al AA como texto.
        traits.userInterfaceStyle == .dark ? UIColor(Color(hex: "FBBF24")) : UIColor(Color(hex: "B45309"))
    })
}
