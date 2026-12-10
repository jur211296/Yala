//
//  LimiteDelPresupuestoTests.swift
//  YalaTests
//
//  Cómo se fija el límite de un presupuesto (Presupuestos y avisos con IA 2.4, lote 2): un monto fijo, según lo que
//  ganas o según lo que gastas. Lo que fija:
//   - la parte pura (`LimiteDelPresupuesto`): cada regla, el ingreso fijo que no llega (el límite baja ESE día y se
//     dice), mes cerrado y mes que viene, porcentaje 0 y 100, gasto típico de 3 meses sin aislados, 1-2 meses
//     (provisional) y 0 meses (el monto fijo);
//   - la entrada de las pantallas (`LimiteDelPresupuesto.delPeriodo`) contra un almacén: un presupuesto de antes devuelve
//     su monto tal cual, los períodos semanal, anual y único se quedan en el fijo, la divisa distinta se convierte, el
//     cambio de mes y la medianoche del día 1 (con el `-1s` de `CLAUDE.md`), y dos teléfonos con los mismos datos dan la
//     misma cifra (se deriva, no se guarda por mes).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - La parte pura

@Suite("Límite del presupuesto · las reglas")
@MainActor
struct LimiteDelPresupuestoReglasTests {

    private typealias L = LimiteDelPresupuesto

    private func sueldo(_ monto: Double = 4_800, dia: Int = 28, recibido: Double = 0, unaVez: Bool = true) -> L.FijoDelMes {
        L.FijoDelMes(nombre: "Sueldo", monto: monto, dia: dia, unaVezAlMes: unaVez, recibido: recibido)
    }

    @Test func regla_loDeAntesYLoQueNoSeEntiende_esFijo() {
        #expect(L.Regla(guardada: "fixed") == .fijo)
        #expect(L.Regla(guardada: "") == .fijo, "Un presupuesto de antes no tiene regla.")
        #expect(L.Regla(guardada: "algoDeUnaVersionNueva") == .fijo)
        #expect(L.Regla(guardada: "incomePercent") == .segunIngresos)
        #expect(L.Regla(guardada: "typicalSpending") == .segunGasto)
    }

    @Test func soloLosMensualesSiguenUnaRegla() {
        #expect(L.admiteRegla(periodType: "monthly"))
        #expect(!L.admiteRegla(periodType: "weekly"))
        #expect(!L.admiteRegla(periodType: "yearly"))
        #expect(!L.admiteRegla(periodType: "unique"))
    }

    @Test func segunIngresos_loCobradoMasLoQueEspera() {
        // Freelance S/ 450 cobrado + sueldo S/ 4,800 que llega el 28; hoy es 14. 20 % de 5,250 = 1,050.
        let ingresos = L.IngresosDelMes(cobrado: 450, fijos: [sueldo()], momento: .enCurso(dia: 14))
        let r = L.segunIngresos(ingresos, porcentaje: 20, limiteFijo: 900)
        #expect(r.limite == 1_050)
        #expect(r.siguioLaRegla)
        #expect(r.ingresosDelMes == 5_250)
        #expect(r.notas.isEmpty)
    }

    @Test func segunIngresos_unIngresoQueNoLlega_bajaEseDiaYSeDice() {
        // El día 28 aún se espera (llega cualquier hora de ese día): 20 % de 5,250.
        let el28 = L.segunIngresos(L.IngresosDelMes(cobrado: 450, fijos: [sueldo()], momento: .enCurso(dia: 28)),
                                   porcentaje: 20, limiteFijo: 900)
        #expect(el28.limite == 1_050)
        #expect(el28.ingresoQueNoLlego == nil)
        // El 29, sin cobrarlo: deja de contar y se dice cuánto bajó.
        let el29 = L.segunIngresos(L.IngresosDelMes(cobrado: 450, fijos: [sueldo()], momento: .enCurso(dia: 29)),
                                   porcentaje: 20, limiteFijo: 900)
        #expect(el29.limite == 90)
        #expect(el29.ingresoQueNoLlego == .ingresoNoLlego(nombre: "Sueldo", monto: 4_800, dia: 28, bajada: 960))
    }

    @Test func segunIngresos_unFijoQueYaLlego_noSeCuentaDosVeces() {
        // El sueldo llegó (está en lo cobrado y en lo recibido de su fijo): solo cuenta una vez.
        let r = L.segunIngresos(L.IngresosDelMes(cobrado: 5_250, fijos: [sueldo(recibido: 4_800)],
                                                 momento: .enCurso(dia: 29)),
                                porcentaje: 20, limiteFijo: 900)
        #expect(r.limite == 1_050)
        #expect(r.notas.isEmpty)
        // Llegó un poco menos (dentro del 25 %): ya llegó, no se espera la diferencia.
        let casi = L.segunIngresos(L.IngresosDelMes(cobrado: 4_000, fijos: [sueldo(recibido: 3_700)],
                                                    momento: .enCurso(dia: 10)),
                                   porcentaje: 10, limiteFijo: 900)
        #expect(casi.limite == 400)
    }

    @Test func segunIngresos_unaQuincena_seEsperaHastaQueCierraElMes() {
        let quincena = sueldo(2_000, dia: 15, recibido: 1_000, unaVez: false)
        let r = L.segunIngresos(L.IngresosDelMes(cobrado: 1_000, fijos: [quincena], momento: .enCurso(dia: 20)),
                                porcentaje: 50, limiteFijo: 900)
        #expect(r.limite == 1_000, "Lo cobrado (1,000) más lo que falta (1,000), al 50 %.")
        #expect(r.notas.isEmpty)
    }

    @Test func segunIngresos_mesCerradoYMesQueViene() {
        let cerrado = L.segunIngresos(L.IngresosDelMes(cobrado: 450, fijos: [sueldo()], momento: .cerrado),
                                      porcentaje: 20, limiteFijo: 900)
        #expect(cerrado.limite == 90, "En un mes cerrado lo que no llegó, no llegó.")
        #expect(cerrado.notas.isEmpty)
        let futuro = L.segunIngresos(L.IngresosDelMes(cobrado: 0, fijos: [sueldo()], momento: .futuro),
                                     porcentaje: 20, limiteFijo: 900)
        #expect(futuro.limite == 960)
    }

    @Test func segunIngresos_porcentajeCeroCienYFueraDeRango() {
        let ingresos = L.IngresosDelMes(cobrado: 3_000, fijos: [], momento: .enCurso(dia: 10))
        #expect(L.segunIngresos(ingresos, porcentaje: 0, limiteFijo: 900).limite == 0)
        #expect(L.segunIngresos(ingresos, porcentaje: 100, limiteFijo: 900).limite == 3_000)
        #expect(L.segunIngresos(ingresos, porcentaje: 150, limiteFijo: 900).limite == 3_000)
        #expect(L.segunIngresos(ingresos, porcentaje: -5, limiteFijo: 900).limite == 0)
        #expect(L.segunIngresos(ingresos, porcentaje: .nan, limiteFijo: 900).limite == 0)
    }

    @Test func segunIngresos_sinIngresos_usaElMontoFijoYLoDice() {
        let r = L.segunIngresos(L.IngresosDelMes(cobrado: 0, fijos: [], momento: .enCurso(dia: 3)),
                                porcentaje: 20, limiteFijo: 900)
        #expect(r.limite == 900)
        #expect(!r.siguioLaRegla)
        #expect(r.reglaElegida == .segunIngresos)
        #expect(r.notas == [.sinIngresos])
    }

    @Test func segunIngresos_unaDevolucionNoDejaElLimiteEnNegativo() {
        let r = L.segunIngresos(L.IngresosDelMes(cobrado: -200, fijos: [sueldo()], momento: .enCurso(dia: 2)),
                                porcentaje: 10, limiteFijo: 900)
        #expect(r.limite == 480)
    }

    @Test func segunIngresos_loCobradoConTasaAproximadaLlevaSuMarca() {
        // Una tasa aproximada en S/ 1,000 de los 3,000 cobrados: al 20 %, S/ 200 del límite son dudosos.
        var ingresos = L.IngresosDelMes(cobrado: 3_000, fijos: [], momento: .enCurso(dia: 10))
        #expect(L.segunIngresos(ingresos, porcentaje: 20, limiteFijo: 900).magnitudAproximada == 0)
        ingresos.cobradoAproximado = 1_000
        let r = L.segunIngresos(ingresos, porcentaje: 20, limiteFijo: 900)
        #expect(r.limite == 600)
        #expect(r.magnitudAproximada == 200)
        #expect(r.ingresosAproximados == 1_000)
        // Lo que queda (600 − 500 = 100) es una resta con 200 dudosos: lleva «≈»; con tasas exactas, no.
        #expect(BudgetsViewModel.rowApproximateMarks(limit: 600, spent: 500, approximateMagnitude: 0,
                                                     limitApproximateMagnitude: r.magnitudAproximada).remaining)
        #expect(!BudgetsViewModel.rowApproximateMarks(limit: 600, spent: 500, approximateMagnitude: 0,
                                                      limitApproximateMagnitude: 0).remaining)
    }

    @Test func gastoTipico_conTasaAproximada_llevaLaParteQuePesa() {
        // La mitad de lo gastado de cada mes salió de una tasa aproximada: la mitad del típico es dudosa.
        let meses = [L.MesDeGasto(mes: mes(11), total: 1_000, gastos: [.init(importe: 1_000, grupo: "c", aproximado: 500)]),
                     L.MesDeGasto(mes: mes(10), total: 800, gastos: [.init(importe: 800, grupo: "c", aproximado: 400)]),
                     L.MesDeGasto(mes: mes(9), total: 900, gastos: [.init(importe: 900, grupo: "c", aproximado: 450)])]
        let tipico = L.gastoTipico(meses)
        #expect(tipico?.valor == 900)
        #expect(tipico?.aproximado == 450)
        #expect(L.segunGasto(tipico, limiteFijo: 500).magnitudAproximada == 450)
    }

    // MARK: Según lo que gastas

    private func mes(_ n: Int) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: n, day: 1)) ?? .distantPast
    }

    @Test func gastoTipico_laMedianaDeTresMeses() {
        let meses = [L.MesDeGasto(mes: mes(11), total: 1_000, gastos: [.init(importe: 1_000, grupo: "comida")]),
                     L.MesDeGasto(mes: mes(10), total: 800, gastos: [.init(importe: 800, grupo: "comida")]),
                     L.MesDeGasto(mes: mes(9), total: 900, gastos: [.init(importe: 900, grupo: "comida")])]
        let tipico = L.gastoTipico(meses)
        #expect(tipico?.valor == 900)
        #expect(tipico?.meses == 3)
        let r = L.segunGasto(tipico, limiteFijo: 500)
        #expect(r.limite == 900)
        #expect(r.notas.isEmpty)
    }

    @Test func gastoTipico_sinAislados() {
        // Un viaje de S/ 5,000 una sola vez en octubre: sin quitarlo, la mediana sería 1,000 (800 · 1,000 · 5,900).
        let meses = [
            L.MesDeGasto(mes: mes(11), total: 1_000, gastos: [.init(importe: 1_000, grupo: "comida")]),
            L.MesDeGasto(mes: mes(10), total: 5_900, gastos: [.init(importe: 900, grupo: "comida"),
                                                             .init(importe: 5_000, grupo: "viaje")]),
            L.MesDeGasto(mes: mes(9), total: 800, gastos: [.init(importe: 800, grupo: "comida")]),
        ]
        #expect(L.gastoTipico(meses)?.valor == 900)
    }

    @Test func gastoTipico_loQueSeRepiteNoEsAislado() {
        // El alquiler grande se repite cada mes en su grupo: no se quita.
        let meses = [
            L.MesDeGasto(mes: mes(11), total: 3_100, gastos: [.init(importe: 3_000, grupo: "alquiler"),
                                                             .init(importe: 100, grupo: "comida")]),
            L.MesDeGasto(mes: mes(10), total: 3_100, gastos: [.init(importe: 3_000, grupo: "alquiler"),
                                                             .init(importe: 100, grupo: "comida")]),
            L.MesDeGasto(mes: mes(9), total: 3_100, gastos: [.init(importe: 3_000, grupo: "alquiler"),
                                                            .init(importe: 100, grupo: "comida")]),
        ]
        #expect(L.gastoTipico(meses)?.valor == 3_100)
    }

    @Test func gastoTipico_conMenosDeTresMeses_esProvisionalYNoQuitaNada() {
        let meses = [
            L.MesDeGasto(mes: mes(11), total: 6_000, gastos: [.init(importe: 1_000, grupo: "comida"),
                                                             .init(importe: 5_000, grupo: "viaje")]),
            L.MesDeGasto(mes: mes(10), total: 1_000, gastos: [.init(importe: 1_000, grupo: "comida")]),
        ]
        let tipico = L.gastoTipico(meses)
        #expect(tipico?.valor == 3_500, "Con dos meses nada es aislado (lo conservador del Flujo de caja).")
        let r = L.segunGasto(tipico, limiteFijo: 500)
        #expect(r.limite == 3_500)
        #expect(r.notas == [.provisional(meses: 2)])
    }

    @Test func gastoTipico_sinHistoria_usaElMontoFijo() {
        #expect(L.gastoTipico([]) == nil)
        let r = L.segunGasto(nil, limiteFijo: 500)
        #expect(r.limite == 500)
        #expect(!r.siguioLaRegla)
        #expect(r.notas == [.sinHistoria])
    }
}

// MARK: - La entrada de las pantallas, contra un almacén

@Suite("Límite del presupuesto · contra el almacén", .serialized)
@MainActor
struct LimiteDelPresupuestoAlmacenTests {

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        cal.firstWeekday = 2
        return cal
    }()

    static func fecha(_ y: Int, _ m: Int, _ d: Int, hora: Int = 12, segundo: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hora, second: segundo)) ?? .distantPast
    }

    /// Multiplica por 3.5 lo que no está en soles (USD → PEN); lo demás, igual.
    struct Conversor: CurrencyConverting {
        func factor(_ from: String, _ to: String) -> Decimal { from == to ? 1 : (from == "USD" && to == "PEN" ? 3.5 : 1) }
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount * factor(from, to) }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount * factor(from, to) }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount * factor(from, to), .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount * factor(from, to), .exact) }
    }

    /// Como `Conversor`, pero toda conversión sale de una tasa aproximada (la tabla estática).
    struct ConversorAproximado: CurrencyConverting {
        let base = Conversor()
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { base.convert(amount, from: from, to: to, on: date) }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { base.convertWithLatestRate(amount, from: from, to: to) }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount * base.factor(from, to), from == to ? .exact : .staticFallback) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount * base.factor(from, to), from == to ? .exact : .staticFallback) }
    }

    struct Telefono {
        let context: ModelContext
        let cuenta: Account
        let sueldo: Yala.Category
        let comida: Yala.Category
        let restaurantes: Subcategory
    }

    /// Un teléfono con PRUEBA-datos inventados: sueldo de S/ 4,000 el día 28 de junio a noviembre y gastos en
    /// restaurantes de 800 · 900 · 1,000 en septiembre, octubre y noviembre (más un viaje aislado de 5,000 en octubre).
    /// `propio`: un almacén aparte (el segundo teléfono). Si no, el contenedor de pruebas del fichero
    /// (`makeTestContext`, vaciado en cada llamada): crear muchos en un proceso tumba SwiftData.
    static func telefono(divisaSueldo: String = "PEN", sueldoEnDiciembre: Bool = false,
                         propio: Bool = false) throws -> Telefono {
        let context: ModelContext
        if propio {
            let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            context = ModelContext(try ModelContainer(for: SwiftDataConfiguration.personalSchema, configurations: [config]))
        } else {
            context = try makeTestContext()
        }
        let cuenta = Account(name: "PRUEBA-Cuenta", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                             type: "checking")
        let sueldo = Yala.Category(name: "PRUEBA-Sueldo", colorHex: "#00C2CB", isIncome: true)
        let comida = Yala.Category(name: "PRUEBA-Comida", colorHex: "#FF4DA6", isIncome: false)
        let restaurantes = Subcategory(name: "PRUEBA-Restaurantes", category: comida)
        let viajes = Subcategory(name: "PRUEBA-Viajes", category: comida)
        context.insert(cuenta)
        context.insert(sueldo)
        context.insert(comida)
        context.insert(restaurantes)
        context.insert(viajes)
        let montoSueldo = divisaSueldo == "USD" ? 4_000 / 3.5 : 4_000
        for mes in 6...11 {
            context.insert(TransactionItem(date: fecha(2026, mes, 28), amount: montoSueldo, currencyCode: divisaSueldo,
                                           note: "PRUEBA-Empresa", category: sueldo, account: cuenta))
        }
        if sueldoEnDiciembre {
            context.insert(TransactionItem(date: fecha(2026, 12, 28), amount: montoSueldo, currencyCode: divisaSueldo,
                                           note: "PRUEBA-Empresa", category: sueldo, account: cuenta))
        }
        for (mes, monto) in [(9, 800.0), (10, 900.0), (11, 1_000.0)] {
            context.insert(TransactionItem(date: fecha(2026, mes, 10), amount: -monto, currencyCode: "PEN",
                                           category: comida, subcategory: restaurantes, account: cuenta))
        }
        context.insert(TransactionItem(date: fecha(2026, 10, 20), amount: -5_000, currencyCode: "PEN",
                                       category: comida, subcategory: viajes, account: cuenta))
        try context.save()
        return Telefono(context: context, cuenta: cuenta, sueldo: sueldo, comida: comida, restaurantes: restaurantes)
    }

    static func presupuesto(_ t: Telefono, regla: LimiteDelPresupuesto.Regla, porcentaje: Double = 0,
                            periodo: String = "monthly", soloRestaurantes: Bool = false) throws -> Budget {
        let budget = Budget(currencyCode: "PEN", limitAmount: 700, name: "PRUEBA-Comida fuera", periodType: periodo,
                            startDate: periodo == "unique" ? fecha(2026, 12, 1) : nil,
                            endDate: periodo == "unique" ? fecha(2026, 12, 31) : nil)
        budget.limitRule = regla.rawValue
        budget.limitRulePercent = porcentaje
        if soloRestaurantes { budget.setFilters(accounts: [], subcategories: [t.restaurantes], tags: []) }
        t.context.insert(budget)
        try t.context.save()
        return budget
    }

    static func diciembre() -> DateInterval { BudgetPeriodInterval.month(startingAt: fecha(2026, 12, 1, hora: 0), calendar: calendar) }

    static func limite(_ budget: Budget, ahora: Date, intervalo: DateInterval? = nil) -> LimiteDelPresupuesto.Resultado {
        LimiteDelPresupuesto.delPeriodo(budget, intervalo: intervalo ?? diciembre(), ahora: ahora, converter: Conversor(),
                                        calendar: calendar)
    }

    @Test func unPresupuestoDeAntes_daSuMontoTalCual() throws {
        let t = try Self.telefono()
        let budget = Budget(currencyCode: "PEN", limitAmount: 700, name: "PRUEBA-De antes")
        t.context.insert(budget)
        try t.context.save()
        #expect(budget.limitRule == "fixed", "Sin migración: lo de antes es «fijo».")
        #expect(budget.limitRulePercent == 0)
        let r = Self.limite(budget, ahora: Self.fecha(2026, 12, 14))
        #expect(r.limite == 700)
        #expect(!r.siguioLaRegla)
        #expect(r.reglaElegida == .fijo)
    }

    @Test func segunLoQueGanas_conElSueldoQueDetectaElFlujoDeCaja() throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunIngresos, porcentaje: 20)
        // 14 de diciembre: el sueldo (fijo de 4,000 el 28) aún se espera. 20 % de 4,000.
        let r = Self.limite(budget, ahora: Self.fecha(2026, 12, 14))
        #expect(r.siguioLaRegla)
        #expect(r.limite == 800)
        #expect(r.ingresosDelMes == 4_000)
    }

    @Test func segunLoQueGanas_elSueldoQueNoLlega_bajaElLimiteElDiaSiguiente() throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunIngresos, porcentaje: 20)
        #expect(Self.limite(budget, ahora: Self.fecha(2026, 12, 28, hora: 23)).limite == 800)
        let el29 = Self.limite(budget, ahora: Self.fecha(2026, 12, 29, hora: 9))
        #expect(el29.limite == 0)
        guard case .ingresoNoLlego(_, let monto, let dia, let bajada)? = el29.ingresoQueNoLlego else {
            Issue.record("Esperaba el aviso del ingreso que no llegó")
            return
        }
        #expect(monto == 4_000)
        #expect(dia == 28)
        #expect(bajada == 800)
    }

    @Test func segunLoQueGanas_cuandoLlega_cuentaUnaVez() throws {
        let t = try Self.telefono(sueldoEnDiciembre: true)
        let budget = try Self.presupuesto(t, regla: .segunIngresos, porcentaje: 20)
        let r = Self.limite(budget, ahora: Self.fecha(2026, 12, 29))
        #expect(r.limite == 800)
        #expect(r.notas.isEmpty)
    }

    @Test func segunLoQueGanas_conUnSueldoEnOtraDivisa() throws {
        let t = try Self.telefono(divisaSueldo: "USD")
        let budget = try Self.presupuesto(t, regla: .segunIngresos, porcentaje: 20)
        let r = Self.limite(budget, ahora: Self.fecha(2026, 12, 14))
        #expect(abs(r.limite - 800) < 0.01, "El sueldo en dólares se convierte a la divisa del presupuesto.")
    }

    @Test func segunLoQueGanas_unSueldoConTasaAproximada_marcaElLimite() throws {
        let t = try Self.telefono(divisaSueldo: "USD", sueldoEnDiciembre: true)
        let budget = try Self.presupuesto(t, regla: .segunIngresos, porcentaje: 20)
        let exacto = Self.limite(budget, ahora: Self.fecha(2026, 12, 29))
        #expect(abs(exacto.limite - 800) < 0.01)
        #expect(exacto.magnitudAproximada == 0, "Con tasa exacta, el límite no lleva «≈».")
        let aproximado = LimiteDelPresupuesto.delPeriodo(budget, intervalo: Self.diciembre(),
                                                         ahora: Self.fecha(2026, 12, 29),
                                                         converter: ConversorAproximado(), calendar: Self.calendar)
        #expect(abs(aproximado.limite - 800) < 0.01, "La cifra es la misma: cambia su marca.")
        #expect(abs(aproximado.magnitudAproximada - 800) < 0.01, "Todo el sueldo de diciembre salió de una tasa aproximada.")
    }

    @Test func segunLoQueGastas_sinElViajeAislado_yCambiaElDia1() throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunGasto)
        // Diciembre mira septiembre (800), octubre (900 + viaje aislado) y noviembre (1,000): 900.
        let r = Self.limite(budget, ahora: Self.fecha(2026, 12, 14))
        #expect(r.limite == 900)
        #expect(r.notas.isEmpty)
        // Lo gastado en diciembre no mueve el límite de diciembre: solo cambia el 1.
        t.context.insert(TransactionItem(date: Self.fecha(2026, 12, 2), amount: -3_000, currencyCode: "PEN",
                                         category: t.comida, subcategory: t.restaurantes, account: t.cuenta))
        try t.context.save()
        #expect(Self.limite(budget, ahora: Self.fecha(2026, 12, 14)).limite == 900)
    }

    @Test func laMedianocheDelDia1_esDelMesNuevo() throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunGasto)
        // Un gasto de S/ 2,000 fechado el 1 de diciembre a las 00:00:00 (lo que deja `DatePicker` de solo fecha) es de
        // diciembre: noviembre cierra en 23:59:59. Enero mira octubre (900 + el viaje aislado), noviembre (1,000) y
        // diciembre (2,000): 1,000. Si noviembre también lo contara (3,000), el viaje dejaría de ser aislado y saldría
        // 3,000.
        t.context.insert(TransactionItem(date: Self.fecha(2026, 12, 1, hora: 0), amount: -2_000, currencyCode: "PEN",
                                         category: t.comida, subcategory: t.restaurantes, account: t.cuenta))
        try t.context.save()
        #expect(Self.limite(budget, ahora: Self.fecha(2026, 12, 1, hora: 0)).limite == 900,
                "A medianoche del 1, diciembre ya mira septiembre, octubre y noviembre.")
        let enero = BudgetPeriodInterval.month(startingAt: Self.fecha(2027, 1, 1, hora: 0), calendar: Self.calendar)
        #expect(Self.limite(budget, ahora: Self.fecha(2027, 1, 1, hora: 0), intervalo: enero).limite == 1_000)
    }

    @Test func segunLoQueGastas_conElFiltroDelPresupuesto() throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunGasto, soloRestaurantes: true)
        #expect(Self.limite(budget, ahora: Self.fecha(2026, 12, 14)).limite == 900,
                "El viaje es de otra subcategoría: ni siquiera entra.")
    }

    @Test func segunLoQueGastas_sinMesesCompletos_usaElMonto() throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunGasto)
        // En junio no hay ningún mes completo antes del primer movimiento (28 de junio).
        let junio = BudgetPeriodInterval.month(startingAt: Self.fecha(2026, 6, 1, hora: 0), calendar: Self.calendar)
        let r = Self.limite(budget, ahora: Self.fecha(2026, 6, 29), intervalo: junio)
        #expect(r.limite == 700)
        #expect(r.notas == [.sinHistoria])
    }

    @Test(arguments: ["weekly", "yearly", "unique"])
    func losPeriodosNoMensuales_seQuedanEnElFijo(_ periodo: String) throws {
        let t = try Self.telefono()
        let budget = try Self.presupuesto(t, regla: .segunIngresos, porcentaje: 20, periodo: periodo)
        let r = Self.limite(budget, ahora: Self.fecha(2026, 12, 14))
        #expect(r.limite == 700)
        #expect(!r.siguioLaRegla)
    }

    @Test func dosTelefonosConLosMismosDatos_danLaMismaCifra() throws {
        // Cada teléfono tiene su almacén: nada se guarda por mes, la cifra se deriva de los datos.
        let a = try Self.telefono()
        let b = try Self.telefono(propio: true)
        let presupuestoA = try Self.presupuesto(a, regla: .segunIngresos, porcentaje: 25)
        let presupuestoB = try Self.presupuesto(b, regla: .segunIngresos, porcentaje: 25)
        for dia in [1, 14, 28, 29, 31] {
            let ahora = Self.fecha(2026, 12, dia)
            #expect(Self.limite(presupuestoA, ahora: ahora) == Self.limite(presupuestoB, ahora: ahora))
        }
        #expect(Self.limite(presupuestoA, ahora: Self.fecha(2026, 12, 14)).limite == 1_000)
    }
}
