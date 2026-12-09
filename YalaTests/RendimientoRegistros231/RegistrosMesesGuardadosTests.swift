//
//  RegistrosMesesGuardadosTests.swift
//  YalaTests
//
//  Tirones de 2.3.1, encargo 3 («Registros: entrar y cambiar de período sin congelarse», 5-dic-2026). La lista de
//  Registros agrupaba por mes y sumaba lo gastado de cada día DENTRO del `body` (`RecordsMonthSectionsLogic.months` +
//  `DailySpendingCalculator.dayTotals`): 80-106 ms por evaluación con 3.100 registros en el iPhone 14, en cada repintado
//  (marcar una fila, abrir el modo selección). Ahora lo calcula `applyFilters` una vez, en la misma pasada que el
//  resumen del hero, y la lista lo pide con su firma (`RecordsViewModel.monthSections`).
//
//  Lo que se fija: (1) lo guardado es lo mismo que calculaba el `body` (paridad con `dayTotals`, con las filas que
//  separan las reglas: sin categoría, devolución, transferencia, cuenta que oculta su historial y otra divisa); (2) pedirlo
//  dos veces no recalcula; (3) cualquier escritura de `groupedRecords` fuera de `applyFilters` (quitar repetidos, los
//  tests) lo invalida; (4) otra divisa también.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Tirones 2.3.1 · Registros · meses guardados", .serialized)
struct RegistrosMesesGuardadosTests {

    private static let calendario = Calendar.current

    /// Días fijos (nunca el reloj), a mediodía.
    private static func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? .distantPast
    }

    /// Estado global del que depende `applyFilters`, fijado y restaurado.
    private func conEstadoDeRegistros(_ cuerpo: () throws -> Void) rethrows {
        let periodoAnterior = SessionState.shared.selectedPeriod
        let soloGastosAnterior = SessionState.shared.isExpensesOnlyMode
        let clave = AppPreferences.Keys.includeGroupTransactionsInFeed
        let incluirAnterior = UserDefaults.standard.object(forKey: clave)
        SessionState.shared.selectedPeriod = .allTime
        SessionState.shared.isExpensesOnlyMode = false
        UserDefaults.standard.set(true, forKey: clave)
        defer {
            SessionState.shared.selectedPeriod = periodoAnterior
            SessionState.shared.isExpensesOnlyMode = soloGastosAnterior
            if let incluirAnterior {
                UserDefaults.standard.set(incluirAnterior, forKey: clave)
            } else {
                UserDefaults.standard.removeObject(forKey: clave)
            }
        }
        try cuerpo()
    }

    struct Escenario {
        let txs: [TransactionItem]
        let cuentas: [Account]
    }

    /// Tres meses, y en ellos las filas que separan las reglas de lo gastado: un gasto, un ingreso, uno sin categoría de
    /// cada signo, una devolución en una categoría de gasto, una transferencia, una fila en otra divisa y una de una
    /// cuenta que oculta su historial (no sale en la lista).
    static func escenario(_ context: ModelContext) throws -> Escenario {
        let soles = makeTestAccount(context: context, name: "Soles", currencyCode: "PEN")
        let dolares = makeTestAccount(context: context, name: "Dólares", currencyCode: "USD")
        let oculta = makeTestAccount(context: context, name: "Oculta", currencyCode: "PEN")
        oculta.excludeFromStatistics = true
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)

        func tx(_ fecha: Date, _ monto: Double, _ cuenta: Account, _ categoria: YalaCategory?,
                divisa: String = "PEN", ajuste: String? = nil) -> TransactionItem {
            let t = TransactionItem(
                date: fecha, amount: monto, currencyCode: divisa, note: "",
                category: categoria, account: cuenta, tags: [],
                amountInPreferredCurrency: monto, preferredCurrencyCode: divisa
            )
            t.balanceAdjustmentType = ajuste
            context.insert(t)
            return t
        }

        let txs = [
            tx(Self.dia(2026, 11, 12), -48, soles, comida),
            tx(Self.dia(2026, 11, 12), -15, soles, nil),
            tx(Self.dia(2026, 11, 12), 20, soles, comida),          // devolución: resta del gasto del día
            tx(Self.dia(2026, 11, 3), 3_000, soles, sueldo),
            tx(Self.dia(2026, 11, 3), 40, soles, nil),               // sin categoría y positiva: ingreso
            tx(Self.dia(2026, 10, 31), -11, dolares, comida, divisa: "USD"),
            tx(Self.dia(2026, 10, 17), -200, soles, nil, ajuste: TransactionItem.adjustmentTypeTransfer),
            tx(Self.dia(2026, 10, 17), -45.9, soles, comida),
            tx(Self.dia(2026, 9, 2), -104, soles, comida),
            tx(Self.dia(2026, 9, 2), -999, oculta, comida),          // cuenta que oculta su historial
        ]
        try context.save()
        return Escenario(txs: txs, cuentas: [soles, dolares, oculta])
    }

    static let conversor = MockCurrencyConverter(fixedRate: 3.7)

    private func registros(_ e: Escenario, _ context: ModelContext) -> RecordsViewModel {
        let vm = RecordsViewModel()
        vm.applyFilters(
            transactions: e.txs, accounts: e.cuentas, categories: [], tags: [], context: context,
            currencyCode: "PEN", converter: Self.conversor
        )
        return vm
    }

    /// Lo que calculaba el `body` antes: la referencia contra la que se compara lo guardado.
    static func comoEnElBody(_ vm: RecordsViewModel) -> [RecordsMonthSectionsLogic.Month<TransactionItem>] {
        RecordsMonthSectionsLogic.months(vm.groupedRecords) { records in
            DailySpendingCalculator.dayTotals(
                records: records, adjustment: vm.statsAdjustment, currencyCode: "PEN", converter: conversor
            ).expense
        }
    }

    static func resumen(_ meses: [RecordsMonthSectionsLogic.Month<TransactionItem>]) -> [String] {
        meses.map { mes in
            let dias = mes.days.map {
                "\(calendario.component(.day, from: $0.date))=\(String(format: "%.2f", $0.spent))/\($0.records.count)"
            }
            return "\(RecordsMonthSectionsLogic.monthKey(mes.start)):\(dias.joined(separator: ","))"
        }
    }

    @Test("Lo guardado es lo que calculaba el body, día por día")
    func loGuardado_esLoDelBody() throws {
        try conEstadoDeRegistros {
            let context = try makeTestContext()
            let vm = registros(try Self.escenario(context), context)

            let guardado = vm.monthSections(currencyCode: "PEN", converter: Self.conversor)
            #expect(Self.resumen(guardado) == Self.resumen(Self.comoEnElBody(vm)))
            // Control del escenario: la devolución resta (48 + 15 − 20 = 43), la transferencia no cuenta, el dólar se
            // convierte (11 × 3,7) y la cuenta oculta no sale.
            #expect(Self.resumen(guardado) == [
                "2026-11:12=43.00/3,3=0.00/2",
                "2026-10:31=40.70/1,17=45.90/2",
                "2026-09:2=104.00/1",
            ])
            #expect(vm.monthSectionsComputations == 0, "applyFilters la deja hecha: la lista no calcula")
        }
    }

    @Test("Pedirla otra vez no recalcula")
    func pedirOtraVez_noRecalcula() throws {
        try conEstadoDeRegistros {
            let context = try makeTestContext()
            let vm = registros(try Self.escenario(context), context)
            _ = vm.monthSections(currencyCode: "PEN", converter: Self.conversor)
            _ = vm.monthSections(currencyCode: "PEN", converter: Self.conversor)
            #expect(vm.monthSectionsComputations == 0)
        }
    }

    @Test("Una escritura de la lista fuera de applyFilters la invalida")
    func escrituraSuelta_invalida() throws {
        try conEstadoDeRegistros {
            let context = try makeTestContext()
            let vm = registros(try Self.escenario(context), context)
            // Como «Quitar repetidos»: la lista pierde filas sin pasar por applyFilters.
            vm.groupedRecords = Array(vm.groupedRecords.dropFirst())

            let meses = vm.monthSections(currencyCode: "PEN", converter: Self.conversor)
            #expect(vm.monthSectionsComputations == 1)
            #expect(Self.resumen(meses) == Self.resumen(Self.comoEnElBody(vm)))
            #expect(Self.resumen(meses).first?.hasPrefix("2026-11:3=") == true, "el día quitado ya no sale")
        }
    }

    @Test("Otra divisa no reusa lo guardado")
    func otraDivisa_noReusa() throws {
        try conEstadoDeRegistros {
            let context = try makeTestContext()
            let vm = registros(try Self.escenario(context), context)
            _ = vm.monthSections(currencyCode: "USD", converter: Self.conversor)
            #expect(vm.monthSectionsComputations == 1)
        }
    }

    @Test("Con la misma lista, volver a filtrar deja lo guardado igual y sin calcular en la lista")
    func volverAFiltrar_igual() throws {
        try conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try Self.escenario(context)
            let vm = registros(e, context)
            let antes = Self.resumen(vm.monthSections(currencyCode: "PEN", converter: Self.conversor))
            vm.applyFilters(
                transactions: e.txs, accounts: e.cuentas, categories: [], tags: [], context: context,
                currencyCode: "PEN", converter: Self.conversor
            )
            #expect(Self.resumen(vm.monthSections(currencyCode: "PEN", converter: Self.conversor)) == antes)
            #expect(vm.monthSectionsComputations == 0)
        }
    }

    /// Un gasto de grupo cuenta mi parte, una vez: la pata real (−1.000, pagué yo) y la de préstamo (+900 en la cuenta
    /// de Grupos) dan 100 en el día, igual que calculaba el `body` con el ajuste del puente.
    @Test("Un gasto de grupo cuenta mi parte en el día, como en el body")
    func gastoDeGrupo_cuentaMiParte() throws {
        try conEstadoDeRegistros {
            let context = try makeTestContext()
            let diaria = makeTestAccount(context: context, name: "Diaria", currencyCode: "PEN")
            let grupos = makeTestAccount(context: context, name: "Grupos", currencyCode: "PEN")
            grupos.isSystemAccount = true
            let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
            let prestamo = makeTestCategory(context: context, name: "Préstamo a grupos", isIncome: true)
            let eid = UUID().uuidString
            let fecha = Self.dia(2026, 11, 20)

            let real = TransactionItem(
                date: fecha, amount: -1_000, currencyCode: "PEN", note: "",
                category: comida, account: diaria, tags: [],
                amountInPreferredCurrency: -1_000, preferredCurrencyCode: "PEN"
            )
            real.splitExpenseID = eid
            context.insert(real)
            let prestado = TransactionItem(
                date: fecha, amount: 900, currencyCode: "PEN", note: "",
                category: prestamo, account: grupos, tags: [],
                amountInPreferredCurrency: 900, preferredCurrencyCode: "PEN"
            )
            prestado.splitExpenseID = eid
            context.insert(prestado)
            try context.save()

            let vm = RecordsViewModel()
            vm.applyFilters(
                transactions: [real, prestado], accounts: [diaria, grupos], categories: [], tags: [], context: context,
                currencyCode: "PEN", converter: Self.conversor
            )
            let guardado = Self.resumen(vm.monthSections(currencyCode: "PEN", converter: Self.conversor))
            #expect(guardado == Self.resumen(Self.comoEnElBody(vm)))
            #expect(guardado.first?.hasPrefix("2026-11:20=100.00/") == true, "mi parte, no el total ni dos veces")
        }
    }
}
