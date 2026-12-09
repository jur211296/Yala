//
//  LiveActivities24Enlaces.swift
//  Yala
//
//  Lo que abre Yala desde una tarjeta: «Editar» y «Completar» de Apple Pay (ese gasto en la Bandeja), «Editar» y «Elegir
//  cuenta» del pago planificado (el editor de ese pago) y tocar la tarjeta del presupuesto (ese presupuesto).
//
//  Un solo enlace, `<esquema>://live?d=<destino>[&editar=1][&r=<respaldo>]`, cuyo destino es el MISMO que el de la notificación de hoy
//  (`inbox/draft/<clave>`, `scheduledPayments/<uuid>`, `budgets/<uuid>`). `AppBootstrapper` lo pasa a
//  `NotificationService.routeTap`, así que abrir desde la tarjeta y abrir desde el aviso son el mismo camino, también
//  con Yala cerrada.
//

import Foundation
import Observation

nonisolated enum LiveActivities24Enlaces {
    static let host = "live"
    static let parametroDestino = "d"
    static let parametroEditar = "editar"
    static let parametroRespaldo = "r"

    /// El enlace de un botón o de la tarjeta.
    /// `respaldo` es el identificador del aviso que espera detrás de la tarjeta: tocarla la usa, y el aviso ya no sale.
    static func url(destino: String, abrirEditor: Bool = false, respaldo: String? = nil) -> URL? {
        var componentes = URLComponents()
        // El del build (`yaladev` en Yala Dev): `handleIncomingURL` descarta otro esquema.
        componentes.scheme = WidgetURLHelper.urlScheme
        componentes.host = host
        var items = [URLQueryItem(name: parametroDestino, value: destino)]
        if abrirEditor { items.append(URLQueryItem(name: parametroEditar, value: "1")) }
        if let respaldo { items.append(URLQueryItem(name: parametroRespaldo, value: respaldo)) }
        componentes.queryItems = items
        return componentes.url
    }

    /// Lo que pide un enlace de tarjeta: el destino de la notificación y si abre el editor. `nil` si no es uno.
    static func leer(_ url: URL) -> (destino: String, abrirEditor: Bool, respaldo: String?)? {
        guard url.host == host,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let destino = items.first(where: { $0.name == parametroDestino })?.value, !destino.isEmpty
        else { return nil }
        let editar = items.first(where: { $0.name == parametroEditar })?.value == "1"
        let respaldo = items.first(where: { $0.name == parametroRespaldo })?.value
        return (destino, editar, respaldo)
    }
}

/// «Editar» y «Elegir cuenta» del pago: el detalle de ese pago lo consume al aparecer y abre su editor. Caduca a los
/// 10 minutos, como el id que espera en `AlertDeepLinkTarget`: si la navegación se pierde, nadie abre un editor horas
/// después.
@MainActor
@Observable
final class LiveActivities24AbrirEditor {
    static let shared = LiveActivities24AbrirEditor()
    static let maxAge: TimeInterval = 10 * 60

    private(set) var pagoID: UUID?
    private var pedidoEn: Date?

    func pedir(_ id: UUID, ahora: Date = .now) {
        pagoID = id
        pedidoEn = ahora
    }

    /// `true` una sola vez si el pedido es de ese pago y no caducó.
    func consumir(_ id: UUID, ahora: Date = .now) -> Bool {
        guard let pagoID, pagoID == id, let pedidoEn else { return false }
        self.pagoID = nil
        self.pedidoEn = nil
        return ahora.timeIntervalSince(pedidoEn) <= Self.maxAge
    }
}
