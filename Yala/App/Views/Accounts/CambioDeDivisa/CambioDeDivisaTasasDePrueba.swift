//
//  CambioDeDivisaTasasDePrueba.swift
//  Yala
//
//  Cuentas 2.4 · cambio de divisa con progreso. Proveedor de tasas para el XCUITest: en el simulador el proveedor real
//  no contesta (cae por AppAttest), así que sin esto la conversión no pasaría nunca del primer paso y no habría progreso
//  ni «Cancelar» que probar. Con `-uitest-cambio-divisa-tasas-lentas` contesta cada petición con unas tasas fijas tras
//  una espera, para que la pantalla tenga tiempo de enseñar el avance y la prueba de tocar «Cancelar» a mitad.
//
//  Solo en DEBUG, y solo con el argumento: sin él, `ExchangeRateService.shared` usa el proveedor de siempre.
//

#if DEBUG
import Foundation

final class CambioDeDivisaTasasDePrueba: ExchangeRateProviderProtocol {

    static let argumento = "-uitest-cambio-divisa-tasas-lentas"

    static var sePide: Bool { ProcessInfo.processInfo.arguments.contains(argumento) }

    /// Espera por petición. Con la semilla del XCUITest son varias peticiones: da para ver el avance y cancelar.
    private let espera: Duration

    /// Unidades por dólar. Valores redondos: lo que se mide es el avance, no la cifra.
    private let tasas: [String: Double] = [
        "USD": 1.0, "PEN": 3.75, "EUR": 0.92, "JPY": 150.0, "MXN": 18.0, "ARS": 1_000.0, "CLP": 950.0,
        "COP": 4_000.0, "BRL": 5.0, "GBP": 0.79,
    ]

    private static let formatoDia: DateFormatter = {
        let formato = DateFormatter()
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.calendar = Calendar(identifier: .gregorian)
        formato.dateFormat = "yyyy-MM-dd"
        formato.timeZone = TimeZone(identifier: "UTC")
        return formato
    }()

    init(espera: Duration = .milliseconds(2_000)) {
        self.espera = espera
    }

    func fetchLatest(base: String, symbols: [String]) async throws -> LiveRateResult {
        LiveRateResult(rates: tasas, timestamp: .now)
    }

    func fetchTimeseries(
        base: String, symbols: [String], startDate: Date, endDate: Date
    ) async throws -> [String: [String: Double]] {
        try await Task.sleep(for: espera)
        var dias: [String: [String: Double]] = [:]
        var dia = startDate
        while dia <= endDate {
            dias[Self.formatoDia.string(from: dia)] = tasas
            dia = dia.addingTimeInterval(86_400)
        }
        dias[Self.formatoDia.string(from: endDate)] = tasas
        return dias
    }
}
#endif
