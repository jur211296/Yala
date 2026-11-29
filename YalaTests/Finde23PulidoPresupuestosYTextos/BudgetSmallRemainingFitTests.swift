//
//  BudgetSmallRemainingFitTests.swift
//  YalaTests
//
//  «Te pasaste por S/ 846....» se cortaba en la tarjeta pequeña de Presupuestos del Panel (pulido de 2.3, 29-nov-2026).
//  `BudgetSmallRemainingFit` elige la forma que cabe: la cifra entera en una línea, sin decimales, o en dos líneas.
//

import CoreGraphics
import Testing
@testable import Yala

@Suite("Forma del «Te pasaste por» en la tarjeta pequeña de Presupuestos")
struct BudgetSmallRemainingFitTests {

    @Test("Si la línea entera cabe encogida lo de siempre, va entera")
    func fullFits() {
        #expect(BudgetSmallRemainingFit.choice(fullWidth: 150, wholeWidth: 130, available: 110) == .full)
    }

    @Test("Si la entera no cabe pero sin decimales sí, va sin decimales en una línea")
    func wholeFits() {
        #expect(BudgetSmallRemainingFit.choice(fullWidth: 170, wholeWidth: 150, available: 110) == .whole)
    }

    @Test("Si ninguna cabe, rótulo arriba y cifra entera abajo: nunca cortada")
    func nothingFits_goesToTwoLines() {
        #expect(BudgetSmallRemainingFit.choice(fullWidth: 300, wholeWidth: 260, available: 110) == .twoLines)
    }

    @Test("Sin ancho medido todavía, la de siempre")
    func noWidthYet_isTheUsualLine() {
        #expect(BudgetSmallRemainingFit.choice(fullWidth: 300, wholeWidth: 260, available: 0) == .full)
    }

    @Test("El límite encoge lo mismo que antes del arreglo")
    func minimumScale_isTheUsualOne() {
        #expect(BudgetSmallRemainingFit.minimumScale == 0.7)
    }
}
