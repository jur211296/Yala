//
//  TextoSinPartirPalabras.swift
//  Yala
//
//  Pulido 2.3 (30-nov-2026): un título que no parte una palabra con guion. Con texto grande, iOS corta la palabra que no
//  cabe en la línea («Presu-puestos», «Planifica-ción», «Tenden-cias»). Aquí, si la palabra más larga cabe en el ancho,
//  el texto se pinta como siempre; si no, cada palabra va en su línea y baja de letra hasta caber entera. Es el criterio
//  del PR de texto grande del Panel y Nuevo registro: bajar de letra, apilar o pasar entera a otra línea, nunca guion.
//
//  Cómo decide: `ViewThatFits` mide el ANCHO IDEAL de la primera forma, que aquí es el de la palabra más larga (la
//  palabra va oculta detrás, con su tamaño fijo; el texto visible no cuenta). Si ese ancho cabe, la primera forma; si no,
//  la segunda. A tamaño normal las palabras caben y el resultado es el texto de siempre.
//

import SwiftUI

struct TextoSinPartirPalabras: View {
    let texto: String
    let fuente: Font
    /// Las líneas del texto cuando la palabra más larga cabe (las de siempre de quien lo usa).
    var lineas: Int? = nil
    /// Cuánto puede bajar de letra una palabra que no cabe entera.
    var escalaMinima: CGFloat = 0.5

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ZStack(alignment: .topLeading) {
                Text(TextoSinPartirPalabrasLogica.palabraMasLarga(de: texto))
                    .font(fuente)
                    .lineLimit(1)
                    .fixedSize()
                    .hidden()
                    .accessibilityHidden(true)
                Text(texto)
                    .font(fuente)
                    .lineLimit(lineas)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(idealWidth: 0, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(TextoSinPartirPalabrasLogica.palabras(de: texto).enumerated()), id: \.offset) { _, palabra in
                    Text(palabra)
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
nonisolated enum TextoSinPartirPalabrasLogica {
    static func palabras(de texto: String) -> [String] {
        texto.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// La palabra con más caracteres (la primera si empatan). Sin palabras, el texto tal cual.
    static func palabraMasLarga(de texto: String) -> String {
        palabras(de: texto).max { $0.count < $1.count } ?? texto
    }
}
