//
//  RecuentoSinCongelarTests.swift
//  YalaTests / CierreSesion231
//
//  Lote «cierre de sesión y pruebas» de 2.3.1, card «Cerrar sesión congela Yala mientras cuenta los cambios que faltan
//  subir a iCloud». El recuento de lo pendiente leía el historial ENTERO en el hilo principal en cada vuelta de la espera
//  del cierre privado: la app dejaba de responder segundos (más de 30 en el CI). Ahora el grueso lo lee
//  `PersonalExportPendingCounter.scanHistory` en otro hilo, y en el principal solo se lee lo que llegó después.
//
//  Tres cosas que se fijan aquí, sobre HISTORIAL REAL (andamio on-disk de `PersonalExportPendingCounterTests`):
//   1. el recuento con la lectura de fondo da EXACTAMENTE lo mismo que la lectura entera, también con escrituras que
//      llegan después de la lectura de fondo y con un ancla que cambia;
//   2. con un historial grande, contar es corto y el hilo principal queda libre (YAL-488, 16-dic-2026);
//   3. el nombre de cada atributo se averigua una vez, no una por cambio: era lo que hacía crecer la lectura.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Cierre de sesión 2.3.1 · el recuento de cambios sin subir no congela Yala", .serialized)
@MainActor
struct RecuentoSinCongelarTests {

    // MARK: - Andamio (el de `PersonalExportPendingCounterTests`: tres stores on-disk y un contexto que los abarca)

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecuentoSinCongelar-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "RS-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "RS-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "RS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    @discardableResult
    private func insertTxs(_ context: ModelContext, count: Int, amount: Double = -12) throws -> [TransactionItem] {
        let items = (0..<count).map { index in
            TransactionItem(date: fixedDate, amount: amount - Double(index), currencyCode: "USD")
        }
        items.forEach { context.insert($0) }
        try context.save()
        return items
    }

    /// El recuento entero, como antes del arreglo.
    private func fullCount(_ context: ModelContext, anchor: Date?) -> Int? {
        PersonalExportPendingCounter.pendingChangeCount(context: context, confirmedExportStart: anchor)
    }

    /// La lectura de fondo, como la hace hoy el cierre.
    private func scan(_ context: ModelContext, anchor: Date?) async -> PersonalExportPendingCounter.HistoryScan? {
        await PersonalExportPendingCounter.scanHistory(
            container: context.container, confirmedExportStart: anchor,
            personalEntityNames: CloudSyncEngine.personalStoreEntityNames)
    }

    /// El recuento en el hilo principal con la lectura de fondo: solo lo nuevo.
    private func countSince(_ context: ModelContext, anchor: Date?,
                            _ scan: PersonalExportPendingCounter.HistoryScan?) -> Int? {
        PersonalExportPendingCounter.pendingChangeCount(context: context, confirmedExportStart: anchor, since: scan)
    }

    /// Un historial con todo lo que el contador distingue: altas, cambios, borrados, lo que bajó del espejo y lo que borró
    /// el mantenimiento de la app.
    private func seedMixedHistory(_ context: ModelContext) throws -> [TransactionItem] {
        let local = try insertTxs(context, count: 6)
        local[0].amount = -99
        try context.save()
        context.delete(local[1])
        try context.save()
        context.author = PrivateSignOutExportGateLogic.mirrorAuthorPrefix + ".import"
        try insertTxs(context, count: 3, amount: -5)
        context.author = PrivateSignOutExportGateLogic.appMaintenanceAuthor
        context.delete(local[2])
        try context.save()
        context.author = nil
        return local
    }

    // MARK: - 1 · Cuenta lo mismo

    @Test("con la lectura de fondo da lo mismo que la lectura entera, también con lo que llega después")
    func scanPlusDelta_countsTheSameAsTheFullRead() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let local = try seedMixedHistory(context)
        let anchor = Date.distantPast

        let full = try #require(fullCount(context, anchor: anchor))
        #expect(full > 0, "el escenario tiene que dejar algo pendiente, o la igualdad no mide nada")
        let base = try #require(await scan(context, anchor: anchor))
        #expect(countSince(context, anchor: anchor, base) == full)

        // Lo que llega DESPUÉS de la lectura de fondo: un alta, un cambio y un borrado de objetos de antes.
        try insertTxs(context, count: 2, amount: -40)
        local[3].amount = -77
        context.delete(local[4])
        try context.save()
        let fullAfter = try #require(fullCount(context, anchor: anchor))
        #expect(fullAfter != full, "el control: las escrituras nuevas tienen que cambiar la cifra")
        #expect(countSince(context, anchor: anchor, base) == fullAfter)
    }

    @Test("sin ancla, el «no se puede dar un número» y el cero honesto salen igual")
    func withoutAnchor_unknownAndZero_matchTheFullRead() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        context.author = PrivateSignOutExportGateLogic.mirrorAuthorPrefix + ".import"
        try insertTxs(context, count: 4)
        context.author = nil
        #expect(fullCount(context, anchor: nil) == 0)
        let base = try #require(await scan(context, anchor: nil))
        #expect(countSince(context, anchor: nil, base) == 0)

        try insertTxs(context, count: 1)
        #expect(fullCount(context, anchor: nil) == nil)
        #expect(countSince(context, anchor: nil, base) == nil)
    }

    @Test("una lectura de fondo hecha con otra ancla no se usa: se cuenta con la de ahora")
    func scanOfAnotherAnchor_isIgnored() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        try insertTxs(context, count: 5)
        let base = try #require(await scan(context, anchor: .distantPast))
        try await Task.sleep(for: .milliseconds(20))
        let all = try context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>())
        let newAnchor = try #require(all.map(\.timestamp).max()).addingTimeInterval(0.010)
        try await Task.sleep(for: .milliseconds(20))
        try insertTxs(context, count: 1)
        let full = try #require(fullCount(context, anchor: newAnchor))
        #expect(full == 1, "con el ancla nueva solo cuenta lo de después")
        #expect(countSince(context, anchor: newAnchor, base) == full,
                "la lectura de la otra ancla contaría también las cinco de antes")
    }

    @Test("MUTACIÓN: si la hora del sistema saltó desde la lectura de fondo, esa lectura no se usa y se lee entero")
    func scanAfterAClockJump_isIgnored() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        try insertTxs(context, count: 3)
        let real = try #require(await scan(context, anchor: .distantPast))
        try insertTxs(context, count: 2)
        let full = try #require(fullCount(context, anchor: .distantPast))
        #expect(full == 5)
        // Una lectura cuyo tramo empezaría en el futuro: usada, deja fuera las dos altas de después. Es lo que pasaría con
        // un guardado fechado antes del corte por un reloj que retrocedió.
        func fabricated(wallStart: Date) -> PersonalExportPendingCounter.HistoryScan {
            PersonalExportPendingCounter.HistoryScan(
                confirmedExportStart: .distantPast, deltaFrom: Date().addingTimeInterval(3_600), tally: real.tally,
                wallStart: wallStart, monotonicStart: real.monotonicStart)
        }
        // Control: con la hora estable la lectura se usa, y se pierden las dos altas (la fabricación discrimina).
        #expect(countSince(context, anchor: .distantPast, fabricated(wallStart: real.wallStart)) == 3)
        // La hora del sistema 30 s por detrás de la monotónica: la lectura se descarta y se cuenta todo.
        #expect(countSince(context, anchor: .distantPast, fabricated(wallStart: real.wallStart.addingTimeInterval(30))) == full)
        #expect(!fabricated(wallStart: real.wallStart.addingTimeInterval(30)).clockHeldSteady())
        #expect(real.clockHeldSteady())
    }

    // MARK: - 2 · El hilo principal queda libre

    @Test("con un historial grande, el hilo principal no se queda bloqueado mientras se cuenta")
    func largeHistory_mainThreadStaysFree() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        // Un historial grande: 6.000 altas en 300 guardados, y la mitad cambiada después.
        var items: [TransactionItem] = []
        for _ in 0..<300 { items += try insertTxs(context, count: 20) }
        for item in items.prefix(3_000) { item.amount -= 1 }
        try context.save()
        let anchor = Date.distantPast

        // La lectura entera en el hilo principal: es lo que corre si la de fondo no sirve.
        let fullStart = ContinuousClock.now
        let full = fullCount(context, anchor: anchor)
        let fullBlock = ContinuousClock.now - fullStart

        // Hoy: mientras la lectura de fondo corre, un latido del hilo principal cada 5 ms mide cuánto se queda sin responder.
        let beat = Heartbeat()
        let ticker = Task { @MainActor in await beat.run() }
        let base = await scan(context, anchor: anchor)
        beat.stop()
        await ticker.value
        let deltaStart = ContinuousClock.now
        let counted = countSince(context, anchor: anchor, base)
        let deltaBlock = ContinuousClock.now - deltaStart

        // Informativo: cuánto del coste es traer el historial y cuánto recorrer sus cambios.
        let fetchStart = ContinuousClock.now
        let fetched = try PersonalExportPendingCounter.fetchTransactions(context: context, after: nil)
        let fetchCost = ContinuousClock.now - fetchStart
        let walkStart = ContinuousClock.now
        let changeCount = fetched.reduce(0) { $0 + $1.changes.count }
        let walkCost = ContinuousClock.now - walkStart
        print("RecuentoSinCongelar: traer \(fetched.count) transacciones \(fetchCost), recorrer \(changeCount) cambios \(walkCost)")
        print("RecuentoSinCongelar: entero en el hilo principal \(fullBlock), "
              + "hueco máximo del latido durante la lectura de fondo \(beat.maxGap) (\(beat.beats) latidos), "
              + "tramo en el hilo principal \(deltaBlock)")
        #expect(counted == full)
        #expect(base != nil)
        // Hasta el 16-dic-2026 esto comparaba contra la lectura entera (~12 s con estos 9.000 cambios) y exigía un tercio.
        // Desde que los nombres de atributo se recuerdan (YAL-488) la lectura entera cuesta ~30 ms y ya no hay contra qué
        // comparar: el criterio es absoluto, menos de un segundo por cualquiera de los dos caminos.
        #expect(fullBlock < .seconds(1), "contar 9.000 cambios vuelve a costar segundos")
        #expect(beat.maxGap < .seconds(1), "el hilo principal se quedó bloqueado durante la lectura de fondo")
        #expect(deltaBlock < .seconds(1), "lo que queda en el hilo principal tiene que ser corto")
    }

    // MARK: - 3 · La lectura no crece con cada cambio (YAL-488)

    /// Describir un keypath cuesta ~1 ms (busca su símbolo en el binario). Hecho en cada atributo de cada cambio, un
    /// historial largo dejaba el cierre mudo más de un minuto antes de empezar a esperar a iCloud.
    ///
    /// Se cuentan las descripciones y no los segundos: un umbral de tiempo depende de la máquina.
    @Test("MUTACIÓN: cada atributo se describe una vez, no una por cambio del historial")
    func attributeNames_areDescribedOnce_notPerChange() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let items = try insertTxs(context, count: 400)
        for round in 1...3 {
            for item in items { item.amount -= Double(round); item.note = "vuelta \(round)" }
            try context.save()
        }
        let fetched = try PersonalExportPendingCounter.fetchTransactions(context: context, after: nil)
        let updates = fetched.flatMap(\.changes).filter { if case .update = $0 { true } else { false } }.count
        #expect(updates >= 1_200, "el control: sin cientos de cambios, la cuenta no distingue una vez de una por cambio")

        let before = PersonalExportPendingCounter._testDescribedAttributeCount
        let first = try #require(await scan(context, anchor: .distantPast))
        let described = PersonalExportPendingCounter._testDescribedAttributeCount - before
        #expect(described < 40, "se describieron \(described) keypaths para \(updates) cambios de las mismas propiedades")
        _ = await scan(context, anchor: .distantPast)
        #expect(PersonalExportPendingCounter._testDescribedAttributeCount - before == described,
                "la segunda lectura volvió a describir lo que ya se sabía")
        #expect(countSince(context, anchor: .distantPast, first) == 400, "recordar los nombres no cambia qué cuenta")
    }

    /// Late cada 5 ms en el hilo principal y guarda el mayor hueco entre dos latidos.
    private final class Heartbeat {
        private(set) var maxGap: Duration = .zero
        private(set) var beats = 0
        private var running = true

        func stop() { running = false }

        func run() async {
            var last = ContinuousClock.now
            while running {
                do {
                    try await Task.sleep(for: .milliseconds(5))
                } catch {
                    return
                }
                let now = ContinuousClock.now
                maxGap = max(maxGap, now - last)
                last = now
                beats += 1
            }
        }
    }
}
