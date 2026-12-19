//
//  ConciliadorTextosCicloEstadoTests.swift
//  YalaTests
//
//  La pantalla de estado del conciliador en una tarjeta con día de corte (card YAL-601): el vacío («…empezar el ciclo
//  siguiente cuadrado») y el aviso de páginas («…parte del ciclo») hablan del ciclo; en una cuenta bancaria siguen
//  diciendo «mes». Cada regla nombra el mutante que la pone en rojo.
//

import Foundation
import Testing

@testable import Yala

struct ConciliadorTextosCicloEstadoTests {

    // MARK: - Andamio

    /// El calendario del dispositivo: `ConciliadorTexto.esCiclo` mira el período con él.
    private static let calendario = Calendar.current

    private static func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? .distantPast
    }

    /// Ciclo con corte el 20: del 21 nov al 20 dic de 2026.
    private static let ciclo = ConciliadorTarjeta.periodo(que: dia(2026, 12, 10), statementDay: 20, paymentDay: 10,
                                                          calendar: calendario)
    /// Noviembre de 2026, el período de una cuenta bancaria.
    private static let mes = ConciliadorLogica.mes(de: dia(2026, 11, 10), calendar: calendario)

    private static let claves = ["state.empty.body.one", "state.empty.body.other", "state.pages.note"]

    private static let repoRoot: URL = {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { url.deleteLastPathComponent() }
        return url
    }()

    private static func tabla(_ nombre: String, _ idioma: String) throws -> [String: String] {
        let url = repoRoot.appending(path: "Yala/Resources/\(idioma).lproj/\(nombre).strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String], "Falta \(nombre) en \(idioma)")
    }

    @Test func elAndamio_tieneUnCicloYUnMes() {
        #expect(ConciliadorTexto.esCiclo(Self.ciclo))
        #expect(!ConciliadorTexto.esCiclo(Self.mes))
    }

    // MARK: - El vacío

    /// Mutante: `vacioTexto(_:periodo:)` ignora el período → la tarjeta diría «empezar el mes siguiente».
    @Test(arguments: [1, 3])
    func elVacio_enUnCicloDiceCiclo(faltan: Int) {
        let texto = ConciliadorTexto.vacioTexto(faltan, periodo: Self.ciclo)
        #expect(texto == L10n.ConciliadorTarjeta.vacioTexto(faltan))
        #expect(texto != ConciliadorTexto.vacioTexto(faltan))
        #expect(!texto.hasPrefix("conciliador"), "Clave sin traducir: \(texto)")
    }

    /// Mutante: elegir siempre la variante de ciclo → una cuenta bancaria diría «ciclo».
    @Test(arguments: [1, 3])
    func elVacio_enUnMesSigueDiciendoMes(faltan: Int) {
        #expect(ConciliadorTexto.vacioTexto(faltan, periodo: Self.mes) == ConciliadorTexto.vacioTexto(faltan))
    }

    /// Mutante: cruzar `.one` y `.other` → el plural sin el número, o el singular con él.
    @Test func elVacio_enUnCiclo_llevaElNumeroSoloEnPlural() {
        #expect(ConciliadorTexto.vacioTexto(3, periodo: Self.ciclo).contains("3"))
        #expect(L10n.ConciliadorTarjeta.vacioTexto(1) != L10n.ConciliadorTarjeta.vacioTexto(2))
    }

    // MARK: - El aviso de páginas

    /// Mutante: `paginasNota(_:)` ignora el período → la tarjeta diría «parte del mes».
    @Test func lasPaginas_enUnCicloDicenCiclo() {
        let texto = ConciliadorTexto.paginasNota(Self.ciclo)
        #expect(texto == L10n.ConciliadorTarjeta.paginasNota)
        #expect(texto != ConciliadorTexto.paginasNota)
        #expect(!texto.hasPrefix("conciliador"), "Clave sin traducir: \(texto)")
    }

    @Test func lasPaginas_enUnMesSiguenDiciendoMes() {
        #expect(ConciliadorTexto.paginasNota(Self.mes) == ConciliadorTexto.paginasNota)
    }

    // MARK: - Las tablas

    /// La variante de ciclo dice «ciclo» y no «mes»; la de siempre, en `Localizable.strings`, sigue diciendo «mes».
    @Test func enEspanol_laTarjetaDiceCicloYLaCuentaMes() throws {
        let tarjeta = try Self.tabla("ConciliadorTarjeta", "es")
        let comun = try Self.tabla("Localizable", "es")
        for clave in Self.claves {
            let ciclo = try #require(tarjeta["conciliadorTarjeta.\(clave)"], "Falta \(clave) en la tabla de tarjetas")
            let mes = try #require(comun["conciliador.\(clave)"], "Falta \(clave) en Localizable")
            #expect(ciclo.contains("ciclo") && !ciclo.contains(" mes"), "«\(ciclo)»")
            #expect(mes.contains(" mes"), "«\(mes)»")
        }
    }

    /// Las tres claves nuevas en los 16 idiomas, sin vacíos (la paridad de huecos la cubre la prueba de pantallas).
    @Test func lasClavesNuevas_estanEnLos16Idiomas() throws {
        let recursos = Self.repoRoot.appending(path: "Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path())
            .filter { $0.hasSuffix(".lproj") }
            .map { String($0.dropLast(".lproj".count)) }
        #expect(idiomas.count == 16)
        for clave in Self.claves {
            #expect(L10n.ConciliadorTarjeta.claves.contains(clave), "\(clave) fuera de la prueba de paridad")
        }
        for idioma in idiomas {
            let t = try Self.tabla("ConciliadorTarjeta", idioma)
            for clave in Self.claves {
                #expect(!(t["conciliadorTarjeta.\(clave)"] ?? "").isEmpty, "Falta \(clave) en \(idioma)")
            }
            #expect(t["conciliadorTarjeta.state.empty.body.other"]?.contains("%d") == true, "Sin %d en \(idioma)")
        }
    }

    // MARK: - Cableado

    /// Mutante: la pantalla de estado sigue llamando a las versiones sin período → la tarjeta diría «mes».
    @Test func laPantallaDeEstado_lesPasaElPeriodo() throws {
        let url = Self.repoRoot.appending(path: "Yala/App/Views/Accounts/Conciliador/ConciliadorEstadoView.swift")
        let vista = try String(contentsOf: url, encoding: .utf8)
        #expect(vista.contains("faltan.count ?? 0, periodo: modelo.mes)"))
        #expect(vista.contains("ConciliadorTexto.paginasNota(modelo.mes)"))
        #expect(!vista.contains("ConciliadorTexto.paginasNota]"))
    }
}
