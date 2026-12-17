//
//  L10n+GruposBuscarInvitar.swift
//  Yala
//
//  Textos del lote P09 (Grupos: buscar dentro del grupo), en su propia tabla `GruposBuscarInvitar.strings` (16 idiomas),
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
}
