//
//  SalidaDeLaVueltaSinRestosTests.swift
//  YalaTests
//
//  Lote L21 · «Volver a iCloud sin restos». Casos 1 y 3: lo que el espejo bajó mientras la vuelta esperaba
//  (tickets `reverse-cancel-pushes-what-the-mirror-imported-during-the-wait` y
//  `reverse-mount-can-reimport-a-late-leader-identity`).
//
//  El escenario se arma como lo deja la vuelta en el teléfono: un corpus que el drenaje previo al montaje ya consumió
//  (el cursor apunta ahí), y DESPUÉS, en la ventana del espejo montado, transacciones del espejo (filas ajenas, un valor
//  viejo, una fila re-identificada), una de la reconciliación (la fusión de un duplicado) y una de la persona. El oráculo
//  es el outbox —lo que subiría a la nube— y el store.
//
//  El CONTROL (`sinVentana_…`) es el comportamiento de antes del lote: con la marca apagada el mismo History sube las filas
//  ajenas, el valor viejo y el borrado de la fusión. Es la prueba que reproduce el caso 1 («falla antes»), y la que impide
//  que el caso con la ventana salga verde porque el escenario no tenía nada que subir.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote L21 · la salida de la vuelta a iCloud no sube lo que bajó el espejo", .serialized)
@MainActor
struct SalidaDeLaVueltaSinRestosTests {

    // MARK: - Andamio: tres stores on-disk y un contexto que los abarca (el History es por contenedor)

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SalidaVuelta-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "SV-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "SV-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "SV-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    private let mirrorAuthor = PrivateSignOutExportGateLogic.mirrorAuthorPrefix + ".import"

    private func tx(_ context: ModelContext, amount: Double, syncID: UUID = UUID()) -> TransactionItem {
        let item = TransactionItem(date: fixedDate, amount: amount, currencyCode: "USD")
        item.syncID = syncID
        context.insert(item)
        return item
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>())
    }

    private func cursor(_ context: ModelContext) throws -> SyncCursor {
        try #require(try context.fetch(FetchDescriptor<SyncCursor>()).first)
    }

    private func rows(_ context: ModelContext, syncID: UUID) throws -> Int {
        try context.fetchCount(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.syncID == syncID }))
    }

    /// Lo que deja la vuelta: el corpus de la cuenta ya drenado (subido) y el cursor del pull avanzado.
    private struct Corpus {
        let stale: TransactionItem      // el espejo le pondrá un valor viejo
        let rekeyed: TransactionItem    // el espejo le cambiará la identidad (líder desplazado)
        let loser: TransactionItem      // la fusión de la reconciliación lo borrará
        let leaderIdentity: UUID        // la identidad que el espejo trae
        let cloudIdentity: UUID         // la que la nube conoce para esa misma fila
        let foreignA: UUID
        let foreignB: UUID
        let wait: UUID                  // lo que la persona apunta durante la espera
    }

    private func seedReverseWindow(_ context: ModelContext, engine: CloudSyncEngine) throws -> Corpus {
        let stale = tx(context, amount: -10)
        let cloudIdentity = UUID()
        let rekeyed = tx(context, amount: -20, syncID: cloudIdentity)
        let loser = tx(context, amount: -30)
        try context.save()
        #expect(engine.drainOnce(context: context), "el drenaje previo al montaje")
        // Lo drenado ya subió: el outbox se vacía como tras un push, y el pull iba por el 42.
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            for row in try outbox(context) { context.delete(row) }
            try cursor(context).serverSeqCursor = 42
        }

        // —— La ventana del espejo montado ——
        let leaderIdentity = UUID(), foreignA = UUID(), foreignB = UUID(), wait = UUID()
        context.author = mirrorAuthor
        _ = tx(context, amount: -500, syncID: foreignA)     // filas de otro corpus del mismo Apple ID
        _ = tx(context, amount: -600, syncID: foreignB)
        stale.amount = -11                                    // el valor viejo de iCloud
        rekeyed.syncID = leaderIdentity                       // la identidad del líder que exportó tarde
        try context.save()
        context.author = CloudSyncEngine.reverseReconcileAuthor
        context.delete(loser)                                 // la fusión de un duplicado contra lo que trajo el espejo
        try context.save()
        context.author = nil
        _ = tx(context, amount: -7, syncID: wait)             // la persona apunta un gasto mientras espera
        try context.save()
        return Corpus(stale: stale, rekeyed: rekeyed, loser: loser, leaderIdentity: leaderIdentity, cloudIdentity: cloudIdentity,
                      foreignA: foreignA, foreignB: foreignB, wait: wait)
    }

    // MARK: - 1 · Control: sin la ventana, el mismo History sube lo del espejo (el bug del caso 1)

    @Test("CONTROL · sin la marca de la salida, lo que bajó el espejo y la fusión suben a la nube")
    func sinVentana_loDelEspejoSube() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        engine.mountAttachesMirror = { false }
        let corpus = try seedReverseWindow(context, engine: engine)

        #expect(engine.drainOnce(context: context))
        let ids = Set(try outbox(context).map(\.syncID))
        #expect(ids.contains(corpus.foreignA), "la fila ajena subía como alta")
        #expect(ids.contains(corpus.stale.syncID ?? UUID()), "el valor viejo subía con un HLC fresco")
        #expect(ids.contains(corpus.wait))
        #expect(try outbox(context).contains { $0.opRaw == SyncOutboxOp.tombstone.rawValue },
                "el borrado de la fusión subía y tumbaba la fila buena en la nube")
        #expect(try cursor(context).serverSeqCursor == 42, "y nadie volvía a pedir la versión de la nube")
    }

    // MARK: - 2 · Con la ventana: manda la nube

    @Test("con la marca, solo sube lo de la persona; lo del espejo sale del store y el pull vuelve a 0")
    func conVentana_soloSubeLoDeLaPersona() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        engine.mountAttachesMirror = { false }
        let corpus = try seedReverseWindow(context, engine: engine)
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            try cursor(context).reverseExitWindowOpen = true
        }

        #expect(engine.drainOnce(context: context))

        let pending = try outbox(context)
        #expect(pending.map(\.syncID) == [corpus.wait], "solo el gasto apuntado durante la espera sube")
        #expect(try rows(context, syncID: corpus.foreignA) == 0, "las filas ajenas salen del teléfono")
        #expect(try rows(context, syncID: corpus.foreignB) == 0)
        #expect(try rows(context, syncID: corpus.leaderIdentity) == 0,
                "la fila re-identificada sale: el re-pull la devuelve con la identidad de la nube")
        #expect(try rows(context, syncID: corpus.wait) == 1, "lo de la persona se queda")
        let settled = try #require(engine.lastReverseExitSettlement)
        #expect(settled.skippedTx == 2, "la del espejo y la de la reconciliación")
        #expect(settled.removed == 3, "dos ajenas y la re-identificada")
        let c = try cursor(context)
        #expect(c.serverSeqCursor == 0, "re-pull completo: la nube devuelve su versión de todo")
        #expect(c.reverseExitWindowOpen == false, "la ventana queda asentada")
    }

    @Test("caso 3 · tras asentar, el re-pull de la nube deja UNA fila con su identidad, no dos")
    func conVentana_elRePullNoDuplicaLaFilaReidentificada() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        engine.mountAttachesMirror = { false }
        let corpus = try seedReverseWindow(context, engine: engine)
        let cloudIdentity = corpus.cloudIdentity
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            try cursor(context).reverseExitWindowOpen = true
        }
        #expect(engine.drainOnce(context: context))

        // El re-pull baja la fila con la identidad de la nube.
        let page = PulledPage(deltas: [PulledDelta(
            entityType: EntityApplyMap.transactionItem.table, syncID: cloudIdentity, op: .upsert,
            fields: [:], fieldHlcs: [:], hlc: "", serverSeq: 1, schemaVersion: 1, rawDelta: "")], maxServerSeq: 1)
        #expect(engine.applyPage(page, context: context, now: fixedDate))
        #expect(try rows(context, syncID: cloudIdentity) == 1)
        #expect(try rows(context, syncID: corpus.leaderIdentity) == 0, "sin la copia con la identidad del líder al lado")
    }

    @Test("con el espejo aún montado en este proceso, el drain no consume la ventana")
    func conVentanaYEspejoMontado_esperaAlRelanzamiento() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        engine.mountAttachesMirror = { false }
        let corpus = try seedReverseWindow(context, engine: engine)
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            try cursor(context).reverseExitWindowOpen = true
        }
        let tokenBefore = try cursor(context).historyTokenData
        engine.mountAttachesMirror = { true }

        #expect(engine.drainOnce(context: context) == false, "no terminó: espera a relanzar")
        #expect(try outbox(context).isEmpty, "no sube nada")
        #expect(try rows(context, syncID: corpus.foreignA) == 1, "ni saca nada del store")
        let c = try cursor(context)
        #expect(c.reverseExitWindowOpen, "la ventana sigue abierta")
        #expect(c.historyTokenData == tokenBefore, "y el token no se mueve")

        // Tras relanzar sin espejo, la misma ventana se asienta.
        engine.mountAttachesMirror = { false }
        #expect(engine.drainOnce(context: context))
        #expect(try outbox(context).map(\.syncID) == [corpus.wait])
    }

    @Test("una edición de la persona sobre una fila que trajo el espejo no sube a medias")
    func edicionSobreUnaFilaDelEspejo_noSube() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        engine.mountAttachesMirror = { false }
        try context.save()
        #expect(engine.drainOnce(context: context))
        let foreign = UUID()
        context.author = mirrorAuthor
        let row = tx(context, amount: -50, syncID: foreign)
        try context.save()
        context.author = nil
        row.amount = -55
        try context.save()
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            try cursor(context).reverseExitWindowOpen = true
        }

        #expect(engine.drainOnce(context: context))
        #expect(try outbox(context).isEmpty)
        #expect(try rows(context, syncID: foreign) == 0)
    }

    @Test("con más filas del espejo que el techo del índice, solo salen las del espejo: lo de la cuenta se queda")
    func muchasFilasDelEspejo_noSeLlevanLaTabla() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        engine.mountAttachesMirror = { false }
        let mine = (0..<3).map { _ in UUID() }
        for id in mine { _ = tx(context, amount: -9, syncID: id) }
        try context.save()
        #expect(engine.drainOnce(context: context))
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            for row in try outbox(context) { context.delete(row) }
        }
        let foreignCount = CloudSyncEngine.drainIndexRowsCeiling + 1   // el índice lee la tabla entera por encima
        context.author = mirrorAuthor
        for _ in 0..<foreignCount { _ = tx(context, amount: -1) }
        try context.save()
        context.author = nil
        try engine.saveWithAuthor(context, CloudSyncEngine.outboxSaveAuthor) {
            try cursor(context).reverseExitWindowOpen = true
        }

        #expect(engine.drainOnce(context: context))
        for id in mine { #expect(try rows(context, syncID: id) == 1, "lo de la cuenta no sale del teléfono") }
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == mine.count)
        #expect(engine.lastReverseExitSettlement?.removed == foreignCount)
        #expect(try outbox(context).isEmpty)
    }

    // MARK: - 3 · Fuera de una salida nada cambia

    @Test("sin salida, la reconciliación y el espejo se traducen como siempre (la ida no cambia)")
    func sinVentana_elAutorDeLaReconciliacionSeTraduce() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        context.author = CloudSyncEngine.reverseReconcileAuthor
        let item = tx(context, amount: -3)
        try context.save()
        context.author = nil
        #expect(engine.drainOnce(context: context))
        #expect(try outbox(context).map(\.syncID) == [item.syncID].compactMap { $0 })
        #expect(engine.lastReverseExitSettlement == nil)
    }

    // MARK: - 4 · El plan, en puro

    @Test("solo el espejo y la reconciliación son ajenos; el resto de autores, no")
    func autoresAjenos() {
        #expect(CloudSyncEngine.isReverseExitForeignAuthor(mirrorAuthor))
        #expect(CloudSyncEngine.isReverseExitForeignAuthor(PrivateSignOutExportGateLogic.mirrorAuthorPrefix))
        #expect(CloudSyncEngine.isReverseExitForeignAuthor(CloudSyncEngine.reverseReconcileAuthor))
        #expect(CloudSyncEngine.isReverseExitForeignAuthor(nil) == false)
        #expect(CloudSyncEngine.isReverseExitForeignAuthor(CloudSyncEngine.outboxSaveAuthor) == false)
        #expect(CloudSyncEngine.isReverseExitForeignAuthor(PrivateSignOutExportGateLogic.appMaintenanceAuthor) == false)
    }
}
