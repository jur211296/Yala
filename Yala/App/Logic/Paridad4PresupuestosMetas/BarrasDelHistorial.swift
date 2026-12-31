//
//  BarrasDelHistorial.swift
//  Yala
//
//  Tocar una barra de «Límite vs. gasto» lleva a su período (PRE-34, YAL-889). Las barras cuentan hacia atrás desde el período
//  de la lista; el que se mira debajo es propio de las gráficas y no mueve ni la lista ni las barras.
//

import Foundation

enum BarrasDelHistorial {
    /// A cuántos períodos del de la lista está la barra: la última es la suya.
    static func desplazamiento(indice: Int, total: Int) -> Int { indice - (total - 1) }

    /// La barra del período que se mira, si está entre las que se ven.
    static func elegida(total: Int, inicioElegido: Date, periodo: (_ desplazamiento: Int) -> DateInterval?) -> Int? {
        (0..<max(0, total)).first { periodo(desplazamiento(indice: $0, total: total))?.start == inicioElegido }
    }
}
