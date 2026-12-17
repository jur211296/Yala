//
//  BuscarEnGrupoTests.swift
//  YalaTests
//
//  Buscar dentro de un grupo (lote P09, card YAL-13): por descripción, por quién pagó y por el importe (con o sin
//  separadores), y sin resultados. Más el cableado: el detalle de grupo lo enciende, Compartido no, y no es el cajón de
//  la barra (`.searchable`). Y los textos en los 16 idiomas.
//

import Foundation
import Testing
@testable import Yala

@Suite("Buscar dentro de un grupo")
struct BuscarEnGrupoTests {

    private struct Fila: Equatable {
        let nombre: String
        let campos: BuscarEnGrupoLogic.Campos
    }

    private static let filas: [Fila] = [
        Fila(nombre: "cena", campos: .init(descripcion: "Cena en Barranco", nombres: ["Ana"], importe: 120)),
        Fila(nombre: "taxi", campos: .init(descripcion: "Taxi al aeropuerto", nombres: ["Luis"], importe: 45.90)),
        Fila(nombre: "hotel", campos: .init(descripcion: "Hotel Cusco", nombres: ["Jürgen"], importe: 1_234.50)),
        Fila(nombre: "pago", campos: .init(descripcion: "Pago", nombres: ["Luis", "Ana"], importe: 60)),
    ]

    private func buscar(_ texto: String) -> [String] {
        BuscarEnGrupoLogic.filtrar(Self.filas, texto: texto) { $0.campos }.map(\.nombre)
    }

    // MARK: - Por campo

    @Test func sinTexto_devuelveTodo() {
        #expect(buscar("") == ["cena", "taxi", "hotel", "pago"])
        #expect(buscar("   ") == ["cena", "taxi", "hotel", "pago"])
    }

    @Test func porDescripcion_sinMayusculasNiTildes() {
        #expect(buscar("barranco") == ["cena"])
        #expect(buscar("AEROPUERTO") == ["taxi"])
        #expect(buscar("cuzco").isEmpty)
        #expect(buscar("cusco") == ["hotel"])
    }

    @Test func porQuienPago_incluidoQuienRecibeUnPago() {
        #expect(buscar("luis") == ["taxi", "pago"])
        #expect(buscar("jurgen") == ["hotel"])
        #expect(buscar("ana") == ["cena", "pago"])
    }

    // MARK: - Importes

    @Test func importe_conDecimales_alCentimo() {
        #expect(buscar("45.90") == ["taxi"])
        #expect(buscar("45,90") == ["taxi"])
        #expect(buscar("45.9") == ["taxi"])
        #expect(buscar("45.91").isEmpty)
    }

    @Test func importe_conSeparadoresDeMiles() {
        #expect(buscar("1,234.50") == ["hotel"])
        #expect(buscar("1.234,50") == ["hotel"])
        #expect(buscar("1234.50") == ["hotel"])
        #expect(buscar("1234,5") == ["hotel"])
    }

    @Test func importe_conSimboloDeLaDivisa() {
        #expect(buscar("S/ 120") == ["cena"])
        #expect(buscar("S/ 1,234.50") == ["hotel"])
        #expect(buscar("PEN 60") == ["pago"])
    }

    @Test func importe_sinDecimales_casaConTodaLaParteEntera() {
        #expect(buscar("45") == ["taxi"])
        #expect(buscar("1234") == ["hotel"])
        #expect(buscar("1,234") == ["hotel"])
    }

    // MARK: - Sin resultados

    @Test func sinResultados_devuelveVacio() {
        #expect(buscar("supermercado").isEmpty)
        #expect(buscar("999").isEmpty)
    }

    // MARK: - Asomar al tirar

    @Test func asoma_soloPasadoElUmbral() {
        #expect(!BuscarEnGrupoLogic.asoma(sobretiro: 0))
        #expect(!BuscarEnGrupoLogic.asoma(sobretiro: 43))
        #expect(BuscarEnGrupoLogic.asoma(sobretiro: 44))
    }

    @Test func seVe_conVoiceOverOConTexto_aunqueNoSeHayaTirado() {
        #expect(!BuscarEnGrupoLogic.seVe(asomado: false, hayTexto: false, voiceOver: false))
        #expect(BuscarEnGrupoLogic.seVe(asomado: false, hayTexto: false, voiceOver: true))
        #expect(BuscarEnGrupoLogic.seVe(asomado: false, hayTexto: true, voiceOver: false))
        #expect(BuscarEnGrupoLogic.seVe(asomado: true, hayTexto: false, voiceOver: false))
    }

    // MARK: - Cableado

    private static let repoRoot: URL = URL(fileURLWithPath: "\(#filePath)")
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: repoRoot.appending(path: ruta), encoding: .utf8)
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test func elDetalleDeGrupo_loEnciende_yCompartidoNo() throws {
        let detalle = try Self.codigo("Yala/App/Views/Groups/GroupDetailView.swift")
        #expect(detalle.contains("offersSearch: true"))
        let compartido = try Self.codigo("Yala/App/Views/Compartido/CompartidoPersonDetailView.swift")
        #expect(!compartido.contains("offersSearch: true"))
    }

    @Test func laListaFiltraConLaLogica_yNoUsaElCajonDeLaBarra() throws {
        let lista = try Self.codigo("Yala/App/Views/Groups/GroupRecordsView.swift")
        #expect(lista.contains("BuscarEnGrupoLogic.filtrar"))
        #expect(lista.contains("BuscarEnGrupoSinResultados"))
        #expect(!lista.contains(".searchable("))
    }

    // MARK: - Textos

    @Test func losTextos_estanEnLos16Idiomas() throws {
        let recursos = Self.repoRoot.appending(path: "Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path())
            .filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let claves = ["gruposBuscar.placeholder", "gruposBuscar.clear",
                      "gruposBuscar.noResults.title", "gruposBuscar.noResults.message"]
        for idioma in idiomas {
            let url = recursos.appending(path: "\(idioma)/GruposBuscarInvitar.strings")
            let tabla = try #require(NSDictionary(contentsOf: url) as? [String: String], "Falta la tabla en \(idioma)")
            for clave in claves {
                let valor = try #require(tabla[clave], "Falta \(clave) en \(idioma)")
                #expect(!valor.isEmpty)
            }
            #expect(tabla["gruposBuscar.noResults.message"]?.contains("%@") == true, "Sin «%@» en \(idioma)")
        }
    }

    @Test func elTexto_seLeeDeSuTabla() {
        #expect(L10n.BuscarEnGrupo.placeholder != "gruposBuscar.placeholder")
        #expect(L10n.BuscarEnGrupo.sinResultadosMensaje("taxi").contains("taxi"))
    }
}
