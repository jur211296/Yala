//
//  DetallesConciliacionBandeja24Tests.swift
//  YalaTests
//
//  Los detalles de la conciliación, de la Bandeja y de «Empieza con tu último mes» (card YAL-747). Datos inventados.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct DetallesConciliacionBandeja24Tests {

    private nonisolated static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func tabla(_ idioma: String, _ nombre: String) throws -> [String: String] {
        let url = Self.raiz.appendingPathComponent("Yala/Resources/\(idioma)/\(nombre).strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String], "\(idioma) no tiene \(nombre)")
    }

    private func idiomas() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: Self.raiz.appendingPathComponent("Yala/Resources").path)
            .filter { $0.hasSuffix(".lproj") }.sorted()
    }

    // MARK: - Textos

    @Test("Los textos nuevos están en los 16 idiomas, con sus huecos")
    func textosEnTodosLosIdiomas() throws {
        let huecos = ["resumen.uno": ["%1$d", "%2$d", "%3$d"], "registrar.vacio": [], "paginas.leidas": ["%1$d", "%2$d"]]
        let todos = try idiomas()
        #expect(todos.count == 16)
        for idioma in todos {
            let textos = try tabla(idioma, DetallesConciliacionBandejaTexto.tabla)
            #expect(textos.count == huecos.count, "\(idioma)")
            for (clave, esperados) in huecos {
                let texto = try #require(textos["detallesConciliacionBandeja.\(clave)"], "\(idioma) · \(clave)")
                let signos = texto.filter { $0 == "%" }.count
                #expect(!texto.isEmpty && signos == esperados.count, "\(idioma) · \(clave)")
                for hueco in esperados { #expect(texto.contains(hueco), "\(idioma) · \(clave)") }
            }
        }
    }

    // Mutante: usar siempre `result.summary` → «1 coinciden».
    @Test("Con un solo movimiento que coincide, el resumen va en singular")
    func resumenEnSingular() throws {
        let uno = ConciliadorTexto.resumen(coinciden: 1, montoDistinto: 2, soloEnYala: 3)
        #expect(uno == DetallesConciliacionBandejaTexto.resumenConUno(montoDistinto: 2, soloEnYala: 3))
        #expect(uno != ConciliadorTexto.format("result.summary", 1, 2, 3))
        for n in [0, 2, 5] {
            #expect(ConciliadorTexto.resumen(coinciden: n, montoDistinto: 2, soloEnYala: 3)
                    == ConciliadorTexto.format("result.summary", n, 2, 3))
        }
        for idioma in ["es", "es-419", "es-AR", "es-ES"] {
            let textos = try tabla("\(idioma).lproj", DetallesConciliacionBandejaTexto.tabla)
            let texto = try #require(textos["detallesConciliacionBandeja.resumen.uno"])
            #expect(texto.contains("coincide ·"), "\(idioma)")
        }
    }

    // Mutante: `max(marcadas, 1)` en la vista, o sin la rama del 0 → «Registrar 1» sin nada marcado.
    @Test("Sin nada marcado, el botón dice «Registrar», sin número")
    func registrarSinMarcar() throws {
        for todos in [true, false] {
            let texto = ConciliadorTexto.registrar(0, todos: todos)
            #expect(texto == DetallesConciliacionBandejaTexto.registrarNada)
            let cifras = texto.filter(\.isNumber)
            #expect(cifras.isEmpty)
        }
        #expect(ConciliadorTexto.registrar(1, todos: true).contains("1"))
        #expect(ConciliadorTexto.registrar(4, todos: false).contains("4"))
        let vista = try String(contentsOf: Self.raiz.appendingPathComponent(
            "Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift"), encoding: .utf8)
        #expect(vista.contains("ConciliadorTexto.registrar(marcadasTodas, todos:"))
    }

    @Test("En una tarjeta la barra dice «Ciclo», y en una cuenta sigue diciendo el mes")
    func tituloDelResultado() throws {
        let calendario = Calendar.current
        let dia = { (m: Int, d: Int) in calendario.date(from: DateComponents(year: 2026, month: m, day: d)) ?? .distantPast }
        let ciclo = ConciliadorTarjeta.periodo(que: dia(12, 1), statementDay: 20, paymentDay: 10)
        #expect(ConciliadorTexto.esCiclo(ciclo))
        #expect(ConciliadorTexto.tituloDelResultado(ciclo) == ConciliadorTexto.rotuloPeriodo(ciclo))
        #expect(ConciliadorTexto.tituloDelResultado(ciclo) != ConciliadorTexto.mesTitulo(ciclo))
        let mes = ConciliadorLogica.mes(de: dia(11, 5))
        #expect(ConciliadorTexto.tituloDelResultado(mes) == ConciliadorTexto.mesTitulo(mes))
    }

    @Test("Las páginas ya leídas: todas, o cuántas de cuántas")
    func paginasLeidas() {
        #expect(DetallesConciliacionBandejaTexto.paginas(leidas: 3, de: 3) == MascotaEsperas1Texto.paginasLeidas(3))
        let parcial = DetallesConciliacionBandejaTexto.paginas(leidas: 2, de: 3)
        #expect(parcial.contains("2") && parcial.contains("3"))
        #expect(parcial != L10n.Importar24.readingPages(3) && parcial != MascotaEsperas1Texto.paginasLeidas(3))
    }

    @Test("En portugués, la mascota de un grupo habla de «despesas», como el resto de la app")
    func mascotaEnPortugues() throws {
        for idioma in ["pt.lproj", "pt-BR.lproj", "pt-PT.lproj"] {
            let textos = try tabla(idioma, "MascotaDentroDeGrupo")
            for clave in ["gastos", "categoria", "periodovacio"] {
                let texto = try #require(textos["mascotadentro.\(clave)"]).lowercased()
                #expect(texto.contains("despesas") && !texto.contains("gastos"), "\(idioma) · \(clave)")
            }
        }
    }
}
