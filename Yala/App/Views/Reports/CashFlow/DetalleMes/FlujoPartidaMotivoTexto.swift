//
//  FlujoPartidaMotivoTexto.swift
//  Yala
//
//  Los textos de la fila de la partida del detalle del mes (`flujoPartidaMotivo.*` en `FlujoPartidaMotivo.strings`, los
//  16 idiomas), leídos con el idioma de la app como `L10n.FlujoDetalleMes`. Tabla propia: la de la historia del mes la
//  fija entera su propia prueba, y así ninguna de las dos pisa a la otra.
//

import Foundation

extension L10n {
    enum FlujoPartidaMotivo {
        static let tabla = "FlujoPartidaMotivo"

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

        private static func s(_ key: String) -> String { string("flujoPartidaMotivo.\(key)") }

        /// El nombre de un motivo: «Tipo de cambio», «Ajustes de saldo», «Transferencias con cuentas que no suman»,
        /// «Parte de gastos de grupo que no es tuya».
        static func motivo(_ motivo: FlujoPartidaDeSaldo.Motivo) -> String {
            s(FlujoPartidaMotivoLogica.clave(motivo))
        }
        /// «Otros movimientos del saldo»: la fila con dos o más motivos.
        static var varios: String { s("several") }
        /// Pista de VoiceOver de la fila con el reparto cerrado.
        static var verReparto: String { s("showBreakdown") }
        /// Pista de VoiceOver de la fila con el reparto abierto.
        static var ocultarReparto: String { s("hideBreakdown") }
    }
}
