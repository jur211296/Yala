//
//  PrediccionGastoTextosTests.swift
//  YalaTests
//
//  Los textos de la predicción del cierre (`PresupuestosIAPrediccion.strings`) en los 16 idiomas: cada clave con texto y
//  los mismos huecos que en español, los alias copian su referencia, el código conoce todas las claves, y las frases de
//  las maquetas salen tal cual en español neutro. Y el cableado: la fila y la hoja del Flujo de caja y la fila y el
//  detalle del presupuesto pintan la pieza nueva.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Presupuestos y avisos con IA · lote 1 · textos y cableado")
struct PrediccionGastoTextosTests {

    static let locales = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl",
                          "pt-BR", "pt-PT", "pt", "zh-Hans"]

    nonisolated static func repoRoot(file: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func table(_ locale: String) throws -> [String: String] {
        let url = repoRoot().appending(path: "Yala/Resources/\(locale).lproj/PresupuestosIAPrediccion.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String: String])
    }

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: repoRoot().appending(path: path), encoding: .utf8)
    }

    private static func placeholders(_ text: String) -> [String] {
        text.matches(of: /%(\d+\$)?[@d]/).map { String($0.output.0) }.sorted()
    }

    @Test(arguments: locales)
    func cadaIdioma_tieneCadaClave_conTexto_yLosMismosHuecos(_ locale: String) throws {
        let referencia = try Self.table("es-419")
        let textos = try Self.table(locale)
        #expect(Set(textos.keys) == Set(referencia.keys), "\(locale): claves distintas de es-419.")
        for (clave, valor) in textos {
            #expect(!valor.trimmingCharacters(in: .whitespaces).isEmpty, "\(locale): \(clave) vacía.")
            #expect(Self.placeholders(valor) == Self.placeholders(referencia[clave] ?? ""),
                    "\(locale): \(clave) no tiene los mismos huecos que en español.")
        }
    }

    @Test func alias_copianSuReferencia() throws {
        #expect(try Self.table("es") == Self.table("es-419"))
        #expect(try Self.table("pt") == Self.table("pt-BR"))
        #expect(try Self.table("en-GB") == Self.table("en"))
    }

    @Test func lasClavesDelCodigo_sonLasDeLaTabla() throws {
        #expect(Set(L10n.PresupuestosIAPrediccion.claves) == Set(try Self.table("es-419").keys))
    }

    /// Las frases de las maquetas, en español neutro (es-419), con los montos ya formateados.
    @Test func lasFrasesDeLasMaquetas() throws {
        let t = try Self.table("es-419")
        func f(_ clave: String, _ args: CVarArg...) -> String {
            String(format: t["prediccion.\(clave)"] ?? "", locale: Locale(identifier: "es_PE"), arguments: args)
        }
        #expect(f("cierras", "S/ 1,160.00") == "Cierras en ~S/ 1,160.00")
        #expect(f("sobre", "S/ 260.00") == "S/ 260.00 sobre lo planeado")
        #expect(f("entre", "S/ 950.00", "S/ 1,450.00") == "Cierras entre S/ 950.00 y S/ 1,450.00")
        #expect(t["prediccion.poca.uno"] == "Poca certeza: solo tienes un mes de registros.")
        #expect(f("pagos.fila", "S/ 379.80") == "Cierra en S/ 379.80: pagos planificados")
        #expect(f("paraLlegar", "S/ 16.87", 31) == "Para llegar, unos S/ 16.87 por día de aquí al 31.")
        #expect(f("sinHistoria.aviso", "1 de enero")
                == "Desde el 1 de enero, con un mes completo de registros, cada línea te dice cómo cierra el mes.")
        #expect(f("deDonde.dias", "viernes", "sábados", 58) == "Tus viernes y sábados pesan 58 %.")
    }

    /// Es cálculo del teléfono, no la IA: ninguna frase habla de «tu IA» ni pide Pro.
    @Test(arguments: locales)
    func ningunTexto_hablaDeLaIA_niDePro(_ locale: String) throws {
        for (clave, valor) in try Self.table(locale) {
            #expect(valor.firstMatch(of: /\b(IA|AI|Pro)\b/) == nil, "\(locale): \(clave)")
        }
    }

    // MARK: - Cableado

    @Test func laFilaYLaHojaDelFlujo_pintanLaPrediccion() throws {
        let fila = try Self.source("Yala/App/Views/Reports/CashFlow/CashFlowDetailLineRow.swift")
        #expect(fila.contains("PrediccionGastoBarra("))
        #expect(fila.contains("PrediccionGastoFrase("))
        let mes = try Self.source("Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift")
        #expect(mes.contains("PrediccionGastoEntrada.resultado("))
        #expect(mes.contains("PrediccionGastoAvisoSinHistoria("))
        let hoja = try Self.source("Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift")
        #expect(hoja.contains("PrediccionGastoTarjeta("))
    }

    @Test func laFilaYElDetalleDelPresupuesto_pintanLaPrediccion() throws {
        let fila = try Self.source("Yala/App/Views/Planning/BudgetRowView.swift")
        // Desde el lote 4 de presupuestos 2.4 las dos llamadas pasan además lo gastado aproximado (para el «≈»):
        // se compara con los espacios colapsados porque la llamada ocupa dos líneas.
        let colapsar = { (s: String) in s.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        #expect(colapsar(fila).contains(
            "PrediccionPresupuestoFila(summary: summary, currencyCode: currencyCode, gastadoAproximado: spentApproximateMagnitude)"))
        let detalle = try Self.source("Yala/App/Views/Planning/BudgetDetailView.swift")
        #expect(colapsar(detalle).contains(
            "PrediccionPresupuestoFila( summary: summary, currencyCode: budget.currencyCode, detalle: true, gastadoAproximado: viewModel.spentApproximateMagnitudes[budget.persistentModelID] ?? 0)"))
    }

    /// Lo gastado del presupuesto y su historia salen de la regla de `calculateSpending` (filtro y conversión).
    @Test func laHistoriaDelPresupuesto_usaLaReglaDeLoGastado() throws {
        let entrada = try Self.source("Yala/App/Logic/PrediccionGasto/PrediccionGastoEntrada.swift")
        #expect(entrada.contains("BudgetsViewModel.filterTransactions("))
        #expect(entrada.contains("BudgetsViewModel.budgetAmount("))
    }
}
