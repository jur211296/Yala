//
//  CambioDeDivisa24ConversionTests.swift
//  YalaTests
//
//  Cuentas 2.4 · cambiar la divisa de una cuenta con mucho historial muestra el avance, se puede cancelar y no empieza
//  sin internet (ticket `account-currency-conversion-overlay-has-no-ceiling`).
//
//  Lo que se fija aquí, con el formulario de verdad (`AccountFormViewModel`) y un proveedor de tasas falso (sin red):
//  - sin conexión y con tasas que faltan, no se empieza: ni una petición, ni un importe tocado;
//  - cancelar mientras bajan las tasas no guarda nada: la cuenta y sus registros quedan como estaban;
//  - cancelar mientras se calculan los importes no escribe nada (el servicio lanza antes de escribir);
//  - lo calculado se escribe sobre el dato de la fila al escribir, no sobre el que había al calcular;
//  - el avance que reportan las tasas y el cálculo es el real.
//
//  Mutantes verificados (cada uno pone en rojo al menos un caso):
//  M1 quitar el `if !missingDays.isEmpty, !isOnline` de `confirmCurrencyConversion` → `sinRed_noEmpiezaNiPide`.
//  M2 quitar el `if Task.isCancelled` tras `prepareRates` → `cancelarMientrasBajanTasas_noGuardaNada`.
//  M3 quitar el `if Task.isCancelled { break }` de `fetchRates` → `cancelarMientrasBajanTasas_noGuardaNada` (pide todo).
//  M4 quitar el `try Task.checkCancellation()` del bucle de `planHistoryInSteps` → `cancelarAlCalcular_noEscribeNada`.
//  M5 usar siempre lo calculado en `applyHistory` → `aplicar_usaElDatoDeAhora`.
//  M6 no llamar a `progress` tras cada rango en `fetchRates` → `progresoDeTasas_esElReal`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

/// Proveedor falso: contesta con tasas fijas para cada día pedido y, en la primera petición, corre `alPedir` (el test
/// lo usa para cancelar a mitad). Mismo molde que `LoteL18RecordingRateProvider`.
final class CambioDeDivisa24Proveedor: ExchangeRateProviderProtocol {
    private(set) var peticiones = 0
    var alPedir: (@MainActor () -> Void)?
    private let tasas: [String: Double] = ["USD": 1.0, "PEN": 4.0, "EUR": 0.9]

    private static let formato: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    func fetchLatest(base: String, symbols: [String]) async throws -> LiveRateResult {
        LiveRateResult(rates: tasas, timestamp: nil)
    }

    func fetchTimeseries(
        base: String, symbols: [String], startDate: Date, endDate: Date
    ) async throws -> [String: [String: Double]] {
        peticiones += 1
        if peticiones == 1, let alPedir {
            self.alPedir = nil
            alPedir()
        }
        var out: [String: [String: Double]] = [:]
        var dia = startDate
        while dia <= endDate {
            out[Self.formato.string(from: dia)] = tasas
            dia = dia.addingTimeInterval(86_400)
        }
        out[Self.formato.string(from: endDate)] = tasas
        return out
    }
}

@MainActor
@Suite("Cuentas 2.4 · cambio de divisa con progreso, Cancelar y sin red", .serialized)
struct CambioDeDivisa24ConversionTests {

    // MARK: - Fixture

    /// Tres días sueltos sin tasa: tres peticiones (tres rangos que no se tocan).
    private static let dias = ["2022-02-01", "2022-05-01", "2022-08-01"]

    private func mediodiaUTC(_ clave: String) -> Date {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        f.timeZone = TimeZone(identifier: "UTC")
        return f.date(from: clave + " 12:00") ?? Date()
    }

    private func claveDeHoy() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: .now)
    }

    private struct Fixture {
        let context: ModelContext
        let account: Account
        let rows: [TransactionItem]
    }

    /// Una cuenta en soles con un registro por cada día de `dias` (-100 cada uno). Con `conTasas`, esos días ya tienen su
    /// fila; sin ella, solo hoy.
    private func makeFixture(conTasas: Bool = false) throws -> Fixture {
        let context = try makeTestContext()
        _ = try makeTestExchangeRate(
            context: context, dateKey: claveDeHoy(), rates: ["USD": 1.0, "PEN": 3.5, "EUR": 0.9])
        if conTasas {
            for clave in Self.dias {
                _ = try makeTestExchangeRate(
                    context: context, dateKey: clave, rates: ["USD": 1.0, "PEN": 4.0, "EUR": 0.9])
            }
        }
        let account = makeTestAccount(context: context, name: "PRUEBA-Soles", currencyCode: "PEN")
        var rows: [TransactionItem] = []
        for clave in Self.dias {
            let row = TransactionItem(
                date: mediodiaUTC(clave), amount: -100, currencyCode: "PEN", account: account)
            context.insert(row)
            rows.append(row)
        }
        try context.save()
        return Fixture(context: context, account: account, rows: rows)
    }

    private func makeViewModel(_ fixture: Fixture) -> AccountFormViewModel {
        let vm = AccountFormViewModel(accountToEdit: fixture.account, existingNames: [])
        vm.name = fixture.account.name
        vm.setContext(fixture.context)
        return vm
    }

    private func makeService(_ proveedor: CambioDeDivisa24Proveedor) -> ExchangeRateService {
        let service = ExchangeRateService(provider: proveedor, notificationCenter: NotificationCenter())
        service.widgetRefresh = { _ in }
        return service
    }

    private func pedirCambioAUSD(_ vm: AccountFormViewModel, _ fixture: Fixture) throws
        -> AccountFormViewModel.PendingCurrencyConversion
    {
        vm.selectedCurrency = .usd
        #expect(vm.saveAccount(context: fixture.context) == false, "premisa: con registros, pregunta antes")
        return try #require(vm.pendingCurrencyConversion)
    }

    private func sigueComoEstaba(_ fixture: Fixture) {
        #expect(normalizeCurrencyCode(fixture.account.currencyCode) == "PEN")
        for row in fixture.rows {
            #expect(row.amount == -100)
            #expect(row.currencyCode == "PEN")
        }
        #expect(fixture.context.hasChanges == false, "quedó algo sin guardar que el siguiente guardado escribiría")
    }

    // MARK: - Sin conexión

    @Test func sinRed_noEmpiezaNiPide() async throws {
        let fixture = try makeFixture()
        let vm = makeViewModel(fixture)
        let pending = try pedirCambioAUSD(vm, fixture)
        let proveedor = CambioDeDivisa24Proveedor()

        let saved = await vm.confirmCurrencyConversion(
            pending, context: fixture.context, service: makeService(proveedor), isOnline: { false })

        #expect(saved == false)
        #expect(proveedor.peticiones == 0, "sin conexión no se pide ni una tasa")
        #expect(vm.cambioDeDivisa?.fase == .sinConexion(dias: Self.dias.count))
        #expect(vm.isConvertingCurrency == false)
        #expect(vm.selectedCurrency == .pen, "el formulario vuelve a la divisa de la cuenta")
        sigueComoEstaba(fixture)
    }

    /// Con todas las tasas en el teléfono no hace falta red: sin conexión, convierte igual.
    @Test func sinRedPeroConTodasLasTasas_convierte() async throws {
        let fixture = try makeFixture(conTasas: true)
        let vm = makeViewModel(fixture)
        let pending = try pedirCambioAUSD(vm, fixture)
        let proveedor = CambioDeDivisa24Proveedor()

        let saved = await vm.confirmCurrencyConversion(
            pending, context: fixture.context, service: makeService(proveedor), isOnline: { false })

        #expect(saved)
        #expect(proveedor.peticiones == 0)
        #expect(normalizeCurrencyCode(fixture.account.currencyCode) == "USD")
        // 100 soles a 4,00 el día de cada registro: 25 dólares.
        for row in fixture.rows { #expect(abs(row.amount - (-25)) < 0.001) }
        #expect(vm.cambioDeDivisa?.fase == .terminada(.init(
            registros: Self.dias.count, aproximados: 0, planes: 0, borradores: 0)))
    }

    // MARK: - Cancelar

    @Test func cancelarMientrasBajanTasas_noGuardaNada() async throws {
        let fixture = try makeFixture()
        let vm = makeViewModel(fixture)
        let pending = try pedirCambioAUSD(vm, fixture)
        let proveedor = CambioDeDivisa24Proveedor()
        proveedor.alPedir = { [weak vm] in vm?.cancelRunningCurrencyConversion() }

        let task = Task { @MainActor in
            await vm.startCurrencyConversion(
                pending, context: fixture.context, service: makeService(proveedor), isOnline: { true })
        }
        let saved = await task.value

        #expect(saved == false)
        #expect(proveedor.peticiones < Self.dias.count, "tras cancelar no se piden los rangos que faltan")
        #expect(vm.cambioDeDivisa?.fase == .cancelada)
        #expect(vm.isShowingCurrencyRatesUnavailable == false, "a quien canceló no se le dice que faltan tasas")
        #expect(vm.selectedCurrency == .pen)
        sigueComoEstaba(fixture)
    }

    @Test func cancelarAlCalcular_noEscribeNada() async throws {
        let fixture = try makeFixture(conTasas: true)
        let before = fixture.rows.map(\.amountInPreferredCurrency)
        final class Hechos { var lista: [Int] = [] }
        let hechos = Hechos()

        let task = Task { @MainActor () -> Bool in
            do {
                _ = try await AccountCurrencyMigrationService.planHistoryInSteps(
                    rows: fixture.rows, to: "USD", context: fixture.context, rowsPerStep: 1,
                    progress: { done, _ in
                        hechos.lista.append(done)
                        if done == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    })
                return false
            } catch is CancellationError {
                return true
            } catch {
                return false
            }
        }

        #expect(await task.value, "cancelar a mitad del cálculo lanza CancellationError")
        #expect(hechos.lista.max() == 1, "tras cancelar no se calcula ni un tramo más: \(hechos.lista)")
        #expect(fixture.rows.map(\.amountInPreferredCurrency) == before)
        sigueComoEstaba(fixture)
    }

    // MARK: - Calcular y escribir

    @Test func aplicar_usaElDatoDeAhora() async throws {
        let fixture = try makeFixture(conTasas: true)
        let plan = AccountCurrencyMigrationService.planHistory(
            rows: fixture.rows, to: "USD", context: fixture.context)
        #expect(plan.count == Self.dias.count)
        #expect(fixture.rows.allSatisfy { $0.amount == -100 }, "calcular no escribe")

        // Entre el cálculo y la escritura, la nube cambia un importe.
        fixture.rows[0].amount = -200
        let outcome = AccountCurrencyMigrationService.applyHistory(
            plan, rows: fixture.rows, context: fixture.context)

        #expect(outcome.convertedCount == Self.dias.count)
        #expect(abs(fixture.rows[0].amount - (-50)) < 0.001, "se convierte el importe de ahora, no el calculado")
        #expect(abs(fixture.rows[1].amount - (-25)) < 0.001)
    }

    // MARK: - Progreso

    @Test func progresoDeTasas_esElReal() async throws {
        let fixture = try makeFixture()
        let proveedor = CambioDeDivisa24Proveedor()
        var avances: [(Int, Int)] = []

        let ready = await AccountCurrencyMigrationService.prepareRates(
            rows: fixture.rows, to: "USD", context: fixture.context, service: makeService(proveedor),
            progress: { avances.append(($0, $1)) })

        #expect(ready)
        #expect(proveedor.peticiones == Self.dias.count)
        #expect(avances.first.map { $0 == (0, Self.dias.count) } == true)
        #expect(avances.last.map { $0 == (Self.dias.count, Self.dias.count) } == true)
        // Uno por rango (más el inicial y el cierre), y sin retroceder.
        #expect(avances.count >= Self.dias.count + 1)
        #expect(zip(avances, avances.dropFirst()).allSatisfy { $0.0 <= $1.0 })
        #expect(avances.dropFirst().prefix(Self.dias.count).map(\.0) == Array(1...Self.dias.count))
    }

    @Test func progresoDeRegistros_esElReal() async throws {
        let fixture = try makeFixture(conTasas: true)
        var avances: [(Int, Int)] = []

        let plan = try await AccountCurrencyMigrationService.planHistoryInSteps(
            rows: fixture.rows, to: "USD", context: fixture.context, rowsPerStep: 2,
            progress: { avances.append(($0, $1)) })

        #expect(plan.count == 3)
        #expect(avances.map(\.0) == [0, 2, 3])
        #expect(avances.allSatisfy { $0.1 == 3 })
    }

    @Test func alTerminar_elResumenCuentaLoConvertido() async throws {
        let fixture = try makeFixture()
        let vm = makeViewModel(fixture)
        let pending = try pedirCambioAUSD(vm, fixture)
        let proveedor = CambioDeDivisa24Proveedor()

        let saved = await vm.confirmCurrencyConversion(
            pending, context: fixture.context, service: makeService(proveedor), isOnline: { true })

        #expect(saved)
        #expect(normalizeCurrencyCode(fixture.account.currencyCode) == "USD")
        #expect(vm.cambioDeDivisa?.fase == .terminada(.init(
            registros: Self.dias.count, aproximados: 0, planes: 0, borradores: 0)))
        #expect(vm.cambioDeDivisa?.diasDeTasas == Self.dias.count)
    }
}
