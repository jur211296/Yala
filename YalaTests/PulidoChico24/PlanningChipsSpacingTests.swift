//
//  PlanningChipsSpacingTests.swift
//  YalaTests
//
//  YAL-133: la fila de chips de Planificación enseña siempre un chip cortado cuando hay más fuera de la pantalla, y no toca
//  el hueco cuando ya se corta alguno o cuando caben todos.
//

import CoreGraphics
import Testing
@testable import Yala

@Suite("Planificación · hueco entre chips")
struct PlanningChipsSpacingTests {

    private func spacing(_ widths: [CGFloat], viewport: CGFloat) -> CGFloat {
        PlanningChipsLayout.spacing(widths: widths, viewport: viewport, leading: 16, base: 8)
    }

    /// Cuánto queda dentro y fuera del chip que corta el borde, con la fila al principio.
    private func cut(_ widths: [CGFloat], viewport: CGFloat, gap: CGFloat) -> (inside: CGFloat, outside: CGFloat)? {
        var start: CGFloat = 16
        for width in widths {
            if start < viewport, start + width > viewport { return (viewport - start, start + width - viewport) }
            start += width + gap
        }
        return nil
    }

    @Test("Si el borde ya corta un chip, el hueco es el de siempre (iPhone 17 Pro)")
    func alreadyCut_keepsBase() {
        #expect(spacing([154, 144, 110, 100], viewport: 402) == 8)
    }

    @Test("Si caben todos, el hueco es el de siempre (iPad, iPhone girado)")
    func everythingFits_keepsBase() {
        #expect(spacing([154, 144, 110, 100], viewport: 832) == 8)
    }

    @Test("Sin ancho medido todavía, el hueco es el de siempre")
    func noViewport_keepsBase() {
        #expect(spacing([182, 169, 130, 120], viewport: 0) == 8)
    }

    @Test("Si el borde cae entre dos chips, uno asoma cortado", arguments: [
        ([182, 169, 130, 120], 375, true),   // iPhone SE, XXL: «Planificados» acababa en el borde → se separan
        ([175, 165, 130, 120], 375, true),   // «Cuotas» empezaría demasiado lejos para acercarla
        ([170, 160, 130, 120], 375, false),  // y aquí, lo justo para acercarla
        ([178, 150, 130, 120], 375, false),  // «Cuotas» asomaba menos de lo que se nota → se juntan un poco
        ([180, 178, 130, 120], 402, false),  // iPhone 17 Pro, XXL
    ] as [([CGFloat], CGFloat, Bool)])
    func edgeBetweenChips_cutsOne(widths: [CGFloat], viewport: CGFloat, opens: Bool) throws {
        let gap = spacing(widths, viewport: viewport)
        #expect(opens ? gap > 8 : (gap >= 4 && gap < 8))
        let result = try #require(cut(widths, viewport: viewport, gap: gap))
        #expect(result.inside >= PlanningChipsLayout.minimumCut - 0.01)
        #expect(result.outside >= PlanningChipsLayout.minimumCut - 0.01)
    }
}
