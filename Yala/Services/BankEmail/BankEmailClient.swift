//
//  BankEmailClient.swift
//  Yala
//
//  Cliente HTTP del correo del banco por reenvío (2.3) contra el gateway (`gateway/src/mail/routes.ts`):
//    - `POST /mail/address`     → la dirección `auto+<código>@yalainbox.com` y la confirmación de Gmail (el código, que
//                                 Gmail ya no manda, o el enlace de confirmación).
//    - `GET  /mail/drafts`      → los movimientos que el gateway leyó de los avisos reenviados.
//    - `POST /mail/drafts/ack`  → la app ya los creó en la Bandeja: el gateway los borra.
//    - `POST /mail/context`     → los nombres de subcategorías y cuentas para que la lectura proponga (2.3,
//                                 `AvisoBancoContexto`).
//    - `POST /mail/applepay-pendiente` → el pago de Apple Pay que acaba de llegar, para que el correo del banco del mismo
//                                 pago no avise otra vez (2.4, `ApplePayPendienteServidor`, abajo).
//    - `POST /mail/liveactivity/*` → la tarjeta del correo del banco (2.4, `RutaTarjetaCorreo`).
//
//  La cola es COMÚN (decisión D9 del plan de Yala web): por `/mail/drafts` llega también lo apuntado en Yala web
//  (`source: "web"`) y lo que apuntó la IA de la persona por el conector (`source: "ai"`, `apuntar_movimiento`).
//
//  App Attest (`send(includeAttest:)`): `address`, `drafts`, `ack`, `context` y `liveactivity/usada` pasan por
//  `requireUserAndAttest` y lo llevan. `applepay-pendiente`, `liveactivity/inicio-token` y `liveactivity/actividad-token`
//  van solo con la sesión (`requireUser`, decisión 6C del 21-dic-2026) y NI LO PIDEN: corren con el iPhone bloqueado,
//  donde la llave de App Attest no se lee y pedirla gastaba el límite del envío antes de salir del teléfono (YAL-714).
//  Producción pasa `AttestSessionProvider.live`; el default `{ nil }` es solo para tests (`AttestWiringTests` cuenta la
//  construcción). Sin logging de datos: logs bajo `#if DEBUG`.
//

import Foundation

enum BankEmailClientError: Error, Equatable {
    /// 401 que no es de attest, o sin token de sesión (no se manda nada).
    case sessionExpired
    /// 401 `yala_attest_required`: sesión buena, attest ausente. Pasajero.
    case attestRequired
    /// 4xx (≠ 401). `-2` = el cuerpo no serializó.
    case serverRejected(status: Int)
    /// 5xx, transporte o respuesta ilegible. `-1` = sin respuesta HTTP.
    case transient(status: Int)
}

/// Lo que devuelve `POST /mail/address`.
///
/// Sin cupo desde el 2026-11-29: el correo del banco es gratis y sin límite para todos. El gateway sigue mandando `pro`,
/// `trial_limit`, `trial_used` y `skipped_quota` (fijos) para las builds viejas, que los piden; esta no los declara, así
/// que una respuesta con ellos, sin ellos o con el cupo viejo agotado se lee igual (`CorreoBancoGratisTests`).
struct BankEmailAddressInfo: Decodable, Equatable, Sendable {
    struct GmailConfirmation: Decodable, Equatable, Sendable {
        let code: String
        let receivedAtMs: Double

        enum CodingKeys: String, CodingKey {
            case code
            case receivedAtMs = "received_at_ms"
        }
    }

    /// El enlace con que Gmail confirma la dirección (`gmail_link`, desde el 2026-11-24). Medido ese día: el correo de
    /// Gmail ya no trae código, solo este enlace, y Ajustes › Reenvío de Gmail ya no tiene recuadro para escribirlo.
    struct GmailLink: Decodable, Equatable, Sendable {
        let url: String
        let receivedAtMs: Double

        enum CodingKeys: String, CodingKey {
            case url
            case receivedAtMs = "received_at_ms"
        }
    }

    let address: String
    let lastReceivedAtMs: Double?
    let gmailConfirmation: GmailConfirmation?
    /// Opcional también en el JSON: un gateway sin desplegar no lo manda.
    var gmailLink: GmailLink? = nil

    enum CodingKeys: String, CodingKey {
        case address
        case lastReceivedAtMs = "last_received_at_ms"
        case gmailConfirmation = "gmail_confirmation"
        case gmailLink = "gmail_link"
    }
}

/// Un movimiento leído de un aviso reenviado (`GET /mail/drafts`).
nonisolated struct BankEmailDraftDTO: Decodable, Equatable, Sendable {
    let id: String
    let receivedAtMs: Double
    let kind: String?
    let amount: Double
    let currency: String?
    let merchant: String?
    /// El nombre comercial limpio que dio la lectura (capa de IA liviana, 2.3.1): «Apple» para «APPLE.COM/BILL». Ausente
    /// en lo encolado antes y en lo de Yala web o tu IA: la descripción usa `merchant`.
    var merchantName: String? = nil
    let date: String?
    let bank: String?
    let accountLast4: String?
    /// Yala web (lote 1): `"web"` en lo apuntado desde el navegador, que entra por esta misma cola (`WebDraftLogic`).
    /// Con la cuenta y la subcategoría elegidas, por su id de la nube (`shortcutID`). El correo no los manda.
    var source: String? = nil
    var accountRef: String? = nil
    var subcategoryRef: String? = nil
    /// Tu IA registra en Yala (2.3): `source: "ai"` en lo que apuntó la IA por el conector (`AIConnectorDraftLogic`). Trae
    /// además el nombre de la cuenta y de la subcategoría (por si el id aún no casa aquí) y qué IA lo apuntó («Claude»).
    var accountName: String? = nil
    var subcategoryName: String? = nil
    var client: String? = nil
    /// Solo en un ingreso de la IA: el gasto del que la persona dijo que es devolución, por su id de la nube (`syncID`).
    var refundOf: String? = nil
    /// Aviso del banco (2.3): con qué se hizo, si el aviso lo dice (`credit_card`, `debit_card`, `account`, `wallet`).
    var accountKind: String? = nil
    /// Lo que propuso la IA de la lectura con la lista de la persona (para todos desde el 2026-11-29). Nombres de esa lista.
    var suggestedSubcategory: String? = nil
    var suggestedSubcategoryConfidence: Double? = nil
    var suggestedAccount: String? = nil
    var suggestedAccountConfidence: Double? = nil

    enum CodingKeys: String, CodingKey {
        case id, kind, amount, currency, merchant, date, bank, source, client
        case accountKind = "account_kind"
        case merchantName = "merchant_name"
        case suggestedSubcategory = "suggested_subcategory"
        case suggestedSubcategoryConfidence = "suggested_subcategory_confidence"
        case suggestedAccount = "suggested_account"
        case suggestedAccountConfidence = "suggested_account_confidence"
        case receivedAtMs = "received_at_ms"
        case accountLast4 = "account_last4"
        case accountRef = "account_ref"
        case subcategoryRef = "subcategory_ref"
        case accountName = "account_name"
        case subcategoryName = "subcategory_name"
        case refundOf = "refund_of"
    }
}

@MainActor
final class BankEmailClient {
    private let baseURL: URL
    private let tokenProvider: @MainActor () async -> String?
    private let attestProvider: @MainActor () async -> String?
    private let urlSession: SyncHTTPSession

    /// El default `{ nil }` de `attestProvider` es **SOLO PARA TESTS**: la mayoría de las rutas exige attest
    /// (`requireUserAndAttest`; cuáles no, en la cabecera). Producción pasa `AttestSessionProvider.live`.
    init(
        baseURL: URL = ProxyConfig.baseURL,
        tokenProvider: @escaping @MainActor () async -> String? = { await CloudAuthService.shared.accessToken() },
        attestProvider: @escaping @MainActor () async -> String? = { nil },
        urlSession: SyncHTTPSession = URLSession.shared
    ) {
        self.baseURL = baseURL
        self.tokenProvider = tokenProvider
        self.attestProvider = attestProvider
        self.urlSession = urlSession
    }

    func address() async throws -> BankEmailAddressInfo {
        let data = try await send(method: "POST", path: "mail/address", body: [:])
        return try decode(BankEmailAddressInfo.self, from: data)
    }

    func drafts() async throws -> [BankEmailDraftDTO] {
        struct Envelope: Decodable { let drafts: [BankEmailDraftDTO] }
        let data = try await send(method: "GET", path: "mail/drafts", body: nil)
        return try decode(Envelope.self, from: data).drafts
    }

    func ack(ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        _ = try await send(method: "POST", path: "mail/drafts/ack", body: ["ids": ids])
    }

    /// Sube la lista de nombres para la IA de la lectura (`AvisoBancoContexto.Lista.cuerpo`). Pasa por el mismo `send`,
    /// así que lleva el attest como las demás.
    func uploadContext(_ body: [String: Any]) async throws {
        _ = try await send(method: "POST", path: "mail/context", body: body)
    }

    /// Registra en el gateway el pago de Apple Pay que acaba de llegar (2.4, apple-pay-banco-sin-doble-aviso), para que
    /// el correo del banco del mismo pago no mande su notificación. Va solo con la sesión, sin pedir App Attest: el intent
    /// corre a menudo con el iPhone bloqueado.
    ///
    /// **Nunca tarda más de `limit`**, cuente lo que cuente: el token de sesión y la red. El intent de Apple Pay
    /// tiene poco presupuesto. Vencido el límite, la petición se cancela y el resultado es `.reintentar`. Nunca lanza.
    func registerApplePayPending(_ registro: ApplePayPendienteRegistro, limit: Duration = ApplePayPendienteServidor.limite) async -> ApplePayPendienteEnvio {
        let seconds = Double(limit.components.seconds) + Double(limit.components.attoseconds) / 1e18
        let work = Task { @MainActor () -> ApplePayPendienteEnvio in
            do {
                let data = try await self.send(method: "POST", path: "mail/applepay-pendiente", body: registro.cuerpo, timeout: seconds, includeAttest: false)
                struct Respuesta: Decodable { let registered: Bool?; let expired: Bool? }
                let respuesta = try self.decode(Respuesta.self, from: data)
                return respuesta.expired == true ? .caducado : .registrado
            } catch let BankEmailClientError.serverRejected(status) where status >= 400 {
                return .rechazado(status: status)
            } catch {
                #if DEBUG
                print("BankEmailClient: Error: \(error)")
                #endif
                return .reintentar
            }
        }
        return await ApplePayPendienteServidor.primero(work, limit: limit, alVencer: .reintentar)
    }

    /// Pieza 2b (YAL-408): manda al gateway el token de la Live Activity de Apple Pay con sus dos estados y su
    /// vencimiento, en el mismo registro de la 2a (`cuerpo` de `LiveActivities24PushToken.cuerpo`). Devuelve si el
    /// servidor cerrará la tarjeta por push (`cierre_por_push`); ausente, un error o el límite vencido son `false`, y la
    /// app la termina como siempre. Solo con la sesión y con el mismo límite que el registro. Nunca lanza.
    ///
    /// `retiradaPorCorreo` corre si el servidor dice que la tarjeta del correo del mismo gasto retiró la de Apple Pay
    /// (`retirada_por_correo`, YAL-661), antes de devolver la respuesta.
    func registerLiveActivityToken(
        _ cuerpo: [String: Any], limit: Duration = ApplePayPendienteServidor.limite,
        retiradaPorCorreo: @escaping @MainActor () async -> Void = {}
    ) async -> Bool {
        let seconds = Double(limit.components.seconds) + Double(limit.components.attoseconds) / 1e18
        let work = Task { @MainActor () -> Bool in
            do {
                let data = try await self.send(method: "POST", path: "mail/applepay-pendiente", body: cuerpo, timeout: seconds, includeAttest: false)
                struct Respuesta: Decodable { let cierre_por_push: Bool?; let retirada_por_correo: Bool? }
                let respuesta = try self.decode(Respuesta.self, from: data)
                if respuesta.retirada_por_correo == true { await retiradaPorCorreo() }
                return respuesta.cierre_por_push == true
            } catch {
                #if DEBUG
                print("BankEmailClient: Error: \(error)")
                #endif
                return false
            }
        }
        return await ApplePayPendienteServidor.primero(work, limit: limit, alVencer: false)
    }

    // MARK: - La tarjeta del correo del banco (2.4, card YAL-561)

    /// `POST /mail/liveactivity/*`. Devuelve el `ok` del servidor; `nil` si la llamada falló. Un `ok: false` con 200 es
    /// «no había nada que hacer» y no se reintenta. Nunca lanza: la tarjeta funciona igual sin estas llamadas.
    func avisarTarjetaCorreo(_ ruta: RutaTarjetaCorreo, _ cuerpo: [String: Any], limite: TimeInterval = 10) async -> Bool? {
        do {
            let data = try await send(
                method: "POST", path: "mail/liveactivity/" + ruta.rawValue, body: cuerpo, timeout: limite,
                includeAttest: ruta.exigeAttest)
            struct Respuesta: Decodable { let ok: Bool }
            return try decode(Respuesta.self, from: data).ok
        } catch {
            #if DEBUG
            print("BankEmailClient: Error: \(error)")
            #endif
            return nil
        }
    }

    enum RutaTarjetaCorreo: String {
        case inicio = "inicio-token"
        case actividad = "actividad-token"
        case usada

        /// La guard de cada ruta en el gateway (`liveactivityCorreo/rutas.ts`). Los dos tokens llegan con el iPhone
        /// bloqueado y van solo con la sesión; `usada` se manda con Yala abierta y exige App Attest.
        var exigeAttest: Bool {
            switch self {
            case .inicio, .actividad: false
            case .usada: true
            }
        }
    }

    // MARK: - Red

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            #if DEBUG
            print("BankEmailClient: Error: \(error)")
            #endif
            throw BankEmailClientError.transient(status: -1)
        }
    }

    /// `includeAttest: false` no llama a `attestProvider()`: no basta con quitar la cabecera, porque lo que se cuelga con el
    /// iPhone bloqueado es pedir el token. Solo para rutas con `requireUser` en el gateway; con attest exigido sería un 401.
    private func send(
        method: String, path: String, body: [String: Any]?, timeout: TimeInterval? = nil, includeAttest: Bool = true
    ) async throws -> Data {
        guard let token = await tokenProvider(), !token.isEmpty else { throw BankEmailClientError.sessionExpired }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        if let timeout { request.timeoutInterval = timeout }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if includeAttest, let attest = await attestProvider(), !attest.isEmpty {
            request.setValue("Bearer \(attest)", forHTTPHeaderField: "X-Yala-Attest-Session")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
            } catch {
                #if DEBUG
                print("BankEmailClient: Error: \(error)")
                #endif
                throw BankEmailClientError.serverRejected(status: -2)
            }
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw BankEmailClientError.transient(status: -1)
        }
        guard let http = response as? HTTPURLResponse else { throw BankEmailClientError.transient(status: -1) }
        switch http.statusCode {
        case 200...299:
            return data
        case 401 where GatewayErrorEnvelope.isAttestRequired(data):
            AttestSessionProvider.reportRejected(sentIn: request)
            throw BankEmailClientError.attestRequired
        case 401:
            throw BankEmailClientError.sessionExpired
        case 400...499:
            throw BankEmailClientError.serverRejected(status: http.statusCode)
        default:
            throw BankEmailClientError.transient(status: http.statusCode)
        }
    }
}

// MARK: - Apple Pay y banco sin doble aviso (2.4)

/// El cuerpo de `POST /mail/applepay-pendiente` (`gateway/src/mail/applepay-pendiente.ts`). Lo mínimo para que el gateway
/// empareje el correo del banco con la regla fuerte (`gateway/src/mail/match.ts`, espejo de `InboxMatchLogic`): importe
/// con signo, moneda (nil si el símbolo era ambiguo), comercio recortado a 40, últimos 4 de la tarjeta (nunca su nombre),
/// la hora del pago y el huso del teléfono, que dice en qué día cayó.
nonisolated struct ApplePayPendienteRegistro: Codable, Equatable, Sendable {
    /// La referencia de la entrada de la cola (`NotificacionesQueSeLimpian.referenciaApplePay`).
    let id: String
    /// Con signo: un pago de Apple Pay es un gasto, negativo.
    let amount: Double
    let currency: String?
    let merchant: String?
    let last4: String?
    let paidAtMs: Double
    let utcOffsetMin: Int

    static let merchantMax = 40

    /// Desde lo que ya calculó el intent. La moneda solo se manda si Apple Pay la dijo sin ambigüedad (un `$` suelto
    /// puede ser otra), igual que el aviso de unión del intent.
    static func make(
        referencia: String, parsed: ApplePayAmountParser.Parsed, merchant: String, card: String, savedAt: Double,
        timeZone: TimeZone = .current
    ) -> ApplePayPendienteRegistro {
        let comercio = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        let paidAt = Date(timeIntervalSince1970: savedAt)
        return ApplePayPendienteRegistro(
            id: referencia,
            amount: -abs(parsed.amount),
            currency: parsed.ambiguousSymbol == nil ? parsed.currency?.uppercased() : nil,
            merchant: comercio.isEmpty ? nil : String(comercio.prefix(merchantMax)),
            last4: InboxMatchLogic.normalizedLast4(card),
            paidAtMs: (savedAt * 1000).rounded(),
            utcOffsetMin: timeZone.secondsFromGMT(for: paidAt) / 60
        )
    }

    /// El JSON del cuerpo. Lo que falta viaja como `null`, que el gateway lee igual que ausente.
    var cuerpo: [String: Any] {
        [
            "id": id,
            "amount": amount,
            "currency": currency ?? NSNull(),
            "merchant": merchant ?? NSNull(),
            "last4": last4 ?? NSNull(),
            "paid_at": paidAtMs,
            "utc_offset_min": utcOffsetMin,
        ]
    }
}

/// Cómo acabó un envío. Solo `.reintentar` deja el registro en la cola del App Group.
enum ApplePayPendienteEnvio: Equatable, Sendable {
    case registrado
    /// El pago tiene más de 6 h: ya no calla nada y no hace falta mandarlo.
    case caducado
    /// 4xx que no es de sesión: el gateway no lo va a aceptar nunca. No se reintenta.
    case rechazado(status: Int)
    /// Sin red, sin sesión, 5xx, la migración sin aplicar o el límite vencido.
    case reintentar

    var sigueEnCola: Bool { self == .reintentar }
}

/// La cola en el App Group de lo que no se pudo registrar a la primera. Vive en el App Group y no en `.standard` porque
/// la escribe el intent. Cada entrada vale 6 h, como en el servidor; a partir de ahí se descarta sin mandarla.
nonisolated enum ApplePayPendienteServidorCola {
    static let key = "applePayPendienteServidor.cola"
    static let maximo = 20
    static let vida: TimeInterval = 6 * 3600

    static var defaults: UserDefaults? { UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier) }

    /// Lo vigente, del más nuevo al más viejo.
    static func leer(defaults: UserDefaults?, now: Date = .now) -> [ApplePayPendienteRegistro] {
        guard let defaults, let data = defaults.data(forKey: key) else { return [] }
        do {
            let todos = try JSONDecoder().decode([ApplePayPendienteRegistro].self, from: data)
            let limite = (now.timeIntervalSince1970 - vida) * 1000
            return todos.filter { $0.paidAtMs > limite }
        } catch {
            #if DEBUG
            print("ApplePayPendienteServidorCola: Error: \(error)")
            #endif
            return []
        }
    }

    static func escribir(_ registros: [ApplePayPendienteRegistro], defaults: UserDefaults?) {
        guard let defaults else { return }
        guard !registros.isEmpty else {
            defaults.removeObject(forKey: key)
            return
        }
        do {
            defaults.set(try JSONEncoder().encode(Array(registros.prefix(maximo))), forKey: key)
        } catch {
            #if DEBUG
            print("ApplePayPendienteServidorCola: Error: \(error)")
            #endif
        }
    }

    static func guardar(_ registro: ApplePayPendienteRegistro, defaults: UserDefaults?, now: Date = .now) {
        var lista = leer(defaults: defaults, now: now).filter { $0.id != registro.id }
        lista.insert(registro, at: 0)
        escribir(lista, defaults: defaults)
    }

    static func quitar(id: String, defaults: UserDefaults?, now: Date = .now) {
        escribir(leer(defaults: defaults, now: now).filter { $0.id != id }, defaults: defaults)
    }
}

/// Registrar el pago de Apple Pay en el gateway desde el intent (2.4, apple-pay-banco-sin-doble-aviso). El gateway lo
/// usa para no mandar la notificación del correo del banco del mismo pago (`gateway/src/mail/email.ts`, paso 8).
///
/// **Paso 0, medido en código (12-dic)**: la sesión de la nube se lee con el teléfono bloqueado (refresh token con
/// `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, `CloudAuthKeychainStorage`), pero el `keyId` de App Attest no
/// (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, `KeychainService`). Por eso esta ruta va solo con la sesión y no pide
/// App Attest (YAL-714): se registra en el acto también con el teléfono bloqueado. Si no hay red o vence el límite, el
/// registro queda en la cola del App Group y lo manda la siguiente ejecución del intent: en ese caso el aviso del banco de
/// ESTE pago sale como hoy, y el respaldo de la extensión `YalaNotificacionSinDuplicar` sigue cambiando su texto.
///
/// Sin correo del banco configurado, sin la nube o sin sesión no se registra nada: el gateway no tiene correo que
/// callar. Cualquier fallo deja todo como hoy.
@MainActor
enum ApplePayPendienteServidor {
    /// El tope de todo el registro (sesión y red). El intent no espera más que esto, y la tarjeta y el aviso de
    /// Apple Pay no esperan nada: salen antes.
    nonisolated static let limite: Duration = .milliseconds(2500)

    /// ¿Hay a quién avisar? Pura, para las pruebas. Las mismas condiciones con que la app trae la cola del correo
    /// (`BankEmailDraftService.shouldSync`): el reenvío configurado, la nube, una sesión y ningún cierre en marcha.
    nonisolated static func debeRegistrar(isSetUp: Bool, storageIsCloud: Bool, hasSession: Bool, wipeArmed: Bool) -> Bool {
        isSetUp && storageIsCloud && hasSession && !wipeArmed
    }

    static func debeRegistrarAhora() -> Bool {
        debeRegistrar(
            isSetUp: BankEmailSetupStore.isSetUp(),
            storageIsCloud: CloudSyncFlags.storageMode == .cloud,
            hasSession: CloudAuthService.shared.hasSession,
            wipeArmed: StorageModePersistence.isSignOutWipeArmed()
        )
    }

    /// Guarda el registro en la cola (por si el proceso del intent muere a medias), lo manda y, si sobra tiempo, manda
    /// lo que quedó de antes. Todo dentro de `limit`. Lo que no salió se queda en la cola para la próxima.
    @discardableResult
    static func registrar(
        _ registro: ApplePayPendienteRegistro,
        client: BankEmailClient,
        defaults: UserDefaults? = ApplePayPendienteServidorCola.defaults,
        limit: Duration = limite,
        now: Date = .now,
        clock: ContinuousClock = ContinuousClock()
    ) async -> [String: ApplePayPendienteEnvio] {
        ApplePayPendienteServidorCola.guardar(registro, defaults: defaults, now: now)
        let deadline = clock.now.advanced(by: limit)
        let pendientes = [registro] + ApplePayPendienteServidorCola.leer(defaults: defaults, now: now).filter { $0.id != registro.id }
        var resultados: [String: ApplePayPendienteEnvio] = [:]
        for item in pendientes {
            let resto = clock.now.duration(to: deadline)
            guard resto > .milliseconds(50) else { break }
            let envio = await client.registerApplePayPending(item, limit: resto)
            resultados[item.id] = envio
            if !envio.sigueEnCola { ApplePayPendienteServidorCola.quitar(id: item.id, defaults: defaults, now: now) }
            // Sin red o sin sesión, lo de antes tampoco va a salir ahora: no gastar el resto del tiempo.
            if envio == .reintentar { break }
        }
        return resultados
    }

    /// El primero que llegue: el trabajo o el límite. Con una continuación y no con un `TaskGroup`, que al cerrarse
    /// esperaría al hijo colgado (la misma razón que `AppAttestClient`, regla «La espera al token tiene techo»).
    static func primero<T: Sendable>(_ work: Task<T, Never>, limit: Duration, alVencer: T) async -> T {
        let una = UnaVez()
        return await withCheckedContinuation { (continuation: CheckedContinuation<T, Never>) in
            Task { @MainActor in
                let valor = await work.value
                if una.tomar() { continuation.resume(returning: valor) }
            }
            Task { @MainActor in
                do {
                    try await Task.sleep(for: limit)
                } catch {
                    #if DEBUG
                    print("ApplePayPendienteServidor: Error: \(error)")
                    #endif
                }
                if una.tomar() {
                    work.cancel()
                    continuation.resume(returning: alVencer)
                }
            }
        }
    }

    @MainActor
    private final class UnaVez {
        private var tomada = false
        func tomar() -> Bool {
            guard !tomada else { return false }
            tomada = true
            return true
        }
    }
}
