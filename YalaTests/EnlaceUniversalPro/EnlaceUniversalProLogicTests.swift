//
//  EnlaceUniversalProLogicTests.swift
//  YalaTests
//
//  YAL-638 · El enlace de Yala Pro que abren los candados de la web: qué se reconoce, qué no (las invitaciones
//  siguen su camino) y qué se pide al router.
//

import Foundation
import Testing
@testable import Yala

@Suite("Enlace universal de Yala Pro")
struct EnlaceUniversalProLogicTests {

    private func url(_ texto: String) throws -> URL {
        try #require(URL(string: texto))
    }

    @Test("Reconoce el enlace universal de Pro en los dominios del sitio", arguments: [
        "https://yala-app.pe/pro",
        "https://yala-app.pe/pro/",
        "https://www.yala-app.pe/pro",
        "https://yala-app.pe/pro?origen=web",
        "https://YALA-APP.PE/pro",
    ])
    func reconoceElEnlaceUniversal(_ texto: String) throws {
        #expect(EnlaceUniversalProLogic.esEnlacePro(try url(texto), esquemaApp: "yala"))
    }

    @Test("Reconoce el esquema propio del build", arguments: [("yala://pro", "yala"), ("yaladev://pro", "yaladev")])
    func reconoceElEsquemaPropio(_ texto: String, _ esquema: String) throws {
        #expect(EnlaceUniversalProLogic.esEnlacePro(try url(texto), esquemaApp: esquema))
    }

    @Test("No confunde otros enlaces con el de Pro", arguments: [
        "https://yala-app.pe/invite?s=abc",
        "https://yala-app.pe/",
        "https://yala-app.pe/profile",
        "https://yala-app.pe/pro/algo",
        "https://yala-app.pe/es/pro",
        "https://otro-sitio.com/pro",
        "http://yala-app.pe/pro",
        "yala://invite?s=abc",
        "yala://panel",
        "yala://pro/algo",
        "yaladev://pro",
    ])
    func noConfundeOtrosEnlaces(_ texto: String) throws {
        #expect(!EnlaceUniversalProLogic.esEnlacePro(try url(texto), esquemaApp: "yala"))
    }

    @Test("Una invitación no es nunca el enlace de Pro, y sigue siendo una invitación")
    func lasInvitacionesNoCambian() throws {
        let invitacion = try url("https://yala-app.pe/invite?s=abc123")
        #expect(InviteLinkService.isInviteLink(invitacion))
        #expect(!EnlaceUniversalProLogic.esEnlacePro(invitacion, esquemaApp: "yala"))
        let pro = try url("https://yala-app.pe/pro")
        #expect(!InviteLinkService.isInviteLink(pro))
    }

    @Test("Con el Panel, va al Panel y abre la página de Pro")
    func abreLaPaginaDePro() {
        #expect(EnlaceUniversalProLogic.intents(sesionSoloGrupos: false) == [.navigate(.panel), .presentUpgradeSheet(.proPage)])
    }

    @Test("En la sesión de solo grupos ofrece activar Yala completo")
    func soloGruposOfreceActivar() {
        #expect(EnlaceUniversalProLogic.intents(sesionSoloGrupos: true) == [.presentFullModeActivation])
    }

    @Test("La hoja de Pro tiene su propio id en el router: no se confunde con las ofertas de cada función")
    func idPropio() {
        let ids = [UpgradeFeature.voice, .image, .accounts, .chat, .proPage].map { RouterIntent.presentUpgradeSheet($0).id }
        #expect(Set(ids).count == ids.count)
        #expect(RouterIntent.presentUpgradeSheet(.proPage).id == "upgrade:proPage")
    }
}
