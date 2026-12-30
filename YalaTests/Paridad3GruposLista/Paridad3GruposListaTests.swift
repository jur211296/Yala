//
//  Paridad3GruposListaTests.swift
//  YalaTests
//
//  Grupos: la lista y buscar, iguales en la app y en Yala web (YAL-879). Los mismos casos están en
//  `webapp/test/paridad3-grupos-lista/`: si cambias uno, cambia el otro.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Grupos: buscar encuentra lo mismo que en Yala web")
struct Paridad3BuscarEnGrupoTests {

    private struct Fila {
        let id: String
        let campos: BuscarEnGrupoLogic.Campos
    }

    private static let filas: [Fila] = [
        Fila(id: "cena", campos: .init(descripcion: "Cena de fin de año", nombres: ["Carla"], importe: 120, otros: ["Comida"])),
        Fila(id: "luz", campos: .init(descripcion: "Recibo", nombres: ["Bruno"], importe: 160, otros: ["Lo de diciembre", "Servicios"])),
        Fila(id: "pago", campos: .init(descripcion: "Pago", nombres: ["Ana", "Bruno"], importe: 50, otros: ["Yapeado el martes"])),
        Fila(id: "sin nada", campos: .init(descripcion: "Taxi", nombres: ["Ana"], importe: 12)),
    ]

    private func buscar(_ texto: String) -> [String] {
        BuscarEnGrupoLogic.filtrar(Self.filas, texto: texto) { $0.campos }.map(\.id)
    }

    @Test func porImporte_120EncuentraLaCena() {
        #expect(buscar("120") == ["cena"])
        #expect(buscar("S/ 50") == ["pago"])
    }

    @Test func porNotaYPorCategoria() {
        #expect(buscar("diciembre") == ["luz"])
        #expect(buscar("servicios") == ["luz"])
        #expect(buscar("YAPEADO") == ["pago"])
        #expect(buscar("comida") == ["cena"])
    }

    @Test func variasPalabras_cadaUnaEnCualquierCampo() {
        #expect(buscar("cena carla") == ["cena"])
        #expect(buscar("cena bruno").isEmpty)
    }

    @Test func loQueNoEstaNoSale() {
        #expect(buscar("hotel").isEmpty)
    }

    /// La pantalla pasa la nota y la categoría: sin esto, la regla de arriba no llega a la lista.
    @Test func elDetalleDelGrupoPasaLaNotaYLaCategoria() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/Views/Groups/GroupRecordsView.swift"), encoding: .utf8)
        #expect(codigo.contains("otros: [expense.note, expense.subcategoryName]"))
        #expect(codigo.contains("otros: [settlement.note]"))
    }
}

@MainActor
@Suite("Grupos: la lista va por nombre, como en Yala web")
struct Paridad3OrdenDeLaListaTests {

    @Test func porNombre_sinMirarMayusculasNiTildes() throws {
        let container = try ModelContainer(
            for: SwiftDataConfiguration.groupsSchema,
            configurations: ModelConfiguration(
                "Paridad3GruposLista", schema: SwiftDataConfiguration.groupsSchema,
                isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext
        // «Zorritos» con deuda y «Asado» al día: el orden no mira los saldos.
        for nombre in ["Zorritos", "depa", "Ático", "Asado", "Viaje 10", "Viaje 2", "Cusco"] {
            context.insert(SplitGroup(name: nombre))
        }
        try context.save()
        let grupos = try context.fetch(FetchDescriptor<SplitGroup>(sortBy: GroupService.listOrder))
        #expect(grupos.map(\.name) == ["Asado", "Ático", "Cusco", "depa", "Viaje 2", "Viaje 10", "Zorritos"])
    }
}
