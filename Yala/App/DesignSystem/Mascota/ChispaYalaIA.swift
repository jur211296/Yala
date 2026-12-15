//
//  ChispaYalaIA.swift
//  Yala
//
//  La chispa de cuatro puntas: la firma de «esto lo preparó Yala IA» en un registro, un presupuesto o un borrador.
//  Para VoiceOver no es decoración: se lee «Lo preparó Yala IA». No la apaga ninguna preferencia de la mascota (es la
//  marca de qué hizo la IA, no la mascota). Solo en la app: lee `MascotaText`.
//
//  La forma (`MascotaDibujo.chispaForma`) sí se comparte con los widgets.
//

import SwiftUI

struct ChispaYalaIA: View {
    /// Lado en puntos. Crece con el texto como un símbolo junto a una línea.
    @ScaledMetric(relativeTo: .caption) private var lado: CGFloat = 14
    var color: Color = MascotaPaleta.maqueta.chispa

    init(lado: CGFloat = 14, color: Color = MascotaPaleta.maqueta.chispa) {
        _lado = ScaledMetric(wrappedValue: lado, relativeTo: .caption)
        self.color = color
    }

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 28
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.scaleBy(x: s, y: s)
            ctx.fill(MascotaDibujo.chispaForma, with: .color(color))
        }
        .frame(width: lado, height: lado)
        .accessibilityElement()
        .accessibilityLabel(MascotaText.chispa)
        .accessibilityAddTraits(.isImage)
    }
}
