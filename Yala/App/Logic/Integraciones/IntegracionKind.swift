//
//  IntegracionKind.swift
//  Yala
//
//  Las siete integraciones de Ajustes › Integraciones (2.4, parte 1), en el orden de la página y en sus dos grupos:
//  «Se anotan solos» (Avisos de apps, Apple Pay, Correos) y «Asistentes» (Siri, Claude, ChatGPT, Grok).
//

import Foundation

nonisolated enum IntegracionKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case avisos
    case applePay
    case correos
    case siri
    case claude
    case chatgpt
    case grok

    var id: String { rawValue }

    enum Grupo: Sendable {
        case seAnotanSolos
        case asistentes
    }

    var grupo: Grupo {
        switch self {
        case .avisos, .applePay, .correos: .seAnotanSolos
        case .siri, .claude, .chatgpt, .grok: .asistentes
        }
    }

    static func de(_ grupo: Grupo) -> [IntegracionKind] { allCases.filter { $0.grupo == grupo } }

    /// Correos y las IA pasan por el servidor de Yala: sin cuenta de Yala no funcionan.
    var necesitaCuenta: Bool {
        switch self {
        case .correos, .claude, .chatgpt, .grok: true
        case .avisos, .applePay, .siri: false
        }
    }

    var esIA: Bool { ia != nil }

    /// El proveedor de «Conecta tu IA» de esta fila, si es un asistente conectado por el conector.
    var ia: ConectaTuIALogic.Provider? {
        switch self {
        case .claude: .claude
        case .chatgpt: .chatgpt
        case .grok: .grok
        case .avisos, .applePay, .correos, .siri: nil
        }
    }

    /// El símbolo de la fila, en el estilo de las demás filas de Ajustes.
    var icono: String {
        switch self {
        case .avisos: "bell.badge.fill"
        case .applePay: "wallet.pass.fill"
        case .correos: "envelope.badge.fill"
        case .siri: "mic.fill"
        case .claude: "sparkle"
        case .chatgpt: "bubble.left.and.text.bubble.right.fill"
        case .grok: "xmark"
        }
    }

    /// El logo real del asistente (`Assets.xcassets`), que manda sobre `icono`: una silueta de un color que se tiñe como un
    /// símbolo. Solo identifica al asistente (Jürgen, build 7).
    var logo: String? {
        switch self {
        case .claude: "IntegracionLogoClaude"
        case .chatgpt: "IntegracionLogoChatGPT"
        case .grok: "IntegracionLogoGrok"
        case .avisos, .applePay, .correos, .siri: nil
        }
    }

    /// Ids estables para XCUITest.
    var filaID: String { "integraciones_row_\(rawValue)" }
    var chipID: String { "integraciones_chip_\(rawValue)" }
}
