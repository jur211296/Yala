//
//  ClasificadorAvisos24.swift
//  Yala
//
//  Qué tipo de aviso es uno que llega a `NotificationService.sendNotification` sin decirlo. Los emisores de dentro del
//  lote lo dicen (`tipo:`); los de fuera (presupuesto, presupuesto de grupo, deuda, captura de Apple Pay y Siri, error del
//  atajo, tarjeta) se reconocen por lo que ya llevan: identificador, enlace, `userInfo` y, solo para distinguir el 100 %
//  del presupuesto y la deuda de grupo, el texto contra su formato localizado.
//

import Foundation

/// Los formatos con los que se reconoce un aviso por su texto. Se arman con `L10n` en la app; en las pruebas, a mano.
nonisolated struct FormatosAvisos24: Sendable {
    /// `budgets.alerts.message.100` del idioma de la app.
    var presupuesto100: String
    /// Los cuatro cuerpos del presupuesto de grupo (`groups.budget.alertBody50…100`).
    var presupuestoDeGrupo: [String]
    /// `notifications.group.settlementReminder` (con importe y a quién).
    var deuda: String
    /// El de varias deudas.
    var deudaVarias: String
}

nonisolated enum ClasificadorAvisos24 {

    /// Lo que se mira de un aviso.
    nonisolated struct Entrada: Sendable {
        var identificador: String?
        var enlace: String?
        var tipoUserInfo: String?
        var kindUserInfo: String?
        var pendiente: String?
        var cuerpo: String
    }

    static let prefijoTarjeta = "creditCardReminder_"
    static let prefijoResumenPagos = "spDailySummary_"
    static let identificadorPruebaPro = "proTrialChargeReminder"

    static func clasificar(_ e: Entrada, formatos: FormatosAvisos24, identificadorPrueba: String = identificadorPruebaPro)
        -> TipoAviso24
    {
        if let raw = e.tipoUserInfo, let tipo = TipoAviso24(rawValue: raw) { return tipo }
        if e.kindUserInfo == NotificacionesQueSeLimpian.tipoErrorAtajo { return .errorAtajo }
        if e.pendiente != nil { return .captura }
        let id = e.identificador ?? ""
        if id.hasPrefix("draft-applepay:") || id.hasPrefix("draft-siri:") { return .captura }
        if id == identificadorPrueba { return .pruebaPro }
        if id.hasPrefix(prefijoTarjeta) { return .tarjeta }
        if id.hasPrefix(prefijoResumenPagos) { return .resumenPagos }
        guard let enlace = e.enlace else { return .otro }
        if enlace == "activate-full" { return .otro }
        if enlace.hasPrefix("budgets/") {
            return coincide(e.cuerpo, formato: formatos.presupuesto100) ? .presupuestoSuperado : .presupuestoParcial
        }
        if enlace.hasPrefix("accounts/") || enlace == "accounts" { return .tarjeta }
        if enlace.hasPrefix("statistics") { return .informe }
        if enlace.hasPrefix("groups/") {
            if formatos.presupuestoDeGrupo.contains(e.cuerpo) { return .grupoPresupuesto }
            if e.cuerpo == formatos.deudaVarias || coincide(e.cuerpo, formato: formatos.deuda) { return .deuda }
            return .grupoActividad
        }
        if enlace == "inbox" || enlace.hasPrefix("inbox/") { return .captura }
        return .otro
    }

    /// ¿El texto sale de este formato? `%@`, `%1$@`, `%d`… valen cualquier cosa; `%%` es un «%».
    static func coincide(_ texto: String, formato: String) -> Bool {
        guard !formato.isEmpty else { return false }
        var patron = "^"
        var i = formato.startIndex
        while i < formato.endIndex {
            let c = formato[i]
            if c == "%" {
                let resto = formato[formato.index(after: i)...]
                if resto.hasPrefix("%") {
                    patron += "%"
                    i = formato.index(i, offsetBy: 2)
                    continue
                }
                // %[n$][l]{@,d,i,f,s,u}
                var j = formato.index(after: i)
                while j < formato.endIndex, "0123456789$.l".contains(formato[j]) { j = formato.index(after: j) }
                if j < formato.endIndex { j = formato.index(after: j) }
                patron += "(.+?)"
                i = j
                continue
            }
            patron += NSRegularExpression.escapedPattern(for: String(c))
            i = formato.index(after: i)
        }
        patron += "$"
        return texto.range(of: patron, options: .regularExpression) != nil
    }
}
