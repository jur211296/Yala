//
//  LiveActivities24Atributos.swift
//  Yala
//
//  Live Activities 2.4 (recomendación A1 «Recibo»): lo que viaja de la app a la tarjeta de la pantalla bloqueada y de la
//  isla. Compila en la app y en `YalaWidgetsExtension` (exception set del pbxproj), así que aquí solo van tipos `Codable`
//  sin dependencias de la app.
//
//  **Los textos llegan resueltos.** La app los escribe con su idioma (`LanguageManager`) y la tarjeta solo los pinta: el
//  idioma de la app puede no ser el del sistema, y la extensión solo conoce el del sistema.
//

import ActivityKit
import Foundation

/// El tono de una pieza de la tarjeta, del lenguaje visual de la parte 1: índigo es una acción, ámbar algo que saber,
/// verde algo hecho. Nada negativo en la pantalla bloqueada.
nonisolated enum TarjetaVivaTono: String, Codable, Hashable, Sendable {
    case accion
    case saber
    case hecho
}

/// El color de la barra de un presupuesto: verde, naranja desde el 90 % y rosa al pasarse (elección de Jürgen).
nonisolated enum TarjetaVivaTramo: String, Codable, Hashable, Sendable {
    case bien
    case cerca
    case pasado
}

/// Lo que hace un botón de la tarjeta. Los que abren Yala lo hacen por enlace (`enlace`); los demás son un
/// `LiveActivityIntent` que corre sin abrirla.
nonisolated enum TarjetaVivaAccion: String, Codable, Hashable, Sendable {
    case abrir
    case guardarApplePay
    case deshacerApplePay
    case marcarPagado
    case deshacerPago
    case vozListo
    case vozCancelar
    case vozSeguir
}

/// Un botón: su texto, lo que hace, si es el principal (relleno) y lo que dice VoiceOver.
nonisolated struct TarjetaVivaBoton: Codable, Hashable, Sendable {
    var titulo: String
    var accion: TarjetaVivaAccion
    var principal: Bool
    /// Para `.abrir`: el enlace `yala://…` que abre.
    var enlace: String?
    /// «Editar, abre el pago planificado».
    var etiquetaAccesible: String
}

/// Una píldora de la tarjeta («Interbank Sueldo», «Comida», «Falta el monto»).
nonisolated struct TarjetaVivaPildora: Codable, Hashable, Sendable {
    var texto: String
    var tono: TarjetaVivaTono?
}

/// El estado de una tarjeta, el mismo para los cuatro casos. Lo que un caso no usa va vacío.
nonisolated struct TarjetaVivaEstado: Codable, Hashable, Sendable {
    /// «Yala · Apple Pay».
    var cabecera: String
    /// El símbolo del cuadro de nivel (SF Symbol).
    var icono: String
    var tono: TarjetaVivaTono
    var titulo: String
    /// La cifra grande («S/ 38.90», «95 %»). Vacía si no hay.
    var cifra: String
    var detalle: String
    var pildoras: [TarjetaVivaPildora]
    var botones: [TarjetaVivaBoton]
    /// Lo que enseña la isla compacta a la derecha («S/ 38.90», «95 %», «✓»).
    var compacto: String
    /// Hecho: la isla enseña «✓» y la tarjeta ya no ofrece la acción principal.
    var terminado: Bool
    /// Presupuesto: cuánto llena la barra (0…1) y su tramo de color.
    var progreso: Double?
    var tramo: TarjetaVivaTramo?
    /// Voz: desde cuándo cuenta el reloj (nil = en pausa o terminado) y lo que lleva en pausa.
    var relojDesde: Date?
    var relojPausado: String?
    /// El enlace de la tarjeta entera (tocar fuera de los botones).
    var enlace: String?
    /// Lo que lee VoiceOver de la tarjeta entera.
    var resumenAccesible: String
}

// MARK: - Los cuatro casos

/// Un `ActivityAttributes` por caso, para que cada uno tenga su `ActivityConfiguration`. Comparten el estado.
nonisolated struct TarjetaApplePayAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// `applepay:<uuid>` del pago encolado (`NotificacionesQueSeLimpian.referenciaApplePay`).
    var referencia: String
}

nonisolated struct TarjetaPagoAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// La referencia del pago que vence hoy, `<uuid>|<vencimiento>` (`LiveActivities24Pago.referencia`): la usan sus
    /// botones y el cierre al tocarla.
    var pagoID: String
    /// La fecha que vence hoy, en segundos desde 1970.
    var vencimiento: Double
}

nonisolated struct TarjetaPresupuestoAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    var presupuestoID: String
    /// El umbral cruzado (50, 75, 90, 100…).
    var umbral: Int
}

nonisolated struct TarjetaVozAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// Una por nota de voz.
    var sesion: String
}
