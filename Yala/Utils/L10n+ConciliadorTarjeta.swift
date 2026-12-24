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
            "same.title", "same.titleIncome", "same.count", "same.bank",
            "same.yala", "same.yes", "same.yes.hint", "same.no",
            "same.no.hint", "same.why.days.zero", "same.why.days.one", "same.why.days.other",
            "same.why.processor", "same.why.more", "same.why.moreOtherName", "same.why.less",
            "same.why.lessOtherName", "same.why.rate", "same.why.varies", "same.keeps", "same.undoesAdjustment",
            "same.done.same.one", "same.done.same.other", "same.done.apart.one", "same.done.apart.other",
            "ai.title", "ai.message", "ai.allow", "ai.notNow",
            "purchases.missing.title", "purchases.missing.from", "purchases.missing.around", "purchases.progress",
            "purchases.month", "purchases.interest", "purchases.noInterest", "purchases.whole",
            "purchases.single", "purchases.warn.loose.one", "purchases.warn.loose.other", "purchases.warn.before", "purchases.warn.similar",
            "purchases.warn.noTotal", "purchases.own.title", "purchases.own.from", "purchases.own.convert",
            "purchases.own.keep", "purchases.own.yes", "purchases.own.no", "purchases.own.same",
            "purchases.own.sameInterest", "purchases.own.kept", "purchases.own.ask", "purchases.own.apart",
            "purchases.edit.section", "purchases.edit.total", "purchases.edit.date", "purchases.done.one",
            "purchases.done.other",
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

        // MARK: - Compras en cuotas que faltan o que ya son un gasto (YAL-715)

        static var comprasQueFaltan: String { t("purchases.missing.title") }
        /// «Compra del 14 sep»; «Hacia el 14 sep» si el banco no dice la fecha.
        static func compraDel(_ fecha: String) -> String { t("purchases.missing.from", fecha) }
        static func compraHacia(_ fecha: String) -> String { t("purchases.missing.around", fecha) }
        /// «Cuota 3 de 12».
        static func cuotaDe(_ numero: Int, de total: Int) -> String { t("purchases.progress", numero, total) }
        /// «S/ 234.34 este mes».
        static func esteMes(_ monto: String) -> String { t("purchases.month", monto) }
        static func incluyeInteres(_ monto: String) -> String { t("purchases.interest", monto) }
        static var sinIntereses: String { t("purchases.noInterest") }
        static var compraCompleta: String { t("purchases.whole") }
        static var soloEstaCuota: String { t("purchases.single") }
        static func avisoCuotasSueltas(_ n: Int) -> String {
            n == 1 ? t("purchases.warn.loose.one") : t("purchases.warn.loose.other", n)
        }
        static var avisoAntesDelSaldo: String { t("purchases.warn.before") }
        static var avisoRegistroParecido: String { t("purchases.warn.similar") }
        static var avisoSinTotal: String { t("purchases.warn.noTotal") }
        static var yaSonGasto: String { t("purchases.own.title") }
        static func tuGastoDel(_ fecha: String) -> String { t("purchases.own.from", fecha) }
        static var pasarla: String { t("purchases.own.convert") }
        static var dejarla: String { t("purchases.own.keep") }
        static var siPasarla: String { t("purchases.own.yes") }
        static var noEsEsta: String { t("purchases.own.no") }
        static var mismoGastoEnCuotas: String { t("purchases.own.same") }
        static var mismoGastoConInteres: String { t("purchases.own.sameInterest") }
        static var sigueComoGasto: String { t("purchases.own.kept") }
        static var esEstaCompra: String { t("purchases.own.ask") }
        /// «Dijiste que Muebles Nogal no es tu gasto».
        static func noEraTuGasto(_ nombre: String) -> String { t("purchases.own.apart", nombre) }
        static var editarCompra: String { t("purchases.edit.section") }
        static var editarTotal: String { t("purchases.edit.total") }
        static var editarFecha: String { t("purchases.edit.date") }
        /// «1 gasto pasó a cuotas».
        static func listoPasados(_ n: Int) -> String { n == 1 ? t("purchases.done.one") : t("purchases.done.other", n) }

        // MARK: - ¿Son el mismo gasto? (YAL-712, también en cuentas)

        static var mismoGasto: String { t("same.title") }
        static var mismoIngreso: String { t("same.titleIncome") }
        /// «1 de 3».
        static func mismoCuenta(_ n: Int, de total: Int) -> String { t("same.count", n, total) }
        static var mismoEnElBanco: String { t("same.bank") }
        static var mismoEnYala: String { t("same.yala") }
        static var mismoSi: String { t("same.yes") }
        static var mismoSiPista: String { t("same.yes.hint") }
        static var mismoNo: String { t("same.no") }
        static var mismoNoPista: String { t("same.no.hint") }
        /// «Mismo monto. El banco lo asentó 3 días después.»
        static func mismoPorDias(_ dias: Int) -> String {
            switch dias {
            case 0: t("same.why.days.zero")
            case 1: t("same.why.days.one")
            default: t("same.why.days.other", dias)
            }
        }
        /// «Mismo monto. El banco pone a quien procesa el cobro, no al comercio.»
        static var mismoPorIntermediario: String { t("same.why.processor") }
        /// «El banco usa otro nombre y cobró S/ 3.50 más: puede ser la propina.»
        static func mismoPorMonto(_ diferencia: String, deMas: Bool, otroNombre: Bool) -> String {
            switch (deMas, otroNombre) {
            case (true, false): t("same.why.more", diferencia)
            case (true, true): t("same.why.moreOtherName", diferencia)
            case (false, false): t("same.why.less", diferencia)
            case (false, true): t("same.why.lessOtherName", diferencia)
            }
        }
        /// «La diferencia de S/ 3.50 puede ser el tipo de cambio.»
        static func mismoPorTipoDeCambio(_ diferencia: String) -> String { t("same.why.rate", diferencia) }
        /// Un abono: «El monto del banco varía en S/ 3.50.»
        static func mismoVaria(_ diferencia: String) -> String { t("same.why.varies", diferencia) }
        /// «Si es el mismo, quedará en S/ 52.00.»
        static func mismoQuedaEn(_ monto: String) -> String { t("same.keeps", monto) }
        /// «Si es el mismo, también se corrige el ajuste de saldo con el que cerraste el período anterior.»
        static var mismoDeshaceAjuste: String { t("same.undoesAdjustment") }
        /// «2 eran el mismo gasto · 1 se agrega aparte».
        static func mismoResumen(iguales: Int, aparte: Int) -> String {
            var partes: [String] = []
            if iguales > 0 { partes.append(iguales == 1 ? t("same.done.same.one") : t("same.done.same.other", iguales)) }
            if aparte > 0 { partes.append(aparte == 1 ? t("same.done.apart.one") : t("same.done.apart.other", aparte)) }
            return partes.joined(separator: " · ")
        }

        // MARK: - El permiso de IA del conciliador (datos en iCloud privado)

        static var permisoTitulo: String { t("ai.title") }
        static var permisoTexto: String { t("ai.message") }
        static var permisoSi: String { t("ai.allow") }
        static var permisoNo: String { t("ai.notNow") }

        // MARK: - Listo

        /// El título de «Listo» cuando alguna moneda no cuadra.
        static var listoAlgunaNoCuadra: String { t("done.multi.off") }
        /// «Soles: cuadra con tu banco».
        static func lineaCuadra(_ moneda: String) -> String { t("done.line.ok", moneda) }
        /// «Dólares: quedó a US$ 15.00 del banco».
        static func lineaA(_ moneda: String, monto: String) -> String { t("done.line.off", moneda, monto) }
    }
}
