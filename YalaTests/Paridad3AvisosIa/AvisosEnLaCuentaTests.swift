//
//  AvisosEnLaCuentaTests.swift
//  YalaTests
//
//  Los ajustes de avisos viajan en la cuenta (YAL-884: AJU-12 y AJU-13). La otra mitad, lo que la web lee y guarda, está en
//  `webapp/test/paridad3-avisos-ia/`.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Los avisos en la cuenta · lo que viaja")
struct AvisosQueViajanTests {

    @Test("Cada interruptor viaja con la clave que ya usaba el teléfono; la web lee esas mismas")
    func claves() {
        #expect(PrefSyncKey.avisosGeneral.rawValue == Ajustes24Almacen.claveGeneral)
        #expect(PrefSyncKey.avisosSilencio.rawValue == Ajustes24Almacen.claveSilencioEncendido)
        #expect(PrefSyncKey.avisosGastosPorRevisar.rawValue == Ajustes24Almacen.claveGastosPorRevisar)
        #expect(PrefSyncKey.avisosTarjeta.rawValue == Ajustes24Almacen.claveTarjeta)
        #expect(PrefSyncKey.avisosPrestamos.rawValue == Ajustes24Almacen.clavePrestamos)
        #expect(PrefSyncKey.avisosInteligentes.rawValue == AvisosInteligentesAjuste.clave)
        #expect(PrefSyncKey.avisosSilencioHoras.rawValue == "avisos24.silencio.horas")
        #expect(AvisosEnLaCuenta.claves.allSatisfy { $0.signal == .notices })
        #expect(Set(AvisosEnLaCuenta.claves) == Set(PrefSyncKey.allCases.filter { $0.rawValue.hasPrefix("avisos24.") }))
    }

    @Test("Las horas van en minutos del día; lo que no son dos horas no se entiende",
          arguments: ["", "1320", "1320-", "-420", "1440-0", "0--1", "22:00-7:00", "1-2-3"])
    func horasQueNoValen(texto: String) {
        #expect(AvisosEnLaCuenta.horas(texto) == nil)
    }

    @Test("De 22:00 a 7:00 es «1320-420», y medianoche es 0")
    func horas() throws {
        #expect(AvisosEnLaCuenta.texto(.deFabrica) == "1320-420")
        let leidas = try #require(AvisosEnLaCuenta.horas("0-1439"))
        #expect(leidas == (0, 1439))
    }
}

@MainActor
@Suite("Los avisos en la cuenta · subir lo que solo estaba en el teléfono")
struct AvisosSubirUnaVezTests {

    private let defaults = makeIsolatedDefaults(prefix: "avisos.std")
    private let grupo = makeIsolatedDefaults(prefix: "avisos.grupo")

    private func subir(canPublish: Bool = true) -> [String: PrefValue] {
        var salen: [String: PrefValue] = [:]
        AvisosEnLaCuenta.subirUnaVez(defaults: defaults, grupo: grupo, canPublish: canPublish) { salen[$0.rawValue] = $1 }
        return salen
    }

    @Test("Sube lo que se cambió, una sola vez; lo que nadie tocó no viaja")
    func unaVez() {
        Ajustes24Almacen.guardar(.tarjeta, false, grupo)
        Ajustes24Almacen.guardarSilencio(.init(encendido: true, desde: 1380, hasta: 360), grupo)
        #expect(subir() == [
            "avisos24.tarjeta": .bool(false), "avisos24.silencio.encendido": .bool(true), "avisos24.silencio.horas": .string("1380-360"),
        ])
        #expect(subir().isEmpty)
    }

    @Test("Sin sesión no se pierde: lo intenta en el siguiente arranque")
    func sinSesion() {
        Ajustes24Almacen.guardarGeneral(false, grupo)
        #expect(subir(canPublish: false).isEmpty)
        #expect(subir() == ["avisos24.general": .bool(false)])
    }

    @Test("Lo que llegó de la web no se pisa con lo de antes, y lo demás sube igual")
    func loQueLlegoManda() {
        Ajustes24Almacen.guardarGeneral(false, grupo)
        Ajustes24Almacen.guardar(.prestamos, false, grupo)
        defaults.set(true, forKey: PrefSyncKey.avisosGeneral.rawValue)
        #expect(AvisosEnLaCuenta.adoptar(.avisosGeneral, defaults: defaults, grupo: grupo))
        #expect(subir() == ["avisos24.prestamos": .bool(false)])
        #expect(Ajustes24Almacen.leer(grupo).general)
    }
}

@MainActor
@Suite("Los avisos en la cuenta · lo que llega de la web")
struct AvisosQueLleganTests {

    private let defaults = makeIsolatedDefaults(prefix: "avisos.llega.std")
    private let grupo = makeIsolatedDefaults(prefix: "avisos.llega.grupo")

    private func llega(_ clave: PrefSyncKey, _ valor: Any) -> Bool {
        defaults.set(valor, forKey: clave.rawValue)
        return AvisosEnLaCuenta.adoptar(clave, defaults: defaults, grupo: grupo)
    }

    @Test("Apagar el silencio y cambiar sus horas en la web vale para el siguiente aviso de este teléfono")
    func silencio() {
        #expect(llega(.avisosSilencioHoras, "0-360"))
        #expect(Ajustes24Almacen.leer(grupo).silencio == Silencio24(encendido: true, desde: 0, hasta: 360))
        #expect(llega(.avisosSilencio, false))
        #expect(!Ajustes24Almacen.leer(grupo).silencio.encendido)
    }

    @Test("Cada interruptor cambia el suyo y ninguno más")
    func interruptores() {
        #expect(llega(.avisosGastosPorRevisar, false))
        #expect(llega(.avisosInteligentes, true))
        let leidos = Ajustes24Almacen.leer(grupo)
        #expect(!leidos.estaEncendido(.gastosPorRevisar))
        #expect(leidos.estaEncendido(.tarjeta) && leidos.estaEncendido(.prestamos) && leidos.general)
        #expect(AvisosInteligentesAjuste.encendidos(grupo))
    }

    @Test("Lo mismo que ya había no vuelve a programar nada, y unas horas rotas no cambian el silencio")
    func sinCambios() {
        #expect(!llega(.avisosGeneral, true))
        #expect(!llega(.avisosSilencioHoras, "1320-420"))
        #expect(!llega(.avisosSilencioHoras, "mañana"))
        #expect(Ajustes24Almacen.leer(grupo).silencio == .deFabrica)
    }

    @Test("Al vaciar los datos vuelven los de fábrica, y la marca de este teléfono se queda")
    func vaciar() {
        _ = llega(.avisosGeneral, false)
        _ = llega(.avisosSilencioHoras, "0-1")
        grupo.set(true, forKey: Ajustes24Almacen.claveMigrado)
        AvisosEnLaCuenta.borrarDelGrupo(grupo)
        #expect(Ajustes24Almacen.leer(grupo) == {
            var fabrica = Ajustes24()
            for i in [Interruptor24.gastosPorRevisar, .tarjeta, .prestamos] { fabrica.interruptores[i] = true }
            return fabrica
        }())
        #expect(grupo.bool(forKey: Ajustes24Almacen.claveMigrado))
    }

    @Test("Cerrar sesión, empezar de cero y entrar por un grupo vacían también el App Group", arguments: [
        "Yala/Utils/DataWipeService.swift", "Yala/Services/Groups/GroupsOnlySignUpPreferenceReset.swift",
    ])
    func quienCambiaDePersonaLoVacia(_ ruta: String) throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        #expect(codigo.contains("AvisosEnLaCuenta.borrarDelGrupo("))
    }
}
