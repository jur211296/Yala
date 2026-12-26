//
//  PieDelDetalleTests.swift
//  YalaTests
//
//  YAL-412: con texto de accesibilidad, el pie del detalle de un registro (Recurrente · Duplicar · Eliminar) deja de ser
//  fijo y va al final del contenido. Con los demás tamaños sigue fijo. Que no tape la fila Cuotas lo mira
//  `CuotasFilaDetalleUITests`.
//

import SwiftUI
import Testing
@testable import Yala

@MainActor
@Suite("Pie del detalle de un registro")
struct PieDelDetalleTests {

    @Test("Con texto de accesibilidad no es fijo", arguments: DynamicTypeSize.allCases.filter(\.isAccessibilitySize))
    func accesibilidad(tamano: DynamicTypeSize) {
        #expect(!TransactionDetailSheet.pinsFooter(tamano))
    }

    @Test("Con los demás tamaños sigue fijo", arguments: DynamicTypeSize.allCases.filter { !$0.isAccessibilitySize })
    func normal(tamano: DynamicTypeSize) {
        #expect(TransactionDetailSheet.pinsFooter(tamano))
    }
}
