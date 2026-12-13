//
//  ApplePayPendienteServidorTests.swift
//  YalaTests
//
//  Apple Pay y banco sin doble aviso (2.4, 12-dic): el intent registra el pago en el gateway para que el correo del banco
//  del mismo pago no mande su notificación. Lo que fija, por gravedad si se rompiera:
//   - el registro nunca tarda más que su límite, aunque la red o el attest se cuelguen (el intent tiene poco presupuesto);
//   - sin el reenvío del banco, sin la nube o sin sesión no se registra nada, y sin token no sale ninguna petición;
//   - el cuerpo: importe con signo, moneda ambigua = null, últimos 4 (nunca el nombre de la tarjeta), huso del teléfono;
//   - el par de transporte del método nuevo (regla `gateway-attest.md`): attest vivo ⇒ cabecera, nil ⇒ sin ella;
//   - lo que no salió se queda en la cola del App Group y sale en la siguiente ejecución; lo de más de 6 h se descarta.
//

import Foundation
import Testing
@testable import Yala

private final class ApplePayStubSession: SyncHTTPSession, @unchecked Sendable {
    var status = 200
    var body = Data(#"{"registered":true,"expired":false}"#.utf8)
    /// La red colgada: no responde hasta que cancelen la petición.
    var colgada = false
    private(set) var requests: [URLRequest] = []

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        if colgada {
            await esperarCancelacion()
            throw CancellationError()
        }
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (body, response)
    }
}

/// No vuelve hasta que cancelen la tarea: una red o un attest colgados, sin dormir un tiempo fijo.
private func esperarCancelacion() async {
    let (nunca, continuacion) = AsyncStream.makeStream(of: Never.self)
    for await _ in nunca {}
    continuacion.finish() // la mantiene viva hasta aquí: sin ella el stream acabaría solo
}

@Suite("Apple Pay y banco sin doble aviso · registro en el gateway", .serialized)
@MainActor
struct ApplePayPendienteServidorTests {
    private let base = URL(fileURLWithPath: "/") // nunca sale a la red: la sesión es un stub
    private let lima = TimeZone(identifier: "America/Lima") ?? .gmt

    /// El «ahora» de las pruebas: el pago de Jürgen del 12-dic, 08:05 de Lima.
    private let ahora = Date(timeIntervalSince1970: 1_797_066_300)

    private func registro(id: String = "applepay:uno", paidAtMs: Double? = nil) -> ApplePayPendienteRegistro {
        ApplePayPendienteRegistro(
            id: id, amount: -954, currency: "PEN", merchant: "El Pv Miraflores", last4: nil,
            paidAtMs: paidAtMs ?? ahora.timeIntervalSince1970 * 1000, utcOffsetMin: -300)
    }

    private func cola() -> UserDefaults {
        makeIsolatedDefaults(prefix: "applepay-pendiente")
    }

    private func json(_ request: URLRequest?) throws -> [String: Any] {
        let body = try #require(request?.httpBody)
        return try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: - El cuerpo

    @Test func elCuerpo_llevaImporteConSigno_monedaYUltimos4_niElNombreDeLaTarjeta() throws {
        let parsed = try #require(ApplePayAmountParser.parse("S/ 954.00"))
        let r = ApplePayPendienteRegistro.make(
            referencia: "applepay:x", parsed: parsed, merchant: "  El Pv Miraflores ", card: "BCP Visa •••• 9523",
            savedAt: 1_797_000_000.25, timeZone: lima)
        #expect(r.amount == -954)
        #expect(r.currency == "PEN")
        #expect(r.merchant == "El Pv Miraflores")
        #expect(r.last4 == "9523")
        #expect(r.paidAtMs == 1_797_000_000_250)
        #expect(r.utcOffsetMin == -300)
        let cuerpo = r.cuerpo
        #expect(cuerpo["last4"] as? String == "9523")
        #expect(!cuerpo.values.contains { ($0 as? String)?.contains("BCP Visa") == true })
    }

    @Test func monedaAmbigua_viajaComoNull() async throws {
        let parsed = try #require(ApplePayAmountParser.parse("$32.04"))
        #expect(parsed.ambiguousSymbol != nil)
        let r = ApplePayPendienteRegistro.make(referencia: "applepay:x", parsed: parsed, merchant: "", card: "", savedAt: 1, timeZone: lima)
        #expect(r.currency == nil)
        #expect(r.merchant == nil)
        #expect(r.last4 == nil)
        let session = ApplePayStubSession()
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        _ = await client.registerApplePayPending(r)
        let body = try json(session.requests.last)
        #expect(body["currency"] is NSNull)
        #expect(body["merchant"] is NSNull)
        #expect(body["last4"] is NSNull)
        #expect(body["amount"] as? Double == -32.04)
    }

    @Test func unReembolso_tambienSeMandaComoGasto_yElComercioSeRecortaA40() throws {
        let parsed = try #require(ApplePayAmountParser.parse("-S/ 10.00"))
        let r = ApplePayPendienteRegistro.make(
            referencia: "applepay:x", parsed: parsed, merchant: String(repeating: "X", count: 60), card: "", savedAt: 1, timeZone: lima)
        #expect(r.amount == -10)
        #expect(r.merchant?.count == 40)
    }

    // MARK: - El transporte

    @Test func vaAlaRutaNueva_yElAttestVivo_viajaEnLaCabecera_yNil_noViaja() async throws {
        let session = ApplePayStubSession()
        let con = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        #expect(await con.registerApplePayPending(registro()) == .registrado)
        let enviada = try #require(session.requests.last)
        #expect(enviada.httpMethod == "POST")
        #expect(enviada.url?.path.hasSuffix("mail/applepay-pendiente") == true)
        #expect(enviada.value(forHTTPHeaderField: "X-Yala-Attest-Session") == "Bearer tok")
        #expect(enviada.value(forHTTPHeaderField: "Authorization") == "Bearer jwt")
        #expect(enviada.timeoutInterval <= 2.5)
        let sin = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { nil }, urlSession: session)
        _ = await sin.registerApplePayPending(registro())
        #expect(session.requests.last?.value(forHTTPHeaderField: "X-Yala-Attest-Session") == nil)
    }

    @Test func sinSesion_noSaleNingunaPeticion_yQuedaParaReintentar() async {
        let session = ApplePayStubSession()
        let client = BankEmailClient(baseURL: base, tokenProvider: { nil }, urlSession: session)
        #expect(await client.registerApplePayPending(registro()) == .reintentar)
        #expect(session.requests.isEmpty)
    }

    @Test(arguments: [
        (200, #"{"registered":true,"expired":false}"#, ApplePayPendienteEnvio.registrado),
        (200, #"{"registered":false,"expired":true}"#, .caducado),
        (400, #"{"error":{"type":"yala_bad_request"}}"#, .rechazado(status: 400)),
        (401, #"{"error":{"type":"yala_attest_required","code":"yala_attest_required","message":"x"}}"#, .reintentar),
        (503, #"{"error":{"type":"yala_unavailable"}}"#, .reintentar),
        (500, #"{"error":{"type":"yala_unavailable","message":"no such table"}}"#, .reintentar),
    ])
    func cadaRespuesta_dice_siSeReintenta(status: Int, body: String, esperado: ApplePayPendienteEnvio) async {
        let session = ApplePayStubSession()
        session.status = status
        session.body = Data(body.utf8)
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        #expect(await client.registerApplePayPending(registro()) == esperado)
    }

    // MARK: - El límite de tiempo

    @Test func unaRedColgada_noPasaDelLimite() async {
        let session = ApplePayStubSession()
        session.colgada = true
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        let reloj = ContinuousClock()
        let inicio = reloj.now
        let envio = await client.registerApplePayPending(registro(), limit: .milliseconds(300))
        #expect(envio == .reintentar)
        #expect(inicio.duration(to: reloj.now) < .seconds(2))
    }

    @Test func unAttestColgado_tampocoPasaDelLimite() async {
        let session = ApplePayStubSession()
        let client = BankEmailClient(
            baseURL: base, tokenProvider: { "jwt" },
            attestProvider: {
                await esperarCancelacion()
                return nil
            },
            urlSession: session)
        let reloj = ContinuousClock()
        let inicio = reloj.now
        #expect(await client.registerApplePayPending(registro(), limit: .milliseconds(300)) == .reintentar)
        #expect(inicio.duration(to: reloj.now) < .seconds(2))
    }

    @Test func elLimitePorDefecto_esCorto() {
        #expect(ApplePayPendienteServidor.limite <= .seconds(3))
    }

    // MARK: - Cuándo se registra

    @Test func soloSeRegistra_conElReenvio_laNube_yUnaSesion() {
        #expect(ApplePayPendienteServidor.debeRegistrar(isSetUp: true, storageIsCloud: true, hasSession: true, wipeArmed: false))
        #expect(!ApplePayPendienteServidor.debeRegistrar(isSetUp: false, storageIsCloud: true, hasSession: true, wipeArmed: false))
        #expect(!ApplePayPendienteServidor.debeRegistrar(isSetUp: true, storageIsCloud: false, hasSession: true, wipeArmed: false))
        #expect(!ApplePayPendienteServidor.debeRegistrar(isSetUp: true, storageIsCloud: true, hasSession: false, wipeArmed: false))
        #expect(!ApplePayPendienteServidor.debeRegistrar(isSetUp: true, storageIsCloud: true, hasSession: true, wipeArmed: true))
    }

    // MARK: - La cola del App Group

    @Test func loQueNoSalio_quedaEnLaCola_ySaleLaSiguienteVez_conLoNuevo() async throws {
        let defaults = cola()
        let session = ApplePayStubSession()
        session.status = 503
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        let primero = await ApplePayPendienteServidor.registrar(registro(id: "applepay:a"), client: client, defaults: defaults, now: ahora)
        #expect(primero["applepay:a"] == .reintentar)
        #expect(ApplePayPendienteServidorCola.leer(defaults: defaults, now: ahora).map(\.id) == ["applepay:a"])

        session.status = 200
        let segundo = await ApplePayPendienteServidor.registrar(registro(id: "applepay:b"), client: client, defaults: defaults, now: ahora)
        #expect(segundo["applepay:b"] == .registrado)
        #expect(segundo["applepay:a"] == .registrado)
        #expect(ApplePayPendienteServidorCola.leer(defaults: defaults, now: ahora).isEmpty)
        // Primero lo nuevo: es el que todavía puede callar un correo que está por llegar.
        let ids = try session.requests.suffix(2).map { try json($0)["id"] as? String }
        #expect(ids == ["applepay:b", "applepay:a"])
    }

    @Test func sinRed_noGastaElTiempo_enLoDeAntes() async throws {
        let defaults = cola()
        ApplePayPendienteServidorCola.guardar(registro(id: "applepay:viejo"), defaults: defaults, now: ahora)
        let session = ApplePayStubSession()
        session.status = 503
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        await ApplePayPendienteServidor.registrar(registro(id: "applepay:nuevo"), client: client, defaults: defaults, now: ahora)
        #expect(session.requests.count == 1)
        #expect(Set(ApplePayPendienteServidorCola.leer(defaults: defaults, now: ahora).map(\.id)) == ["applepay:nuevo", "applepay:viejo"])
    }

    @Test func loDeMasDe6Horas_seDescarta_sinMandarlo() {
        let defaults = cola()
        let viejo = registro(id: "applepay:viejo", paidAtMs: (ahora.timeIntervalSince1970 - 7 * 3600) * 1000)
        ApplePayPendienteServidorCola.escribir([viejo, registro(id: "applepay:hoy")], defaults: defaults)
        #expect(ApplePayPendienteServidorCola.leer(defaults: defaults, now: ahora).map(\.id) == ["applepay:hoy"])
    }

    @Test func laColaTieneTecho() {
        let defaults = cola()
        for i in 0..<30 { ApplePayPendienteServidorCola.guardar(registro(id: "applepay:\(i)"), defaults: defaults, now: ahora) }
        let lista = ApplePayPendienteServidorCola.leer(defaults: defaults, now: ahora)
        #expect(lista.count == ApplePayPendienteServidorCola.maximo)
        #expect(lista.first?.id == "applepay:29")
    }
}
