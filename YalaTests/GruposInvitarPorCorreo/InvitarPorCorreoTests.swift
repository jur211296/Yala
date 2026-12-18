//
//  InvitarPorCorreoTests.swift
//  YalaTests
//
//  Grupos: invitar por correo (YAL-40). Validación y lista, enmascarado, lo que se recuerda en el teléfono, el aviso del
//  tope, el contrato con `POST /groups/invite-email` y los textos en los 16 idiomas.
//

import Foundation
import Testing

@testable import Yala

@Suite("Invitar por correo · validación y lista")
struct InvitarPorCorreoLogicTests {

    @Test(arguments: [
        ("ana.lopez@gmail.com", "ana.lopez@gmail.com"),
        ("  Ana.Lopez@Gmail.COM \n", "ana.lopez@gmail.com"),
        ("ana+yala@sub.empresa.com.pe", "ana+yala@sub.empresa.com.pe"),
    ])
    func correoValido_quedaNormalizado(_ caso: (String, String)) {
        #expect(InvitarPorCorreoLogic.normalizar(caso.0) == caso.1)
    }

    @Test(arguments: ["", "ana", "ana@", "@gmail.com", "ana@gmail", "ana@gmail.c", "ana lopez@gmail.com", "ana@@gmail.com",
                      ".ana@gmail.com", "ana.@gmail.com", "ana..lopez@gmail.com", "ana@-gmail.com", "ana@gmail.com>",
                      "ana@gmail.com\nbcc:x@y.com"])
    func correoInvalido(_ texto: String) {
        #expect(InvitarPorCorreoLogic.normalizar(texto) == nil)
    }

    @Test func correoDemasiadoLargo_noVale() {
        #expect(InvitarPorCorreoLogic.normalizar(String(repeating: "a", count: 65) + "@gmail.com") == nil)
        let dominio = Array(repeating: String(repeating: "b", count: 60), count: 5).joined(separator: ".")
        #expect(InvitarPorCorreoLogic.normalizar("ana@\(dominio).com") == nil)
    }

    @Test func variosDeGolpe_sinRepetidos_yLoMaloSeQuedaEnElCampo() {
        let r = InvitarPorCorreoLogic.anadir("ana@x.com, LUIS@x.com; ana@x.com malo", a: ["bea@x.com"])
        #expect(r.correos == ["bea@x.com", "ana@x.com", "luis@x.com"])
        #expect(r.resto == "malo")
        #expect(r.problema == .invalido)
    }

    @Test func repetido_seDice_yNoSeAnade() {
        let r = InvitarPorCorreoLogic.anadir("ANA@x.com", a: ["ana@x.com"])
        #expect(r == .init(correos: ["ana@x.com"], resto: "", problema: .repetido))
    }

    @Test func elVeintiuno_seQuedaEnElCampo() {
        let veinte = (1...20).map { "p\($0)@x.com" }
        let r = InvitarPorCorreoLogic.anadir("otro@x.com", a: veinte)
        #expect(r == .init(correos: veinte, resto: "otro@x.com", problema: .demasiados))
    }

    @Test func enmascarado() {
        #expect(InvitarPorCorreoLogic.enmascarar("ana.lopez@gmail.com") == "a…@gmail.com")
        #expect(InvitarPorCorreoLogic.enmascarar("a@x.com") == "a…@x.com")
        #expect(InvitarPorCorreoLogic.enmascarar("sin-arroba") == "…")
    }

    @Test func fallos_seTraducen() {
        func f(_ e: Error) -> InvitarPorCorreoLogic.Fallo { InvitarPorCorreoLogic.fallo(de: e, attestUnavailable: false) }
        #expect(f(InvitarPorCorreoError.limite(quedan: 0)) == .limite(quedan: 0))
        #expect(f(InvitarPorCorreoError.sinConexion) == .sinConexion)
        #expect(f(InvitarPorCorreoError.sinPermiso) == .sinPermiso)
        #expect(f(GroupsRPCError.sessionExpired) == .sesion)
        #expect(f(InvitarPorCorreoError.noDisponible) == .noDisponible)
    }

    @Test @MainActor func avisoDelTope_agotadoOConLosQueQuedan() {
        #expect(InvitarPorCorreoLogic.Fallo.limite(quedan: 0).mensaje == L10n.InvitarPorCorreo.limite)
        let quedan = InvitarPorCorreoLogic.Fallo.limite(quedan: 3).mensaje
        #expect(quedan == L10n.InvitarPorCorreo.quedan(3))
        #expect(quedan.contains("3"))
    }
}

@Suite("Invitar por correo · lo que recuerda el teléfono")
struct InvitacionesPorCorreoStoreTests {
    private let ahora = Date(timeIntervalSince1970: 1_800_000_000)

    private func conAlmacen(_ cuerpo: (UserDefaults) throws -> Void) throws {
        let nombre = "invitar-por-correo-\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: nombre))
        defer { defaults.removePersistentDomain(forName: nombre) }
        try cuerpo(defaults)
    }

    @Test func porCuentaYGrupo_reenviarNoDuplica_yCaducaConElEnlace() throws {
        try conAlmacen { d in
            InvitacionesPorCorreoStore.apuntar(["ana@x.com", "luis@x.com"], cuenta: "A", grupo: "G1", now: ahora, d)
            InvitacionesPorCorreoStore.apuntar(["ana@x.com"], cuenta: "A", grupo: "G2", now: ahora, d)
            let luego = ahora.addingTimeInterval(3600)
            InvitacionesPorCorreoStore.apuntar(["ana@x.com"], cuenta: "A", grupo: "G1", now: luego, d)

            #expect(InvitacionesPorCorreoStore.vigentes(cuenta: "A", grupo: "G1", now: luego, d).map(\.correo)
                    == ["ana@x.com", "luis@x.com"])
            #expect(InvitacionesPorCorreoStore.vigentes(cuenta: "B", grupo: "G1", now: luego, d).isEmpty)
            let alos7dias = ahora.addingTimeInterval(InvitacionesPorCorreoStore.vigencia)
            #expect(InvitacionesPorCorreoStore.vigentes(cuenta: "A", grupo: "G1", now: alos7dias, d).map(\.correo)
                    == ["ana@x.com"])
        }
    }

    @Test @MainActor func cambiarDePersona_lasBorra() throws {
        try conAlmacen { d in
            InvitacionesPorCorreoStore.apuntar(["ana@x.com"], cuenta: "A", grupo: "G1", now: ahora, d)
            DataWipeService.removeGroupsDomainPreferenceKeys(from: d)
            #expect(d.data(forKey: InvitacionesPorCorreoStore.key) == nil)
        }
    }
}

@Suite("Invitar por correo · la hoja")
@MainActor
struct InvitarPorCorreoModelTests {

    private func modelo(_ d: UserDefaults, _ enviar: @escaping InvitarPorCorreoModel.Enviar) -> InvitarPorCorreoModel {
        InvitarPorCorreoModel(grupo: "G1", cuenta: "A", defaults: d, enviar: enviar)
    }

    private func almacen() throws -> (UserDefaults, () -> Void) {
        let nombre = "invitar-por-correo-\(UUID().uuidString)"
        let d = try #require(testDefaults(suiteName: nombre))
        return (d, { d.removePersistentDomain(forName: nombre) })
    }

    @Test func enviar_mandaLaListaYLoQueSigueEnElCampo() async throws {
        let (d, limpiar) = try almacen(); defer { limpiar() }
        var mandados: [String] = []
        let m = modelo(d) { _, correos in mandados = correos; return .init(sent: correos, failed: []) }
        m.texto = "ana@x.com"; m.anadirLoEscrito()
        m.texto = "luis@x.com"
        #expect(await m.enviarLista())
        #expect(mandados == ["ana@x.com", "luis@x.com"])
        #expect(m.correos.isEmpty)
        #expect(InvitacionesPorCorreoStore.vigentes(cuenta: "A", grupo: "G1", d).count == 2)
    }

    @Test func unoMalEscrito_noMandaNada() async throws {
        let (d, limpiar) = try almacen(); defer { limpiar() }
        var llamadas = 0
        let m = modelo(d) { _, c in llamadas += 1; return .init(sent: c, failed: []) }
        m.texto = "ana@x.com ana@"
        #expect(await m.enviarLista() == false)
        #expect(llamadas == 0)
        #expect(m.aviso == L10n.InvitarPorCorreo.invalido)
    }

    @Test func tope_avisa_conservaLaLista_yNoApuntaNada() async throws {
        let (d, limpiar) = try almacen(); defer { limpiar() }
        let m = modelo(d) { _, _ in throw InvitarPorCorreoError.limite(quedan: 0) }
        m.texto = "ana@x.com"
        #expect(await m.enviarLista() == false)
        #expect(m.aviso == L10n.InvitarPorCorreo.limite)
        #expect(m.correos == ["ana@x.com"])
        #expect(InvitacionesPorCorreoStore.vigentes(cuenta: "A", grupo: "G1", d).isEmpty)
    }

    @Test func algunosNoSalen_quedanEnLaListaYSeNombran() async throws {
        let (d, limpiar) = try almacen(); defer { limpiar() }
        let m = modelo(d) { _, _ in .init(sent: ["ana@x.com"], failed: ["luis@x.com"]) }
        m.texto = "ana@x.com luis@x.com"
        #expect(await m.enviarLista() == false)
        #expect(m.correos == ["luis@x.com"])
        #expect(m.aviso?.contains("luis@x.com") == true)
        #expect(InvitacionesPorCorreoStore.vigentes(cuenta: "A", grupo: "G1", d).map(\.correo) == ["ana@x.com"])
    }

    @Test func unaComaTerminaElCorreo() throws {
        let (d, limpiar) = try almacen(); defer { limpiar() }
        let m = modelo(d) { _, c in .init(sent: c, failed: []) }
        m.texto = "ana@x.com,"; m.alEscribir()
        #expect(m.correos == ["ana@x.com"])
        #expect(m.texto.isEmpty)
    }
}

@Suite("Invitar por correo · contrato con el gateway", .serialized)
@MainActor
struct InvitarPorCorreoClientTests {

    private final class Stub: SyncHTTPSession, @unchecked Sendable {
        let status: Int
        let cuerpo: String
        let cabeceras: [String: String]
        let error: Error?
        private(set) var peticion: URLRequest?
        init(_ status: Int = 200, _ cuerpo: String = #"{"sent":["ana@x.com"],"failed":[]}"#, cabeceras: [String: String] = [:],
             error: Error? = nil) {
            self.status = status; self.cuerpo = cuerpo; self.cabeceras = cabeceras; self.error = error
        }
        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            peticion = request
            if let error { throw error }
            let url = try #require(request.url)
            let r = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: cabeceras))
            return (Data(cuerpo.utf8), r)
        }
    }

    private func error(_ tipo: String) -> String { #"{"error":{"type":"\#(tipo)","code":"\#(tipo)","message":"\#(tipo)"}}"# }

    private func enviar(_ stub: Stub, token: String? = "jwt", renueva: Bool = true, attest: String? = "att")
        async throws -> InvitarPorCorreoResultado {
        let base = try #require(URL(string: "https://gw.test"))
        return try await InvitarPorCorreoClient(
            baseURL: base, tokenProvider: { token }, canRenewSession: { renueva }, attestProvider: { attest },
            urlSession: stub).enviar(groupID: "SplitGroup-Z", correos: ["ana@x.com"], idioma: "es-419")
    }

    @Test func peticion_rutaCuerpoYAttest() async throws {
        let racha = try IsolatedAttestStreak(); defer { racha.restore() }
        let stub = Stub()
        let r = try await enviar(stub)
        #expect(r == .init(sent: ["ana@x.com"], failed: []))
        let p = try #require(stub.peticion)
        #expect(p.url?.path() == "/groups/invite-email")
        #expect(p.httpMethod == "POST")
        #expect(p.value(forHTTPHeaderField: "Authorization") == "Bearer jwt")
        #expect(p.value(forHTTPHeaderField: "X-Yala-Attest-Session") == "Bearer att")
        let datos = try #require(p.httpBody)
        let cuerpo = try #require(try JSONSerialization.jsonObject(with: datos) as? [String: Any])
        #expect(cuerpo["group_id"] as? String == "SplitGroup-Z")
        #expect(cuerpo["emails"] as? [String] == ["ana@x.com"])
        #expect(cuerpo["language"] as? String == "es-419")
    }

    @Test func sinAttest_noVaLaCabecera() async throws {
        let racha = try IsolatedAttestStreak(); defer { racha.restore() }
        let stub = Stub()
        _ = try await enviar(stub, attest: nil)
        #expect(stub.peticion?.value(forHTTPHeaderField: "X-Yala-Attest-Session") == nil)
    }

    @Test func tope_leeCuantosQuedan() async throws {
        await #expect(throws: InvitarPorCorreoError.limite(quedan: 3)) {
            _ = try await enviar(Stub(429, error("yala_quota_daily"), cabeceras: ["X-Yala-Remaining": "3"]))
        }
        await #expect(throws: InvitarPorCorreoError.limite(quedan: 0)) {
            _ = try await enviar(Stub(429, error("yala_quota_daily")))
        }
        await #expect(throws: InvitarPorCorreoError.noDisponible) {
            _ = try await enviar(Stub(429, error("yala_quota_burst")))
        }
    }

    @Test func permisoSesionYRed() async throws {
        let racha = try IsolatedAttestStreak(); defer { racha.restore() }
        await #expect(throws: InvitarPorCorreoError.sinPermiso) { _ = try await enviar(Stub(403, error("yala_invite_not_allowed"))) }
        await #expect(throws: InvitarPorCorreoError.noDisponible) { _ = try await enviar(Stub(403, error("yala_feature_off"))) }
        await #expect(throws: InvitarPorCorreoError.noDisponible) { _ = try await enviar(Stub(502, "")) }
        await #expect(throws: GroupsRPCError.sessionExpired) { _ = try await enviar(Stub(401, error("yala_attest_invalid"))) }
        await #expect(throws: GroupsRPCError.transient(status: 401)) { _ = try await enviar(Stub(401, error("yala_attest_required"))) }
        await #expect(throws: InvitarPorCorreoError.sinConexion) {
            _ = try await enviar(Stub(error: URLError(.notConnectedToInternet)))
        }
        // Un corte a mitad quizá mandó el correo: no se dice «sin conexión».
        await #expect(throws: InvitarPorCorreoError.noDisponible) { _ = try await enviar(Stub(error: URLError(.timedOut))) }
        await #expect(throws: GroupsRPCError.sessionExpired) { _ = try await enviar(Stub(), token: nil, renueva: false) }
        await #expect(throws: InvitarPorCorreoError.sinConexion) { _ = try await enviar(Stub(), token: nil) }
    }
}

@Suite("Invitar por correo · interruptor y textos")
@MainActor
struct InvitarPorCorreoInterruptorYTextosTests {

    @Test func elInterruptorLlegaDelConfig_yAusenteEsApagado() async throws {
        for (json, esperado) in [(#"{"v":1,"groups":{"inviteByEmail":true}}"#, true), (#"{"v":1}"#, nil)] as [(String, Bool?)] {
            let nombre = "invitar-por-correo-\(UUID().uuidString)"
            let d = try #require(testDefaults(suiteName: nombre))
            defer { d.removePersistentDomain(forName: nombre) }
            let base = try #require(URL(string: "https://gw.test"))
            let servicio = RemoteConfigClient(
                baseURL: base, urlSession: GroupsSyncClientTests.StubHTTPSession(responseData: Data(json.utf8)), defaults: d)
            await servicio.refreshIfDue(force: true, now: Date(timeIntervalSince1970: 1_800_000_000))
            let snapshot = try #require(CloudRemoteConfigStore.readSnapshot(d))
            #expect(snapshot.inviteByEmail == esperado)
        }
        #expect(!InvitarPorCorreo.encendido)
    }

    @Test func los16Idiomas_traenTodosLosTextos() throws {
        let recursos = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path()).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = recursos.appending(path: "\(idioma)/GruposBuscarInvitar.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String]).filter { $0.key.hasPrefix("gruposInvitarCorreo.") }
        }
        let es = try tabla("es.lproj")
        #expect(es.count == 19)
        for idioma in idiomas {
            let t = try tabla(idioma)
            #expect(Set(t.keys) == Set(es.keys), "\(idioma)")
            for (clave, valor) in t {
                #expect(!valor.isEmpty, "\(idioma) \(clave)")
                for formato in ["%@", "%d"] {
                    #expect(valor.contains(formato) == es[clave]?.contains(formato), "\(idioma) \(clave) \(formato)")
                }
            }
        }
    }
}
