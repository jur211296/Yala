//
//  InvitarPorCorreoLogic.swift
//  Yala
//
//  Invitar por correo a un grupo (YAL-40, opción B): qué es un correo válido, cómo se enseña uno ya invitado y qué texto
//  ve la persona cuando el envío no sale. Las reglas del correo son las del servidor
//  (`gateway/src/groups/invitarPorCorreo/correos.ts`).
//

import Foundation

nonisolated enum InvitarPorCorreoLogic {

    /// Los de un día entero: el servidor no acepta más en un envío.
    static let maximoPorEnvio = 20

    /// El correo en minúsculas y sin espacios, o `nil` si no tiene forma de correo.
    static func normalizar(_ texto: String) -> String? {
        let correo = texto.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard correo.utf8.count <= 254 else { return nil }
        let patron = #"^[a-z0-9.!#$%&'*+/=?^_`{|}~-]{1,64}@([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$"#
        guard correo.range(of: patron, options: .regularExpression) != nil else { return nil }
        let local = correo.prefix { $0 != "@" }
        guard !local.hasPrefix("."), !local.hasSuffix("."), !local.contains("..") else { return nil }
        return correo
    }

    enum Problema: Equatable {
        case invalido
        case repetido
        case demasiados
    }

    struct Anadido: Equatable {
        var correos: [String]
        /// Lo que se queda en el campo para que la persona lo corrija.
        var resto: String
        var problema: Problema?
    }

    /// Pasa lo escrito a la lista. Admite varios de golpe, pegados con comas, punto y coma o espacios; lo que no vale se
    /// queda en el campo.
    static func anadir(_ texto: String, a correos: [String]) -> Anadido {
        let piezas = texto.components(separatedBy: CharacterSet(charactersIn: ",;").union(.whitespacesAndNewlines))
            .filter { !$0.isEmpty }
        var out = Anadido(correos: correos, resto: "", problema: nil)
        var pendientes: [String] = []
        for pieza in piezas {
            guard let correo = normalizar(pieza) else {
                pendientes.append(pieza)
                out.problema = .invalido
                continue
            }
            if out.correos.contains(correo) {
                out.problema = out.problema ?? .repetido
            } else if out.correos.count >= maximoPorEnvio {
                pendientes.append(pieza)
                out.problema = out.problema ?? .demasiados
            } else {
                out.correos.append(correo)
            }
        }
        out.resto = pendientes.joined(separator: " ")
        return out
    }

    /// «ana.lopez@gmail.com» → «a…@gmail.com»: se reconoce a quién invitaste sin dejar la dirección a la vista.
    static func enmascarar(_ correo: String) -> String {
        guard let arroba = correo.lastIndex(of: "@"), arroba > correo.startIndex else { return "…" }
        return "\(correo.prefix(1))…\(correo[arroba...])"
    }

    /// Por qué no salió el envío.
    enum Fallo: Equatable {
        case sinConexion
        /// Tope diario. `quedan`: los que aún caben hoy.
        case limite(quedan: Int)
        case sinPermiso
        case noDisponible
        case sesion
        case telefonoSinVerificar
    }

    static func fallo(de error: Error, attestUnavailable: Bool) -> Fallo {
        if let propio = error as? InvitarPorCorreoError {
            switch propio {
            case .sinConexion: return .sinConexion
            case .limite(let quedan): return .limite(quedan: quedan)
            case .sinPermiso: return .sinPermiso
            case .noDisponible: return .noDisponible
            }
        }
        switch GroupActionErrorLogic.classifyInviteFailure(error, attestUnavailable: attestUnavailable) {
        case .sessionExpired: return .sesion
        case .deviceCannotSyncGroups: return .telefonoSinVerificar
        case .noConnection: return .sinConexion
        case .unavailable: return .noDisponible
        }
    }
}

extension InvitarPorCorreoLogic.Fallo {
    var mensaje: String {
        switch self {
        case .sinConexion: return L10n.InvitarPorCorreo.sinRed
        case .limite(let quedan): return quedan > 0 ? L10n.InvitarPorCorreo.quedan(quedan) : L10n.InvitarPorCorreo.limite
        case .sinPermiso: return L10n.InvitarPorCorreo.sinPermiso
        case .noDisponible: return L10n.InvitarPorCorreo.fallo
        case .sesion: return L10n.Groups.Errors.sessionExpired
        case .telefonoSinVerificar: return L10n.Groups.Errors.attestUnavailable
        }
    }
}

extension InvitarPorCorreoLogic.Problema {
    var mensaje: String {
        switch self {
        case .invalido: return L10n.InvitarPorCorreo.invalido
        case .repetido: return L10n.InvitarPorCorreo.repetido
        case .demasiados: return L10n.InvitarPorCorreo.demasiados(InvitarPorCorreoLogic.maximoPorEnvio)
        }
    }
}
