//
//  PrestamosFlujoSaldoTests.swift
//  YalaTests / PrestamosFlujo20261221
//
//  YAL-126: el préstamo con fecha en el «Al 30 tendrías», en el Flujo de caja y en «Ver proyectado» del Panel. Los préstamos
//  pasan por el camino real (`GroupExpenseService.createLoan` → puente de Grupos), con un «ahora» fijo.
//
//  Lo que fija: con los grupos fuera del saldo, la devolución sube el cierre; con ellos dentro, lo prestado ya se cuenta y la
//  devolución no lo mueve. En los dos casos el Flujo y el Panel dan la misma cifra y el mes cuadra.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Préstamos en el flujo · el saldo de fin de mes", .serialized, .privateSessionMarksIsolated)
@MainActor
struct PrestamosFlujoSaldoTests {

    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return cal
    }()

    private static func dia(_ y: Int, _ m: Int, _ d: Int, hora: Int = 10) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: hora)) ?? .distantPast
    }

    private static let ahora = dia(2026, 12, 15)

    private struct Identidad: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }

    private struct Mundo {
        let context: ModelContext
        let group: SplitGroup
        let me: SplitMember
        let diego: SplitMember
        let bcp: Account
        let plan: CashFlowPlan
    }

    /// Un almacén en disco con BCP (S/ 1,000), Diego como persona y un plan sin líneas.
    private func conMundo(_ body: (Mundo) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PF126-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let personal = ModelConfiguration("PF126-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("PF126-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("PF126-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, meta))
        context.autosaveEnabled = false

        let group = SplitGroup(name: "Diego", currencyCode: "PEN")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        context.insert(me)
        let diego = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Diego")
        context.insert(diego)
        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "bank")
        context.insert(bcp)
        let inicial = TransactionItem(date: Self.dia(2026, 11, 3), amount: 1_000, currencyCode: "PEN")
        inicial.account = bcp
        inicial.balanceAdjustmentType = InitialBalanceService.typeInitialBalance
        context.insert(inicial)
        let plan = CashFlowPlan(name: "Plan")
        context.insert(plan)
        try context.save()

        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        DraftService.shared.setContext(context)
        let antes = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            GroupExpenseService.shared._testResetContext()
            GroupService.shared._testResetContext()
            GroupTransactionBridge.shared._testClearContext()
            DraftService.shared.setContext(nil)
            SessionState.shared.hasPrivateSession = antes
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        }
        try body(Mundo(context: context, group: group, me: me, diego: diego, bcp: bcp, plan: plan))
    }

    private func presta(_ m: Mundo, _ sentido: PrestamosLogic.Sentido, _ monto: Double, el dia: Int = 5,
                        en divisa: String = "PEN", para fecha: Date?) throws {
        let pago = try GroupExpenseService.shared.createLoan(
            in: m.group, sentido: sentido, personMemberID: m.diego.id.uuidString, amount: monto, currencyCode: divisa,
            note: nil, date: Self.dia(2026, 12, dia), dueDate: fecha, remindMe: false, account: m.bcp)
        if sentido == .mePresto { GroupExpenseService.shared.registerIncomingLoanMoney(pago, in: m.bcp) }
    }

    private struct Cifras {
        let alTreinta: MonthEndBalanceLogic.Result
        let diciembre: CashFlowMonth
        let enero: CashFlowMonth
        /// «Ver proyectado» del Panel con Saldo, Ingresos y Gastos: el armado, para mirar sus flujos.
        let proyectado: ProjectedFlowBuilder.Result
        var cierreDiciembre: Double { diciembre.accumulatedBalance ?? .nan }
        var cierreEnero: Double { enero.accumulatedBalance ?? .nan }
    }

    /// Las tres pantallas con los mismos datos, armadas como lo hacen `CashFlowPlanViewModel` y el Panel.
    private func cifras(_ m: Mundo, incluyeGrupos: Bool, ahora: Date = Self.ahora) throws -> Cifras {
        let cal = Self.calendario
        let cuentas = try m.context.fetch(FetchDescriptor<Account>())
        let movimientos = try m.context.fetch(FetchDescriptor<TransactionItem>())
        let ajuste = GroupBridgeStatsAdjustment.build(from: movimientos, context: m.context)
        let alcance = try #require(FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: cuentas, transactions: movimientos, includeGroups: incluyeGrupos))
        let cuentasQueSuman = EntityFilter(included: Set(alcance.accounts.map(\.persistentModelID)))
        let ultimo = try #require(cal.date(byAdding: .month, value: 1, to: ahora))
        let proyeccion = CashFlowProjectionCalculator.calculate(
            plan: m.plan, lines: [], transactions: alcance.transactions, allExpenseCategories: [],
            scheduledPayments: [], monthsBack: 0, monthsAhead: 1, currencyCode: "PEN", adjustment: ajuste,
            converter: Identidad(),
            balance: FlujoMotorMesEntrada.FuenteSaldo(
                accounts: alcance.accounts, transactions: alcance.transactions, currencyCode: "PEN",
                converter: Identidad()),
            occurrences: [],
            prestamos: PrestamosEnFlujo.filas(
                context: m.context, divisa: "PEN", converter: Identidad(), ahora: ahora, ultimoMes: ultimo,
                cuentasDelSaldo: cuentasQueSuman, calendar: cal),
            prestamosFechados: PrestamosEnFlujo.fechados(
                context: m.context, divisa: "PEN", converter: Identidad(), ahora: ahora,
                hasta: PrestamosLogic.finDelMes(ultimo, calendar: cal), cuentasDelSaldo: cuentasQueSuman, calendar: cal),
            historyTransactions: movimientos, now: ahora, calendar: cal)
        let alTreinta = try #require(MonthEndBalanceLogic.compute(
            accounts: cuentas, transactions: movimientos, scheduledPayments: [], currencyCode: "PEN",
            includeGroups: incluyeGrupos, adjustment: ajuste, converter: Identidad(), context: m.context,
            now: ahora, calendar: cal))
        let mes = try #require(cal.dateInterval(of: .month, for: ahora))
        let armado = ProjectedFlowBuilder.build(ProjectedFlowBuilder.Inputs(
            today: ahora, calendar: cal, overdueWindowStart: mes.start,
            days: ProjectedFlowCalculator.futureDays(
                in: DateInterval(start: mes.start, end: mes.end.addingTimeInterval(-1)), today: ahora, calendar: cal),
            allTransactions: movimientos, countedTransactions: alcance.transactions, hasSessionFilters: false,
            scheduledPayments: [], paymentFilter: ProjectedFlowBuilder.PaymentFilter(accounts: cuentasQueSuman),
            currencyCode: "PEN", adjustment: ajuste, converter: Identidad()), context: m.context)
        return Cifras(alTreinta: alTreinta, diciembre: try #require(proyeccion.months.first),
                      enero: try #require(proyeccion.months.last), proyectado: armado)
    }

    /// «Empezaste + entró − salió ± partida = terminas», sin que el tipo de cambio cargue con nada (todo en soles).
    private func cuadra(_ mes: CashFlowMonth) throws {
        let abre = try #require(mes.openingBalance), cierra = try #require(mes.accumulatedBalance)
        let partida = try #require(mes.balanceAdjustment)
        #expect(abs(abre + mes.totalIncome - mes.totalExpense + partida.total - cierra) < 0.005)
        #expect(abs(partida.tipoDeCambio) < 0.005, "En soles, el resto es cero: \(partida)")
    }

    @Test("Con los grupos fuera del saldo, la devolución de este mes sube «Al 30» y el Flujo da la misma cifra")
    func sinGruposEnElSaldo_laDevolucionSubeElCierre() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 28))
            let c = try cifras(m, incluyeGrupos: false)
            #expect(abs(c.alTreinta.today - 500) < 0.005, "Prestó 500 de los 1,000")
            #expect(abs(c.alTreinta.incomeLeft - 500) < 0.005, "Falta entrar lo de Diego")
            #expect(abs(c.alTreinta.closing - 1_000) < 0.005)
            #expect(abs(c.cierreDiciembre - c.alTreinta.closing) < 0.005)
            #expect(c.diciembre.balanceAdjustment?.prestamos == 0)
            try cuadra(c.diciembre)
        }
    }

    @Test("Con los grupos en el saldo, lo prestado ya cuenta: la devolución no lo suma dos veces")
    func conGruposEnElSaldo_noSeCuentaDosVeces() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 28))
            let c = try cifras(m, incluyeGrupos: true)
            #expect(abs(c.alTreinta.today - 1_000) < 0.005, "500 en BCP y 500 por cobrar")
            #expect(abs(c.alTreinta.closing - 1_000) < 0.005, "Diego devuelve: cambia de sitio, no aumenta")
            #expect(abs(c.cierreDiciembre - c.alTreinta.closing) < 0.005)
            // En el mes se ve igual, y la partida dice por qué el saldo no se mueve.
            #expect(abs(c.diciembre.totalIncome - 500) < 0.005)
            #expect(abs((c.diciembre.balanceAdjustment?.prestamos ?? 0) + 500) < 0.005)
            try cuadra(c.diciembre)
        }
    }

    @Test("«Me prestó» sale en los dos modos con la misma regla")
    func mePresto_bajaElCierreSoloSiNoEstaEnElSaldo() throws {
        try conMundo { m in
            try presta(m, .mePresto, 200, para: Self.dia(2026, 12, 20))
            let fuera = try cifras(m, incluyeGrupos: false)
            #expect(abs(fuera.alTreinta.today - 1_200) < 0.005)
            #expect(abs(fuera.alTreinta.closing - 1_000) < 0.005)
            let dentro = try cifras(m, incluyeGrupos: true)
            #expect(abs(dentro.alTreinta.today - 1_000) < 0.005)
            #expect(abs(dentro.alTreinta.closing - 1_000) < 0.005)
            for c in [fuera, dentro] {
                #expect(abs(c.diciembre.totalExpense - 200) < 0.005)
                #expect(abs(c.cierreDiciembre - c.alTreinta.closing) < 0.005)
                try cuadra(c.diciembre)
            }
        }
    }

    @Test("Un préstamo para enero entra en enero, y el saldo encadena con la misma regla")
    func enElMesQueViene() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2027, 1, 10))
            let fuera = try cifras(m, incluyeGrupos: false)
            #expect(fuera.diciembre.prestamos.isEmpty)
            #expect(abs(fuera.alTreinta.closing - 500) < 0.005)
            #expect(abs(fuera.cierreEnero - 1_000) < 0.005)
            let dentro = try cifras(m, incluyeGrupos: true)
            #expect(abs(dentro.cierreEnero - 1_000) < 0.005)
            try cuadra(fuera.enero)
            try cuadra(dentro.enero)
        }
    }

    @Test("Sin fecha: fila en el mes en curso, fuera de los totales y del saldo")
    func sinFecha_seEnseñaYNoCuenta() throws {
        try conMundo { m in
            try presta(m, .lePreste, 120, para: nil)
            let c = try cifras(m, incluyeGrupos: false)
            let fila = try #require(c.diciembre.prestamos.first)
            #expect(!fila.cuenta)
            #expect(fila.persona == "Diego")
            #expect(c.diciembre.totalIncome == 0)
            #expect(c.enero.prestamos.isEmpty)
            #expect(abs(c.alTreinta.closing - 880) < 0.005)
            #expect(abs(c.cierreDiciembre - 880) < 0.005)
        }
    }

    @Test("Vencido y sin devolver: se espera mañana; el último día del mes pasa al siguiente en las dos pantallas")
    func vencido_seEsperaMañana() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 10))
            let medio = try cifras(m, incluyeGrupos: false)
            #expect(medio.diciembre.prestamos.first?.dia == Self.dia(2026, 12, 16, hora: 0))
            #expect(abs(medio.alTreinta.closing - 1_000) < 0.005)
            let ultimo = try cifras(m, incluyeGrupos: false, ahora: Self.dia(2026, 12, 31))
            #expect(ultimo.diciembre.prestamos.isEmpty)
            #expect(ultimo.enero.prestamos.count == 1)
            #expect(abs(ultimo.alTreinta.closing - 500) < 0.005)
            #expect(abs(ultimo.cierreDiciembre - 500) < 0.005)
        }
    }

    @Test("Saldado: desaparece del mes y del saldo")
    func saldado_desaparece() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 28))
            let abono = try GroupExpenseService.shared.createSettlement(
                in: m.group, fromMemberID: m.diego.id.uuidString, toMemberID: m.me.id.uuidString, amount: 500,
                currencyCode: "PEN", note: nil, date: Self.dia(2026, 12, 9), accountForCurrentUser: m.bcp, confirmed: true)
            GroupExpenseService.shared.registerIncomingLoanMoney(abono, in: m.bcp)
            for grupos in [true, false] {
                let c = try cifras(m, incluyeGrupos: grupos)
                #expect(c.diciembre.prestamos.isEmpty)
                #expect(abs(c.alTreinta.closing - 1_000) < 0.005)
                #expect(abs(c.cierreDiciembre - 1_000) < 0.005)
            }
        }
    }

    private func abona(_ m: Mundo, _ monto: Double, el dia: Int) throws {
        let abono = try GroupExpenseService.shared.createSettlement(
            in: m.group, fromMemberID: m.diego.id.uuidString, toMemberID: m.me.id.uuidString, amount: monto,
            currencyCode: "PEN", note: nil, date: Self.dia(2026, 12, dia), accountForCurrentUser: m.bcp, confirmed: true)
        GroupExpenseService.shared.registerIncomingLoanMoney(abono, in: m.bcp)
    }

    @Test("Con un abono parcial, falta el resto")
    func abonoParcial_faltaElResto() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 28))
            try abona(m, 150, el: 9)
            for grupos in [true, false] {
                let c = try cifras(m, incluyeGrupos: grupos)
                #expect(c.diciembre.prestamos.map(\.importe) == [350])
                #expect(abs(c.alTreinta.closing - 1_000) < 0.005)
                #expect(abs(c.cierreDiciembre - 1_000) < 0.005)
                try cuadra(c.diciembre)
            }
        }
    }

    // MARK: Con fecha por delante (YAL-698)

    /// Las dos pantallas dan `diciembre` y `enero`, y los dos meses cuadran sin que el tipo de cambio cargue con nada.
    private func comprueba(_ c: Cifras, diciembre: Double, enero: Double) throws {
        #expect(abs(c.alTreinta.closing - diciembre) < 0.005, "«Al 30»: \(c.alTreinta.closing)")
        #expect(abs(c.cierreDiciembre - diciembre) < 0.005, "Flujo, diciembre: \(c.cierreDiciembre)")
        #expect(abs(c.cierreEnero - enero) < 0.005, "Flujo, enero: \(c.cierreEnero)")
        try cuadra(c.diciembre)
        try cuadra(c.enero)
    }

    @Test("Un préstamo del 28 con regreso en enero baja diciembre y vuelve en enero")
    func prestamoPorDelante_bajaSuMes() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, el: 28, para: Self.dia(2027, 1, 10))
            let fuera = try cifras(m, incluyeGrupos: false)
            #expect(abs(fuera.alTreinta.today - 1_000) < 0.005, "Hoy el dinero sigue ahí")
            #expect(fuera.diciembre.totalExpense == 0, "Prestar no es gastar")
            #expect(fuera.enero.prestamos.map(\.importe) == [500])
            try comprueba(fuera, diciembre: 500, enero: 1_000)
            // Con los grupos en el saldo, el dinero solo cambia de sitio.
            try comprueba(try cifras(m, incluyeGrupos: true), diciembre: 1_000, enero: 1_000)
        }
    }

    @Test("Un abono del 28 de un préstamo que vence en enero sube diciembre, y enero ya no lo espera")
    func abonoPorDelante_subeSuMes() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2027, 1, 10))
            try abona(m, 500, el: 28)
            let fuera = try cifras(m, incluyeGrupos: false)
            #expect(abs(fuera.alTreinta.today - 500) < 0.005)
            #expect(fuera.diciembre.totalIncome == 0, "Que te devuelvan no es un ingreso")
            #expect(fuera.enero.prestamos.isEmpty)
            try comprueba(fuera, diciembre: 1_000, enero: 1_000)
            try comprueba(try cifras(m, incluyeGrupos: true), diciembre: 1_000, enero: 1_000)
        }
    }

    @Test("Un abono parcial por delante: su parte en diciembre y el resto en enero")
    func abonoParcialPorDelante() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2027, 1, 10))
            try abona(m, 150, el: 28)
            let fuera = try cifras(m, incluyeGrupos: false)
            #expect(fuera.enero.prestamos.map(\.importe) == [350])
            try comprueba(fuera, diciembre: 650, enero: 1_000)
            try comprueba(try cifras(m, incluyeGrupos: true), diciembre: 1_000, enero: 1_000)
        }
    }

    @Test("«Me prestó» por delante sube su mes y se devuelve en el suyo")
    func mePrestoPorDelante() throws {
        try conMundo { m in
            try presta(m, .mePresto, 200, el: 20, para: Self.dia(2027, 1, 10))
            try comprueba(try cifras(m, incluyeGrupos: false), diciembre: 1_200, enero: 1_000)
            try comprueba(try cifras(m, incluyeGrupos: true), diciembre: 1_000, enero: 1_000)
        }
    }

    @Test("Prestado y devuelto por delante en el mismo mes: el mes queda como estaba")
    func todoEnElMismoMes_noSeCuentaDosVeces() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, el: 20, para: Self.dia(2026, 12, 28))
            let c = try cifras(m, incluyeGrupos: false)
            #expect(c.diciembre.prestamos.map(\.importe) == [500])
            try comprueba(c, diciembre: 1_000, enero: 1_000)
        }
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 30))
            try abona(m, 500, el: 28)
            let c = try cifras(m, incluyeGrupos: false)
            #expect(c.diciembre.prestamos.isEmpty, "El abono del 28 ya lo salda")
            try comprueba(c, diciembre: 1_000, enero: 1_000)
        }
    }

    /// Hallazgo del revisor (22-dic-2026): prestar el 5 de enero con regreso el 29 de diciembre sumaba 500 en diciembre.
    @Test("Un regreso puesto antes del propio préstamo no se cobra antes de prestar")
    func regresoAnteriorAlPrestamo() throws {
        try conMundo { m in
            _ = try GroupExpenseService.shared.createLoan(
                in: m.group, sentido: .lePreste, personMemberID: m.diego.id.uuidString, amount: 500, currencyCode: "PEN",
                note: nil, date: Self.dia(2027, 1, 5), dueDate: Self.dia(2026, 12, 29), remindMe: false, account: m.bcp)
            for grupos in [true, false] {
                let c = try cifras(m, incluyeGrupos: grupos)
                #expect(c.diciembre.prestamos.isEmpty)
                #expect(c.enero.prestamos.map(\.importe) == [500])
                try comprueba(c, diciembre: 1_000, enero: 1_000)
            }
        }
    }

    @Test("Con el dinero aún en la Bandeja no se proyecta nada de ese pago")
    func enLaBandeja_noSeProyecta() throws {
        try conMundo { m in
            _ = try GroupExpenseService.shared.createLoan(
                in: m.group, sentido: .mePresto, personMemberID: m.diego.id.uuidString, amount: 200, currencyCode: "PEN",
                note: nil, date: Self.dia(2026, 12, 20), dueDate: Self.dia(2027, 1, 10), remindMe: false, account: nil)
            for grupos in [true, false] {
                let c = try cifras(m, incluyeGrupos: grupos)
                #expect(c.enero.prestamos.isEmpty)
                try comprueba(c, diciembre: 1_000, enero: 1_000)
            }
        }
    }

    @Test("Por delante y sin fecha de regreso: baja su mes y no se enseña como algo que te deben hoy")
    func porDelanteSinFecha() throws {
        try conMundo { m in
            try presta(m, .lePreste, 120, el: 28, para: nil)
            let c = try cifras(m, incluyeGrupos: false)
            #expect(c.diciembre.prestamos.isEmpty)
            try comprueba(c, diciembre: 880, enero: 880)
        }
    }

    @Test("«Ver proyectado»: por delante también mueve solo el Saldo; con filtros, solo lo que pasa el filtro")
    func porDelante_soloElSaldo() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, el: 28, para: Self.dia(2027, 1, 10))
            let flujos = try cifras(m, incluyeGrupos: false).proyectado
            let dia = Self.dia(2026, 12, 28, hora: 0)
            #expect(flujos.flows(for: .balance)[dia] == .init(income: 0, expense: 500))
            #expect((flujos.flows(for: .expense)[dia]?.expense ?? 0) == 0)

            let cal = Self.calendario
            let mes = try #require(cal.dateInterval(of: .month, for: Self.ahora))
            let todos = try m.context.fetch(FetchDescriptor<TransactionItem>())
            @MainActor func filtrado(_ contados: [TransactionItem]) -> Double {
                ProjectedFlowBuilder.build(ProjectedFlowBuilder.Inputs(
                    today: Self.ahora, calendar: cal, overdueWindowStart: mes.start,
                    days: ProjectedFlowCalculator.futureDays(
                        in: DateInterval(start: mes.start, end: mes.end.addingTimeInterval(-1)), today: Self.ahora,
                        calendar: cal),
                    allTransactions: todos, countedTransactions: contados, hasSessionFilters: true, scheduledPayments: [],
                    paymentFilter: .init(accounts: EntityFilter(included: [m.bcp.persistentModelID])),
                    currencyCode: "PEN", adjustment: .build(from: todos, context: m.context), converter: Identidad()),
                    context: m.context).flows(for: .balance)[dia]?.expense ?? 0
            }
            #expect(filtrado(todos.filter { $0.account === m.bcp }) == 500)
            #expect(filtrado([]) == 0)
        }
    }

    @Test("Un pago por delante mayor que el préstamo se proyecta como movimiento y lo salda: no se cuenta dos veces")
    func pagoFuturoMayorQueElPrestamo_noSeCuentaDosVeces() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 30))
            try abona(m, 600, el: 28)
            let c = try cifras(m, incluyeGrupos: false)
            #expect(c.diciembre.prestamos.isEmpty)
            #expect(abs(c.alTreinta.closing - 1_100) < 0.005)
            #expect(abs(c.cierreDiciembre - 1_100) < 0.005)
        }
    }

    /// Tendencias con «Incluir registros de grupos en estadísticas» apagado: sus movimientos no traen el registro de Grupos,
    /// pero su saldo de partida sí lo suma.
    @Test("Tendencias sin los registros de grupos: lo que el saldo ya cuenta tampoco se suma")
    func tendenciasSinRegistrosDeGrupo_noCuentaDoble() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 28))
            let cal = Self.calendario
            let mes = try #require(cal.dateInterval(of: .month, for: Self.ahora))
            let todos = try m.context.fetch(FetchDescriptor<TransactionItem>())
            let sinGrupos = todos.filter { $0.splitSettlementID == nil }
            let armado = ProjectedFlowBuilder.build(ProjectedFlowBuilder.Inputs(
                today: Self.ahora, calendar: cal, overdueWindowStart: mes.start,
                days: ProjectedFlowCalculator.futureDays(
                    in: DateInterval(start: mes.start, end: mes.end.addingTimeInterval(-1)), today: Self.ahora,
                    calendar: cal),
                allTransactions: todos, countedTransactions: sinGrupos, hasSessionFilters: false, scheduledPayments: [],
                paymentFilter: .none, currencyCode: "PEN", adjustment: .none, converter: Identidad()), context: m.context)
            #expect((armado.flows(for: .balance)[Self.dia(2026, 12, 28, hora: 0)]?.income ?? 0) == 0)
        }
    }

    @Test("En otra divisa: «≈» en el Saldo y no en Ingresos ni Gastos")
    func enOtraDivisa_soloElSaldoVaAproximado() throws {
        try conMundo { m in
            try presta(m, .lePreste, 100, en: "USD", para: Self.dia(2026, 12, 28))
            let c = try cifras(m, incluyeGrupos: false)
            #expect(c.diciembre.prestamos.map(\.esAproximado) == [true])
            #expect(c.proyectado.isApproximate(for: .balance))
            #expect(!c.proyectado.isApproximate(for: .income))
            #expect(!c.proyectado.isApproximate(for: .expense))
            #expect(abs(c.cierreDiciembre - c.alTreinta.closing) < 0.005)
        }
    }

    @Test("«Ver proyectado»: el préstamo mueve el Saldo, no Ingresos ni Gastos")
    func verProyectado_soloElSaldo() throws {
        try conMundo { m in
            try presta(m, .lePreste, 500, para: Self.dia(2026, 12, 28))
            try presta(m, .mePresto, 200, para: Self.dia(2026, 12, 28))
            let flujos = try cifras(m, incluyeGrupos: false).proyectado
            let dia = Self.dia(2026, 12, 28, hora: 0)
            #expect(flujos.flows(for: .balance)[dia] == .init(income: 500, expense: 200))
            #expect((flujos.flows(for: .income)[dia]?.income ?? 0) == 0)
            #expect((flujos.flows(for: .expense)[dia]?.expense ?? 0) == 0)
        }
    }
}
