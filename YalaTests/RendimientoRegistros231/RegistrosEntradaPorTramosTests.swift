//
//  RegistrosEntradaPorTramosTests.swift
//  YalaTests
//
//  Tirones de 2.3.1, encargo 3. Entrar en Registros filtraba, agrupaba y resumía todo de una vez dentro del `onAppear`
//  (178 ms con 3.100 registros en el iPhone 14). Ahora la pasada va por tramos que ceden el hilo
//  (`RecordsViewModel.applyFiltersInSteps`, con `CesionDelHilo`).
//
//  Lo que se fija: (1) el resultado por tramos es el de `applyFilters` (lista, resumen del hero y lista por meses), aunque
//  ceda en cada paso; (2) cortada a medias, no publica nada: la pantalla sigue con lo de antes.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Tirones 2.3.1 · Registros · entrada por tramos", .serialized)
struct RegistrosEntradaPorTramosTests {

    /// Estado global del que depende la pasada, fijado y restaurado.
    private func conEstadoDeRegistros(_ cuerpo: () async throws -> Void) async rethrows {
        let periodoAnterior = SessionState.shared.selectedPeriod
        let soloGastosAnterior = SessionState.shared.isExpensesOnlyMode
        let clave = AppPreferences.Keys.includeGroupTransactionsInFeed
        let incluirAnterior = UserDefaults.standard.object(forKey: clave)
        SessionState.shared.selectedPeriod = .allTime
        SessionState.shared.isExpensesOnlyMode = false
        UserDefaults.standard.set(true, forKey: clave)
        defer {
            SessionState.shared.selectedPeriod = periodoAnterior
            SessionState.shared.isExpensesOnlyMode = soloGastosAnterior
            if let incluirAnterior {
                UserDefaults.standard.set(incluirAnterior, forKey: clave)
            } else {
                UserDefaults.standard.removeObject(forKey: clave)
            }
        }
        try await cuerpo()
    }

    private static let conversor = RegistrosMesesGuardadosTests.conversor

    private static func lista(_ vm: RecordsViewModel) -> [String] {
        vm.groupedRecords.map { grupo in
            "\(grupo.date.timeIntervalSince1970):" + grupo.records.map { String(format: "%.2f", $0.amount) }.joined(separator: ",")
        }
    }

    @Test("Por tramos, el mismo resultado que de una vez, aunque ceda en cada paso")
    func porTramos_igualQueDeUnaVez() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)

            let deUnaVez = RecordsViewModel()
            deUnaVez.applyFilters(
                transactions: e.txs, accounts: e.cuentas, categories: [], tags: [], context: context,
                currencyCode: "PEN", converter: Self.conversor
            )

            let porTramos = RecordsViewModel()
            let cesion = CesionDelHilo(limite: .zero, sigue: { true })
            try await porTramos.applyFiltersInSteps(
                transactions: e.txs, tags: [], context: context, currencyCode: "PEN", converter: Self.conversor,
                cesion: cesion
            )

            #expect(cesion.cesiones >= 2, "con límite cero tiene que ceder entre tramos")
            #expect(porTramos.hasAppliedFilters)
            #expect(Self.lista(porTramos) == Self.lista(deUnaVez))
            #expect(porTramos.recordsSummary == deUnaVez.recordsSummary)
            #expect(
                RegistrosMesesGuardadosTests.resumen(porTramos.monthSections(currencyCode: "PEN", converter: Self.conversor))
                    == RegistrosMesesGuardadosTests.resumen(deUnaVez.monthSections(currencyCode: "PEN", converter: Self.conversor))
            )
            #expect(porTramos.monthSectionsComputations == 0, "la pasada por tramos también deja hecha la lista por meses")
        }
    }

    @Test("Cortada a medias, no publica nada")
    func cortada_noPublica() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)
            let vm = RecordsViewModel()
            let cesion = CesionDelHilo(limite: .zero, sigue: { false })

            await #expect(throws: CancellationError.self) {
                try await vm.applyFiltersInSteps(
                    transactions: e.txs, tags: [], context: context, currencyCode: "PEN", converter: Self.conversor,
                    cesion: cesion
                )
            }
            #expect(vm.groupedRecords.isEmpty)
            #expect(!vm.hasAppliedFilters, "el esqueleto sigue: nada se dio por filtrado")
        }
    }
}
