//
//  L10n+VentasEnCuotas24.swift
//  Yala
//
//  Los textos de Ventas en cuotas 2.4: el segmento «Compras · Ventas» de Cuotas, el alta con «Compré | Vendí», la
//  lista, el detalle, la hoja de cobro, Planificados, el Flujo de caja, la ficha de la persona, el Panel y el aviso del
//  día de la cuota. Tabla `VentasEnCuotas24.strings` en los 16 idiomas, leída con el idioma de la app (variante → padre
//  → main → la clave), como `Cuotas24Text`.
//

import Foundation

enum VentasEnCuotas24Text {
    static let tabla = "VentasEnCuotas24"

    static func string(_ key: String) -> String {
        let resolution = LanguageManager.resolved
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

    private static func s(_ key: String) -> String { string(key) }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    // MARK: Segmento y alta

    static var segmentLabel: String { s("ventas.segment.label") }
    static var segmentCompras: String { s("ventas.segment.compras") }
    static var segmentVentas: String { s("ventas.segment.ventas") }
    static var addBoth: String { s("ventas.add.both") }
    static var altaTipo: String { s("ventas.alta.tipo") }
    static var altaCompre: String { s("ventas.alta.compre") }
    static var altaVendi: String { s("ventas.alta.vendi") }

    // MARK: Lista

    static func heroLabel(_ mes: String) -> String { f("ventas.hero.label %@", mes) }
    static func heroAtrasados(_ atrasado: String) -> String { f("ventas.hero.atrasados %@", atrasado) }
    static func heroFalta(_ falta: String) -> String { f("ventas.hero.falta %@", falta) }
    static var sectionPorCobrar: String { s("ventas.section.porCobrar") }
    static var sectionCobradas: String { s("ventas.section.cobradas") }
    static var emptyTitle: String { s("ventas.empty.title") }
    static var emptyMessage: String { s("ventas.empty.message") }
    static var addVenta: String { s("ventas.add.venta") }
    static func rowProgress(_ k: Int, _ n: Int) -> String { f("ventas.row.progress %1$d %2$d", k, n) }
    static func rowFaltan(_ fecha: String, _ monto: String) -> String { f("ventas.row.faltan %1$@ %2$@", fecha, monto) }
    static func rowAtrasada(_ dias: Int) -> String {
        dias == 1 ? s("ventas.row.atrasada.uno") : f("ventas.row.atrasada.varios %d", dias)
    }
    static func rowCuotaDe(_ k: Int, _ n: Int) -> String { f("ventas.row.cuotaDe %1$d %2$d", k, n) }
    static var rowCobrada: String { s("ventas.row.cobrada") }
    static var rowEsteMes: String { s("ventas.row.esteMes") }

    // MARK: Formulario

    static var editorNewTitle: String { s("ventas.editor.newTitle") }
    static var editorEditTitle: String { s("ventas.editor.editTitle") }
    static var editorQue: String { s("ventas.editor.que") }
    static var editorQuePlaceholder: String { s("ventas.editor.quePlaceholder") }
    static var editorPrecio: String { s("ventas.editor.precio") }
    static var editorCuotas: String { s("ventas.editor.cuotas") }
    static var editorCuota: String { s("ventas.editor.cuota") }
    static var editorPrimera: String { s("ventas.editor.primera") }
    static var editorSeCobraEn: String { s("ventas.editor.seCobraEn") }
    static var editorCategoria: String { s("ventas.editor.categoria") }
    static var editorSinCategoria: String { s("ventas.editor.sinCategoria") }
    static var editorAQuien: String { s("ventas.editor.aQuien") }
    static var editorNadie: String { s("ventas.editor.nadie") }
    static var editorAQuienNota: String { s("ventas.editor.aQuienNota") }
    static var editorCuentaComo: String { s("ventas.editor.cuentaComo") }
    static var modoIngreso: String { s("ventas.modo.ingreso") }
    static var modoDevolucion: String { s("ventas.modo.devolucion") }
    static var notaIngreso: String { s("ventas.modo.notaIngreso") }
    static var notaDevolucion: String { s("ventas.modo.notaDevolucion") }
    static var editorAvisar: String { s("ventas.editor.avisar") }
    static func editorResumen(_ n: Int, _ monto: String, _ fecha: String) -> String {
        f("ventas.editor.resumen %1$d %2$@ %3$@", n, monto, fecha)
    }
    static var editorGuardar: String { s("ventas.editor.guardar") }
    static var editorMissing: String { s("ventas.editor.missing") }
    static var editorSinCuentas: String { s("ventas.editor.sinCuentas") }
    static var editorError: String { s("ventas.editor.error") }
    static var editorMenosQueCobrado: String { s("ventas.editor.menosQueCobrado") }

    // MARK: Detalle

    static var detailTeFalta: String { s("ventas.detail.teFalta") }
    static func detailProxima(_ k: Int, _ n: Int, _ monto: String, _ fecha: String) -> String {
        f("ventas.detail.proxima %1$d %2$d %3$@ %4$@", k, n, monto, fecha)
    }
    static func detailCobraste(_ cobrado: String, _ total: String, _ fin: String) -> String {
        f("ventas.detail.cobraste %1$@ %2$@ %3$@", cobrado, total, fin)
    }
    static var detailTerminada: String { s("ventas.detail.terminada") }
    static var detailComprador: String { s("ventas.detail.comprador") }
    static var detailSinPersona: String { s("ventas.detail.sinPersona") }
    static var detailEnlazar: String { s("ventas.detail.enlazar") }
    static var detailVendida: String { s("ventas.detail.vendida") }
    static var detailCalendario: String { s("ventas.detail.calendario") }
    static var colCuota: String { s("ventas.col.cuota") }
    static var colFecha: String { s("ventas.col.fecha") }
    static var colMonto: String { s("ventas.col.monto") }
    static var colEstado: String { s("ventas.col.estado") }
    static var estadoCobrada: String { s("ventas.estado.cobrada") }
    static func estadoParcial(_ cobrado: String, _ monto: String) -> String {
        f("ventas.estado.parcial %1$@ %2$@", cobrado, monto)
    }
    static var estadoAtrasada: String { s("ventas.estado.atrasada") }
    static var estadoPorCobrar: String { s("ventas.estado.porCobrar") }
    static var cobre: String { s("ventas.boton.cobre") }
    static var unaParte: String { s("ventas.boton.unaParte") }
    static var recordarle: String { s("ventas.boton.recordarle") }
    static var editar: String { s("ventas.boton.editar") }
    static var borrar: String { s("ventas.boton.borrar") }
    static var borrarTitulo: String { s("ventas.borrar.titulo") }
    static var borrarMensaje: String { s("ventas.borrar.mensaje") }
    static var borrarSoloFalta: String { s("ventas.borrar.soloFalta") }
    static var borrarTodo: String { s("ventas.borrar.todo") }
    static var borrarCancelar: String { s("ventas.borrar.cancelar") }
    static var borrarError: String { s("ventas.borrar.error") }
    /// El texto que se manda a la persona: en tercera persona, con el nombre de quien vende.
    static func recordatorio(vendedor: String, titulo: String, numero: Int, de: Int, monto: String,
                             faltan: String) -> String {
        f("ventas.recordatorio %1$@ %2$@ %3$d %4$d %5$@ %6$@", vendedor, titulo, numero, de, monto, faltan)
    }

    // MARK: Hoja de cobro

    static func cobroTitulo(_ k: Int) -> String { f("ventas.cobro.titulo %d", k) }
    static var cobroTodo: String { s("ventas.cobro.todo") }
    static var cobroParte: String { s("ventas.cobro.parte") }
    static var cobroForma: String { s("ventas.cobro.forma") }
    static var cobroMonto: String { s("ventas.cobro.monto") }
    static var cobroFecha: String { s("ventas.cobro.fecha") }
    static var cobroEntraEn: String { s("ventas.cobro.entraEn") }
    static func cobroExplicaIngreso(_ mes: String, _ monto: String) -> String {
        f("ventas.cobro.explicaIngreso %1$@ %2$@", mes, monto)
    }
    static func cobroExplicaDevolucion(_ cuenta: String, _ monto: String) -> String {
        f("ventas.cobro.explicaDevolucion %1$@ %2$@", cuenta, monto)
    }
    static var cobroApuntar: String { s("ventas.cobro.apuntar") }
    static var cobroError: String { s("ventas.cobro.error") }
    static func cobroMaximo(_ monto: String) -> String { f("ventas.cobro.maximo %@", monto) }

    // MARK: Aviso del día de la cuota

    static func avisoTitulo(_ titulo: String) -> String { f("ventas.aviso.titulo %@", titulo) }
    static func avisoCuerpo(numero: Int, de: Int, monto: String, persona: String?) -> String {
        if let persona, !persona.isEmpty {
            return f("ventas.aviso.cuerpoPersona %1$d %2$d %3$@ %4$@", numero, de, monto, persona)
        }
        return f("ventas.aviso.cuerpo %1$d %2$d %3$@", numero, de, monto)
    }

    // MARK: Planificados, Flujo de caja, ficha y Panel

    static var planificadosSeccion: String { s("ventas.planificados.seccion") }
    static func planificadosHero(_ monto: String) -> String { f("ventas.planificados.hero %@", monto) }
    static func flujoLinea(_ titulo: String) -> String { f("ventas.flujo.linea %@", titulo) }
    static var flujoTeDevuelven: String { s("ventas.flujo.teDevuelven") }
    static var fichaSeccion: String { s("ventas.ficha.seccion") }
    static func fichaDesglose(_ titulo: String) -> String { f("ventas.ficha.desglose %@", titulo) }
    static var panelTeDeben: String { s("ventas.panel.teDeben") }

    // MARK: Fechas

    /// «diciembre»: el mes de «Te pagan en …».
    static func mesNombre(_ date: Date) -> String { formato(date, "MMMM") }
    /// «15 dic»: el día de una cuota.
    static func dia(_ date: Date) -> String { formato(date, "dMMM") }
    /// «mar 2027»: el mes en que termina una venta.
    static func mes(_ date: Date) -> String { formato(date, "MMMy") }

    private static func formato(_ date: Date, _ plantilla: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.setLocalizedDateFormatFromTemplate(plantilla)
        return formatter.string(from: date)
    }
}
