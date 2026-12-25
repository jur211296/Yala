//
//  IntegracionGuiaEnlace.swift
//  Yala
//
//  El código QR de las guías de la web (decisión 15 de la ronda 2): quien sigue la guía en la computadora lo escanea con
//  la cámara del iPhone y Yala abre esa guía en el mismo paso. Aquí la lectura del enlace y qué se pide al router, puro y
//  con tests: `https://yala-app.pe/guias/<guía>/?paso=3` → «abrir la guía de Avisos en el paso 3».
//
//  Lo reciben `WindowURLEntry` (`SceneRoot.swift`) y `YalaAppDelegate`, como el de Yala Pro. El archivo de asociación del
//  sitio (`Web/public/.well-known/apple-app-site-association`) solo entrega a la app los enlaces con `?paso` de las guías
//  que ella tiene: sin él se abre la página. El QR lo pinta `Web/src/components/site/GuideQR.astro`, y qué paso de la app
//  corresponde a cada paso de la página, `appSteps` en `Web/src/content/guides.ts`.
//  Los nombres salen de la tabla única (`IntegracionesGuiasWeb`), también los de antes. Siri no tiene guía en la web.
//

import Foundation

struct IntegracionGuiaDestino: Hashable, Sendable {
    let guia: IntegracionGuiaID
    /// El paso, contando desde 0. `?paso=3` es el tercero → 2.
    let paso: Int
    /// En la guía de las IA, cuál (la web tiene una sola guía para las tres). `nil` si el enlace no lo dice.
    var ia: ConectaTuIALogic.Provider?
}

enum IntegracionGuiaEnlace {
    static let hosts: Set<String> = ["yala-app.pe", "www.yala-app.pe"]

    /// La guía de un nombre de la web, según la tabla de la parte 1.
    static func guia(slug: String) -> IntegracionGuiaID? {
        IntegracionesGuiasWeb.kind(slug: slug).map { IntegracionGuiaID.de($0) }
    }

    /// Lee un enlace de guía y paso. Solo `https` del sitio de Yala, con `/guias/<nombre>/`; el paso es opcional (sin él,
    /// el primero) y se recorta a los pasos que tiene la guía. `?ia=chatgpt` elige la IA en la guía de las IA.
    ///
    /// El número del enlace cuenta los pasos de iOS 27, los que conoce la web. Avisos tiene uno menos en iOS 26: el paso
    /// se busca por su `id`, y el que ahí no existe abre el anterior, donde se hace lo mismo.
    static func destino(_ url: URL, sistema: BankNoticeGuideVersion = .forSystem()) -> IntegracionGuiaDestino? {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(), hosts.contains(host),
              url.user == nil, url.port == nil else { return nil }
        let partes = url.path.split(separator: "/").map(String.init)
        guard partes.count == 2, partes[0] == "guias", let guia = guia(slug: partes[1]) else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let ia = items.first { $0.name == "ia" }?.value.flatMap(ConectaTuIALogic.Provider.init(rawValue:))
        var eleccion = IntegracionGuiaEleccionHecha()
        if let ia { eleccion.ia = ia }
        let delEnlace = IntegracionGuiaCatalogo.pasos(guia, eleccion: eleccion, sistema: .ios27).map(\.id)
        let deEsteIPhone = IntegracionGuiaCatalogo.pasos(guia, eleccion: eleccion, sistema: sistema).map(\.id)
        let pedido = items.first { $0.name == "paso" }?.value.flatMap { Int($0) } ?? 1
        let hasta = delEnlace.prefix(min(max(pedido, 1), delEnlace.count))
        let paso = hasta.reversed().lazy.compactMap { deEsteIPhone.firstIndex(of: $0) }.first ?? 0
        return IntegracionGuiaDestino(guia: guia, paso: paso, ia: guia == .ia ? ia : nil)
    }

    /// Lo que se pide al router. En la sesión de solo grupos no hay Integraciones (registran gastos personales): se ofrece
    /// activar Yala completo, como con el enlace de Pro (`EnlaceUniversalProLogic.intents`).
    static func pedir(_ destino: IntegracionGuiaDestino, sesionSoloGrupos: Bool, submit: (RouterIntent) -> Void) {
        if sesionSoloGrupos {
            submit(.presentFullModeActivation)
        } else {
            submit(.presentIntegrationGuide(destino))
        }
    }

    /// El enlace de un paso (contando desde 0 los de iOS 27), el que pinta el QR de la web. Siri no tiene: `nil`.
    static func enlace(_ guia: IntegracionGuiaID, paso: Int, ia: ConectaTuIALogic.Provider? = nil) -> URL? {
        let kind = guia.kind(ia: ia ?? .claude)
        guard let slug = IntegracionesGuiasWeb.slug(kind) else { return nil }
        var componentes = URLComponents(string: "\(IntegracionesGuiasWeb.indice)\(slug)/")
        var items = [URLQueryItem(name: "paso", value: String(paso + 1))]
        if guia == .ia, let ia { items.append(URLQueryItem(name: "ia", value: ia.rawValue)) }
        componentes?.queryItems = items
        return componentes?.url
    }
}
