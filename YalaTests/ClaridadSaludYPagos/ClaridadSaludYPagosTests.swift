//
//  ClaridadSaludYPagosTests.swift
//  YalaTests
//
//  Encargo «Claridad en Salud financiera y pagos» (6-dic-2026), un caso por arreglo:
//  1. La hoja dice por qué la parte de presupuestos aún no cuenta y desde cuándo, cuando el período que mira la nota es
//     anterior a los presupuestos.
//  2. «Te falta pagar este mes» y «N pagos pendientes hasta el …» cuentan el mismo mes (ya resuelto por el rediseño de la
//     hoja: aquí queda fijado).
//  3. El widget de Pagos planificados no dice «Sin pagos próximos» cuando mira un mes que no es desde hoy.
//  4. Lo que se enciende en «Configurar Panel» con Primeros pasos a medias sale enseguida.
//

import Foundation
import Testing

@testable import Yala

/// Lee un fichero del repo sin comentarios, para los scans del cableado.
private enum ClaridadSource {
    static func code(_ relativePath: String, file: StaticString = #filePath) throws -> String {
        let repoRoot = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: repoRoot.appending(path: relativePath), encoding: .utf8)
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") && !$0.hasPrefix("///") }
            .joined(separator: "\n")
    }

    static func strings(_ locale: String, table: String, file: StaticString = #filePath) throws -> String {
        let repoRoot = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(
            contentsOf: repoRoot.appending(path: "Yala/Resources/\(locale).lproj/\(table).strings"), encoding: .utf8)
    }

    static let locales = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt",
                          "pt-BR", "pt-PT", "zh-Hans"]
}

private var lima: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
    return calendar
}

private func fecha(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    lima.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
}

// MARK: - 1 · Presupuestos que aún no cuentan

@MainActor
@Suite("Claridad · la hoja dice por qué un presupuesto aún no cuenta y desde cuándo")
struct PresupuestoQueAunNoCuentaTests {

    typealias L = SaludFinancieraDetalleLogica

    private let hoy = fecha(2026, 12, 6)

    private func presupuesto(_ nombre: String, desde: Date?, hasta: Date? = nil) -> L.Presupuesto {
        L.Presupuesto(id: UUID(), nombre: nombre, icono: "cart.fill", color: "34C759", gastado: 100, limite: 500,
                      moneda: "PEN", cuentaDesde: desde, cuentaHasta: hasta)
    }

    /// La nota sin parte de presupuestos (el Panel en «Mes pasado» con presupuestos creados este mes).
    private let sinParte = FinancialScore(total: 90, budget: nil, activity: 100, bills: 80)

    /// Uno creado el 3 de diciembre, con el Panel en noviembre: la cápsula dice desde cuándo y la frase lo nombra.
    @Test func unoCreadoEsteMes_conElPanelEnElMesPasado_diceDesdeCuando() throws {
        let p = presupuesto("Supermercado", desde: fecha(2026, 12, 1, hour: 0))
        let pendiente = try #require(L.aunNoCuentan([p], score: sinParte, now: hoy, calendar: lima))
        #expect(pendiente.desde == fecha(2026, 12, 1, hour: 0))
        #expect(pendiente.nombres == ["Supermercado"])
        #expect(L.motivoSinNota(.presupuestos, score: sinParte, presupuestos: [p], tienePagos: true, now: hoy,
                                calendar: lima) == .cuentaDesde(fecha(2026, 12, 1, hour: 0)))
    }

    /// Varios: cuenta desde el primero.
    @Test func varios_cuentanDesdeElPrimero() throws {
        let a = presupuesto("Comida", desde: fecha(2026, 12, 1, hour: 0))
        let b = presupuesto("Transporte", desde: fecha(2026, 11, 30, hour: 0))
        let pendiente = try #require(L.aunNoCuentan([a, b], score: sinParte, now: hoy, calendar: lima))
        #expect(pendiente.desde == fecha(2026, 11, 30, hour: 0))
        #expect(pendiente.nombres.count == 2)
    }

    /// Con la parte contando (el mes en curso, regla del 22-nov), no hay nada que explicar.
    @Test func conLaParteContando_noHayFrase() {
        let p = presupuesto("Supermercado", desde: fecha(2026, 12, 1, hour: 0))
        let conParte = FinancialScore(total: 90, budget: 92, activity: 100, bills: 80)
        #expect(L.aunNoCuentan([p], score: conParte, now: hoy, calendar: lima) == nil)
        #expect(L.motivoSinNota(.presupuestos, score: conParte, presupuestos: [p], tienePagos: true, now: hoy,
                                calendar: lima) == nil)
    }

    /// Un presupuesto de fechas que ya terminó no «contará»: vuelve a «Sin datos», sin prometer una fecha falsa.
    @Test func unoDeFechasYaTerminado_noPrometeFecha() {
        let p = presupuesto("Viaje", desde: fecha(2026, 10, 1, hour: 0), hasta: fecha(2026, 10, 15, hour: 0))
        #expect(L.aunNoCuentan([p], score: sinParte, now: hoy, calendar: lima) == nil)
        #expect(L.motivoSinNota(.presupuestos, score: sinParte, presupuestos: [p], tienePagos: true, now: hoy,
                                calendar: lima) == .sinDatos)
    }

    /// Sin presupuestos sigue invitando a crear uno.
    @Test func sinPresupuestos_sigueCreaUno() {
        #expect(L.motivoSinNota(.presupuestos, score: sinParte, presupuestos: [], tienePagos: true, now: hoy,
                                calendar: lima) == .creaUno)
    }

    /// Desde cuándo cuenta: el inicio del período en que se creó, la misma regla de la nota (`bucketIsValid`).
    @Test func ventanaEnLaNota_siguiendoLaRegladeLaNota() {
        let mensual = Budget(currencyCode: "PEN", limitAmount: 500, name: "Comida", isActive: true)
        mensual.periodType = BudgetPeriodType.monthly.rawValue
        mensual.createdAt = fecha(2026, 12, 3)
        let ventana = SaludFinancieraDetalleCargador.ventanaEnLaNota(mensual, calendar: lima)
        let desde = ventana.desde ?? .distantFuture
        #expect(desde == fecha(2026, 12, 1, hour: 0))
        #expect(ventana.hasta == nil)
        // Coherente con la nota: noviembre no cuenta, diciembre sí.
        let noviembre = lima.dateInterval(of: .month, for: fecha(2026, 11, 15)) ?? DateInterval()
        let diciembre = lima.dateInterval(of: .month, for: fecha(2026, 12, 15)) ?? DateInterval()
        #expect(!FinancialScoreCalculator.bucketIsValid(noviembre, for: mensual, calendar: lima))
        #expect(FinancialScoreCalculator.bucketIsValid(diciembre, for: mensual, calendar: lima))

        let deFechas = Budget(currencyCode: "PEN", limitAmount: 500, name: "Viaje", isActive: true)
        deFechas.periodType = BudgetPeriodType.unique.rawValue
        deFechas.startDate = fecha(2026, 12, 20)
        deFechas.endDate = fecha(2026, 12, 28)
        let ventanaFechas = SaludFinancieraDetalleCargador.ventanaEnLaNota(deFechas, calendar: lima)
        #expect(ventanaFechas.desde == fecha(2026, 12, 20, hour: 0))
        #expect(ventanaFechas.hasta == fecha(2026, 12, 28, hour: 0))
    }

    /// Los textos nuevos, en los 16 idiomas, con sus huecos.
    @Test func textos_enLosDieciseisIdiomas() throws {
        for locale in ClaridadSource.locales {
            let s = try ClaridadSource.strings(locale, table: "SaludFinancieraDetalle")
            for clave in ["saludDetalle.capsule.countsFrom", "saludDetalle.budgets.notYetOne",
                          "saludDetalle.budgets.notYetOther"] {
                #expect(s.contains("\"\(clave)\" = "), "Falta \(clave) en \(locale)")
            }
            let uno = try #require(s.components(separatedBy: "\n").first { $0.hasPrefix("\"saludDetalle.budgets.notYetOne\"") })
            #expect(uno.contains("%1$@") && uno.contains("%2$@"), "Huecos de notYetOne en \(locale)")
        }
    }

    /// La hoja pinta la frase y la cápsula pasa por la lógica nueva.
    @Test func cableado_laHojaPintaLaFrase() throws {
        let vista = try ClaridadSource.code("Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift")
        #expect(vista.contains("Logica.aunNoCuentan(presupuestos, score: nota"))
        #expect(vista.contains("\"health_budgets_not_yet\""))
        let texto = try ClaridadSource.code("Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleTexto.swift")
        #expect(texto.contains("case .cuentaDesde(let desde): f(\"capsule.countsFrom\""))
    }
}

// MARK: - 2 · Pagos y textos del mismo mes

@MainActor
@Suite("Claridad · «Te falta pagar este mes» cuenta el mismo mes que su texto")
struct PagosDelMismoMesTests {

    private let hoy = fecha(2026, 11, 20)

    private var mes: DateInterval {
        FinancialScoreCalculator.commitmentsInterval(
            period: .thisMonth,
            fallback: DetailPeriod.thisMonth.dateInterval(customRange: nil, now: hoy, calendar: lima),
            now: hoy, calendar: lima
        )
    }

    /// El caso del hallazgo: el 20 de noviembre, un pago del 1 de diciembre no entra en «Te falta pagar este mes», y
    /// lo pendiente cierra el 30 de noviembre, el mismo día que dice el texto «hasta el …».
    @Test func unPagoDelMesQueViene_noEntraEnLosPendientesDelMes() {
        let alquiler = ScheduledPayment(name: "Alquiler", amount: 2000, currencyCode: "PEN",
                                        transactionType: TransactionType.expense.rawValue, isRecurring: true,
                                        recurrenceType: "monthly", nextDueDate: fecha(2026, 12, 1),
                                        selectedWeekdays: nil, paymentCategory: PaymentCategory.recurring.rawValue)
        alquiler.createdAt = fecha(2026, 11, 20)
        let luz = ScheduledPayment(name: "Luz", amount: 140, currencyCode: "PEN",
                                   transactionType: TransactionType.expense.rawValue, isRecurring: true,
                                   recurrenceType: "monthly", nextDueDate: fecha(2026, 11, 25),
                                   selectedWeekdays: nil, paymentCategory: PaymentCategory.recurring.rawValue)
        luz.createdAt = fecha(2026, 10, 1)
        let pendientes = FinancialScoreCalculator.pendingOccurrences(
            active: [alquiler, luz], paidAmounts: [:], interval: mes, calendar: lima)
        #expect(pendientes.map(\.payment.name) == ["Luz"])
        #expect(pendientes.allSatisfy { mes.contains($0.date) })
        #expect(lima.component(.day, from: mes.end) == 30)
        #expect(lima.component(.month, from: mes.end) == 11)
    }

    /// La hoja lista los pagos del mes con el texto que cierra en `finDeMes`, el fin del mismo intervalo.
    @Test func cableado_listaYTextoDelMismoIntervalo() throws {
        let cargador = try ClaridadSource.code(
            "Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleCargador.swift")
        #expect(cargador.contains("FinancialScoreCalculator.pendingOccurrences(active: gastos, paidAmounts: pagados, interval: mes,"))
        #expect(cargador.contains("finDeMes: mes.end"))
        let vista = try ClaridadSource.code("Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift")
        #expect(vista.contains("Texto.pendientes(datos.pagos.count, hasta: datos.finDeMes)"))
    }
}

// MARK: - 3 · El vacío del widget de Pagos planificados

@MainActor
@Suite("Claridad · el widget de Pagos no promete «próximos» cuando mira otro mes")
struct WidgetPagosVacioTests {

    /// Mirando el mes de hoy, la lista es de próximos y suma el pago del 1 de diciembre aunque caiga el mes que viene
    /// (el caso del hallazgo: 11 días después del 20 de noviembre).
    @Test func elMesDeHoy_sumaElPagoDeDentroDeOnceDias() throws {
        let p = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true, recurrenceType: "monthly", recurrenceInterval: 1, nextDueDate: fecha(2026, 12, 1),
            createdAt: fecha(2026, 11, 20), endDate: nil, dayOfMonth: 1, selectedWeekdays: nil,
            yearlyMonth: nil, yearlyDay: nil)
        #expect(ScheduledPaymentsUpcomingLogic.looksAhead(displayMonth: fecha(2026, 11, 20), now: fecha(2026, 11, 20),
                                                          calendar: lima))
        let siguiente = try #require(ScheduledPaymentsUpcomingLogic.nextOccurrence(
            afterMonthOf: fecha(2026, 11, 20), params: p, isSkipped: { _ in false }, calendar: lima))
        #expect(lima.component(.day, from: siguiente) == 1)
        #expect(lima.component(.month, from: siguiente) == 12)
        let copia = ScheduledPaymentsWidgetEmptyCopy.make(
            displayMonth: fecha(2026, 11, 20), hasPayments: true,
            now: fecha(2026, 11, 20), calendar: lima)
        #expect(copia.title == L10n.Scheduled.Widget.emptyTitle)
    }

    /// Con «Mes pasado», el widget mira octubre: el vacío dice qué mes mira, no «Sin pagos próximos».
    @Test func otroMes_diceQueMesMira() {
        let copia = ScheduledPaymentsWidgetEmptyCopy.make(
            displayMonth: fecha(2026, 10, 20), hasPayments: true,
            now: fecha(2026, 11, 20), calendar: lima, locale: Locale(identifier: "es_PE"))
        #expect(copia.title != L10n.Scheduled.Widget.emptyTitle)
        #expect(copia.title.contains("octubre de 2026"), "El mes va en minúscula dentro de la frase: \(copia.title)")
        #expect(copia.message == L10n.Scheduled.Widget.emptyPeriodMessage)
    }

    /// Sin ningún pago planificado no hay mes que nombrar: el vacío de siempre.
    @Test func sinPagos_elVacioDeSiempre() {
        let copia = ScheduledPaymentsWidgetEmptyCopy.make(
            displayMonth: fecha(2026, 10, 20), hasPayments: false,
            now: fecha(2026, 11, 20), calendar: lima)
        #expect(copia.title == L10n.Scheduled.Widget.emptyTitle)
    }

    @Test func textos_enLosDieciseisIdiomas() throws {
        for locale in ClaridadSource.locales {
            let s = try ClaridadSource.strings(locale, table: "Localizable")
            #expect(s.contains("\"scheduled.widget.empty.periodTitle\" = "), "Falta el título en \(locale)")
            #expect(s.contains("\"scheduled.widget.empty.periodMessage\" = "), "Falta el mensaje en \(locale)")
        }
    }

    /// Los dos vacíos del widget (pequeño y lista) pasan por la misma copia.
    @Test func cableado_losDosVaciosUsanLaCopia() throws {
        let vista = try ClaridadSource.code("Yala/App/Views/Panel/ScheduledPaymentsWidget.swift")
        #expect(vista.components(separatedBy: "emptyCopy.title").count - 1 == 2)
        #expect(!vista.contains("Text(L10n.Scheduled.Widget.emptyTitle)"))
    }
}

// MARK: - 4 · Configurar Panel con Primeros pasos a medias

@MainActor
@Suite("Claridad · lo que se enciende en «Configurar Panel» sale con el mazo a medias")
struct ConfigurarPanelConMazoTests {

    typealias Gate = PrimerosPasosPanelGate
    private let all = Set(PanelSectionKind.allCases)

    /// Encender Tendencias a mitad del mazo (tras el paso 2) la deja ver ya, junto a lo que el mazo abrió.
    @Test func loEncendidoAMano_saleEnseguida() {
        let gate = Gate.make(deckInProgress: true, accountStepResolved: true, recordStepResolved: true,
                             planningShown: false, openedByHand: [.tendencias])
        let visibles = all.subtracting(gate.hiddenSections([]))
        #expect(visibles == [.accounts, .latestRecords, .tendencias])
    }

    /// Sin encender nada, el Panel progresivo de siempre.
    @Test func sinNadaAMano_elPanelProgresivoDeSiempre() {
        let gate = Gate.make(deckInProgress: true, accountStepResolved: true, recordStepResolved: true,
                             planningShown: false)
        #expect(all.subtracting(gate.hiddenSections([])) == [.accounts, .latestRecords])
    }

    /// Apagarla a mano gana: la preferencia de la persona sigue mandando.
    @Test func loApagadoPorLaPersona_sigueOculto() {
        let gate = Gate.make(deckInProgress: true, accountStepResolved: true, recordStepResolved: true,
                             planningShown: false, openedByHand: [.tendencias])
        #expect(gate.hiddenSections([.tendencias]).contains(.tendencias))
    }

    /// Lo apuntado se guarda y se borra con el resto de Primeros pasos.
    @Test func cableado_seApuntaSeGuardaYSeBorra() throws {
        let manager = try ClaridadSource.code("Yala/App/Models/SetupChecklistManager.swift")
        #expect(manager.contains("openedByHand: sectionsOpenedByHand)"))
        #expect(manager.contains("defaults.removeObject(forKey: Keys.sectionsOpenedByHand)"))
        #expect(manager.contains("sectionsOpenedByHand = []"))
        #expect(manager.contains("defaults.stringArray(forKey: Keys.sectionsOpenedByHand)"))
        let config = try ClaridadSource.code("Yala/App/Views/Panel/PanelSectionsConfigView.swift")
        #expect(config.contains("SetupChecklistManager.shared.setSectionOpenedByHand(kind, isVisible: isVisible)"))
        #expect(config.contains("get: { isShownOnPanel(kind) }"))
    }
}
