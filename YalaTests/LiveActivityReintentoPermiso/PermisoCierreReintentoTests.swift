//
//  PermisoCierreReintentoTests.swift
//  YalaTests
//
//  El permiso de cierre de la tarjeta del correo del banco (YAL-634): si el envío falla queda guardado, aunque Yala se
//  cierre, y se reintenta; lo que salió bien no se repite; lo caducado o de una tarjeta que ya no está se descarta.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite(.serialized)
struct PermisoCierreReintentoTests {

    private let ahora = Date(timeIntervalSinceReferenceDate: 818_000_000)
    private let token = "aabbccdd"

    /// Un borrador por caso: el conjunto de envíos en curso es del proceso.
    private func idNuevo() -> String { UUID().uuidString.lowercased() }

    private func defaults() throws -> UserDefaults {
        try #require(testDefaults(suiteName: "PermisoCierreReintentoTests.\(UUID().uuidString)"))
    }

    /// Un servidor de mentira que cuenta lo que recibe y contesta lo que se le diga.
    @MainActor
    private final class Servidor {
        var respuesta: Bool?
        var recibidos: [(id: String, token: String, sandbox: Bool)] = []
        /// Suelta el hilo a mitad del envío, para que otro reintento pueda entrar mientras tanto.
        var cedeAlRecibir = false
        init(respuesta: Bool?) { self.respuesta = respuesta }
        func enviar(_ id: String, _ token: String, _ sandbox: Bool) async -> Bool? {
            recibidos.append((id, token, sandbox))
            if cedeAlRecibir { for _ in 0..<5 { await Task.yield() } }
            return respuesta
        }
    }

    private func mandar(_ id: String, token: String, _ d: UserDefaults, _ s: Servidor, ahora: Date? = nil,
                        viva: Bool = true) async {
        await LiveActivities24Correo.mandarPermisoCierre(
            mailDraftID: id, token: token, sandbox: true, defaults: d, ahora: ahora ?? self.ahora, puedeEnviar: true,
            viva: { _ in viva }, enviar: s.enviar)
    }

    private func reintentar(_ d: UserDefaults, _ s: Servidor, ahora: Date? = nil, viva: Bool = true,
                            puedeEnviar: Bool = true) async {
        await LiveActivities24Correo.reintentarPermisosCierre(
            defaults: d, ahora: ahora ?? self.ahora, puedeEnviar: puedeEnviar, viva: { _ in viva }, enviar: s.enviar)
    }

    @Test func siElEnvioFalla_quedaGuardado() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: nil)
        await mandar(id, token: token, d, servidor)
        #expect(servidor.recibidos.count == 1)
        let pendientes = PermisosCierreCorreo.pendientes(en: d, ahora: ahora)
        #expect(pendientes == [.init(mailDraftID: id, token: token, sandbox: true, guardadoEn: ahora)])
    }

    @Test func siElServidorContestaQueNo_tambienQuedaGuardado() async throws {
        let d = try defaults(), id = idNuevo()
        await mandar(id, token: token, d, Servidor(respuesta: false))
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora).map(\.mailDraftID) == [id])
    }

    @Test func loGuardadoSobreviveAUnRelanzamiento() async throws {
        let nombre = "PermisoCierreReintentoTests.\(UUID().uuidString)"
        let id = idNuevo()
        await mandar(id, token: token, try #require(testDefaults(suiteName: nombre)), Servidor(respuesta: nil))
        // Otra instancia sobre el mismo dominio: lo que vería Yala al volver a abrirse.
        let reabierto = try #require(testDefaults(suiteName: nombre))
        #expect(PermisosCierreCorreo.pendientes(en: reabierto, ahora: ahora).map(\.token) == [token])
    }

    @Test func elReintentoConExito_loQuitaYNoLoRepite() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: nil)
        await mandar(id, token: token, d, servidor)
        servidor.respuesta = true
        await reintentar(d, servidor, ahora: ahora + 60)
        #expect(servidor.recibidos.count == 2)
        #expect(servidor.recibidos.last?.token == token)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora + 60).isEmpty)
        await reintentar(d, servidor, ahora: ahora + 120)
        #expect(servidor.recibidos.count == 2, "Lo enviado no se vuelve a mandar.")
    }

    @Test func elEnvioCorrecto_noDejaNadaPendiente() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: true)
        await mandar(id, token: token, d, servidor)
        #expect(servidor.recibidos.count == 1)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora).isEmpty)
    }

    @Test func elMismoTokenYaEnviado_noSeReenvia() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: true)
        await mandar(id, token: token, d, servidor)
        // iOS vuelve a dar el mismo token al relanzar Yala.
        await mandar(id, token: token, d, servidor, ahora: ahora + 30)
        #expect(servidor.recibidos.count == 1)
        // Uno nuevo, en cambio, sí sale.
        await mandar(id, token: "eeff0011", d, servidor, ahora: ahora + 60)
        #expect(servidor.recibidos.map(\.token) == [token, "eeff0011"])
    }

    @Test func pasadas24Horas_seDescarta() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: nil)
        await mandar(id, token: token, d, servidor)
        servidor.respuesta = true
        let despues = ahora + PermisosCierreCorreo.caducidad + 1
        await reintentar(d, servidor, ahora: despues)
        #expect(servidor.recibidos.count == 1, "Lo caducado no se manda.")
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora).isEmpty, "Y sale también del almacén.")
    }

    @Test func conLaTarjetaTerminada_seDescartaSinMandar() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: nil)
        await mandar(id, token: token, d, servidor)
        servidor.respuesta = true
        await reintentar(d, servidor, ahora: ahora + 60, viva: false)
        #expect(servidor.recibidos.count == 1)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora + 60).isEmpty)
    }

    @Test func sinPermisoParaHablarConElServidor_seGuardaYNoSeManda() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: true)
        await LiveActivities24Correo.mandarPermisoCierre(
            mailDraftID: id, token: token, sandbox: false, defaults: d, ahora: ahora, puedeEnviar: false,
            viva: { _ in true }, enviar: servidor.enviar)
        #expect(servidor.recibidos.isEmpty)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora).map(\.mailDraftID) == [id])
        await reintentar(d, servidor, ahora: ahora + 60)
        #expect(servidor.recibidos.map(\.sandbox) == [false])
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora + 60).isEmpty)
    }

    @Test func unTokenNuevo_reemplazaAlPendiente() async throws {
        let d = try defaults(), id = idNuevo()
        let servidor = Servidor(respuesta: nil)
        await mandar(id, token: token, d, servidor)
        await mandar(id, token: "eeff0011", d, servidor, ahora: ahora + 10)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora + 10).map(\.token) == ["eeff0011"])
    }

    @Test func quitar_noBorraUnTokenMasNuevo() throws {
        let d = try defaults(), id = idNuevo()
        PermisosCierreCorreo.guardar(id, token: "nuevo", sandbox: true, en: d, ahora: ahora)
        PermisosCierreCorreo.quitar(id, siEs: "viejo", en: d)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora).map(\.token) == ["nuevo"])
    }

    @Test func dosReintentosALaVez_mandanUnaSolaVez() async throws {
        let d = try defaults(), id = idNuevo()
        PermisosCierreCorreo.guardar(id, token: token, sandbox: true, en: d, ahora: ahora)
        let servidor = Servidor(respuesta: true)
        servidor.cedeAlRecibir = true
        let ahora = self.ahora
        let a = Task { @MainActor in
            await LiveActivities24Correo.reintentarPermisosCierre(
                defaults: d, ahora: ahora, puedeEnviar: true, viva: { _ in true }, enviar: servidor.enviar)
        }
        let b = Task { @MainActor in
            await LiveActivities24Correo.reintentarPermisosCierre(
                defaults: d, ahora: ahora, puedeEnviar: true, viva: { _ in true }, enviar: servidor.enviar)
        }
        await a.value
        await b.value
        #expect(servidor.recibidos.count == 1)
    }

    @Test func borrarTodo_dejaElAlmacenVacio() throws {
        let d = try defaults(), id = idNuevo()
        PermisosCierreCorreo.guardar(id, token: token, sandbox: true, en: d, ahora: ahora)
        PermisosCierreCorreo.marcarEnviado(id, token: token, en: d, ahora: ahora)
        PermisosCierreCorreo.borrarTodo(en: d)
        #expect(PermisosCierreCorreo.pendientes(en: d, ahora: ahora).isEmpty)
        #expect(!PermisosCierreCorreo.yaEnviado(id, token: token, en: d, ahora: ahora))
    }

    /// Lo guardado no lleva el token en claro entre lo enviado: solo su resumen.
    @Test func loEnviado_noGuardaElTokenEnClaro() async throws {
        let d = try defaults(), id = idNuevo()
        await mandar(id, token: token, d, Servidor(respuesta: true))
        let enviados = try #require(d.dictionary(forKey: PermisosCierreCorreo.claveEnviados))
        #expect(!String(describing: enviados).contains(token))
    }
}
