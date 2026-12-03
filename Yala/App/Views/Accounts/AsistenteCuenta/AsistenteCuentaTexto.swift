//
//  AsistenteCuentaTexto.swift
//  Yala
//
//  Los textos propios del asistente de «Nueva cuenta» (`asistenteCuenta.*` en `AsistenteCuenta.strings`, los 16
//  idiomas), leídos con el idioma de la app como `AsistenteCreacionTexto` (variante → padre → main → la clave). Las
//  preguntas que ya existían vienen de Primeros pasos (`L10n.PrimerosPasos23.Account`).
//

import Foundation

extension L10n {
    enum AsistenteCuenta {
        static let tabla = "AsistenteCuenta"

        static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            let full = "asistenteCuenta.\(key)"
            var value = resolution.bundle.localizedString(forKey: full, value: sentinel, table: tabla)
            if value == sentinel, let parent = resolution.parentBundle {
                value = parent.localizedString(forKey: full, value: sentinel, table: tabla)
            }
            if value == sentinel {
                value = Bundle.main.localizedString(forKey: full, value: sentinel, table: tabla)
            }
            return value == sentinel ? full : value
        }

        private static func s(_ key: String) -> String { string(key) }

        /// Lo que se crea, encima del progreso: el mismo título que el formulario.
        static var titulo: String { L10n.Account.new }
        static var descartarTitulo: String { s("discard.title") }
        static var crear: String { s("create") }
        /// «Crear», a tamaños de accesibilidad: «Crear cuenta» puede no caber junto a Atrás en un iPhone SE.
        static var crearCorto: String { s("createShort") }
        static var tipoPregunta: String { s("kind.question") }
        static var tipoDetalle: String { s("kind.subtitle") }
        static var monedaDetalle: String { s("currency.subtitle") }
        static var monedaDetalleTarjeta: String { s("currency.subtitleCard") }
        /// Con «Solo gastos» la moneda no es la del saldo: es en la que se anotan los gastos.
        static var monedaDetalleSoloGastos: String { s("currency.subtitleExpensesOnly") }
        static var otraMoneda: String { s("currency.other") }
        static var otraMonedaPista: String { s("currency.otherHint") }
        static var nombreRepetido: String { s("name.taken") }
        static var diaEtiqueta: String { s("day.label") }
        static var resumenPregunta: String { s("summary.question") }
        static var resumenDetalle: String { s("summary.detail") }
        static var resumenTipo: String { s("summary.type") }
        static var resumenMoneda: String { s("summary.currency") }
        static var resumenNombre: String { s("summary.name") }
        static var resumenSaldo: String { s("summary.balance") }
        static var resumenDeuda: String { s("summary.owe") }
        static var resumenCierre: String { s("summary.statement") }
        static var resumenPago: String { s("summary.payment") }
        static var resumenRecordatorio: String { s("summary.reminder") }

        /// «Día 15».
        static func dia(_ dia: Int) -> String {
            String(format: s("summary.day"), locale: LanguageManager.resolved.locale, dia)
        }

        /// Los textos de «Solo gastos» en Editar cuenta y en la hoja de la cuenta (lote A de la auditoría 2.4).
        enum SoloGastos {
            static func string(_ key: String) -> String { AsistenteCuenta.string(key) }

            static var gastadoHastaHoy: String { string("expensesOnly.spentToDate") }
            static var agregarGastoQueFalto: String { string("expensesOnly.addMissing") }

            /// «Desde el 25 nov 2026 · Este mes: S/ 50.00».
            static func desdeEsteMes(fecha: String, monto: String) -> String {
                String(format: string("expensesOnly.sinceThisMonth"), locale: LanguageManager.resolved.locale,
                       fecha, monto)
            }

            /// El título de la gráfica de gastos: «Gasto por día», por semana, por mes o por año, como agrupa la gráfica.
            static func gastoPor(_ grouping: TrendGrouping) -> String {
                switch grouping {
                case .day: return string("expensesOnly.perDay")
                case .week: return string("expensesOnly.perWeek")
                case .month: return string("expensesOnly.perMonth")
                case .year: return string("expensesOnly.perYear")
                }
            }
        }
    }
}
