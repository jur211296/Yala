//
//  RepartoPorComercioYCuentaTests.swift
//  YalaTests
//
//  Distribución por comercio y por cuenta (EST-43, YAL-886): las mismas cifras que Yala web (`repartir` de
//  `webapp/src/worker/lecturas/estadisticas.ts`).
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Paridad 4 · Distribución por comercio y por cuenta", .serialized)
struct RepartoPorComercioYCuentaTests {

    private struct IdentityConverter: CurrencyConverting {
        var quality: RateQuality = .exact
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, quality) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, quality) }
    }

    private static func date(_ month: Int, _ day: Int, hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private static let diciembre = DateInterval(
        start: date(12, 1, hour: 0), end: date(12, 31, hour: 0).addingTimeInterval(86_399))
    private static let noviembre = DateInterval(
        start: date(11, 1, hour: 0), end: date(12, 1, hour: 0).addingTimeInterval(-1))

    /// Lo que hace falta para sembrar movimientos: dos categorías de gasto, una de ingreso, una cuenta suelta y una tarjeta
    /// con su línea en dólares.
    @MainActor
    private final class Escenario {
        let context: ModelContext
        let comida = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false, iconName: "fork.knife")
        let ropa = Yala.Category(name: "Ropa", colorHex: "#0000FF", isIncome: false, iconName: "tshirt")
        let sueldo = Yala.Category(name: "Sueldo", colorHex: "#00FF00", isIncome: true)
        let mercado: Subcategory
        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "checking")
        let visa = Account(name: "Visa", currencyCode: "PEN", colorHex: "#222222", iconName: "creditcard", type: "credit_card")
        let visaUSD = Account(name: "Visa USD", currencyCode: "USD", colorHex: "#333333", iconName: "creditcard", type: "credit_card")
        var filas: [TransactionItem] = []

        init() throws {
            context = try makeTestContext()
            mercado = Subcategory(name: "Mercado", colorHex: "#ABCDEF", iconName: "cart", category: comida)
            visaUSD.parentAccountID = visa.shortcutID
            [comida, ropa, sueldo].forEach(context.insert)
            context.insert(mercado)
            [bcp, visa, visaUSD].forEach(context.insert)
        }

        @discardableResult
        func tx(
            _ amount: Double, _ note: String?, _ account: Account?, _ category: Yala.Category?, _ day: Date,
            sub: Subcategory? = nil, ajuste: String? = nil, divisa: String = "PEN", guardada: String = "PEN"
        ) -> TransactionItem {
            let item = TransactionItem(
                date: day, amount: amount, currencyCode: divisa, note: note, category: category, account: account,
                amountInPreferredCurrency: amount, preferredCurrencyCode: guardada)
            item.subcategory = sub
            item.balanceAdjustmentType = ajuste
            context.insert(item)
            filas.append(item)
            return item
        }

        func calcular(
            _ intervalo: DateInterval? = nil,
            natures: Set<TransactionNature>? = nil,
            converter: CurrencyConverting? = nil
        ) -> RepartoPorComercioYCuenta {
            RepartoPorComercioYCuenta.calcular(
                transactions: filas, interval: intervalo ?? RepartoPorComercioYCuentaTests.diciembre, currencyCode: "PEN", natures: natures,
                accounts: [bcp, visa, visaUSD], converter: converter ?? IdentityConverter())
        }
    }

    private func casi(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }

    // MARK: - Comercio

    @Test func comercio_juntaLaMismaDescripcion_yTomaNombreEIconoDelMovimientoMayor() throws {
        let e = try Escenario()
        e.tx(-50, "wong ", e.bcp, e.ropa, Self.date(12, 3))
        e.tx(-100, "Wong", e.bcp, e.comida, Self.date(12, 4), sub: e.mercado)
        e.tx(-30, "WONG", e.visa, e.ropa, Self.date(12, 5))
        let fila = try #require(e.calcular().comercios.first)
        #expect(e.calcular().comercios.count == 1)
        #expect(fila.nombre == "Wong")
        #expect(fila.iconName == "cart" && fila.colorHex == "#ABCDEF", "los de la subcategoría del movimiento mayor")
        #expect(casi(fila.amount, 180))
        #expect(casi(fila.percentage, 100))
    }

    @Test func comercio_sinSubcategoria_llevaElIconoDeSuCategoria_ySinCategoria_elDeTienda() throws {
        let e = try Escenario()
        e.tx(-50, "Zara", e.bcp, e.ropa, Self.date(12, 3))
        e.tx(-20, "Kiosco", e.bcp, nil, Self.date(12, 3))
        let filas = e.calcular().comercios
        #expect(filas.map(\.nombre) == ["Zara", "Kiosco"])
        #expect(filas[0].iconName == "tshirt" && filas[0].colorHex == "#0000FF")
        #expect(filas[1].iconName == RepartoPorComercioYCuenta.iconoComercio)
        #expect(filas[1].colorHex == AppConstants.uncategorizedColorHex)
    }

    @Test func sinDescripcion_esUnaFilaAparte_yAIgualImporteVaDetras() throws {
        let e = try Escenario()
        e.tx(-40, nil, e.bcp, e.comida, Self.date(12, 3))
        e.tx(-10, "   ", e.bcp, e.comida, Self.date(12, 3))
        e.tx(-50, "Zeta", e.bcp, e.comida, Self.date(12, 3))
        let filas = e.calcular().comercios
        #expect(filas.map(\.clave) == [MerchantCanonicalizer.canonicalize("Zeta"), nil])
        #expect(filas[1].nombre == L10n.Inbox.noDescription)
        #expect(casi(filas[1].amount, 50))
    }

    /// Decisión de Jürgen del 29-dic: lo devuelto resta. Un comercio en negativo no es parte del gasto ni infla a los demás.
    @Test func lasDevolucionesRestan_yUnComercioEnNegativoNoSumaAlPorcentaje() throws {
        let e = try Escenario()
        e.tx(-100, "Wong", e.bcp, e.comida, Self.date(12, 3))
        e.tx(40, "Wong", e.bcp, e.comida, Self.date(12, 4))
        e.tx(-20, "Tottus", e.bcp, e.comida, Self.date(12, 5))
        e.tx(70, "Zara", e.bcp, e.ropa, Self.date(12, 6))
        let filas = e.calcular().comercios
        #expect(filas.map(\.nombre) == ["Zara", "Wong", "Tottus"], "del importe mayor al menor, sin mirar el signo")
        #expect(filas.map(\.amount) == [-70, 60, 20])
        #expect(filas.map(\.percentage) == [0, 75, 25])
    }

    @Test func loQueNoEsGasto_noEntra() throws {
        let e = try Escenario()
        e.tx(-100, "Wong", e.bcp, e.comida, Self.date(12, 3))
        e.tx(3000, "Empresa", e.bcp, e.sueldo, Self.date(12, 1))
        e.tx(-200, "A Visa", e.bcp, nil, Self.date(12, 4), ajuste: TransactionItem.adjustmentTypeTransfer)
        e.tx(-60, "Ajuste", e.bcp, e.comida, Self.date(12, 4), ajuste: InitialBalanceService.typeAdjustment)
        e.tx(-999, "Enero", e.bcp, e.comida, Self.diciembre.end.addingTimeInterval(1))
        #expect(e.calcular().comercios.map(\.nombre) == ["Wong"])
        #expect(e.calcular().cuentas.map(\.amount) == [100])
    }

    @Test func ingresos_seMiranDesdeSuLado() throws {
        let e = try Escenario()
        e.tx(-100, "Wong", e.bcp, e.comida, Self.date(12, 3))
        e.tx(3000, "Empresa", e.bcp, e.sueldo, Self.date(12, 1))
        #expect(e.calcular(natures: [.income]).comercios.map(\.amount) == [3000])
        // Con los dos filtros, lo que entra y lo que sale se suman, como «Ambos» de la web.
        #expect(e.calcular(natures: [.income, .expense]).cuentas.map(\.amount) == [3100])
    }

    // MARK: - Cuenta

    @Test func unaTarjetaConDosDivisas_esUnaSolaFila_laDeSuPrincipal() throws {
        let e = try Escenario()
        e.tx(-100, "Wong", e.visa, e.comida, Self.date(12, 3))
        e.tx(-250, "Amazon", e.visaUSD, e.ropa, Self.date(12, 4))
        e.tx(-80, "Tottus", e.bcp, e.comida, Self.date(12, 5))
        let filas = e.calcular().cuentas
        #expect(filas.map(\.nombre) == ["Visa", "BCP"])
        #expect(filas.map(\.amount) == [350, 80])
        #expect(filas[0].iconName == "creditcard" && filas[0].colorHex == "#222222")
    }

    @Test func comercioYCuenta_sumanLoMismo() throws {
        let e = try Escenario()
        e.tx(-100, "Wong", e.visa, e.comida, Self.date(12, 3))
        e.tx(30, "Zara", e.visaUSD, e.ropa, Self.date(12, 4))
        e.tx(-25, nil, e.bcp, e.comida, Self.date(12, 5))
        let r = e.calcular()
        let porComercio = r.comercios.reduce(0) { $0 + $1.amount }
        #expect(casi(porComercio, 95))
        #expect(casi(r.cuentas.reduce(0) { $0 + $1.amount }, porComercio))
    }

    // MARK: - «≈» y período anterior

    @Test func unaTasaAproximada_marcaSoloSuFila() throws {
        let e = try Escenario()
        e.tx(-100, "Wong", e.bcp, e.comida, Self.date(12, 3))
        e.tx(-50, "Amazon", e.visaUSD, e.ropa, Self.date(12, 4), divisa: "USD", guardada: "EUR")
        let filas = e.calcular(converter: IdentityConverter(quality: .staticFallback)).comercios
        #expect(filas.first { $0.nombre == "Wong" }?.isApproximate == false)
        #expect(filas.first { $0.nombre == "Amazon" }?.isApproximate == true)
    }

    /// La proporción se mide sobre lo que enseña la fila: 20 dudosos en 120 mostrados, no en los 1.920 que se movieron ni en
    /// los 2.120 del período.
    @Test func laMarca_seMideSobreLoQueEnsenaLaFila() throws {
        let e = try Escenario()
        e.tx(-1_000, "Wong", e.visa, e.comida, Self.date(12, 3))
        e.tx(900, "Wong", e.visa, e.comida, Self.date(12, 4))
        e.tx(-20, "Wong", e.visaUSD, e.comida, Self.date(12, 5), divisa: "USD", guardada: "EUR")
        e.tx(-2_000, "Alquiler", e.bcp, e.ropa, Self.date(12, 6))
        let r = e.calcular(converter: IdentityConverter(quality: .staticFallback))
        #expect(r.comercios.map(\.nombre) == ["Alquiler", "Wong"] && r.comercios.map(\.isApproximate) == [false, true])
        #expect(r.cuentas.map(\.nombre) == ["BCP", "Visa"] && r.cuentas.map(\.isApproximate) == [false, true])
    }

    @Test func pocoDudosoEnLaFila_noLlevaMarca() throws {
        let e = try Escenario()
        e.tx(-1_000, "Wong", e.visa, e.comida, Self.date(12, 3))
        e.tx(-1, "Wong", e.visaUSD, e.comida, Self.date(12, 5), divisa: "USD", guardada: "EUR")
        let r = e.calcular(converter: IdentityConverter(quality: .staticFallback))
        #expect(r.comercios.map(\.isApproximate) == [false])
        #expect(r.cuentas.map(\.isApproximate) == [false])
    }

    @Test func elPeriodoAnterior_seComparaPorComercioYPorTarjeta() throws {
        let e = try Escenario()
        e.tx(-150, "Wong", e.visa, e.comida, Self.date(12, 3))
        e.tx(-20, "Nuevo", e.bcp, e.comida, Self.date(12, 3))
        e.tx(-100, "wong", e.visaUSD, e.comida, Self.date(11, 3))
        var ahora = e.calcular()
        ahora.comparar(con: e.calcular(Self.noviembre))
        #expect(ahora.comercios.map(\.variation) == [50, nil], "lo que no estaba no se compara")
        #expect(ahora.cuentas.map(\.variation) == [50, nil])
    }

    // MARK: - El selector

    @Test func elBloqueo_soloSacaDeCategorias() {
        typealias Lista = CategoriesTabView.ListViewType
        #expect(Lista.conBloqueo(.categories, bloqueada: true, automatica: false) == (.subcategories, true))
        #expect(Lista.conBloqueo(.subcategories, bloqueada: false, automatica: true) == (.categories, false))
        #expect(Lista.conBloqueo(.subcategories, bloqueada: false, automatica: false) == (.subcategories, false))
        for lista in [Lista.merchants, .accounts] {
            #expect(Lista.conBloqueo(lista, bloqueada: true, automatica: false) == (lista, false))
            #expect(Lista.conBloqueo(lista, bloqueada: false, automatica: false) == (lista, false))
        }
    }
}
