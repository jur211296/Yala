//
//  RepartosEditadosALaVezTests.swift
//  YalaTests / GruposYSaldoTarjeta24
//
//  Dos ediciones a la vez del mismo gasto de grupo que no cuentan con las mismas personas, o que vienen de una versión que
//  borra las partes y crea otras (la web y la app de antes): al sincronizar queda el reparto de la última, que suma el gasto y
//  tiene una parte por persona (YAL-748). El servidor simulado y los dos teléfonos son los de
//  `DosPersonasEditanElMismoGastoTests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Grupos y saldo · repartos editados a la vez", .serialized)
@MainActor
struct RepartosEditadosALaVezTests {

    private static let zona = "SplitGroup-GST"
    private static let ana = UUID(uuidString: "AAAAAAAA-0000-4000-8000-000000000001") ?? UUID()
    private static let bob = UUID(uuidString: "BBBBBBBB-0000-4000-8000-000000000002") ?? UUID()
    private static let caro = UUID(uuidString: "CCCCCCCC-0000-4000-8000-000000000003") ?? UUID()

    // MARK: - El servidor

    @MainActor
    private final class Servidor {
        struct Fila {
            var campos: [String: WireValue] = [:]
            var hlcs: [String: String] = [:]
            var borrada: String?
            /// El `server_seq`: solo cambia cuando la fila cambia.
            var seq: Int64 = 0
        }
        private var ultimo: Int64 = 0
        private(set) var filas: [String: [UUID: Fila]] = [:]

        func recibir(_ filasSubidas: [GroupSyncOutbox]) throws {
            for fila in filasSubidas.sorted(by: { $0.hlc < $1.hlc }) {
                let tabla = try #require(GroupEntityEmissionMap.table(forClass: fila.entityType))
                var guardada = filas[tabla]?[fila.syncID] ?? Fila()
                let antes = guardada
                if fila.opRaw == SyncOutboxOp.tombstone.rawValue {
                    if fila.hlc > (guardada.hlcs.values.max() ?? "") { guardada.borrada = fila.hlc }
                } else {
                    let campos = try JSONDecoder().decode([String: WireValue].self, from: Data(fila.fieldsJSON.utf8))
                    let hlcs = try JSONDecoder().decode([String: String].self, from: Data((fila.fieldHlcsJSON ?? "{}").utf8))
                    if let borrada = guardada.borrada {
                        guard (hlcs.values.max() ?? "") > borrada else { continue }
                        guardada.borrada = nil
                    }
                    // La unidad de una columna es su grupo de coherencia (`gmoney`, `gshare`) o ella misma.
                    let grupos = GroupEntityEmissionMap.catalog[tabla]?.groups ?? [:]
                    for (unidad, hlc) in hlcs where hlc > (guardada.hlcs[unidad] ?? "") {
                        guardada.hlcs[unidad] = hlc
                        for (columna, valor) in campos where (grupos[columna] ?? columna) == unidad {
                            guardada.campos[columna] = valor
                        }
                    }
                }
                if guardada.hlcs != antes.hlcs || guardada.borrada != antes.borrada {
                    ultimo += 1
                    guardada.seq = ultimo
                }
                filas[tabla, default: [:]][fila.syncID] = guardada
            }
        }

        /// Lo que cambió después de `visto`, como el pull de verdad: una fila que no cambió no vuelve a bajar.
        func pagina(desde visto: Int64) -> GroupPulledPage {
            var deltas: [GroupPulledDelta] = []
            for (tabla, suyas) in filas {
                for (id, fila) in suyas where fila.seq > visto {
                    deltas.append(GroupPulledDelta(
                        entityType: tabla, groupID: zona, rawSyncID: id.uuidString, syncID: id,
                        op: fila.borrada == nil ? .upsert : .tombstone, fields: fila.campos, fieldHlcs: fila.hlcs,
                        hlc: fila.borrada ?? fila.hlcs.values.max() ?? "", serverSeq: fila.seq, schemaVersion: 1))
                }
            }
            return GroupPulledPage(deltas: deltas, cursors: [zona: ultimo], memberships: [zona])
        }
    }

    // MARK: - Los teléfonos

    private struct Telefono {
        let dir: URL
        let context: ModelContext
        let cliente: GroupsSyncClient
        let grupo: SplitGroup
        let yo: UUID

        func repartos() throws -> [SplitShare] { try context.fetch(FetchDescriptor<SplitShare>()) }
        func gasto() throws -> SplitExpense { try #require(try context.fetch(FetchDescriptor<SplitExpense>()).first) }
    }

    private func telefono(de yo: UUID) throws -> Telefono {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("GST-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func config(_ nombre: String, _ schema: Schema) -> ModelConfiguration {
            ModelConfiguration("GST-\(nombre)", schema: schema, url: dir.appendingPathComponent("\(nombre).sqlite"),
                               cloudKitDatabase: .none)
        }
        let context = ModelContext(try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: config("personal", SwiftDataConfiguration.personalSchema),
            config("groups", SwiftDataConfiguration.groupsSchema), config("meta", SwiftDataConfiguration.syncMetaSchema)))
        context.autosaveEnabled = false
        let cliente = GroupsSyncClient(
            tokenProvider: { "jwt" }, sessionCheck: { true }, currentUserIDProvider: { yo.uuidString },
            signInLogProvider: { SessionSignInLog(entries: [.init(sub: yo.uuidString, at: .distantPast)]) },
            nodeID: NodeID.generate(), outboxMirror: nil, forceRefreshTokenProvider: { nil }, canRenewSession: { true })

        // El grupo ya está sincronizado: se siembra con el autor del canal, que no se vuelve a subir.
        context.author = GroupsSyncClient.outboxSaveAuthor
        let grupo = SplitGroup(name: "Viaje", currencyCode: "PEN", isOwner: false)
        grupo.cloudKitZoneID = Self.zona
        grupo.isBackendGroup = true
        context.insert(grupo)
        for (id, nombre) in [(Self.ana, "Ana"), (Self.bob, "Bob"), (Self.caro, "Caro")] {
            let miembro = SplitMember(groupZoneID: Self.zona, displayName: nombre, isCurrentUser: id == yo)
            miembro.id = id
            context.insert(miembro)
        }
        try context.save()
        context.author = nil
        return Telefono(dir: dir, context: context, cliente: cliente, grupo: grupo, yo: yo)
    }

    private func con<T>(_ t: Telefono, _ body: (GroupExpenseService) throws -> T) rethrows -> T {
        let servicio = GroupExpenseService.shared
        let previo = servicio.requestSyncAfterLocalSave
        servicio.setContext(t.context)
        GroupService.shared.setContext(t.context)
        servicio.requestSyncAfterLocalSave = {}
        defer {
            servicio.requestSyncAfterLocalSave = previo
            servicio._testResetContext()
            GroupService.shared._testResetContext()
        }
        return try body(servicio)
    }

    private func editar(
        _ t: Telefono, total: Double, _ partes: [(UUID, Double)], concepto: String = "Cena", divisa: String = "PEN"
    ) throws {
        // Dos ediciones de teléfonos distintos nunca caen en el mismo milisegundo.
        Thread.sleep(forTimeInterval: 0.02)
        let gasto = try t.gasto()
        try con(t) {
            try $0.updateExpense(
                gasto, in: t.grupo, amount: total, currencyCode: divisa, description: concepto, note: nil, date: gasto.date,
                paidByMemberID: Self.ana.uuidString, splitType: "exact", subcategoryName: nil,
                shares: partes.map { (memberID: $0.0.uuidString, amount: $0.1) })
        }
    }

    private func subir(_ t: Telefono, a servidor: Servidor) throws {
        #expect(t.cliente.drainOnce(context: t.context))
        let filas = try t.context.fetch(FetchDescriptor<GroupSyncOutbox>())
        try servidor.recibir(filas)
        for fila in filas { t.context.delete(fila) }
        try t.context.save()
    }

    private func bajar(_ t: Telefono, de servidor: Servidor) throws {
        let cursor = try t.cliente.loadOrCreateCursor(t.context)
        let visto = try JSONDecoder().decode([String: Int64].self, from: Data(cursor.groupCursorsJSON.utf8))[Self.zona] ?? 0
        #expect(t.cliente.applyPulledPage(servidor.pagina(desde: visto), cursor: cursor, context: t.context))
    }

    /// Ana crea la cena (90 entre las personas dadas), los dos teléfonos la tienen, y cada uno edita sin conexión.
    private func escenario(
        _ inicial: [(UUID, Double)], ana: (Telefono) throws -> Void, bob: (Telefono) throws -> Void,
        comprobar: (Telefono) throws -> Void
    ) throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try con(a) {
            _ = try $0.createExpense(
                in: a.grupo, amount: inicial.reduce(0) { $0 + $1.1 }, currencyCode: "PEN", description: "Cena", note: nil,
                date: Date(timeIntervalSince1970: 1_700_000_000), paidByMemberID: Self.ana.uuidString, splitType: "exact",
                subcategoryName: nil, shares: inicial.map { (memberID: $0.0.uuidString, amount: $0.1) })
        }
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        #expect(try b.repartos().count == inicial.count)

        try ana(a)
        try bob(b)
        // Ana recupera la conexión después: el orden de llegada no decide, decide el de las ediciones.
        try subir(b, a: servidor)
        try subir(a, a: servidor)
        for t in [a, b] {
            try bajar(t, de: servidor)
            try comprobar(t)
        }
    }

    private func partes(_ t: Telefono) throws -> [UUID: Double] {
        let repartos = try t.repartos()
        #expect(Set(repartos.map(\.memberID)).count == repartos.count, "un solo reparto por persona")
        return Dictionary(repartos.compactMap { r in UUID(uuidString: r.memberID).map { ($0, r.amount) } },
                          uniquingKeysWith: +)
    }

    /// Hasta que nadie tenga nada que subir: el borrado de lo que sobra también viaja. Tres vueltas, porque a veces solo uno de los
    /// dos sabe qué sobra (el que editó) y el otro lo recibe.
    private func hastaQuedarIguales(_ telefonos: [Telefono], _ servidor: Servidor) throws {
        for _ in 0..<3 {
            for t in telefonos {
                try subir(t, a: servidor)
                try bajar(t, de: servidor)
            }
        }
    }

    private func comprobar(_ telefonos: [Telefono], total: Double, _ esperado: [UUID: Double]) throws {
        for t in telefonos {
            #expect(try partes(t) == esperado)
            #expect(try t.gasto().amount == total)
            #expect(esperado.values.reduce(0, +) == total)
        }
    }

    private func alta(_ t: Telefono, _ inicial: [(UUID, Double)]) throws {
        try con(t) {
            _ = try $0.createExpense(
                in: t.grupo, amount: inicial.reduce(0) { $0 + $1.1 }, currencyCode: "PEN", description: "Cena", note: nil,
                date: Date(timeIntervalSince1970: 1_700_000_000), paidByMemberID: Self.ana.uuidString, splitType: "exact",
                subcategoryName: nil, shares: inicial.map { (memberID: $0.0.uuidString, amount: $0.1) })
        }
    }

    // MARK: - El añadido

    @Test("Una añade a Caro y la otra, después, cambia el reparto sin ella: queda el de la última",
          arguments: [true, false])
    func anadidoYCambio(subeAntesElAnadido: Bool) throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)

        try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)])
        try editar(b, total: 90, [(Self.ana, 60), (Self.bob, 30)])
        for t in subeAntesElAnadido ? [a, b] : [b, a] { try subir(t, a: servidor) }
        // Lo que se veía antes: 120 de partes en una cena de 90.
        try hastaQuedarIguales([a, b], servidor)
        try comprobar([a, b], total: 90, [Self.ana: 60, Self.bob: 30])
    }

    @Test("Si la última es la que añade, Caro se queda")
    func cambioYAnadido() throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        try editar(b, total: 90, [(Self.ana, 60), (Self.bob, 30)])
        try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)])
        try subir(a, a: servidor)
        try subir(b, a: servidor)
        try hastaQuedarIguales([a, b], servidor)
        try comprobar([a, b], total: 90, [Self.ana: 30, Self.bob: 30, Self.caro: 30])
    }

    @Test("Quitada la parte de más, volver a contar con Caro la trae otra vez")
    func volverAAnadirla() throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)])
        try editar(b, total: 90, [(Self.ana, 60), (Self.bob, 30)])
        try subir(a, a: servidor)
        try subir(b, a: servidor)
        try hastaQuedarIguales([a, b], servidor)
        try editar(b, total: 120, [(Self.ana, 40), (Self.bob, 40), (Self.caro, 40)])
        try hastaQuedarIguales([b, a], servidor)
        try comprobar([a, b], total: 120, [Self.ana: 40, Self.bob: 40, Self.caro: 40])
    }

    // MARK: - Una versión que borra y crea

    /// Lo que sube quien borra las partes vivas y crea otras con id nuevo: la web hasta este arreglo y la app de antes.
    private func editarBorrandoYCreando(
        _ servidor: Servidor, total: Double, _ partes: [(UUID, Double)], reloj: String
    ) throws {
        try editarBorrandoYCreando(servidor, de: servidor, total: total, partes, reloj: reloj)
    }

    @discardableResult
    private func editarBorrandoYCreando(
        _ destino: Servidor?, de servidor: Servidor, total: Double, _ partes: [(UUID, Double)], reloj: String
    ) throws -> [GroupSyncOutbox] {
        let gastoID = try #require(servidor.filas["split_expenses"]?.keys.first)
        let vivas = (servidor.filas["split_shares"] ?? [:]).filter { $0.value.borrada == nil }.map(\.key)
        var filas = vivas.map {
            GroupSyncOutbox(syncID: $0, groupID: Self.zona, entityType: GroupSyncEntityType.splitShare, op: .tombstone,
                            hlc: reloj, fieldsJSON: "{}", author: "web")
        }
        filas.append(GroupSyncOutbox(
            syncID: gastoID, groupID: Self.zona, entityType: GroupSyncEntityType.splitExpense, op: .upsert, hlc: reloj,
            fieldsJSON: "{\"amount\":\"\(total)\",\"currency_code\":\"PEN\"}", fieldHlcsJSON: "{\"gmoney\":\"\(reloj)\"}",
            author: "web"))
        for (persona, importe) in partes {
            filas.append(GroupSyncOutbox(
                syncID: UUID(), groupID: Self.zona, entityType: GroupSyncEntityType.splitShare, op: .upsert, hlc: reloj,
                fieldsJSON: "{\"expense_id\":\"\(gastoID.uuidString.lowercased())\",\"member_key\":\"\(persona.uuidString)\",\"amount\":\"\(importe)\",\"is_paid\":false}",
                fieldHlcsJSON: "{\"gshare\":\"\(reloj)\"}", author: "web"))
        }
        try destino?.recibir(filas)
        return filas
    }

    private func reloj(_ fecha: Date) throws -> String {
        try HLC(physicalMs: Int64(fecha.timeIntervalSince1970 * 1_000), counter: 0, nodeID: NodeID.generate()).description
    }

    @Test("La web edita y un teléfono sin conexión edita después: al subir no quedan los dos juegos")
    func laWebYDespuesElTelefono() throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        Thread.sleep(forTimeInterval: 0.02)
        try editarBorrandoYCreando(servidor, total: 90, [(Self.ana, 80), (Self.bob, 10)], reloj: try reloj(.now))
        try editar(b, total: 90, [(Self.ana, 20), (Self.bob, 70)])
        try hastaQuedarIguales([b, a], servidor)
        try comprobar([a, b], total: 90, [Self.ana: 20, Self.bob: 70])
    }

    @Test("Si la última es la de la web, queda la suya")
    func elTelefonoYDespuesLaWeb() throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        try editar(b, total: 90, [(Self.ana, 20), (Self.bob, 70)])
        Thread.sleep(forTimeInterval: 0.02)
        try editarBorrandoYCreando(servidor, total: 90, [(Self.ana, 80), (Self.bob, 10)], reloj: try reloj(.now))
        try hastaQuedarIguales([b, a], servidor)
        try comprobar([a, b], total: 90, [Self.ana: 80, Self.bob: 10])
    }

    @Test("Cambiar solo el concepto no decide el reparto: un añadido que llega a medias no se toca")
    func soloElConcepto() throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)])
        try editar(b, total: 90, [(Self.ana, 45), (Self.bob, 45)], concepto: "Cena con postre")
        try subir(b, a: servidor)
        // De la edición de Ana llega primero solo la parte de Caro.
        #expect(a.cliente.drainOnce(context: a.context))
        let filas = try a.context.fetch(FetchDescriptor<GroupSyncOutbox>())
        let alaVista = try #require(filas.first { fila in
            fila.entityType == GroupSyncEntityType.splitShare && fila.fieldsJSON.contains(Self.caro.uuidString)
        })
        try servidor.recibir([alaVista])
        try bajar(b, de: servidor)
        #expect(try b.repartos().contains { $0.memberID == Self.caro.uuidString })
        try hastaQuedarIguales([a, b], servidor)
        try comprobar([a, b], total: 90, [Self.ana: 30, Self.bob: 30, Self.caro: 30])
        #expect(try a.gasto().expenseDescription == "Cena con postre")
    }

    @Test("Una edición que llega a medias, con sus partes antes que el gasto, no se toca")
    func llegaAMedias() throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        try editar(b, total: 90, [(Self.ana, 20), (Self.bob, 70)])
        try hastaQuedarIguales([b, a], servidor)
        Thread.sleep(forTimeInterval: 0.02)
        let nuevas = try editarBorrandoYCreando(nil, de: servidor, total: 90, [(Self.ana, 80), (Self.bob, 10)], reloj: try reloj(.now))
        try servidor.recibir(nuevas.filter { $0.opRaw == SyncOutboxOp.upsert.rawValue && $0.entityType == GroupSyncEntityType.splitShare })
        try bajar(a, de: servidor)
        #expect(try a.repartos().count == 4)
        try servidor.recibir(nuevas)
        try hastaQuedarIguales([a, b], servidor)
        try comprobar([a, b], total: 90, [Self.ana: 80, Self.bob: 10])
    }

    // MARK: - Cuándo no se toca nada

    @Test("Con un cambio propio sin subir en ese gasto, se espera, también si aún no se capturó", arguments: [true, false])
    func conCambioSinSubir(capturado: Bool) throws {
        let a = try telefono(de: Self.ana), b = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(a.dir); discardTestStoreDirectory(b.dir) }
        let servidor = Servidor()
        try alta(a, [(Self.ana, 45), (Self.bob, 45)])
        try subir(a, a: servidor)
        try bajar(b, de: servidor)
        try editar(b, total: 90, [(Self.ana, 60), (Self.bob, 30)])
        try subir(b, a: servidor)
        try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)])
        if capturado { #expect(a.cliente.drainOnce(context: a.context)) }
        try bajar(a, de: servidor)
        #expect(try a.repartos().contains { $0.memberID == Self.caro.uuidString }, "lo suyo, aún sin subir, no se borra")
    }

    /// El mismo valor fijo en `gateway/test/grupos-y-saldo-tarjeta-24/`.
    @Test func elIdDeQuienEntra_esElDeLaWeb() {
        let gasto = UUID(uuidString: "0F8E2C1A-1111-4222-8333-444455556666") ?? UUID()
        #expect(GroupExpenseService.shareID(expenseID: gasto, memberID: Self.ana.uuidString).uuidString.lowercased()
                == "7992de9b-5c81-f08e-6688-9061db8f0d1b")
    }

    private typealias Parte = RepartoDeLaUltimaEdicion.Parte
    private static let t1 = "2026-12-24T10:00:00.000Z-0000-00000000000000aa"
    private static let t1b = "2026-12-24T10:00:00.000Z-0003-00000000000000aa"
    private static let t2 = "2026-12-24T11:00:00.000Z-0000-00000000000000bb"

    @Test func laRegla() {
        let a = UUID(), b = UUID(), c = UUID()
        func sobran(_ importe: Double, _ reloj: String, _ partes: [Parte]) -> [UUID] {
            RepartoDeLaUltimaEdicion.sobrantes(importe: importe, relojDelGasto: reloj, partes: partes)
        }
        let deAhora = [Parte(id: a, importe: 60, reloj: Self.t2), Parte(id: b, importe: 30, reloj: Self.t2)]
        #expect(sobran(90, Self.t2, deAhora + [Parte(id: c, importe: 30, reloj: Self.t1)]) == [c])
        #expect(sobran(90, Self.t2, deAhora + [Parte(id: c, importe: 30, reloj: nil)]) == [c], "ya estaba en el teléfono")
        #expect(sobran(90, Self.t2, deAhora).isEmpty)
        #expect(sobran(120, Self.t2, deAhora + [Parte(id: c, importe: 30, reloj: Self.t1)]).isEmpty,
                "las de la edición no suman el gasto: está a medias")
        #expect(sobran(90, Self.t1, [Parte(id: a, importe: 60, reloj: Self.t1), Parte(id: b, importe: 30, reloj: Self.t1b),
                                     Parte(id: c, importe: 30, reloj: Self.t2)]).isEmpty, "una posterior no sobra")
        #expect(sobran(90, Self.t1, [Parte(id: a, importe: 60, reloj: Self.t1), Parte(id: b, importe: 30, reloj: Self.t1b),
                                     Parte(id: c, importe: 30, reloj: nil)]) == [c], "el contador no parte una edición")
        #expect(sobran(90, "", deAhora).isEmpty)
        #expect(sobran(90, Self.t2, [Parte(id: c, importe: 90, reloj: Self.t1)]).isEmpty)
    }
}
