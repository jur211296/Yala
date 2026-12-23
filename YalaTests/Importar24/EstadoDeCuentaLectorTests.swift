//
//  EstadoDeCuentaLectorTests.swift
//  YalaTests
//
//  La lectura de un estado de cuenta en PDF, página a página (Tutoriales y guías 2.4, parte 2), con un PDF INVENTADO de
//  tres páginas y lecturas falsas: abrir, la contraseña, la página que falla y se vuelve a leer sola, el cupo que se
//  acaba a mitad y la moneda que las páginas de detalle heredan del resumen.
//

import Foundation
import Testing
import UIKit

@testable import Yala

@MainActor
struct EstadoDeCuentaLectorTests {

    /// Cuenta qué páginas se pidieron.
    final class Registro {
        var pedidas: [Int] = []
    }

    private func lector(
        _ perfil: Importar24SemillaUITest.Perfil, registro: Registro = Registro(),
        fallaHasta intentos: Int = .max, conectado: Bool = true
    ) -> EstadoDeCuentaLector {
        var fallos = 0
        return EstadoDeCuentaLector(leer: { _, numero in
            registro.pedidas.append(numero)
            if perfil == .parcial, numero == 3 {
                fallos += 1
                if fallos <= intentos { throw VisionError.invalidResponse }
                return try Importar24SemillaUITest.respuesta(pagina: 3, perfil: .completa)
            }
            return try Importar24SemillaUITest.respuesta(pagina: numero, perfil: perfil)
        }, isConnected: { conectado })
    }

    // MARK: - Abrir

    @Test func abre_lasTresPaginas() {
        let lector = lector(.completa)
        #expect(lector.abrir(Importar24SemillaUITest.pdf(conClave: false)) == .abierto(paginas: 3, fuera: 0))
        #expect(lector.paginas.map(\.numero) == [1, 2, 3])
    }

    @Test func conClave_laPide_yConLaBuenaAbre() {
        let lector = lector(.completa)
        let pdf = Importar24SemillaUITest.pdf(conClave: true)
        #expect(lector.abrir(pdf) == .pideClave(claveIncorrecta: false))
        #expect(lector.abrir(pdf, clave: "0000") == .pideClave(claveIncorrecta: true))
        #expect(lector.abrir(pdf, clave: Importar24SemillaUITest.clave) == .abierto(paginas: 3, fuera: 0))
    }

    @Test func noEsUnPDF_esIlegible() {
        #expect(lector(.completa).abrir(Data("hola".utf8)) == .ilegible)
    }

    // MARK: - Leer

    @Test func leeTodo_yElDesenlaceCuentaLosRegistros() async {
        let lector = lector(.completa)
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false))
        await lector.leer()
        #expect(lector.desenlace == .completo(registros: 8))
    }

    /// La página 3 falla: «Leí 6 de las páginas 1 y 2». Volver a leerla pide SOLO la 3 (cada página gasta un uso).
    @Test func paginaQueFalla_seVuelveALeerSola() async {
        let registro = Registro()
        let lector = lector(.parcial, registro: registro, fallaHasta: 1)
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false))
        await lector.leer()
        #expect(lector.desenlace == .parcial(registros: 6, leidas: [1, 2], fallidas: [3]))
        await lector.leer(paginas: [3])
        #expect(registro.pedidas == [1, 2, 3, 3])
        #expect(lector.desenlace == .completo(registros: 8))
    }

    /// Con el cupo de prueba agotado no se piden las páginas siguientes: todas cuentan como ese fallo.
    @Test func cupoAgotado_noPideLasSiguientes() async {
        let registro = Registro()
        let lector = EstadoDeCuentaLector(leer: { _, numero in
            registro.pedidas.append(numero)
            throw VisionError.networkError(ProxyErrorMapper.trialExhaustedResponse())
        }, aLaVez: 1)
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false))
        await lector.leer()
        #expect(registro.pedidas == [1])
        #expect(lector.desenlace == .fallo(.trialUsedUp))
    }

    @Test func sinRegistros_esNada() async {
        let lector = lector(.vacia)
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false))
        await lector.leer()
        #expect(lector.desenlace == .nada)
    }

    // MARK: - La moneda del documento

    /// La página 1 escribe «PEN» y las de detalle no: las de detalle la heredan.
    @Test func lasPaginasDeDetalle_heredanLaMonedaDelResumen() async {
        let lector = lector(.completa)
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false))
        await lector.leer()
        #expect(lector.monedaDelDocumento == "PEN")
        #expect(lector.respuestas.flatMap(\.transactions).allSatisfy { $0.currency == "PEN" })
    }

    @Test func rangoDeFechas_vaDelPrimeroAlUltimo() async throws {
        let lector = lector(.completa)
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false))
        await lector.leer()
        let rango = try #require(lector.rangoDeFechas)
        #expect(rango.lowerBound < rango.upperBound)
    }
}
