//
//  ImportarColumnasTexto.swift
//  Yala
//
//  Los textos de elegir qué columna del archivo es cada dato (`importColumns.*` en `ImportarColumnas.strings`, los 16
//  idiomas), leídos con el idioma de la app (variante → padre → main → la clave), como `L10n.ImportarLote1`.
//

import Foundation

extension L10n {
    enum ImportarColumnas {
        static let tabla = "ImportarColumnas"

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

        private static func s(_ key: String) -> String { string("importColumns.\(key)") }

        static var title: String { s("title") }
        static var hint: String { s("hint") }
        /// El dato que el archivo no trae.
        static var notInFile: String { s("notInFile") }
        /// Lo que falta para seguir: la fecha y el monto.
        static var missing: String { s("missing") }
        /// Sin columna de tipo, el signo dice si es gasto.
        static var signHint: String { s("signHint") }
        static var continueAction: String { s("continue") }
        /// El nombre de cada dato.
        static func field(_ field: ImportField) -> String {
            field == .refundID ? DevolucionesEEdicionText.columna : s("field.\(field.rawValue)")
        }
    }
}
