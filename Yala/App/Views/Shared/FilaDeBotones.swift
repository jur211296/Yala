//
//  FilaDeBotones.swift
//  Yala
//
//  Botones estándar (`YalaPrimaryButton`, `YalaSecondaryButton`) lado a lado. Con sitio, partes iguales, como un `HStack`.
//  Si el texto de uno no cabe con aire en su parte, ese se queda con lo que necesita y los demás se reparten el resto: en
//  partes iguales, «Seguir con los 6» llegaba al borde de su cápsula en un iPhone SE con letra XXL mientras a «Atrás» le
//  sobraba la mitad (YAL-773). Dentro de un `ViewThatFits` pide el ancho con ese aire, así que se apila antes de rozar.
//

import SwiftUI

struct FilaDeBotones: Layout {
    var spacing: CGFloat = DS.Spacing.sm
    /// El aire a cada lado del texto dentro de su cápsula.
    var aire: CGFloat = DS.Spacing.md

    /// El ancho de cada botón. `ideales`: lo que mide el contenido de cada uno en una línea. Si ni así caben todos, partes
    /// iguales: el texto pasa a dos líneas.
    static func anchos(ideales: [CGFloat], total: CGFloat, spacing: CGFloat, aire: CGFloat) -> [CGFloat] {
        guard !ideales.isEmpty else { return [] }
        let disponible = max(total - spacing * CGFloat(ideales.count - 1), 0)
        let iguales = ideales.map { _ in disponible / CGFloat(ideales.count) }
        let necesita = ideales.map { $0 + aire * 2 }
        guard necesita.reduce(0, +) <= disponible else { return iguales }
        var anchos = iguales
        var fijos: Set<Int> = []
        // Fijar uno encoge la parte de los demás: se repite hasta que a nadie le falte.
        while let falta = necesita.indices.first(where: { !fijos.contains($0) && necesita[$0] > anchos[$0] }) {
            fijos.insert(falta)
            let resto = disponible - fijos.reduce(0) { $0 + necesita[$1] }
            let parte = resto / CGFloat(max(ideales.count - fijos.count, 1))
            for indice in anchos.indices { anchos[indice] = fijos.contains(indice) ? necesita[indice] : parte }
        }
        return anchos
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideales = ideales(subviews)
        let minimo = ideales.reduce(0) { $0 + $1 + aire * 2 } + spacing * CGFloat(max(subviews.count - 1, 0))
        let ancho = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? minimo
        let anchos = Self.anchos(ideales: ideales, total: ancho, spacing: spacing, aire: aire)
        return CGSize(width: ancho, height: altos(subviews, anchos: anchos).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let anchos = Self.anchos(ideales: ideales(subviews), total: bounds.width, spacing: spacing, aire: aire)
        var x = bounds.minX
        for (vista, ancho) in zip(subviews, anchos) {
            vista.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading,
                        proposal: ProposedViewSize(width: ancho, height: nil))
            x += ancho + spacing
        }
    }

    private func ideales(_ subviews: Subviews) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(.unspecified).width }
    }

    private func altos(_ subviews: Subviews, anchos: [CGFloat]) -> [CGFloat] {
        zip(subviews, anchos).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
    }
}
