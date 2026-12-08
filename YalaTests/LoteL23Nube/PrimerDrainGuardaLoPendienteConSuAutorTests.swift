//
//  PrimerDrainGuardaLoPendienteConSuAutorTests.swift
//  YalaTests / LoteL23Nube
//
//  Card «La primera vez que arranca la nube en un teléfono, un cambio tuyo a medio guardar podría no subir nunca»
//  (ticket `first-drain-cursor-creation-saves-pending-edits-under-the-engine-author`).
//
//  El primer drain de la instalación crea el `SyncCursor` y lo guarda con el autor del motor. Ese save se llevaba TODO lo
//  pendiente del contexto compartido bajo esa firma, y el drain descarta por eco lo que la lleva: el cambio de la persona
//  no llegaba al outbox. Medido aquí: un movimiento insertado y sin guardar en el contexto con el que corre el primer drain.
//
//  Mutante: quitar el `if context.hasChanges { try context.save() }` de `loadOrCreateCursor` deja el outbox en 0.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("L23 · el primer drain no se lleva lo pendiente con la firma del motor", .serialized)
@MainActor
struct PrimerDrainGuardaLoPendienteConSuAutorTests {

    @Test func primerDrain_conUnMovimientoSinGuardar_loSubeAlOutbox() throws {
        let dir = LoteL23NubeStores.freshDir("cursor"); defer { discardTestStoreDirectory(dir) }
        let context = try LoteL23NubeStores.makeContext(dir)
        #expect(try context.fetch(FetchDescriptor<SyncCursor>()).isEmpty, "precondición: primer drain de la instalación")

        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: 42, currencyCode: "USD")
        tx.createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        context.insert(tx)
        #expect(context.hasChanges, "precondición: el cambio está a medio guardar cuando arranca el drain")

        let engine = CloudSyncEngine()
        #expect(engine.drainOnce(context: context))

        let rows = try LoteL23NubeStores.transactionRows(context)
        #expect(rows.count == 1, "el movimiento pendiente sube: no queda firmado como del motor")
        #expect(rows.first?.syncID == tx.syncID)
    }

    /// Control: con el cursor ya creado, lo pendiente siempre se guardó con su autor (el barrido del paso 2): sube.
    @Test func conElCursorYaCreado_elMovimientoSinGuardarTambienSube() throws {
        let dir = LoteL23NubeStores.freshDir("cursor-ctl"); defer { discardTestStoreDirectory(dir) }
        let context = try LoteL23NubeStores.makeContext(dir)
        let engine = CloudSyncEngine()
        #expect(engine.drainOnce(context: context))

        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: 7, currencyCode: "USD")
        context.insert(tx)
        #expect(engine.drainOnce(context: context))
        #expect(try LoteL23NubeStores.transactionRows(context).count == 1)
    }
}
