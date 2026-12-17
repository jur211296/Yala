//
//  L10n+GruposBuscarInvitar.swift
//  Yala
//
//  Textos de Grupos: buscar dentro del grupo (lote P09) e invitar por correo (YAL-40), en su propia tabla `GruposBuscarInvitar.strings` (16 idiomas),
//  leídos con el idioma de la app (variante → padre → main → la clave), como `L10n.Compartido`.
//

import Foundation

extension L10n {
    enum BuscarEnGrupo {
        static let tabla = "GruposBuscarInvitar"

        static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
            if value == sentinel, let parent = resolution.parentBundle {
                value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            if value == sentinel {
                value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            return value == sentinel ? key : value
        }

        /// Marcador del campo que asoma arriba de los gastos del grupo.
        static var placeholder: String { string("gruposBuscar.placeholder") }
        /// La X del campo: lo vacía y lo vuelve a esconder (VoiceOver).
        static var borrar: String { string("gruposBuscar.clear") }
        /// Título del vacío cuando la búsqueda no encuentra nada.
        static var sinResultadosTitulo: String { string("gruposBuscar.noResults.title") }
        /// «Ningún gasto del grupo coincide con «%@».»
        static func sinResultadosMensaje(_ texto: String) -> String {
            String(format: string("gruposBuscar.noResults.message"), locale: LanguageManager.resolved.locale, texto)
        }
    }

    /// Grupos: invitar por correo (YAL-40). Misma tabla.
    enum InvitarPorCorreo {
        private static func t(_ key: String) -> String { BuscarEnGrupo.string("gruposInvitarCorreo.\(key)") }
        private static func t(_ key: String, _ args: CVarArg...) -> String {
            String(format: t(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        static var titulo: String { t("title") }
        static var mensaje: String { t("message") }
        static var campo: String { t("field") }
        static var anadir: String { t("add") }
        /// VoiceOver: quitar un correo de la lista.
        static func quitar(_ correo: String) -> String { t("remove", correo) }
        static var enviar: String { t("send") }
        static var compartirEnlace: String { t("shareLink") }
        /// «Invitación enviada a a…@gmail.com».
        static func fila(_ correo: String) -> String { t("row", correo) }
        static var reenviar: String { t("resend") }
        static var reenviada: String { t("resent") }
        static var sinRed: String { t("offline") }
        static var invalido: String { t("invalid") }
        static var repetido: String { t("duplicate") }
        static func demasiados(_ maximo: Int) -> String { t("tooMany", maximo) }
        /// Tope del día agotado.
        static var limite: String { t("limit") }
        /// Tope del día: aún caben algunos, pero no todos los de la lista.
        static func quedan(_ cuantos: Int) -> String { t("left", cuantos) }
        static var sinPermiso: String { t("notAllowed") }
        static var fallo: String { t("failed") }
        static func algunosNo(_ correos: String) -> String { t("someFailed", correos) }
    }
}
