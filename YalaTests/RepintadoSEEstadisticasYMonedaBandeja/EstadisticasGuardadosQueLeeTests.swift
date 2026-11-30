//
//  EstadisticasGuardadosQueLeeTests.swift
//  YalaTests
//
//  Repintado SE, Estadísticas y moneda en la Bandeja (29-nov-2026), punto 3. Volver a Resumen o a Distribución recargaba
//  y recalculaba la pasada entera tras CUALQUIER guardado de SwiftData. Medido en el simulador SE, con un guardado de la
//  nube cada 20 s que no tocaba nada de lo que Estadísticas lee: 4 de 4 vueltas recalculaban; sin esos guardados, 0 de 2.
//  La firma de entrada cuenta ahora solo los guardados que pueden cambiar lo que la pantalla lee
//  (`StatisticsDataSaveCounter`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Estadísticas · solo los guardados que lee", .serialized)
@MainActor
struct EstadisticasGuardadosQueLeeTests {

    // MARK: - Qué cuenta

    @Test("Un guardado que solo toca la Bandeja, los comercios o el estado del motor no cuenta")
    func soloLoQueNoLee_noCuenta() {
        #expect(!StatisticsDataSaveCounter.touchesStatistics(entityNames: ["MerchantMemory"]))
        #expect(!StatisticsDataSaveCounter.touchesStatistics(entityNames: ["InboxDraft", "SyncCursor", "SyncOutbox"]))
        #expect(!StatisticsDataSaveCounter.touchesStatistics(entityNames: []), "un guardado sin cambios no mueve nada")
    }

    @Test("Un guardado que toca movimientos, cuentas, tasas o un modelo que no está en la lista cuenta")
    func loQueLee_cuenta() {
        #expect(StatisticsDataSaveCounter.touchesStatistics(entityNames: ["TransactionItem"]))
        #expect(StatisticsDataSaveCounter.touchesStatistics(entityNames: ["MerchantMemory", "Account"]))
        #expect(StatisticsDataSaveCounter.touchesStatistics(entityNames: ["ExchangeRate"]))
        #expect(StatisticsDataSaveCounter.touchesStatistics(entityNames: ["ModeloQueAunNoExiste"]), "lo nuevo cuenta")
    }

    @Test("Un aviso que no se deja leer cuenta: no se sabe qué tocó")
    func avisoIlegible_cuenta() {
        #expect(StatisticsDataSaveCounter.touchesStatistics(entityNames: nil))
        #expect(StatisticsDataSaveCounter.entityNames(in: nil) == nil)
        #expect(StatisticsDataSaveCounter.entityNames(in: ["otra": 1]) == nil)
        #expect(StatisticsDataSaveCounter.entityNames(in: [
            ModelContext.NotificationKey.insertedIdentifiers.rawValue: "no es una lista",
        ]) == nil)
    }

    // MARK: - Con modelos de verdad

    @Test("Lee los modelos de un guardado real: comercio aprendido sí, movimiento no se pierde")
    func leeLosModelosDeUnGuardado() throws {
        let context = try makeTestContext()
        let merchant = MerchantMemory(merchantCanonical: "starbucks")
        context.insert(merchant)
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        try context.save()

        let soloComercio: [AnyHashable: Any] = [
            ModelContext.NotificationKey.insertedIdentifiers.rawValue: [merchant.persistentModelID],
        ]
        #expect(StatisticsDataSaveCounter.entityNames(in: soloComercio) == ["MerchantMemory"])
        #expect(!StatisticsDataSaveCounter.touchesStatistics(entityNames: StatisticsDataSaveCounter.entityNames(in: soloComercio)))

        let conCuenta: [AnyHashable: Any] = [
            ModelContext.NotificationKey.insertedIdentifiers.rawValue: [merchant.persistentModelID],
            ModelContext.NotificationKey.updatedIdentifiers.rawValue: [account.persistentModelID],
        ]
        #expect(StatisticsDataSaveCounter.touchesStatistics(entityNames: StatisticsDataSaveCounter.entityNames(in: conCuenta)))

        let invalidado: [AnyHashable: Any] = [
            ModelContext.NotificationKey.invalidatedAllIdentifiers.rawValue: [PersistentIdentifier](),
        ]
        #expect(StatisticsDataSaveCounter.entityNames(in: invalidado) == nil, "invalidarlo todo cuenta")
    }

    @Test("El contador sube con un guardado que lee y no con uno que no")
    func contador() async throws {
        let context = try makeTestContext()
        let merchant = MerchantMemory(merchantCanonical: "wong")
        context.insert(merchant)
        let account = makeTestAccount(context: context, name: "Interbank", currencyCode: "PEN")
        try context.save()

        let center = NotificationCenter()
        let counter = StatisticsDataSaveCounter(center: center)
        center.post(name: ModelContext.didSave, object: nil, userInfo: [
            ModelContext.NotificationKey.updatedIdentifiers.rawValue: [merchant.persistentModelID],
        ])
        try await Task.sleep(for: .milliseconds(50))
        #expect(counter.count == 0)
        center.post(name: ModelContext.didSave, object: nil, userInfo: [
            ModelContext.NotificationKey.updatedIdentifiers.rawValue: [account.persistentModelID],
        ])
        try await Task.sleep(for: .milliseconds(50))
        #expect(counter.count == 1)
    }

    // MARK: - Cableado

    /// La firma de entrada de Estadísticas cuenta con este contador, no con el de cualquier guardado: si vuelve a
    /// `StoreSaveCounter`, la recarga de más vuelve sin ningún rojo de lógica.
    @Test("La firma de entrada de Estadísticas usa el contador de lo que lee")
    func cableado() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let view = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Statistics/DetailContainerView.swift"), encoding: .utf8)
        #expect(view.contains("storeSaves: StatisticsDataSaveCounter.shared.count,"))
        #expect(!view.contains("storeSaves: StoreSaveCounter.shared.count"))
    }
}
