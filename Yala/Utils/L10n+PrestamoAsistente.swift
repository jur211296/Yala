//
//  L10n+PrestamoAsistente.swift
//  Yala
//
//  Textos del préstamo del banco dentro de «Nuevo pago planificado» (YAL-393): la tarjeta «Préstamo del banco» del
//  asistente con sus preguntas, y la fila «Es un préstamo» del formulario. En su propio fichero para no pisar `L10n.swift`
//  con otros lotes. Lo que ya decían los textos del préstamo de Cuotas 2.4 se reusa de `Cuotas24Text`.
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` en su fichero.
private func pba(_ key: String) -> String {
    let resolution = LanguageManager.resolved
    let sentinel = "__YALA_MISSING__"
    let variantValue = NSLocalizedString(key, bundle: resolution.bundle, value: sentinel, comment: "")
    if variantValue != sentinel { return variantValue }
    if let parent = resolution.parentBundle {
        let parentValue = NSLocalizedString(key, bundle: parent, value: sentinel, comment: "")
        if parentValue != sentinel { return parentValue }
    }
    let mainValue = NSLocalizedString(key, bundle: .main, value: sentinel, comment: "")
    if mainValue != sentinel { return mainValue }
    return key
}

private func pbaf(_ key: String, _ args: CVarArg...) -> String {
    String(format: pba(key), locale: LanguageManager.resolved.locale, arguments: args)
}

extension L10n {
    enum PrestamoAsistente {
        // MARK: Asistente

        /// La tarjeta del primer paso. No «Préstamo» a secas: choca con el chip «Préstamo» de Compartido.
        static var tipo: String { pba("prestamoAsistente.tipo") }
        static var nombrePropuesto: String { pba("prestamoAsistente.nombre.propuesto") }
        static var nombreHipotecario: String { pba("prestamoAsistente.nombre.hipotecario") }
        static var montoPregunta: String { pba("prestamoAsistente.monto.pregunta") }
        static var montoDetalle: String { pba("prestamoAsistente.monto.detalle") }
        static var tasaPregunta: String { pba("prestamoAsistente.tasa.pregunta") }
        static var tasaDetalle: String { pba("prestamoAsistente.tasa.detalle") }
        static var cuotasPregunta: String { pba("prestamoAsistente.cuotas.pregunta") }
        static var cuotasDetalle: String { pba("prestamoAsistente.cuotas.detalle") }
        static var diaPregunta: String { pba("prestamoAsistente.dia.pregunta") }
        static var diaDetalle: String { pba("prestamoAsistente.dia.detalle") }
        /// «Día de pago»: la fila del formulario, la del resumen y la etiqueta del selector.
        static var diaDePago: String { pba("prestamoAsistente.dia.campo") }
        static var primeraPregunta: String { pba("prestamoAsistente.primera.pregunta") }
        static var primeraDetalle: String { pba("prestamoAsistente.primera.detalle") }
        static var pagadasPregunta: String { pba("prestamoAsistente.pagadas.pregunta") }
        static var pagadasDetalle: String { pba("prestamoAsistente.pagadas.detalle") }
        static var cuotaBancoPregunta: String { pba("prestamoAsistente.cuotaBanco.pregunta") }
        static var cuotaBancoDetalle: String { pba("prestamoAsistente.cuotaBanco.detalle") }
        static func cuotaCalculada(_ monto: String) -> String { pbaf("prestamoAsistente.cuotaBanco.calculada %@", monto) }
        static var desembolsoPregunta: String { pba("prestamoAsistente.desembolso.pregunta") }
        static var desembolsoDetalle: String { pba("prestamoAsistente.desembolso.detalle") }
        static var desembolsoNo: String { pba("prestamoAsistente.desembolso.no") }
        static var desembolsoNoDetalle: String { pba("prestamoAsistente.desembolso.noDetalle") }
        static var desembolsoSi: String { pba("prestamoAsistente.desembolso.si") }
        static func desembolsoSiDetalle(_ cuenta: String) -> String { pbaf("prestamoAsistente.desembolso.siDetalle %@", cuenta) }
        static var desembolsoSinCuenta: String { pba("prestamoAsistente.desembolso.sinCuenta") }
        static var desembolsoFecha: String { pba("prestamoAsistente.desembolso.fecha") }
        /// La nota del ingreso que se registra: «Desembolso · Préstamo personal».
        static func desembolsoNota(_ nombre: String) -> String { pbaf("prestamoAsistente.desembolso.nota %@", nombre) }

        // MARK: Resumen

        static var resumenCuota: String { pba("prestamoAsistente.resumen.cuota") }
        static var resumenDesembolso: String { pba("prestamoAsistente.resumen.desembolso") }
        static var resumenNoSeRegistra: String { pba("prestamoAsistente.resumen.noSeRegistra") }
        static func resumenIngreso(_ fecha: String) -> String { pbaf("prestamoAsistente.resumen.ingreso %@", fecha) }
        static var resumenCuotaCalculada: String { pba("prestamoAsistente.resumen.laCalculada") }
        static var resumenVacio: String { pba("prestamoAsistente.resumen.vacio") }

        // MARK: Formulario

        static var esPrestamo: String { pba("prestamoAsistente.formulario.toggle") }
        static var esPrestamoDetalle: String { pba("prestamoAsistente.formulario.toggleDetalle") }
        static var desembolsoComoIngreso: String { pba("prestamoAsistente.formulario.desembolso") }
        static var quitarTitulo: String { pba("prestamoAsistente.formulario.quitar.titulo") }
        static func quitarMensaje(_ cuota: String) -> String { pbaf("prestamoAsistente.formulario.quitar.mensaje %@", cuota) }
        static var quitarConfirmar: String { pba("prestamoAsistente.formulario.quitar.confirmar") }
    }
}
