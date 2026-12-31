//
//  MonedaDelPresupuestoTests.swift
//  YalaTests
//
//  La moneda de un presupuesto (YAL-918): cuál se propone al crear, que la elegida a mano se queda, que al cambiarla el
//  límite pasa a ella al cambio de hoy, y que lo guardado la lleva y convierte lo gastado.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Moneda del presupuesto · la que se propone")
struct MonedaDelPresupuestoPropuestaTests {

    private func moneda(_ cuentas: [String], actual: String = "EUR", elegida: Bool = false) -> String {
        MonedaDelPresupuesto.alCambiarCuentas(actual: actual, elegidaAMano: elegida, principal: "EUR", deLasCuentas: cuentas)
    }

    @Test func principalEuros_sinCuentas_proponeEuros() {
        #expect(moneda([]) == "EUR")
    }

    @Test func unaSolaCuentaEnOtraMoneda_proponeLaDeLaCuenta() {
        #expect(moneda(["USD"]) == "USD")
    }

    @Test func variasCuentas_vuelveALaPrincipal() {
        #expect(moneda(["USD", "PEN"], actual: "USD") == "EUR")
        #expect(moneda([], actual: "USD") == "EUR", "Al quitar la única cuenta vuelve la principal.")
    }

    @Test func laElegidaAMano_noLaPisaNingunaCuenta() {
        #expect(moneda(["USD"], actual: "PEN", elegida: true) == "PEN")
        #expect(moneda([], actual: "PEN", elegida: true) == "PEN")
    }
}

@Suite("Moneda del presupuesto · el límite al cambiarla", .serialized)
@MainActor
struct LimiteEnMonedaTests {

    /// 1 USD = 4 PEN = 0,8 EUR.
    private struct Conversor: CurrencyConverting {
        private let porDolar: [String: Decimal] = ["USD": 1, "PEN": 4, "EUR": Decimal(string: "0.8")!]
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal {
            amount / porDolar[from]! * porDolar[to]!
        }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal {
            convert(amount, from: from, to: to, on: .now)
        }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (convert(amount, from: from, to: to, on: date), .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (convertWithLatestRate(amount, from: from, to: to), .exact) }
    }

    private func texto(_ monto: Double) -> String { AmountInputHelper.formatWithGrouping(monto) }

    @Test func loRecienEscrito_seConvierte() {
        var limite = LimiteEnMoneda()
        #expect(limite.cambiar("500", de: "PEN", a: "USD", converter: Conversor()) == texto(125))
    }

    /// 100 PEN → 33,33 en una moneda de cambio feo → de vuelta: el número que se escribió, sin céntimos perdidos.
    @Test func idaYVueltaPorVariasMonedas_daLoEscrito() {
        var limite = LimiteEnMoneda()
        var campo = "333.33"
        campo = limite.cambiar(campo, de: "PEN", a: "USD", converter: Conversor())
        campo = limite.cambiar(campo, de: "USD", a: "EUR", converter: Conversor())
        campo = limite.cambiar(campo, de: "EUR", a: "PEN", converter: Conversor())
        #expect(campo == texto(333.33))
    }

    @Test func siSeEscribeOtroLimite_seConvierteEse() {
        var limite = LimiteEnMoneda()
        _ = limite.cambiar("500", de: "PEN", a: "USD", converter: Conversor())
        #expect(limite.cambiar("200", de: "USD", a: "PEN", converter: Conversor()) == texto(800))
    }

    @Test func sinLimiteEscrito_elCampoSigueVacio() {
        var limite = LimiteEnMoneda()
        #expect(limite.cambiar("", de: "PEN", a: "USD", converter: Conversor()).isEmpty)
        #expect(limite.cambiar("100", de: "USD", a: "PEN", converter: Conversor()) == texto(400),
                "Tras un campo vacío, lo escrito después se convierte desde su moneda.")
    }

    // MARK: El asistente

    @Test func asistente_elegirMoneda_convierteElTope_yViajaAlFormulario() {
        let estado = AsistentePresupuestoEstado()
        estado.empezar(periodo: .monthly)
        #expect(estado.monedaElegida == nil, "Sin elegirla, el asistente propone la principal.")
        estado.topeTexto = "500"
        estado.elegirMoneda("USD", actual: "PEN", converter: Conversor())
        #expect(estado.monedaElegida == "USD")
        #expect(estado.tope == 125)
        let prefill = AsistentePresupuestoLogica.alFormulario(
            estado.respuestas, subcategorias: [], aviso: .none, moneda: estado.monedaElegida)
        #expect(prefill.currencyCode == "USD")
        #expect(prefill.limit == 125)
        estado.empezar(periodo: .monthly)
        #expect(estado.monedaElegida == nil, "Otro presupuesto vuelve a proponer la principal.")
    }

    @Test func asistente_sinElegirMoneda_elFormularioProponeLaSuya() {
        let r = AsistentePresupuestoLogica.Respuestas(tope: 500, nombre: "Comida")
        #expect(AsistentePresupuestoLogica.alFormulario(r, subcategorias: [], aviso: .none).currencyCode == nil)
    }

    // MARK: Lo guardado

    /// Se guarda en la moneda elegida, y lo gastado en cada cuenta sale convertido a ella: es la cifra de la lista, el
    /// detalle, el widget y los avisos (`calculateSpendingChecked`).
    @Test func guardado_llevaLaMoneda_yConvierteLoGastado() throws {
        let context = try makeTestContext()
        let soles = Account(name: "Soles", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard", type: "checking")
        let dolares = Account(name: "Dólares", currencyCode: "USD", colorHex: "#6366F1", iconName: "creditcard", type: "checking")
        let comida = Yala.Category(name: "Comida", colorHex: "#FF4DA6", isIncome: false)
        let super_ = Subcategory(name: "Súper", category: comida)
        context.insert(soles)
        context.insert(dolares)
        context.insert(comida)
        context.insert(super_)
        let gastos = [
            TransactionItem(date: .now, amount: -200, currencyCode: "PEN", category: comida, subcategory: super_, account: soles),
            TransactionItem(date: .now, amount: -30, currencyCode: "USD", category: comida, subcategory: super_, account: dolares),
        ]
        gastos.forEach(context.insert)
        try context.save()

        let viewModel = BudgetEditorViewModel()
        viewModel.setContext(context, deletionService: EntityDeletionService.shared)
        func guardar(_ existente: Budget?, limite: Double, moneda: String) throws -> Budget {
            _ = viewModel.saveBudget(
                existing: existente, name: "Comida", limitAmount: limite, currencyCode: moneda, periodType: .monthly,
                startDate: .now, endDate: .now, isActive: true, selectedAccounts: [], selectedSubcategories: [],
                selectedTags: [], selectedNeeds: [], alertEnabled: false, alertThresholds: [], includeSharedExpenses: true)
            return try #require(try context.fetch(FetchDescriptor<Budget>()).first)
        }
        func gastado(_ budget: Budget) -> Double {
            BudgetsViewModel.calculateSpendingChecked(
                budget: budget, transactions: gastos, interval: BudgetPeriodInterval.current(for: budget, now: .now, calendar: .current),
                converter: Conversor()).spent
        }

        let budget = try guardar(nil, limite: 500, moneda: "PEN")
        #expect(budget.currencyCode == "PEN")
        #expect(abs(gastado(budget) - 320) < 0.001)

        let editado = try guardar(budget, limite: 125, moneda: "USD")
        #expect(editado.currencyCode == "USD")
        #expect(editado.limitAmount == 125)
        #expect(abs(gastado(editado) - 80) < 0.001)
    }
}
