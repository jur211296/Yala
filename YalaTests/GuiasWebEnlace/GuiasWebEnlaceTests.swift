//
//  GuiasWebEnlaceTests.swift
//  YalaTests
//
//  YAL-55: el QR de las guías de la web abre en el iPhone la guía de Yala en el mismo paso. Los nombres de hoy y los de
//  antes, el paso en iOS 26 y 27, lo que se pide al router y que la web y la app cuenten lo mismo: los pasos de
//  `Web/src/content/guides.ts` y las rutas del archivo de asociación se leen del árbol.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("YAL-55 · el QR de las guías de la web")
struct GuiasWebEnlaceTests {

    private static let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    private func destino(_ texto: String, _ sistema: BankNoticeGuideVersion = .ios27) throws -> IntegracionGuiaDestino? {
        IntegracionGuiaEnlace.destino(try #require(URL(string: texto)), sistema: sistema)
    }

    // MARK: Nombres

    @Test(arguments: [
        ("avisos-de-apps", IntegracionGuiaID.avisos), ("aviso-del-banco", .avisos),
        ("correos", .correos), ("correo-del-banco", .correos),
        ("apple-pay", .applePay), ("conecta-tu-ia", .ia),
    ])
    func elNombreDeHoyYElDeAntesAbrenLaGuia(_ nombre: String, _ guia: IntegracionGuiaID) throws {
        #expect(try destino("https://yala-app.pe/guias/\(nombre)/?paso=3") == IntegracionGuiaDestino(guia: guia, paso: 2))
    }

    @Test func loQueNoEsUnaGuiaDeLaAppNoSeAbre() throws {
        for ruta in ["guias/la-bandeja/?paso=1", "guias/dividir-una-boleta/?paso=1", "guias/", "pro",
                     "invite?s=x", "guias/avisos-de-apps-es.pdf"] {
            #expect(try destino("https://yala-app.pe/\(ruta)") == nil, "\(ruta)")
        }
    }

    @Test func elEnlaceQueArmaLaAppLlevaElNombreDeHoy() {
        #expect(IntegracionGuiaEnlace.enlace(.avisos, paso: 0)?.absoluteString
                == "https://yala-app.pe/guias/avisos-de-apps/?paso=1")
        #expect(IntegracionGuiaEnlace.enlace(.correos, paso: 2)?.absoluteString
                == "https://yala-app.pe/guias/correos/?paso=3")
    }

    // MARK: El mismo paso en iOS 26

    /// Avisos tiene un paso menos en iOS 26 («appDelAviso»): el número del enlace es el de iOS 27.
    @Test func enIOS26AbreElMismoPasoAunqueSeNumereDistinto() throws {
        let pasos27 = IntegracionGuiaCatalogo.pasos(.avisos, sistema: .ios27).map(\.id)
        let pasos26 = IntegracionGuiaCatalogo.pasos(.avisos, sistema: .ios26).map(\.id)
        #expect(pasos27.count == pasos26.count + 1)
        for (indice, id) in pasos27.enumerated() {
            let abierto = try #require(try destino("https://yala-app.pe/guias/avisos-de-apps/?paso=\(indice + 1)", .ios26))
            let esperado = id == "avisos.appDelAviso" ? "avisos.notificacion" : id
            #expect(pasos26[abierto.paso] == esperado, "\(id)")
        }
    }

    // MARK: Router

    @Test func pideAjustesEnEsaGuia() {
        let destino = IntegracionGuiaDestino(guia: .avisos, paso: 2)
        var pedidos: [RouterIntent] = []
        IntegracionGuiaEnlace.pedir(destino, sesionSoloGrupos: false) { pedidos.append($0) }
        IntegracionGuiaEnlace.pedir(destino, sesionSoloGrupos: true) { pedidos.append($0) }
        #expect(pedidos == [.presentIntegrationGuide(destino), .presentFullModeActivation])
    }

    /// Con Ajustes (o la guía) abierto lo cierra y sale; con un formulario a medias, espera. Dos códigos seguidos son uno.
    @Test func elSegundoCodigoNoSeQuedaMudo() {
        let uno = RouterIntent.presentIntegrationGuide(.init(guia: .avisos, paso: 0))
        let otro = RouterIntent.presentIntegrationGuide(.init(guia: .avisos, paso: 5))
        #expect(uno.id == otro.id)
        #expect(uno.handler == .contentView)
        #expect(uno.bringsLeaderForward)
        #expect(RouterConsumerGateLogic.closesSettingsFirst(uno))
        #expect(RouterConsumerGateLogic.waitsForForeignPresentation(uno))
        #expect(!uno.supersedesWelcomeChain)
    }

    // MARK: La web y la app cuentan lo mismo

    /// `appSteps` de cada guía de la web, por su nombre.
    private static func pasosDeLaWeb() throws -> [String: [Int]] {
        var pasos: [String: [Int]] = [:]
        var nombre: String?
        for linea in try fuente("Web/src/content/guides.ts").split(separator: "\n") {
            if let slug = linea.firstMatch(of: /^    slug: '([^']+)'/) { nombre = String(slug.1) }
            if let lista = linea.firstMatch(of: /^    appSteps: \[([0-9, ]+)\]/), let nombre {
                pasos[nombre] = lista.1.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            }
        }
        return pasos
    }

    /// `steps` de cada guía de la web, por su nombre: cuántos pasos lee la persona en la página.
    private static func cuantosPasosEnLaPagina() throws -> [String: Int] {
        var cuantos: [String: Int] = [:]
        var nombre: String?
        for linea in try fuente("Web/src/content/guides.ts").split(separator: "\n") {
            if let slug = linea.firstMatch(of: /^    slug: '([^']+)'/) { nombre = String(slug.1) }
            if linea.hasPrefix("      { title: "), let nombre { cuantos[nombre, default: 0] += 1 }
        }
        return cuantos
    }

    /// Desde la 2.4 la página va pantalla a pantalla con la guía de la app: el paso 4 de una es el «4 de 9» de la otra.
    @Test func cadaPasoDeLaWebAbreElSuyo() throws {
        let web = try Self.pasosDeLaWeb()
        let enLaPagina = try Self.cuantosPasosEnLaPagina()
        #expect(Set(web.keys) == ["avisos-de-apps", "correos", "apple-pay", "conecta-tu-ia"])
        for (nombre, pasos) in web {
            let guia = try #require(IntegracionGuiaEnlace.guia(slug: nombre))
            let catalogo = IntegracionGuiaCatalogo.pasos(guia, sistema: .ios27).map(\.id)
            #expect(pasos == Array(1...catalogo.count), "\(nombre)")
            #expect(enLaPagina[nombre] == catalogo.count, "\(nombre)")
            let abiertos = try pasos.map { paso in
                catalogo[try #require(try destino("https://yala-app.pe/guias/\(nombre)/?paso=\(paso)")).paso]
            }
            #expect(abiertos == catalogo, "\(nombre)")
        }
    }

    /// Los pasos con los que se escribió la página, en su orden: si la app reordena o cambia un paso, la página se revisa.
    @Test func laPaginaSigueElOrdenDeLaApp() throws {
        let esperados: [String: [String]] = [
            "avisos-de-apps": ["avisos.app", "avisos.previsualizacion", "avisos.mas", "avisos.notificacion",
                               "avisos.appDelAviso", "avisos.accion", "avisos.variable", "avisos.campoApp", "avisos.escucha"],
            "correos": ["correos.remitentes", "correos.correo", "correos.direccion", "correos.gmail.escritorio",
                        "correos.gmail.reenvio", "correos.gmail.confirmar", "correos.gmail.filtro", "correos.escucha"],
            "apple-pay": ["applePay.mas", "applePay.cartera", "applePay.accion", "applePay.cantidad", "applePay.comercio",
                          "applePay.tarjeta", "applePay.escucha"],
            "conecta-tu-ia": ["ia.elegir", "ia.direccion", "ia.claude.conector", "ia.claude.permiso", "ia.escucha"],
        ]
        for (nombre, ids) in esperados {
            let guia = try #require(IntegracionGuiaEnlace.guia(slug: nombre))
            #expect(IntegracionGuiaCatalogo.pasos(guia, sistema: .ios27).map(\.id) == ids, "\(nombre)")
        }
    }

    /// El archivo de asociación entrega a la app justo las guías que ella sabe abrir, y solo con `?paso`: si entregara
    /// otra (o el PDF), el enlace abriría Yala y no pasaría nada.
    @Test func elArchivoDeAsociacionEntregaSoloLoQueLaAppAbre() throws {
        let datos = Data(try Self.fuente("Web/public/.well-known/apple-app-site-association").utf8)
        let json = try #require(try JSONSerialization.jsonObject(with: datos) as? [String: Any])
        let detalles = try #require((json["applinks"] as? [String: Any])?["details"] as? [[String: Any]])
        let componentes = try #require(detalles.first?["components"] as? [[String: Any]])
        #expect(componentes.compactMap { $0["/"] as? String }.prefix(2) == ["/invite", "/pro"])
        let guias = componentes.filter { ($0["/"] as? String)?.hasPrefix("/guias/") == true }
        for guia in guias {
            #expect((guia["?"] as? [String: String]) == ["paso": "?*"])
            let ruta = try #require(guia["/"] as? String)
            #expect(try destino("https://yala-app.pe\(ruta)?paso=1") != nil, "\(ruta)")
        }
        let nombres = IntegracionKind.allCases.compactMap(IntegracionesGuiasWeb.slug) + IntegracionesGuiasWeb.slugsDeAntes.keys
        #expect(Set(guias.compactMap { $0["/"] as? String }) == Set(nombres.map { "/guias/\($0)/" }))
    }
}
