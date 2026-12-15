//
//  AvisosContraTuReglaTests.swift
//  YalaTests
//
//  Lote del 14-dic-2026: con un presupuesto «20 % de lo que ganas», Salud financiera (YAL-61) y el aviso «a punto de
//  pasarte» (YAL-62) miden contra el límite que se ve en Planificación, no contra el monto escrito de respaldo.
//  Escenario: S/ 3,000 cobrados el 1-nov → límite del mes S/ 600; respaldo escrito S/ 700; S/ 650 gastados. Con la regla
//  se pasó; contra el respaldo, no. Así el escenario discrimina: con el bug dentro, «excedidos» sale vacío.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Avisos de presupuesto contra tu regla", .serialized)
@MainActor
struct AvisosContraTuReglaTests {

    private static let calendario = userConfiguredCalendar()

    private static func fecha(_ m: Int, _ d: Int, hora: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: m, day: d, hour: hora)) ?? .distantPast
    }

    private static let ahora = fecha(11, 15)

    private func escenario(regla: LimiteDelPresupuesto.Regla, gasto: Double)
        throws -> (ModelContext, Budget, [TransactionItem]) {
        let context = try makeTestContext()
        let cuenta = Account(name: "PRUEBA-Cuenta", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                             type: "checking")
        let sueldo = Yala.Category(name: "PRUEBA-Sueldo", colorHex: "#00C2CB", isIncome: true)
        let comida = Yala.Category(name: "PRUEBA-Comida", colorHex: "#FF4DA6", isIncome: false)
        context.insert(cuenta)
        context.insert(sueldo)
        context.insert(comida)
        context.insert(TransactionItem(date: Self.fecha(11, 1, hora: 10), amount: 3_000, currencyCode: "PEN",
                                       category: sueldo, account: cuenta))
        context.insert(TransactionItem(date: Self.fecha(11, 5), amount: -gasto, currencyCode: "PEN", category: comida,
                                       account: cuenta))
        let budget = Budget(currencyCode: "PEN", limitAmount: 700, name: "PRUEBA-Comida fuera",
                            startDate: Self.fecha(10, 1, hora: 0))
        budget.limitRule = regla.rawValue
        budget.limitRulePercent = regla == .segunIngresos ? 20 : 0
        context.insert(budget)
        try context.save()
        return (context, budget, try context.fetch(FetchDescriptor<TransactionItem>()))
    }

    private func excedidos(_ budget: Budget, _ transacciones: [TransactionItem]) -> [String] {
        FinancialScoreAlertsLogic.overBudgets(
            transactions: transacciones, budgets: [budget], now: Self.ahora, calendar: Self.calendario,
            adjustment: .none, converter: CurrencyConverter.shared)
    }

    // MARK: - YAL-61 · Salud financiera

    @Test func saludFinancieraUsaElLimiteDeLaRegla() throws {
        let (_, budget, transacciones) = try escenario(regla: .segunIngresos, gasto: 650)
        let visible = LimiteDelPresupuesto.delPeriodo(
            budget, intervalo: BudgetPeriodInterval.current(for: budget, now: Self.ahora, calendar: Self.calendario),
            ahora: Self.ahora, calendar: Self.calendario)
        #expect(visible.siguioLaRegla, "Control: el límite tiene que salir de la regla.")
        #expect(visible.limite == 600)
        #expect(excedidos(budget, transacciones) == ["PRUEBA-Comida fuera"],
                "650 gastados con un límite de 600 es «excedido», aunque el respaldo escrito sea 700.")
    }

    @Test func unPresupuestoDeMontoFijoSigueIgual() throws {
        let (_, budget, transacciones) = try escenario(regla: .fijo, gasto: 650)
        #expect(excedidos(budget, transacciones).isEmpty, "Con el monto fijo de 700, 650 no se pasa.")
    }

    // MARK: - YAL-62 · «A punto de pasarte»

    private static func mes(_ n: Int, total: Double) -> MesDelPresupuesto {
        MesDelPresupuesto(inicio: fecha(n, 1, hora: 0), total: total,
                          acumuladoPorDia: (1...30).map { Double($0) * total / 30 }, limite: 600)
    }

    @Test func aPuntoMideContraElLimiteDeLaRegla() throws {
        let (_, budget, _) = try escenario(regla: .segunIngresos, gasto: 450)
        let envios = AvisosInteligentesMotor.envios(
            budget: budget, gastado: 450, meses: [Self.mes(9, total: 1_000), Self.mes(10, total: 1_000)],
            yaAvisados: [], periodKey: "2026-11", now: Self.ahora, calendar: Self.calendario)
        let aPunto = try #require(envios.first { $0.aviso.clave == "aPunto" }, "Con S/ 450 a mitad de mes no avisa.")
        #expect(aPunto.cuerpo.contains(PresupuestosIAAvisosText.monto(600, "PEN")),
                "El aviso dice un límite que no es el de Planificación: \(aPunto.cuerpo)")
        #expect(!aPunto.cuerpo.contains(PresupuestosIAAvisosText.monto(700, "PEN")))
    }

    @Test func conElLimiteDeLaReglaYaPasadoNoDiceAPunto() throws {
        // 650 de 600: ya se pasó, no está «a punto». Contra el respaldo (700) diría «a punto».
        let (_, budget, _) = try escenario(regla: .segunIngresos, gasto: 650)
        let envios = AvisosInteligentesMotor.envios(
            budget: budget, gastado: 650, meses: [Self.mes(9, total: 1_000), Self.mes(10, total: 1_000)],
            yaAvisados: [], periodKey: "2026-11", now: Self.ahora, calendar: Self.calendario)
        #expect(!envios.contains { $0.aviso.clave == "aPunto" })
    }

    // MARK: - Cableado

    /// Las tres superficies leen el límite de `LimiteDelPresupuesto` y solo leen `limitAmount` como respaldo.
    static let superficies: [(ruta: String, lecturasPermitidas: Int)] = [
        ("Yala/App/Logic/FinancialScoreAlertsLogic.swift", 0),
        ("Yala/App/Logic/PresupuestosIA/AvisosInteligentesMotor.swift", 0),
        // La clave de la tarea y los dos respaldos mientras carga.
        ("Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift", 3),
    ]

    @Test(arguments: superficies.map(\.ruta))
    func cadaSuperficieLeeElLimiteVisible(_ ruta: String) throws {
        let codigo = PantallasHonestasTests.codigo(try PantallasHonestasTests.fuente(ruta))
        let permitidas = Self.superficies.first { $0.ruta == ruta }?.lecturasPermitidas ?? 0
        let lecturas = codigo.components(separatedBy: "budget.limitAmount").count - 1
        #expect(lecturas <= permitidas, "\(ruta) lee `limitAmount` a pelo \(lecturas) veces (permitidas \(permitidas)).")
        #expect(codigo.contains("LimiteDelPresupuesto."), "\(ruta) no lee el límite de `LimiteDelPresupuesto`.")
    }

    @Test func elMotorPasaElLimiteDelMesAlAviso() throws {
        let codigo = PantallasHonestasTests.codigo(try PantallasHonestasTests.fuente(
            "Yala/App/Logic/PresupuestosIA/AvisosInteligentesMotor.swift"))
        #expect(codigo.contains("envios(budget: budget, limite: limite,"))
    }
}
