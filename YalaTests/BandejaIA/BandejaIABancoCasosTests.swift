//
//  BandejaIABancoCasosTests.swift
//  YalaTests
//
//  El banco del gateway mide la capa de IA liviana con los casos de `gateway/bench/cases/inbox.enrich.json`, y su
//  «antes» es la columna `reglas` de cada caso: lo que da hoy el emparejador sin IA. Este test la calcula con la regla de
//  la app (`BandejaPlanificadoMatchLogic`) y exige que coincida, para que el antes no sea una etiqueta escrita a mano.
//  Y comprueba que las candidatas del caso son las que la app mandaría (`BandejaIALogica.candidatas`).
//

import Foundation
import Testing

@testable import Yala

@Suite("Bandeja con IA · los casos del banco del gateway")
struct BandejaIABancoCasosTests {

    private struct Caso: Decodable {
        struct Candidata: Decodable {
            let id: String
            let nombre: String
            let importe: Double
            let divisa: String?
            let estimado: Bool
            let fecha: String
        }
        struct Reglas: Decodable { let pareja: String? }
        let id: String
        let via: String
        let comercio: String
        let importe: Double
        let divisa: String?
        let fecha: String
        let candidatas: [Candidata]
        let reglas: Reglas
    }

    private var lima: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func mediodia(_ iso: String) throws -> Date {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        return try #require(lima.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)))
    }

    private func casos() throws -> [Caso] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "gateway/bench/cases/inbox.enrich.json")
        struct Fichero: Decodable { let cases: [Caso] }
        return try JSONDecoder().decode(Fichero.self, from: Data(contentsOf: url)).cases
    }

    private func fuente(_ via: String) -> InboxMatchLogic.Source {
        switch via {
        case "Apple Pay": .applePay
        case "aviso del banco": .bankNotice
        default: .bankEmail
        }
    }

    @Test("La columna «reglas» de cada caso es lo que da el emparejador sin IA, y las candidatas son las que manda la app")
    func reglasYCandidatas() throws {
        let lista = try casos()
        #expect(lista.count >= 20)
        for caso in lista {
            var ids: [UUID: String] = [:]
            let planned = try caso.candidatas.map { c -> BandejaPlanificadoMatchLogic.Planned in
                let id = UUID()
                ids[id] = c.id
                return BandejaPlanificadoMatchLogic.Planned(
                    paymentID: id, name: c.nombre, amount: c.importe, currencyCode: c.divisa, isEstimate: c.estimado,
                    occurrence: try mediodia(c.fecha))
            }
            let llegada = BandejaPlanificadoMatchLogic.Arrival(
                amount: caso.importe, currencyCode: caso.divisa, date: try mediodia(caso.fecha),
                merchants: [caso.comercio], sources: [fuente(caso.via)])
            let preguntas = BandejaPlanificadoMatchLogic.questions(arrivals: [llegada], planned: planned, calendar: lima)
            let reglas = preguntas.first.flatMap { ids[$0.paymentID] }
            #expect(reglas == caso.reglas.pareja, "\(caso.id): la regla da \(reglas ?? "nada")")

            let enviadas = BandejaIALogica.candidatas(para: llegada, entre: planned, calendar: lima)
            #expect(Set(enviadas.map(\.nombre)) == Set(caso.candidatas.map(\.nombre)),
                    "\(caso.id): la app mandaría otras candidatas")
        }
    }

    @Test("El banco lee el mensaje de sistema del Swift por su marcador")
    func marcadorDelPrompt() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "gateway/bench/lib/bandejaIA.ts")
        let ts = try String(contentsOf: url, encoding: .utf8)
        #expect(ts.contains(#"swiftMultilineAfter(src, "static let sistema = ")"#))
        #expect(ts.contains("Yala/App/Logic/BandejaIA/BandejaIALogica.swift"))
    }
}
