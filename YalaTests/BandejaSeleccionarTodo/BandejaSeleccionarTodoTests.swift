//
//  BandejaSeleccionarTodoTests.swift
//  YalaTests / BandejaSeleccionarTodo
//
//  «Seleccionar todo / Deseleccionar todo» de la Bandeja decide por pertenencia a la lista visible, no por conteo.
//  Antes, con una selección hecha bajo otro filtro del mismo tamaño, el botón decía «Deseleccionar todo» sin nada
//  visible marcado. El cableado de la vista se fija por source-scan.
//

import Foundation
import Testing

@testable import Yala

struct BandejaSeleccionarTodoTests {

    @Test func sinVisiblesNuncaEstaTodoElegido() {
        #expect(!InboxSelectAllLogic.allVisibleSelected(visible: [Int](), selected: []))
        #expect(!InboxSelectAllLogic.allVisibleSelected(visible: [Int](), selected: [1, 2]))
    }

    @Test func todosLosVisiblesElegidos() {
        #expect(InboxSelectAllLogic.allVisibleSelected(visible: [1, 2, 3], selected: [1, 2, 3]))
    }

    @Test func mismoConteoPeroElegidosDeOtroFiltro() {
        // El caso que daba verde con el bug: 3 elegidos y 3 visibles, ninguno coincide.
        #expect(!InboxSelectAllLogic.allVisibleSelected(visible: [1, 2, 3], selected: [7, 8, 9]))
        // Mismo conteo, coinciden solo algunos.
        #expect(!InboxSelectAllLogic.allVisibleSelected(visible: [1, 2, 3], selected: [1, 2, 9]))
    }

    @Test func masElegidosQueVisiblesConTodosLosVisiblesElegidos() {
        #expect(InboxSelectAllLogic.allVisibleSelected(visible: [1, 2], selected: [1, 2, 7, 8]))
    }

    @Test func faltaUnVisible() {
        #expect(!InboxSelectAllLogic.allVisibleSelected(visible: [1, 2, 3], selected: [1, 2]))
    }

    @Test func laVistaNoDecideElBotonPorConteo() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Inbox/InboxView.swift"),
                                encoding: .utf8)
        #expect(!fuente.contains("selectedDraftIDs.count == filteredDrafts.count"))
        #expect(fuente.contains("InboxSelectAllLogic.allVisibleSelected("))
        // Barra del modo selección, acción, icono y etiqueta de accesibilidad: las cuatro usan la misma lógica.
        #expect(fuente.components(separatedBy: "allVisibleDraftsSelected").count - 1 >= 5)
    }
}
