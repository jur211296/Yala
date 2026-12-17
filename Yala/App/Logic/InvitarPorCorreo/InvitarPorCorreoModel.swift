//
//  InvitarPorCorreoModel.swift
//  Yala
//
//  Lo que hay a medias en «Invitar por correo» y su envío. Lo crea y lo guarda Miembros, no la hoja: si iOS rehace el
//  contenido de la hoja, lo escrito sigue.
//

import Foundation

@MainActor
@Observable
final class InvitarPorCorreoModel: Identifiable {
    typealias Enviar = @MainActor (_ grupo: String, _ correos: [String]) async throws -> InvitarPorCorreoResultado

    let grupo: String
    let cuenta: String
    var texto = ""
    private(set) var correos: [String] = []
    private(set) var aviso: String?
    private(set) var enviando = false

    private let enviar: Enviar
    private let defaults: UserDefaults

    init(grupo: String, cuenta: String, defaults: UserDefaults = .standard, enviar: @escaping Enviar = InvitarPorCorreo.enviar) {
        self.grupo = grupo
        self.cuenta = cuenta
        self.defaults = defaults
        self.enviar = enviar
    }

    var hayAlgoQueEnviar: Bool { !correos.isEmpty || !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Pasa lo escrito a la lista. `false` si algo se quedó en el campo.
    @discardableResult
    func anadirLoEscrito() -> Bool {
        let resultado = InvitarPorCorreoLogic.anadir(texto, a: correos)
        correos = resultado.correos
        texto = resultado.resto
        aviso = resultado.problema?.mensaje
        return resultado.resto.isEmpty
    }

    func quitar(_ correo: String) {
        correos.removeAll { $0 == correo }
        aviso = nil
    }

    /// El aviso ya se enseñó en otro sitio (la alerta de «Reenviar»).
    func avisoVisto() { aviso = nil }

    func alEscribir() {
        // Una coma o un espacio terminan el correo, como en Mail.
        if let ultimo = texto.last, ",; \n".contains(ultimo), InvitarPorCorreoLogic.normalizar(String(texto.dropLast())) != nil {
            anadirLoEscrito()
        } else if !texto.isEmpty {
            aviso = nil
        }
    }

    /// Manda la lista. `true` si salieron todos; si no, en la lista quedan los que faltan y el aviso dice qué hacer.
    func enviarLista() async -> Bool {
        guard !enviando, anadirLoEscrito(), !correos.isEmpty else { return false }
        return await mandar(correos)
    }

    /// «Reenviar» de una fila de Miembros.
    func reenviar(_ correo: String) async -> Bool {
        guard !enviando else { return false }
        return await mandar([correo])
    }

    private func mandar(_ lista: [String]) async -> Bool {
        enviando = true
        aviso = nil
        defer { enviando = false }
        do {
            let resultado = try await enviar(grupo, lista)
            if !resultado.sent.isEmpty {
                InvitacionesPorCorreoStore.apuntar(resultado.sent, cuenta: cuenta, grupo: grupo, defaults)
            }
            correos.removeAll { resultado.sent.contains($0) }
            guard resultado.failed.isEmpty else {
                aviso = L10n.InvitarPorCorreo.algunosNo(resultado.failed.joined(separator: ", "))
                return false
            }
            return true
        } catch {
            #if DEBUG
            print("InvitarPorCorreoModel: Error: \(error)")
            #endif
            aviso = InvitarPorCorreoLogic.fallo(de: error, attestUnavailable: GroupsAttestStreakStore.isTerminal()).mensaje
            return false
        }
    }
}

/// El interruptor y el envío de verdad.
@MainActor
enum InvitarPorCorreo {
    /// Lo decide el gateway (`/config` → `groups.inviteByEmail`), fail-closed: sin config bajada, no se enseña la entrada.
    static var encendido: Bool {
        #if DEBUG
        if UITestHooks.inviteByEmailFake { return true }
        if UITestHooks.isActive || SwiftDataConfiguration.isRunningTests { return false }
        #endif
        return CloudRemoteConfigStore.readSnapshot()?.inviteByEmail == true
    }

    static func enviar(_ grupo: String, _ correos: [String]) async throws -> InvitarPorCorreoResultado {
        #if DEBUG
        if UITestHooks.inviteByEmailFake {
            // Sin red: «tope…@» es el envío 21 del día.
            if correos.contains(where: { $0.hasPrefix("tope") }) { throw InvitarPorCorreoError.limite(quedan: 0) }
            return InvitarPorCorreoResultado(sent: correos, failed: [])
        }
        #endif
        return try await InvitarPorCorreoClient(attestProvider: AttestSessionProvider.live)
            .enviar(groupID: grupo, correos: correos, idioma: LanguageManager.resolved.locale.identifier(.bcp47))
    }
}
