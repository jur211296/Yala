//
//  DosPersonasEditanElMismoGastoTests.swift
//  YalaTests / LoteDinero3
//
//  Dos teléfonos editan el mismo gasto de grupo sin conexión y después suben los dos. Editar borraba los repartos y creaba
//  otros con id nuevo, así que quedaban los dos juegos y Balances y Estadísticas los sumaban. Aquí corren el servicio y el
//  cliente de verdad en dos almacenes, contra un servidor simulado con las reglas de `apply_group_delta`: gana el HLC
//  mayor por unidad, y un borrado cede ante una edición posterior.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote de dinero 3 · dos personas editan el mismo gasto sin conexión", .serialized)
@MainActor
struct DosPersonasEditanElMismoGastoTests {

    private static let zona = "SplitGroup-LD3"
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
        }
        private(set) var filas: [String: [UUID: Fila]] = [:]

        func recibir(_ filasSubidas: [GroupSyncOutbox]) throws {
            for fila in filasSubidas.sorted(by: { $0.hlc < $1.hlc }) {
                let tabla = try #require(GroupEntityEmissionMap.table(forClass: fila.entityType))
                var guardada = filas[tabla]?[fila.syncID] ?? Fila()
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
                filas[tabla, default: [:]][fila.syncID] = guardada
            }
        }

        func pagina() -> GroupPulledPage {
            var deltas: [GroupPulledDelta] = []
            for (tabla, suyas) in filas {
                for (id, fila) in suyas {
                    deltas.append(GroupPulledDelta(
                        entityType: tabla, groupID: zona, rawSyncID: id.uuidString, syncID: id,
                        op: fila.borrada == nil ? .upsert : .tombstone, fields: fila.campos, fieldHlcs: fila.hlcs,
                        hlc: fila.borrada ?? fila.hlcs.values.max() ?? "", serverSeq: 1, schemaVersion: 1))
                }
            }
            return GroupPulledPage(deltas: deltas, cursors: [zona: 1], memberships: [zona])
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
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("LD3-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func config(_ nombre: String, _ schema: Schema) -> ModelConfiguration {
            ModelConfiguration("LD3-\(nombre)", schema: schema, url: dir.appendingPathComponent("\(nombre).sqlite"),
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
        #expect(t.cliente.applyPulledPage(servidor.pagina(), cursor: cursor, context: t.context))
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

    /// Lo que debe cada uno en Balances y «Tu parte» en Estadísticas.
    private func comprobarCifras(_ t: Telefono, total: Double, _ esperado: [UUID: Double]) throws {
        #expect(try partes(t) == esperado)
        let gasto = try t.gasto(), repartos = try t.repartos()
        #expect(gasto.amount == total)
        let balances = GroupBalanceService.calculateBalances(
            expenses: [gasto], shares: repartos, members: [], settlements: [])
        for (persona, parte) in esperado {
            #expect(balances.first { $0.memberID == persona.uuidString }?.totalOwes == parte)
        }
        let vm = GroupStatsViewModel()
        vm.selectedPeriod = .allTime
        vm.loadStats(expenses: [gasto], shares: repartos, members: [], settlements: [],
                     currentUserMemberID: t.yo.uuidString, currencyCode: "PEN", preferredCurrency: "PEN")
        #expect(vm.myPortion == esperado[t.yo])
    }

    // MARK: - Los casos

    @Test("Cada una pone otro reparto: queda el último, no los dos")
    func dosRepartos() throws {
        try escenario([(Self.ana, 45), (Self.bob, 45)]) { a in
            try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 60)])
        } bob: { b in
            try editar(b, total: 90, [(Self.ana, 70), (Self.bob, 20)])
        } comprobar: { t in
            try comprobarCifras(t, total: 90, [Self.ana: 70, Self.bob: 20])
        }
    }

    @Test("Partes de una y partes de la otra no se mezclan: el reparto suma el gasto")
    func repartoEntero() throws {
        // La última no tocó la parte de Ana ni el total; aun así suben, o quedarían los 40 y los 120 de la primera.
        try escenario([(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)]) { a in
            try editar(a, total: 120, [(Self.ana, 40), (Self.bob, 40), (Self.caro, 40)])
        } bob: { b in
            try editar(b, total: 90, [(Self.ana, 30), (Self.bob, 20), (Self.caro, 40)])
        } comprobar: { t in
            try comprobarCifras(t, total: 90, [Self.ana: 30, Self.bob: 20, Self.caro: 40])
        }
    }

    @Test("Las dos añaden a la misma persona: una fila suya, no dos")
    func mismaPersonaNueva() throws {
        try escenario([(Self.ana, 45), (Self.bob, 45)]) { a in
            try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 30), (Self.caro, 30)])
        } bob: { b in
            try editar(b, total: 90, [(Self.ana, 40), (Self.bob, 40), (Self.caro, 10)])
        } comprobar: { t in
            try comprobarCifras(t, total: 90, [Self.ana: 40, Self.bob: 40, Self.caro: 10])
        }
    }

    @Test("Una cambia el reparto y la otra solo el concepto: se conservan los dos cambios")
    func soloElConcepto() throws {
        try escenario([(Self.ana, 45), (Self.bob, 45)]) { a in
            try editar(a, total: 90, [(Self.ana, 30), (Self.bob, 60)])
        } bob: { b in
            try editar(b, total: 90, [(Self.ana, 45), (Self.bob, 45)], concepto: "Cena del viernes")
        } comprobar: { t in
            try comprobarCifras(t, total: 90, [Self.ana: 30, Self.bob: 60])
            #expect(try t.gasto().expenseDescription == "Cena del viernes")
        }
    }

    @Test("La última solo cambió la moneda: su importe va con sus repartos, no con los de la otra")
    func soloLaMoneda() throws {
        try escenario([(Self.ana, 45), (Self.bob, 45)]) { a in
            try editar(a, total: 120, [(Self.ana, 60), (Self.bob, 60)])
        } bob: { b in
            try editar(b, total: 90, [(Self.ana, 45), (Self.bob, 45)], divisa: "USD")
        } comprobar: { t in
            let gasto = try t.gasto(), suyas = try partes(t)
            #expect(gasto.currencyCode == "USD")
            #expect(gasto.amount == 90)
            #expect(suyas == [Self.ana: 45, Self.bob: 45])
        }
    }

    @Test("Sacar a alguien y volver a ponerlo deja una fila suya")
    func salirYVolver() throws {
        try escenario([(Self.ana, 45), (Self.bob, 45)]) { a in
            try editar(a, total: 90, [(Self.ana, 90)])
            try editar(a, total: 90, [(Self.ana, 50), (Self.bob, 40)])
        } bob: { _ in
        } comprobar: { t in
            try comprobarCifras(t, total: 90, [Self.ana: 50, Self.bob: 40])
        }
    }

    // MARK: - Si una lectura falla

    @Test("Si al subir no se pueden leer los repartos, la vuelta se corta y la siguiente los sube todos")
    func subirSinPoderLeer() throws {
        let t = try telefono(de: Self.ana)
        defer { discardTestStoreDirectory(t.dir) }
        let servidor = Servidor()
        try con(t) {
            _ = try $0.createExpense(
                in: t.grupo, amount: 90, currencyCode: "PEN", description: "Cena", note: nil,
                date: Date(timeIntervalSince1970: 1_700_000_000), paidByMemberID: Self.ana.uuidString, splitType: "exact",
                subcategoryName: nil,
                shares: [(memberID: Self.ana.uuidString, amount: 45), (memberID: Self.bob.uuidString, amount: 45)])
        }
        try subir(t, a: servidor)
        try editar(t, total: 90, [(Self.ana, 45), (Self.bob, 45)], divisa: "USD")

        let token = try t.cliente.loadOrCreateCursor(t.context).historyTokenData
        t.cliente._testThrowOnSplitFetch = true
        #expect(!t.cliente.drainOnce(context: t.context), "una lectura que falla no es «no hay repartos»")
        #expect(try t.cliente.loadOrCreateCursor(t.context).historyTokenData == token)

        t.cliente._testThrowOnSplitFetch = false
        #expect(t.cliente.drainOnce(context: t.context))
        let filas = try t.context.fetch(FetchDescriptor<GroupSyncOutbox>())
        #expect(Set(filas.filter { $0.entityType == GroupSyncEntityType.splitShare }.map(\.syncID))
            == Set(try t.repartos().map(\.id)))
        #expect(filas.contains { $0.entityType == GroupSyncEntityType.splitExpense && $0.fieldsJSON.contains("USD") })
    }

    @Test("Si al bajar no se pueden leer los gastos, la página no se aplica y se vuelve a pedir")
    func bajarSinPoderLeer() throws {
        let t = try telefono(de: Self.bob)
        defer { discardTestStoreDirectory(t.dir) }
        let gasto = SplitExpense(groupZoneID: Self.zona, amount: 90, currencyCode: "PEN", expenseDescription: "Cena",
                                 paidByMemberID: Self.ana.uuidString)
        let reparto = SplitShare(expenseID: gasto.id, memberID: Self.bob.uuidString, amount: 45, groupZoneID: Self.zona)
        t.context.insert(gasto)
        t.context.insert(reparto)
        try t.context.save()
        let id = reparto.id
        let pagina = GroupPulledPage(deltas: [GroupPulledDelta(
            entityType: "split_shares", groupID: Self.zona, rawSyncID: id.uuidString, syncID: id, op: .upsert,
            fields: ["amount": .string("60")], fieldHlcs: [:], hlc: "2026-12-23T20:00:00.000Z-0000-00000000000000ee",
            serverSeq: 9, schemaVersion: 1)], cursors: [Self.zona: 9], memberships: [Self.zona])
        let cursor = try t.cliente.loadOrCreateCursor(t.context)

        t.cliente._testThrowOnSplitFetch = true
        #expect(!t.cliente.applyPulledPage(pagina, cursor: cursor, context: t.context))
        let enDisco = ModelContext(t.context.container)
        #expect(try enDisco.fetch(FetchDescriptor<SplitShare>()).map(\.amount) == [45])
        #expect(try enDisco.fetch(FetchDescriptor<GroupSyncCursor>()).allSatisfy { !$0.groupCursorsJSON.contains("9") })

        t.cliente._testThrowOnSplitFetch = false
        #expect(t.cliente.applyPulledPage(pagina, cursor: cursor, context: t.context))
        #expect(try t.repartos().map(\.amount) == [60])
    }

    @Test("Un gasto que ya tenía dos juegos de repartos queda con uno al editarlo")
    func repetidosQueYaHabia() throws {
        let t = try telefono(de: Self.ana)
        defer { discardTestStoreDirectory(t.dir) }
        let gasto = SplitExpense(groupZoneID: Self.zona, amount: 90, currencyCode: "PEN", expenseDescription: "Cena",
                                 paidByMemberID: Self.ana.uuidString)
        t.context.insert(gasto)
        for (persona, monto) in [(Self.ana, 45.0), (Self.bob, 45), (Self.ana, 30), (Self.bob, 60)] {
            t.context.insert(SplitShare(expenseID: gasto.id, memberID: persona.uuidString, amount: monto,
                                        groupZoneID: Self.zona))
        }
        try t.context.save()
        let menores = Dictionary(grouping: try t.repartos(), by: \.memberID).mapValues { $0.map(\.id.uuidString).min() }
        try editar(t, total: 90, [(Self.ana, 40), (Self.bob, 50)])
        try comprobarCifras(t, total: 90, [Self.ana: 40, Self.bob: 50])
        #expect(try t.repartos().allSatisfy { $0.id.uuidString == menores[$0.memberID] })
    }
}
