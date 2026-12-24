//
//  MeEstanDevolviendoProyectadoTests.swift
//  YalaTests / DineroDevoluciones
//
//  Una venta en cuotas «Me están devolviendo» sube la cuenta y nunca es ingreso. Lo ya cobrado cumplía; lo que faltaba
//  cobrar entraba como ingreso en el Flujo de caja y en la foto de los widgets de inicio. Aquí, con un «ahora» fijo y el
//  mismo armado que `CashFlowPlanViewModel`: no es ingreso en ninguno y el saldo de cierre no cambia.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("«Me están devolviendo» proyectado", .serialized, .privateSessionMarksIsolated)
@MainActor
struct MeEstanDevolviendoProyectadoTests {

    private struct Identidad: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }

    private let cal = Calendar.current

    private func dia(_ y: Int, _ m: Int, _ d: Int, hora: Int = 10) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: hora)) ?? .distantPast
    }

    private var ahora: Date { dia(2026, 12, 15) }

    private struct Mundo {
        let context: ModelContext
        let bcp: Account
        let plan: CashFlowPlan
        let venta: ScheduledPayment
    }

    /// BCP con S/ 1,000 y una venta de S/ 600 en tres cuotas de 200: 20 dic, 20 ene y 20 feb.
    private func conMundo(_ modo: VentaCuotasLogic.Modo, _ body: (Mundo) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("MED-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let suite = "test.meEstanDevolviendo.\(UUID().uuidString)"
        let previas = VentaAvisoPreferencia.almacen
        VentaAvisoPreferencia.almacen = testDefaults(suiteName: suite) ?? previas
        let avisos = GroupSettlementReminderService.shared
        let avisosPrevios = avisos.ventasOverride
        avisos.ventasOverride = { _, _ in }
        defer {
            VentaAvisoPreferencia.almacen.removePersistentDomain(forName: suite)
            VentaAvisoPreferencia.almacen = previas
            avisos.ventasOverride = avisosPrevios
        }
        let personal = ModelConfiguration("MED-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("MED-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("MED-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, meta))
        context.autosaveEnabled = false
        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "bank")
        context.insert(bcp)
        let inicial = TransactionItem(date: dia(2026, 11, 3), amount: 1_000, currencyCode: "PEN")
        inicial.account = bcp
        inicial.balanceAdjustmentType = InitialBalanceService.typeInitialBalance
        context.insert(inicial)
        let plan = CashFlowPlan(name: "Plan")
        context.insert(plan)
        try context.save()
        let venta = try #require(VentaCuotasService.crear(
            VentaCuotasService.Datos(
                titulo: "Bicicleta", total: 600, cuotas: 3, primera: dia(2026, 12, 20, hora: 0), cuenta: bcp,
                subcategoria: nil, modo: modo, personaZoneID: nil, avisar: false),
            context: context, calendar: cal))
        try body(Mundo(context: context, bcp: bcp, plan: plan, venta: venta))
    }

    private func fotoDeWidgets(_ m: Mundo) throws -> WidgetProjectedFlow {
        let movimientos = try m.context.fetch(FetchDescriptor<TransactionItem>())
        return try #require(WidgetDataCache.buildProjectedFlow(
            allTransactions: movimientos, eligibleTransactions: movimientos, scheduledPayments: [m.venta],
            currencyCode: "PEN", adjustment: .build(from: movimientos, context: m.context), converter: Identidad(),
            context: m.context, now: ahora))
    }

    @Test("El Flujo de caja no la recibe como entrada; una venta que cuenta como ingreso, sí")
    func ocurrencias() throws {
        for (modo, esperado) in [(VentaCuotasLogic.Modo.devolucion, 0.0), (.ingreso, 400.0)] {
            try conMundo(modo) { m in
                let total = VentasEnFlujo.ocurrencias(
                    context: m.context, divisa: "PEN", converter: Identidad(), ahora: ahora,
                    ultimoMes: dia(2027, 1, 15), filtro: .none, calendar: cal
                ).reduce(0) { $0 + $1.flow.income }
                #expect(total == esperado, "\(modo): dic y ene")
            }
        }
    }

    @Test("La foto de los widgets no la lleva como ingreso del día; una venta que cuenta como ingreso, sí")
    func widgets() throws {
        for (modo, esperado) in [(VentaCuotasLogic.Modo.devolucion, 0.0), (.ingreso, 200.0)] {
            try conMundo(modo) { m in
                let foto = try fotoDeWidgets(m)
                #expect(foto.days.reduce(0) { $0 + $1.income } == esperado, "\(modo): hasta fin de año")
            }
        }
    }

    // MARK: - El saldo sigue cuadrando

    private struct Cifras {
        let meses: [CashFlowMonth]
        let alTreinta: MonthEndBalanceLogic.Result
    }

    /// El Flujo de caja como lo arma `CashFlowPlanViewModel`, y «Al 30 tendrías».
    private func cifras(_ m: Mundo) throws -> Cifras {
        let cuentas = try m.context.fetch(FetchDescriptor<Account>())
        let movimientos = try m.context.fetch(FetchDescriptor<TransactionItem>())
        let ajuste = GroupBridgeStatsAdjustment.build(from: movimientos, context: m.context)
        let alcance = try #require(FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: cuentas, transactions: movimientos, includeGroups: true))
        let ultimo = dia(2027, 1, 15)
        let proyeccion = CashFlowProjectionCalculator.calculate(
            plan: m.plan, lines: [], transactions: alcance.transactions, allExpenseCategories: [],
            scheduledPayments: VentasEnFlujo.sinVentas([m.venta]), monthsBack: 0, monthsAhead: 1, currencyCode: "PEN",
            adjustment: ajuste, converter: Identidad(),
            balance: FlujoMotorMesEntrada.FuenteSaldo(
                accounts: alcance.accounts, transactions: alcance.transactions, currencyCode: "PEN",
                converter: Identidad()),
            occurrences: VentasEnFlujo.ocurrencias(
                context: m.context, divisa: "PEN", converter: Identidad(), ahora: ahora, ultimoMes: ultimo,
                filtro: .init(accounts: EntityFilter(included: Set(alcance.accounts.map(\.persistentModelID)))),
                calendar: cal),
            prestamosFechados: VentasEnFlujo.devoluciones(
                context: m.context, divisa: "PEN", converter: Identidad(), ahora: ahora, ultimoMes: ultimo,
                cuentasDelSaldo: EntityFilter(included: Set(alcance.accounts.map(\.persistentModelID))), calendar: cal),
            historyTransactions: movimientos, now: ahora, calendar: cal)
        let alTreinta = try #require(MonthEndBalanceLogic.compute(
            accounts: cuentas, transactions: movimientos, scheduledPayments: [m.venta], currencyCode: "PEN",
            includeGroups: true, adjustment: ajuste, converter: Identidad(), context: m.context, now: ahora,
            calendar: cal))
        return Cifras(meses: proyeccion.months, alTreinta: alTreinta)
    }

    @Test("El cierre es el mismo cuente como cuente: S/ 1,200 en diciembre y 1,400 en enero, y cada mes cuadra")
    func elSaldoNoCambia() throws {
        for (modo, entra) in [(VentaCuotasLogic.Modo.devolucion, 0.0), (.ingreso, 200.0)] {
            try conMundo(modo) { m in
                let c = try cifras(m)
                #expect(c.meses.map(\.accumulatedBalance) == [1_200, 1_400], "\(modo)")
                #expect(c.alTreinta.closing == 1_200, "«Al 30» y el Flujo dan la misma cifra")
                #expect(c.meses.map(\.totalIncome) == [entra, entra], "\(modo)")
                for mes in c.meses {
                    let abre = try #require(mes.openingBalance), cierra = try #require(mes.accumulatedBalance)
                    let partida = try #require(mes.balanceAdjustment)
                    #expect(abs(abre + mes.totalIncome - mes.totalExpense + partida.total - cierra) < 0.005)
                    #expect(abs(partida.total - (200 - entra)) < 0.005)
                    #expect(abs(partida.tipoDeCambio) < 0.005, "no se cuela como tipo de cambio")
                }
            }
        }
    }

    @Test("Cobrada la cuota, el mes dice lo mismo que cuando se esperaba: ni ingreso ni otro cierre")
    func cobradaDaLoMismo() throws {
        try conMundo(.devolucion) { m in
            #expect(VentaCuotasService.cobrar(m.venta, monto: 200, fecha: dia(2026, 12, 14), context: m.context,
                                              calendar: cal) != nil)
            let c = try cifras(m)
            #expect(c.meses.map(\.accumulatedBalance) == [1_200, 1_400])
            #expect(c.meses.map(\.totalIncome) == [0, 0])
            #expect(c.meses.first?.balanceAdjustment?.ventas == 200, "misma partida, cobrada o por cobrar")
        }
    }

    @Test("El widget de Saldo la sigue sumando: va aparte, en su día")
    func elWidgetDeSaldoLaSuma() throws {
        try conMundo(.devolucion) { m in
            let conSaldo = try fotoDeWidgets(m).days.filter { $0.balanceOnly != nil }
            #expect(conSaldo.map(\.balanceOnly) == [200])
            #expect(conSaldo.map(\.date) == [dia(2026, 12, 20, hora: 0)])
        }
        try conMundo(.ingreso) { m in
            let foto = try fotoDeWidgets(m)
            #expect(foto.days.allSatisfy { $0.balanceOnly == nil })
        }
        let widget = try String(
            contentsOf: URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appending(path: "YalaWidgets/Widgets/BalanceWidget.swift"),
            encoding: .utf8)
        #expect(widget.contains("$0.income - $0.expense + ($0.balanceOnly ?? 0)"))
    }

    @Test("Si se cobra en una cuenta que no suma, no mueve el saldo, como «Al 30», cuente o no como ingreso",
          arguments: [VentaCuotasLogic.Modo.devolucion, .ingreso])
    func cuentaQueNoSuma(_ modo: VentaCuotasLogic.Modo) throws {
        try conMundo(modo) { m in
            let excluida = Account(name: "Aparte", currencyCode: "PEN", colorHex: "#222222", iconName: "banknote",
                                   type: "bank")
            excluida.excludeFromStatistics = true
            m.context.insert(excluida)
            m.venta.account = excluida
            try m.context.save()
            let c = try cifras(m)
            #expect(c.meses.map(\.accumulatedBalance) == [1_000, 1_000])
            #expect(c.meses.map(\.totalIncome) == [0, 0])
            #expect(c.alTreinta.closing == 1_000)
        }
    }

    /// El ViewModel quita las ventas de los pagos del plan; a «Al 30 tendrías» le llegaban ya sin ellas y no contaba
    /// ninguna cuota por cobrar, mientras el cierre del mes sí. Sus dos cálculos (de una vez y por tramos) usan `Date.now`.
    @Test("«Al 30 tendrías» del Flujo de caja recibe los pagos con sus ventas, en los dos cálculos")
    func alTreintaRecibeLasVentas() throws {
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appending(path: "Yala/App/ViewModels/CashFlowPlanViewModel.swift"), encoding: .utf8)
        let llamadas = codigo.components(separatedBy: "MonthEndBalanceLogic.compute(").dropFirst()
        #expect(llamadas.count == 2)
        for llamada in llamadas {
            #expect(llamada.prefix(200).contains("scheduledPayments: pagosConVentas,"))
        }
    }
}
