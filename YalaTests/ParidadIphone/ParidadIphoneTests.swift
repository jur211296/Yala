//
//  ParidadIphoneTests.swift
//  YalaTests
//
//  Los ejemplos de los tickets `2026-12-29-paridad-errores-de-la-app-1` y `-2` en la app. Los mismos números, en la web:
//  `webapp/test/paridad-iphone/ejemplos.test.ts`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Paridad con la web: los errores de la app (29-dic-2026)", .serialized)
struct ParidadIphoneTests {

    private let calendar = Calendar.current
    private let ropa = YalaCategory(name: "Ropa", colorHex: "#FF0000", isIncome: false)
    private let sueldo = YalaCategory(name: "Sueldo", colorHex: "#00FF00", isIncome: true)

    private func dia(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 12)) ?? .distantPast
    }

    private var diciembre: DateInterval { DateInterval(start: dia(1), end: dia(29)) }

    private func tx(
        _ importe: Double, _ day: Int, _ categoria: YalaCategory?, sub: Subcategory? = nil, tags: [YalaTag] = [], nota: String = ""
    ) -> TransactionItem {
        TransactionItem(
            date: dia(day), amount: importe, currencyCode: "PEN", note: nota, category: categoria, subcategory: sub, tags: tags,
            amountInPreferredCurrency: importe, preferredCurrencyCode: "PEN"
        )
    }

    // MARK: - EST-07 · El flujo resta las devoluciones

    private func flujo(_ txs: [TransactionItem]) -> SankeyData {
        SankeyFlowCalculator.compute(
            transactions: txs, interval: diciembre, currencyCode: "PEN", converter: MockCurrencyConverter())
    }

    @Test("Compra de 100 y devolución de 30: el flujo dibuja 70, y la subcategoría también")
    func flujo_laDevolucionResta() {
        let polos = Subcategory(name: "Polos", colorHex: nil, category: ropa)
        let r = flujo([tx(-100, 5, ropa, sub: polos), tx(30, 9, ropa, sub: polos)])
        #expect(r.nodes(in: .expenseCategory).map(\.amount) == [70])
        #expect(r.nodes(in: .expenseSubcategory).map(\.amount) == [70])
        #expect(r.totalExpense == 70)
        #expect(r.pool == 70)
    }

    @Test("Un ingreso devuelto resta del lado de los ingresos")
    func flujo_unIngresoDevueltoResta() {
        let r = flujo([tx(3000, 1, sueldo), tx(-500, 2, sueldo), tx(-100, 5, ropa)])
        #expect(r.totalIncome == 2500)
        #expect(r.nodes(in: .income).map(\.amount) == [2500])
    }

    @Test("Una categoría en la que devolvieron más de lo gastado no se dibuja, ni sus subcategorías")
    func flujo_loDevueltoDeMasNoSeDibuja() {
        let viajes = YalaCategory(name: "Viajes", colorHex: "#0000FF", isIncome: false)
        let hotel = Subcategory(name: "Hotel", colorHex: nil, category: viajes)
        let vuelo = Subcategory(name: "Vuelo", colorHex: nil, category: viajes)
        let r = flujo([tx(-100, 5, ropa), tx(-200, 6, viajes, sub: hotel), tx(260, 9, viajes, sub: vuelo)])
        #expect(r.nodes(in: .expenseCategory).map(\.name) == ["Ropa"])
        #expect(r.nodes(in: .expenseSubcategory).isEmpty)
        #expect(r.totalExpense == 100)
        #expect(!r.links.contains { $0.amount <= 0 })
    }

    @Test("Un gasto devuelto entero no deja flujo")
    func flujo_devueltoEntero_vacio() {
        #expect(!flujo([tx(-100, 5, ropa), tx(100, 9, ropa)]).hasFlow)
    }

    // MARK: - EST-08 · Las necesidades restan las devoluciones

    @Test("Gasto de 100 el día 5 y devolución de 50 el 9: Opcional 50, no 150")
    func necesidades_laDevolucionResta() {
        let antojos = Subcategory(
            name: "Antojos", colorHex: nil, natureRawValue: SubcategoryNeed.optional.rawValue, category: ropa)
        let puntos = NeedTrendHelper.calculateTrend(
            transactions: [tx(-100, 5, ropa, sub: antojos), tx(50, 9, ropa, sub: antojos)],
            grouping: .day, interval: diciembre, preferredCurrency: .pen, converter: MockCurrencyConverter())
        #expect(puntos.map(\.optional) == [100, -50])
        #expect(NeedTrendHelper.netAmount(of: .optional, in: puntos) == 50)
        #expect(NeedTrendHelper.netAmount(of: .essential, in: puntos) == 0)
        #expect(NeedSelectionLogic.amount(of: puntos[1], for: [.optional]) == -50)
    }

    // MARK: - EST-02 · «Suscripciones» al mes

    private func pago(
        _ importe: Double, _ recurrencia: RecurrenceType, tipo: TransactionType = .expense, cada: Int = 1
    ) -> ScheduledPayment {
        ScheduledPayment(
            name: "Pago", amount: importe, currencyCode: "PEN", transactionType: tipo.rawValue,
            recurrenceType: recurrencia.rawValue, recurrenceInterval: cada, nextDueDate: dia(28),
            paymentCategory: PaymentCategory.subscription.rawValue)
    }

    @Test("Netflix de 45 al mes y un seguro de 360 al año son 75 al mes; un ingreso no cuenta")
    func suscripciones_equivalenteMensual() {
        let cuenta = Account(name: "BCP", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "bank")
        let gasto = tx(-10, 5, ropa)
        gasto.account = cuenta
        let data = InsightsCalculator.calculate(
            transactions: [gasto], accounts: [cuenta], categories: [ropa], budgets: [],
            scheduledPayments: [pago(45, .monthly), pago(360, .yearly), pago(500, .monthly, tipo: .income)],
            period: .thisMonth, criteria: FilterCriteria(), currencyCode: "PEN", customRange: nil, now: dia(15))
        #expect(abs(data.quickStats.subscriptionsTotal - 75) < 0.001)
        #expect(abs(data.commitments.activeSubscriptionsMonthly - 75) < 0.001)
        #expect(data.commitments.activeSubscriptionsCount == 2)
    }

    @Test("El multiplicador mensual, como el de la web")
    func multiplicadorMensual() {
        #expect(EquivalenteMensual.multiplicador(de: pago(1, .daily, cada: 2)) == 15)
        #expect(EquivalenteMensual.multiplicador(de: pago(1, .weekly)) == 4.33)
        #expect(EquivalenteMensual.multiplicador(de: pago(1, .monthly, cada: 3)) == 1.0 / 3.0)
        #expect(EquivalenteMensual.multiplicador(de: pago(1, .yearly)) == 1.0 / 12.0)
    }

    // MARK: - EST-50 · La etiqueta hereda el lado de la fila de arriba

    @Test("Un sueldo con etiqueta, moneda o necesidad es un ingreso bajo «Ingresos» y un gasto lo es bajo «Gastos»")
    func comparativa_heredaElLado() throws {
        let trabajo = YalaTag(name: "Trabajo", colorHex: "#FF0000")
        let txs = [tx(3000, 1, sueldo, tags: [trabajo]), tx(-100, 5, ropa, tags: [trabajo])]
        for nivel in [ReportGroupingDimension.etiqueta, .divisa, .naturaleza] {
            let arbol = PivotTableCalculator.buildTree(
                currentTransactions: txs, previousTransactions: [], hierarchy: [.tipo, nivel], preferredCurrency: "PEN",
                allTags: [trabajo], converter: MockCurrencyConverter())
            let ingresos = try #require(arbol.first { $0.isIncome }?.children.first)
            let gastos = try #require(arbol.first { !$0.isIncome }?.children.first)
            #expect(ingresos.isIncome && ingresos.amount == 3000, "\(nivel)")
            #expect(!gastos.isIncome && gastos.amount == -100, "\(nivel)")
            #expect(PivotTableCalculator.shownChange(of: ingresos) == 3000, "\(nivel)")
        }
    }

    @Test("El lado llega también con otro nivel en medio")
    func comparativa_heredaElLadoDosNivelesAbajo() throws {
        let trabajo = YalaTag(name: "Trabajo", colorHex: "#FF0000")
        let arbol = PivotTableCalculator.buildTree(
            currentTransactions: [tx(3000, 1, sueldo, tags: [trabajo])], previousTransactions: [],
            hierarchy: [.tipo, .etiqueta, .divisa], preferredCurrency: "PEN", allTags: [trabajo],
            converter: MockCurrencyConverter())
        #expect(try #require(arbol.first?.children.first?.children.first).isIncome)
    }

    // MARK: - REG-27 · «Nota contiene…» sin tildes

    @Test("«cafe» encuentra «Café con Ana»", arguments: ["cafe", "CAFÉ", "café con", ""])
    func nota_sinTildes(_ busqueda: String) {
        var criteria = FilterCriteria()
        criteria.searchText = busqueda
        #expect(FilterService.filter(transactions: [tx(-10, 5, ropa, nota: "Café con Ana")], criteria: criteria).count == 1)
    }

    @Test("Una nota que no lo dice, o vacía, no sale")
    func nota_loQueNoCasa() {
        #expect(!FilterService.noteMatches("Té con Ana", searchText: "cafe"))
        #expect(!FilterService.noteMatches(nil, searchText: "cafe"))
    }

    // MARK: - PAGO-64 · La TEA que nadie tocó no se reescribe

    @Test("Abrir y guardar conserva la TEA: 20,000 en 36 cuotas siguen en 572.22", arguments: ["en_US", "es_ES", "pt_BR"])
    func tea_sinTocar_esLaMisma(_ region: String) throws {
        let locale = Locale(identifier: region)
        guard case .tea(let exacta) = InteresCuotasLogic.teaDesdeCuota(monto: 20_000, cuota: 572.22, cuotas: 36) else {
            Issue.record("sin TEA")
            return
        }
        var campo = TeaEditable()
        campo.poner(exacta, locale: locale)
        #expect(campo.fraccion(locale: locale) == exacta)
        #expect(CuotasCalculo.cuotaCalculada(monto: 20_000, tea: campo.fraccion(locale: locale), cuotas: 36) == 572.22)

        // Con el texto de dos decimales, que es lo que se guardaba, la cuota se movía.
        let redondeada = MontoEditableLocal.valor(campo.texto, locale: locale) / 100
        #expect(CuotasCalculo.cuotaCalculada(monto: 20_000, tea: redondeada, cuotas: 36) == 572.18)
    }

    @Test("Si la persona escribe otra TEA, manda la suya; vacía, cero")
    func tea_tocada_mandaLaEscrita() {
        let locale = Locale(identifier: "en_US")
        var campo = TeaEditable()
        campo.poner(0.0193456, locale: locale)
        campo.texto = "45.5"
        #expect(abs(campo.fraccion(locale: locale) - 0.455) < 1e-12)
        campo.texto = ""
        #expect(campo.fraccion(locale: locale) == 0)
        #expect(campo.estaVacia)
    }

    // MARK: - PAGO-07 · Eliminar un pago planificado no borra registros

    @Test("Los registros del mes, los de antes y los futuros se quedan sin enlace; el borrador pendiente se va")
    func eliminarPago_conservaLosRegistros() throws {
        let context = try makeTestContext()
        defer { EntityDeletionService.shared.setContext(nil) }
        let cuenta = makeTestAccount(context: context, name: "BCP")
        let alquiler = ScheduledPayment(name: "Alquiler", amount: 1500, currencyCode: "PEN", nextDueDate: .now)
        context.insert(alquiler)
        let id = alquiler.id.uuidString
        let mes = calendar.startOfMonth(for: .now)
        for offset in [-1, 0, 1] {
            let fecha = try #require(calendar.date(byAdding: .month, value: offset, to: mes))
            let registro = TransactionItem(date: fecha, amount: -1500, currencyCode: "PEN", note: "Alquiler", account: cuenta)
            registro.scheduledPaymentID = id
            context.insert(registro)
        }
        for estado in [DraftStatus.pending, .approved] {
            let borrador = InboxDraft(note: "Alquiler", amount: -1500, status: estado)
            borrador.sourceScheduledPaymentID = id
            context.insert(borrador)
        }
        try context.save()

        EntityDeletionService.shared.setContext(context)
        try EntityDeletionService.shared.deleteScheduledPayment(alquiler)

        let registros = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(registros.count == 3)
        #expect(registros.reduce(0) { $0 + $1.amount } == -4500, "El saldo de la cuenta no cambia")
        #expect(registros.allSatisfy { $0.scheduledPaymentID == nil })
        #expect(try context.fetchCount(FetchDescriptor<ScheduledPayment>()) == 0)
        #expect(try context.fetch(FetchDescriptor<InboxDraft>()).map(\.status) == [.approved])
    }

    // MARK: - PANEL-50 y AJU-33 · Los textos

    @Test("La nota de la tasa de entrada ya no dice «promedio», y la web no es «en lectura», en los 16 idiomas")
    func textos() throws {
        let promedio = ["promedio", "average", "durchschnitt", "moyenne", "media", "média", "gemiddelde", "średnia", "平均"]
        let lectura = ["lectura", "read-only", "ansehen", "lecture", "lettura", "leitura", "lezen", "odczytu", "閲覧", "只读"]
        #expect(SupportedLocale.allCases.count == 16)
        for locale in SupportedLocale.allCases {
            let textos = StringsFileParser.parseStrings(forLocale: locale.code)
            let nota = try #require(textos["panel.fxPnL.averageNote"], "\(locale.code)").lowercased()
            let navegador = try #require(textos["connectedBrowsers.link.doneBody"], "\(locale.code)").lowercased()
            #expect(!promedio.contains { nota.contains($0) }, "\(locale.code): \(nota)")
            #expect(!lectura.contains { navegador.contains($0) }, "\(locale.code): \(navegador)")
            #expect(navegador.contains("%@"), "\(locale.code)")
        }
    }
}
