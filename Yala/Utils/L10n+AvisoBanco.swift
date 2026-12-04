//
//  L10n+AvisoBanco.swift
//  Yala
//
//  Aviso del banco por push y propuesta de la IA (2.3, aviso-banco-push): la marca «Sugerido» de la Bandeja, el aviso del
//  permiso de notificaciones al terminar la guía de reenvío y la oferta de guardar los 4 dígitos. Las claves del texto
//  de la notificación (`notifications.bankMail.*`) las resuelve iOS contra el bundle; aquí no tienen accesor.
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` en su
/// fichero.
private func avisoBancoString(_ key: String) -> String {
    let resolution = LanguageManager.resolved
    let sentinel = "__YALA_MISSING__"
    let variantValue = NSLocalizedString(key, bundle: resolution.bundle, value: sentinel, comment: "")
    if variantValue != sentinel { return variantValue }
    if let parent = resolution.parentBundle {
        let parentValue = NSLocalizedString(key, bundle: parent, value: sentinel, comment: "")
        if parentValue != sentinel { return parentValue }
    }
    let mainValue = NSLocalizedString(key, bundle: .main, value: sentinel, comment: "")
    if mainValue != sentinel { return mainValue }
    return key
}

extension L10n {
    enum AvisoBanco {
        static var sugeridoIA: String { avisoBancoString("avisoBanco.sugeridoIA") }

        enum Permiso {
            static var titulo: String { avisoBancoString("avisoBanco.permiso.titulo") }
            static var mensaje: String { avisoBancoString("avisoBanco.permiso.mensaje") }
            static var permitir: String { avisoBancoString("avisoBanco.permiso.permitir") }
            static var ahoraNo: String { avisoBancoString("avisoBanco.permiso.ahoraNo") }
        }

        enum Digitos {
            static func titulo(_ digitos: String, _ cuenta: String) -> String {
                String(format: avisoBancoString("avisoBanco.digitos.titulo"), digitos, cuenta)
            }
            static var detalle: String { avisoBancoString("avisoBanco.digitos.detalle") }
            static var guardar: String { avisoBancoString("avisoBanco.digitos.guardar") }
            static var guardado: String { avisoBancoString("avisoBanco.digitos.guardado") }
        }
    }
}
