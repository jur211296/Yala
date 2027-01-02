//
//  EliminarConDevolucionesTests.swift
//  YalaTests / DevolucionesEEdicion
//
//  Eliminar, deshacer y editar en lote un gasto con devoluciones (propuesta E, pieza 9, YAL-928). Cada caso mira lo mismo: el
//  dinero de la cuenta y «mi parte».
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · eliminar, deshacer y editar en lote", .serialized)
struct EliminarConDevolucionesTests {

    private typealias Escenario = MiParteDelGastoTests.Escenario
    private let reloj = ManualBatchTimer()
    private func dia(_ mes: Int, _ dia: Int) -> Date { MiParteDelGastoTests.dia(2026, mes, dia) }

    /// 100 pagados, 30, 30 y 25 devueltos: mi parte, 15. El aviso de «Eliminaste…» no vence solo: cada caso lo deshace o lo deja
    /// vencer.
    private func cena() throws -> (e: Escenario, gasto: TransactionItem, yapes: [TransactionItem]) {
        let e = try Escenario()
        let pending = RecordPendingDeletion.shared
        pending.undoAll()
        pending.batchSleep = { [reloj] in try await reloj.sleep($0) }
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1), bolsa: "b")
        gasto.note = "Cena con amigos"
        let yapes = [30.0, 30, 25].enumerated().map { e.tx($1, e.restaurantes, dia(3, $0 + 2), bolsa: "b") }
        try e.context.save()
        return (e, gasto, yapes)
    }

    private func restaurar() {
        let pending = RecordPendingDeletion.shared
        pending.undoAll()
        pending.batchSleep = { try await Task.sleep(for: $0) }
    }

    /// Se acaba el tiempo de «Deshacer»: lo que esperaba se borra.
    private func vencer() async {
        #expect(await reloj.settle { reloj.pendingCount == 1 })
        reloj.fireAll()
        #expect(await reloj.settle { RecordPendingDeletion.shared.pendingIDs.isEmpty })
    }

    private func vivas(_ e: Escenario) throws -> [TransactionItem] {
        try e.context.fetch(FetchDescriptor<TransactionItem>())
    }

    private func saldo(_ e: Escenario) throws -> Double { try vivas(e).reduce(0) { $0 + $1.amount } }

    private func miParte(_ e: Escenario, _ gasto: TransactionItem) throws -> Double? {
        UnionDelGasto(filas: try vivas(e).filter { $0.refundBagID == "b" })?
            .papel(de: gasto, converter: MiParteDelGastoTests.Cambio())?.cifras?.resumen.miParte
    }

    private func modelo(_ elegidos: [TransactionItem]) -> RecordsViewModel {
        let vm = RecordsViewModel()
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(elegidos.map(\.persistentModelID))
        return vm
    }

    // MARK: - La pregunta

    @Test("Solo pregunta si alguna devolución se quedaría sin su gasto")
    func cuandoPregunta() throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let pregunta = try #require(DevolucionesAlEliminar.medir([gasto], context: e.context))
        #expect(pregunta == DevolucionesAlEliminar(cuantas: 3, subcategoria: L10n.Subcategory.refunds))
        #expect(pregunta.mensaje.contains("3") && !pregunta.enLote)
        #expect(DevolucionesAlEliminar.medir([gasto, yapes[0]], context: e.context)?.cuantas == 2)
        #expect(DevolucionesAlEliminar.medir([gasto] + yapes, context: e.context) == nil)
        #expect(DevolucionesAlEliminar.medir([yapes[0]], context: e.context) == nil, "eliminar una devolución no pregunta")
        let suelto = e.tx(-20, e.otra, dia(3, 9))
        #expect(DevolucionesAlEliminar.medir([suelto], context: e.context) == nil)
    }

    // MARK: - Un gasto

    @Test("Eliminar solo el gasto: las devoluciones quedan como ingreso en «Reembolsos» y «Deshacer» las une otra vez")
    func soloElGasto_yDeshacer() throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let vm = RecordsViewModel()
        vm.deleteOpenRecord(gasto, context: e.context, alcance: .soloElGasto, undoName: "Cena")
        #expect(RecordPendingDeletion.shared.pendingIDs.count == 1)
        #expect(yapes.allSatisfy { $0.refundBagID == nil && $0.subcategory === e.reembolsos })

        RecordPendingDeletion.shared.undoAll()
        #expect(yapes.allSatisfy { $0.refundBagID == "b" && $0.subcategory === e.restaurantes })
        #expect(try miParte(e, gasto) == 15)
        #expect(try saldo(e) == -15)
        #expect(!e.context.hasChanges)
    }

    @Test("Eliminar solo el gasto, sin deshacer: se va el gasto y el dinero devuelto se queda")
    func soloElGasto_alVencer() async throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        RecordsViewModel().deleteOpenRecord(gasto, context: e.context, alcance: .soloElGasto, undoName: "Cena")
        await vencer()
        let quedan = try vivas(e)
        #expect(Set(quedan.map(\.persistentModelID)) == Set(yapes.map(\.persistentModelID)))
        #expect(quedan.allSatisfy { $0.refundBagID == nil && $0.subcategory === e.reembolsos })
        #expect(try saldo(e) == 85)
    }

    @Test("Eliminar todo se lleva el gasto y sus devoluciones, y «Deshacer» devuelve los cuatro")
    func conSusDevoluciones() async throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let otro = e.tx(-20, e.otra, dia(3, 9))
        let vm = RecordsViewModel()
        vm.deleteOpenRecord(gasto, context: e.context, alcance: .conSusDevoluciones, undoName: "Cena")
        #expect(RecordPendingDeletion.shared.pendingIDs.count == 4)
        #expect(yapes.allSatisfy { $0.refundBagID == "b" }, "no se tocan hasta que vence")
        RecordPendingDeletion.shared.undoAll()
        #expect(try miParte(e, gasto) == 15)

        vm.deleteOpenRecord(gasto, context: e.context, alcance: .conSusDevoluciones, undoName: "Cena")
        await vencer()
        #expect(try vivas(e).map(\.persistentModelID) == [otro.persistentModelID])
    }

    @Test("Eliminar una devolución devuelve ese monto a «mi parte», y «Deshacer» la trae")
    func unaDevolucion() async throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let vm = RecordsViewModel()
        vm.deleteOpenRecord(yapes[2], context: e.context, undoName: "Marta")
        #expect(RecordPendingDeletion.shared.visible(yapes).count == 2)
        RecordPendingDeletion.shared.undoAll()
        #expect(try miParte(e, gasto) == 15)

        vm.deleteOpenRecord(yapes[2], context: e.context, undoName: "Marta")
        await vencer()
        #expect(try miParte(e, gasto) == 40)
        #expect(try saldo(e) == -40)
        #expect(gasto.amount == -100)
    }

    @Test("«Deshacer» no pisa la devolución que alguien cambió en esos segundos")
    func deshacer_respetaLoCambiado() throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        RecordsViewModel().deleteOpenRecord(gasto, context: e.context, undoName: "Cena")
        yapes[0].subcategory = e.sueldo
        yapes[0].category = e.sueldo.category
        try e.context.save()
        RecordPendingDeletion.shared.undoAll()
        #expect(yapes[0].refundBagID == nil && yapes[0].subcategory === e.sueldo)
        #expect(try miParte(e, gasto) == 45)
        #expect(try saldo(e) == -15)
    }

    @Test("Buscar elimina en el acto, de las dos formas")
    func enElActo() throws {
        defer { restaurar() }
        var (e, gasto, yapes) = try cena()
        RecordsViewModel().deleteRecord(gasto, alcance: .soloElGasto, context: e.context)
        #expect(try vivas(e).count == 3)
        #expect(yapes.allSatisfy { $0.refundBagID == nil && $0.subcategory === e.reembolsos })
        (e, gasto, yapes) = try cena()
        RecordsViewModel().deleteRecord(gasto, alcance: .conSusDevoluciones, context: e.context)
        #expect(try vivas(e).isEmpty)
    }

    // MARK: - Lo elegido

    @Test("En lote: solo lo elegido suelta las demás; también las devoluciones se las lleva")
    func enLote() async throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let taxi = e.tx(-20, e.otra, dia(3, 9))
        try e.context.save()
        let vm = modelo([gasto, taxi, yapes[0]])
        vm.prepareBulkDelete(context: e.context)
        #expect(vm.bulkDeleteRefunds?.cuantas == 2 && vm.bulkDeleteRefunds?.enLote == true)

        vm.deleteSelected(context: e.context)
        #expect(RecordPendingDeletion.shared.pendingIDs.count == 3)
        #expect(yapes[0].refundBagID == "b", "la elegida se va con su gasto: no se suelta")
        #expect(yapes[1].refundBagID == nil && yapes[2].refundBagID == nil)
        RecordPendingDeletion.shared.undoAll()
        #expect(try miParte(e, gasto) == 15)

        modelo([gasto, taxi]).deleteSelected(context: e.context, alcance: .conSusDevoluciones)
        #expect(RecordPendingDeletion.shared.pendingIDs.count == 5)
        await vencer()
        #expect(try vivas(e).isEmpty)
    }

    // MARK: - Editar en lote

    @Test("Cambiar la categoría del gasto en lote se lleva sus devoluciones, y «Deshacer» las devuelve")
    func editarEnLote() throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let taxi = e.tx(-20, e.restaurantes, dia(3, 9))
        try e.context.save()
        let vm = modelo([gasto, taxi])
        var cambios = BulkEditChanges()
        cambios.subcategory = e.otra
        #expect(vm.applyBulkEdit(cambios, context: e.context))
        #expect(([gasto, taxi] + yapes).allSatisfy { $0.subcategory === e.otra && $0.category === e.otra.category })
        #expect(try miParte(e, gasto) == 15)

        let deshacer = try #require(vm.lastBulkEditUndo)
        deshacer.restore(context: e.context)
        #expect(([gasto, taxi] + yapes).allSatisfy { $0.subcategory === e.restaurantes })
        #expect(yapes.allSatisfy { $0.refundBagID == "b" })
        #expect(try miParte(e, gasto) == 15 && saldo(e) == -35)
    }

    @Test("Deshacer en lote: si el gasto cambió en esos segundos, sus devoluciones se quedan con la categoría del gasto")
    func deshacerEnLote_conElGastoCambiado() throws {
        let (e, gasto, yapes) = try cena()
        let vm = modelo([gasto])
        var cambios = BulkEditChanges()
        cambios.subcategory = e.otra
        #expect(vm.applyBulkEdit(cambios, context: e.context))
        gasto.note = "Otra nota"
        try e.context.save()
        try #require(vm.lastBulkEditUndo).restore(context: e.context)
        #expect(gasto.subcategory === e.otra)
        #expect(yapes.allSatisfy { $0.subcategory === e.otra && $0.refundBagID == "b" })
    }

    @Test("Un pago planificado que se borra con «Deshacer» suelta sus devoluciones mientras espera y las recupera")
    func pagoPlanificado() throws {
        let (e, gasto, yapes) = try cena()
        defer { restaurar() }
        let pagos = ScheduledPaymentsViewModel()
        pagos.setContext(e.context)
        pagos.requestDeleteUnpaidRecords([(gasto.persistentModelID, nil, "Internet")], refresh: {})
        #expect(yapes.allSatisfy { $0.refundBagID == nil && $0.subcategory === e.reembolsos })
        RecordPendingDeletion.shared.undoAll()
        #expect(try miParte(e, gasto) == 15)
    }

    @Test("Una devolución elegida sin su gasto conserva la categoría; sin gasto a la vista, sí se cambia")
    func editarSoloLaDevolucion() throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let suelta = e.tx(40, e.restaurantes, dia(3, 9), bolsa: "huerfana")
        try e.context.save()
        let vm = modelo([yapes[0], suelta])
        #expect(vm.refundsKeepingCategory(context: e.context) == 1)
        vm.updateSubcategory(e.otra, ids: vm.selectedRecordIDs, context: e.context)
        #expect(yapes[0].subcategory === e.restaurantes && gasto.subcategory === e.restaurantes)
        #expect(suelta.subcategory === e.otra && suelta.refundBagID == "huerfana")
    }

    // MARK: - Cuentas y huérfanos

    @Test("Eliminar la cuenta del gasto con sus registros deja la devolución de otra cuenta en «Reembolsos»")
    func eliminarCuenta() throws {
        defer { restaurar() }
        let (e, _, yapes) = try cena()
        let yape = makeTestAccount(context: e.context, name: "Yape")
        yapes[0].account = yape
        try e.context.save()
        let suyos = try AccountRemovalService.inventory(of: e.bcp, context: e.context).transactions
        #expect(suyos.count == 3)
        try AccountRemovalService.deleteRecords(
            of: e.bcp, confirmedTransactionIDs: Set(suyos.map(\.persistentModelID)), context: e.context
        ) { cuenta in
            e.context.delete(cuenta)
            try e.context.save()
        }
        #expect(try vivas(e).map(\.persistentModelID) == [yapes[0].persistentModelID])
        #expect(yapes[0].amount == 30 && yapes[0].refundBagID == nil && yapes[0].subcategory === e.reembolsos)
        #expect(yapes[0].account === yape)
    }

    @Test("Mover los registros sin cuenta conserva la unión, también la de un gasto que aún no llegó")
    func huerfanos() async throws {
        defer { restaurar() }
        let (e, gasto, yapes) = try cena()
        let sinGasto = e.tx(40, e.restaurantes, dia(3, 9), bolsa: "aun-no-llega")
        for fila in [gasto, yapes[1], sinGasto] { fila.account = nil }
        try e.context.save()
        let ids = Set([gasto, yapes[1], sinGasto].map(\.persistentModelID))
        let movidos = try await OrphanedRecordsService.move(ids, to: e.bcp, context: e.context)
        #expect(movidos == 3)
        #expect(try miParte(e, gasto) == 15 && saldo(e) == 25)
        #expect(sinGasto.refundBagID == "aun-no-llega" && sinGasto.amount == 40)
        #expect(try vivas(e).allSatisfy { $0.account === e.bcp })
    }

    // MARK: - Textos

    @Test("Los textos están en los 16 idiomas", arguments: [
        "eliminar.una", "eliminar.varias %d", "eliminar.lote.una", "eliminar.lote.varias %d", "eliminar.queda %@",
        "eliminar.queda.sinCategoria", "eliminar.lote.queda %@", "eliminar.lote.queda.sinCategoria", "eliminar.soloGasto",
        "eliminar.soloElegidos", "eliminar.todo", "editar.una", "editar.varias %d", "csv.titulo", "csv.detalle",
    ])
    func textos(_ clave: String) throws {
        let idiomas = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let ruta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
            let texto = try #require(Bundle(path: ruta)).localizedString(
                forKey: "devolucion.\(clave)", value: "FALTA", table: "DevolucionesEEditarEliminarIphone")
            #expect(texto != "FALTA", "\(idioma): \(clave)")
            #expect(texto.filter { $0 == "%" }.count == clave.filter { $0 == "%" }.count, "\(idioma): \(clave)")
        }
    }
}
