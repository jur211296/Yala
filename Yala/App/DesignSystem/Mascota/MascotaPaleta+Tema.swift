//
//  MascotaPaleta+Tema.swift
//  Yala
//
//  La paleta de la Gota desde el tema real de Yala. Solo en la app: los widgets no tienen `YalaTheme` y construyen la
//  suya con `MascotaPaleta(cuerpo:)`.
//

import SwiftUI

extension MascotaPaleta {
    /// El cuerpo es el relleno del tema (`accent`: índigo en el de fábrica). El resto, los tonos fijos del dibujo.
    init(tema: YalaTheme) {
        self.init(cuerpo: tema.accent)
    }
}
