//
//  ComparativaPorIdentificadorTests.swift
//  YalaTests
//
//  EST-51 (YAL-876): en la Comparativa, dos cuentas, categorías, subcategorías o etiquetas que se llaman igual son dos
//  filas, como en Yala web. Antes se juntaban si además compartían ícono y color.
//

import Foundation
import Testing

@testable import Yala

struct ComparativaPorIdentificadorTests {

    private func account(_ name: String) -> Account {
        Account(name: name, currencyCode: "PEN", colorHex: "#000000", iconName: "banknote", type: "General")
    }

    private func category(_ name: String) -> YalaCategory {
        YalaCategory(name: name, colorHex: "#000000", isIncome: false)
    }

    private func spend(
        _ amount: Double, category: YalaCategory? = nil, subcategory: Subcategory? = nil, account: Account? = nil,
        tags: [YalaTag] = []
    ) -> TransactionItem {
        let tx = TransactionItem(
            date: Date(), amount: -amount, currencyCode: "PEN", note: "", category: category, subcategory: subcategory,
            account: account, tags: tags, amountInPreferredCurrency: -amount
        )
        tx.preferredCurrencyCode = "PEN"
        return tx
    }

    private func rows(
        _ current: [TransactionItem], _ previous: [TransactionItem] = [], by dimension: ReportGroupingDimension, tags: [YalaTag] = []
    ) -> [PivotNode] {
        PivotTableCalculator.buildTree(
            currentTransactions: current, previousTransactions: previous, hierarchy: [dimension],
            preferredCurrency: "PEN", allTags: tags
        )
    }

    @Test("Dos cuentas «Ahorros» con S/ 100 y S/ 200: dos filas, no una de 300")
    func sameNamedAccounts() {
        let one = account("Ahorros"), other = account("Ahorros")
        let nodes = rows([spend(100, account: one), spend(150, account: other), spend(50, account: other)], by: .cuenta)
        #expect(nodes.map(\.label) == ["Ahorros", "Ahorros"])
        #expect(nodes.map(\.amount) == [-200, -100])
    }

    @Test("Cada una se compara con lo suyo de antes")
    func eachComparesWithItsOwnPast() {
        let one = account("Ahorros"), other = account("Ahorros")
        let nodes = rows([spend(100, account: one), spend(200, account: other)], [spend(80, account: one)], by: .cuenta)
        #expect(nodes.map(\.previousAmount) == [nil, -80])
    }

    @Test("Categorías, subcategorías y etiquetas con el mismo nombre, igual")
    func otherDimensions() {
        let one = category("Otros"), other = category("Otros")
        #expect(rows([spend(100, category: one), spend(200, category: other)], by: .categoria).map(\.amount) == [-200, -100])

        let subOne = Subcategory(name: "Varios", category: one), subOther = Subcategory(name: "Varios", category: other)
        let subs = rows(
            [spend(100, category: one, subcategory: subOne), spend(200, category: other, subcategory: subOther)], by: .subcategoria)
        #expect(subs.map(\.amount) == [-200, -100])

        let tagOne = YalaTag(name: "Viaje", colorHex: "#FF0000"), tagOther = YalaTag(name: "Viaje", colorHex: "#FF0000")
        let tagged = rows([spend(100, tags: [tagOne]), spend(200, tags: [tagOther])], by: .etiqueta, tags: [tagOne, tagOther])
        #expect(tagged.map(\.amount) == [-200, -100])
    }

    @Test("Lo que no tiene categoría o cuenta sigue en una sola fila")
    func withoutEntityStaysTogether() {
        #expect(rows([spend(100), spend(200)], by: .categoria).map(\.amount) == [-300])
        #expect(rows([spend(100), spend(200)], by: .cuenta).map(\.amount) == [-300])
    }
}
