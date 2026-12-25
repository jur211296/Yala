//
//  IntegracionesGuiasWeb.swift
//  Yala
//
//  Las direcciones de las guías de la web de Yala que abre «¿Tienes problemas?», en UNA tabla para cambiarlas en un
//  solo lugar. La web renombró dos en YAL-55 (decisión 14 de la ronda 2) y redirige las de antes; un enlace o un QR
//  viejo se sigue leyendo (`slugsDeAntes`). Siri no tiene guía propia: lleva al índice de las guías (decisión 13).
//

import Foundation

nonisolated enum IntegracionesGuiasWeb {
    static let indice = "https://yala-app.pe/guias/"

    /// El nombre de la guía en la web, o `nil` si la integración no tiene guía propia.
    static func slug(_ kind: IntegracionKind) -> String? {
        switch kind {
        case .avisos: "avisos-de-apps"
        case .applePay: "apple-pay"
        case .correos: "correos"
        case .claude, .chatgpt, .grok: "conecta-tu-ia"
        case .siri: nil
        }
    }

    /// Los nombres que tuvo una guía en la web antes de renombrarla.
    static let slugsDeAntes: [String: IntegracionKind] = ["aviso-del-banco": .avisos, "correo-del-banco": .correos]

    /// La integración de un nombre de guía de la web, con el nombre de hoy o con el de antes.
    static func kind(slug nombre: String) -> IntegracionKind? {
        IntegracionKind.allCases.first { slug($0) == nombre } ?? slugsDeAntes[nombre]
    }

    /// La guía de la web; sin guía propia, el índice.
    static func guia(_ kind: IntegracionKind) -> URL? {
        URL(string: slug(kind).map { "\(indice)\($0)/" } ?? indice)
    }

    /// El PDF de la guía en español, o `nil` sin guía propia.
    static func pdf(_ kind: IntegracionKind) -> URL? {
        slug(kind).flatMap { URL(string: "\(indice)\($0)-es.pdf") }
    }
}
