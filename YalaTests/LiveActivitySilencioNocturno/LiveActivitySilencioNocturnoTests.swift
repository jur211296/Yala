//
//  LiveActivitySilencioNocturnoTests.swift
//  YalaTests
//
//  YAL-654 (caso borde H14 de la auditoría de Live Activities): de noche la tarjeta de Apple Pay no se abre, y la del correo
//  del banco la abría el servidor, que no conocía el silencio. Ahora la app le manda su horario de silencio y su huso con
//  el permiso de inicio, y dentro de esas horas el servidor no la abre y el aviso sale sin sonar. Aquí se fija lo que manda
//  la app: los nombres que lee el servidor (`parseSilencio` en `gateway/src/mail/liveactivityCorreo/guardado.ts`), que va lo
//  guardado en Ajustes y que cambiarlo vuelve a registrar. Lo del servidor, en `gateway/test/liveactivity-silencio-nocturno/`.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct LiveActivitySilencioNocturnoTests {

    private func cuerpo(silencio: Silencio24 = .deFabrica, huso: String = "America/Lima") throws -> [String: Any] {
        LiveActivities24Correo.cuerpoDeInicio(
            token: "aa11", sandbox: true, mascota: true, moneda: "PEN", resolution: try idiomaCorreoBanco("es"),
            localeNumeros: "es_PE", silencio: silencio, huso: huso)
    }

    @Test func elPermisoDeInicio_llevaElSilencioYElHuso_conLosNombresDelServidor() throws {
        let silencio = try #require(try cuerpo()["silencio"] as? [String: Any])
        #expect(silencio["encendido"] as? Bool == true)
        #expect(silencio["desde"] as? Int == 22 * 60)
        #expect(silencio["hasta"] as? Int == 7 * 60)
        #expect(silencio["huso"] as? String == "America/Lima")
        #expect(Set(silencio.keys) == ["encendido", "desde", "hasta", "huso"])
    }

    /// La plantilla no cambia: el silencio va al lado, y un servidor anterior lo ignora.
    @Test func laPlantilla_noLlevaElSilencio() throws {
        let plantilla = try #require(try cuerpo()["plantilla"] as? [String: Any])
        #expect(plantilla["silencio"] == nil)
    }

    @Test func conElSilencioApagado_loDiceYElServidorAbreComoHoy() throws {
        let apagado = Silencio24(encendido: false, desde: 22 * 60, hasta: 7 * 60)
        let silencio = try #require(try cuerpo(silencio: apagado)["silencio"] as? [String: Any])
        #expect(silencio["encendido"] as? Bool == false)
    }

    /// Por defecto va lo guardado en Ajustes (App Group) y el huso del iPhone.
    @Test func porDefecto_vaLoDeAjustesYElHusoDelIPhone() throws {
        let c = LiveActivities24Correo.cuerpoDeInicio(
            token: "aa11", sandbox: true, mascota: true, moneda: "PEN", resolution: try idiomaCorreoBanco("es"))
        let silencio = try #require(c["silencio"] as? [String: Any])
        let guardado = Ajustes24Almacen.leer().silencio
        #expect(silencio["encendido"] as? Bool == guardado.encendido)
        #expect(silencio["desde"] as? Int == guardado.desde)
        #expect(silencio["hasta"] as? Int == guardado.hasta)
        #expect(silencio["huso"] as? String == TimeZone.current.identifier)
    }

    /// Cambiar el silencio en Ajustes, o viajar a otro huso, vuelve a registrar en la siguiente vuelta a primer plano.
    @Test func cambiarElSilencioOElHuso_cambiaLaFirma() throws {
        func firma(_ s: Silencio24, _ huso: String = "America/Lima") throws -> String {
            try #require(LiveActivities24Correo.firma(try cuerpo(silencio: s, huso: huso)))
        }
        let base = try firma(.deFabrica)
        #expect(base == (try firma(.deFabrica)))
        #expect(base != (try firma(Silencio24(encendido: true, desde: 23 * 60, hasta: 7 * 60))))
        #expect(base != (try firma(Silencio24(encendido: false, desde: 22 * 60, hasta: 7 * 60))))
        #expect(base != (try firma(.deFabrica, "Europe/Madrid")))
    }

    /// El servidor usa la regla de `Silencio24.contiene` (22:00 sí, 7:00 no). Estos son los mismos bordes que fija
    /// `gateway/test/liveactivity-silencio-nocturno/silencio.test.ts`: si cambia uno, cambia el otro.
    @Test(arguments: [("21:59", false), ("22:00", true), ("00:00", true), ("06:59", true), ("07:00", false), ("15:00", false)])
    func losBordes_sonLosQueUsaElServidor(hora: String, dentro: Bool) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Lima"))
        let partes = hora.split(separator: ":").compactMap { Int($0) }
        let fecha = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: partes[0], minute: partes[1])))
        #expect(Silencio24.deFabrica.contiene(fecha, calendar: calendar) == dentro)
    }
}
