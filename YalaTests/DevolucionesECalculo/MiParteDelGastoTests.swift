//
//  MiParteDelGastoTests.swift
//  YalaTests / DevolucionesECalculo
//
//  «Mi parte» de un gasto con devoluciones (propuesta E, YAL-921). Un gasto de S/ 100 con devoluciones de 30, 30 y 25
//  cuenta 100, 70, 40 y 15 en todas las pantallas, en la fecha del gasto; los ingresos no se mueven y los saldos siguen al
//  dinero real. Los casos sueltos están en `casos-mi-parte.json`, que la web repite en TypeScript.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · mi parte del gasto", .serialized)
struct MiParteDelGastoTests {

    // MARK: - Escenario

    /// Cambio por divisa y por mes: el dólar vale 3,50 en enero y 4 en cualquier otro mes.
    struct Cambio: CurrencyConverting {
        var quality: RateQuality = .exact
        func tasa(_ from: String, _ to: String, _ date: Date) -> Decimal {
            let dolar: Decimal = Calendar.current.component(.month, from: date) == 1 ? 3.5 : 4
            switch (from, to) {
            case ("USD", "PEN"): return dolar
            case ("PEN", "USD"): return 1 / dolar
            default: return 1
            }
        }
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount * tasa(from, to, date) }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { convert(amount, from: from, to: to, on: .now) }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (convert(amount, from: from, to: to, on: date), quality) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (convertWithLatestRate(amount, from: from, to: to), quality) }
    }

    @MainActor
    final class Escenario {
        let context: ModelContext
        let bcp: Account
        let restaurantes: Subcategory
        let otra: Subcategory
        let reembolsos: Subcategory
        let sueldo: Subcategory
        var filas: [TransactionItem] = []

        init() throws {
            context = try makeTestContext()
            bcp = makeTestAccount(context: context, name: "BCP")
            let comida = makeTestCategory(context: context, name: "Comida")
            let ocio = makeTestCategory(context: context, name: "Ocio")
            let ingresos = makeTestCategory(context: context, name: "Ingresos", isIncome: true)
            restaurantes = makeTestSubcategory(context: context, name: "Restaurantes", category: comida)
            otra = makeTestSubcategory(context: context, name: "Cine", category: ocio)
            reembolsos = makeTestSubcategory(context: context, name: L10n.Subcategory.refunds, category: ingresos)
            sueldo = makeTestSubcategory(context: context, name: "Sueldo", category: ingresos)
        }

        @discardableResult
        func tx(_ importe: Double, _ sub: Subcategory?, _ fecha: Date, divisa: String = "PEN", preferido: Double? = nil,
                bolsa: String? = nil) -> TransactionItem {
            let fila = TransactionItem(
                date: fecha, amount: importe, currencyCode: divisa, category: sub?.category, subcategory: sub, account: bcp,
                amountInPreferredCurrency: preferido ?? importe, preferredCurrencyCode: "PEN")
            fila.refundBagID = bolsa
            context.insert(fila)
            filas.append(fila)
            return fila
        }

        func ajuste(_ cambio: any CurrencyConverting = Cambio()) throws -> GroupBridgeStatsAdjustment {
            try context.save()
            return .build(from: filas, context: context, converter: cambio)
        }

        func flujo(_ mes: DateInterval, _ ajuste: GroupBridgeStatsAdjustment, divisa: String = "PEN",
                   _ cambio: any CurrencyConverting = Cambio()) -> CashFlowSummary {
            CashFlowCalculator.calculateCashFlow(
                transactions: filas.filter { mes.contains($0.date) }, interval: mes, grouping: .day, currencyCode: divisa, adjustment: ajuste,
                converter: cambio)
        }
    }

    static func dia(_ año: Int, _ mes: Int, _ dia: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: año, month: mes, day: dia, hour: 12)) ?? .distantPast
    }

    static func mes(_ año: Int, _ mes: Int) -> DateInterval {
        let inicio = Calendar.current.date(from: DateComponents(year: año, month: mes, day: 1)) ?? .distantPast
        let fin = Calendar.current.date(byAdding: DateComponents(month: 1, second: -1), to: inicio) ?? inicio
        return DateInterval(start: inicio, end: fin)
    }

    private let diciembre = mes(2025, 12)
    private let enero = mes(2026, 1)

    // MARK: - Los casos que repite la web

    private struct Casos: Decodable {
        struct Devolucion: Decodable { let importe: Double; let tasa: Double? }
        struct Caso: Decodable {
            let nombre: String
            let gasto: Double
            let devoluciones: [Devolucion]
            let devuelto, miParte, deMas: Double
        }
        let casos: [Caso]
    }

    @Test("Los casos de `casos-mi-parte.json`")
    func casosCompartidos() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "casos-mi-parte.json")
        let casos = try JSONDecoder().decode(Casos.self, from: Data(contentsOf: url)).casos
        #expect(casos.count == 7)
        for caso in casos {
            let enSuMoneda = caso.devoluciones.map { $0.importe * ($0.tasa ?? 1) }
            let resumen = BolsaDelGastoLogic.resumen(gasto: caso.gasto, devoluciones: enSuMoneda)
            #expect(abs(resumen.devuelto - caso.devuelto) < 0.000_001, "\(caso.nombre)")
            #expect(abs(resumen.miParte - caso.miParte) < 0.000_001, "\(caso.nombre)")
            #expect(abs(resumen.deMas - caso.deMas) < 0.000_001, "\(caso.nombre)")
            #expect(resumen.superaElGasto == (caso.deMas > 0), "\(caso.nombre)")
            #expect(abs(BolsaDelGastoLogic.neto(gasto: caso.gasto, devoluciones: enSuMoneda) + caso.miParte) < 0.000_001)
        }
    }

    @Test("Con dos gastos en la unión manda el más antiguo; a igual fecha, el mayor; y siempre el mismo")
    func dosGastosEnLaUnion() {
        typealias Fila = BolsaDelGastoLogic.Fila<Int>
        let (lunes, martes) = (Self.dia(2026, 1, 5), Self.dia(2026, 1, 6))
        #expect(BolsaDelGastoLogic.gastoQueManda([Fila(id: 1, importe: -90, fecha: martes), Fila(id: 2, importe: -10, fecha: lunes)])?.id == 2)
        #expect(BolsaDelGastoLogic.gastoQueManda([Fila(id: 1, importe: -10, fecha: lunes), Fila(id: 2, importe: -90, fecha: lunes)])?.id == 2)
        let iguales = [Fila(id: 1, importe: -10, fecha: lunes, desempate: "b"), Fila(id: 2, importe: -10, fecha: lunes, desempate: "a")]
        #expect(BolsaDelGastoLogic.gastoQueManda(iguales)?.id == 2)
        #expect(BolsaDelGastoLogic.gastoQueManda(iguales.reversed())?.id == 2)
        #expect(BolsaDelGastoLogic.reparto([Fila(id: 1, importe: 30, fecha: lunes)]) == nil, "Huérfana: no hay qué repartir")
        #expect(BolsaDelGastoLogic.reparto([Fila(id: 1, importe: -30, fecha: lunes)]) == nil, "Sin devoluciones")
    }

    // MARK: - La misma cifra en todas las pantallas

    @Test("100, 70, 40 y 15 en Panel, Estadísticas, categorías, presupuesto, widget, avisos y cuenta; ingresos quietos",
          arguments: [([], 100.0), ([30.0], 70), ([30, 30], 40), ([30, 30, 25], 15)] as [([Double], Double)])
    func enTodasLasPantallas(_ devoluciones: [Double], _ miParte: Double) throws {
        let e = try Escenario()
        let mesa = e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: devoluciones.isEmpty ? nil : "mesa")
        e.tx(-50, e.otra, Self.dia(2025, 12, 3))
        e.tx(3_000, e.sueldo, Self.dia(2025, 12, 1))
        for (indice, importe) in devoluciones.enumerated() {
            e.tx(importe, e.restaurantes, Self.dia(2026, 1, 2 + indice), bolsa: "mesa")
        }
        let ajuste = try e.ajuste()

        // Panel (flujo) y Estadísticas.
        let flujoDiciembre = e.flujo(diciembre, ajuste)
        #expect(flujoDiciembre.totalExpense == miParte + 50)
        #expect(flujoDiciembre.totalIncome == 3_000)
        let flujoEnero = e.flujo(enero, ajuste)
        #expect(flujoEnero.totalExpense == 0 && flujoEnero.totalIncome == 0, "Enero no recibe ni ingreso ni gasto")
        let estadisticas = StatisticsViewModel.periodTotals(
            filtered: e.filas.filter { diciembre.contains($0.date) }, currencyCode: "PEN", adjustment: ajuste, converter: Cambio())
        #expect(estadisticas.income == 3_000 && estadisticas.expense == miParte + 50)

        // Categorías.
        let categorias = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: e.filas, interval: diciembre, currencyCode: "PEN", adjustment: ajuste, converter: Cambio())
        #expect(categorias.first { $0.category?.name == "Comida" }?.amount == miParte)

        // Presupuesto, y la tarjeta del widget con el mismo presupuesto.
        let presupuesto = Budget(currencyCode: "PEN", limitAmount: 500, name: "Comida", periodType: "monthly", isFavorite: true)
        e.context.insert(presupuesto)
        presupuesto.setFilters(accounts: [], subcategories: [e.restaurantes], tags: [])
        #expect(BudgetsViewModel.calculateSpendingChecked(
            budget: presupuesto, transactions: e.filas, interval: diciembre, adjustment: ajuste, converter: Cambio()).spent == miParte)
        #expect(BudgetsViewModel.calculateSpendingChecked(
            budget: presupuesto, transactions: e.filas, interval: enero, adjustment: ajuste, converter: Cambio()).spent == 0)

        // Widget: el resumen del período, con el saldo real al cierre.
        let widget = WidgetDataCache.buildPeriodSummary(
            transactions: e.filas, periodStart: diciembre.start, periodEnd: diciembre.end, currencyCode: "PEN",
            adjustment: ajuste, converter: Cambio())
        #expect(widget.totalExpense == miParte + 50 && widget.totalIncome == 3_000)
        #expect(widget.topCategories.first { $0.name == "Comida" }?.amount == miParte)

        // La cuenta: lo gastado en «Solo gastos».
        #expect(AccountSpendingLogic.spentByAccount(
            e.filas, accounts: [e.bcp.persistentModelID], in: diciembre, adjustment: ajuste, key: \.persistentModelID
        ) == [e.bcp.persistentModelID: miParte + 50])

        // El saldo sigue al dinero real: nada de esto lo toca.
        #expect(AccountBalanceCalculator.currentBalance(for: e.bcp, allTransactions: e.filas)
            == Decimal(2_850 + devoluciones.reduce(0, +)))
        #expect(mesa.amount == -100)
        #expect(ajuste.isRefundedExpense(mesa) == !devoluciones.isEmpty)
    }

    @Test("Los avisos de presupuesto leen la misma cifra, con las devoluciones de todo el historial")
    func avisos() throws {
        let e = try Escenario()
        let hoy = aMomentAgoToday()
        let viejo = Calendar.current.date(byAdding: .month, value: -3, to: hoy) ?? hoy
        e.tx(-100, e.restaurantes, hoy, bolsa: "mesa")
        // Llegó antes de que se apuntara el gasto, fuera del período: se busca igual.
        e.tx(85, e.restaurantes, viejo, bolsa: "mesa")
        try e.context.save()
        let presupuesto = Budget(currencyCode: "PEN", limitAmount: 500, name: "Comida", periodType: "monthly", isFavorite: true)
        e.context.insert(presupuesto)
        let periodo = BudgetAlertService.shared.getCurrentPeriodInterval(for: presupuesto)
        // Solo las filas del período, como las lee el servicio de avisos.
        let delPeriodo = e.filas.filter { periodo.contains($0.date) }
        #expect(delPeriodo.count == 1)
        #expect(BudgetsViewModel.calculateSpendingChecked(
            budget: presupuesto, transactions: delPeriodo, interval: periodo,
            adjustment: .build(from: delPeriodo, context: e.context)).spent == 15)
    }

    @Test("Un gasto sin devoluciones da exactamente las cifras de hoy")
    func sinDevolucionesNadaCambia() throws {
        let e = try Escenario()
        let gasto = e.tx(-100.37, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "solo")
        let suelta = e.tx(20, e.restaurantes, Self.dia(2025, 12, 31))
        let ajuste = try e.ajuste()
        #expect(!ajuste.hasRefunds && !ajuste.isAdjusted(gasto) && !ajuste.isAdjusted(suelta))
        #expect(ajuste.amount(gasto) == -100.37)
        let conAjuste = e.flujo(diciembre, ajuste), sinAjuste = e.flujo(diciembre, .none)
        #expect(conAjuste.totalExpense == sinAjuste.totalExpense && conAjuste.totalIncome == sinAjuste.totalIncome)
    }

    // MARK: - Otra moneda

    @Test("US$ 7.00 a 3.50 devuelven S/ 24.50: el cambio es el del día en que llegó")
    func otraMoneda() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        let yape = e.tx(7, e.restaurantes, Self.dia(2026, 1, 4), divisa: "USD", preferido: 24.5, bolsa: "mesa")
        let ajuste = try e.ajuste()
        #expect(ajuste.amount(gasto) == -75.5)
        #expect(e.flujo(diciembre, ajuste).totalExpense == 75.5)
        #expect(ajuste.amount(yape) == 0 && ajuste.isSuppressed(yape))
        let resumen = try #require(try DevolucionesService.resumen(de: gasto, context: e.context, converter: Cambio()))
        #expect(resumen.devuelto == 24.5 && resumen.miParte == 75.5)
    }

    @Test("En la moneda del gasto, devolverlo entero deja 0 aunque el cambio se haya movido")
    func mismaMonedaExtranjera() throws {
        let e = try Escenario()
        // US$ 10 en diciembre (a 4) devueltos en enero (a 3,50).
        let gasto = e.tx(-10, e.restaurantes, Self.dia(2025, 12, 30), divisa: "USD", preferido: -40, bolsa: "mesa")
        e.tx(10, e.restaurantes, Self.dia(2026, 1, 4), divisa: "USD", preferido: 35, bolsa: "mesa")
        let ajuste = try e.ajuste()
        #expect(ajuste.amount(gasto) == 0 && ajuste.amountInPreferredCurrency(gasto) == 0)
        #expect(e.flujo(diciembre, ajuste).totalExpense == 0)
    }

    @Test("Una tasa aproximada al convertir la devolución marca «≈» también en la moneda del gasto")
    func dudaDeLaTasa() throws {
        let e = try Escenario()
        let dudoso = Cambio(quality: .staticFallback)
        let gasto = e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        // Sin el importe guardado en soles: hay que convertirla.
        let yape = e.tx(7, e.restaurantes, Self.dia(2026, 1, 4), divisa: "USD", bolsa: "mesa")
        yape.preferredCurrencyCode = "EUR"
        let ajuste = try e.ajuste(dudoso)
        #expect(ajuste.approximateNativeMagnitude(gasto) == 24.5)
        #expect(CashFlowCalculator.resolvedAmount(
            gasto, currencyCode: "PEN", adjustment: ajuste, converter: dudoso).approximateMagnitude == 24.5)
        let presupuesto = Budget(currencyCode: "PEN", limitAmount: 500, name: "Mes", periodType: "monthly", isFavorite: true)
        e.context.insert(presupuesto)
        #expect(BudgetsViewModel.calculateSpendingChecked(
            budget: presupuesto, transactions: e.filas, interval: diciembre, adjustment: ajuste, converter: dudoso
        ).approximateMagnitude == 24.5)
        #expect(InsightsCalculator.txAmountChecked(
            gasto, currencyCode: "PEN", adjustment: ajuste, converter: dudoso).approximate == 24.5)
        // En una tercera moneda se suman las dos dudas: la de lo que queda y la de la devolución.
        #expect(CashFlowCalculator.resolvedAmount(
            gasto, currencyCode: "EUR", adjustment: ajuste, converter: dudoso).approximateMagnitude == 100)
        #expect(BudgetsViewModel.budgetAmountChecked(
            of: gasto, in: "EUR", adjustment: ajuste, converter: dudoso).approximateMagnitude == 100)
        #expect(InsightsCalculator.txAmountChecked(
            gasto, currencyCode: "EUR", adjustment: ajuste, converter: dudoso).approximate == 100)
    }

    // MARK: - De más, huérfana y borrados

    @Test("Si devuelven de más, la categoría queda a favor y también en Yala IA")
    func deMas() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        e.tx(120, e.restaurantes, Self.dia(2026, 1, 4), bolsa: "mesa")
        e.tx(-50, e.otra, Self.dia(2025, 12, 3))
        let ajuste = try e.ajuste()
        #expect(ajuste.amount(gasto) == 20)
        let flujo = e.flujo(diciembre, ajuste)
        #expect(flujo.totalExpense == 30 && flujo.totalIncome == 0, "Resta de los gastos; no se vuelve ingreso")
        #expect(try DevolucionesService.resumen(de: gasto, context: e.context)?.deMas == 20)
    }

    @Test("De más, sin categoría y con etiqueta: resta en la cuenta, en las etiquetas, por día y por necesidad")
    func deMasEnLoQueSumaMagnitudes() throws {
        let e = try Escenario()
        let viaje = makeTestTag(context: e.context, name: "Viaje")
        let suelto = e.tx(-100, nil, Self.dia(2025, 12, 30), bolsa: "mesa")
        suelto.setTags(from: [viaje])
        let otro = e.tx(-50, e.otra, Self.dia(2025, 12, 30))
        otro.setTags(from: [viaje])
        let yape = e.tx(120, nil, Self.dia(2025, 12, 31), bolsa: "mesa")
        let ajuste = try e.ajuste()
        #expect(e.flujo(diciembre, ajuste).totalExpense == 30)

        // La cuenta: de qué lado cae lo dice el importe guardado, no «mi parte» en positivo.
        #expect(AccountSpendingLogic.spentByAccount(
            e.filas, accounts: [e.bcp.persistentModelID], in: diciembre, adjustment: ajuste, key: \.persistentModelID
        ) == [e.bcp.persistentModelID: 30])
        let gastado = GastadoHastaHoyLogica.resumen(
            [suelto, otro].map { .init(
                fecha: $0.date, importe: $0.amount, importeAjustado: ajuste.amount($0),
                tipoAjuste: nil, categoriaEsIngreso: $0.category?.isIncome) },
            ahora: Self.dia(2025, 12, 31))
        #expect(gastado.total == 30)

        let etiquetas = TagSpendingCalculator.calculateTopSpending(
            transactions: e.filas, interval: diciembre, currencyCode: "PEN", allTags: [viaje], adjustment: ajuste,
            converter: Cambio())
        #expect(etiquetas.map(\.amount) == [30] && etiquetas.map(\.percentage) == [100])
        let porDia = WeekdaySpendingCalculator.calculate(
            transactions: e.filas, interval: diciembre, currencyCode: "PEN", adjustment: ajuste, converter: Cambio())
        #expect(porDia.reduce(0) { $0 + $1.total } == 30)
        let necesidades = InsightsCalculator.calculateNeedDistribution(
            e.filas, currencyCode: "PEN", adjustment: ajuste, converter: Cambio())
        #expect(necesidades.essential + necesidades.priority + necesidades.optional == 30)

        // El widget de los últimos registros enseña lo que pasó y suma «mi parte».
        let soloDevoluciones = ajuste.refundsOnly
        let fila = WidgetDataCache.widgetTransaction(
            suelto, currencyCode: "PEN", adjustment: soloDevoluciones, converter: Cambio())
        #expect(fila.amount == -100 && fila.amountInPreferredCurrency == 20 && !fila.isIncome)
        #expect(WidgetDataCache.widgetTransaction(
            yape, currencyCode: "PEN", adjustment: soloDevoluciones, converter: Cambio()).amountInPreferredCurrency == 0)
    }

    @Test("Con la devolución en otra moneda, la etiqueta y las necesidades dicen lo mismo que la categoría",
          arguments: [(11, -35.0, 38.0), (12, -40, 36)] as [(Int, Double, Double)])
    func elSignoEsElDeLaMonedaPrincipal(_ mesDelGasto: Int, _ enSoles: Double, _ devuelto: Double) throws {
        let e = try Escenario()
        let viaje = makeTestTag(context: e.context, name: "Viaje")
        // US$ 10; vuelve en soles un día con otro cambio: en dólares sobra o falta, y en soles es al revés.
        let gasto = e.tx(-10, e.restaurantes, Self.dia(2025, mesDelGasto, 15), divisa: "USD", preferido: enSoles, bolsa: "mesa")
        gasto.setTags(from: [viaje])
        e.tx(devuelto, e.restaurantes, Self.dia(mesDelGasto == 11 ? 2025 : 2026, mesDelGasto == 11 ? 12 : 1, 20), bolsa: "mesa")
        let ajuste = try e.ajuste()
        let enLaPrincipal = ajuste.amountInPreferredCurrency(gasto)
        #expect(ajuste.amount(gasto) * enLaPrincipal < 0, "El caso solo prueba algo si los signos son contrarios")
        let mes = Self.mes(2025, mesDelGasto)
        let categoria = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: e.filas, interval: mes, currencyCode: "PEN", adjustment: ajuste, converter: Cambio()).first?.amount
        #expect(categoria == -enLaPrincipal)
        #expect(TagSpendingCalculator.calculateTopSpending(
            transactions: e.filas, interval: mes, currencyCode: "PEN", allTags: [viaje], adjustment: ajuste,
            converter: Cambio()).first?.amount == categoria)
        let necesidades = InsightsCalculator.calculateNeedDistribution(
            [gasto], currencyCode: "PEN", adjustment: ajuste, converter: Cambio())
        #expect(necesidades.essential + necesidades.priority + necesidades.optional == categoria)
    }

    @Test("Si el gasto aún no llegó, la devolución resta por su cuenta; al llegar, se va a la fecha del gasto")
    func huerfana() throws {
        let e = try Escenario()
        let yape = e.tx(30, e.restaurantes, Self.dia(2026, 1, 4), bolsa: "mesa")
        let sinGasto = try e.ajuste()
        #expect(!sinGasto.isSuppressed(yape))
        #expect(e.flujo(enero, sinGasto).totalExpense == -30)
        #expect(yape.refundBagID == "mesa", "No se borra nada")

        e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        let conGasto = try e.ajuste()
        #expect(e.flujo(enero, conGasto).totalExpense == 0)
        #expect(e.flujo(diciembre, conGasto).totalExpense == 70)
    }

    @Test("Una devolución que espera su borrado con «Deshacer» ya no resta")
    func esperandoSuBorrado() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        let yape = e.tx(30, e.restaurantes, Self.dia(2026, 1, 4), bolsa: "mesa")
        #expect(try e.ajuste().amount(gasto) == -70)
        RecordPendingDeletion.shared.request(
            id: yape.persistentModelID, transferPairID: nil, name: "Yape", commit: {})
        #expect(try e.ajuste().amount(gasto) == -100)
        RecordPendingDeletion.shared.undo(yape.persistentModelID)
        #expect(try e.ajuste().amount(gasto) == -70)
    }

    @Test("Un gasto de grupo con devoluciones resta de tu parte, y las cifras de la cuenta siguen con el gasto entero")
    func sobreElNeteoDeGrupo() throws {
        let e = try Escenario()
        let gasto = e.tx(-300, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        gasto.splitExpenseID = "grupo"
        let deGrupos = makeTestCategory(context: e.context, name: "SistemaGrupos", isIncome: true)
        let prestamo = makeTestSubcategory(context: e.context, name: "loanToGroups", category: deGrupos)
        let pata = e.tx(200, prestamo, Self.dia(2025, 12, 30))
        pata.splitExpenseID = "grupo"
        let grupos = makeTestAccount(context: e.context, name: "Grupos")
        grupos.isSystemAccount = true
        pata.account = grupos
        e.tx(30, e.restaurantes, Self.dia(2026, 1, 4), bolsa: "mesa")
        let ajuste = GroupBridgeStatsAdjustment.build(
            from: e.filas, loanToGroupsSubcatIDs: [prestamo.persistentModelID], converter: Cambio())
        #expect(ajuste.amount(gasto) == -70 && ajuste.amountInPreferredCurrency(gasto) == -70)
        #expect(ajuste.refundsOnly.amount(gasto) == -270)
        #expect(!ajuste.refundsOnly.isAdjusted(pata))
        // En el Flujo de caja, cada motivo se lleva lo suyo.
        let partida = FlujoPartidaDeSaldo.explicadoPorMes(
            transacciones: e.filas, cuentas: [e.bcp], desde: diciembre.start, hasta: enero.start, currencyCode: "PEN",
            adjustment: ajuste, converter: Cambio(), calendar: .current)[diciembre.start]
        #expect(partida?.devoluciones == -30 && partida?.grupos == -200)
    }

    // MARK: - Flujo de caja

    @Test("El Flujo de caja nombra lo que mueve el saldo: −85 en diciembre y +85 en enero, y cuadra")
    func partidaDelFlujo() throws {
        let e = try Escenario()
        e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        e.tx(85, e.restaurantes, Self.dia(2026, 1, 4), bolsa: "mesa")
        let ajuste = try e.ajuste()
        let porMes = FlujoPartidaDeSaldo.explicadoPorMes(
            transacciones: e.filas, cuentas: [e.bcp], desde: diciembre.start, hasta: enero.end, currencyCode: "PEN",
            adjustment: ajuste, converter: Cambio(), calendar: .current)
        #expect(porMes[diciembre.start]?.devoluciones == -85)
        #expect(porMes[enero.start]?.devoluciones == 85)
        #expect(porMes.values.allSatisfy { $0.grupos == 0 && $0.total == $0.devoluciones })
    }

    @Test("Con fecha por delante, la devolución sube el cierre en su día, y solo desde mañana")
    func fechadasPorDelante() throws {
        let e = try Escenario()
        let hoy = Self.dia(2026, 1, 3)
        e.tx(-100, e.restaurantes, Self.dia(2025, 12, 30), bolsa: "mesa")
        e.tx(30, e.restaurantes, hoy, bolsa: "mesa")
        e.tx(25, e.restaurantes, Self.dia(2026, 1, 10), bolsa: "mesa")
        let ajuste = try e.ajuste()
        func fechados(_ ajuste: GroupBridgeStatsAdjustment) -> [PrestamosEnFlujo.Fechado] {
            DevolucionesEnFlujo.fechados(
                e.filas, divisa: "PEN", adjustment: ajuste, converter: Cambio(), ahora: hoy, hasta: enero.end,
                cuentasDelSaldo: EntityFilter(included: [e.bcp.persistentModelID]), calendar: .current)
        }
        #expect(fechados(ajuste).map(\.importe) == [25])
        #expect(fechados(ajuste).allSatisfy { $0.esDevolucion && !$0.esVenta })
        #expect(fechados(.none).isEmpty)
    }

    @Test("Los 16 idiomas tienen el nombre de la partida", arguments: FlujoPartidaMotivoTextosTests.locales)
    func textos(_ idioma: String) throws {
        let clave = "devolucionesECalculo.partida"
        let bundle = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj").flatMap(Bundle.init(path:)))
        let texto = L10n.FlujoPartidaMotivo.string(
            clave, tabla: L10n.DevolucionesECalculo.tabla,
            resolution: LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: idioma)))
        #expect(texto != clave && !texto.isEmpty && !texto.contains("%"))
        #expect(FlujoPartidaMotivoLogica.texto(.motivo(.devoluciones)) == L10n.DevolucionesECalculo.partida)
    }

    @Test("Una devolución enlazada no es un gasto del chat sin firmar")
    func elBarridoDelChatNoLaVoltea() {
        func fila(_ bolsa: String?) -> ChatUnsignedExpenseRepairLogic.RowFacts {
            .init(amount: 30, categoryIsIncome: false, createdAt: Self.dia(2026, 6, 1), refundBagID: bolsa)
        }
        #expect(ChatUnsignedExpenseRepairLogic.isCandidate(fila(nil), sweepRunAt: .distantFuture))
        #expect(!ChatUnsignedExpenseRepairLogic.isCandidate(fila("mesa"), sweepRunAt: .distantFuture))
    }
}
