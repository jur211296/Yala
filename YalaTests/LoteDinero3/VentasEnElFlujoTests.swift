//
//  VentasEnElFlujoTests.swift
//  YalaTests / LoteDinero3
//
//  Dos casos de las ventas en cuotas en el Flujo de caja: lo que te devuelven de una venta tiene su propio nombre en la
//  partida del mes (decía «Parte de gastos de grupo que no es tuya»), y una venta que cuenta como ingreso y se cobra en una
//  cuenta que no suma ya no sube el cierre. Las cifras de los dos meses, contra «Al 30 tendrías», están en
//  `MeEstanDevolviendoProyectadoTests`; aquí, el nombre, sus textos y el cableado de los dos cálculos de la pantalla.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Lote de dinero 3 · ventas en el Flujo de caja", .serialized, .privateSessionMarksIsolated)
struct VentasEnElFlujoTests {

    private static let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private struct Identidad: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }

    private let cal = Calendar.current
    private func dia(_ m: Int, _ d: Int) -> Date {
        cal.date(from: DateComponents(year: 2026, month: m, day: d, hour: 10)) ?? .distantPast
    }

    @Test("Cobrada va a «ventas» y lo demás que se aparta sigue en «grupos»")
    func cobradaVaAVentas() throws {
        let context = try makeTestContext()
        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "bank")
        context.insert(bcp)
        let cobro = TransactionItem(date: dia(12, 5), amount: 200, currencyCode: "PEN", account: bcp)
        let prestamo = TransactionItem(date: dia(12, 6), amount: 70, currencyCode: "PEN", account: bcp)
        for item in [cobro, prestamo] { context.insert(item) }
        try context.save()
        let ajuste = GroupBridgeStatsAdjustment.build(
            from: [cobro, prestamo], personLoanLegIDs: [cobro.persistentModelID, prestamo.persistentModelID],
            saleRepaymentIDs: [cobro.persistentModelID], converter: Identidad())
        let porMes = FlujoPartidaDeSaldo.explicadoPorMes(
            transacciones: [cobro, prestamo], cuentas: [bcp], desde: dia(12, 1), hasta: dia(12, 31), currencyCode: "PEN",
            adjustment: ajuste, converter: Identidad(), calendar: cal)
        let partida = try #require(porMes.values.first)
        #expect(partida.ventas == 200)
        #expect(partida.grupos == 70)
        #expect(partida.total == 270)
        // El tipo de cambio es lo que queda: la venta no se cuela ahí.
        #expect(FlujoPartidaDeSaldo.cuadrar(partida, diferencia: 270).tipoDeCambio == 0)
    }

    @Test("Con solo la venta, la fila lleva su nombre, no el de los grupos")
    func laFilaLlevaSuNombre() {
        var partida = FlujoPartidaDeSaldo.Partida()
        partida.ventas = 200
        let rotulo = FlujoPartidaMotivoLogica.rotulo(partida)
        #expect(rotulo == .motivo(.ventas))
        #expect(FlujoPartidaMotivoLogica.texto(rotulo) == L10n.LoteDinero3.partidaVentas)
        #expect(FlujoPartidaMotivoLogica.texto(rotulo) != L10n.FlujoPartidaMotivo.motivo(.grupos))
        partida.grupos = 50
        #expect(FlujoPartidaMotivoLogica.reparto(partida).map(\.motivo) == [.ventas, .grupos])
    }

    @Test("Los 16 idiomas tienen el nombre y la app lo resuelve", arguments: FlujoPartidaMotivoTextosTests.locales)
    func textos(_ idioma: String) throws {
        let clave = "loteDinero3.partida.sales"
        let url = Self.raiz.appending(path: "Yala/Resources/\(idioma).lproj/LoteDinero3.strings")
        let tabla = try #require(
            try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: String])
        #expect(Set(tabla.keys) == [clave])
        let texto = try #require(tabla[clave])
        #expect(!texto.isEmpty && !texto.contains("%"))
        let bundle = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj").flatMap(Bundle.init(path:)))
        let resuelto = L10n.FlujoPartidaMotivo.string(
            clave, tabla: L10n.LoteDinero3.tabla,
            resolution: LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: idioma)))
        #expect(resuelto == texto)
    }

    @Test("Los dos cálculos de la pantalla filtran las ventas con el filtro de los demás pagos")
    func losDosCalculosFiltranLaCuenta() throws {
        let codigo = try String(
            contentsOf: Self.raiz.appending(path: "Yala/App/ViewModels/CashFlowPlanViewModel.swift"), encoding: .utf8)
        let llamadas = codigo.components(separatedBy: "VentasEnFlujo.ocurrencias(").dropFirst()
        #expect(llamadas.count == 2)
        for llamada in llamadas { #expect(llamada.prefix(250).contains("filtro: filtroDePagos")) }
        #expect(codigo.components(separatedBy: "paymentFilter: filtroDePagos,").count == 3)
    }
}
