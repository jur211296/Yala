//
//  AccesoCompartidoTexto.swift
//  Yala
//
//  Los textos del botón «Compartido» y de su hoja (`accesoCompartido.*` en `AccesoCompartido.strings`, los 16 idiomas),
//  leídos con el idioma de la app (variante → padre → main → la clave), como `L10n.BandejaChipGrupo`.
//

import Foundation

extension L10n {
    enum AccesoCompartido {
        static let tabla = "AccesoCompartido"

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

        private static func s(_ key: String) -> String { string("accesoCompartido.\(key)") }

        /// «Compartido»: el nombre del botón para VoiceOver.
        static var boton: String { s("boton") }
        /// «Yo»: el botón sin nada elegido (el gasto es solo tuyo).
        static var yo: String { s("yo") }
        /// Lo que hace el botón, para VoiceOver.
        static var botonHint: String { s("botonHint") }
        /// El título de la hoja.
        static var hojaTitulo: String { s("hojaTitulo") }
        /// El nombre del selector «Grupo | Persona» para VoiceOver.
        static var segmentos: String { s("segmentos") }
        static var grupo: String { s("grupo") }
        static var persona: String { s("persona") }
        /// La acción de arriba en Grupo.
        static var crearGrupo: String { s("crearGrupo") }
        static var crearGrupoHint: String { s("crearGrupoHint") }
        /// La línea de Grupo sin grupos.
        static var vacioGrupo: String { s("vacioGrupo") }
        /// La línea de Persona sin personas.
        static var vacioPersona: String { s("vacioPersona") }
        /// Deja de compartir lo elegido (Bandeja).
        static var quitar: String { s("quitar") }
        /// El valor de VoiceOver de la bolita elegida.
        static var elegido: String { s("elegido") }
        /// Por qué el botón va apagado en Nuevo registro con «Mi parte».
        static var miParteNuevo: String { s("miParteNuevo") }
    }
}
