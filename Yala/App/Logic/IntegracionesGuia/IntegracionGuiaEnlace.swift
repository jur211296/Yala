//
//  IntegracionGuiaEnlace.swift
//  Yala
//
//  El código QR de las guías de la web (decisión 15 de la ronda 2): quien sigue la guía en la computadora lo escanea con
//  la cámara del iPhone y Yala abre esa guía en el mismo paso. Aquí solo la lectura del enlace, pura y con tests:
//  `https://yala-app.pe/guias/<guía>/?paso=3` → «abrir la guía de Avisos en el paso 3».
//
//  Fuera de esta parte (para Jhon y Dan): que el arranque de la app reciba el enlace (`YalaApp.swift`, `onOpenURL` /
//  `NSUserActivity`), el archivo de asociación del sitio (`apple-app-site-association`) y el QR de cada guía de la web.
//  Los nombres de las guías salen de la tabla única de la parte 1 (`IntegracionesGuiasWeb`): si la web los renombra, se
//  cambian allí y este lector los sigue. Siri no tiene guía en la web, así que no tiene enlace.
//

import Foundation

struct IntegracionGuiaDestino: Equatable, Sendable {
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
        guard let kind = IntegracionKind.allCases.first(where: { IntegracionesGuiasWeb.slug($0) == slug }) else { return nil }
        return IntegracionGuiaID.de(kind)
    }

    /// Lee un enlace de guía y paso. Solo `https` del sitio de Yala, con `/guias/<nombre>/`; el paso es opcional (sin él,
    /// el primero) y se recorta a los pasos que tiene la guía. `?ia=chatgpt` elige la IA en la guía de las IA.
    static func destino(_ url: URL) -> IntegracionGuiaDestino? {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(), hosts.contains(host),
              url.user == nil, url.port == nil else { return nil }
        let partes = url.path.split(separator: "/").map(String.init)
        guard partes.count == 2, partes[0] == "guias", let guia = guia(slug: partes[1]) else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let ia = items.first { $0.name == "ia" }?.value.flatMap(ConectaTuIALogic.Provider.init(rawValue:))
        var eleccion = IntegracionGuiaEleccionHecha()
        if let ia { eleccion.ia = ia }
        let total = IntegracionGuiaCatalogo.pasos(guia, eleccion: eleccion).count
        let pedido = items.first { $0.name == "paso" }?.value.flatMap { Int($0) } ?? 1
        let paso = min(max(pedido, 1), total) - 1
        return IntegracionGuiaDestino(guia: guia, paso: paso, ia: guia == .ia ? ia : nil)
    }

    /// El enlace de un paso, el que pinta el QR de la web. Siri no tiene: `nil`.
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
