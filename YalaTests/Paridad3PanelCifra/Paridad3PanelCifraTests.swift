//
//  Paridad3PanelCifraTests.swift
//  YalaTests
//
//  La cifra grande viaja en la cuenta (YAL-881, PANEL-14): «Te queda» elegida en el iPhone manda también en la web, y al revés.
//  Y «Tus monedas» arriba en la tabla de tasas (PANEL-51). La otra mitad está en `webapp/test/paridad3-panel-cifra/`.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("La cifra grande en la cuenta · lo que viaja")
struct MainFigureSyncTests {

    @Test("La clave es la que ya usaba el teléfono y los valores, los que entiende la web")
    func keyAndValues() {
        #expect(PrefSyncKey.mainFigure.rawValue == CifraGrandeStore.Keys.elegida)
        #expect(PrefSyncKey.mainFigure.family == .stringGuardNonEmpty)
        #expect(CifraGrande.allCases.map(\.rawValue) == ["saldo", "dinero", "queda"])
    }

    @Test("La que elige la web se aplica y avisa; la misma, o ninguna, no toca nada")
    func merge() {
        #expect(PreferenceMergeLogic.decide(key: .mainFigure, remote: .string("queda"), local: nil)
            == PrefMergeDecision(write: .set(.string("queda")), signal: .mainFigure))
        #expect(PreferenceMergeLogic.decide(key: .mainFigure, remote: .string("queda"), local: .string("queda")) == .skip)
        #expect(PreferenceMergeLogic.decide(key: .mainFigure, remote: .string(""), local: .string("queda")) == .skip)
        #expect(PreferenceMergeLogic.decide(key: .mainFigure, remote: nil, local: .string("queda")) == .skip)
    }

    @Test("Con la app abierta, la pantalla cambia al llegar la de otro aparato")
    func adoptsTheRemoteFigure() {
        let defaults = makeIsolatedDefaults(prefix: "cifraEnLaCuenta")
        let store = CifraGrandeStore(defaults: defaults)
        defaults.set("queda", forKey: CifraGrandeStore.Keys.elegida)
        store.adoptRemoteValue()
        #expect(store.elegida == .queda)
        #expect(published(defaults) == nil, "Subirla otra vez pisaría un cambio más nuevo.")
    }

    @Test("La del ejemplo: 3,000 de ingresos menos 2,100 de gastos son 900, los mismos que enseña la web")
    func example() {
        let figure = CifraGrandeLogic.queda(income: 3000, expense: 2100, isEstimate: false)
        #expect(figure == CifraGrandeFigura(value: 900, isEstimate: false))
        #expect(CifraGrandeLogic.panel(
            .queda, saldo: .init(value: 5000, isEstimate: false), dinero: nil, periodo: PanelHeroPeriodData(income: 3000, expense: 2100)) == figure)
    }
}

@MainActor
private func published(_ defaults: UserDefaults, canPublish: Bool = true) -> String? {
    var value: String?
    CifraGrandeStore.uploadOnce(defaults: defaults, canPublish: canPublish) { value = $0 }
    return value
}

@MainActor
@Suite("La cifra grande en la cuenta · subir la que solo estaba en el teléfono")
struct MainFigureUploadOnceTests {

    @Test("Sube la elegida, una sola vez")
    func once() {
        let defaults = makeIsolatedDefaults(prefix: "cifraEnLaCuenta")
        CifraGrandeStore(defaults: defaults).elegir(.queda)
        #expect(published(defaults) == "queda")
        #expect(published(defaults) == nil)
    }

    @Test("Sin sesión no se pierde: lo intenta en el siguiente arranque")
    func waitsForTheSession() {
        let defaults = makeIsolatedDefaults(prefix: "cifraEnLaCuenta")
        CifraGrandeStore(defaults: defaults).elegir(.dinero)
        #expect(published(defaults, canPublish: false) == nil)
        #expect(published(defaults) == "dinero")
    }

    @Test("Quien no eligió nada, o tiene un valor de otra versión, no sube nada")
    func nothingToUpload() {
        #expect(published(makeIsolatedDefaults(prefix: "cifraEnLaCuenta")) == nil)
        let defaults = makeIsolatedDefaults(prefix: "cifraEnLaCuenta")
        defaults.set("patrimonio", forKey: CifraGrandeStore.Keys.elegida)
        #expect(published(defaults) == nil)
    }

    @Test("«Vaciar datos» quita también la marca de «ya subió»")
    func wipe() {
        let defaults = makeIsolatedDefaults(prefix: "cifraEnLaCuenta")
        defaults.set(true, forKey: CifraGrandeStore.Keys.subida)
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(defaults.object(forKey: CifraGrandeStore.Keys.subida) == nil)
    }
}

@MainActor
@Suite("Tabla de tasas · «Tus monedas» arriba")
struct ExchangeRatesGroupsTests {

    private func split(yours: Set<CurrencyCode>, matches: (CurrencyCode) -> Bool = { _ in true }) -> (yours: [CurrencyCode], rest: [ExchangeRatesGroupsLogic.Group]) {
        ExchangeRatesGroupsLogic.split(CurrencyCode.groupedByContinent, yours: yours, preferred: .pen, name: \.rawValue, matches: matches)
    }

    @Test("Las secundarias y las de tus cuentas, sin la principal ni repetidas")
    func whichAreYours() {
        #expect(ExchangeRatesGroupsLogic.yours(secondary: ["USD"], accountCurrencies: ["pen", "USD", "EUR", "???"], preferred: .pen) == [.usd, .eur])
        #expect(ExchangeRatesGroupsLogic.yours(secondary: [], accountCurrencies: ["PEN"], preferred: .pen).isEmpty)
    }

    @Test("Van arriba y no se repiten en su continente; entre los dos grupos están todas menos la principal")
    func groups() {
        let result = split(yours: [.usd, .eur])
        #expect(result.yours == [.eur, .usd])
        let rest = result.rest.flatMap(\.currencies)
        #expect(!rest.contains(.usd) && !rest.contains(.eur) && !rest.contains(.pen))
        #expect(Set(rest).union(result.yours) == Set(CurrencyCode.allCases).subtracting([.pen]))
    }

    @Test("El buscador vale para los dos grupos, y un continente sin ninguna no sale")
    func search() {
        let result = split(yours: [.usd]) { $0 == .eur }
        #expect(result.yours.isEmpty)
        #expect(result.rest.map(\.currencies) == [[.eur]])
    }
}
