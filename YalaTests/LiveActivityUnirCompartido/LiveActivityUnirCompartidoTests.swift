//
//  LiveActivityUnirCompartidoTests.swift
//  YalaTests
//
//  Card YAL-833: un pago de Apple Pay y el correo del banco del mismo gasto, unidos con «Es el mismo» y guardados como
//  gasto compartido, dejaban la tarjeta en la pantalla bloqueada. La nube devolvía la fecha de creación del pendiente
//  recortada a milisegundos y la clave con que se apuntó la tarjeta ya no coincidía. Aquí el cambio propio baja por el
//  motor de verdad y se comprueba qué tarjetas señala cada camino que resuelve el pendiente.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Live Activity · unir, pasar por la nube y resolver", .serialized)
@MainActor
struct LiveActivityUnirCompartidoTests {

    typealias L = LiveActivities24CierreBandejaLogica

    enum Camino: CaseIterable { case compartido, aprobar, descartar, borrar, loteAprobar, loteDescartar, loteBorrar }

    // MARK: El caso de Jürgen

    private struct Caso {
        let context: ModelContext
        let engine: CloudSyncEngine
        let applePay: InboxDraft
        let correo: InboxDraft
        /// Lo que la app apunta al crear cada borrador (`VinculosDeAvisos` y `AvisoBancoPush.Localizador`).
        let vinculos: [String: [String]]
        let correos: [String: String]
        let todas = L.Tarjetas(applePay: ["applepay:prueba-pago"], correo: ["prueba-correo"])

        func tarjetas(_ claves: Set<String>) -> L.Tarjetas {
            L.tarjetas(deBorradores: claves, vinculos: vinculos, correos: correos)
        }
    }

    private func contexto(_ dir: URL) throws -> ModelContext {
        func almacen(_ nombre: String, _ schema: Schema) -> ModelConfiguration {
            ModelConfiguration("LAUC-\(nombre)", schema: schema,
                               url: dir.appendingPathComponent("\(nombre).sqlite"), cloudKitDatabase: .none)
        }
        let context = ModelContext(try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: almacen("Personal", SwiftDataConfiguration.personalSchema),
            almacen("Groups", SwiftDataConfiguration.groupsSchema),
            almacen("SyncMeta", SwiftDataConfiguration.syncMetaSchema)))
        context.autosaveEnabled = false
        return context
    }

    private func carpeta() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LiveActivityUnirCompartido-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func caso(_ dir: URL) throws -> Caso {
        let context = try contexto(dir)
        let cuenta = makeTestAccount(context: context, name: "PRUEBA-BCP", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "PRUEBA-Salud")
        let sub = makeTestSubcategory(context: context, name: "PRUEBA-Veterinaria", category: categoria)
        let pago = Date(timeIntervalSinceReferenceDate: 820_252_800)
        let applePay = InboxDraft(note: "PRUEBA-Veterinaria", amount: -168, date: pago, account: cuenta, subcategory: sub,
                                  sourceType: .applePay, rawText: "S/168.00", evidence: "PRUEBA-Veterinaria",
                                  needsUserInput: [])
        applePay.createdAt = pago.addingTimeInterval(3.141_592_653)
        let correo = InboxDraft(note: "PRUEBA-VETERINARIA", amount: -168, date: pago.addingTimeInterval(60),
                                account: cuenta, subcategory: sub, sourceType: .emailAlert, rawText: "BCP · ****0000",
                                evidence: "BCP · ****0000", needsUserInput: [])
        correo.createdAt = pago.addingTimeInterval(62.718_281_828)
        context.insert(applePay)
        context.insert(correo)
        try context.save()
        return Caso(context: context, engine: CloudSyncEngine(), applePay: applePay, correo: correo,
                    vinculos: ["applepay:prueba-pago": [ClaveBorrador.de(applePay.createdAt)],
                               "applepay:ajeno": [ClaveBorrador.de(pago.addingTimeInterval(30.5))]],
                    correos: ["prueba-correo": ClaveBorrador.de(correo.createdAt),
                              "ajeno": ClaveBorrador.de(pago.addingTimeInterval(31.5))])
    }

    /// Lo que pasa en cada ciclo de la nube: se sube el pendiente, el servidor lo confirma y el mismo cambio vuelve a bajar.
    private func pasarPorLaNube(_ caso: Caso, _ drafts: [InboxDraft], vuelta: Int = 1) throws {
        caso.engine.drainOnce(context: caso.context)
        let filas = try caso.context.fetch(FetchDescriptor<SyncOutbox>())
        var deltas: [String] = []
        for draft in drafts {
            let id = try #require(draft.syncID)
            let fila = try #require(filas.last { $0.syncID == id })
            let creado = try CanonicalTime.canonicalIsoMillis(CanonicalTime.physicalMillis(from: draft.createdAt))
            deltas.append(#"""
            {"entity_type":"inbox_drafts","sync_id":"\#(id.uuidString.lowercased())","op":"upsert",
            "fields":{"created_at":"\#(creado)"},"field_hlcs":{"created_at":"\#(fila.hlc)"},
            "hlc":"\#(fila.hlc)","server_seq":\#(vuelta * 10 + deltas.count),"schema_version":1}
            """#)
        }
        // Confirmadas, sus filas salen de la cola: ya no protegen lo local de lo que baja.
        filas.forEach { caso.context.delete($0) }
        try caso.context.save()
        let pagina = try SyncPullClient.decodePage(
            Data(#"{"deltas":[\#(deltas.joined(separator: ","))],"max_server_seq":\#(vuelta * 10 + 9)}"#.utf8))
        #expect(caso.engine.applyPage(pagina, context: caso.context, now: .now))
    }

    /// Resuelve el pendiente por ese camino y devuelve las claves que llegan al cierre de tarjetas y a la limpieza de avisos.
    private func resolver(_ caso: Caso, _ camino: Camino) throws -> (tarjetas: Set<String>, avisos: Set<String>) {
        let servicio = DraftService.shared
        servicio.setContext(caso.context)
        var tarjetas: Set<String> = [], avisos: Set<String> = []
        servicio.onLiveCardKeysForTests = { tarjetas.formUnion($0) }
        servicio.onNoticeKeysForTests = { avisos.formUnion($0) }
        defer {
            servicio.onLiveCardKeysForTests = nil
            servicio.onNoticeKeysForTests = nil
            servicio.setContext(nil)
        }
        switch camino {
        case .compartido: servicio.handleDraftConvertedToGroupExpense(caso.applePay, context: caso.context)
        case .aprobar: _ = try servicio.approveDraft(caso.applePay, currencyConverter: CurrencyConverter())
        case .descartar: try servicio.rejectDraft(caso.applePay)
        case .borrar: try servicio.deleteDraft(caso.applePay)
        case .loteAprobar: _ = try servicio.bulkApproveOutcome([caso.applePay], currencyConverter: CurrencyConverter())
        case .loteDescartar: try servicio.bulkReject([caso.applePay])
        case .loteBorrar: try servicio.bulkDelete([caso.applePay])
        }
        return (tarjetas, avisos)
    }

    // MARK: Con el paso por la nube

    @Test("Bajó de la nube, «Es el mismo» y resolver: cada paso señala las dos tarjetas", arguments: Camino.allCases)
    func nubeUnirYResolver(_ camino: Camino) throws {
        let dir = try carpeta(); defer { discardTestStoreDirectory(dir) }
        let caso = try caso(dir)
        try pasarPorLaNube(caso, [caso.applePay, caso.correo])

        let alUnir = DraftService.draftKeys([caso.correo, caso.applePay])
        #expect(InboxArrivalJoin.joinPending(caso.correo, into: caso.applePay, context: caso.context))
        #expect(caso.tarjetas(alUnir) == caso.todas)

        let claves = try resolver(caso, camino)
        #expect(caso.tarjetas(claves.tarjetas) == caso.todas)
    }

    @Test("Unidos antes de pasar por la nube, también", arguments: Camino.allCases)
    func unirNubeYResolver(_ camino: Camino) throws {
        let dir = try carpeta(); defer { discardTestStoreDirectory(dir) }
        let caso = try caso(dir)
        #expect(InboxArrivalJoin.joinPending(caso.correo, into: caso.applePay, context: caso.context))
        try pasarPorLaNube(caso, [caso.applePay])

        #expect(caso.tarjetas(try resolver(caso, camino).tarjetas) == caso.todas)
    }

    @Test("Sin unir, el pendiente solo cierra su tarjeta", arguments: Camino.allCases)
    func sinUnir(_ camino: Camino) throws {
        let dir = try carpeta(); defer { discardTestStoreDirectory(dir) }
        let caso = try caso(dir)
        try pasarPorLaNube(caso, [caso.applePay, caso.correo])

        #expect(caso.tarjetas(try resolver(caso, camino).tarjetas) == .init(applePay: ["applepay:prueba-pago"]))
    }

    // MARK: La raíz: la fecha del borrador no pierde sus decimales

    @Test("El cambio propio que vuelve a bajar no toca la fecha: tarjetas, avisos y «Aprobar en Yala» siguen encontrándolo")
    func laFechaSobreviveALaNube() throws {
        let dir = try carpeta(); defer { discardTestStoreDirectory(dir) }
        let caso = try caso(dir)
        let antes = [caso.applePay.createdAt, caso.correo.createdAt]
        try pasarPorLaNube(caso, [caso.applePay, caso.correo])
        #expect([caso.applePay.createdAt, caso.correo.createdAt] == antes)

        let claves = try resolver(caso, .compartido)
        #expect(claves.avisos.contains(ClaveBorrador.de(antes[0])))
        // Y no ha dejado nada que volver a subir: con las dos fechas, lo que viaja es lo mismo.
        #expect(CanonicalTime.physicalMillis(from: recortada(antes[0])) == CanonicalTime.physicalMillis(from: antes[0]))
    }

    @Test("Una fecha distinta de verdad sí se aplica")
    func otraFechaSeAplica() throws {
        let context = try makeTestContext()
        let draft = InboxDraft(amount: -1, date: .now, sourceType: .applePay)
        context.insert(draft)
        draft.createdAt = Date(timeIntervalSinceReferenceDate: 820_252_803.141_592_653)
        let nueva = recortada(draft.createdAt.addingTimeInterval(0.001))
        let texto = try CanonicalTime.canonicalIsoMillis(CanonicalTime.physicalMillis(from: nueva))
        try #require(EntityApplyMap.inboxDraft.appliers["created_at"]).apply(draft, .string(texto), context)
        #expect(draft.createdAt == nueva)
    }

    // MARK: Los pendientes que ya estaban recortados

    private func recortada(_ fecha: Date) -> Date {
        Date(timeIntervalSince1970: Double(CanonicalTime.physicalMillis(from: fecha)) / 1_000)
    }

    @Test("Un pendiente que ya perdió sus decimales también cierra las dos tarjetas", arguments: Camino.allCases)
    func yaRecortado(_ camino: Camino) throws {
        let dir = try carpeta(); defer { discardTestStoreDirectory(dir) }
        let caso = try caso(dir)
        caso.applePay.createdAt = recortada(caso.applePay.createdAt)
        caso.correo.createdAt = recortada(caso.correo.createdAt)
        try caso.context.save()

        #expect(InboxArrivalJoin.joinPending(caso.correo, into: caso.applePay, context: caso.context))
        #expect(caso.tarjetas(try resolver(caso, camino).tarjetas) == caso.todas)
    }

    @Test("Dos pagos en el mismo milisegundo: con pareja exacta, cada uno cierra solo la suya")
    func mismoMilisegundo() {
        let base = Date(timeIntervalSinceReferenceDate: 820_252_800.25)
        let uno = ClaveBorrador.de(base.addingTimeInterval(0.000_2)), otro = ClaveBorrador.de(base.addingTimeInterval(0.000_7))
        let t = L.tarjetas(deBorradores: [uno], vinculos: ["applepay:uno": [uno], "applepay:otro": [otro]], correos: [:])
        #expect(t.applePay == ["applepay:uno"])
    }

    @Test("Una clave con decimales y sin pareja no cierra nada, y el milisegundo de al lado tampoco")
    func sinPareja() {
        let base = Date(timeIntervalSinceReferenceDate: 820_252_800.25)
        let vinculos = ["applepay:uno": [ClaveBorrador.de(base.addingTimeInterval(0.000_2))]]
        for ajena in [0.000_5, 0.001, -0.001, .infinity, .nan] {
            let claves: Set<String> = [ClaveBorrador.de(base.addingTimeInterval(ajena))]
            #expect(L.tarjetas(deBorradores: claves, vinculos: vinculos, correos: [:]) == .init())
        }
    }
}
