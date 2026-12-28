//
//  FXPnLDismissalTests.swift
//  YalaTests / FXPnLDismiss
//
//  La «X» de la tarjeta de tipo de cambio (YAL-794): cerrada, no vuelve hasta que el tipo de cambio se mueve un 2 %.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Tarjeta de tipo de cambio · cerrar con la X")
struct FXPnLDismissalTests {

    private func row(_ code: String, rate: Decimal, entry: Decimal = 3, balance: Decimal = 1_000) -> FXPnLLogic.CurrencyRow {
        FXPnLLogic.CurrencyRow(
            code: code, nativeBalance: balance, averageEntryRate: entry, currentRate: rate,
            valueToday: balance * rate, costBasis: balance * entry, isApproximate: false)
    }

    private func summary(_ rows: FXPnLLogic.CurrencyRow..., preferred: String = "PEN") -> FXPnLLogic.Summary {
        FXPnLLogic.Summary(
            rows: rows, totalPnL: rows.reduce(0) { $0 + $1.pnl },
            exposedBase: rows.reduce(0) { $0 + abs($1.costBasis) }, preferredCurrencyCode: preferred)
    }

    private func dollars(at thousandths: Int, balance: Decimal = 1_000) -> FXPnLLogic.Summary {
        summary(row("USD", rate: Decimal(thousandths) / 1_000, balance: balance))
    }

    private func closedStore(_ summary: FXPnLLogic.Summary) -> FXPnLDismissalStore {
        let store = FXPnLDismissalStore(defaults: makeIsolatedDefaults(prefix: "fxPnLDismiss"))
        store.close(summary)
        return store
    }

    @Test("Sin tocar la «X», la tarjeta se ve; al tocarla, se oculta")
    func closing_hidesTheCard() {
        let store = FXPnLDismissalStore(defaults: makeIsolatedDefaults(prefix: "fxPnLDismiss"))
        #expect(!store.hides(dollars(at: 3_500)))
        store.close(dollars(at: 3_500))
        #expect(store.hides(dollars(at: 3_500)))
    }

    @Test("Sigue cerrada al volver a abrir la app")
    func closing_survivesARelaunch() {
        let defaults = makeIsolatedDefaults(prefix: "fxPnLDismiss")
        FXPnLDismissalStore(defaults: defaults).close(dollars(at: 3_500))
        #expect(FXPnLDismissalStore(defaults: defaults).hides(dollars(at: 3_500)))
    }

    /// Cerrada a 3.500, el 2 % es 0.070.
    @Test("Por debajo del 2 % sigue oculta; desde el 2 % vuelve, suba o baje", arguments: [
        (3_510, true), (3_569, true), (3_431, true), (3_570, false), (3_430, false), (3_800, false)
    ])
    func rateMove_decidesTheReturn(thousandths: Int, hidden: Bool) {
        #expect(closedStore(dollars(at: 3_500)).hides(dollars(at: thousandths)) == hidden)
    }

    @Test("Comprar, gastar o pasar dólares sin que el tipo se mueva no la devuelve, aunque cambie el signo")
    func movingMoney_doesNotBringItBack() {
        let store = closedStore(dollars(at: 3_500))
        #expect(store.hides(dollars(at: 3_500, balance: 20)))
        let nowALoss = summary(row("USD", rate: Decimal(3_500) / 1_000, entry: 4))
        #expect(nowALoss.totalPnL < 0)
        #expect(store.hides(nowALoss))
    }

    @Test("Si vuelve, se queda aunque el tipo regrese: hace falta otra «X»")
    func comingBack_staysUntilClosedAgain() {
        let store = closedStore(dollars(at: 3_500))
        store.noteShown(dollars(at: 3_580))
        #expect(!store.hides(dollars(at: 3_500)))
        store.close(dollars(at: 3_580))
        #expect(store.hides(dollars(at: 3_520)), "y el nuevo cierre cuenta desde la tasa nueva")
    }

    @Test("Una divisa que no estaba al cerrar se enseña; la que no protagoniza la tarjeta no la devuelve")
    func otherCurrencies() {
        let store = closedStore(dollars(at: 3_500))
        #expect(!store.hides(summary(row("EUR", rate: 5), row("USD", rate: Decimal(3_500) / 1_000))))

        let both = closedStore(summary(row("USD", rate: 4), row("EUR", rate: 4, balance: 10)))
        #expect(both.hides(summary(row("USD", rate: 4), row("EUR", rate: 5, balance: 10))))
    }

    @Test("Cerrar los euros con el Panel filtrado no devuelve los dólares ya cerrados")
    func closingAnotherCurrency_keepsTheFirst() {
        let store = closedStore(dollars(at: 3_500))
        store.close(summary(row("EUR", rate: 4)))
        #expect(store.hides(dollars(at: 3_500)))
        #expect(store.hides(summary(row("EUR", rate: 4))))
    }

    @Test("Con otra moneda preferida las tasas no se comparan: la tarjeta sale")
    func anotherPreferredCurrency_showsIt() {
        let store = closedStore(dollars(at: 3_500))
        #expect(!store.hides(summary(row("USD", rate: Decimal(3_500) / 1_000), preferred: "EUR")))
    }

    @Test("«Vaciar datos» olvida el cierre, también con la app abierta")
    func wipe_forgetsTheClosing() {
        let defaults = makeIsolatedDefaults(prefix: "fxPnLDismiss")
        let store = FXPnLDismissalStore(defaults: defaults)
        store.close(dollars(at: 3_500))
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        store.reloadFromDisk()
        #expect(!store.hides(dollars(at: 3_500)))
    }

    @Test("Un guardado que no se entiende no esconde nada")
    func unreadableData_showsTheCard() {
        let defaults = makeIsolatedDefaults(prefix: "fxPnLDismiss")
        defaults.set(Data("no".utf8), forKey: FXPnLDismissalStore.Keys.dismissal)
        #expect(!FXPnLDismissalStore(defaults: defaults).hides(dollars(at: 3_500)))
    }
}
