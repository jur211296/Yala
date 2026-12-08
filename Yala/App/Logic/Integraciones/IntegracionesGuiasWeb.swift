//
//  IntegracionesGuiasWeb.swift
//  Yala
//
//  Las direcciones de las guías de la web de Yala que abre «¿Tienes problemas?», en UNA tabla para cambiarlas en un
//  solo lugar: la web las renombra aparte (decisión 14 de la ronda 2) y, hasta que salga la release, esas páginas
//  todavía no existen. Siri no tiene guía propia: lleva al índice de las guías (decisión 13).
//

import Foundation

nonisolated enum IntegracionesGuiasWeb {
    static let indice = "https://yala-app.pe/guias/"

    /// El nombre de la guía en la web, o `nil` si la integración no tiene guía propia.
    static func slug(_ kind: IntegracionKind) -> String? {
        switch kind {
        case .avisos: "aviso-del-banco"
        case .applePay: "apple-pay"
        case .correos: "correo-del-banco"
        case .claude, .chatgpt, .grok: "conecta-tu-ia"
        case .siri: nil
        }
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
