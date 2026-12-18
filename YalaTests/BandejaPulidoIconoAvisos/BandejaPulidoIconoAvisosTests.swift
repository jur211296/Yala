//
//  BandejaPulidoIconoAvisosTests.swift
//  YalaTests
//
//  Pulido de la Bandeja (YAL-591, YAL-592, YAL-593, 18-dic-2026):
//  - la píldora de subcategoría de las hojas de edición enseña el ícono de la subcategoría, o el de su categoría, y
//    solo como último recurso la etiqueta genérica (`Subcategory.effectiveIconName`);
//  - cada aviso es una tarjeta como las de Pendientes y Archivados, y sus encabezados van sin mayúsculas forzadas;
//  - las acciones de deslizar de Avisos y de aprobar en Pendientes llevan su color (sin él, en oscuro salía una
//    píldora blanca vacía).
//  Lo visual se fija por el cableado: el ícono y el color los pinta SwiftUI.
//

import Foundation
import Testing

@testable import Yala

@Suite("Bandeja · ícono real de la subcategoría")
@MainActor
struct BandejaIconoSubcategoriaTests {

    private func categoria(icono: String?) -> Yala.Category {
        Yala.Category(name: "PRUEBA-Comida", colorHex: "#FF8800", isIncome: false, iconName: icono)
    }

    @Test("Con ícono propio, gana el de la subcategoría")
    func iconoPropio() {
        let sub = Subcategory(name: "PRUEBA-Café", iconName: "cup.and.saucer.fill",
                              category: categoria(icono: "fork.knife"))
        #expect(sub.effectiveIconName == "cup.and.saucer.fill")
    }

    @Test("Sin ícono propio, el de su categoría")
    func iconoDeLaCategoria() {
        let sub = Subcategory(name: "PRUEBA-Café", iconName: nil, category: categoria(icono: "fork.knife"))
        #expect(sub.effectiveIconName == "fork.knife")
    }

    @Test("Un ícono propio vacío cuenta como sin ícono")
    func iconoPropioVacio() {
        let sub = Subcategory(name: "PRUEBA-Café", iconName: "  ", category: categoria(icono: "fork.knife"))
        #expect(sub.effectiveIconName == "fork.knife")
    }

    @Test("Sin ícono en ninguna de las dos, la etiqueta")
    func sinIconos() {
        let sinNada = Subcategory(name: "PRUEBA-Café", iconName: nil, category: categoria(icono: nil))
        #expect(sinNada.effectiveIconName == "tag")
        let vacios = Subcategory(name: "PRUEBA-Café", iconName: "", category: categoria(icono: ""))
        #expect(vacios.effectiveIconName == "tag")
    }

    @Test("Sin categoría, la etiqueta")
    func sinCategoria() {
        let sub = Subcategory(name: "PRUEBA-Café", iconName: nil, category: nil)
        #expect(sub.effectiveIconName == "tag")
    }

    @Test("Sin subcategoría elegida, la píldora sigue con la etiqueta")
    func sinSubcategoria() {
        let ninguna: Subcategory? = nil
        #expect((ninguna?.effectiveIconName ?? "tag") == "tag")
    }
}

@Suite("Bandeja · cableado de la píldora, Avisos y deslizar")
struct BandejaPulidoCableadoTests {

    private static let raiz: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Las siete hojas que eligen subcategoría con `SelectionChip`.
    static let hojasConPildora = [
        "Yala/App/Views/Groups/GroupExpenseFormView.swift",
        "Yala/App/Views/Inbox/InboxDraftEditSheet.swift",
        "Yala/App/Views/Inbox/GroupExpenseAccountAndSubcategoryFinalizationSheet.swift",
        "Yala/App/Views/Inbox/GroupExpenseDraftFinalizationSheet.swift",
        "Yala/App/Views/Transactions/NewTransactionView.swift",
        "Yala/App/Views/Voice/VoiceDraftReviewCard.swift",
        "Yala/App/Views/Favorites/FavoriteEditorView.swift",
    ]

    /// Los argumentos de cada `SelectionChip(`, hasta la llave de su acción.
    private static func chipsDeSeleccion(_ texto: String) -> [String] {
        var tramos: [String] = []
        var resto = texto[...]
        while let inicio = resto.range(of: "SelectionChip(") {
            let tras = resto[inicio.upperBound...]
            let fin = tras.range(of: ") {")?.lowerBound ?? tras.endIndex
            tramos.append(String(tras[..<fin]))
            resto = tras[fin...]
        }
        return tramos
    }

    @Test("Ninguna píldora de subcategoría de las siete hojas lleva la etiqueta fija", arguments: hojasConPildora)
    func pildoraConIconoReal(ruta: String) throws {
        let texto = try Self.fuente(ruta)
        let deSubcategoria = Self.chipsDeSeleccion(texto).filter { $0.contains("ubcategory") }
        #expect(!deSubcategoria.isEmpty, "\(ruta): no encontré la píldora de subcategoría")
        for chip in deSubcategoria {
            #expect(chip.contains("effectiveIconName"), "\(ruta): la píldora no usa el ícono de la subcategoría")
            #expect(!chip.contains("icon: \"tag\""), "\(ruta): la píldora sigue con la etiqueta fija")
        }
    }

    @Test("Los encabezados de Avisos no fuerzan mayúsculas")
    func encabezadoSinMayusculas() throws {
        let texto = try Self.fuente("Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift")
        let inicio = try #require(texto.range(of: "struct Avisos24EncabezadoSeccion"))
        let tramo = texto[inicio.lowerBound...].prefix(600)
        #expect(!tramo.contains(".uppercased()"))
    }

    @Test("«Descartar» de Avisos lleva el rojo de error")
    func descartarConColor() throws {
        let texto = try Self.fuente("Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift")
        let inicio = try #require(texto.range(of: ".swipeActions(edge: .trailing"))
        let tramo = texto[inicio.lowerBound...].prefix(800)
        #expect(tramo.contains("Avisos24Text.Bandeja.descartar"))
        #expect(tramo.contains(".tint(DS.Semantic.errorForeground)"))
    }

    @Test("«Aprobar» al deslizar en Pendientes lleva el verde de ingreso")
    func aprobarConColor() throws {
        let texto = try Self.fuente("Yala/App/Views/Inbox/InboxView.swift")
        let inicio = try #require(texto.range(of: ".swipeActions(edge: .leading"))
        let tramo = texto[inicio.lowerBound...].prefix(700)
        #expect(tramo.contains("L10n.Inbox.approve"))
        #expect(tramo.contains(".tint(Color.incomeFill)"))
    }

    @Test("Cada aviso es una tarjeta: molde de Pendientes, sin el bloque unido de filas")
    func avisoComoTarjeta() throws {
        let texto = try Self.fuente("Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift")
        #expect(texto.contains("DS.ListRow.paddingV"))
        #expect(texto.contains("DS.ListRow.paddingH"))
        #expect(texto.contains("DS.ListRow.iconSize"))
        #expect(texto.contains("radius: 6, x: 0, y: 3"))
        #expect(!texto.contains("esPrimera"), "el bloque unido de filas debería haberse ido")
        let bloque = try Self.fuente("Yala/App/Views/Inbox/Avisos24/Avisos24InboxSection.swift")
        #expect(!bloque.contains("VStack(spacing: DS.Spacing.none)"), "«Por vencer» sin lista separa sus tarjetas")
    }
}
