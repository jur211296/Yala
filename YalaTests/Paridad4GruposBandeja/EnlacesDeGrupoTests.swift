//
//  EnlacesDeGrupoTests.swift
//  YalaTests
//
//  Miembros › «Enlaces de invitación» (YAL-892, GRU-23): el contrato con `list_group_invites`, qué se enseña si el servidor
//  aún no la conoce, y los textos de Miembros y de Saldos en los 16 idiomas.
//

import Foundation
import Testing

@testable import Yala

@Suite("Enlaces de invitación del grupo", .serialized)
@MainActor
struct EnlacesDeGrupoTests {

    private func cliente(_ sesion: GroupsSyncClientTests.StubHTTPSession) -> GroupsMembershipClient {
        let c = GroupsMembershipClient(
            baseURL: URL(string: "https://gw.test")!, tokenProvider: { "jwt" }, canRenewSession: { false },
            urlSession: sesion)
        c.sleeper = { _ in }
        return c
    }

    @Test func listInvites_pideElGrupo_yLeeFechasUsosYTopes() async throws {
        let sesion = GroupsSyncClientTests.StubHTTPSession(responseData: Data("""
            [{"token":"t1","created_at":"2026-12-31T10:00:00.123456+00:00","expires_at":"2027-01-07T10:00:00.123456+00:00","uses":2,"max_uses":null},
             {"token":"t2","created_at":"2026-12-30T10:00:00+00:00","expires_at":null,"uses":0,"max_uses":5}]
            """.utf8))
        let enlaces = try await cliente(sesion).listInvites(groupID: "SplitGroup-Z")
        #expect(enlaces.map(\.token) == ["t1", "t2"])
        #expect(enlaces.map(\.usos) == [2, 0])
        #expect(enlaces.map(\.maxUsos) == [nil, 5])
        #expect(Int(try #require(enlaces[0].caduca).timeIntervalSince1970) == 1_799_316_000)
        #expect(enlaces[1].caduca == nil)

        let req = try #require(sesion.lastRequest)
        #expect(req.url?.absoluteString == "https://gw.test/groups/rpc/list_group_invites")
        let cuerpo = try JSONSerialization.jsonObject(with: try #require(req.httpBody)) as? [String: String]
        #expect(cuerpo == ["p_group_id": "SplitGroup-Z"])
    }

    /// 404: el gateway aún no la deja pasar. 502: la base aún no tiene la función.
    @Test(arguments: [404, 502]) func sinDesplegar_unSoloIntento_yLaSeccionNoSale(_ status: Int) async {
        let sesion = GroupsSyncClientTests.StubHTTPSession(responseData: Data("{}".utf8), statusCode: status)
        let c = cliente(sesion)
        let model = EnlacesDeGrupoModel(grupo: "g", listar: { try await c.listInvites(groupID: $0) }, revocar: { _ in })
        await model.cargar()
        #expect(model.estado == .oculta)
        #expect(sesion.callCount == 1)
    }

    @MainActor private final class Red { var caida = true }

    @Test func sinRed_loDice_yConLaListaPuestaNoLaQuita() async {
        let enlace = EnlaceDeGrupo(token: "t", caduca: nil, usos: 0, maxUsos: nil)
        let red = Red()
        let model = EnlacesDeGrupoModel(
            grupo: "g",
            listar: { _ in
                if red.caida { throw GroupsRPCError.transient(status: -1) }
                return [enlace]
            }, revocar: { _ in })
        await model.cargar()
        #expect(model.estado == .sinConexion)
        red.caida = false
        await model.cargar()
        #expect(model.estado == .lista([enlace]))
        red.caida = true
        await model.cargar()
        #expect(model.estado == .lista([enlace]))
    }

    @Test func revocar_quitaSoloEse_ySiFallaSigueAhi() async {
        let a = EnlaceDeGrupo(token: "a", caduca: nil, usos: 0, maxUsos: nil)
        let b = EnlaceDeGrupo(token: "b", caduca: nil, usos: 1, maxUsos: nil)
        var revocados: [String] = []
        let model = EnlacesDeGrupoModel(
            grupo: "g", listar: { _ in [a, b] },
            revocar: { token in
                if token == "b" { throw GroupsRPCError.transient(status: -1) }
                revocados.append(token)
            })
        await model.cargar()
        #expect(await model.revocar(a) == nil)
        #expect(revocados == ["a"])
        #expect(model.estado == .lista([b]))
        #expect(await model.revocar(b) != nil)
        #expect(model.estado == .lista([b]))
        #expect(model.revocando == nil)
    }

    /// Con la primera aún en el servidor, pedir la segunda no puede contestar «revocado»: ese enlace sigue sirviendo.
    @Test func revocar_conOtroEnMarcha_noDiceRevocado() async {
        let a = EnlaceDeGrupo(token: "a", caduca: nil, usos: 0, maxUsos: nil)
        let b = EnlaceDeGrupo(token: "b", caduca: nil, usos: 0, maxUsos: nil)
        var model: EnlacesDeGrupoModel?
        var laSegunda: Error?
        var pedidos: [String] = []
        let m = EnlacesDeGrupoModel(
            grupo: "g", listar: { _ in [a, b] },
            revocar: { token in
                pedidos.append(token)
                laSegunda = await model?.revocar(b)
            })
        model = m
        await m.cargar()
        #expect(await m.revocar(a) == nil)
        #expect(laSegunda != nil)
        #expect(pedidos == ["a"])
        #expect(m.estado == .lista([b]))
    }

    @Test func usos_conTopeYSinTope() {
        let sinTope = L10n.EnlacesDeGrupo.usos(2, de: nil), conTope = L10n.EnlacesDeGrupo.usos(3, de: 9)
        #expect(sinTope.contains("2") && !sinTope.contains("%"))
        #expect(conTope.contains("3") && conTope.contains("9") && !conTope.contains("%"))
    }

    @Test(arguments: [("gruposEnlaces.", 13), ("gruposSaldos.", 7)])
    func los16Idiomas_traenTodosLosTextos(_ caso: (prefijo: String, claves: Int)) throws {
        let recursos = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path()).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = recursos.appending(path: "\(idioma)/GruposBuscarInvitar.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String])
                .filter { $0.key.hasPrefix(caso.prefijo) }
        }
        let es = try tabla("es.lproj")
        #expect(es.count == caso.claves)
        for idioma in idiomas {
            let t = try tabla(idioma)
            #expect(Set(t.keys) == Set(es.keys), "\(idioma)")
            for (clave, valor) in t {
                #expect(!valor.isEmpty, "\(idioma) \(clave)")
                for formato in ["%@", "%d", "%1$d", "%2$d", "%1$@", "%2$@", "%3$@"] {
                    #expect(valor.contains(formato) == es[clave]?.contains(formato), "\(idioma) \(clave) \(formato)")
                }
            }
        }
    }
}
