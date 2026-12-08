//
//  SyncUnitClock.swift
//  Yala
//
//  Fuente LOCAL de HLC por-unidad por fila (Modo Nube, incremento I8f-2, D-A). El apply de I8f-1
//  descartaba los unit-HLCs remotos tras usarlos y el outbox solo conserva los HLCs de lo PENDIENTE →
//  no existía la señal que el desempate del transfer-pair (SERIO 4) necesita: "¿qué lado editó `money`
//  más recientemente?". Esta tabla la materializa:
//   - **DRAIN** (`prepareUnitClocks` + `PreparedWrites.apply`, MISMO save que la fila de outbox; también el
//     snapshot y el remap): unidades emitidas → HLC acuñado.
//   - **APPLY** (`applyToEntity`, MISMO save de página): unidades APLICADAS (no las saltadas por el
//     guard D-1 — la saltada conserva el HLC local pendiente que el drain ya escribió) → HLC remoto.
//   - **Tombstone** (drain Y apply): la fila de clock de ese syncID se BORRA (higiene; si el modelo
//     resucita, drain/apply la re-pueblan).
//  Merge = MAX por unidad (comparación `HLC.parse` estructurada, nunca string).
//
//  IMPORTANTE — NUNCA se espeja a CloudKit: vive en el store sync-meta (`cloudKitDatabase: .none`).
//  Es CACHE DERIVABLE: no necesita espejo A1 — si se recrea vacía (lightweight migration), los
//  reconcilers entran en su rama conservadora "sin señal → no tocar" (visible por `reconcilerNoSignal`)
//  hasta que drain/apply la re-pueblen. Degrada a reconciliación DIFERIDA, nunca a reconciliar MAL.
//

import Foundation
import SwiftData

extension CloudSyncSchemaVersions {
    /// Versión de schema de `SyncUnitClock` (testigo A1 en cada fila). v1 (I8f-2).
    static let syncUnitClock = 1
}

/// Una fila por entidad sincronizada: el último HLC conocido POR UNIDAD de coherencia.
@Model
final class SyncUnitClock {

    /// Identidad de sync de la fila de negocio.
    var syncID: UUID = UUID()

    /// Tabla Postgres de la entidad (`tx_items`, …) — coordina con el wire, no con la clase Swift.
    var entityTable: String = ""

    /// Mapa `{unit: hlc46}` serializado (JSON keys ordenadas — determinista).
    var unitHlcsJSON: String = "{}"

    /// Última vez que el mapa se tocó (diagnóstico; la verdad temporal son los HLCs del mapa).
    var updatedAt: Date = Date.now

    /// Versión del schema bajo la que se materializó esta fila (testigo A1).
    var schemaVersion: Int = CloudSyncSchemaVersions.syncUnitClock

    init(
        syncID: UUID,
        entityTable: String,
        unitHlcsJSON: String,
        updatedAt: Date = .now,
        schemaVersion: Int = CloudSyncSchemaVersions.syncUnitClock
    ) {
        self.syncID = syncID
        self.entityTable = entityTable
        self.unitHlcsJSON = unitHlcsJSON
        self.updatedAt = updatedAt
        self.schemaVersion = schemaVersion
    }
}

// MARK: - SyncUnitClockStore (helpers de acceso; fetch CONCRETO, merge MAX)

/// Operaciones sobre `SyncUnitClock`. Los llamadores (drain/apply/reconcilers) las ejecutan DENTRO de
/// sus propios saves — aquí no se hace `save()` nunca (la atomicidad la decide el caller).
@MainActor
enum SyncUnitClockStore {

    /// Fila de clock de un `syncID` (fetch concreto — regla inviolable `#Predicate`). Un fetch fallido se
    /// lee `nil`: vale para LEER una señal (el reconciler toma su rama «sin señal»), no para decidir si
    /// insertar o borrar — eso lo hacen `upsertChecked`/`deleteChecked` y `prepareWrites` con `findRow`.
    static func row(syncID: UUID, context: ModelContext) -> SyncUnitClock? {
        do {
            return try findRow(syncID: syncID, context: context)
        } catch {
            #if DEBUG
            print("SyncUnitClockStore.row fetch falló: \(error)")
            #endif
            return nil
        }
    }

    /// Como `row`, pero LANZA si el fetch falla: «no pude leer» no es «no hay fila».
    static func findRow(syncID: UUID, context: ModelContext) throws -> SyncUnitClock? {
        if EntityApplyMap._testThrowOnFetchOf.contains("SyncUnitClock") {
            throw EntityApplyFetchError.unreadable("SyncUnitClock")
        }
        // YALA-IOS-J: dentro de una página del apply, lo que ya se leyó por lote.
        if let hit = EntityApplyMap.pageLookups(for: context)?.lookup(SyncUnitClock.self, syncID) { return hit }
        var d = FetchDescriptor<SyncUnitClock>(predicate: #Predicate { $0.syncID == syncID })
        d.fetchLimit = 1
        return try context.fetch(d).first
    }

    /// Upsert con merge MAX por unidad: cada unidad conserva el HLC MÁS RECIENTE entre el existente y
    /// el nuevo (comparación estructurada). Un HLC nuevo no parseable se ignora (con rastro); uno
    /// existente no parseable se reemplaza por el nuevo (auto-cura de una fila corrupta).
    ///
    /// LANZA si la fila no se puede leer, en vez de insertar un SEGUNDO reloj para el mismo `syncID` (sin
    /// `.unique` por CloudKit) que luego el reconciler de transferencias podría leer en lugar del bueno
    /// (ticket `apply-overwrites-a-pending-local-write-without-its-guards`). No hay variante que trague el
    /// error: el drain la tenía y duplicaba (ticket `drain-duplicates-the-unit-clock-when-its-row-cannot-be-read`).
    static func upsertChecked(
        syncID: UUID, entityTable: String, unitHlcs: [String: String], context: ModelContext,
        now: Date = .now
    ) throws {
        guard !unitHlcs.isEmpty else { return }
        upsert(syncID: syncID, entityTable: entityTable, unitHlcs: unitHlcs,
               existing: try findRow(syncID: syncID, context: context), context: context, now: now)
    }

    /// Devuelve la fila resultante (la existente actualizada o la recién insertada): el lote del drain la
    /// recuerda para que una segunda escritura del mismo `syncID` la encuentre sin volver a leer.
    @discardableResult
    private static func upsert(
        syncID: UUID, entityTable: String, unitHlcs: [String: String], existing: SyncUnitClock?,
        context: ModelContext, now: Date
    ) -> SyncUnitClock {
        var merged = decodeMap(existing?.unitHlcsJSON)
        for (unit, newRaw) in unitHlcs {
            guard let newHLC = try? HLC.parse(newRaw) else {
                #if DEBUG
                print("SyncUnitClockStore.upsert: HLC no parseable para unidad \(unit): \(newRaw)")
                #endif
                continue
            }
            if let currentRaw = merged[unit] {
                do {
                    let current = try HLC.parse(currentRaw)
                    if newHLC > current { merged[unit] = newRaw }
                } catch {
                    // Auto-cura: el existente corrupto se reemplaza por el nuevo (con rastro).
                    #if DEBUG
                    print("SyncUnitClockStore.upsert: HLC existente corrupto en \(unit), auto-cura: \(error)")
                    #endif
                    merged[unit] = newRaw
                }
            } else {
                merged[unit] = newRaw  // ausente → el nuevo manda
            }
        }
        let json = encodeMap(merged)
        if let existing {
            existing.entityTable = entityTable
            existing.unitHlcsJSON = json
            existing.updatedAt = now
            return existing
        }
        let inserted = SyncUnitClock(syncID: syncID, entityTable: entityTable, unitHlcsJSON: json, updatedAt: now)
        context.insert(inserted)
        return inserted
    }

    /// Borra la fila de clock de un `syncID` (higiene del tombstone). No-op si no existe; LANZA si la fila no
    /// se puede leer (si no, el tombstone deja el reloj vivo).
    static func deleteChecked(syncID: UUID, context: ModelContext) throws {
        if let existing = try findRow(syncID: syncID, context: context) {
            context.delete(existing)
        }
    }

    // MARK: Fusión de duplicados de antes del arreglo del drain

    /// **Funde los relojes duplicados que ya estén en disco** (ticket `unit-clocks-duplicated-before-the-fix-are-never-merged`).
    /// Antes del 23-sep un drain que no pudo leer el reloj de un `syncID` insertaba otro (sin `.unique`), y desde entonces los
    /// lectores (`findRow`, `findRows`, `unitHLC`) toman uno cualquiera: el reconciler de transferencias podía leer el viejo y
    /// los escritores actualizaban o borraban solo uno, así que un tombstone dejaba el otro vivo.
    ///
    /// Por cada `syncID` con varias filas deja UNA con el MAX por unidad de todas (el mismo merge que el upsert) y borra el
    /// resto. Qué fila se queda no importa —es una caché local, nunca viaja—, pero se elige igual en cada corrida: la de
    /// `updatedAt` más reciente. Primero lee solo los `syncID` para encontrar los repetidos, y después las filas de esos.
    /// No guarda: lo decide el llamador. LANZA si no puede leer; «no pude leer» no es «no hay duplicados». Devuelve cuántas
    /// filas sobrantes borró.
    @discardableResult
    static func mergeDuplicateRows(context: ModelContext, now: Date = .now) throws -> Int {
        if EntityApplyMap._testThrowOnFetchOf.contains("SyncUnitClock") {
            throw EntityApplyFetchError.unreadable("SyncUnitClock")
        }
        var idsOnly = FetchDescriptor<SyncUnitClock>()
        idsOnly.propertiesToFetch = [\.syncID]
        var counts: [UUID: Int] = [:]
        for row in try context.fetch(idsOnly) { counts[row.syncID, default: 0] += 1 }
        let repeated = counts.filter { $0.value > 1 }.map(\.key)
        guard !repeated.isEmpty else { return 0 }

        var removed = 0
        var start = 0
        while start < repeated.count {
            let chunk = Array(repeated[start..<min(start + batchChunkSize, repeated.count)])
            let rows = try context.fetch(FetchDescriptor<SyncUnitClock>(predicate: #Predicate { chunk.contains($0.syncID) }))
            for (syncID, group) in Dictionary(grouping: rows, by: \.syncID) where group.count > 1 {
                let ordered = group.sorted { $0.updatedAt > $1.updatedAt }
                let keeper = ordered[0]
                for other in ordered.dropFirst() {
                    upsert(syncID: syncID, entityTable: keeper.entityTable, unitHlcs: decodeMap(other.unitHlcsJSON),
                           existing: keeper, context: context, now: now)
                    context.delete(other)
                    removed += 1
                }
            }
            start += batchChunkSize
        }
        return removed
    }

    // MARK: Lote de escrituras (drain, snapshot, remap)

    /// Una escritura de reloj que el lote aplica en orden.
    enum Write {
        case upsert(syncID: UUID, entityTable: String, unitHlcs: [String: String])
        case delete(syncID: UUID)

        var syncID: UUID {
            switch self {
            case let .upsert(syncID, _, _), let .delete(syncID): syncID
            }
        }
    }

    /// Escrituras ya LEÍDAS: `apply` no lee ni lanza. Solo lo construye `prepareWrites`.
    struct PreparedWrites {
        fileprivate let writes: [Write]
        fileprivate let existing: [UUID: SyncUnitClock]

        /// Aplica las escrituras en orden sobre las filas leídas por `prepareWrites`. Una escritura posterior
        /// del mismo `syncID` ve la anterior (la fila insertada, o su ausencia tras un borrado) — lo mismo
        /// que vería un fetch del contexto con los cambios pendientes, sin volver a leer.
        func apply(context: ModelContext, now: Date = .now) {
            var rows = existing
            for write in writes {
                switch write {
                case let .delete(syncID):
                    if let row = rows.removeValue(forKey: syncID) { context.delete(row) }
                case let .upsert(syncID, entityTable, unitHlcs):
                    rows[syncID] = SyncUnitClockStore.upsert(
                        syncID: syncID, entityTable: entityTable, unitHlcs: unitHlcs,
                        existing: rows[syncID], context: context, now: now)
                }
            }
        }
    }

    /// Lee la fila de reloj de cada `syncID` del lote ANTES de que el llamador mute nada (ticket
    /// `drain-duplicates-the-unit-clock-when-its-row-cannot-be-read`). LANZA si una lectura falla: «no pude
    /// leer» no es «no hay fila» — leído como `nil`, el upsert insertaba un SEGUNDO reloj y el tombstone lo
    /// dejaba vivo. Leer primero hace que el fallo llegue antes de la primera inserción, así que no queda
    /// nada a medias en el contexto aunque el llamador no haga rollback. Un upsert sin unidades no se
    /// escribe (tampoco se lee).
    static func prepareWrites(_ writes: [Write], context: ModelContext) throws -> PreparedWrites {
        let effective = writes.filter {
            if case let .upsert(_, _, unitHlcs) = $0 { return !unitHlcs.isEmpty }
            return true
        }
        var ids: [UUID] = []
        var seen: Set<UUID> = []
        for write in effective where seen.insert(write.syncID).inserted { ids.append(write.syncID) }
        return PreparedWrites(writes: effective, existing: try findRows(syncIDs: ids, context: context))
    }

    /// Cuántos `syncID` entran en cada lectura por lote (el mismo tramo que `ApplyPageLookups.chunkSize`).
    nonisolated static let batchChunkSize = 400

    /// Testigo para los tests: cuántas lecturas por lote hizo `findRows` (una por tramo).
    static var _testBatchFetches = 0

    /// Las filas de reloj de varios `syncID`, con UNA lectura por tramo de `batchChunkSize` (Tirones 2.3.1 · 2,
    /// 2026-12-05). Fila a fila eran una búsqueda por cada `syncID` —la columna no tiene índice, así que cada una recorría
    /// la tabla—: 129 ms de hilo principal preparando los relojes de un drain en el iPhone 14 de Jürgen. Con varias filas
    /// del mismo `syncID` (duplicados de antes del arreglo del drain, sin `.unique`) gana la primera que devuelve el
    /// `fetch`, como en `findRow`. LANZA si un tramo no se deja leer: «no pude leer» no es «no hay fila».
    static func findRows(syncIDs: [UUID], context: ModelContext) throws -> [UUID: SyncUnitClock] {
        guard !syncIDs.isEmpty else { return [:] }
        if EntityApplyMap._testThrowOnFetchOf.contains("SyncUnitClock") {
            throw EntityApplyFetchError.unreadable("SyncUnitClock")
        }
        var found: [UUID: SyncUnitClock] = [:]
        var pending: [UUID] = []
        // Dentro de una página del apply, lo que la página ya leyó por lote (YALA-IOS-J).
        let lookups = EntityApplyMap.pageLookups(for: context)
        for id in syncIDs {
            if let hit = lookups?.lookup(SyncUnitClock.self, id) {
                if let row = hit { found[id] = row }
            } else {
                pending.append(id)
            }
        }
        var start = 0
        while start < pending.count {
            let chunk = Array(pending[start..<min(start + batchChunkSize, pending.count)])
            _testBatchFetches += 1
            let rows = try context.fetch(FetchDescriptor<SyncUnitClock>(predicate: #Predicate { chunk.contains($0.syncID) }))
            for row in rows where found[row.syncID] == nil { found[row.syncID] = row }
            start += batchChunkSize
        }
        return found
    }

    /// HLC de UNA unidad, parseado. `nil` = sin fila / unidad ausente / no parseable → el reconciler
    /// toma su rama conservadora "sin señal".
    static func unitHLC(syncID: UUID, unit: String, context: ModelContext) -> HLC? {
        guard let row = row(syncID: syncID, context: context) else { return nil }
        guard let raw = decodeMap(row.unitHlcsJSON)[unit] else { return nil }
        do {
            return try HLC.parse(raw)
        } catch {
            #if DEBUG
            print("SyncUnitClockStore.unitHLC: HLC corrupto para \(unit): \(error)")
            #endif
            return nil
        }
    }

    // MARK: JSON del mapa

    static func decodeMap(_ json: String?) -> [String: String] {
        guard let json, !json.isEmpty else { return [:] }
        do {
            return try JSONDecoder().decode([String: String].self, from: Data(json.utf8))
        } catch {
            #if DEBUG
            print("SyncUnitClockStore.decodeMap: JSON corrupto (mapa vacío → señal degradada): \(error)")
            #endif
            return [:]
        }
    }

    static func encodeMap(_ map: [String: String]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            return String(decoding: try encoder.encode(map), as: UTF8.self)
        } catch {
            #if DEBUG
            print("SyncUnitClockStore.encodeMap error: \(error)")
            #endif
            return "{}"
        }
    }
}
