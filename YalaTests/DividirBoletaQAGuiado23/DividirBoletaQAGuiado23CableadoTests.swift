//
//  DividirBoletaQAGuiado23CableadoTests.swift
//  YalaTests
//
//  QA guiado de la 2.3 build 13 (30-nov-2026). Dos pines de cableado que el XCUITest no cubre entero:
//  - Todo fichero de `Views/DividirBoleta/` con un `TextField` cierra el teclado al tocar fuera: `dismissKeyboardOnTap()`
//    en un scroll, o el reconocedor de UIKit en una `List` (ahí el `onTapGesture` se come los toques de las filas).
//  - «Dividir una boleta» está en las tres ramas vacías de Compartido, no solo con grupos: la vista sin grupos, la
//    tarjeta de pasos y «solo archivados». El XCUITest solo alcanza la primera (no hay semilla con solo archivados ni
//    con sesión de antes).
//

import Foundation
import Testing

@Suite("Dividir una boleta · QA guiado 2.3: teclado y entrada en Compartido (cableado)")
struct DividirBoletaQAGuiado23CableadoTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// El código sin comentarios, para que documentar una regla no la cumpla ni la rompa.
    private func codeOnly(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> Substring in
                guard let range = line.range(of: "//") else { return line }
                return line[..<range.lowerBound]
            }
            .joined(separator: "\n")
    }

    /// El tramo de `source` entre `start` (incluido) y el primer `end` que lo sigue.
    private func slice(_ source: String, from start: String, to end: String) throws -> String {
        let lower = try #require(source.range(of: start), "No está «\(start)»")
        let upper = try #require(source.range(of: end, range: lower.upperBound..<source.endIndex), "No está «\(end)»")
        return String(source[lower.lowerBound..<upper.lowerBound])
    }

    // MARK: - Teclado

    @Test("Todo fichero de DividirBoleta con un TextField cierra el teclado al tocar fuera")
    func todoCampoCierraElTecladoAlTocarFuera() throws {
        let folder = Self.root.appendingPathComponent("Yala/App/Views/DividirBoleta")
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".swift") }.sorted()
        var withField: [String] = []
        for file in files {
            let code = codeOnly(try read("Yala/App/Views/DividirBoleta/\(file)"))
            guard code.contains("TextField(") else { continue }
            withField.append(file)
            let scroll = code.contains(".dismissKeyboardOnTap()")
            let list = code.contains(".dividirBoletaDismissesKeyboardOnOutsideTap()")
            #expect(scroll || list, "\(file) tiene un TextField y tocar fuera no cierra el teclado")
            // En una List, el onTapGesture de `dismissKeyboardOnTap()` se come los toques de las filas.
            if code.contains("List {") {
                #expect(!scroll, "\(file): en una List, el reconocedor de UIKit, no dismissKeyboardOnTap()")
                #expect(list, "\(file): la List no cierra el teclado al tocar fuera")
            }
        }
        // Sin esto, un escáner roto pasaría sin mirar nada: hoy son cuatro (la hoja de la línea, 21-dic-2026).
        #expect(withField == ["DividirBoletaExtraSheet.swift", "DividirBoletaLineaSheet.swift", "DividirBoletaResultStep.swift",
                              "DividirBoletaSteps.swift"],
                "Ficheros con TextField: \(withField)")
    }

    @Test("Cada pantalla con campo de DividirBoletaSteps lleva el suyo: ¿Entre quiénes? y el total a mano")
    func cadaPasoConCampo() throws {
        let code = codeOnly(try read("Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift"))
        let who = try slice(code, from: "struct DividirBoletaWhoStep", to: "struct DividirBoletaModePicker")
        let manual = try slice(code, from: "struct DividirBoletaManualTotalStep", to: ".safeAreaBar(")
        #expect(who.contains(".dismissKeyboardOnTap()"))
        #expect(manual.contains(".dismissKeyboardOnTap()"))
    }

    @Test("El reconocedor no cancela toques, convive con todos y no se queda los de un campo")
    func reconocedorNoSeComeToques() throws {
        let code = codeOnly(try read("Yala/App/Views/DividirBoleta/DividirBoletaKeyboard.swift"))
        #expect(code.contains("tap.cancelsTouchesInView = false"))
        #expect(code.contains("gesture(DividirBoletaOutsideTapGesture())"))
        #expect(code.contains("if current is UITextField || current is UITextView { return false }"))
        #expect(code.contains("shouldRecognizeSimultaneouslyWith"))
    }

    // MARK: - Compartido sin grupos

    @Test("«Dividir una boleta» en la vista sin grupos, bajo la fila de acciones")
    func vistaSinGrupos() throws {
        let code = codeOnly(try read("Yala/App/Views/Groups/GroupsContainerView.swift"))
        let full = try slice(code, from: "private var compartidoEmptyFullView: some View", to: ".scrollViewGlassEdges()")
        let row = try #require(full.range(of: "GroupQuickActionsRow("))
        let button = try #require(full.range(of: #"DividirBoletaEntryButton(identifier: "groups_dividir_boleta")"#),
                                  "Sin grupos, Compartido no pinta «Dividir una boleta»")
        #expect(row.upperBound < button.lowerBound, "Va bajo la fila de acciones (maqueta 1A)")
    }

    @Test("«Dividir una boleta» en la tarjeta de pasos y en «solo archivados», además de con grupos")
    func tarjetaDePasosYSoloArchivados() throws {
        let code = codeOnly(try read("Yala/App/Views/Groups/GroupsContainerView.swift"))
        let list = try slice(code, from: "private var listColumn: some View", to: "GroupNudgeBanner(")
        let empty = try slice(list, from: #"emptyState(standardAccessibilityID: "groups_empty_state""#, to: "} else if viewModel.activeGroups.isEmpty {")
        let archived = try slice(list, from: "emptyState(standardAccessibilityID: nil, hasArchivedGroups: true)", to: "} else {")
        let entry = #"DividirBoletaEntryButton(identifier: "groups_dividir_boleta")"#
        #expect(empty.contains(entry), "Tarjeta de pasos sin «Dividir una boleta»")
        #expect(archived.contains(entry), "«Solo archivados» sin «Dividir una boleta»")
        #expect(list.components(separatedBy: entry).count - 1 == 3, "Tarjeta de pasos, solo archivados y con grupos")
    }
}
