//
//  RelojAtrasadoTests.swift
//  YalaTests / LoteDecisionesNube
//
//  Ticket `phone-with-the-clock-behind-loses-after-seeing-the-row`, opción A de Jürgen (2026-12-09): con la hora del
//  iPhone atrasada más de 5 min, un gasto que otro ya cambió se editaba aquí y la edición perdía en el servidor sin aviso.
//  La guarda de deriva de `HLCClock.observePulled` dejaba fuera justo la fila que el teléfono acababa de ver.
//
//  El arreglo tiene dos mitades y las dos se prueban aquí:
//  - lo que baja del servidor se integra SIN guarda (los tres pulls pasan por `observePulled`);
//  - `send` mide la deriva contra `max(hora de pared, último HLC visto del servidor)`, para no lanzar sin fin en el
//    teléfono atrasado (la subida del snapshot, las huérfanas del adopt y el remap usan `send`).
//  Y un control: el teléfono con la hora ADELANTADA sigue acotado como antes.
//
//  «El teléfono va una hora atrasado» se modela con la hora del teléfono = `ahora` y la del servidor = `ahora + 1 h`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

private let oneHour: TimeInterval = 3_600

private func serverHLC(_ base: Date, offset: TimeInterval, node: String = "00000000000000bb") throws -> HLC {
    try HLC(physicalMs: CanonicalTime.physicalMillis(from: base.addingTimeInterval(offset)),
            counter: 0, nodeID: NodeID(validating: node))
}

// MARK: - El reloj

@Suite("Lote decisiones nube · reloj atrasado (HLCClock)")
struct RelojAtrasadoClockTests {

    /// El caso del ticket: el teléfono va una hora atrasado y baja una fila que otro escribió. Se integra, y el cambio
    /// siguiente (el drain, `sendLocal` con la hora de la transacción) sale por ENCIMA de ella: gana en el servidor.
    @Test func behindOneHour_pulledRowIsIntegrated_andTheNextEditWins() throws {
        let now = Date()
        var clock = HLCClock(nodeID: NodeID.generate())
        let remote = try serverHLC(now, offset: oneHour)
        #expect(clock.observePulled(remote, now: now) == .integrated)
        #expect(clock.serverReference == remote)
        let edit = try clock.sendLocal(eventTime: now)
        #expect(edit > remote)
    }

    /// La otra mitad: en ese mismo teléfono `send` no lanza la deriva, porque la hora del servidor ya va por delante y la
    /// del teléfono no es la referencia. Antes lanzaba en cada llamada hasta que la hora real alcanzara al reloj.
    @Test func behindOneHour_sendDoesNotThrowAfterIntegrating() throws {
        let now = Date()
        var clock = HLCClock(nodeID: NodeID.generate())
        let remote = try serverHLC(now, offset: oneHour)
        _ = clock.observePulled(remote, now: now)
        let first = try clock.send(now: now)
        let second = try clock.send(now: now.addingTimeInterval(1))
        #expect(first > remote)
        #expect(second > first)
    }

    /// Control del punto anterior: sin la referencia del servidor (el reloj recreado solo con su `latest`, que es lo que
    /// queda tras relanzar), el mismo `latest` sí lanza. Así se ve que lo que lo evita es la referencia, no otra cosa.
    @Test func control_withoutTheServerReference_sendThrows() throws {
        let now = Date()
        var integrated = HLCClock(nodeID: NodeID.generate())
        _ = integrated.observePulled(try serverHLC(now, offset: oneHour), now: now)
        var reloaded = HLCClock(nodeID: integrated.nodeID, latest: integrated.latest)
        #expect(throws: ClockDriftError.self) { try reloaded.send(now: now) }
    }

    /// El teléfono con la hora ADELANTADA sigue acotado como hoy: hizo un cambio con la hora una hora por delante, la hora
    /// volvió, y lo que baja del servidor (acotado a su `now() + 60 s`) no afloja la guarda de `send`.
    @Test func ownClockAhead_sendStillThrows_evenAfterSeeingTheServer() throws {
        let now = Date()
        var clock = HLCClock(nodeID: NodeID.generate())
        _ = try clock.sendLocal(eventTime: now.addingTimeInterval(oneHour))
        let remote = try serverHLC(now, offset: 50)
        #expect(clock.observePulled(remote, now: now) == .alreadyAhead)
        #expect(throws: ClockDriftError.self) { try clock.send(now: now) }
    }

    /// La referencia solo sube: un HLC más viejo que baja después no la rebaja.
    @Test func serverReference_onlyMovesForward() throws {
        let now = Date()
        var clock = HLCClock(nodeID: NodeID.generate())
        let newer = try serverHLC(now, offset: oneHour)
        _ = clock.observePulled(newer, now: now)
        _ = clock.observePulled(try serverHLC(now, offset: 10), now: now)
        #expect(clock.serverReference == newer)
    }
}

// MARK: - El motor personal

@Suite("Lote decisiones nube · reloj atrasado (motor personal)", .serialized)
@MainActor
struct RelojAtrasadoEngineTests {

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("RelojAtr-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "RelojAtr-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "RelojAtr-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "RelojAtr-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func tagPage(_ tagID: UUID, remote: HLC) -> PulledPage {
        PulledPage(deltas: [PulledDelta(
            entityType: "tags", syncID: tagID, op: .upsert,
            fields: ["name": .string("Viaje"), "color_hex": .string("#FF0000"), "icon_name": .string("tag"),
                     "is_active": .bool(true)],
            fieldHlcs: ["name": remote.description, "color_hex": remote.description,
                        "icon_name": remote.description, "is_active": remote.description],
            hlc: remote.description, serverSeq: 7, schemaVersion: 1, rawDelta: "{}")], maxServerSeq: 7)
    }

    /// El caso del ticket en el canal personal: B va una hora atrasado, baja la etiqueta que A cambió, la renombra y
    /// drena. Su edición sale por encima de la de A. Antes de la opción A salía por debajo y el servidor la descartaba.
    @Test func behindOneHour_editAfterSeeingTheRow_isStampedAboveIt() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        let now = Date()
        let remote = try serverHLC(now, offset: oneHour)
        let tagID = UUID()
        #expect(engine.applyPage(tagPage(tagID, remote: remote), context: context, now: now))

        let tag = try #require(try context.fetch(FetchDescriptor<Yala.Tag>()).first { $0.id == tagID })
        tag.name = "Viaje a Cusco"
        try context.save()
        #expect(engine.drainOnce(context: context))

        let row = try #require(try context.fetch(FetchDescriptor<SyncOutbox>()).first { $0.syncID == tagID })
        #expect(try HLC.parse(row.hlc) > remote)
    }

    /// Tras integrar, una subida con `send` (la del snapshot, `enqueueSnapshotRows`, que recarga el reloj del cursor) no
    /// lanza la deriva. Fija también que `loadClock` conserva la referencia del servidor: sin eso, el reloj recargado la
    /// perdía y lanzaba igual.
    @Test func behindOneHour_snapshotUploadAfterThePull_doesNotThrow() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        let now = Date()
        let remote = try serverHLC(now, offset: oneHour)
        #expect(engine.applyPage(tagPage(UUID(), remote: remote), context: context, now: now))

        let syncID = UUID()
        let input = SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
            (fieldsJSON: "{}", fieldHlcsJSON: #"{"money":"\#(hlc)"}"#)
        }
        try engine.enqueueSnapshotRows([input], context: context, now: now)
        let row = try #require(try context.fetch(FetchDescriptor<SyncOutbox>()).first { $0.syncID == syncID })
        #expect(try HLC.parse(row.hlc) > remote)
    }
}
