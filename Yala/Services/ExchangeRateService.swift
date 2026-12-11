//
//  ExchangeRateService.swift
//  Yala
//
//  Business logic for managing exchange rates.
//  Handles persistence, caching, and API coordination.
//

import Foundation
import Observation
import SwiftData

// MARK: - Exchange Rate Service Protocol

/// Protocol for exchange rate management, enabling dependency injection and testing.
protocol ExchangeRateServiceProtocol {
    func preloadHistoricalIfNeeded(context: ModelContext) async
    func updateTodayIfNeeded(context: ModelContext) async
    func forceUpdateToday(context: ModelContext) async
    func ensureRates(for dateRange: DateInterval, context: ModelContext) async
    func ensureRates(for dateRange: DateInterval, needing codes: Set<String>, context: ModelContext)
        async
    func forceRefreshRates(for dateRange: DateInterval, context: ModelContext) async
    func ensureRatesForExistingTransactions(context: ModelContext) async
    func getRate(for date: Date, context: ModelContext) -> ExchangeRate?
    func getMostRecentRate(onOrBefore date: Date, context: ModelContext) -> ExchangeRate?
    func getLatestRate(context: ModelContext) -> ExchangeRate?
    func getOldestRate(context: ModelContext) -> ExchangeRate?
    func getStoredDateRange(context: ModelContext) -> DateInterval?
}

// MARK: - Exchange Rate Service

/// Service responsible for managing exchange rate data.
/// Handles fetching from API and persisting to SwiftData.
/// Supports @Environment injection in SwiftUI views.
@Observable
@MainActor
final class ExchangeRateService: ExchangeRateServiceProtocol {

    // MARK: - Singleton (for backward compatibility)

    /// Shared instance for backward compatibility. Prefer @Environment injection in Views.
    static let shared = ExchangeRateService(provider: makeSharedProvider())

    /// El proveedor de siempre; en DEBUG, el lento de prueba si el XCUITest del cambio de divisa lo pide.
    private static func makeSharedProvider() -> ExchangeRateProviderProtocol {
        #if DEBUG
        if CambioDeDivisaTasasDePrueba.sePide { return CambioDeDivisaTasasDePrueba() }
        #endif
        return ExchangeRateAPIService()
    }

    // MARK: - Properties

    private let provider: ExchangeRateProviderProtocol
    private let baseCurrency = "USD"
    // All supported currencies - derived from CurrencyCode enum (single source of truth)
    private var supportedSymbols: [String] { CurrencyCode.allRawValues }

    /// Gregoriano y `en_US_POSIX`, como el de `CurrencyConverter` (ticket
    /// `exchange-rate-date-keys-follow-the-phone-calendar`): la clave de una fila no puede depender del calendario del
    /// iPhone.
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    // UserDefaults keys
    private let lastHistoricalLoadKey = "exchangeRate_lastHistoricalLoad"
    private let lastTodayUpdateKey = "exchangeRate_lastTodayUpdate"
    /// El día (clave UTC) de la última limpieza de este proceso (`cleanUpStoredRatesIfDue`). En memoria a propósito: si
    /// la app se reinicia, volver a mirar cuesta una lectura sin decodificar.
    private var lastCleanUpDayKey: String?
    /// Tope de días por petición al proveedor. **Lo impone la API, no nosotros**
    /// (`preloadHistoricalIfNeeded` ya troceaba mes a mes por este motivo), y hasta ahora
    /// `ensureRates` no lo respetaba porque en la práctica nunca pedía rangos largos: preguntaba por
    /// EXISTENCIA de fila, así que sobre un histórico ya descargado no pedía nada. Al pasar a
    /// preguntar por cobertura de divisa, un histórico entero sin una divisa pasa a ser el caso
    /// normal — y con él, la petición de varios años que el proveedor rechaza entera.
    private static let maxDaysPerRequest = 365

    // MARK: - Initialization

    /// Dónde se avisa de tasas nuevas. El default en producción; un test pasa el suyo para contar los avisos sin oír los
    /// de otros (`testing.md`, «Un test que afirma que algo SIGUE lleno no escucha `NotificationCenter.default`»).
    private let notificationCenter: NotificationCenter
    /// Qué se hace con el widget de inicio al guardar tasas: pedir la foto nueva (`WidgetDataCache.updateCache`, que
    /// funde las peticiones de una ventana en una). Un test lo sustituye para contar y no rehacer la foto de verdad.
    var widgetRefresh: (ModelContext) -> Void = { WidgetDataCache.updateCache(context: $0) }

    init(provider: ExchangeRateProviderProtocol, notificationCenter: NotificationCenter = .default) {
        self.provider = provider
        self.notificationCenter = notificationCenter
    }

    /// **El aviso de todo escritor de tasas, en un sitio** (lote L18, tickets `escritores-de-tasas-que-no-avisan` y
    /// `estadisticas-y-widget-no-se-enteran-de-tasas-nuevas`). El aviso repinta el Panel y Estadísticas y vacía la caché
    /// del TC actual; el widget de inicio no lo oye (vive en otro proceso y solo relee su foto), así que la foto se pide
    /// aquí. `fetchRates`, `ensureRates` y la reparación guardaban filas sin avisar, y con la app abierta las pantallas
    /// seguían con la tasa de antes y su «≈» hasta el siguiente guardado. Un escritor nuevo llama aquí.
    private func announceRatesPersisted(context: ModelContext) {
        notificationCenter.post(name: .yalaExchangeRatesUpdated, object: nil)
        widgetRefresh(context)
    }

    // MARK: - Public API

    /// Preloads historical exchange rates if needed (last 12 months).
    /// Should be called on first app launch or after data reset.
    func preloadHistoricalIfNeeded(context: ModelContext) async {
        // Check if we've already loaded historical data
        let lastLoad = UserDefaults.standard.object(forKey: lastHistoricalLoadKey) as? Date

        // Only reload if never loaded or more than 30 days ago
        if let lastLoad = lastLoad {
            let daysSinceLoad =
                Calendar.current.dateComponents([.day], from: lastLoad, to: Date.now).day ?? 0
            if daysSinceLoad < 30 {
                return
            }
        }

        // Check if we already have enough data
        let existingCount = countExistingRates(context: context)
        if existingCount > 300 {  // ~1 year of data
            UserDefaults.standard.set(Date.now, forKey: lastHistoricalLoadKey)
            return
        }

        // Get only required currencies (preferred + secondary + account currencies)
        let requiredCurrencies = Array(getRequiredCurrencies(context: context))

        // Load last 12 months in chunks to avoid API limits
        let calendar = Calendar.current
        let today = Date.now

        // Fetch in monthly chunks (exchangerate.host allows max 365 days per request)
        var persistedRows = 0
        for monthOffset in 0..<12 {
            // Card apsn · desde que el histórico corre fuera del arranque, el swap de persona puede cancelarlo a mitad.
            // Cancelado no se sigue pidiendo (cada petición fallaría en seco) ni se sella como cargado abajo.
            if Task.isCancelled { break }
            guard let chunkEnd = calendar.date(byAdding: .month, value: -monthOffset, to: today),
                let chunkStart = calendar.date(byAdding: .month, value: -1, to: chunkEnd)
            else {
                continue
            }

            do {
                persistedRows += try await fetchAndPersistRates(
                    from: chunkStart, to: chunkEnd, symbols: requiredCurrencies, context: context)
                // Small delay between requests to avoid rate limiting
                try? await Task.sleep(for: .seconds(0.5))
            } catch {
                #if DEBUG
                print(
                    "ExchangeRateService: Error loading historical chunk: \(error.localizedDescription)"
                )
                #endif
                // Continue with other chunks even if one fails
            }
        }

        guard !Task.isCancelled else { return }
        UserDefaults.standard.set(Date.now, forKey: lastHistoricalLoadKey)
        // Todo escritor de tasas avisa (`currency-fx.md`). Hasta la card apsn el histórico estaba en disco antes de que el
        // arranque asentara y nadie lo echaba de menos; ahora llega después, y sin el aviso el Panel seguía valorando las
        // fechas pasadas con los escalones de respaldo.
        if persistedRows > 0 {
            announceRatesPersisted(context: context)
        }
    }

    /// Updates today's exchange rate if not already fetched.
    /// Should be called on app launch and when opening Panel.
    ///
    /// **Preguntaba si la fila de hoy EXISTÍA, y ésa es la mitad del bucle que el usuario nota.** La
    /// fila de hoy es la que más transacciones marca provisionales —son las que acaba de apuntar—, y
    /// una fila de hoy parcial se quedaba parcial: existía, así que este método volvía en el acto sin
    /// pedir nada, y el reparador no tenía de dónde sacar la divisa que faltaba. Ahora la condición es
    /// la cobertura de lo que esta app usa de verdad (`getRequiredCurrencies`: preferida, secundarias
    /// del widget y las de las cuentas), no las 48 soportadas: exigir las 48 haría un refetch en cada
    /// arranque para siempre en cuanto el proveedor no sirviera una divisa exótica que nadie mira —el
    /// mismo bucle con otra ropa.
    func updateTodayIfNeeded(context: ModelContext) async {
        let todayKey = dateFormatter.string(from: Date.now)
        cleanUpStoredRatesIfDue(todayKey: todayKey, context: context)

        // Check if we already have today's rate, con las divisas que esta app necesita
        if rateCovers(getRequiredCurrencies(context: context), for: todayKey, context: context) {
            return
        }

        // Segundo freno, y sin él la cobertura sería un bucle: si alguna divisa requerida no viene
        // NUNCA en la respuesta del proveedor, la fila de hoy jamás cubre y esto pediría otra vez en
        // cada arranque y en cada apertura del formulario de transacción, para siempre. Con el freno,
        // el peor caso es UNA petición por día. La clave ya se escribía desde siempre; lo que no había
        // era quien la leyera.
        if let lastAttempt = UserDefaults.standard.object(forKey: lastTodayUpdateKey) as? Date,
            dateFormatter.string(from: lastAttempt) == todayKey
        {
            return
        }

        do {
            let result = try await provider.fetchLatest(
                base: baseCurrency, symbols: supportedSymbols)
            let persisted = try persistRate(
                dateKey: todayKey, rates: result.rates, timestamp: result.timestamp,
                context: context)
            UserDefaults.standard.set(Date.now, forKey: lastTodayUpdateKey)
            if persisted { announceRatesPersisted(context: context) }
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error updating today's rate: \(error.localizedDescription)")
            #endif
            // Don't throw - app should continue working with cached rates
        }
    }

    /// Forces update of today's exchange rate even if it already exists.
    /// Used after onboarding to ensure we have ALL 7 currencies, not just the ones
    /// that might have been fetched earlier with a partial set.
    func forceUpdateToday(context: ModelContext) async {
        let todayKey = dateFormatter.string(from: Date.now)

        do {
            let result = try await provider.fetchLatest(
                base: baseCurrency, symbols: supportedSymbols)
            let persisted = try persistRate(
                dateKey: todayKey, rates: result.rates, timestamp: result.timestamp,
                context: context)
            UserDefaults.standard.set(Date.now, forKey: lastTodayUpdateKey)
            if persisted { announceRatesPersisted(context: context) }
            #if DEBUG
            print("ExchangeRateService: Force updated today's rate with all \(supportedSymbols.count) currencies")
            #endif
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error force updating today's rate: \(error.localizedDescription)")
            #endif
        }
    }

    /// Forces a refresh of exchange rates for a date range.
    /// Only refetches dates that are missing OR don't have all currencies.
    /// Optimized to skip dates that already have complete data.
    func forceRefreshRates(for dateRange: DateInterval, context: ModelContext) async {
        let calendar = Calendar.current

        // Find dates that need refresh (missing or incomplete)
        var datesToRefresh: [Date] = []
        var currentDate = dateRange.start
        while currentDate <= dateRange.end {
            let dateKey = dateFormatter.string(from: currentDate)
            // Only add dates that don't have ALL currencies
            if !rateHasAllCurrencies(for: dateKey, context: context) {
                datesToRefresh.append(currentDate)
            }
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate.addingTimeInterval(86400)
        }

        guard !datesToRefresh.isEmpty else {
            #if DEBUG
            print("ExchangeRateService: All rates already have all currencies, skipping refresh")
            #endif
            return
        }

        #if DEBUG
        let totalDays = Int(dateRange.duration / 86400)
        print("ExchangeRateService: Refreshing \(datesToRefresh.count) of \(totalDays) days (skipped \(totalDays - datesToRefresh.count) complete)")
        #endif

        // Group into contiguous ranges for efficient fetching
        let ranges = groupIntoRanges(dates: datesToRefresh)

        var persistedRows = 0
        for range in ranges {
            do {
                persistedRows += try await fetchAndPersistRates(
                    from: range.start, to: range.end, context: context)
                // Small delay between requests
                try? await Task.sleep(for: .seconds(0.3))
            } catch {
                #if DEBUG
                print("ExchangeRateService: Error refreshing range \(range): \(error.localizedDescription)")
                #endif
            }
        }

        // La caché de últimas tasas del converter guarda, con cada tasa, el escalón del que salió.
        // Si este refresco trajo la fila de HOY —lo hace siempre que hoy estuviera incompleto, que
        // es su caso normal— y nadie invalida, el converter sigue sirviendo lo que sembró antes y
        // además lo sigue declarando aproximado hasta medianoche, con la fila buena ya en disco.
        // Los otros dos escritores de tasas ya postean esta señal; éste se quedó sin ella.
        if persistedRows > 0 { announceRatesPersisted(context: context) }

        #if DEBUG
        print("ExchangeRateService: Force refresh complete")
        #endif
    }

    /// Ensures exchange rates exist for a given date range.
    /// Used after CSV import to fetch historical rates for imported transactions.
    ///
    /// Sin decir qué divisas, se pide la cobertura de las que **esta app usa**
    /// (`getRequiredCurrencies`). Es lo que quieren los cuatro llamadores que no son el reparador —una
    /// transacción nueva, un import, un cambio de divisa preferida—, y deja de responder «no falta
    /// nada» ante una fila que existe pero no trae la divisa del caso.
    func ensureRates(for dateRange: DateInterval, context: ModelContext) async {
        await ensureRates(
            for: dateRange, needing: getRequiredCurrencies(context: context), context: context)
    }

    /// Las de la app **y además** `extra`.
    ///
    /// **Existe por el cambio de divisa preferida** (ticket `currency-change-asks-rates-for-the-old-currency`):
    /// `CurrencySettingsView` guarda la divisa nueva solo DESPUÉS de migrar, así que en el momento de pedir las tasas
    /// `getRequiredCurrencies` todavía lee la vieja y la de destino no entraba en la pregunta. Sin ella, una fila del
    /// día sin esa divisa daba «no falta nada» y la migración dejaba todo provisional hasta el arranque siguiente.
    /// Se suma a las de la app en vez de nombrar solo la nueva: las cuentas siguen necesitando las suyas.
    func ensureRates(for dateRange: DateInterval, alsoNeeding extra: Set<String>, context: ModelContext)
        async
    {
        await ensureRates(
            for: dateRange, needing: getRequiredCurrencies(context: context).union(extra),
            context: context)
    }

    /// Igual, pero para quien SÍ sabe qué divisas necesita.
    ///
    /// **Existe por el reparador de arranque, y es la salida que no tenía.** Las divisas de sus
    /// transacciones provisionales no tienen por qué estar en `getRequiredCurrencies`: una transacción
    /// en yenes de un viaje no deja ninguna cuenta en yenes detrás. Preguntando por lo que esa cola
    /// necesita de verdad, un refetch la cura; preguntando por lo genérico, se quedaría dando vueltas.
    func ensureRates(for dateRange: DateInterval, needing codes: Set<String>, context: ModelContext)
        async
    {
        let missingDates = findMissingDates(in: dateRange, needing: codes, context: context)
        await fetchRates(for: missingDates, context: context)
    }

    /// De las fechas dadas, las que **no** tienen cubiertas `codes`. No toca la red.
    ///
    /// **Es la versión por fechas SUELTAS, y para el reparador de arranque es la correcta.** Su cola
    /// son transacciones concretas, no un intervalo: pedir el rango `min…max` de una cola con un gasto
    /// de 2023 y otro de hoy son ~1.000 días, de los que solo interesan dos. Con el paso a cobertura
    /// por divisa eso dejó de ser teórico —si al proveedor le falta esa divisa, le falta todos los
    /// días del rango— y el barrido pasaba a refetchear el histórico entero en cada intento.
    ///
    /// De paso cierra un desajuste de fechas: recorrer el rango día a día parte de la hora de
    /// `min` y compara contra `max`, así que si las dos transacciones tienen hora distinta el último
    /// día podía no generarse nunca. Aquí cada fecha produce su clave directamente.
    func uncoveredDates(among dates: Set<Date>, needing codes: Set<String>, context: ModelContext)
        -> [Date]
    {
        guard let minDate = dates.min(), let maxDate = dates.max() else { return [] }
        let coverage = coverageByDateKey(
            in: DateInterval(start: minDate, end: maxDate), context: context)
        let keyed = dates.map { (key: dateFormatter.string(from: $0), date: $0) }
        let uncovered = Set(
            ExchangeRateCoverageLogic.uncoveredDateKeys(
                among: keyed.map(\.key), coverage: coverage, needing: codes))
        return keyed.filter { uncovered.contains($0.key) }.map(\.date).sorted()
    }

    /// Pide y persiste las tasas de esas fechas, agrupándolas en rangos contiguos.
    ///
    /// - Returns: `true` si **todas** las peticiones salieron bien. Distinguirlo importa: un fallo de
    ///   red es transitorio y merece reintento, mientras que «pedí y el proveedor no trae esa divisa»
    ///   es permanente. Quien decide si un barrido fue estéril necesita saber cuál de los dos fue, o
    ///   sella como imposible lo que solo estaba sin cobertura.
    ///
    /// **Avanza y se deja cancelar** (cuentas 2.4, cambio de divisa con progreso, ticket
    /// `account-currency-conversion-overlay-has-no-ceiling`). `progress` recibe, tras cada rango pedido, cuántos de los
    /// días pedidos ya pasaron por la red y cuántos son en total (días distintos, por su clave UTC), bien o mal. Con la
    /// tarea cancelada no se pide el rango siguiente y se devuelve `false`: «no se pidió todo» es lo mismo que una
    /// petición fallida para quien decide si se puede convertir. Lo ya guardado se queda: son tasas, no datos de nadie.
    @discardableResult
    func fetchRates(
        for dates: [Date],
        context: ModelContext,
        progress: ((_ doneDays: Int, _ totalDays: Int) -> Void)? = nil
    ) async -> Bool {
        guard !dates.isEmpty else { return true }

        let keys = Set(dates.map { dateFormatter.string(from: $0) })
        let totalDays = keys.count
        var doneKeys: Set<String> = []
        progress?(0, totalDays)

        var allSucceeded = true
        var persistedRows = 0
        defer { if persistedRows > 0 { announceRatesPersisted(context: context) } }
        for range in groupIntoRanges(dates: dates) {
            if Task.isCancelled {
                allSucceeded = false
                break
            }
            defer {
                let startKey = dateFormatter.string(from: range.start)
                let endKey = dateFormatter.string(from: range.end)
                doneKeys.formUnion(keys.filter { $0 >= startKey && $0 <= endKey })
                progress?(doneKeys.count, totalDays)
            }
            do {
                persistedRows += try await fetchAndPersistRates(
                    from: range.start, to: range.end, context: context)
            } catch {
                allSucceeded = false
                #if DEBUG
                print(
                    "ExchangeRateService: Error fetching range \(range): \(error.localizedDescription)"
                )
                #endif
                continue
            }
            // Pausa entre peticiones. Si la tarea se cancela durante la pausa, la vuelta siguiente lo ve y corta.
            do {
                try await Task.sleep(for: .seconds(0.3))
            } catch {
                #if DEBUG
                print("ExchangeRateService: fetchRates cancelada durante la pausa")
                #endif
            }
        }
        // Las claves de los extremos de un rango troceado pueden caer un día al lado de las pedidas: al terminar sin
        // cancelar, todo lo pedido pasó por la red y el avance se cierra.
        if !Task.isCancelled { progress?(totalDays, totalDays) }
        return allSucceeded
    }

    /// Ensures exchange rates exist for all dates that have transactions.
    /// Should be called after onboarding or when secondary currencies change,
    /// to guarantee historical data for existing transactions.
    func ensureRatesForExistingTransactions(context: ModelContext) async {
        // Fetch all transactions to get date range
        let descriptor = FetchDescriptor<TransactionItem>(
            sortBy: [SortDescriptor(\TransactionItem.date, order: .forward)]
        )

        do {
            let transactions = try context.fetch(descriptor)
            guard !transactions.isEmpty,
                  let firstDate = transactions.first?.date,
                  let lastDate = transactions.last?.date else {
                #if DEBUG
                print("ExchangeRateService: No transactions found, skipping historical rates")
                #endif
                return
            }

            let dateInterval = DateInterval(start: firstDate, end: lastDate)
            #if DEBUG
            print("ExchangeRateService: Ensuring rates for transaction range: \(firstDate) to \(lastDate)")
            #endif

            await ensureRates(for: dateInterval, context: context)
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error fetching transactions for rate sync: \(error)")
            #endif
        }
    }

    /// Gets the exchange rate for a specific date.
    /// Returns nil if not found (caller should use fallback logic).
    func getRate(for date: Date, context: ModelContext) -> ExchangeRate? {
        let dateKey = dateFormatter.string(from: date)
        return fetchExchangeRate(for: dateKey, context: context)
    }

    /// Gets the most recent exchange rate on or before the given date.
    /// Used as fallback when exact date rate is not available.
    func getMostRecentRate(onOrBefore date: Date, context: ModelContext) -> ExchangeRate? {
        let dateKey = dateFormatter.string(from: date)

        let descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey <= dateKey },
            sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .reverse)]
        )

        do {
            let results = try context.fetch(descriptor)
            return results.first
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error fetching fallback rate: \(error)")
            #endif
            return nil
        }
    }

    /// Gets the most recent exchange rate available (for UI display).
    func getLatestRate(context: ModelContext) -> ExchangeRate? {
        let descriptor = FetchDescriptor<ExchangeRate>(
            sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .reverse)]
        )

        do {
            var fetchDescriptor = descriptor
            fetchDescriptor.fetchLimit = 1
            let results = try context.fetch(fetchDescriptor)
            return results.first
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error fetching latest rate: \(error)")
            #endif
            return nil
        }
    }

    /// Gets the oldest exchange rate available (for determining data range).
    func getOldestRate(context: ModelContext) -> ExchangeRate? {
        let descriptor = FetchDescriptor<ExchangeRate>(
            sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .forward)]
        )

        do {
            var fetchDescriptor = descriptor
            fetchDescriptor.fetchLimit = 1
            let results = try context.fetch(fetchDescriptor)
            return results.first
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error fetching oldest rate: \(error)")
            #endif
            return nil
        }
    }

    /// Gets the actual date range of stored exchange rates.
    /// Returns nil if no rates are stored.
    func getStoredDateRange(context: ModelContext) -> DateInterval? {
        guard let oldest = getOldestRate(context: context),
              let latest = getLatestRate(context: context) else {
            return nil
        }

        // Parse dateKey to Date
        let oldestDate = dateFormatter.date(from: oldest.dateKey) ?? Date.now
        let latestDate = dateFormatter.date(from: latest.dateKey) ?? Date.now

        return DateInterval(start: oldestDate, end: latestDate)
    }

    // MARK: - Private Helpers

    /// - Returns: cuántas filas guardó. Cero con la respuesta vacía o con el import sin asentar (el gate de
    ///   `persistRate`): ahí no hay nada que avisar.
    @discardableResult
    private func fetchAndPersistRates(
        from startDate: Date, to endDate: Date, symbols: [String]? = nil, context: ModelContext
    ) async throws -> Int {
        // Use provided symbols or default to all supported currencies
        let symbolsToFetch = symbols ?? supportedSymbols

        let rates = try await provider.fetchTimeseries(
            base: baseCurrency,
            symbols: symbolsToFetch,
            startDate: startDate,
            endDate: endDate
        )

        var persisted = 0
        for (dateKey, dayRates) in rates {
            if try persistRate(dateKey: dateKey, rates: dayRates, context: context) { persisted += 1 }
        }
        return persisted
    }

    /// - Returns: `false` si el gate de quiescencia la difirió sin escribir nada.
    @discardableResult
    private func persistRate(
        dateKey: String, rates: [String: Double], timestamp: Date? = nil, context: ModelContext
    ) throws -> Bool {
        // Gate de quiescencia: `ExchangeRate` vive en el store personal (CloudKit private) → su `save()`
        // durante el import del restore dispararía el `_assertionFailure`. Diferir (cache best-effort:
        // se re-cachea tras la quiescencia). Guard antes de fetch/insert para no dejar inserts pendientes.
        guard iCloudSyncService.shared.isImportQuiescent else {
            SaveBreadcrumb.deferred("ExchangeRateService.persistRate", "import not quiescent")
            return false
        }
        // Check if rate already exists for this date
        if let existing = fetchExchangeRate(for: dateKey, context: context) {
            // FUSIÓN, no reemplazo (`fx-partial-rate-rows-silent-1to1`). `existing.rates = data`
            // descartaba todo lo que la fila ya tenía y el `rates` entrante no traía, y el mismo
            // ARRANQUE hacía las dos escrituras en el orden que peor le sienta: `updateTodayIfNeeded`
            // guarda hoy con las 54 divisas, y acto seguido `preloadHistoricalIfNeeded` —cuyo primer
            // chunk INCLUYE hoy— la repisa con las 2-4 de `getRequiredCurrencies`. El trabajo bueno se
            // perdía solo, todos los días, sin que nadie tocara nada.
            existing.rates = try JSONEncoder().encode(
                ExchangeRateMergeLogic.merged(existing: existing.decodedRates(), incoming: rates)
            )
            existing.timestamp = ExchangeRateMergeLogic.mergedTimestamp(
                existing: existing.timestamp, incoming: timestamp
            )
        } else {
            // Create new rate
            let newRate = try ExchangeRate(
                dateKey: dateKey,
                base: baseCurrency,
                ratesDictionary: rates,
                timestamp: timestamp
            )
            // Modo Nube I2: born-cloud identity capture (gateado DARK; no-op en producción hoy).
            SyncIdentityService.captureIfEnabled(newRate)
            context.insert(newRate)
        }

        SaveBreadcrumb.willSave("ExchangeRateService.persistRate")
        try context.save()
        SaveBreadcrumb.didSave("ExchangeRateService.persistRate")
        return true
    }

    /// Las filas guardadas para ese día. Casi siempre una; varias cuando el día llegó de más de un dispositivo.
    private func fetchDayCopies(for dateKey: String, context: ModelContext) -> [ExchangeRate] {
        let descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey == dateKey }
        )

        do {
            return try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error fetching rate: \(error)")
            #endif
            return []
        }
    }

    /// La fila de un día. Con varias copias, la que se aplica la última según `ExchangeRateDuplicateLogic` (antes,
    /// `results.first` sin orden: cada lectura podía devolver otra, ticket
    /// `duplicate-exchange-rate-rows-pick-an-arbitrary-rate`).
    private func fetchExchangeRate(for dateKey: String, context: ModelContext) -> ExchangeRate? {
        let copies = fetchDayCopies(for: dateKey, context: context)
        return ExchangeRateDuplicateLogic.newestIndex(copies.map(Self.dayRow)).map { copies[$0] }
    }

    /// Las tasas servibles de un día con sus copias fundidas, la misma regla con la que convierte `CurrencyConverter`.
    private func fetchDayRates(for dateKey: String, context: ModelContext) -> [String: Double]? {
        let copies = fetchDayCopies(for: dateKey, context: context)
        guard !copies.isEmpty else { return nil }
        return ExchangeRateDuplicateLogic.mergedDayRates(copies.map(Self.dayRow))
    }

    private static func dayRow(_ row: ExchangeRate) -> ExchangeRateDuplicateLogic.DayRow {
        .init(syncID: row.syncID?.uuidString.lowercased(), timestamp: row.timestamp, rates: row.decodedRates())
    }

    /// ¿La fila de esa fecha trae las divisas pedidas, con una tasa servible?
    ///
    /// **Sustituye a `rateExists`, que preguntaba solo si la fila existía.** Ésa era la pregunta que
    /// dejaba al reparador de arranque sin salida: sobre una fila parcial respondía «no falta nada»,
    /// `ensureRates` volvía en el acto, la conversión degradaba y la transacción se re-marcaba
    /// provisional en cada arranque, para siempre. La pregunta vieja ya no es expresable —igual que
    /// `CurrencyConverter.hasExactRate(for:needing:)` dejó de serlo por el mismo motivo.
    private func rateCovers(_ codes: Set<String>, for dateKey: String, context: ModelContext) -> Bool
    {
        guard let rates = fetchDayRates(for: dateKey, context: context) else { return false }
        return ExchangeRateCoverageLogic.covers(rates, needing: codes)
    }

    /// Checks if a stored rate has ALL supported currencies.
    /// Returns false if any currency from CurrencyCode.allRawValues is missing.
    ///
    /// Ahora una tasa presente pero inservible (un `0` guardado) cuenta como ausente, igual que para
    /// `CurrencyConverter`: la fila con ceros se vuelve a pedir en vez de darse por completa.
    private func rateHasAllCurrencies(for dateKey: String, context: ModelContext) -> Bool {
        rateCovers(Set(CurrencyCode.allRawValues), for: dateKey, context: context)
    }

    // MARK: - Limpieza de tasas guardadas

    /// Una vez por día y proceso: funde las copias repetidas de un día y descarta las filas con una clave imposible.
    ///
    /// - **Copias repetidas** (ticket `duplicate-exchange-rate-rows-pick-an-arbitrary-rate`): el pull de la nube trae la
    ///   fila de cada día de CADA dispositivo, cada una con su `syncID`, y nadie las fundía (medido en staging: 1133
    ///   filas para 738 días). Se funden con `ExchangeRateDuplicateLogic.fusions`, la misma regla de «Activar la nube»:
    ///   sobrevive el menor `syncID`, así que otro dispositivo que limpie a la vez elige la misma fila. Un día con
    ///   alguna copia sin `syncID` no se toca —sin identidad no hay superviviente estable entre dispositivos—; para
    ///   leerlo basta la fusión de la lectura.
    /// - **Claves imposibles** (ticket `exchange-rate-date-keys-follow-the-phone-calendar`): las que guardó un iPhone en
    ///   otro calendario antes del arreglo (`2569-…`, `0008-…`). Se borran; ver
    ///   `ExchangeRateDuplicateLogic.isImplausibleDateKey`.
    ///
    /// Solo con el import asentado (el gate de `persistRate`) y con el store en un estado en que escribir es normal:
    /// `.icloud`, o la nube con el motor en marcha (`CloudSyncRuntime.canRunDomain`). Con una ida o una vuelta en vuelo
    /// no se toca: borrar en medio de esas fases no lo ha medido nadie.
    func cleanUpStoredRatesIfDue(todayKey: String, context: ModelContext) {
        guard lastCleanUpDayKey != todayKey else { return }
        guard iCloudSyncService.shared.isImportQuiescent else { return }
        guard CloudSyncFlags.storageMode == .icloud || CloudSyncRuntime.canRunDomain() else { return }
        lastCleanUpDayKey = todayKey
        let currentYear = Calendar(identifier: .gregorian).component(.year, from: Date.now)
        do {
            let changed = try cleanUpStoredRates(currentYear: currentYear, context: context)
            if changed > 0 {
                announceRatesPersisted(context: context)
            }
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error cleaning up stored rates: \(error)")
            #endif
        }
    }

    /// El cuerpo de la limpieza, sin gates: devuelve cuántas filas borró. Sin `rollback` si el guardado lanza (el
    /// contexto es compartido; precedente de `MigrationSnapshotUploader.fuseDuplicateExchangeRates`).
    @discardableResult
    func cleanUpStoredRates(currentYear: Int, context: ModelContext) throws -> Int {
        let all = try context.fetch(FetchDescriptor<ExchangeRate>())
        var removed = 0
        var kept: [ExchangeRate] = []
        for row in all {
            if ExchangeRateDuplicateLogic.isImplausibleDateKey(row.dateKey, currentYear: currentYear) {
                context.delete(row)
                removed += 1
            } else {
                kept.append(row)
            }
        }

        // Solo se decodifica lo que tiene copias: el caso normal es una fila por día. Y solo los días en que TODAS las
        // copias traen identidad: con una copia sin `syncID` en medio, fundir las demás cambiaría el orden en que la
        // lectura aplica las copias, y el día se leería distinto después de limpiar.
        let repeatedDays = Dictionary(grouping: kept) { "\($0.dateKey)|\($0.base)" }.values
            .filter { $0.count > 1 && $0.allSatisfy { $0.syncID != nil } }
        var models: [ExchangeRate] = []
        var rows: [ExchangeRateDuplicateLogic.Row] = []
        for copy in repeatedDays.joined() {
            guard let sid = copy.syncID else { continue }
            // Sin las tasas inservibles, como en la lectura (`mergedDayRates`): fundir un 0 nuevo encima de una tasa
            // buena la perdería para siempre, y leer el día antes y después de limpiar daría distinto.
            rows.append(.init(id: models.count, dateKey: copy.dateKey, base: copy.base,
                              syncID: sid.uuidString.lowercased(), timestamp: copy.timestamp,
                              rates: copy.decodedRates().filter { CurrencyConverter.isUsableRate($0.value) }))
            models.append(copy)
        }
        for fusion in ExchangeRateDuplicateLogic.fusions(rows) {
            let survivor = models[fusion.survivorID]
            let mergedRates = try JSONEncoder().encode(fusion.mergedRates)
            if survivor.decodedRates() != fusion.mergedRates { survivor.rates = mergedRates }
            if survivor.timestamp != fusion.mergedTimestamp { survivor.timestamp = fusion.mergedTimestamp }
            for loser in fusion.loserIDs {
                context.delete(models[loser])
                removed += 1
            }
        }

        guard context.hasChanges else { return removed }
        SaveBreadcrumb.willSave("ExchangeRateService.cleanUpStoredRates")
        try context.save()
        SaveBreadcrumb.didSave("ExchangeRateService.cleanUpStoredRates")
        return removed
    }

    private func countExistingRates(context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<ExchangeRate>()
        do {
            return try context.fetchCount(descriptor)
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error counting rates: \(error)")
            #endif
            return 0
        }
    }

    /// Qué días del rango hay que volver a pedir para cubrir `codes`.
    ///
    /// **Dos arreglos, y el segundo es el coste de arranque medido en el ticket.** (1) La condición era
    /// la existencia de la fila, no su cobertura. (2) Preguntaba con un `context.fetch` **por día**:
    /// tres años de histórico son ~1.100 fetches en cada arranque aunque no falte ni una fila, y esto
    /// va `await`-eado en el camino crítico del bootstrap. Un solo fetch del rango entero responde lo
    /// mismo; el recorrido día a día ya no toca disco.
    private func findMissingDates(
        in range: DateInterval, needing codes: Set<String>, context: ModelContext
    ) -> [Date] {
        let calendar = Calendar.current

        // Los días del rango, y su clave, en un solo recorrido.
        var datesByKey: [(key: String, date: Date)] = []
        var currentDate = range.start
        while currentDate <= range.end {
            datesByKey.append((dateFormatter.string(from: currentDate), currentDate))
            currentDate =
                calendar.date(byAdding: .day, value: 1, to: currentDate)
                ?? currentDate.addingTimeInterval(86400)
        }

        let coverage = coverageByDateKey(in: range, context: context)
        let uncovered = Set(
            ExchangeRateCoverageLogic.uncoveredDateKeys(
                among: datesByKey.map(\.key), coverage: coverage, needing: codes))

        return datesByKey.filter { uncovered.contains($0.key) }.map(\.date)
    }

    /// `dateKey → divisas servibles`, para todo el rango, en **un** fetch.
    ///
    /// El predicado compara claves `yyyy-MM-dd`, cuyo orden lexicográfico es el cronológico (mismo
    /// truco que `fetchMostRecentRate`). Si el fetch falla se devuelve vacío y todo el rango cuenta
    /// como faltante, que es lo que hacía la versión anterior ante un fetch fallido.
    private func coverageByDateKey(in range: DateInterval, context: ModelContext) -> [String:
        Set<String>]
    {
        let startKey = dateFormatter.string(from: range.start)
        let endKey = dateFormatter.string(from: range.end)
        let descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey >= startKey && $0.dateKey <= endKey }
        )

        do {
            let rows = try context.fetch(descriptor)
            var coverage: [String: Set<String>] = [:]
            coverage.reserveCapacity(rows.count)
            // Con varias copias de un día cuenta lo que traen entre todas (antes, la última que se recorría).
            for (dateKey, copies) in Dictionary(grouping: rows, by: \.dateKey) {
                coverage[dateKey] = ExchangeRateCoverageLogic.usableCurrencies(
                    in: ExchangeRateDuplicateLogic.mergedDayRates(copies.map(Self.dayRow)))
            }
            return coverage
        } catch {
            #if DEBUG
            print("ExchangeRateService: Error fetching rate coverage: \(error)")
            #endif
            return [:]
        }
    }

    /// Agrupa fechas sueltas en rangos contiguos **y trocea cada uno al tope del proveedor**.
    ///
    /// El troceo va aquí, y no en cada llamador, porque es la única función por la que pasan los tres
    /// caminos que piden tasas (`ensureRates`, `fetchRates`, `forceRefreshRates`). Ponerlo en uno solo
    /// habría dejado a los otros dos emitiendo la petición que la API rechaza — que es la forma exacta
    /// del bug que este ticket arregla: la misma pregunta contestada de dos maneras distintas.
    private func groupIntoRanges(dates: [Date]) -> [DateInterval] {
        chunked(contiguousRanges(dates: dates))
    }

    /// Parte cualquier rango más largo que `maxDaysPerRequest` en trozos que la API sí acepta.
    private func chunked(_ ranges: [DateInterval]) -> [DateInterval] {
        let calendar = Calendar.current
        var result: [DateInterval] = []

        for range in ranges {
            var chunkStart = range.start
            while chunkStart <= range.end {
                let tentativeEnd =
                    calendar.date(
                        byAdding: .day, value: Self.maxDaysPerRequest - 1, to: chunkStart)
                    ?? range.end
                let chunkEnd = min(tentativeEnd, range.end)
                result.append(DateInterval(start: chunkStart, end: chunkEnd))
                guard let next = calendar.date(byAdding: .day, value: 1, to: chunkEnd),
                    next > chunkStart  // sin avance no hay troceo posible: corta en vez de girar
                else { break }
                chunkStart = next
            }
        }
        return result
    }

    private func contiguousRanges(dates: [Date]) -> [DateInterval] {
        guard !dates.isEmpty else { return [] }

        let sortedDates = dates.sorted()
        var ranges: [DateInterval] = []
        var rangeStart = sortedDates[0]
        var rangeEnd = sortedDates[0]

        for date in sortedDates.dropFirst() {
            let daysDiff =
                Calendar.current.dateComponents([.day], from: rangeEnd, to: date).day ?? 0

            if daysDiff <= 1 {
                // Contiguous date, extend range
                rangeEnd = date
            } else {
                // Gap found, save current range and start new one
                ranges.append(DateInterval(start: rangeStart, end: rangeEnd))
                rangeStart = date
                rangeEnd = date
            }
        }

        // Don't forget the last range
        ranges.append(DateInterval(start: rangeStart, end: rangeEnd))

        return ranges
    }

    /// Returns the set of currency codes that need historical exchange rate data.
    /// Includes: preferred currency, secondary currencies, and currencies of existing accounts.
    private func getRequiredCurrencies(context: ModelContext) -> Set<String> {
        var required: Set<String> = []

        // 1. Preferred currency (always needed)
        let preferredCode = CurrencyDefaults.currentPreferred
        required.insert(preferredCode)

        // 2. Secondary currencies (for ExchangeRateWidget)
        if let secondaryRaw = UserDefaults.standard.string(forKey: "secondaryCurrencies"),
           !secondaryRaw.isEmpty
        {
            let secondary = secondaryRaw.split(separator: ",").map { String($0) }
            required.formUnion(secondary)
        }

        // 3. Currencies of existing accounts (for transaction conversions)
        let accountsDesc = FetchDescriptor<Account>()
        do {
            let accounts = try context.fetch(accountsDesc)
            let accountCurrencies = Set(accounts.map { $0.currencyCode })
            required.formUnion(accountCurrencies)
        } catch {
            #if DEBUG
                print("ExchangeRateService: Error fetching accounts for required currencies: \(error)")
            #endif
        }

        return required
    }
}
