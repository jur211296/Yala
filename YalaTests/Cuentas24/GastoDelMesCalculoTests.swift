//
//  GastoDelMesCalculoTests.swift
//  YalaTests
//
//  «Tu gasto del mes» (cuentas 2.4, punto 3): el ranking de comercios y el reparto por cuenta suman el gasto del mes,
//  y ese gasto es el mismo que el del hero del Panel (`HeroBucketsCalculator`). El fixture trae las filas que separan
//  las reglas (`ingreso-gasto.md`): un gasto sin categoría, un ingreso sin categoría, una devolución en categoría de
//  gasto, una transferencia, un ajuste de saldo, un gasto sin descripción, una cuenta en otra divisa, una cuenta
//  excluida y el día 1 del mes siguiente a medianoche.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Cuentas 2.4 · Tu gasto del mes", .serialized)
struct GastoDelMesCalculoTests {

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }()

    private static func date(_ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private static var eneroMedianoche: Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)) ?? .distantFuture
    }

    private struct IdentityConverter: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }

    private struct Escenario {
        let context: ModelContext
        let transactions: [TransactionItem]
        let elegibles: Set<PersistentIdentifier>
        let bcp: Account
        let visa: Account
        let dolares: Account
    }

    /// Diciembre de 2026, en soles.
    private func escenario() throws -> Escenario {
        let context = try makeTestContext()
        let comida = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
        let sueldo = Yala.Category(name: "Sueldo", colorHex: "#00FF00", isIncome: true)
        context.insert(comida)
        context.insert(sueldo)

        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "building.columns", type: "checking")
        let visa = Account(name: "Visa", currencyCode: "PEN", colorHex: "#222222", iconName: "creditcard", type: "credit_card")
        let dolares = Account(name: "Dólares", currencyCode: "USD", colorHex: "#333333", iconName: "dollarsign", type: "savings")
        let excluida = Account(name: "Excluida", currencyCode: "PEN", colorHex: "#444444", iconName: "banknote", type: "cash",
                               excludeFromStatistics: true)
        [bcp, visa, dolares, excluida].forEach(context.insert)

        func tx(_ amount: Double, _ note: String?, _ account: Account, _ category: Yala.Category?, _ day: Date,
                currency: String = "PEN", preferred: Double? = nil, ajuste: String? = nil) -> TransactionItem {
            let item = TransactionItem(
                date: day, amount: amount, currencyCode: currency, note: note, category: category, account: account,
                amountInPreferredCurrency: preferred ?? amount, preferredCurrencyCode: "PEN")
            item.balanceAdjustmentType = ajuste
            context.insert(item)
            return item
        }

        var filas: [TransactionItem] = []
        filas.append(tx(-100, "Wong", bcp, comida, Self.date(12, 3)))
        filas.append(tx(-50, "wong ", visa, comida, Self.date(12, 5)))
        filas.append(tx(-30, "Wong", visa, comida, Self.date(12, 6)))
        filas.append(tx(20, "Wong", visa, comida, Self.date(12, 7)))  // devolución: resta de Wong y de Visa
        filas.append(tx(-80, "Tottus", bcp, comida, Self.date(12, 8)))
        filas.append(tx(-40, "Rappi", bcp, nil, Self.date(12, 9)))  // sin categoría, signo − ⇒ gasto
        filas.append(tx(500, "Cliente", bcp, nil, Self.date(12, 9)))  // sin categoría, signo + ⇒ ingreso
        filas.append(tx(3000, "Sueldo", bcp, sueldo, Self.date(12, 1)))  // ingreso
        filas.append(tx(-25, nil, bcp, comida, Self.date(12, 10)))  // sin descripción ⇒ «Sin descripción»
        filas.append(tx(-10, "Amazon", dolares, comida, Self.date(12, 11), currency: "USD", preferred: -37.5))  // otra divisa
        filas.append(tx(-200, "Transferencia", bcp, nil, Self.date(12, 12), ajuste: TransactionItem.adjustmentTypeTransfer))
        filas.append(tx(-60, "Ajuste", bcp, comida, Self.date(12, 13), ajuste: InitialBalanceService.typeAdjustment))
        filas.append(tx(-70, "Plaza Vea", excluida, comida, Self.date(12, 14)))  // cuenta excluida: no tiene historial
        filas.append(tx(-15, "Starbucks", bcp, comida, Self.date(12, 1, hour: 0)))  // día 1 a medianoche: dentro
        filas.append(tx(-999, "Enero", bcp, comida, Self.eneroMedianoche))  // 1-ene-2027 a medianoche: fuera
        filas.append(tx(-300, "Noviembre", bcp, comida, Self.date(11, 30, hour: 23)))
        try context.save()
        let elegibles = GastoDelMesCalculo.cuentasElegibles(
            [bcp, visa, dolares, excluida], incluidas: [], excluidas: [])
        return Escenario(context: context, transactions: filas, elegibles: elegibles, bcp: bcp, visa: visa, dolares: dolares)
    }

    private func diciembre() throws -> DateInterval {
        try #require(GastoDelMesCalculo.mes(de: Self.date(12, 15), calendar: Self.calendar))
    }

    private func calcular(_ e: Escenario) throws -> GastoDelMesCalculo.Resultado {
        GastoDelMesCalculo.calcular(
            movimientos: e.transactions, mes: try diciembre(), cuentasElegibles: e.elegibles, divisa: "PEN",
            converter: IdentityConverter())
    }

    // MARK: - El mes

    @Test func elMes_elUltimoDia_cierraEn235959() throws {
        let mes = try #require(GastoDelMesCalculo.mes(de: Self.date(12, 31), calendar: Self.calendar))
        let enero = try #require(Self.calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        #expect(mes.start == Self.date(12, 1, hour: 0))
        #expect(mes.end == enero.addingTimeInterval(-1))
        #expect(!mes.contains(enero), "el día 1 del mes siguiente a medianoche no puede caer en este mes")
    }

    // MARK: - Las dos vistas suman el gasto del mes

    @Test func total_esElGastoDelMes_conSigno_sinIngresosNiAjustesNiTransferencias() throws {
        let r = try calcular(try escenario())
        // 100 + 50 + 30 − 20 + 80 + 40 + 25 + 37,5 + 15 = 357,5
        #expect(abs(r.total - 357.5) < 0.001)
    }

    @Test func rankingDeComercios_sumaElGastoDelMes() throws {
        let r = try calcular(try escenario())
        let suma = r.comercios.reduce(0) { $0 + $1.monto } + r.sinComercio
        #expect(abs(suma - r.total) < 0.001)
        #expect(r.comprasSinComercio == 1)
        #expect(abs(r.sinComercio - 25) < 0.001)
    }

    @Test func repartoPorCuenta_sumaElGastoDelMes() throws {
        let e = try escenario()
        let r = try calcular(e)
        let suma = r.cuentas.reduce(0) { $0 + $1.monto }
        #expect(abs(suma - r.total) < 0.001)
        let visa = try #require(r.cuentas.first { $0.id == e.visa.persistentModelID })
        #expect(abs(visa.monto - 60) < 0.001, "la devolución de 20 resta de la Visa")
        let dolares = try #require(r.cuentas.first { $0.id == e.dolares.persistentModelID })
        #expect(abs(dolares.monto - 37.5) < 0.001, "la cuenta en dólares suma en soles")
        #expect(!r.cuentas.contains { $0.nombre == "Excluida" })
    }

    /// Paridad con el hero del Panel: con el mismo intervalo, el widget suma la MISMA cifra.
    @Test func total_coincideConElGastoDelMesDelHero() throws {
        let e = try escenario()
        let mes = try diciembre()
        let r = try calcular(e)
        let noviembre = DateInterval(start: Self.date(11, 1, hour: 0), end: mes.start.addingTimeInterval(-1))
        let hero = HeroBucketsCalculator.calculate(
            transactions: e.transactions, monthInterval: mes, prevInterval: noviembre, periodInterval: mes,
            eligibleAccountIDs: e.elegibles, currencyCode: "PEN", converter: IdentityConverter())
        #expect(abs(hero.monthExpense - r.total) < 0.001)
    }

    // MARK: - Comercios

    @Test func comercio_agrupaLaMismaDescripcion_yCuentaSoloLasCompras() throws {
        let r = try calcular(try escenario())
        let wong = try #require(r.comercios.first)
        #expect(wong.id == MerchantCanonicalizer.canonicalize("Wong"))
        #expect(abs(wong.monto - 160) < 0.001, "100 + 50 + 30 − 20")
        #expect(wong.compras == 3, "la devolución no es una compra")
        #expect(r.comercios.map(\.nombre).prefix(3) == ["Wong", "Tottus", "Rappi"])
    }

    @Test func otrosComercios_juntaLoQueNoEntraEnLosCinco() {
        let comercios = (1...8).map {
            GastoDelMesCalculo.Comercio(id: "c\($0)", nombre: "C\($0)", compras: 1, monto: Double(100 - $0))
        }
        let r = GastoDelMesCalculo.Resultado(
            total: comercios.reduce(0) { $0 + $1.monto }, comercios: comercios, sinComercio: 0,
            comprasSinComercio: 0, cuentas: [])
        #expect(r.comerciosArriba.count == 5)
        #expect(r.otrosComercios.cantidad == 3)
        #expect(abs(r.otrosComercios.monto - (92 + 93 + 94)) < 0.001)
        #expect(abs(r.fraccion(r.total) - 1) < 0.0001)
    }

    @Test func sinGastos_estaVacio() throws {
        let e = try escenario()
        let r = GastoDelMesCalculo.calcular(
            movimientos: e.transactions,
            mes: DateInterval(start: Self.date(6, 1, hour: 0), end: Self.date(6, 30, hour: 23)),
            cuentasElegibles: e.elegibles, divisa: "PEN", converter: IdentityConverter())
        #expect(r.estaVacio)
        #expect(r.total == 0)
        #expect(r.fraccion(10) == 0)
    }

    @Test func filtroDeCuentas_soloLaElegida() throws {
        let e = try escenario()
        let soloVisa = GastoDelMesCalculo.cuentasElegibles(
            [e.bcp, e.visa, e.dolares], incluidas: [e.visa.persistentModelID], excluidas: [])
        let r = GastoDelMesCalculo.calcular(
            movimientos: e.transactions, mes: try diciembre(), cuentasElegibles: soloVisa, divisa: "PEN",
            converter: IdentityConverter())
        #expect(abs(r.total - 60) < 0.001)
        #expect(r.cuentas.count == 1)
    }
}
