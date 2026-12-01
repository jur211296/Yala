//
//  NombreDeRejillaSinPartir.swift
//  Yala
//
//  Pulido de la build 14 (1-dic-2026): en la hoja «Categoría» de Nuevo registro, «Supermerca-dos y tiendas» se partía con
//  guion a tamaño de texto normal en el iPhone 14. La celda de la rejilla mide ~75 pt y la palabra no cabía: iOS la parte
//  antes de encoger la letra. Es la misma regla que `TextoSinPartirPalabras` (PR de texto grande del Panel), centrada y
//  en dos líneas como pide la rejilla: si la palabra más larga cabe, el nombre de siempre; si no, dos líneas partidas
//  por palabras, y la que no cabe baja de letra hasta caber entera. Nunca guion.
//

import SwiftUI

struct NombreDeRejillaSinPartir: View {
    let texto: String
    let fuente: Font
    /// Cuánto puede bajar de letra el nombre de siempre antes de cortar (lo que ya hacía la celda).
    var escalaNormal: CGFloat = 0.8
    /// Cuánto puede bajar de letra una línea con una palabra que no cabe.
    var escalaMinima: CGFloat = 0.5

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ZStack {
                // La palabra más larga, oculta y a su tamaño: da el ancho ideal con el que `ViewThatFits` decide.
                Text(TextoSinPartirPalabrasLogica.palabraMasLarga(de: texto))
                    .font(fuente)
                    .lineLimit(1)
                    .fixedSize()
                    .hidden()
                    .accessibilityHidden(true)
                Text(texto)
                    .font(fuente)
                    .lineLimit(2)
                    .minimumScaleFactor(escalaNormal)
                    .multilineTextAlignment(.center)
                    .frame(idealWidth: 0)
            }

            VStack(spacing: 0) {
                ForEach(Array(NombreDeRejillaSinPartirLogica.lineas(de: texto).enumerated()), id: \.offset) { _, linea in
                    Text(linea)
                        .font(fuente)
                        .lineLimit(1)
                        .minimumScaleFactor(escalaMinima)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(texto)
        }
    }
}

/// Lógica pura de la pieza, para fijarla con tests.
nonisolated enum NombreDeRejillaSinPartirLogica {

    /// El nombre en dos líneas como mucho, partido entre palabras y lo más parejo posible: «Supermercados / y tiendas».
    /// Una sola palabra va en una línea. Elige el corte que deja más corta la línea más larga (a igualdad, el primero).
    static func lineas(de texto: String) -> [String] {
        let palabras = TextoSinPartirPalabrasLogica.palabras(de: texto)
        guard palabras.count > 1 else { return palabras.isEmpty ? [texto] : palabras }
        var mejor: (arriba: String, abajo: String, largo: Int)?
        for corte in 1..<palabras.count {
            let arriba = palabras[..<corte].joined(separator: " ")
            let abajo = palabras[corte...].joined(separator: " ")
            let largo = max(arriba.count, abajo.count)
            if mejor == nil || largo < (mejor?.largo ?? .max) {
                mejor = (arriba, abajo, largo)
            }
        }
        guard let mejor else { return [texto] }
        return [mejor.arriba, mejor.abajo]
    }
}
