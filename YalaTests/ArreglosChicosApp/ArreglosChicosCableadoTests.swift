//
//  ArreglosChicosCableadoTests.swift
//  YalaTests / ArreglosChicosApp
//
//  YAL-698: lo que solo se ve en el cableado. Los dos caminos del Flujo de caja (de una vez y por tramos) pasan al motor los
//  préstamos con fecha por delante, y la lista de Compartido baja el ojo del Panel a su contenido, menos en «solo grupos».
//

import Foundation
import Testing

@testable import Yala

@Suite("Arreglos chicos · cableado")
struct ArreglosChicosCableadoTests {

    private func fuente(_ ruta: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: ruta), encoding: .utf8)
    }

    @Test func elFlujoDeCajaPasaLosPrestamosFechados() throws {
        let vm = try fuente("Yala/App/ViewModels/CashFlowPlanViewModel.swift")
        let calculos = vm.components(separatedBy: "prestamos: prestamos,").count - 1
        #expect(calculos == 2)
        #expect(vm.components(separatedBy: "prestamosFechados: prestamosFechados,").count - 1 == calculos)
    }

    @Test func compartidoBajaElOjoASuContenido() throws {
        let vista = try fuente("Yala/App/Views/Groups/GroupsContainerView.swift")
        // La lista y la pantalla con solo archivados.
        #expect(vista.components(separatedBy: ".environment(\\.amountsHidden, hidesAmounts)").count - 1 == 2)
        #expect(vista.contains("appPreferences.panelAmountsHidden && !sessionState.isGroupsFocusedShell"))
    }
}
