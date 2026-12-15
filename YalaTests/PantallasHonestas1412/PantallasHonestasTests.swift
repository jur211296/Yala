//
//  PantallasHonestasTests.swift
//  YalaTests
//
//  Lote del 14-dic-2026 («pantallas que dicen "sin datos" cuando no pudieron leer»):
//  - YAL-440: con la lectura de los movimientos fallida y nada en memoria, Resumen, Tendencias y Distribución enseñan el
//    error con «Reintentar» de Registros, no S/ 0.00 ni «Sin datos aún».
//  - YAL-130: si leer las metas falla, la lista enseña el error con «Reintentar», no «Sin metas».
//  Lo que se ve, en `PantallasHonestasUITests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Pantallas honestas · una lectura fallida no es «sin datos»", .serialized)
@MainActor
struct PantallasHonestasTests {

    // MARK: - YAL-440 · Estadísticas

    @Test func estadisticasEnsenaElErrorSoloSinMovimientosEnMemoria() {
        #expect(DetailContainerViewModel.muestraErrorDeLectura(fallo: true, hayMovimientos: false))
        #expect(!DetailContainerViewModel.muestraErrorDeLectura(fallo: true, hayMovimientos: true),
                "Con los de la carga anterior en memoria se siguen enseñando, como la lista de Registros.")
        #expect(!DetailContainerViewModel.muestraErrorDeLectura(fallo: false, hayMovimientos: false),
                "Leer bien y no tener nada sí es «sin datos».")
    }

    @Test func lasTresPaginasQueCalculanPasanPorElError() throws {
        let vista = Self.codigo(try Self.fuente("Yala/App/Views/Statistics/DetailContainerView.swift"))
        #expect(vista.contains("tab != .records && dataViewModel.showsTransactionsLoadError"),
                "Resumen, Tendencias y Distribución no miran la lectura fallida.")
        #expect(vista.contains("RecordsLoadErrorState(onRetry: { reloadAndRecalculate() })"),
                "El error no reusa el de Registros con «Reintentar».")
        let vm = Self.codigo(try Self.fuente("Yala/App/ViewModels/DetailContainerViewModel.swift"))
        #expect(vm.contains("muestraErrorDeLectura(fallo: transactionsLoadFailed, hayMovimientos: !allTransactions.isEmpty)"))
    }

    // MARK: - YAL-130 · Metas

    private struct LecturaRota: Error {}

    @Test func metasLeidaMalNoEsSinMetas() throws {
        let context = try makeTestContext()
        let rota = MetasServicio.leer(context: context, tablas: { _ in throw LecturaRota() })
        #expect(rota.leyoMal, "Una lectura que lanza tiene que decirlo.")
        #expect(rota.foto.filas.isEmpty)

        // Control: el almacén vacío que se lee bien es «Sin metas», no el error.
        let vacia = MetasServicio.leer(context: context)
        #expect(!vacia.leyoMal)
        #expect(vacia.foto.filas.isEmpty)

        // Y con una meta guardada, la lectura buena la trae.
        context.insert(SavingsGoal(name: "PRUEBA-Viaje", targetAmount: 1_000))
        try context.save()
        let llena = MetasServicio.leer(context: context)
        #expect(!llena.leyoMal)
        #expect(llena.metas.count == 1)
    }

    @Test func laListaDeMetasMiraLaLecturaAntesQueElVacio() throws {
        let vista = Self.codigo(try Self.fuente("Yala/App/Views/Planning/Metas24/MetasListView.swift"))
        let error = try #require(vista.range(of: "if lectura.leyoMal"))
        let vacio = try #require(vista.range(of: "lectura.foto.filas.isEmpty"))
        #expect(error.lowerBound < vacio.lowerBound, "El estado vacío se decide antes que el error.")
        #expect(vista.contains("action: reload"), "«Reintentar» no vuelve a leer.")
    }

    // MARK: - Fuente

    static func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Sin comentarios: documentar el invariante no puede ponerlo en rojo.
    static func codigo(_ texto: String) -> String {
        texto.components(separatedBy: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? linea }
            .joined(separator: "\n")
    }
}
