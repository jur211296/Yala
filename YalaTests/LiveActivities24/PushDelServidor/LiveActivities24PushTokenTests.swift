//
//  LiveActivities24PushTokenTests.swift
//  YalaTests
//
//  Live Activity de Apple Pay que cierra el servidor (2.4, pieza 2b, YAL-408). Lo que fija, por gravedad si se rompiera:
//   - sin a quién preguntar (sin reenvío, nube o sesión) o sin importe legible no hay cierre por servidor: la tarjeta se
//     abre sin token y se termina en el acto, como hoy;
//   - el servidor solo cierra si contesta `cierre_por_push: true`; ausente, un error o el límite vencido son `false`;
//   - el cuerpo: el de la 2a (mismo `id`) más el token en hex, el sandbox, los dos estados como objetos y `vence_en` en ms;
//   - el estado viaja con la codificación que ActivityKit lee de un push (vuelve igual con el `JSONDecoder` por defecto);
//   - los dos estados: «El banco lo confirmó» con los botones de la propuesta, y el vencido sin botones;
//   - el par de transporte del método nuevo (regla `gateway-attest.md`).
//

import Foundation
import Testing
@testable import Yala

private final class PushTokenStubSession: SyncHTTPSession, @unchecked Sendable {
    var status = 200
    var body = Data(#"{"registered":true,"expired":false,"cierre_por_push":true}"#.utf8)
    var colgada = false
    private(set) var requests: [URLRequest] = []

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        if colgada {
            let (nunca, continuacion) = AsyncStream.makeStream(of: Never.self)
            for await _ in nunca {}
            continuacion.finish()
            throw CancellationError()
        }
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (body, response)
    }
}

@Suite("Live Activity de Apple Pay · cierre por el servidor", .serialized)
@MainActor
struct LiveActivities24PushTokenTests {
    private let base = URL(fileURLWithPath: "/")
    /// El pago de Jürgen del 12-dic, 08:05 de Lima.
    private let ahora = Date(timeIntervalSince1970: 1_797_066_300)

    private func datos(cuenta: String? = "BCP Soles", sub: String? = "Restaurantes") -> ApplePayTarjetaDatos {
        ApplePayTarjetaDatos(referencia: "applepay:prueba", monto: "S/ 954.00", comercio: "El Pv Miraflores",
                             tarjeta: "BCP Visa", cuentaID: cuenta.map { _ in "id-cuenta" }, cuentaNombre: cuenta,
                             subcategoriaID: sub.map { _ in "id-sub" }, subcategoriaNombre: sub, clave: nil,
                             creadaEn: 1_000_000)
    }

    private func pendiente(_ monto: String = "S/ 954.00") -> ApplePayPendingExpense {
        ApplePayPendingExpense(rawAmount: monto, merchant: " El Pv Miraflores ", savedAt: ahora.timeIntervalSince1970,
                               card: "BCP Visa •••• 9523")
    }

    private func registro() -> ApplePayPendienteRegistro {
        ApplePayPendienteRegistro(id: "applepay:uno", amount: -954, currency: "PEN", merchant: "El Pv Miraflores",
                                  last4: "9523", paidAtMs: ahora.timeIntervalSince1970 * 1000, utcOffsetMin: -300)
    }

    // MARK: - Cuándo hay cierre por servidor

    @Test func sinAQuienPreguntar_noHayCierre_yLaTarjetaSeAbreComoHoy() {
        let cierre = LiveActivities24PushToken.cierrePorServidor(
            pendiente: pendiente(), referencia: "applepay:uno",
            confirmado: LiveActivities24ApplePay.estadoConfirmado(datos()),
            vencido: LiveActivities24ApplePay.estadoVencido(datos()), puedeRegistrar: false)
        #expect(cierre == nil)
    }

    @Test func conAQuienPreguntar_hayCierre() {
        let cierre = LiveActivities24PushToken.cierrePorServidor(
            pendiente: pendiente(), referencia: "applepay:uno",
            confirmado: LiveActivities24ApplePay.estadoConfirmado(datos()),
            vencido: LiveActivities24ApplePay.estadoVencido(datos()), puedeRegistrar: true)
        #expect(cierre != nil)
    }

    @Test func sinImporteLegible_noHayCierre() {
        let cierre = LiveActivities24PushToken.cierrePorServidor(
            pendiente: pendiente("lo que sea"), referencia: "applepay:uno",
            confirmado: LiveActivities24ApplePay.estadoConfirmado(datos()),
            vencido: LiveActivities24ApplePay.estadoVencido(datos()), puedeRegistrar: true)
        #expect(cierre == nil)
    }

    @Test func elRegistro_esElDeLaPieza2a_conElMismoId() throws {
        let r = try #require(LiveActivities24PushToken.registro(pendiente(), referencia: "applepay:uno"))
        #expect(r.id == "applepay:uno")
        #expect(r.amount == -954)
        #expect(r.merchant == "El Pv Miraflores")
        #expect(r.last4 == "9523")
        #expect(r.paidAtMs == (ahora.timeIntervalSince1970 * 1000).rounded())
    }

    // MARK: - El cuerpo

    @Test func elCuerpo_llevaLoDeLa2aMasElTokenLosEstadosYElVencimiento() throws {
        let confirmado = LiveActivities24ApplePay.estadoConfirmado(datos())
        let vencido = LiveActivities24ApplePay.estadoVencido(datos())
        let vence = ahora.addingTimeInterval(300)
        let cuerpo = try #require(LiveActivities24PushToken.cuerpo(
            registro: registro(), token: Data([0x0A, 0xFF, 0x01]), sandbox: true,
            confirmado: confirmado, vencido: vencido, venceEn: vence))
        #expect(cuerpo["id"] as? String == "applepay:uno")
        #expect(cuerpo["amount"] as? Double == -954)
        #expect(cuerpo["activity_push_token"] as? String == "0aff01")
        #expect(cuerpo["activity_push_sandbox"] as? Bool == true)
        #expect(cuerpo["vence_en"] as? Double == (vence.timeIntervalSince1970 * 1000).rounded())
        let estadoConfirmado = try #require(cuerpo["estado_confirmado"] as? [String: Any])
        #expect(estadoConfirmado["titulo"] as? String == confirmado.titulo)
        let estadoVencido = try #require(cuerpo["estado_vencido"] as? [String: Any])
        #expect((estadoVencido["botones"] as? [Any])?.isEmpty == true)
        // Pasa por JSONSerialization igual que lo manda el cliente.
        #expect(JSONSerialization.isValidJSONObject(cuerpo))
    }

    @Test func sinToken_noHayCuerpo() {
        let estado = LiveActivities24ApplePay.estadoVencido(datos())
        #expect(LiveActivities24PushToken.cuerpo(
            registro: registro(), token: Data(), sandbox: false, confirmado: estado, vencido: estado, venceEn: ahora) == nil)
    }

    @Test func elEstado_vuelveIgualConLaCodificacionDeUnPush() throws {
        var estado = LiveActivities24ApplePay.estadoConfirmado(datos())
        estado.relojDesde = ahora // una fecha dentro: ActivityKit la lee en segundos desde 2001
        let objeto = try #require(LiveActivities24PushToken.estadoJSON(estado))
        #expect(objeto["relojDesde"] as? Double == ahora.timeIntervalSinceReferenceDate)
        let data = try JSONSerialization.data(withJSONObject: objeto)
        #expect(try JSONDecoder().decode(TarjetaVivaEstado.self, from: data) == estado)
    }

    @Test func elTokenEnHex_esMinusculaYConCeros() {
        #expect(LiveActivities24PushToken.hex(Data([0x00, 0x0F, 0xA0])) == "000fa0")
    }

    // MARK: - Los dos estados

    @Test func confirmado_cambiaElTitulo_yConservaLosBotonesDeLaPropuesta() {
        let propuesta = LiveActivities24ApplePay.estado(datos(), fase: .propuesta)
        let confirmado = LiveActivities24ApplePay.estadoConfirmado(datos())
        #expect(confirmado.titulo == LiveActivities24Texto.ApplePay.confirmadoTitulo)
        #expect(confirmado.titulo != propuesta.titulo)
        #expect(confirmado.botones == propuesta.botones)
        #expect(confirmado.cifra == propuesta.cifra)
        #expect(confirmado.resumenAccesible.hasPrefix(confirmado.titulo))
    }

    @Test func confirmado_tieneSuTextoTraducido() {
        #expect(LiveActivities24Texto.ApplePay.confirmadoTitulo != "liveActivities24.applePay.confirmado.titulo")
    }

    @Test func vencido_esLaPropuestaSinBotones() {
        var propuesta = LiveActivities24ApplePay.estado(datos(), fase: .propuesta)
        let vencido = LiveActivities24ApplePay.estadoVencido(datos())
        #expect(!propuesta.botones.isEmpty)
        #expect(vencido.botones.isEmpty)
        propuesta.botones = []
        #expect(vencido == propuesta)
    }

    // MARK: - La respuesta del gateway

    @Test(arguments: [
        (200, #"{"registered":true,"expired":false,"cierre_por_push":true}"#, true),
        (200, #"{"registered":true,"expired":false,"cierre_por_push":false}"#, false),
        (200, #"{"registered":true,"expired":false}"#, false),
        (200, #"no es json"#, false),
        (400, #"{"error":"bad"}"#, false),
        (500, #"{"error":"boom"}"#, false),
    ])
    func soloCierraSiElServidorLoDice(status: Int, body: String, esperado: Bool) async {
        let session = PushTokenStubSession()
        session.status = status
        session.body = Data(body.utf8)
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        #expect(await client.registerLiveActivityToken(["id": "applepay:uno"]) == esperado)
    }

    @Test func laRedColgada_noPasaDelLimite_yNoCierra() async {
        let session = PushTokenStubSession()
        session.colgada = true
        let client = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        let reloj = ContinuousClock()
        let inicio = reloj.now
        #expect(await client.registerLiveActivityToken(["id": "applepay:uno"], limit: .milliseconds(200)) == false)
        #expect(inicio.duration(to: reloj.now) < .seconds(2))
    }

    @Test func sinSesion_noSaleNingunaPeticion_yNoCierra() async {
        let session = PushTokenStubSession()
        let client = BankEmailClient(baseURL: base, tokenProvider: { nil }, urlSession: session)
        #expect(await client.registerLiveActivityToken(["id": "applepay:uno"]) == false)
        #expect(session.requests.isEmpty)
    }

    @Test func parDeTransporte_attestVivoLlevaCabecera_yNilNo() async throws {
        let session = PushTokenStubSession()
        let con = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        _ = await con.registerLiveActivityToken(["id": "applepay:uno", "activity_push_token": "0aff01"])
        let enviada = try #require(session.requests.last)
        #expect(enviada.httpMethod == "POST")
        #expect(enviada.url?.path.hasSuffix("mail/applepay-pendiente") == true)
        #expect(enviada.value(forHTTPHeaderField: "X-Yala-Attest-Session") == "Bearer tok")
        let data = try #require(enviada.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(body["activity_push_token"] as? String == "0aff01")

        let sin = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { nil }, urlSession: session)
        _ = await sin.registerLiveActivityToken(["id": "applepay:uno"])
        #expect(session.requests.last?.value(forHTTPHeaderField: "X-Yala-Attest-Session") == nil)
    }
}
