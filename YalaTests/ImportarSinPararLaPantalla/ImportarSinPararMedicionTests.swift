//
//  ImportarSinPararMedicionTests.swift
//  YalaTests
//
//  Mide cuánto deja quieta la pantalla «Importar» con miles de filas y en qué se va (card YAL-102). Almacén en disco,
//  con los tres ficheros de la app. No afirma tiempos: imprime `MEDIDA-YAL102 …`. Va gateado con `YALA_MEDIR_YAL102=1`
//  (`TEST_RUNNER_YALA_MEDIR_YAL102=1` con xcodebuild) porque con 10.000 filas tarda.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Importar sin parar la pantalla · medición", .serialized)
@MainActor
struct ImportarSinPararMedicionTests {

    nonisolated static var isEnabled: Bool {
        ProcessInfo.processInfo.environment["YALA_MEDIR_YAL102"] == "1"
    }

    /// `PEN` no convierte nada; `USD` convierte cada fila con la tasa de su día.
    @Test(.enabled(if: ImportarSinPararMedicionTests.isEnabled),
          arguments: [3_000, 10_000], ["PEN", "USD"])
    func medir(filas: Int, moneda: String) async throws {
        let banco = try BancoEnDisco(moneda: moneda)
        defer { banco.retirar() }
        let url = try banco.escribirCSV(filas: filas)
        let clock = ContinuousClock()
        let lectura = try clock.measure { _ = try ImportFileReader.readTable(from: url) }

        var tabla: ImportTable?
        let previa = await HiloPrincipal.medir {
            do {
                tabla = try await ImportPreviewService.previewAndTable(
                    of: url, target: .single(banco.cuenta), allowCreatingNewCategories: true,
                    container: banco.context.container).table
            } catch { Issue.record("vista previa: \(error)") }
        }

        // Las fases del camino de una vez, en el contexto principal y sin guardar nada: para saber en qué se va el tiempo.
        let preparada = try #require(tabla)
        var validacion = Duration.zero, conInsercion = Duration.zero, guardado = Duration.zero
        do {
            let aparte = ModelContext(banco.context.container)
            aparte.autosaveEnabled = false
            let local = try #require(try aparte.fetch(FetchDescriptor<Account>()).first)
            validacion = try clock.measure {
                _ = try TransactionCSVImportService.importTable(
                    preparada, destination: .account(local), in: aparte, allowCreatingNewCategories: true,
                    skippingInvalidRows: true, skippingDuplicates: true, insertsTransactions: false)
            }
            conInsercion = try clock.measure {
                _ = try TransactionCSVImportService.importTable(
                    preparada, destination: .account(local), in: aparte, allowCreatingNewCategories: true,
                    skippingInvalidRows: true, skippingDuplicates: true)
            }
            guardado = try clock.measure { try aparte.save() }
            // Se borra lo medido para que el import de verdad encuentre la cuenta vacía.
            let sobrantes = try aparte.fetch(FetchDescriptor<TransactionItem>())
            RelacionesEnLote.soltarAntesDeBorrar(sobrantes)
            for tx in sobrantes { aparte.delete(tx) }
            try aparte.save()
        }

        var creados = 0
        let importar = await HiloPrincipal.medir {
            do {
                creados = try await banco.importarComoLaHoja(url: url, tabla: preparada).createdCount
            } catch { Issue.record("importar: \(error)") }
        }
        #expect(creados == filas)
        // La primera lectura de la pantalla de atrás, con lo importado ya guardado.
        var vistos = 0
        let primeraLectura = clock.measure { vistos = banco.cuenta.transactions?.count ?? 0 }
        #expect(vistos == filas)

        print("MEDIDA-YAL102 filas=\(filas) moneda=\(moneda) lectura=\(HiloPrincipal.Medida.ms(lectura))ms "
              + "validacion=\(HiloPrincipal.Medida.ms(validacion))ms "
              + "insercion=\(HiloPrincipal.Medida.ms(conInsercion - validacion))ms "
              + "guardado=\(HiloPrincipal.Medida.ms(guardado))ms vistaPrevia=\(previa) importar=\(importar) "
              + "primeraLectura=\(HiloPrincipal.Medida.ms(primeraLectura))ms")
    }
}
