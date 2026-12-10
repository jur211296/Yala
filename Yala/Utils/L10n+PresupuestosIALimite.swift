//
//  L10n+PresupuestosIALimite.swift
//  Yala
//
//  Los textos de cómo se fija el límite de un presupuesto (`presupuestoLimite.*` en `PresupuestosIALimite.strings`, los
//  16 idiomas), leídos con el idioma de la app (variante → padre → main → la clave), como `L10n.LimiteTarjeta`.
//

import Foundation

extension L10n {
    enum PresupuestosIALimite {
        static let tabla = "PresupuestosIALimite"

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

        private static func s(_ key: String) -> String { string("presupuestoLimite.\(key)") }
        private static func f(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        // MARK: Editor

        /// «¿Cómo se fija el límite?»
        static var seccion: String { s("section.title") }
        static var fijo: String { s("rule.fixed.title") }
        /// «S/ 900.00 cada mes».
        static func fijoDetalle(_ monto: String) -> String { f("rule.fixed.detail", monto) }
        static var segunIngresos: String { s("rule.income.title") }
        /// «20 % de tus ingresos → S/ 1,050.00 en diciembre».
        static func segunIngresosDetalle(porcentaje: String, monto: String, mes: String) -> String {
            f("rule.income.detail", porcentaje, monto, mes)
        }
        static var segunIngresosDetalleVacio: String { s("rule.income.detailEmpty") }
        static var segunGasto: String { s("rule.spending.title") }
        static func segunGastoDetalle(_ monto: String) -> String { f("rule.spending.detail", monto) }
        static var segunGastoDetalleVacio: String { s("rule.spending.detailEmpty") }
        static var porcentaje: String { s("percent.label") }
        /// «Ingresos de diciembre».
        static func ingresosDe(_ mes: String) -> String { f("income.monthLabel", mes) }
        static var ingresosPie: String { s("income.footer") }
        static func ingresosSinDatos(_ monto: String) -> String { f("income.noData", monto) }
        static var gastoPie: String { s("spending.footer") }
        static var gastoProvisional: String { s("spending.provisional") }
        static func gastoSinDatos(_ monto: String) -> String { f("spending.noData", monto) }
        /// El rótulo del importe con una regla elegida: es el respaldo.
        static var montoRespaldo: String { s("amount.fallbackLabel") }
        static var soloMensuales: String { s("onlyMonthly") }

        // MARK: Fila y detalle

        /// «20 % de lo que ganas».
        static func etiquetaIngresos(_ porcentaje: String) -> String { f("badge.income", porcentaje) }
        static var etiquetaGasto: String { s("badge.spending") }
        static var etiquetaGastoProvisional: String { s("badge.spendingProvisional") }
        /// «Sueldo no llegó el día 15: el límite bajó S/ 600.00.» Sin nombre, «Un ingreso fijo de S/ 3,000.00 no llegó…».
        static func ingresoNoLlego(nombre: String?, monto: String, dia: Int, bajada: String) -> String {
            if let nombre, !nombre.isEmpty {
                return f("notice.incomeMissing", nombre, dia, bajada)
            }
            return f("notice.incomeMissingUnnamed", monto, dia, bajada)
        }

        // MARK: Formatos

        /// «20 %», con el formato del idioma de la app.
        static func porcentajeTexto(_ valor: Double) -> String {
            (LimiteDelPresupuesto.acotado(valor) / 100).formatted(
                .percent.precision(.fractionLength(0...1)).locale(LanguageManager.resolved.locale)
            )
        }

        /// «diciembre»: el mes solo, en el idioma de la app.
        static func nombreDelMes(_ fecha: Foundation.Date, calendar: Calendar = userConfiguredCalendar()) -> String {
            let formatter = DateFormatter()
            formatter.locale = LanguageManager.resolved.locale
            formatter.calendar = calendar
            formatter.setLocalizedDateFormatFromTemplate("LLLL")
            return formatter.string(from: fecha)
        }

        /// La línea que va bajo el límite en la fila y el detalle, o `nil` con monto fijo.
        static func etiqueta(_ resultado: LimiteDelPresupuesto.Resultado, porcentaje: Double) -> String? {
            guard resultado.siguioLaRegla else { return nil }
            switch resultado.reglaElegida {
            case .fijo: return nil
            case .segunIngresos: return etiquetaIngresos(porcentajeTexto(porcentaje))
            case .segunGasto:
                let provisional = resultado.notas.contains { if case .provisional = $0 { return true } else { return false } }
                return provisional ? etiquetaGastoProvisional : etiquetaGasto
            }
        }
    }
}
