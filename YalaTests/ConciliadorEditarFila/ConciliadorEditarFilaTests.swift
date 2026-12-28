//
//  ConciliadorEditarFilaTests.swift
//  YalaTests
//
//  «Editar» una fila de la conciliación con el diseño habitual: qué se guarda, y que el monto y la fecha del banco sean de
//  solo lectura. Lo que se ve lo mira `ConciliadorEditarFilaUITests`.
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct ConciliadorEditarFilaTests {

    @Test("El nombre se guarda sin espacios de más; vacío, el borrador conserva el suyo")
    func nombre() {
        #expect(ConciliadorEditarFilaLogica.nombre("  Kiosko Sol \n") == "Kiosko Sol")
        #expect(ConciliadorEditarFilaLogica.nombre("   ") == nil)
        #expect(ConciliadorEditarFilaLogica.nombre("") == nil)
    }

    // Mutante: devolver siempre lo escrito (perdería los decimales que el campo no enseña).
    @Test("El total: lo escrito; sin tocar, vacío o en cero, el de antes con todos sus decimales")
    func total() {
        let antes = 2_812.0843
        #expect(ConciliadorEditarFilaLogica.total(AmountInputHelper.formatWithGrouping(antes), antes: antes) == antes)
        #expect(ConciliadorEditarFilaLogica.total("", antes: antes) == antes)
        #expect(ConciliadorEditarFilaLogica.total("0", antes: antes) == antes)
        #expect(ConciliadorEditarFilaLogica.total(AmountInputHelper.formatWithGrouping(2_600), antes: antes) == 2_600)
    }

    @Test("La letra del monto baja con su largo y nunca sube")
    func letra() {
        let tamanos = (0...20).map(ConciliadorEditarFilaLogica.proporcion(largo:))
        #expect(tamanos.first == 1 && tamanos.last == 0.5)
        #expect(zip(tamanos, tamanos.dropFirst()).allSatisfy { $0 >= $1 })
    }

    // MARK: - Cableado

    private static func fuente() throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let ruta = "Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift"
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test("Usa las piezas de Nuevo registro y de la Bandeja, no un formulario del sistema")
    func disenoHabitual() throws {
        let fuente = try Self.fuente()
        for pieza in [".recordDescriptionStyle()", "AmountCurrencyCapsule(", "SelectionChip(", "CategoryNeedLine(",
                      "RecordValueChip(", "RecordValueChipLabel(", "DatePickerSheet(", "SubcategorySelectorSheet(",
                      "YalaPrimaryButton(", ".yalaScreenBackground(.subtle)"] {
            #expect(fuente.contains(pieza), "Falta \(pieza)")
        }
        #expect(!fuente.contains("Form {"))
    }

    // Mutante: enseñar el campo del total o el chip de fecha en una fila normal.
    @Test("El total y la fecha solo se editan en una compra completa; los ids de siempre siguen")
    func soloLectura() throws {
        let fuente = try Self.fuente()
        for id in ["name", "category", "save", "total", "date"] {
            #expect(fuente.components(separatedBy: "\"conciliador_edit_\(id)\"").count == 2, "conciliador_edit_\(id)")
        }
        let junto = fuente.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(junto.contains("if compra != nil { campoDelTotal } else { Text(verbatim: montoDelBanco)"))
        #expect(junto.contains("if compra != nil { RecordValueChip(icon: \"calendar\""))
        #expect(junto.contains("} else if let fila { RecordValueChipLabel("))
        #expect(fuente.components(separatedBy: "TextField(").count == 3, "Solo el nombre y el total se escriben")
    }
}
