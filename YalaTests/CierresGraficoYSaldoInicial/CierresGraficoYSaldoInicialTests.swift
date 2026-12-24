//
//  CierresGraficoYSaldoInicialTests.swift
//  YalaTests
//
//  Los dos cierres de 2.3.1 (5): el gráfico del Panel (YALA-IOS-1H) y guardar una cuenta con saldo inicial
//  (YALA-IOS-1J). Los dos salen de un monto que `Decimal` no representa: con infinito, `Decimal(_:)` cierra la app; desde
//  ~1e145 devuelve NaN, y un NaN en la curva deja el rango del eje sin orden.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

/// Montos que no son un número con el que se pueda operar. 1e150 y 1e308 son finitos, pero no caben en `Decimal`.
private let montosNoValidos: [Double] = [
    .nan, .infinity, -.infinity, 1e150, -1e150, 1e308, .greatestFiniteMagnitude, -.greatestFiniteMagnitude,
]

@Suite("El rango del gráfico aguanta puntos que no son un número")
struct RangoDelGraficoTests {

    private func rango(_ valores: [Double], gasto: Bool) -> ClosedRange<Double> {
        let puntos = valores.enumerated().map {
            BarPoint(date: Date(timeIntervalSince1970: Double($0.offset) * 86_400), value: $0.element)
        }
        return TrendProcessingHelper.calculateYDomain(for: puntos, isExpense: gasto)
    }

    @Test(arguments: [Double.nan, .infinity, -.infinity], [true, false])
    func unPuntoNoValido_seIgnora(malo: Double, gasto: Bool) {
        let esperado = rango([50, 900], gasto: gasto)
        #expect(rango([malo, 50, 900], gasto: gasto) == esperado)
        #expect(rango([50, malo, 900], gasto: gasto) == esperado)
        #expect(rango([50, 900, malo], gasto: gasto) == esperado)
    }

    @Test(arguments: [true, false])
    func sinNingunPuntoValido_esElRangoDeSinDatos(gasto: Bool) {
        let vacio = rango([], gasto: gasto)
        #expect(rango([.nan], gasto: gasto) == vacio)
        #expect(rango([.nan, .infinity, -.infinity], gasto: gasto) == vacio)
    }

    @Test(arguments: [true, false])
    func losExtremosFinitos_danUnRangoFinito(gasto: Bool) {
        let maximo = Double.greatestFiniteMagnitude
        for valores in [[maximo], [-maximo], [-maximo, maximo], [1e300, -1e300], [1e20], [-1e20]] {
            let r = rango(valores, gasto: gasto)
            #expect(r.lowerBound.isFinite && r.upperBound.isFinite)
        }
    }

    /// Las cifras de antes del arreglo, escritas a mano.
    @Test func losMontosNormales_danElMismoRango() {
        #expect(rango([], gasto: true) == 0...100)
        #expect(rango([], gasto: false) == -100...100)
        #expect(rango([0], gasto: false) == -100...100)
        #expect(rango([5_000, 8_000], gasto: false) == 4_700...8_300)
        #expect(rango([-50, 100], gasto: false) == -150...200)
        #expect(rango([50, 4_000], gasto: true) == 0...4_200)
        #expect(rango([-80, -200], gasto: true) == -200...100)
    }
}

@MainActor
@Suite("Un monto no válido no cierra la app al convertir, guardar o dibujar", .serialized)
struct MontoNoValidoTests {

    /// El contexto con la tasa puesta y la divisa principal en soles; restaura la preferencia al acabar.
    private func conSoles(_ prueba: (ModelContext) throws -> Void) throws {
        let clave = "defaultCurrencyCode"
        let original = UserDefaults.standard.string(forKey: clave)
        UserDefaults.standard.set("PEN", forKey: clave)
        defer {
            if let original {
                UserDefaults.standard.set(original, forKey: clave)
            } else {
                UserDefaults.standard.removeObject(forKey: clave)
            }
        }
        let context = try makeTestContext()
        context.insert(try ExchangeRate(dateKey: "2020-01-01", base: "USD", ratesDictionary: ["USD": 1.0, "PEN": 3.5]))
        try context.save()
        try prueba(context)
    }

    private func cuenta(_ moneda: String, _ context: ModelContext) -> (Account, Subcategory) {
        let account = makeTestAccount(context: context, name: "Banco", currencyCode: moneda)
        let category = makeTestCategory(context: context)
        return (account, makeTestSubcategory(context: context, category: category))
    }

    // MARK: - Conversión

    @Test(arguments: montosNoValidos, ["PEN", "USD"])
    func convertir_dejaCeroYSinReintento(monto: Double, moneda: String) throws {
        try conSoles { context in
            let tx = TransactionItem(date: .now, amount: monto, currencyCode: moneda)
            context.insert(tx)
            tx.recalculatePreferredCurrency(context: context)
            #expect(tx.amountInPreferredCurrency == 0)
            #expect(tx.exchangeRate == 1)
            #expect(tx.preferredCurrencyCode == "PEN")
            #expect(!tx.isExchangeRateProvisional)
        }
    }

    @Test func convertirMontosNormales_daLoMismo() throws {
        try conSoles { context in
            for monto in [0, 0.01, -25.5, 1_000, 9_999_999_999.99, 1e20] {
                let tx = TransactionItem(date: .now, amount: monto, currencyCode: "USD")
                context.insert(tx)
                tx.recalculatePreferredCurrency(context: context)
                #expect(abs(tx.amountInPreferredCurrency - monto * 3.5) <= abs(monto) * 1e-12)
            }
        }
    }

    // MARK: - Saldo inicial y ajuste

    @Test(arguments: montosNoValidos)
    func saldoInicialNoValido_conservaElQueHabia(monto: Double) throws {
        try conSoles { context in
            let (account, sub) = cuenta("PEN", context)
            let previo = InitialBalanceService.setInitialBalance(
                amount: 500, for: account, subcategory: sub, allTransactions: [], context: context)
            let resultado = InitialBalanceService.setInitialBalance(
                amount: monto, for: account, subcategory: sub, allTransactions: [previo], context: context)
            #expect(resultado === previo)
            #expect(!previo.isDeleted)
            #expect(resultado.amount == 500)
            #expect(resultado.amountInPreferredCurrency == 500)
        }
    }

    @Test(arguments: montosNoValidos)
    func saldoInicialNoValido_sinUnoPrevio_naceEnCero(monto: Double) throws {
        try conSoles { context in
            let (account, sub) = cuenta("USD", context)
            let tx = InitialBalanceService.setInitialBalance(
                amount: monto, for: account, subcategory: sub, allTransactions: [], context: context)
            #expect(tx.amount == 0)
            #expect(tx.amountInPreferredCurrency == 0)
        }
    }

    @Test(arguments: montosNoValidos)
    func ajusteNoValido_noMueveElSaldo(monto: Double) throws {
        try conSoles { context in
            let (account, sub) = cuenta("PEN", context)
            let tx = InitialBalanceService.createAdjustment(
                targetBalance: monto, currentBalance: 500, for: account, subcategory: sub, date: .now, context: context)
            #expect(tx.amount == 0)
            #expect(tx.amountInPreferredCurrency == 0)
        }
    }

    // MARK: - Lo que se escribe en los formularios

    /// 400 cifras dan infinito (cerraba al guardar); 200 cifras se guardaban y cerraban el Panel en cada arranque.
    @Test(arguments: [200, 400])
    func laCuentaNueva_noSeGuardaConUnNumeroImposible(cifras: Int) throws {
        try conSoles { context in
            let vm = AccountFormViewModel(accountToEdit: nil, existingNames: [])
            vm.setContext(context)
            vm.name = "Banco"
            vm.balanceText = String(repeating: "9", count: cifras)
            #expect(vm.parsedBalanceAmount == nil)
            #expect(!vm.canSave)
            #expect(!vm.saveAccount(context: context))
            let cuentas = try context.fetch(FetchDescriptor<Account>())
            #expect(cuentas.isEmpty)
        }
    }

    @Test func leerLoEscrito() {
        let us = Locale(identifier: "en_US")
        #expect(AmountInputHelper.parseDecimal(String(repeating: "9", count: 400), locale: us) == 0)
        #expect(AmountInputHelper.parseDecimal(String(repeating: "9", count: 200), locale: us) == 0)
        #expect(AmountInputHelper.parseDecimal("NaN", locale: us) == 0)
        #expect(AmountInputHelper.parseDecimal("", locale: us) == 0)
        #expect(AmountInputHelper.parseDecimal("1,234.56", locale: us) == 1_234.56)
        #expect(AmountInputHelper.parseDecimal("100000000000000000000", locale: us) == 1e20)
    }

    // MARK: - Cambiar de divisa con la fila ya guardada

    @Test(arguments: montosNoValidos.filter { !$0.isNaN })
    func cambiarLaDivisaDeLaCuenta_dejaElNumeroComoEstaba(monto: Double) throws {
        try conSoles { context in
            let tx = TransactionItem(date: .now, amount: monto, currencyCode: "PEN")
            context.insert(tx)
            let resultado = AccountCurrencyMigrationService.convertHistory(rows: [tx], to: "USD", context: context)
            #expect(resultado.convertedCount == 1)
            #expect(tx.amount == monto)
            #expect(tx.currencyCode == "USD")
            #expect(tx.amountInPreferredCurrency == 0)
        }
    }

    /// El cambio de moneda principal reescribe el convertido de todos los registros.
    @Test func laMonedaPrincipal_leeElImporteParaSumar() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appendingPathComponent("Yala/Services/CurrencyChangeService.swift"), encoding: .utf8)
        #expect(codigo.contains("transaction.summableAmount,"))
        #expect(!codigo.contains("Decimal(transaction.amount)"))
    }

    // MARK: - El Panel con la fila ya guardada

    /// Quien guardó el número en 2.3.1 lo sigue teniendo (el convertido, NaN, vuelve del disco como 0): el Panel abre y
    /// la fila no cuenta. Todos los puntos tienen que ser números: Swift Charts también cierra la app con un NaN.
    @Test(arguments: [TrendType.balance, .income, .expense])
    func laCurva_abreConLaFilaYaGuardada(metrica: TrendType) throws {
        try conSoles { context in
            let (account, _) = cuenta("PEN", context)
            let ahora = Date(timeIntervalSince1970: 1_781_524_800)  // 15 jun 2026, 12:00 UTC
            let ayer = ahora.addingTimeInterval(-86_400)
            for (monto, fecha) in [(100.0, ayer.addingTimeInterval(-86_400)), (1e200, ayer), (-1e200, ayer)] {
                let tx = TransactionItem(
                    date: fecha, amount: monto, currencyCode: "PEN", amountInPreferredCurrency: monto == 100 ? 100 : 0,
                    preferredCurrencyCode: "PEN")
                context.insert(tx)
                tx.account = account
            }
            let filas = try context.fetch(FetchDescriptor<TransactionItem>())
            #expect(filas.count == 3)
            let resultado = TrendDataProcessor.processTrendData(
                transactions: filas, accounts: [account], metric: metrica, period: .last7Days, grouping: .day,
                interval: DateInterval(start: ayer.addingTimeInterval(-5 * 86_400), end: ahora), currencyCode: "PEN",
                asOf: ahora)
            #expect(resultado.yDomain.lowerBound.isFinite && resultado.yDomain.upperBound.isFinite)
            let malos = resultado.rawPoints.filter { !$0.value.isFinite }
            #expect(malos.isEmpty)
            if metrica == .balance { #expect(resultado.finalBalance == 100) }
            #expect(AccountBalanceCalculator.currentBalance(for: account, allTransactions: filas, asOf: ahora) == 100)
            var nativo: [String: Decimal] = [:]
            for fila in filas { LiveBalanceCalculator.addNative(fila, to: &nativo) }
            #expect(nativo == ["PEN": 100])
        }
    }
}
