//
//  InvitacionesPorCorreoStore.swift
//  Yala
//
//  A quién invitaste por correo, para enseñarlo en Miembros. Vive solo en este teléfono, por cuenta y grupo, y caduca con
//  el enlace (7 días). El servidor no guarda direcciones.
//

import Foundation

nonisolated struct InvitacionPorCorreo: Codable, Equatable, Identifiable {
    let cuenta: String
    let grupo: String
    let correo: String
    let enviada: Date
    var id: String { correo }
}

nonisolated enum InvitacionesPorCorreoStore {
    static let key = "groups.invitacionesPorCorreo"
    /// La vigencia del enlace (`GroupBackendInviteService`).
    static let vigencia: TimeInterval = 7 * 24 * 3600

    static func vigentes(cuenta: String, grupo: String, now: Date = .now, _ defaults: UserDefaults = .standard) -> [InvitacionPorCorreo] {
        todas(now: now, defaults).filter { $0.cuenta == cuenta && $0.grupo == grupo }.sorted { $0.enviada > $1.enviada }
    }

    /// Apunta los que salieron. Reenviar cambia la fecha, no añade otra fila.
    static func apuntar(_ correos: [String], cuenta: String, grupo: String, now: Date = .now, _ defaults: UserDefaults = .standard) {
        var lista = todas(now: now, defaults).filter { !($0.cuenta == cuenta && $0.grupo == grupo && correos.contains($0.correo)) }
        lista += correos.map { InvitacionPorCorreo(cuenta: cuenta, grupo: grupo, correo: $0, enviada: now) }
        do {
            defaults.set(try JSONEncoder().encode(lista), forKey: key)
        } catch {
            #if DEBUG
            print("InvitacionesPorCorreoStore: Error: \(error)")
            #endif
        }
    }

    static func borrarTodas(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }

    private static func todas(now: Date, _ defaults: UserDefaults) -> [InvitacionPorCorreo] {
        guard let data = defaults.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([InvitacionPorCorreo].self, from: data)
                .filter { now.timeIntervalSince($0.enviada) < vigencia }
        } catch {
            #if DEBUG
            print("InvitacionesPorCorreoStore: Error: \(error)")
            #endif
            return []
        }
    }
}
