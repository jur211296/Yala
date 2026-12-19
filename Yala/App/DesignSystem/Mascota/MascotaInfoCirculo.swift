//
//  MascotaInfoCirculo.swift
//  Yala
//
//  El círculo con la Gota que hubo en los (i) de ayuda entre el 14 y el 19-dic-2026, y la regla de hoy de los botones
//  de ayuda.
//
//  **Desde el 19-dic-2026 los botones de ayuda vuelven a ser el «?»** (opción 3A de la revisión profunda de la mascota,
//  aprobada por Jürgen; card YAL-621, sustituye a «la mascota va dentro de todos los (i)» del 14-dic). La Gota ya no va
//  en el botón: va DENTRO de la ayuda que abre, hablando (`GotaQueHabla`, 56 pt, con su globo). `InfoAyudaEtiqueta` pinta
//  el «?» con la mascota encendida o apagada, y `AyudaConGota` dice qué ayuda lleva la Gota y qué dice.
//
//  `MascotaInfoCirculo` sigue para el arnés (sus tres variantes) y para los iconos de cabecera que la usan con
//  `.gotaSola`, que no son botones de ayuda.
//
//  Solo en la app: usa el tema, `contentControlFill` y `AppPreferences`.
//

import SwiftUI

/// El círculo de ayuda con la Gota. Quieta siempre: hay muchos (i) en una pantalla y a este tamaño el gesto no se lee.
struct MascotaInfoCirculo: View {
    enum Variante: CaseIterable {
        /// Recomendada. El círculo de hoy (superficie del contenido, 22 pt) con la Gota en reposo dentro.
        case circuloConGota
        /// La Gota sola, sin círculo, del tamaño del círculo.
        case gotaSola
        /// El «?» de hoy con una Gota pequeña asomando abajo a la derecha.
        case preguntaConGotaEnLaEsquina
    }

    var lado: CGFloat = DS.Panel.widgetAccessorySize
    var variante: Variante = .circuloConGota

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        switch variante {
        case .circuloConGota:
            gota(lado: lado * 0.8)
                .frame(width: lado, height: lado)
                .contentControlFill(Circle())
        case .gotaSola:
            gota(lado: lado)
        case .preguntaConGotaEnLaEsquina:
            WidgetHelpCircleLabel()
                .frame(width: lado, height: lado)
                .overlay(alignment: .bottomTrailing) {
                    gota(lado: lado * 0.55).offset(x: lado * 0.2, y: lado * 0.15)
                }
        }
    }

    private func gota(lado: CGFloat) -> some View {
        MascotaGota(estado: .reposo, lado: lado, paleta: MascotaPaleta(tema: theme), animada: false, sombra: false,
                    encuadre: .cuerpo, creceConTexto: false)
    }
}

/// La etiqueta del botón de ayuda de toda la app: el «?» de siempre, con la mascota encendida o apagada (opción 3A,
/// 19-dic-2026). La Gota está dentro de lo que abre, no en el botón. El botón conserva su etiqueta de accesibilidad, su
/// área táctil y su identificador: esta vista solo pinta el dibujo.
struct InfoAyudaEtiqueta: View {
    var body: some View {
        if AyudaConGota.etiquetaLlevaGota {
            MascotaInfoCirculo()
        } else {
            WidgetHelpCircleLabel()
        }
    }
}

/// La regla de las ayudas con la Gota (opción 3A de la revisión profunda, card YAL-621): el botón es el «?» y la ayuda que
/// abre empieza con la Gota que habla, solo con la mascota encendida. Pura, para poder probarla sin pantalla.
enum AyudaConGota {
    /// El botón de ayuda nunca lleva la Gota: vuelve el «?».
    static let etiquetaLlevaGota = false

    /// La ayuda que abre el «?» empieza con la Gota que habla si la mascota está encendida; apagada, la ayuda de hoy.
    static func ayudaLlevaGota(muestraMascota: Bool) -> Bool { muestraMascota }

    /// La hoja de «Tu saldo hoy»: «Te explico la diferencia entre **tu saldo** y **tu dinero** con un ejemplo.»
    static var saldo: GotaDice {
        GotaDice(id: "ayuda-saldo", estado: .ayuda,
                 partes: partes(MascotaAyudaText.saldo,
                                destacados: [MascotaAyudaText.saldoTuSaldo, MascotaAyudaText.saldoTuDinero]))
    }

    /// La hoja de ayuda de un widget: «Te explico qué te muestra **Tendencias** y cómo leerlo.»
    static func widget(_ titulo: String) -> GotaDice {
        GotaDice(id: "ayuda-widget", estado: .ayuda, partes: partes(MascotaAyudaText.widget, destacados: [titulo]))
    }

    /// Un globo de ayuda (`HintPopoverContent`): la Gota dice el mensaje del globo tal cual.
    static func globo(_ mensaje: String) -> GotaDice {
        GotaDice(id: "ayuda-globo", estado: .ayuda, partes: [.texto(mensaje)])
    }

    /// Parte una frase con huecos (`%@`, `%1$@`, `%2$@`…) en trozos: el texto tal cual y cada hueco en negrita con su
    /// destacado. Así el orden de los huecos lo decide cada idioma, como en un `String(format:)`.
    static func partes(_ formato: String, destacados: [String]) -> [GotaDice.Parte] {
        var resultado: [GotaDice.Parte] = []
        var texto = ""
        var siguiente = 0
        var resto = Substring(formato)
        while let porcentaje = resto.firstIndex(of: "%") {
            texto += resto[..<porcentaje]
            let tras = resto[resto.index(after: porcentaje)...]
            var indice: Int?
            var fin: Substring.Index?
            if tras.first == "@" {
                indice = siguiente
                siguiente += 1
                fin = tras.index(after: tras.startIndex)
            } else if let dolar = tras.firstIndex(of: "$"), let numero = Int(tras[..<dolar]),
                      tras[tras.index(after: dolar)...].first == "@" {
                indice = numero - 1
                fin = tras.index(dolar, offsetBy: 2)
            }
            guard let indice, let fin, destacados.indices.contains(indice) else {
                texto += "%"
                resto = tras
                continue
            }
            if !texto.isEmpty { resultado.append(.texto(texto)) }
            texto = ""
            resultado.append(.destacado(destacados[indice]))
            resto = tras[fin...]
        }
        texto += resto
        if !texto.isEmpty { resultado.append(.texto(texto)) }
        return resultado
    }
}
