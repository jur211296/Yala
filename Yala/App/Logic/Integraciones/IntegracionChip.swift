//
//  IntegracionChip.swift
//  Yala
//
//  El chip de estado de cada fila de Integraciones (2.4, parte 1), decidido por una función pura a partir de los datos
//  reales de cada integración (`IntegracionesFoto`). La página no tiene interruptores: el chip es lo único que dice en
//  qué está cada una, y cada chip sale de un dato que existe en el teléfono o en el servidor.
//

import Foundation

nonisolated enum IntegracionChip: Equatable, Sendable {
    case sinConectar
    case apps(Int)
    case conectado
    case leyendoCorreos(Int)
    case enPausa
    case revisar
    case vuelveAConectar
    case necesitaTuCuenta
    case listo

    /// El tono del chip: decide su color de fondo, nunca el del texto (el texto va siempre legible).
    enum Tono: Sendable {
        case neutro, bien, pausa, aviso, error
    }

    var tono: Tono {
        switch self {
        case .sinConectar: .neutro
        case .apps, .conectado, .leyendoCorreos, .listo: .bien
        case .enPausa: .pausa
        case .revisar, .necesitaTuCuenta: .aviso
        case .vuelveAConectar: .error
        }
    }

    /// ¿La integración está puesta (aunque esté en pausa o con un aviso)? Decide qué enseña el detalle.
    var estaConectada: Bool {
        switch self {
        case .apps, .conectado, .leyendoCorreos, .enPausa, .revisar, .vuelveAConectar, .listo: true
        case .sinConectar, .necesitaTuCuenta: false
        }
    }
}

/// Lo que se sabe de cada integración en este momento. Se arma en `IntegracionesEstado` con lo que hay en el teléfono
/// (App Group, borradores, preferencias) y lo que contesta el servidor (dirección de correo, IA conectadas).
nonisolated struct IntegracionesFoto: Equatable, Sendable {

    /// Una app de Avisos de apps con su estado, el de `BankNoticeStatus`.
    struct AppAviso: Equatable, Sendable {
        let bank: BankNoticeBank
        let status: BankNoticeStatus
        /// Gastos e ingresos que esa app dejó en la Bandeja este mes (`BankNoticeActivity.Counts.read`).
        let leidosEsteMes: Int
    }

    /// Lo último que se sabe del correo: si el servidor ya contestó y, si contestó, cuándo llegó el último.
    enum UltimoCorreo: Equatable, Sendable {
        case sinRespuesta
        case nunca
        case el(Date)
    }

    var avisos: [AppAviso] = []

    var applePayConectado = false
    var applePayEnPausa = false

    /// Correos necesita los datos en la cuenta de Yala (la regla de la fila vieja, `BankEmailEntryLogic`).
    var correosTieneCuenta = false
    var correosPreparados = false
    var ultimoCorreo: UltimoCorreo = .sinRespuesta
    /// Correos leídos en 30 días: los borradores `emailAlert` que llegaron (aproximación del chip, ver el cierre).
    var correosLeidos = 0

    /// Las IA necesitan los datos en la cuenta de Yala (`ConectaTuIALogic.availability`).
    var iaTieneCuenta = false
    /// Las IA que el conector da por conectadas; `nil` si aún no contestó o no se pudo leer.
    var iaConectadas: Set<ConectaTuIALogic.Provider>?
    /// Las IA que este teléfono vio conectadas y que la persona no desconectó desde Yala (`IntegracionesIAVistas`).
    var iaVistas: Set<ConectaTuIALogic.Provider> = []
}

nonisolated enum IntegracionChipLogic {

    static func chip(_ kind: IntegracionKind, foto: IntegracionesFoto) -> IntegracionChip {
        switch kind {
        case .siri:
            return .listo
        case .avisos:
            return chipAvisos(foto.avisos)
        case .applePay:
            guard foto.applePayConectado else { return .sinConectar }
            return foto.applePayEnPausa ? .enPausa : .conectado
        case .correos:
            guard foto.correosTieneCuenta else { return .necesitaTuCuenta }
            guard foto.correosPreparados else { return .sinConectar }
            switch foto.ultimoCorreo {
            case .nunca: return .revisar
            case .sinRespuesta, .el: return foto.correosLeidos > 0 ? .leyendoCorreos(foto.correosLeidos) : .conectado
            }
        case .claude, .chatgpt, .grok:
            guard let ia = kind.ia else { return .sinConectar }
            guard foto.iaTieneCuenta else { return .necesitaTuCuenta }
            let vista = foto.iaVistas.contains(ia)
            // Sin respuesta del conector, lo último que se vio: no se dice «Sin conectar» por una red caída.
            guard let conectadas = foto.iaConectadas else { return vista ? .conectado : .sinConectar }
            if conectadas.contains(ia) { return .conectado }
            return vista ? .vuelveAConectar : .sinConectar
        }
    }

    /// Avisos de apps: ninguna app → «Sin conectar»; todas en pausa → «En pausa»; alguna que calla más de lo normal →
    /// «Revisar»; si no, cuántas apps leen.
    static func chipAvisos(_ apps: [IntegracionesFoto.AppAviso]) -> IntegracionChip {
        guard !apps.isEmpty else { return .sinConectar }
        if apps.allSatisfy({ $0.status == .paused }) { return .enPausa }
        if apps.contains(where: { if case .silent = $0.status { return true } else { return false } }) { return .revisar }
        return .apps(apps.count)
    }
}
