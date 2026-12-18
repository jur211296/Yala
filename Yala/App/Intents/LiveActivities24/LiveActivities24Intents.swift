//
//  LiveActivities24Intents.swift
//  Yala
//
//  Los botones de las tarjetas de Live Activities 2.4 que actúan sin abrir Yala. Compila en la app y en la extensión de
//  widgets (la tarjeta los referencia), pero iOS corre un `LiveActivityIntent` en el proceso de la APP: el trabajo de
//  verdad lo hace `LiveActivities24Puente` de la app, y la extensión tiene uno vacío con el mismo nombre.
//
//  No hay intent «Posponer» (excepción de Jürgen al recibo A1): el pago planificado ofrece «Editar», que abre Yala por
//  enlace. Lo fija `LiveActivities24SinPosponerTests`.
//

import AppIntents
import Foundation

struct GuardarApplePayLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.guardar", table: "LiveActivities24")
    static let isDiscoverable = false

    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.guardarApplePay, referencia: referencia)
        return .result()
    }
}

struct DeshacerApplePayLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.deshacer", table: "LiveActivities24")
    static let isDiscoverable = false

    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.deshacerApplePay, referencia: referencia)
        return .result()
    }
}

/// «Guardar» del gasto que llegó por el correo del banco (card YAL-561).
struct GuardarCorreoLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.guardar", table: "LiveActivities24")
    static let isDiscoverable = false

    /// `mail:<draftId>`.
    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.guardarCorreo, referencia: referencia)
        return .result()
    }
}

struct MarcarPagadoLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.marcarPagado", table: "LiveActivities24")
    static let isDiscoverable = false

    /// `<pagoID>|<vencimiento en segundos>`.
    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.marcarPagado, referencia: referencia)
        return .result()
    }
}

struct DeshacerPagoLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.deshacer", table: "LiveActivities24")
    static let isDiscoverable = false

    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.deshacerPago, referencia: referencia)
        return .result()
    }
}

struct VozListoLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.listo", table: "LiveActivities24")
    static let isDiscoverable = false

    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.vozListo, referencia: referencia)
        return .result()
    }
}

struct VozCancelarLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.cancelar", table: "LiveActivities24")
    static let isDiscoverable = false

    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.vozCancelar, referencia: referencia)
        return .result()
    }
}

/// «Seguir» de la nota en pausa: abre Yala para seguir dictando (el micrófono solo graba con Yala delante).
struct VozSeguirLiveIntent: LiveActivityIntent {
    static let title = LocalizedStringResource("liveActivities24.intent.seguir", table: "LiveActivities24")
    static let isDiscoverable = false
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Referencia") var referencia: String

    init() {}
    init(referencia: String) { self.referencia = referencia }

    func perform() async throws -> some IntentResult {
        await LiveActivities24Puente.atender(.vozSeguir, referencia: referencia)
        return .result()
    }
}
