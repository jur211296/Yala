//
//  Avisos24Text.swift
//  Yala
//
//  Textos de los avisos de 2.4 (parte 1). Tabla propia (`Avisos24.strings`), leída con el idioma de la app como
//  `BandejaIAAvisoText`, para no tocar `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum Avisos24Text {
    static let table = "Avisos24"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "avisos24.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    private static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    // MARK: - Perfil › Notificaciones

    enum Ajustes {
        static var general: String { string("ajustes.general") }
        static var generalPie: String { string("ajustes.general.pie") }
        static var suenan: String { string("ajustes.suenan") }
        static var suenanPie: String { string("ajustes.suenan.pie") }
        static var gastosPorRevisar: String { string("ajustes.gastosPorRevisar") }
        static var gastosPorRevisarDetalle: String { string("ajustes.gastosPorRevisar.detalle") }
        static var pagos: String { string("ajustes.pagos") }
        static var pagosDetalle: String { string("ajustes.pagos.detalle") }
        static var tarjeta: String { string("ajustes.tarjeta") }
        static var grupos: String { string("ajustes.grupos") }
        static var gruposDetalle: String { string("ajustes.grupos.detalle") }
        static var deudas: String { string("ajustes.deudas") }
        static var deudasDetalle: String { string("ajustes.deudas.detalle") }
        static var deudasSinGrupos: String { string("ajustes.deudas.sinGrupos") }
        static var prestamos: String { string("ajustes.prestamos") }
        static var prestamosDetalle: String { string("ajustes.prestamos.detalle") }
        static var presupuesto: String { string("ajustes.presupuesto") }
        static var presupuestoDetalle: String { string("ajustes.presupuesto.detalle") }
        static var sinAnotar: String { string("ajustes.sinAnotar") }
        static func sinAnotarDetalle(_ hora: String) -> String { format("ajustes.sinAnotar.detalle", hora) }
        static var silencio: String { string("ajustes.silencio") }
        static func silencioRango(_ desde: String, _ hasta: String) -> String {
            format("ajustes.silencio.rango", desde, hasta)
        }
        static func silencioDetalle(_ hasta: String) -> String { format("ajustes.silencio.detalle", hasta) }
        static var silencioDesde: String { string("ajustes.silencio.desde") }
        static var silencioHasta: String { string("ajustes.silencio.hasta") }
        static var silencioPie: String { string("ajustes.silencio.pie") }
        static var enLaBandeja: String { string("ajustes.enLaBandeja") }
        static var enLaBandejaPie: String { string("ajustes.enLaBandeja.pie") }
        static var iosApagadoTitulo: String { string("ajustes.iosApagado.titulo") }
        static var iosApagadoCuerpo: String { string("ajustes.iosApagado.cuerpo") }
        static var abrirAjustes: String { string("ajustes.abrirAjustes") }
    }

    // MARK: - Bandeja › Avisos

    enum Bandeja {
        static var titulo: String { string("bandeja.titulo") }
        static func encabezado(noLeidos: Int) -> String {
            noLeidos == 0 ? string("bandeja.titulo") : format("bandeja.encabezado", noLeidos)
        }
        static func verTodos(_ n: Int) -> String { format("bandeja.verTodos", n) }
        static var marcarLeidos: String { string("bandeja.marcarLeidos") }
        static var descartar: String { string("bandeja.descartar") }
        static var sinLeer: String { string("bandeja.sinLeer") }
        static var vacioTitulo: String { string("bandeja.vacio.titulo") }
        static var vacioCuerpo: String { string("bandeja.vacio.cuerpo") }
        static var listo: String { string("bandeja.listo") }
        static var abrir: String { string("bandeja.abrir") }
        static var nivelAccion: String { string("bandeja.nivel.accion") }
        static var nivelSaber: String { string("bandeja.nivel.saber") }
        static var nivelRegistro: String { string("bandeja.nivel.registro") }
    }

    // MARK: - El aviso del pago automático

    enum PagoAutomatico {
        /// «Netflix · S/ 44.90 listo para aprobar».
        static func listo(_ nombre: String, _ monto: String) -> String { format("pagoAutomatico.listo", nombre, monto) }
        /// «Netflix · S/ 44.90 por revisar»: le falta cuenta o subcategoría.
        static func porRevisar(_ nombre: String, _ monto: String) -> String {
            format("pagoAutomatico.porRevisar", nombre, monto)
        }
        /// «Pago automático de hoy · Visa BBVA · Streaming».
        static func detalle(_ cuenta: String, _ subcategoria: String) -> String {
            format("pagoAutomatico.detalle", cuenta, subcategoria)
        }
        static var detalleIncompleto: String { string("pagoAutomatico.detalleIncompleto") }
        static var aprobar: String { string("accion.aprobar") }
        static var recordarEnUnaHora: String { string("accion.recordarEnUnaHora") }
        static var cambiarEnYala: String { string("accion.cambiarEnYala") }
        static var completarEnYala: String { string("accion.completarEnYala") }
        /// «Netflix · S/ 44.90 guardado»: la confirmación, sin sonar.
        static func guardado(_ nombre: String, _ monto: String) -> String { format("pagoAutomatico.guardado", nombre, monto) }
        static var guardadoDetalle: String { string("pagoAutomatico.guardadoDetalle") }
        /// «Netflix sigue en tu Bandeja»: si «Aprobar» desde el aviso no pudo. Sin negativas en la pantalla bloqueada.
        static func espera(_ nombre: String) -> String { format("pagoAutomatico.espera", nombre) }
        static var esperaDetalle: String { string("pagoAutomatico.esperaDetalle") }
    }
}
