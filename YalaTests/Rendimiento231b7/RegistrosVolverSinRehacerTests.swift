//
//  RegistrosVolverSinRehacerTests.swift
//  YalaTests
//
//  Tirones 2.3.1 · 7, traba 4. Volver a Registros rehacía la pasada entera de filtros, agrupación y resumen aunque nada
//  hubiera cambiado. Ahora `RecordsViewModel.applyFiltersInSteps` guarda la firma de lo que publicó
//  (`RegistrosPasadaFirma`) y, con la misma, no repite la pasada.
//
//  Lo que se fija: (1) la segunda pasada sin cambios no se calcula y la lista sigue igual; (2) un cambio llegado de fuera,
//  un filtro, cambios sin guardar o una pasada cortada sí recalculan. Cada caso cuenta con el testigo
//  `pasadasCalculadas`, y el primero lleva su control: sin la firma, la segunda pasada también contaría.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Tirones 2.3.1 · 7 · volver a Registros sin rehacer los filtros", .serialized)
struct RegistrosVolverSinRehacerTests {

    private func conEstadoDeRegistros(_ cuerpo: () async throws -> Void) async rethrows {
        let periodoAnterior = SessionState.shared.selectedPeriod
        let soloGastosAnterior = SessionState.shared.isExpensesOnlyMode
        let busquedaAnterior = SessionState.shared.searchText
        let clave = AppPreferences.Keys.includeGroupTransactionsInFeed
        let incluirAnterior = UserDefaults.standard.object(forKey: clave)
        SessionState.shared.selectedPeriod = .allTime
        SessionState.shared.isExpensesOnlyMode = false
        UserDefaults.standard.set(true, forKey: clave)
        defer {
            SessionState.shared.selectedPeriod = periodoAnterior
            SessionState.shared.isExpensesOnlyMode = soloGastosAnterior
            SessionState.shared.searchText = busquedaAnterior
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

    private func pasada(_ vm: RecordsViewModel, _ e: RegistrosMesesGuardadosTests.Escenario, _ context: ModelContext,
                        sigue: @escaping () -> Bool = { true }) async throws {
        try await vm.applyFiltersInSteps(
            transactions: e.txs, tags: [], context: context, currencyCode: "PEN", converter: Self.conversor,
            cesion: CesionDelHilo(limite: .zero, sigue: sigue)
        )
    }

    @Test("Volver sin cambios no repite la pasada y la lista sigue igual")
    func volverSinCambios_noRepite() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)
            let vm = RecordsViewModel()

            try await pasada(vm, e, context)
            let antes = Self.lista(vm)
            let resumenAntes = vm.recordsSummary
            #expect(vm.pasadasCalculadas == 1)
            #expect(!antes.isEmpty, "control: el escenario tiene registros que enseñar")

            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 1, "la misma firma no recalcula")
            #expect(Self.lista(vm) == antes)
            #expect(vm.recordsSummary == resumenAntes)
        }
    }

    @Test("Un cambio llegado de fuera recalcula")
    func cambioDeFuera_recalcula() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)
            let vm = RecordsViewModel()
            try await pasada(vm, e, context)

            SessionState.shared.incrementDataVersion()
            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 2)
        }
    }

    @Test("Cambiar un filtro de la pantalla recalcula")
    func cambiarFiltro_recalcula() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)
            let vm = RecordsViewModel()
            try await pasada(vm, e, context)

            vm.searchText = "comida"
            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 2, "la búsqueda está en los criterios")

            vm.duplicateModeActive = true
            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 3, "el modo repetidos está en la firma")

            vm.merchantFilter = RecordsMerchantFilter(label: "Tambo", keys: ["tambo"])
            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 4, "el comercio tocado está en la firma")
        }
    }

    @Test("Con cambios sin guardar recalcula")
    func cambiosSinGuardar_recalcula() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)
            let vm = RecordsViewModel()
            try await pasada(vm, e, context)

            e.txs[0].amount = -49
            #expect(context.hasChanges)
            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 2)
            context.rollback()
        }
    }

    @Test("Una pasada cortada no deja firma: la siguiente recalcula")
    func pasadaCortada_noDejaFirma() async throws {
        try await conEstadoDeRegistros {
            let context = try makeTestContext()
            let e = try RegistrosMesesGuardadosTests.escenario(context)
            let vm = RecordsViewModel()
            try await pasada(vm, e, context)

            SessionState.shared.incrementDataVersion()
            await #expect(throws: CancellationError.self) {
                try await pasada(vm, e, context, sigue: { false })
            }
            try await pasada(vm, e, context)
            #expect(vm.pasadasCalculadas == 3, "la cortada contó, pero no publicó ni dejó firma")
        }
    }

    @Test("La regla de saltar: solo con firma publicada, igual y sin cambios sin guardar")
    func reglaDeSaltar() throws {
        let firma = RegistrosPasadaFirma(
            criteria: FilterCriteria(), dataVersion: 1, storeSaves: 2, registros: 3, etiquetas: 0,
            borradoPendiente: [], borradoPendienteParejas: [], incluyeGrupos: true, comercio: nil,
            repetidosActivo: false, repetidosCriterio: RecordsDuplicateLogic.Criteria(amount: true, note: true, subcategory: true, date: true), currencyCode: "PEN"
        )
        let otra = RegistrosPasadaFirma(
            criteria: FilterCriteria(), dataVersion: 1, storeSaves: 3, registros: 3, etiquetas: 0,
            borradoPendiente: [], borradoPendienteParejas: [], incluyeGrupos: true, comercio: nil,
            repetidosActivo: false, repetidosCriterio: RecordsDuplicateLogic.Criteria(amount: true, note: true, subcategory: true, date: true), currencyCode: "PEN"
        )
        #expect(RegistrosPasadaFirma.puedeSaltar(ultima: firma, actual: firma, yaPublicada: true, hayCambiosSinGuardar: false))
        #expect(!RegistrosPasadaFirma.puedeSaltar(ultima: firma, actual: otra, yaPublicada: true, hayCambiosSinGuardar: false))
        #expect(!RegistrosPasadaFirma.puedeSaltar(ultima: nil, actual: firma, yaPublicada: true, hayCambiosSinGuardar: false))
        #expect(!RegistrosPasadaFirma.puedeSaltar(ultima: firma, actual: firma, yaPublicada: false, hayCambiosSinGuardar: false))
        #expect(!RegistrosPasadaFirma.puedeSaltar(ultima: firma, actual: firma, yaPublicada: true, hayCambiosSinGuardar: true))
    }
}
