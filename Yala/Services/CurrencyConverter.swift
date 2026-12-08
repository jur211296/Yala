//
//  CurrencyConverter.swift
//  Yala
//
//  Central converter for all currency conversions in the app.
//  Uses stored exchange rates from ExchangeRateService.
//

import CoreData
import Foundation
import Observation
import SwiftData
import os.lock

// MARK: - Notification

extension Notification.Name {
    /// Posted by ExchangeRateService after persisting fresh today's exchange rates.
    /// Subscribers should invalidate any cached "latest rate" data and reload UI.
    nonisolated static let yalaExchangeRatesUpdated = Notification.Name("yalaExchangeRatesUpdated")
}

// MARK: - Rate Quality

/// De dónde salió la tasa con la que se convirtió un monto.
///
/// **No es un `Bool` ni un opcional a propósito.** `getRatesForDate` ya degradaba en tres escalones
/// —fila del día, fila anterior, tabla estática— pero los colapsaba todos en un `[String: Double]`
/// indistinguible, y por eso el cuarto estado («la fila existe pero no trae esta divisa») podía
/// devolver el monto crudo sin que nadie se enterara. Quien PERSISTE necesita saber cuál de los
/// cuatro fue: solo el primero puede sellarse como definitivo.
enum RateQuality: Equatable {
    /// La fila de esa fecha traía las divisas pedidas.
    case exact
    /// Faltaba alguna y se completó con la fila real más reciente anterior. Aproximado pero del orden
    /// correcto; se marca provisional para que el reparador vuelva cuando lleguen las tasas del día.
    case carriedForward(fromDateKey: String)
    /// Hubo que recurrir a la tabla estática de `CurrencyCode`. Siempre da número y nunca envejece
    /// sola: es la señal más fuerte de que esa fecha necesita un refetch.
    case staticFallback

    /// Si esto es `false`, quien escriba el monto debe marcarlo `isExchangeRateProvisional`.
    var isExact: Bool { self == .exact }

    /// Cuánto se degradó, para poder quedarse con la peor de dos. Una conversión toca DOS divisas y
    /// vale lo que valga la peor de las dos: decir `.exact` porque una de ellas lo era es
    /// exactamente el tipo de verdad a medias que este enum existe para impedir.
    var severity: Int {
        switch self {
        case .exact: return 0
        case .carriedForward: return 1
        case .staticFallback: return 2
        }
    }

    static func worse(_ lhs: RateQuality, _ rhs: RateQuality) -> RateQuality {
        lhs.severity >= rhs.severity ? lhs : rhs
    }
}

// MARK: - Currency Converting Protocol

/// Protocol for currency conversion without ModelContext dependency.
/// Enables dependency injection and testing of calculators/helpers.
///
/// **Las variantes `…Checked` NO tienen implementación por defecto en una extensión, y es
/// deliberado.** Un default que devolviera `.exact` haría que cualquier conformer nuevo declarase
/// tasas perfectas por omisión — exactamente la forma del bug que este protocolo existe para cerrar
/// (`hasExactRate` respondía por que la FILA existiera, y sus cinco llamadores leían eso como «tengo
/// la tasa»). Añadir un conformer obliga a decidir qué calidad declara.
protocol CurrencyConverting {
    func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal
    func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal

    /// `convert` + de dónde salió la tasa. Quien PINTA un total lo usa para decidir si el número
    /// lleva la marca de aproximado.
    func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
        -> (amount: Decimal, quality: RateQuality)

    /// `convertWithLatestRate` + de dónde salió la tasa.
    func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
        -> (amount: Decimal, quality: RateQuality)

    /// Las tasas de VARIAS fechas a la vez: para cada fecha y cada divisa de `codes`, cuánto vale una unidad en
    /// `to` y de dónde salió la tasa. Da lo mismo que `convertChecked(1, from: code, to: to, on: fecha)` fecha a
    /// fecha (`CurrencyConverterDailyFactorsTests` lo compara); existe porque una curva de saldo valora cada día
    /// a su tipo de cambio y pedirlas una a una cuesta una consulta por día
    /// (`panel-balance-chart-contradicts-its-own-figure`).
    func rateFactors(for codes: Set<String>, to: String, on dates: [Date]) -> [Date: [String: RateFactor]]
}

/// Cuánto vale una unidad de una divisa en otra en una fecha, y de dónde salió la tasa. La conversión es lineal,
/// así que `importe × factor` es la conversión del importe.
struct RateFactor: Equatable {
    let factor: Decimal
    let quality: RateQuality
}

extension CurrencyConverting {
    /// Por defecto, fecha a fecha con `convertChecked`: la calidad es la que declara cada conformer, no una
    /// inventada aquí (ver la nota del protocolo sobre las variantes `…Checked`).
    func rateFactors(for codes: Set<String>, to: String, on dates: [Date]) -> [Date: [String: RateFactor]] {
        var out: [Date: [String: RateFactor]] = [:]
        for date in dates {
            var byCode: [String: RateFactor] = [:]
            for code in codes {
                let converted = convertChecked(1, from: code, to: to, on: date)
                byCode[code] = RateFactor(factor: converted.amount, quality: converted.quality)
            }
            out[date] = byCode
        }
        return out
    }
}

// MARK: - Currency Converter

/// Central currency converter that uses stored exchange rates.
/// All conversions in the app should go through this class.
/// Supports @Environment injection in SwiftUI views.
@MainActor
@Observable
final class CurrencyConverter: CurrencyConverting {

    // MARK: - Singleton (for backward compatibility)

    /// Shared instance for backward compatibility. Prefer @Environment injection in Views.
    /// `nonisolated`: lets nonisolated pure-logic calculators/helpers reference it as a default
    /// argument (`converter: CurrencyConverting = CurrencyConverter.shared`). The conversion path
    /// is already engineered for cross-actor reads (lock-protected rates cache).
    nonisolated static let shared = CurrencyConverter()

    /// `nonisolated` initializer so the `nonisolated` `shared` singleton can be constructed off
    /// any actor. Every stored property has a default (or is optional → nil) and none require the
    /// main actor, so an empty nonisolated init is sound.
    ///
    /// `notificationCenter` existe para los tests y en producción es siempre `.default`. Un test que mire si la caché o
    /// la memoria SIGUEN llenas le da un centro propio: en el proceso de los tests Core Data postea
    /// `.NSPersistentStoreRemoteChange` en otro hilo, con retraso, tras cada `save()` —también el del propio fixture—, y
    /// ese eco caía entre el llenado y la comprobación (65 rescates del CI en dos semanas; ticket
    /// `verificacion-p1-divisas-inestables`). Lo que prueba el cableado con el centro real va en
    /// `CurrencyConverterLatestRateArrivalTests` (sección «Cableado»).
    nonisolated init(notificationCenter: NotificationCenter = .default) {
        // Ver `rowMemoClock`: todo lo que pueda haber escrito una fila de tasas retira lo leído. Los observadores capturan
        // solo el candado (`Sendable`), no `self`.
        let clock = OSAllocatedUnfairLock<RowMemoClock>(initialState: RowMemoClock())
        rowMemoClock = clock
        // La caché de la tasa de hoy se retira con los MISMOS avisos (card «La tasa de hoy que llega por iCloud o por la
        // nube no se usa hasta medianoche»): la fila de hoy también la escriben el espejo de iCloud y el pull del Modo
        // Nube, que no postean `.yalaExchangeRatesUpdated`. Ver `latestRatesCache`.
        let latest = OSAllocatedUnfairLock<CachedRates?>(initialState: nil)
        latestRatesCache = latest
        let drop: @Sendable (Notification) -> Void = { _ in
            clock.withLock { $0.bump() }
            latest.withLock { $0 = nil }
        }
        let center = notificationCenter
        rowMemoNotificationCenter = notificationCenter
        rowMemoObservers = [
            center.addObserver(forName: .yalaExchangeRatesUpdated, object: nil, queue: nil, using: drop),
            center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: nil, using: drop),
            center.addObserver(forName: ModelContext.didSave, object: nil, queue: nil, using: drop),
        ]
    }

    deinit {
        for observer in rowMemoObservers { rowMemoNotificationCenter.removeObserver(observer) }
    }

    // MARK: - Properties

    @ObservationIgnored private var modelContext: ModelContext?
    private let baseCurrency = "USD"

    /// Thread-safe cache of latest exchange rates (TC actual). Read on every
    /// `convertWithLatestRate` to avoid hitting SwiftData per call. Se retira al cambiar de día (sin eso, una sesión que
    /// cruza medianoche seguiría usando los rates del día anterior aunque `Date.now` ya apunte a uno nuevo) y con los tres
    /// avisos que retiran la memoria de filas (`init`): `.yalaExchangeRatesUpdated`, `ModelContext.didSave` de cualquier
    /// contexto y `.NSPersistentStoreRemoteChange`.
    ///
    /// **Por qué no basta el aviso de tasas** (card «La tasa de hoy que llega por iCloud o por la nube no se usa hasta
    /// medianoche», 2026-11-06): la fila de hoy también llega por el espejo de iCloud (otro teléfono la bajó primero) y por
    /// el pull del Modo Nube, y ninguno lo postea. Las divisas que la caché ya había resuelto —con la fila vieja, con un
    /// escalón anterior o con la tabla estática, marcadas aproximadas— se quedaban así hasta medianoche con la fila buena ya
    /// en disco: «una fuente peor tapa una mejor» (`currency-fx.md`).
    ///
    /// **El coste, y por qué se acepta**: la caché existe porque `LiveBalanceCalculator` convierte M veces por render, y eso
    /// se conserva: dentro de una pasada de cálculo no se guarda. Lo que cuesta retirarla es UNA lectura de la fila de hoy
    /// en la siguiente conversión tras cada guardado o cambio del store, más volver a resolver las divisas que la fila de
    /// hoy no trae (una consulta por divisa, que también se funde). Es el mismo precio que ya paga la memoria de filas, con
    /// la misma frecuencia; no se filtra por entidad por la razón medida allí (Core Data postea el cambio del store también
    /// en los guardados propios, y el import del espejo no dice qué tocó).
    @ObservationIgnored
    private let latestRatesCache: OSAllocatedUnfairLock<CachedRates?>

    private struct CachedRates {
        var rates: [String: Double]
        let dayKey: String  // dateKey (yyyy-MM-dd UTC) usado para la lectura

        /// De qué escalón salió **cada** tasa, no el conjunto.
        ///
        /// **Guardar una sola calidad para toda la caché no servía, y el motivo se midió.** La
        /// primera versión la llenaba con `resolveRates(needing: [])`, que sin fila de hoy devuelve
        /// la tabla estática **entera**; como esa tabla cubre todas las divisas, la comprobación de
        /// cobertura daba siempre positiva y el escalón de la fila real anterior **no se alcanzaba
        /// nunca** por esta ruta. Medido el 2026-09-06 con una fila completa de ayer y ninguna de
        /// hoy: `convertWithLatestRate` devolvía 24,79 (tabla estática) mientras `convert(on:)`
        /// devolvía 40 (la fila de ayer) — dos APIs, el mismo instante, la que más pinta eligiendo
        /// la peor fuente. Con el origen por divisa la caché solo afirma lo que sabe.
        var origins: [String: RateQuality]
    }

    /// Las filas de tasas ya leídas en ESTA pasada de cálculo, por fecha (card «Convertir importes de otra fecha hace un
    /// fetch de tasas por llamada»).
    ///
    /// **Por qué existe.** `resolveRates` leía la fila del día —y, si le faltaba una divisa, hasta 30 anteriores— con un
    /// `FetchDescriptor` y un decode JSON en CADA conversión. Lo pagan los importes que se reconvierten desde el nativo
    /// (`CashFlowCalculator.resolvedAmount`, segunda rama), y en un arranque eran ~170 ms (Time Profiler, 2026-10-30).
    ///
    /// **Por qué dura una pasada y no hasta la notificación.** La fila del día no la escribe solo `ExchangeRateService`
    /// (que postea `.yalaExchangeRatesUpdated`): también llega por el espejo de iCloud y por el pull del Modo Nube, que no
    /// la postean. Una caché que viviera hasta la notificación TAPARÍA una fila mejor recién llegada con lo que leyó antes
    /// —«una fuente peor tapa una mejor», `currency-fx.md`—. Así que se retira cuando el hilo principal pasa a otro trabajo
    /// (una `Task` encolada al llenarla), y antes si algo pudo escribir una fila: la notificación, CUALQUIER guardado de
    /// cualquier contexto, un cambio del store o un contexto distinto. Lo que la sostiene son esas retiradas; la de la
    /// vuelta es el cinturón para un escritor que no avise. Con todo eso el peor caso es el de antes: volver a leer.
    ///
    /// **No se filtra por entidad, y se midió por qué** (2026-11-04): Core Data postea `.NSPersistentStoreRemoteChange`
    /// también en los guardados PROPIOS, no solo en los imports del espejo, así que cualquier guardado retira la memoria
    /// aunque no toque tasas. Un filtro por `ExchangeRate` en `ModelContext.didSave` no ahorraba nada, y se quitó. No
    /// cuesta: dentro de una pasada de cálculo no se guarda. El aviso de guardado se queda porque es el que llega
    /// SÍNCRONO dentro de `save()`. El de cambio del store llega en OTRO hilo, en carrera con la vuelta de `save()`
    /// (medido el 2026-11-17 en un store en memoria: 40 de 40 guardados lo postean, de 2 ms antes a 0,2 ms después de
    /// volver; en el runner del CI, más tarde), y es el único que oye un import del espejo de iCloud. Por eso un test que
    /// mire si la memoria SIGUE llena no usa el centro real (`init(notificationCenter:)`).
    ///
    /// **Lo que no ve, a sabiendas** (lo fija `CurrencyConverterRowMemoTests.theRatesNotification_dropsWhatWasRead`): un
    /// cambio SIN guardar en el mismo contexto, dentro de la misma pasada. El fetch de antes sí lo veía; hoy no hay
    /// escritor de tasas que no guarde en el acto (`ExchangeRateService.persistRate`).
    ///
    /// Guarda las filas tal cual las devuelve la lectura, agrupadas por día, y decodifica cada día UNA vez, cuando hace
    /// falta: la escalera de `resolveRates` sale en cuanto cubre lo que falta, así que decodificar las 30 anteriores de
    /// golpe costaría más de lo que se ahorra (lo cazó la review). Las copias de un mismo día se funden con una regla fija
    /// (`ExchangeRateDuplicateLogic.mergedDayRates`, ticket `duplicate-exchange-rate-rows-pick-an-arbitrary-rate`) y las
    /// tasas inservibles se quedan fuera; las dos rutas siguen de acuerdo
    /// (`CurrencyConverterLatestRateQualityTests.bothRoutesAgree`).
    ///
    /// El candado solo guarda la GENERACIÓN, que cualquier hilo puede subir; las filas viven en el hilo principal y valen
    /// mientras la generación con la que se leyeron siga siendo la actual.
    @ObservationIgnored
    private let rowMemoClock: OSAllocatedUnfairLock<RowMemoClock>
    @ObservationIgnored
    private nonisolated(unsafe) let rowMemoObservers: [NSObjectProtocol]
    /// Donde se registraron `rowMemoObservers` (`.default` salvo en los tests, ver `init`).
    @ObservationIgnored
    private nonisolated let rowMemoNotificationCenter: NotificationCenter

    /// El contexto con el que se leyó lo que hay en la memoria: otro contexto puede ver otro store. Débil y comparado por
    /// identidad, no por `ObjectIdentifier`: la dirección de un contexto liberado la puede reusar otro (en los tests,
    /// uno por caso), y el identificador diría «el mismo».
    @ObservationIgnored
    private weak var rowMemoContext: ModelContext?
    /// La generación con la que se llenaron los tres diccionarios de abajo.
    @ObservationIgnored
    private var rowMemoGenerationInUse = -1
    /// Las tasas de la fila de cada fecha; `.some(nil)` = «leída, y no hay fila».
    @ObservationIgnored
    private var ownRowRates: [String: [String: Double]?] = [:]
    /// Los días estrictamente anteriores a cada fecha, de la más reciente hacia atrás, con sus copias sin decodificar.
    @ObservationIgnored
    private var previousRowsByDate: [String: [DayCopies]] = [:]
    /// Las tasas fundidas de cada día anterior, decodificadas la primera vez que la escalera lo mira. Por clave: un día
    /// llega siempre con TODAS sus copias (`fetchRates(strictlyBefore:)` completa el día que corta el tope).
    @ObservationIgnored
    private var decodedPreviousDays: [String: [String: Double]] = [:]

    /// Las filas de un mismo día. Casi siempre una; dos o más cuando el día llegó de varios dispositivos.
    private struct DayCopies {
        let dateKey: String
        let copies: [ExchangeRate]
    }

    private nonisolated struct RowMemoClock {
        /// Sube en cada retirada: lo leído con una generación anterior no vale.
        var generation = 0
        /// Ya hay una retirada encolada en el hilo principal.
        var dropScheduled = false

        mutating func bump() {
            generation &+= 1
            dropScheduled = false
        }
    }

    /// Prepara la memoria para leer con `context` y devuelve la generación con la que se lee.
    private func rowMemoGeneration(for context: ModelContext) -> Int {
        if rowMemoContext !== context {
            rowMemoContext = context
            rowMemoClock.withLock { $0.bump() }
        }
        let (generation, needsDrop) = rowMemoClock.withLock { clock -> (Int, Bool) in
            let needsDrop = !clock.dropScheduled
            clock.dropScheduled = true
            return (clock.generation, needsDrop)
        }
        if needsDrop {
            // Cuando el hilo principal pase a otro trabajo. Solo retira si nadie lo hizo ya (misma generación).
            let clock = rowMemoClock
            Task { @MainActor in
                clock.withLock { if $0.generation == generation { $0.bump() } }
            }
        }
        if generation != rowMemoGenerationInUse {
            ownRowRates = [:]
            previousRowsByDate = [:]
            decodedPreviousDays = [:]
            rowMemoGenerationInUse = generation
        }
        return generation
    }

    /// `true` si nadie retiró la memoria desde que se leyó con `generation` (un guardado de otro hilo puede caer en medio
    /// de un fetch): lo leído antes de una retirada no se guarda después.
    private func rowMemoIsCurrent(_ generation: Int) -> Bool {
        rowMemoClock.withLock { $0.generation == generation }
    }

    /// Las tasas de la fila de una fecha, leída y decodificada una vez por pasada.
    private func rowRates(for dateKey: String, context: ModelContext) -> [String: Double]? {
        let generation = rowMemoGeneration(for: context)
        if let hit = ownRowRates[dateKey] { return hit }
        let rates = fetchDayRates(for: dateKey, context: context)
        if rowMemoIsCurrent(generation) { ownRowRates[dateKey] = .some(rates) }
        return rates
    }

    /// Los días estrictamente anteriores a una fecha (las `carryForwardLookback` filas más recientes, con su último día
    /// completo), de la más reciente hacia atrás, leídos una vez por pasada.
    private func previousRows(strictlyBefore dateKey: String, context: ModelContext) -> [DayCopies] {
        let generation = rowMemoGeneration(for: context)
        if let hit = previousRowsByDate[dateKey] { return hit }
        let rows = fetchRates(strictlyBefore: dateKey, limit: Self.carryForwardLookback, context: context)
        let days = Dictionary(grouping: rows, by: \.dateKey)
            .map { DayCopies(dateKey: $0.key, copies: $0.value) }
            .sorted { $0.dateKey > $1.dateKey }
        if rowMemoIsCurrent(generation) { previousRowsByDate[dateKey] = days }
        return days
    }

    /// Las tasas fundidas de un día anterior, decodificadas la primera vez que se miran en la pasada.
    private func decodedPreviousRates(_ day: DayCopies) -> [String: Double] {
        if let hit = decodedPreviousDays[day.dateKey], rowMemoIsCurrent(rowMemoGenerationInUse) { return hit }
        let rates = Self.mergedRates(day.copies)
        if rowMemoIsCurrent(rowMemoGenerationInUse) { decodedPreviousDays[day.dateKey] = rates }
        return rates
    }

    /// Las tasas servibles de las copias de UN día. Con una sola fila es su decode filtrado, como antes.
    private static func mergedRates(_ copies: [ExchangeRate]) -> [String: Double] {
        ExchangeRateDuplicateLogic.mergedDayRates(copies.map {
            .init(syncID: $0.syncID?.uuidString.lowercased(), timestamp: $0.timestamp, rates: $0.decodedRates())
        })
    }

    /// La clave de cada fila de tasas. Gregoriana y en `en_US_POSIX` pase lo que pase en el iPhone (ticket
    /// `exchange-rate-date-keys-follow-the-phone-calendar`): sin fijarlas, `yyyy` es el año del calendario del sistema y
    /// un iPhone en calendario budista buscaba y guardaba hoy como `2569-…`, una clave que ningún otro dispositivo ni la
    /// nube conocen, y convertía con la tabla estática. Mismo formatter en `ExchangeRateService` y
    /// `ExchangeRateAPIService`: si cambias uno, cambia los tres.
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    // MARK: - Fallback Rates (used when no stored rate available)

    /// Static fallback rates for when API data is unavailable.
    /// IMPORTANT: These are APPROXIMATE rates and should only be used
    /// as a last resort when: no API data, no internet, and no cached rates.
    /// All rates are relative to USD (base currency).
    /// Derived from CurrencyCode enum (single source of truth).
    private var fallbackRates: [String: Double] { CurrencyCode.fallbackRates }

    // MARK: - Context Setup

    /// Sets the ModelContext for database-backed conversions.
    /// Called from AppBootstrapper during app initialization.
    func setContext(_ context: ModelContext?) {
        self.modelContext = context
    }

    // MARK: - CurrencyConverting (context-free)

    /// Converts using the stored ModelContext, falling back to static rates if unavailable.
    func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal {
        convertChecked(amount, from: from, to: to, on: date).amount
    }

    /// Converts using the most recent available rate (context-free).
    func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal {
        convertCheckedWithLatestRate(amount, from: from, to: to).amount
    }

    func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
        -> (amount: Decimal, quality: RateQuality)
    {
        guard let context = modelContext else {
            return (convertWithFallback(amount, from: from, to: to), contextFreeQuality(from, to))
        }
        return convertChecked(amount, from: from, to: to, on: date, context: context)
    }

    func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
        -> (amount: Decimal, quality: RateQuality)
    {
        guard let context = modelContext else {
            return (convertWithFallback(amount, from: from, to: to), contextFreeQuality(from, to))
        }
        return convertCheckedWithLatestRate(amount, from: from, to: to, context: context)
    }

    /// Sin `ModelContext` no hay tasas guardadas que consultar: la conversión sale de la tabla
    /// estática, que es aproximada por definición. La única excepción es la identidad —convertir una
    /// divisa a sí misma es exacto por construcción, no por dato— y distinguirla importa: sin ella,
    /// el arranque de la app (antes de `setContext`) marcaría como aproximado cualquier total
    /// monomoneda, que es el caso de la inmensa mayoría de los usuarios.
    private func contextFreeQuality(_ from: String, _ to: String) -> RateQuality {
        if let outside = Self.outsideCatalogQuality(from, to) { return outside }
        return normalizeCurrencyCode(from) == normalizeCurrencyCode(to) ? .exact : .staticFallback
    }

    /// **Una divisa fuera del catálogo no puede salir como conversión exacta** (lote L18, ticket
    /// `fx-unknown-currency-code-collapses-to-usd`). `normalizeCurrencyCode` lleva a "USD" todo código que no reconoce
    /// —ISK, VES, una cripto—, así que 1000 BTC → USD entraba por la identidad y salía como 1000 exactos, y 1000 BTC →
    /// PEN se convertía con la tasa del dólar y también exacta: la marca «≈» no podía saltar. No se toca la
    /// normalización (la consumen la UI, el import, los widgets y la nube): se degrada la calidad aquí, en las tres
    /// rutas, para que quien persiste marque provisional y quien pinta ponga «≈». El importe no cambia: no hay tasa de
    /// esa divisa con la que hacerlo mejor.
    ///
    /// - Returns: `.staticFallback` si alguna punta trae un código no vacío que el catálogo no reconoce
    ///   (`recognizedCurrencyCode`) y las dos puntas no son el mismo código; `nil` si no. El mismo código en las dos
    ///   (BTC → BTC) sigue siendo identidad exacta. El código vacío no cuenta: es el «sin divisa» de filas antiguas, que
    ///   la app lee como la de reserva.
    static func outsideCatalogQuality(_ from: String, _ to: String) -> RateQuality? {
        let rawFrom = from.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let rawTo = to.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard rawFrom != rawTo else { return nil }
        let isOutside = { (raw: String) in !raw.isEmpty && recognizedCurrencyCode(raw) == nil }
        return isOutside(rawFrom) || isOutside(rawTo) ? .staticFallback : nil
    }

    // MARK: - Public API (with context)

    /// Converts an amount from one currency to another using the rate for a specific date.
    /// - Parameters:
    ///   - amount: The amount to convert
    ///   - from: Source currency code (will be normalized)
    ///   - to: Target currency code (will be normalized)
    ///   - date: The date to use for the exchange rate
    ///   - context: SwiftData ModelContext for fetching rates
    /// - Returns: The converted amount
    func convert(
        _ amount: Decimal,
        from: String,
        to: String,
        on date: Date,
        context: ModelContext
    ) -> Decimal {
        convertChecked(amount, from: from, to: to, on: date, context: context).amount
    }

    /// Igual que `convert`, pero además dice **de dónde salió la tasa**.
    ///
    /// Existe porque `convert` devuelve `Decimal` a secas y su llamador no puede distinguir «convertí»
    /// de «no pude y te devuelvo lo que me diste» — y hay 21 sitios que PERSISTEN ese número en disco
    /// y lo emiten por el canal nube. Quien escribe usa esto para marcar
    /// `isExchangeRateProvisional` cuando la tasa no fue exacta, que es lo que permite que
    /// `TransactionUpdateService` vuelva a pasar y lo repare. Quien solo PINTA el número puede seguir
    /// usando `convert`.
    func convertChecked(
        _ amount: Decimal,
        from: String,
        to: String,
        on date: Date,
        context: ModelContext
    ) -> (amount: Decimal, quality: RateQuality) {
        let fromCode = normalizeCurrencyCode(from)
        let toCode = normalizeCurrencyCode(to)
        let outside = Self.outsideCatalogQuality(from, to)

        // Misma divisa: no hay conversión que hacer y la tasa es exacta por definición, no por dato. Salvo que una punta
        // fuera del catálogo se haya convertido en dólares al normalizar (`outsideCatalogQuality`).
        if fromCode == toCode {
            return (amount, outside ?? .exact)
        }

        let resolved = resolveRates(for: date, needing: [fromCode, toCode], context: context)
        return (
            performConversion(amount: amount, from: fromCode, to: toCode, rates: resolved.rates),
            outside.map { .worse($0, resolved.quality) } ?? resolved.quality
        )
    }

    /// Converts using the most recent available rate (for "today" calculations).
    /// Uses an in-memory cache (`latestRatesCache`, retirada con cualquier aviso que pueda traer una fila de tasas) to
    /// avoid SwiftData fetches on every call (LiveBalanceCalculator does
    /// M conversions per render).
    /// - Parameters:
    ///   - amount: The amount to convert
    ///   - from: Source currency code
    ///   - to: Target currency code
    ///   - context: SwiftData ModelContext
    /// - Returns: The converted amount
    func convertWithLatestRate(
        _ amount: Decimal,
        from: String,
        to: String,
        context: ModelContext
    ) -> Decimal {
        convertCheckedWithLatestRate(amount, from: from, to: to, context: context).amount
    }

    /// Igual que `convertWithLatestRate`, pero además dice **de dónde salió la tasa**.
    ///
    /// **El bug que esto cierra, medido el 2026-09-06 con la fila parcial del día: 1000 JPY salían
    /// como 1000 PEN.** `fx-partial-rate-rows-silent-1to1` destapó los tres escalones en
    /// `resolveRates`, pero esta ruta no llegaba a aprovecharlos: la caché se llena con `needing: []`
    /// —no puede saber qué divisas le van a pedir después— así que una fila parcial de hoy entraba
    /// entera en la caché y `performConversion` salía por su `guard let`, devolviendo el monto crudo.
    /// Otra vez la fila parcial resultaba ESTRICTAMENTE PEOR que no tener fila: sin fila la caché se
    /// llena con la tabla estática, que cubre todas las divisas y convierte bien (medido: 24,79 PEN).
    ///
    /// El arreglo es preguntar si la caché cubre de verdad las dos divisas ANTES de usarla, y
    /// resolver nombrándolas cuando no. El caso normal —fila completa— sigue dando acierto de caché
    /// y no paga ningún fetch; solo el caso patológico consulta, que es donde importa acertar.
    func convertCheckedWithLatestRate(
        _ amount: Decimal,
        from: String,
        to: String,
        context: ModelContext
    ) -> (amount: Decimal, quality: RateQuality) {
        let fromCode = normalizeCurrencyCode(from)
        let toCode = normalizeCurrencyCode(to)
        let outside = Self.outsideCatalogQuality(from, to)

        if fromCode == toCode {
            return (amount, outside ?? .exact)
        }

        let cached = cachedLatestRates(context: context)
        if let fromQuality = cached.origins[fromCode], let toQuality = cached.origins[toCode] {
            let quality = RateQuality.worse(fromQuality, toQuality)
            return (
                performConversion(amount: amount, from: fromCode, to: toCode, rates: cached.rates),
                outside.map { .worse($0, quality) } ?? quality
            )
        }

        // La caché no cubre alguna de las dos: se resuelve NOMBRÁNDOLAS, que es lo que hace bajar por
        // los escalones —incluido el de la fila real anterior, que es mejor que la tabla estática—, y
        // se funde para que la siguiente conversión de esa divisa no repita la consulta. Sin la
        // fusión, un día sin fila de tasas pagaría dos fetches por cada importe convertido, y hay
        // llamadores que convierten dentro de un bucle anidado (pagos × ocurrencias).
        let now = Date.now
        let resolved = resolveRates(for: now, needing: [fromCode, toCode], context: context)
        mergeIntoLatestCache(
            rates: resolved.rates,
            quality: resolved.quality,
            for: [fromCode, toCode],
            dayKey: dateFormatter.string(from: now)
        )
        return (
            performConversion(amount: amount, from: fromCode, to: toCode, rates: resolved.rates),
            outside.map { .worse($0, resolved.quality) } ?? resolved.quality
        )
    }

    /// Invalidates the latest-rates cache. Call after `ExchangeRateService`
    /// persists fresh rates so subsequent conversions read updated data.
    /// `nonisolated`: only touches the thread-safe `OSAllocatedUnfairLock`, so it is safe to
    /// call from anywhere — including the `@Sendable` `.yalaExchangeRatesUpdated` observer.
    nonisolated func invalidateLatestRatesCache() {
        latestRatesCache.withLock { $0 = nil }
    }

    #if DEBUG
    /// Test-only accessor for cache state. Avoids flaky NotificationCenter
    /// integration tests by allowing direct inspection.
    var _testCacheState: [String: Double]? {
        latestRatesCache.withLock { $0?.rates }
    }

    /// `true` si los avisos que retiran la caché y la memoria se oyen en `NotificationCenter.default`, que es donde los
    /// postean Core Data, SwiftData y `ExchangeRateService`. Fija que el centro propio de `init` no se cuele fuera de los
    /// tests.
    var _testObservesDefaultCenter: Bool {
        rowMemoNotificationCenter === NotificationCenter.default
    }
    #endif

    /// Synchronous conversion using fallback rates (no database access).
    /// Use this only when ModelContext is not available (e.g., in static calculators).
    /// Will be deprecated once all calculators are updated to use async version.
    func convertWithFallback(
        _ amount: Decimal,
        from: String,
        to: String
    ) -> Decimal {
        let fromCode = normalizeCurrencyCode(from)
        let toCode = normalizeCurrencyCode(to)

        if fromCode == toCode {
            return amount
        }

        return performConversion(amount: amount, from: fromCode, to: toCode, rates: fallbackRates)
    }

    /// Gets the exchange rate between two currencies for display purposes.
    /// Returns format: "1 FROM = X.XX TO"
    func getDisplayRate(
        from: String,
        to: String,
        date: Date = Date.now,
        context: ModelContext
    ) -> Double? {
        let fromCode = normalizeCurrencyCode(from)
        let toCode = normalizeCurrencyCode(to)

        if fromCode == toCode {
            return 1.0
        }

        // Este método YA era honesto —devuelve `nil` cuando falta la divisa, veinte líneas encima del
        // `guard` que devolvía el monto crudo—, así que aquí el cambio solo le da mejor material: con
        // los escalones destapados, «no hay tasa» pasa a ser de verdad excepcional.
        let rates = resolveRates(for: date, needing: [fromCode, toCode], context: context).rates

        guard let fromRate = rates[fromCode], let toRate = rates[toCode] else {
            return nil
        }

        // Convert 1 unit of 'from' to 'to'
        // If base is USD: 1 FROM in USD = 1 / fromRate
        // Then to 'to': (1 / fromRate) * toRate
        if fromCode == baseCurrency {
            return toRate
        } else if toCode == baseCurrency {
            return fromRate > 0 ? 1.0 / fromRate : nil
        } else {
            return fromRate > 0 ? toRate / fromRate : nil
        }
    }

    /// Checks if an exact exchange rate exists for a specific date.
    /// Used to determine if a transaction's exchange rate is provisional (fallback) or official.
    /// - Parameters:
    ///   - date: The date to check
    ///   - context: SwiftData ModelContext
    /// - Returns: `true` si la fila de esa fecha trae las divisas pedidas.
    ///
    /// **El parámetro `needing` NO tiene default a propósito, y ésa es la corrección de fondo.** Hasta
    /// el 2026-09-03 esta función respondía solo por que la FILA EXISTIERA
    /// (`fetchExchangeRate(...) != nil`), y sus cinco llamadores leían esa respuesta como «tengo la
    /// tasa». Sobre una fila parcial —existe, pero sin la divisa que hace falta— decía `true`, la
    /// conversión devolvía el monto crudo y quien escribía lo sellaba con
    /// `isExchangeRateProvisional = false`: un 1:1 marcado como oficial que ningún proceso volvía a
    /// revisar. Obligar a nombrar las divisas hace que la pregunta vieja ya no sea expresable
    /// (`fx-partial-rate-rows-silent-1to1`).
    ///
    /// Hoy no la llama nadie —los cinco call-sites usan `convertChecked`, que además devuelve el
    /// monto— y se conserva porque la pregunta «¿es exacta la tasa de esta fecha?» es legítima por sí
    /// misma. Si vuelve a tener un consumidor que persista, que use la calidad de `convertChecked`.
    func hasExactRate(for date: Date, needing codes: Set<String>, context: ModelContext) -> Bool {
        let dateKey = dateFormatter.string(from: date)
        guard let rates = fetchDayRates(for: dateKey, context: context) else { return false }
        return codes.isSubset(of: Set(rates.keys))
    }

    // MARK: - Private Helpers

    /// Resuelve las tasas de una fecha **para las divisas que hacen falta**, bajando por los tres
    /// escalones hasta completarlas, y dice de dónde salió la peor de ellas.
    ///
    /// **El bug que esto arregla (`fx-partial-rate-rows-silent-1to1`), y su forma exacta.** La versión
    /// anterior cortaba en el primer escalón por EXISTENCIA: `if let exactRate = fetch(...) { return
    /// exactRate.decodedRates() }`. Una fila que existía pero no traía la divisa pedida devolvía su
    /// diccionario incompleto, `performConversion` salía por su `guard let` y devolvía el monto CRUDO
    /// —1000 JPY contados como 1000 PEN— presentándolo como bueno.
    ///
    /// Lo perverso es que la tasa **sí estaba disponible dos escalones más abajo**: una fila parcial
    /// era ESTRICTAMENTE PEOR que no tener fila, porque sin fila se llegaba a la tabla estática, que
    /// cubre las 54 divisas por construcción (`CurrencyCode.allCases.map`) y convierte bien. La fila
    /// no es que faltara información: es que TAPABA la que había. Pinneado en
    /// `CurrencyConverterPartialRateTests.noRowAtAll_convertsBetterThanAPartialRow`.
    ///
    /// **La trampa al destapar los escalones, y por eso este método no usa `fetchMostRecentRate`:**
    /// su predicado es `$0.dateKey <= dateKey` con `fetchLimit = 1`, o sea INCLUSIVO — sobre una fila
    /// parcial de hoy devuelve *esa misma fila* y el escalón no aporta nada. Aquí se piden las filas
    /// **estrictamente anteriores** y se recorren hasta cubrir lo que falta.
    ///
    /// `needing` vacío = «lo que traiga la fila», que es la semántica que necesita la caché de últimas
    /// tasas: no sabe qué divisas le van a pedir después.
    private func resolveRates(
        for date: Date,
        needing codes: Set<String>,
        context: ModelContext
    ) -> (rates: [String: Double], quality: RateQuality) {
        let dateKey = dateFormatter.string(from: date)

        // El filtro NO es decorativo: una tasa `0` guardada pasaba la comprobación de presencia,
        // nunca contaba como ausente, y `performConversion` acababa devolviendo el monto CRUDO (o un
        // 0, si el cero estaba en la divisa de destino) etiquetado `.exact`. Tratarla como ausente
        // desde aquí deja que los escalones la rescaten, que es lo que ya hacen con una que falta.
        var merged = (rowRates(for: dateKey, context: context) ?? [:])
            .filter { Self.isUsableRate($0.value) }
        func missing() -> Set<String> { codes.subtracting(merged.keys) }

        if !merged.isEmpty && missing().isEmpty {
            return (merged, .exact)
        }

        // Escalón 2: filas anteriores, de la más reciente hacia atrás, rellenando SOLO lo que falta —
        // una tasa real de otro día es mejor aproximación que la tabla estática, que no envejece.
        var carriedFrom: String?
        if !missing().isEmpty {
            for previous in previousRows(strictlyBefore: dateKey, context: context) {
                let previousRates = decodedPreviousRates(previous)
                for code in missing() {
                    guard let rate = previousRates[code], Self.isUsableRate(rate) else { continue }
                    merged[code] = rate
                    if carriedFrom == nil { carriedFrom = previous.dateKey }
                }
                if missing().isEmpty { break }
            }
        }

        // Escalón 3: lo que siga faltando, de la tabla estática.
        var usedStatic = false
        let staticTable = fallbackRates
        for code in missing() {
            if let staticRate = staticTable[code], Self.isUsableRate(staticRate) {
                merged[code] = staticRate
                usedStatic = true
            }
        }

        if merged.isEmpty { return (fallbackRates, .staticFallback) }
        if usedStatic { return (merged, .staticFallback) }
        if let carriedFrom { return (merged, .carriedForward(fromDateKey: carriedFrom)) }
        return (merged, .exact)
    }

    /// Cuántas filas anteriores se miran como mucho al completar una fecha. Acotado a propósito: es
    /// una consulta por conversión y el caso normal se resuelve en la primera.
    private static let carryForwardLookback = 30

    // MARK: - Tasas de varias fechas en bloque

    /// `rateFactors` sin una consulta por fecha: lee de una vez las filas del rango —y las `carryForwardLookback`
    /// anteriores, que el escalón 2 de la primera fecha puede necesitar— y aplica a cada fecha y cada par
    /// `(divisa, to)` la MISMA escalera que `resolveRates`: la fila del día, las anteriores rellenando solo lo que
    /// falta, la tabla estática. Por par y no con todas las divisas a la vez, como `convertChecked`: con todas, una
    /// divisa sin tasa le empeoraría la calidad a las demás.
    ///
    /// **Si tocas `resolveRates`, toca esto**: `CurrencyConverterDailyFactorsTests` compara las dos rutas sobre
    /// filas parciales, huecos y tasas a cero, y se pone rojo si divergen.
    func rateFactors(for codes: Set<String>, to: String, on dates: [Date]) -> [Date: [String: RateFactor]] {
        guard let context = modelContext, !dates.isEmpty else {
            var out: [Date: [String: RateFactor]] = [:]
            for date in dates {
                var byCode: [String: RateFactor] = [:]
                for code in codes {
                    let converted = convertChecked(1, from: code, to: to, on: date)
                    byCode[code] = RateFactor(factor: converted.amount, quality: converted.quality)
                }
                out[date] = byCode
            }
            return out
        }
        let toCode = normalizeCurrencyCode(to)
        let keyed = dates.map { (date: $0, key: dateFormatter.string(from: $0)) }
        guard let minKey = keyed.map(\.key).min(), let maxKey = keyed.map(\.key).max() else { return [:] }

        // Las filas del rango y las anteriores que el escalón 2 puede pedir, en orden de fecha.
        let previous = fetchRates(strictlyBefore: minKey, limit: Self.carryForwardLookback, context: context)
        let inRange = fetchRates(from: minKey, through: maxKey, context: context)
        // Las copias de un mismo día (dos dispositivos pueden escribir la fila del día) se funden con la misma regla que
        // `rowRates` y `previousRows`. La ventana del escalón 2 se mide en FILAS, como en `fetchRates(strictlyBefore:)`:
        // las 30 más recientes y, si la ventana corta un día, el día entero. Así las dos rutas miran los mismos días.
        let keysByRow: [String] = (previous + inRange).map(\.dateKey).sorted()
        let ratesByKey: [String: [String: Double]] = Dictionary(grouping: previous + inRange, by: \.dateKey)
            .mapValues { Self.mergedRates($0) }
        let staticTable = fallbackRates

        var out: [Date: [String: RateFactor]] = [:]
        for (date, key) in keyed {
            // Los días estrictamente anteriores a la fecha, de la más reciente hacia atrás, como `previousRows`.
            let upper = Self.firstIndex(notBefore: key, in: keysByRow)
            var lower = max(0, upper - Self.carryForwardLookback)
            while lower > 0, keysByRow[lower - 1] == keysByRow[lower] { lower -= 1 }
            var seen = Set<String>()
            let before: [(key: String, rates: [String: Double])] = keysByRow[lower..<upper].reversed()
                .filter { seen.insert($0).inserted }
                .map { ($0, ratesByKey[$0] ?? [:]) }
            let own = ratesByKey[key] ?? [:]

            var byCode: [String: RateFactor] = [:]
            for rawCode in codes {
                let fromCode = normalizeCurrencyCode(rawCode)
                // La misma degradación que `convertChecked`: una punta fuera del catálogo no sale exacta (lote L18).
                let outside = Self.outsideCatalogQuality(rawCode, to)
                if fromCode == toCode {
                    byCode[rawCode] = RateFactor(factor: 1, quality: outside ?? .exact)
                    continue
                }
                let needing: Set<String> = [fromCode, toCode]
                var merged = own
                func missing() -> Set<String> { needing.subtracting(merged.keys) }
                var quality: RateQuality = .exact
                if merged.isEmpty || !missing().isEmpty {
                    var carriedFrom: String?
                    for row in before where !missing().isEmpty {
                        for code in missing() {
                            guard let rate = row.rates[code], Self.isUsableRate(rate) else { continue }
                            merged[code] = rate
                            if carriedFrom == nil { carriedFrom = row.key }
                        }
                    }
                    var usedStatic = false
                    for code in missing() {
                        if let staticRate = staticTable[code], Self.isUsableRate(staticRate) {
                            merged[code] = staticRate
                            usedStatic = true
                        }
                    }
                    if merged.isEmpty {
                        merged = staticTable
                        quality = .staticFallback
                    } else if usedStatic {
                        quality = .staticFallback
                    } else if let carriedFrom {
                        quality = .carriedForward(fromDateKey: carriedFrom)
                    }
                }
                byCode[rawCode] = RateFactor(
                    factor: performConversion(amount: 1, from: fromCode, to: toCode, rates: merged),
                    quality: outside.map { .worse($0, quality) } ?? quality
                )
            }
            out[date] = byCode
        }
        return out
    }

    /// La primera posición de `sortedKeys` con una clave `>= key` (búsqueda binaria: una curva de «Todo» pide una
    /// fecha por día).
    private static func firstIndex(notBefore key: String, in sortedKeys: [String]) -> Int {
        var low = 0
        var high = sortedKeys.count
        while low < high {
            let mid = (low + high) / 2
            if sortedKeys[mid] < key { low = mid + 1 } else { high = mid }
        }
        return low
    }

    private func fetchRates(from fromKey: String, through toKey: String, context: ModelContext) -> [ExchangeRate] {
        let descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey >= fromKey && $0.dateKey <= toKey },
            sortBy: [SortDescriptor(\ExchangeRate.dateKey)]
        )
        do {
            return try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("CurrencyConverter: Error fetching rates in range: \(error)")
            #endif
            return []
        }
    }

    private func fetchRates(
        strictlyBefore dateKey: String,
        limit: Int,
        context: ModelContext
    ) -> [ExchangeRate] {
        #if DEBUG
        _testRateRowFetches += 1
        #endif
        var descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey < dateKey },
            sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        do {
            let rows = try context.fetch(descriptor)
            // El tope corta por filas, y entre copias del mismo día el orden no está definido: si el corte cae dentro de
            // un día, cada lectura se quedaría con unas copias distintas. Se completa ese último día entero.
            guard rows.count == limit, let boundary = rows.last?.dateKey else { return rows }
            let boundaryDay = FetchDescriptor<ExchangeRate>(predicate: #Predicate { $0.dateKey == boundary })
            return rows.filter { $0.dateKey != boundary } + (try context.fetch(boundaryDay))
        } catch {
            #if DEBUG
            print("CurrencyConverter: Error fetching previous rates: \(error)")
            #endif
            return []
        }
    }

    /// Returns latest rates from cache or fetches and caches them on miss.
    /// Lock-protected for thread-safety (CurrencyConverter is a singleton
    /// reachable from any actor; cache must be safe for concurrent reads).
    /// Siembra la caché con **solo lo que trae la fila de hoy**, nada más.
    ///
    /// No completa con escalones inferiores a propósito: esta caché se llena antes de saber qué
    /// divisas le van a pedir, y rellenarla «por si acaso» con la tabla estática es justo lo que
    /// mataba el carry-forward (ver `CachedRates.origins`). Lo que falte se resuelve **nombrándolo**
    /// en `convertCheckedWithLatestRate`, y se funde aquí para no repetir la consulta.
    private func cachedLatestRates(context: ModelContext) -> CachedRates {
        let todayKey = dateFormatter.string(from: Date.now)
        if let cached = latestRatesCache.withLock({ $0 }), cached.dayKey == todayKey {
            return cached
        }
        let row = fetchDayRates(for: todayKey, context: context) ?? [:]
        let usable = row.filter { Self.isUsableRate($0.value) }
        let entry = CachedRates(
            rates: usable,
            dayKey: todayKey,
            origins: usable.mapValues { _ in RateQuality.exact }
        )
        latestRatesCache.withLock { $0 = entry }
        return entry
    }

    /// Funde en la caché de hoy las divisas que hubo que resolver aparte, con el escalón del que
    /// salieron, para que la siguiente conversión de esa misma divisa no repita la consulta.
    ///
    /// **Si la caché fue invalidada mientras se resolvía, la fusión se descarta.** Escribir aquí
    /// resucitaría la entrada previa al refresco y la dejaría viva hasta medianoche, con tasas
    /// viejas y una etiqueta de calidad que ya no corresponde.
    private func mergeIntoLatestCache(
        rates: [String: Double],
        quality: RateQuality,
        for codes: Set<String>,
        dayKey: String
    ) {
        latestRatesCache.withLock { entry in
            guard var current = entry, current.dayKey == dayKey else { return }
            for code in codes where current.rates[code] == nil {
                guard let rate = rates[code], Self.isUsableRate(rate) else { continue }
                current.rates[code] = rate
                current.origins[code] = quality
            }
            entry = current
        }
    }

    /// Una tasa solo sirve si es finita y estrictamente positiva.
    ///
    /// **Un `0` guardado era indistinguible de una tasa buena** y se colaba por tres sitios que no
    /// coincidían: la cobertura preguntaba por existencia de la clave, `missing()` también, y solo
    /// `performConversion` exigía `> 0` — y cuando salía por ahí devolvía el monto **crudo**
    /// etiquetado `.exact`, que es el bug original de este ticket por otra puerta. Peor en el otro
    /// sentido: un `0` en la divisa de destino devolvía **0** sellado como exacto. Ahora las tres
    /// preguntas son la misma y una tasa inservible se trata como ausente, así que los escalones la
    /// rescatan.
    /// `nonisolated`: es aritmética pura sobre un `Double` y se consulta desde dentro del closure
    /// del lock, que no está aislado al main actor.
    nonisolated static func isUsableRate(_ rate: Double) -> Bool { rate.isFinite && rate > 0 }

    private func performConversion(
        amount: Decimal,
        from fromCode: String,
        to toCode: String,
        rates: [String: Double]
    ) -> Decimal {
        guard let fromRate = rates[fromCode], let toRate = rates[toCode] else {
            // If rates not available, return original amount
            return amount
        }

        // `toRate` no se comprobaba: un 0 en la divisa de DESTINO no devolvía el monto crudo sino
        // un **0**, que es peor porque parece un dato. Hoy `resolveRates` ya filtra las inservibles,
        // así que esto es la segunda red, no la primera.
        guard Self.isUsableRate(fromRate), Self.isUsableRate(toRate) else {
            return amount
        }

        // Convert to base currency (USD), then to target currency
        // Rate represents: 1 USD = X currency
        // So: amountInUSD = amount / fromRate
        // Then: amountInTarget = amountInUSD * toRate

        if fromCode == baseCurrency {
            // Direct: amount * toRate
            return amount * Decimal(toRate)
        } else if toCode == baseCurrency {
            // Direct: amount / fromRate
            return amount / Decimal(fromRate)
        } else {
            // Cross conversion through USD
            let amountInBase = amount / Decimal(fromRate)
            return amountInBase * Decimal(toRate)
        }
    }

    #if DEBUG
    /// Cuántos fetch de filas de tasas hizo este converter (la del día y las anteriores, por cualquier ruta: también
    /// `rateFactors` y la caché de últimas tasas). Solo para tests.
    @ObservationIgnored private(set) var _testRateRowFetches = 0
    #endif

    /// Las tasas servibles de un día, o `nil` si no hay fila. Con varias filas del mismo día las funde con una regla fija
    /// (`ExchangeRateDuplicateLogic.mergedDayRates`); antes se quedaba con `results.first`, sin orden.
    private func fetchDayRates(for dateKey: String, context: ModelContext) -> [String: Double]? {
        #if DEBUG
        _testRateRowFetches += 1
        #endif
        let descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey == dateKey }
        )

        do {
            let results = try context.fetch(descriptor)
            guard !results.isEmpty else { return nil }
            return Self.mergedRates(results)
        } catch {
            #if DEBUG
            print("CurrencyConverter: Error fetching rate: \(error)")
            #endif
            return nil
        }
    }

    private func fetchMostRecentRate(onOrBefore dateKey: String, context: ModelContext)
        -> ExchangeRate?
    {
        let descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey <= dateKey },
            sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .reverse)]
        )

        do {
            var limitedDescriptor = descriptor
            limitedDescriptor.fetchLimit = 1
            let results = try context.fetch(limitedDescriptor)
            return results.first
        } catch {
            #if DEBUG
            print("CurrencyConverter: Error fetching fallback rate: \(error)")
            #endif
            return nil
        }
    }
}
