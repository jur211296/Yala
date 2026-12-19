//
//  L10n+ConciliadorTarjeta.swift
//  Yala
//
//  Textos del conciliador en tarjetas de crédito (card YAL-566): el ciclo de corte, las dos monedas y las cuotas ya
//  registradas. Tabla propia `ConciliadorTarjeta.strings` (16 idiomas), leída con el idioma de la app (variante → padre
//  → main → la clave), como `L10n.BuscarEnGrupo`. Los textos de siempre del conciliador siguen en `ConciliadorTexto`.
//

import Foundation

extension L10n {
    enum ConciliadorTarjeta {
        static let tabla = "ConciliadorTarjeta"

        static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            let fullKey = "conciliadorTarjeta.\(key)"
            var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: tabla)
            if value == sentinel, let parent = resolution.parentBundle {
                value = parent.localizedString(forKey: fullKey, value: sentinel, table: tabla)
            }
            if value == sentinel {
                value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: tabla)
            }
            return value == sentinel ? fullKey : value
        }

        private static func t(_ key: String) -> String { string(key) }
        private static func t(_ key: String, _ args: CVarArg...) -> String {
            String(format: t(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        /// Todas las claves de la tabla (sin el prefijo): la prueba de idiomas las recorre.
        static let claves = [
            "setup.cycle", "setup.body", "setup.photos.sub", "result.skipped.one", "result.skipped.other",
            "reading.step.compare", "state.ok.title", "state.empty.title", "state.empty.body.one",
            "state.empty.body.other", "state.pages.note", "done.ok",
            "result.balance.debt", "currency.title", "currency.pending", "currency.ok", "currency.a11y.pending",
            "currency.a11y.ok", "installments.section", "installments.mark", "installments.markNoNumber",
            "installments.warning", "installments.a11y", "done.multi.off", "done.line.ok", "done.line.off",
        ]

        // MARK: - El ciclo

        /// «Ciclo»: el rótulo del selector en una tarjeta con día de corte (en vez de «Mes»).
        static var ciclo: String { t("setup.cycle") }
    /// «Sube el estado de cuenta de un ciclo…»: la explicación de Ajustes en una tarjeta con día de corte.
    static var explicacion: String { t("setup.body") }
    /// «Del ciclo completo»: el detalle de «Fotos o capturas».
    static var fotosDetalle: String { t("setup.photos.sub") }
    /// «1 movimiento en otra moneda o de fuera del ciclo no entró en la comparación.»
    static func noComparados(_ n: Int) -> String {
        n == 1 ? t("result.skipped.one") : t("result.skipped.other", n)
    }
        /// «Comparando con tus registros del 21 nov al 20 dic».
        static func pasoComparar(desde: String, hasta: String) -> String { t("reading.step.compare", desde, hasta) }
        /// «Tu ciclo del 21 nov al 20 dic cuadra».
        static func cuadraTitulo(desde: String, hasta: String) -> String { t("state.ok.title", desde, hasta) }
        /// «No tienes registros del 21 nov al 20 dic en esta tarjeta».
        static func vacioTitulo(desde: String, hasta: String) -> String { t("state.empty.title", desde, hasta) }
        /// «…Puedes registrarlo y empezar el ciclo siguiente cuadrado»: el texto del vacío.
        static func vacioTexto(_ n: Int) -> String {
            n == 1 ? t("state.empty.body.one") : t("state.empty.body.other", n)
        }
        /// «Sin esas páginas, la comparación dejaría fuera parte del ciclo».
        static var paginasNota: String { t("state.pages.note") }
        /// «Tu ciclo del 21 nov al 20 dic cuadra con tu banco».
        static func listoCuadra(desde: String, hasta: String) -> String { t("done.ok", desde, hasta) }

        // MARK: - El resultado con dos monedas

        /// «Tu deuda terminaría en»: la barra de una tarjeta que debe.
        static var deudaTerminaria: String { t("result.balance.debt") }
        /// «Moneda»: el nombre del selector para VoiceOver.
        static var moneda: String { t("currency.title") }
        /// «Soles · 2».
        static func segmentoPendiente(_ moneda: String, _ faltan: Int) -> String { t("currency.pending", moneda, faltan) }
        /// «Soles · Cuadra».
        static func segmentoCuadra(_ moneda: String) -> String { t("currency.ok", moneda) }
        /// VoiceOver: «Soles, faltan 2».
        static func segmentoPendienteVoz(_ moneda: String, _ faltan: Int) -> String {
            t("currency.a11y.pending", moneda, faltan)
        }
        /// VoiceOver: «Soles, cuadra».
        static func segmentoCuadraVoz(_ moneda: String) -> String { t("currency.a11y.ok", moneda) }

        // MARK: - Cuotas ya registradas

        /// «Ya registradas en cuotas · 1».
        static func seccionCuotas(_ n: Int) -> String { t("installments.section", n) }
        /// «Cuota 2 de 6 · Televisor».
        static func marcaCuota(numero: Int, de: Int, compra: String) -> String {
            t("installments.mark", numero, de, compra)
        }
        /// «Una de 6 cuotas · Televisor», cuando el banco no escribe qué cuota es.
        static func marcaCuotaSinNumero(de: Int, compra: String) -> String { t("installments.markNoNumber", de, compra) }
        /// «Ya registrada en cuotas: marcarla duplicaría el gasto».
        static var avisoCuota: String { t("installments.warning") }
        /// VoiceOver: «Cuota 2 de 6 · Televisor. Ya registrada en cuotas».
        static func cuotaVoz(_ marca: String) -> String { t("installments.a11y", marca) }

        // MARK: - Listo

        /// El título de «Listo» cuando alguna moneda no cuadra.
        static var listoAlgunaNoCuadra: String { t("done.multi.off") }
        /// «Soles: cuadra con tu banco».
        static func lineaCuadra(_ moneda: String) -> String { t("done.line.ok", moneda) }
        /// «Dólares: quedó a US$ 15.00 del banco».
        static func lineaA(_ moneda: String, monto: String) -> String { t("done.line.off", moneda, monto) }
    }
}
