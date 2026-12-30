//
//  Paridad3CuentasTests.swift
//  YalaTests
//
//  Cuentas y tarjetas iguales en la app y en Yala web (YAL-869): el ícono elegido en la web se conserva (CTA-34), la hoja de una cuenta
//  tiene su propio período (CTA-39) y el diseño de una tarjeta se pinta con los mismos colores (CTA-35). La mitad de la web:
//  `webapp/test/paridad3-cuentas/`, con los mismos casos.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Paridad 3 · cuentas y tarjetas", .serialized)
@MainActor
struct Paridad3CuentasTests {

    // MARK: - CTA-34 · el ícono

    private func guardar(_ cambio: (AccountFormViewModel) -> Void) throws -> String {
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext
        let cuenta = Account(
            name: "Viajes", currencyCode: "PEN", colorHex: "#6366F1", iconName: "star.fill",
            type: AccountType.savings.rawValue)
        context.insert(cuenta)
        try context.save()
        let vm = AccountFormViewModel(accountToEdit: cuenta, existingNames: [])
        cambio(vm)
        #expect(vm.saveAccount(context: context))
        return cuenta.iconName
    }

    @Test("Cambiar el nombre en la app no pierde el ícono elegido en la web")
    func renombrarConservaElIcono() throws {
        #expect(try guardar { $0.name = "Viaje a Japón" } == "star.fill")
    }

    @Test("Cambiar el tipo sí pone el del tipo nuevo")
    func cambiarElTipoCambiaElIcono() throws {
        let icono = try guardar { $0.selectedType = .creditCard }
        #expect(icono != "star.fill")
        #expect(!icono.isEmpty)
    }

    // MARK: - CTA-39 · el período de la hoja

    @Test("Abre en el del Panel, y lo sigue mientras no se elige otro")
    func sigueAlPanel() {
        let periodo = PeriodoDeLaCuenta()
        #expect(periodo.vigente(panel: .thisYear, rangoDelPanel: nil).periodo == .thisYear)
        #expect(periodo.vigente(panel: .lastMonth, rangoDelPanel: nil).periodo == .lastMonth)
    }

    @Test("Uno elegido en la hoja se queda aunque el Panel tenga otro, y «Personalizado» lleva sus fechas")
    func elegidoEnLaHoja() throws {
        let calendario = Calendar.current
        let desde = try #require(calendario.date(from: DateComponents(year: 2026, month: 3, day: 5)))
        let hasta = try #require(calendario.date(from: DateComponents(year: 2026, month: 4, day: 9)))
        let rango = DateInterval(start: desde, end: hasta)
        var periodo = PeriodoDeLaCuenta()
        periodo.elegir(.custom, rango: rango)
        #expect(periodo.vigente(panel: .thisMonth, rangoDelPanel: nil) == .init(periodo: .custom, rango: rango))
        #expect(periodo.vigente(panel: .thisMonth, rangoDelPanel: nil).intervalo.start == desde)
        // Un período con nombre no arrastra las fechas de antes.
        periodo.elegir(.thisYear, rango: rango)
        #expect(periodo.vigente(panel: .custom, rangoDelPanel: rango) == .init(periodo: .thisYear, rango: nil))
    }

    // MARK: - CTA-35 · el diseño, con los colores que pinta la web (`diseno.test.ts`)

    @Test("Cada diseño da los mismos colores que en la web", arguments: [
        (CardDesign(templateID: "account", showsChip: true), AccountType.creditCard, "#6366F1", ["#2B2C53", "#292B65", "#2B2C68"], "#FFFFFF"),
        (CardDesign(templateID: "account", showsChip: false), .savings, "#FF0080", ["#6B133F", "#830042", "#870044"], "#FFFFFF"),
        (CardDesign(templateID: "aurora", showsChip: true), .creditCard, "#6366F1", ["#3B1F8F", "#401E89", "#3A2667"], "#FFFFFF"),
        (CardDesign(templateID: "gold", colorHex: "#0EA5E9", showsChip: true), .creditCard, "#6366F1",
         ["#56C0F0", "#199AD4", "#32B3EC", "#4B9FC4"], "#12141A"),
        (CardDesign(templateID: "snow", pattern: .waves, showsChip: true), .creditCard, "#6366F1", ["#FFFFFF", "#EEF1F6"], "#12141A"),
        (CardDesign(templateID: "deOtraVersion", showsChip: true), .creditCard, "#4CB963", ["#6CC67F", "#4CB963", "#84AE8D"], "#12141A"),
    ])
    func mismosColores(diseno: CardDesign, tipo: AccountType, color: String, fondo: [String], texto: String) {
        let look = CardLookLogic.look(for: diseno, type: tipo, accountColorHex: color, accountIconName: "creditcard.fill")
        #expect(look.stops.map(\.hex) == fondo)
        #expect(look.foreground.hex == texto)
    }

    @Test("Lo que guarda la web lo lee la app, y al revés vuelve igual")
    func laPreferenciaDeLaWeb() throws {
        let id = try #require(UUID(uuidString: "CCCCCCCC-0000-4000-8000-000000000001"))
        // Como lo escribe `web_set_account_design`: el texto de un jsonb.
        let guardado = ##"{"CCCCCCCC-0000-4000-8000-000000000001": {"c": "#0EA5E9", "d": "1256", "p": "dots", "t": "gold", "ch": true}}"##
        let diseno = try #require(CardDesignLogic.decode(guardado)[id])
        #expect(diseno == CardDesign(templateID: "gold", colorHex: "#0EA5E9", pattern: .dots, showsChip: true, lastFour: "1256"))
        #expect(CardDesignLogic.decode(CardDesignLogic.encode([id: diseno]))[id] == diseno)
        // Y las cuentas de «Tu dinero hoy», como las deja `web_set_account_money`.
        #expect(PanelMoneyScopeLogic.decode("CCCCCCCC-0000-4000-8000-000000000001:1") == [id: true])
    }
}
