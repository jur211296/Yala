//
//  IntegracionGuiaCatalogo.swift
//  Yala
//
//  Integraciones 2.4, parte 2: los pasos exactos de las guías, uno por pantalla, sacados de la sección «Pasos exactos»
//  de la ronda 2 (`docs/propuestas/integraciones-2-4/ronda-2/index.html`, elegida por Jürgen el 8-dic, t2318u). Cada paso
//  dice en qué app se hace, el nombre exacto de lo que se toca, qué dibujo lleva (sin texto dentro), qué deja listo Yala
//  (abrir una app, copiar) y si se vio en un iPhone. Los menús que nadie vio en un iPhone van marcados `.sinVerificar`.
//
//  Son cinco guías para siete integraciones: Claude, ChatGPT y Grok comparten la de «tu IA», que pregunta cuál usas.
//

import Foundation

/// Las guías. Una por integración, salvo las tres IA, que comparten una.
enum IntegracionGuiaID: String, CaseIterable, Hashable, Sendable, Identifiable {
    case avisos
    case applePay
    case correos
    case ia
    case siri

    var id: String { rawValue }

    /// La guía de una fila de Integraciones.
    static func de(_ kind: IntegracionKind) -> IntegracionGuiaID {
        switch kind {
        case .avisos: .avisos
        case .applePay: .applePay
        case .correos: .correos
        case .claude, .chatgpt, .grok: .ia
        case .siri: .siri
        }
    }

    /// La integración de la guía, para la web y «¿Tienes problemas?». En la de las IA, la elegida.
    func kind(ia: ConectaTuIALogic.Provider) -> IntegracionKind {
        switch self {
        case .avisos: .avisos
        case .applePay: .applePay
        case .correos: .correos
        case .siri: .siri
        case .ia:
            switch ia {
            case .claude: .claude
            case .chatgpt: .chatgpt
            case .grok: .grok
            }
        }
    }

    /// Con qué se guarda el avance (`StepGuideProgressStore`). Apple Pay y Correos siguen con las claves de sus guías de
    /// antes: así «Seguir donde quedaste» del detalle de la parte 1 las sigue viendo.
    var progresoID: String {
        switch self {
        case .applePay: StepGuideProgressStore.applePay
        case .correos: StepGuideProgressStore.bankEmailGmail
        case .avisos, .ia, .siri: "integracionGuia.\(rawValue)"
        }
    }

    /// De dónde llegan los gastos de esta guía a la Bandeja: lo que espera el último paso.
    var fuente: DraftSourceType {
        switch self {
        case .avisos: .automation
        case .applePay: .applePay
        case .correos: .emailAlert
        case .ia: .aiConnector
        case .siri: .siri
        }
    }

    /// Ids de XCUITest.
    var rootID: String { "integracion_guia_\(rawValue)" }
}

/// En qué app se hace un paso: la etiqueta «En Atajos» de arriba.
enum IntegracionGuiaApp: String, Sendable {
    case yala, ajustes, atajos, safari, claude, chatgpt, grok

    static func de(_ provider: ConectaTuIALogic.Provider) -> IntegracionGuiaApp {
        switch provider {
        case .claude: .claude
        case .chatgpt: .chatgpt
        case .grok: .grok
        }
    }
}

/// El dibujo del paso. Sin texto dentro: lo que se toca se nombra en el texto, que se traduce.
nonisolated enum IntegracionGuiaDibujo: String, Sendable {
    case elegirApp, previsualizacion, mas, notificacion, appDelAviso, accion, variable, campoApp
    case cartera, cantidad, comercio, tarjeta
    case remitentes, elegirCorreo, direccion, escritorio, reenvio, confirmar, filtro, abrirCorreo, regla
    case elegirIA, conector, permiso
    case decir, misAtajos
    case escucha
}

/// Lo que Yala deja listo en un paso: un botón que hace lo que se puede hacer desde Yala.
nonisolated enum IntegracionGuiaFacilidad: String, Sendable {
    case abrirAtajos
    case copiarYala
    case copiarDireccionCorreo
    case mandarmeEnlace
    case abrirCorreo
    case confirmarGmail
    case copiarDireccionIA
    case abrirIA
    case abrirMisAtajos
}

/// Lo que se elige en el paso, si se elige algo.
nonisolated enum IntegracionGuiaEleccion: String, Sendable {
    case app, correo, ia
}

/// Si el paso se vio en un iPhone (la columna «Lo verificado» de la ronda 2). No se enseña: va al cierre y a los tests.
nonisolated enum IntegracionGuiaVerificacion: String, Sendable {
    case vistoEnIPhone, medidoAntes, sinVerificar, pantallaDeYala
}

struct IntegracionGuiaPaso: Identifiable, Equatable, Sendable {
    /// Estable entre versiones: `<guía>.<paso>`. Lo usan el enlace del QR (por posición) y los tests.
    let id: String
    let app: IntegracionGuiaApp
    let dibujo: IntegracionGuiaDibujo
    var facilidad: IntegracionGuiaFacilidad?
    var eleccion: IntegracionGuiaEleccion?
    let verificacion: IntegracionGuiaVerificacion

    var esEscucha: Bool { dibujo == .escucha }
}

/// Lo elegido dentro de la guía, que cambia los pasos que siguen: la app que avisa, el correo, la IA.
struct IntegracionGuiaEleccionHecha: Equatable, Sendable {
    var app: BankNoticeBank = .yape
    var correo: BankEmailProvider = .gmail
    var ia: ConectaTuIALogic.Provider = .claude
}

enum IntegracionGuiaCatalogo {

    /// Los pasos de una guía con lo elegido. El último es siempre el que espera el primer gasto.
    /// - Parameter sistema: iOS 26 tiene otra app Atajos (el «+» arriba y «Automatización» en una pestaña).
    static func pasos(
        _ guia: IntegracionGuiaID,
        eleccion: IntegracionGuiaEleccionHecha = .init(),
        sistema: BankNoticeGuideVersion = .forSystem()
    ) -> [IntegracionGuiaPaso] {
        let pasos: [IntegracionGuiaPaso]
        switch guia {
        case .avisos:
            pasos = [
                .init(id: "avisos.app", app: .yala, dibujo: .elegirApp, eleccion: .app, verificacion: .pantallaDeYala),
                .init(id: "avisos.previsualizacion", app: .ajustes, dibujo: .previsualizacion, verificacion: .vistoEnIPhone),
                .init(id: "avisos.mas", app: .atajos, dibujo: .mas, facilidad: .abrirAtajos,
                      verificacion: sistema == .ios27 ? .vistoEnIPhone : .medidoAntes),
                .init(id: "avisos.notificacion", app: .atajos, dibujo: .notificacion, verificacion: .medidoAntes),
                .init(id: "avisos.appDelAviso", app: .atajos, dibujo: .appDelAviso, verificacion: .medidoAntes),
                .init(id: "avisos.accion", app: .atajos, dibujo: .accion, facilidad: .copiarYala, verificacion: .medidoAntes),
                .init(id: "avisos.variable", app: .atajos, dibujo: .variable, verificacion: .medidoAntes),
                .init(id: "avisos.campoApp", app: .atajos, dibujo: .campoApp, verificacion: .medidoAntes),
            ].filter { sistema == .ios27 || $0.id != "avisos.appDelAviso" }  // en iOS 26 la app se elige en «Notificación»
        case .applePay:
            pasos = [
                .init(id: "applePay.mas", app: .atajos, dibujo: .mas, facilidad: .abrirAtajos, verificacion: .vistoEnIPhone),
                .init(id: "applePay.cartera", app: .atajos, dibujo: .cartera, verificacion: .sinVerificar),
                .init(id: "applePay.accion", app: .atajos, dibujo: .accion, facilidad: .copiarYala, verificacion: .medidoAntes),
                .init(id: "applePay.cantidad", app: .atajos, dibujo: .cantidad, verificacion: .sinVerificar),
                .init(id: "applePay.comercio", app: .atajos, dibujo: .comercio, verificacion: .sinVerificar),
                .init(id: "applePay.tarjeta", app: .atajos, dibujo: .tarjeta, verificacion: .sinVerificar),
            ]
        case .correos:
            let comunes: [IntegracionGuiaPaso] = [
                .init(id: "correos.remitentes", app: .yala, dibujo: .remitentes, verificacion: .pantallaDeYala),
                .init(id: "correos.correo", app: .yala, dibujo: .elegirCorreo, eleccion: .correo, verificacion: .pantallaDeYala),
                .init(id: "correos.direccion", app: .yala, dibujo: .direccion, facilidad: .copiarDireccionCorreo,
                      verificacion: .pantallaDeYala),
            ]
            let delCorreo: [IntegracionGuiaPaso]
            switch eleccion.correo {
            case .gmail:
                delCorreo = [
                    .init(id: "correos.gmail.escritorio", app: .safari, dibujo: .escritorio, facilidad: .mandarmeEnlace,
                          verificacion: .medidoAntes),
                    .init(id: "correos.gmail.reenvio", app: .safari, dibujo: .reenvio, facilidad: .abrirCorreo,
                          verificacion: .medidoAntes),
                    .init(id: "correos.gmail.confirmar", app: .yala, dibujo: .confirmar, facilidad: .confirmarGmail,
                          verificacion: .medidoAntes),
                    .init(id: "correos.gmail.filtro", app: .safari, dibujo: .filtro, verificacion: .medidoAntes),
                ]
            case .outlook:
                delCorreo = [
                    .init(id: "correos.outlook.abrir", app: .safari, dibujo: .abrirCorreo, facilidad: .abrirCorreo,
                          verificacion: .medidoAntes),
                    .init(id: "correos.outlook.regla", app: .safari, dibujo: .regla, verificacion: .medidoAntes),
                ]
            case .icloud:
                delCorreo = [
                    .init(id: "correos.icloud.abrir", app: .safari, dibujo: .abrirCorreo, facilidad: .abrirCorreo,
                          verificacion: .medidoAntes),
                    .init(id: "correos.icloud.regla", app: .safari, dibujo: .regla, verificacion: .medidoAntes),
                ]
            }
            pasos = comunes + delCorreo
        case .ia:
            let app = IntegracionGuiaApp.de(eleccion.ia)
            pasos = [
                .init(id: "ia.elegir", app: .yala, dibujo: .elegirIA, eleccion: .ia, verificacion: .pantallaDeYala),
                .init(id: "ia.direccion", app: .yala, dibujo: .direccion, facilidad: .copiarDireccionIA,
                      verificacion: .pantallaDeYala),
                .init(id: "ia.\(eleccion.ia.rawValue).conector", app: app, dibujo: .conector,
                      facilidad: .abrirIA, verificacion: .sinVerificar),
                .init(id: "ia.\(eleccion.ia.rawValue).permiso", app: app, dibujo: .permiso, verificacion: .sinVerificar),
            ]
        case .siri:
            pasos = [
                .init(id: "siri.decir", app: .yala, dibujo: .decir, verificacion: .medidoAntes),
                .init(id: "siri.misAtajos", app: .atajos, dibujo: .misAtajos, facilidad: .abrirMisAtajos,
                      verificacion: .sinVerificar),
            ]
        }
        return pasos + [.init(id: "\(guia.rawValue).escucha", app: .yala, dibujo: .escucha, verificacion: .pantallaDeYala)]
    }

    /// Las apps que se ofrecen en «¿De qué app quieres leer los avisos?»: Yape primero (es la que más avisa) y «Otra app»
    /// al final. Fuera de Perú solo «Otra app», que lee el modelo del iPhone (`BankNoticeChoiceLogic`).
    static func appsOfrecidas(regionCode: String?, mainCurrencyCode: String?) -> [BankNoticeBank] {
        guard BankNoticeChoiceLogic.offersPeruvianBanks(regionCode: regionCode, mainCurrencyCode: mainCurrencyCode) else {
            return [.other]
        }
        return [.yape] + BankNoticeBank.allCases.filter { $0 != .yape && $0 != .other } + [.other]
    }
}
