//
//  GroupsBridgeRestoreConvergence.swift
//  Yala
//
//  Paso 8 del rediseño de sesiones · **tras restaurar de iCloud dentro de «Activar Yala completo», cada
//  gasto de grupo existe DOS veces en lo personal**: las filas que el bridge creó durante la etapa
//  solo-grupos y las que vuelven con el corpus restaurado, del mismo `splitExpenseID`. Esto las converge.
//
//  **Lo que se hace, y por qué por separado:**
//
//  - **Gastos → re-puentear por id**, por el camino de cada sincronización (`bridgeRemoteExpenses`). En modo
//    completo conserva la transacción REAL restaurada (preserve+update), deduplica las virtuales y retira el
//    par de solo-grupos. Los gastos que solo existieron en la etapa solo-grupos quedan con la forma del modo
//    completo: su borrador de «¿de qué cuenta salió?» es el ponerse al día que el corpus restaurado no tiene.
//  - **Liquidaciones → NO se re-puentean.** `bridgeSettlement` borra TODA transacción de la liquidación
//    antes de recrearla, reales incluidas (`GroupTransactionBridge.swift`, «Idempotency: delete previous
//    TX/Drafts»): re-puentear se llevaría los pagos que la persona registró con su cuenta en su vida
//    anterior. Lo único duplicado ahí es la pata VIRTUAL —las dos etapas crean la misma—, y se quita solo esa.
//
//  **Salvo tras un borrado de filas que conservó los grupos** (`.importedRows`: «Restaurar → Empezar desde cero» de la
//  activación y el aviso tardío). Ese borrado se lleva TODA `TransactionItem`, reales incluidas, así que el motivo de
//  arriba no existe y sin re-puentear la cuenta de grupos cuenta lo prestado sin descontar lo ya cobrado o pagado. Lo
//  pide aparte (`markSettlementLegsPending`) y se hace AQUÍ, detrás del guard de sesión privada: en una sesión
//  solo-grupos el bridge crea la pata virtual sin el borrador de «¿de qué cuenta?», y nadie la re-puentearía después.
//  Solo las que se quedaron SIN NINGUNA pata: cualquier pata dice que alguien la re-puenteó después del borrado, y
//  el bridge borra todas sus transacciones antes de rehacerla, reales enlazadas incluidas. Una liquidación cuyo borrador
//  ya se aprobó no tiene pata real que la delate (la aprobación crea la transacción SIN `splitSettlementID`, `DraftService`
//  D7), pero sí su marca de aprobación: si se queda sin patas, el bridge rehace la virtual y no vuelve a preguntar
//  (`GroupSettlementDraftResolutionLogic`, ticket `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`).
//
//  **Durable**, porque lo que se difiere siendo una intención tiene que sobrevivir al proceso: si el import de
//  CloudKit no se asienta, o la app muere, la marca sigue y el retome del arranque
//  (`AppBootstrapper.retryPendingBridges`, con su gate de store listo) lo reintenta.
//

import Foundation
import SwiftData
import os

/// La intención de converger, que sobrevive al proceso.
nonisolated enum GroupsBridgeRestoreConvergenceStore {

    static let key = "fullModeActivation.groupsConvergencePending"

    /// Pide la convergencia ENTERA: todo lo local. Retira el alcance de una petición con exclusión que hubiera, y lo que un
    /// receptor esperaba del origen (`GroupsRemoteWipeDivision`): esta convergencia repone todo, también eso.
    static func markPending(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: excludedKey)
        GroupsRemoteWipeDivisionStore.clearAwaiting(defaults)
        defaults.set(true, forKey: key)
    }

    static func isPending(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key)
    }

    /// Retira la intención entera: la convergencia, su alcance y, si iba con ella, el re-puente de las liquidaciones. Lo que
    /// un receptor espera del origen NO: es de otra señal, y su convergencia todavía no se ha pedido.
    static func clear(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
        defaults.removeObject(forKey: settlementLegsKey)
        defaults.removeObject(forKey: excludedKey)
        defaults.removeObject(forKey: settlementWaitSinceKey)
    }

    /// Desde cuándo espera el re-puente de liquidaciones de un restaurar a ver el import
    /// (`GroupsBridgeRestoreConvergenceLogic.settlementLegsWaitForRestoreImport`). Se sella la primera vez que espera y se
    /// retira con la petición.
    static let settlementWaitSinceKey = "fullModeActivation.groupsConvergenceSettlementWaitSince"

    static func settlementWaitSince(_ defaults: UserDefaults = .standard, now: Date) -> Date {
        if let stamped = defaults.object(forKey: settlementWaitSinceKey) as? Date { return stamped }
        defaults.set(now, forKey: settlementWaitSinceKey)
        return now
    }

    // MARK: - El alcance: lo que repone OTRO dispositivo (ticket `a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere`)

    /// **Lo que esta convergencia NO repone, porque lo repone el origen de un vaciado** (`GroupsRemoteWipeDivision`). Sin
    /// esta key la petición es entera. Los ids, tal como los guarda la fila.
    static let excludedKey = "fullModeActivation.groupsConvergenceExcluded"

    struct Exclusion: Codable, Equatable {
        var expenseIDs: Set<String>
        var settlementIDs: Set<String>
    }

    /// El alcance de la petición puesta. `nil` es entera, y también un alcance que no se puede leer: un duplicado se
    /// concilia en el siguiente re-puente del gasto, y una fila que no vuelve no la ve nadie.
    static func exclusion(_ defaults: UserDefaults = .standard) -> Exclusion? {
        guard let data = defaults.data(forKey: excludedKey) else { return nil }
        do {
            return try JSONDecoder().decode(Exclusion.self, from: data)
        } catch {
            #if DEBUG
            print("GroupsBridgeRestoreConvergenceStore: Error: \(error)")
            #endif
            return nil
        }
    }

    /// ¿Hay una petición ENTERA puesta? Es la que repone todo.
    static func isWholePending(_ defaults: UserDefaults = .standard) -> Bool {
        isPending(defaults) && exclusion(defaults) == nil
    }

    /// **Pide la convergencia sin lo que repone otro dispositivo.** Con una petición entera ya puesta no cambia nada: la
    /// entera repone más. Con otra con exclusión, **la sustituye** (review adversarial, lente de grupos): su único llamador
    /// es el reparto de un vaciado, y el corte de la señal nueva ya se llevó lo que repuso el origen de la vieja, así que la
    /// exclusión vieja no describe nada. Intersecarlas repondría también lo que repone el origen nuevo.
    /// El alcance se escribe ANTES que la marca: un corte entre las dos lo deja dormido (la marca siguiente lo sustituye),
    /// mientras que al revés la convergencia correría entera y duplicaría lo del origen.
    static func markPending(excluding scope: Exclusion, _ defaults: UserDefaults = .standard) throws {
        guard !isWholePending(defaults) else { return }
        defaults.set(try JSONEncoder().encode(scope), forKey: excludedKey)
        defaults.set(true, forKey: key)
    }

    /// **Las patas de liquidación también vuelven**, y solo lo pide un borrado de filas que conservó los grupos
    /// (ticket `activation-start-fresh-drops-group-settlement-legs`). Viaja con la convergencia —la consume
    /// `convergeIfPending`, con sus guards— y no por `GroupsPendingBridgeIntent`, cuyo retome no espera a la sesión
    /// privada. Se escribe ANTES de `markPending()` en los call-sites: un corte entre las dos deja esta dormida (inocua:
    /// nunca pisa una pata real), mientras que al revés la convergencia correría sin las liquidaciones.
    static let settlementLegsKey = "fullModeActivation.groupsConvergenceSettlementLegs"

    static func markSettlementLegsPending(_ defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: settlementLegsKey)
    }

    static func isSettlementLegsPending(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: settlementLegsKey)
    }
}

/// La decisión pura: qué patas de liquidación sobran, y qué gastos quedan por converger.
nonisolated enum GroupsBridgeRestoreConvergenceLogic {

    /// Una pata de liquidación, en valores planos.
    struct SettlementLeg: Equatable {
        let settlementID: String
        let isSystemAccount: Bool
        let createdAt: Date
        /// El desempate entre dispositivos (`syncID`). Vacío: decide el orden del array.
        var tiebreak: String = ""
    }

    /// Los índices de las patas que se borran. Por liquidación, de las patas de cuenta de SISTEMA se queda
    /// una y el resto sobra. **Las patas de cuenta real no se borran nunca**: son el dinero que la persona movió, y aquí
    /// no se decide nada sobre él.
    ///
    /// **Se queda la MÁS NUEVA, empate el menor desempate** (2026-12-14; hasta ese día, la más antigua). Es la regla de la
    /// limpieza de sobrantes de cada sincronización (`GroupBridgeLeftoverLogic.settlementPlan`), que corre en TODOS los
    /// dispositivos: si aquí se quedara la antigua y allí la nueva, este teléfono borraría la nueva, otro la antigua, y al
    /// cruzarse los borrados por el espejo la liquidación se quedaba sin pata virtual. La nueva es además la del importe
    /// vigente: la restaurada es de antes de la etapa solo-grupos.
    static func settlementLegsToDelete(_ legs: [SettlementLeg]) -> [Int] {
        var bySettlement: [String: [Int]] = [:]
        for (index, leg) in legs.enumerated() where leg.isSystemAccount {
            bySettlement[leg.settlementID, default: []].append(index)
        }
        var toDelete: [Int] = []
        for indices in bySettlement.values where indices.count > 1 {
            let keep = indices.min { a, b in
                if legs[a].createdAt != legs[b].createdAt { return legs[a].createdAt > legs[b].createdAt }
                if legs[a].tiebreak != legs[b].tiebreak { return legs[a].tiebreak < legs[b].tiebreak }
                return a < b
            }
            toDelete.append(contentsOf: indices.filter { $0 != keep })
        }
        return toDelete.sorted()
    }

    /// Cuánto espera el re-puente de liquidaciones de un restaurar a ver el import (2026-12-14). Pasado, re-puentea igual:
    /// una cuenta cuyo iCloud no tiene nada que bajar no da nunca la prueba, y sin el re-puente la cuenta de grupos contaría
    /// lo prestado sin descontar lo cobrado.
    static let restoreImportWaitCeiling: TimeInterval = 24 * 60 * 60

    /// **¿El re-puente de liquidaciones espera al import del restaurar?** (ticket `dormant-convergence-request-from-a-groups-only-wipe`,
    /// opción B de Jürgen). La petición de liquidaciones de un «Vaciar datos» en solo-grupos se hereda al restaurar dentro de
    /// «Activar Yala completo», y es la única que repone las patas de esa etapa. Pero re-puentear antes de que baje lo
    /// restaurado crea una pata virtual y un borrador de «¿a qué cuenta llegó?» para un pago que la vida anterior ya había
    /// registrado: el borrador pregunta otra vez y, aprobado antes de que baje la marca, cuenta doble. La espera del store
    /// listo no lo prueba: abre también por el escape del store vacío (ningún import en 60 s), que es justo un restaurar
    /// lento. Espera mientras sea un restaurar sin el import visto en este proceso, hasta el techo.
    static func settlementLegsWaitForRestoreImport(isFromRestore: Bool, importSeen: Bool,
                                                   waitingSince: Date, now: Date) -> Bool {
        guard isFromRestore, !importSeen else { return false }
        let waited = now.timeIntervalSince(waitingSince)
        return waited >= 0 && waited < restoreImportWaitCeiling
    }

    /// Las liquidaciones confirmadas que se re-puentean tras un borrado de filas: **las que se quedaron sin ninguna
    /// pata**. Una pata, la que sea, dice que el sync la re-puenteó después del borrado, y re-puentearla borraría con ella
    /// las reales enlazadas. Las que no tienen nada son justo las que el borrado dejó así, y el bridge las crea una vez; si
    /// su borrador ya se aprobó, su marca de aprobación hace que no vuelva a preguntar (`GroupSettlementDraftResolutionLogic`).
    ///
    /// `excluded` son las que repone otro dispositivo (el origen de un vaciado, `GroupsRemoteWipeDivision`).
    static func settlementsToReBridge(
        confirmed: Set<UUID>, legSettlementIDs: Set<String>, excluded: Set<String> = []
    ) -> Set<UUID> {
        confirmed.filter { !legSettlementIDs.contains($0.uuidString) && !excluded.contains($0.uuidString) }
    }

    /// Los gastos que re-puentea una convergencia: todos los locales menos los que repone otro dispositivo.
    static func expensesToConverge(local: Set<UUID>, excluded: Set<String>) -> Set<UUID> {
        local.filter { !excluded.contains($0.uuidString) }
    }

    /// Los gastos que se pidió converger y el bridge no atendió.
    static func unattended(requested: Set<UUID>, attended: Set<UUID>) -> Set<UUID> {
        requested.subtracting(attended)
    }

    /// **¿El borrado por la señal de «Vaciar datos» de otro dispositivo se lleva filas posteriores al vaciado?** Sí si
    /// alguna transacción puenteada es POSTERIOR a la señal: todo lo anterior ya lo borró el origen, y lo posterior es su
    /// reposición —el caso del ticket— o sync de grupos nuevo. Solo entonces el receptor pide la convergencia; sin nada
    /// posterior, la petición del origen basta y pedir en los dos duplica (`DataWipeService.wipeLocallyForRemoteWipeSignal`).
    /// Estricto: el mismo instante no cuenta. **Sin hora de señal (≤ 0) no pide**: toda fila parecería posterior y volvería
    /// el duplicado de pedir siempre.
    ///
    /// **Desde el 2026-09-28 el receptor ya no se lleva esas filas posteriores** (`RemoteWipeCutLogic`): la pregunta sigue
    /// siendo el indicio de que el origen repuso, y el receptor pide para lo anterior que sí se lleva
    /// (`DataWipeService.wipeLocallyForRemoteWipeSignal`).
    static func remoteWipeTakesRowsTheOriginReconverged(bridgedRowsCreatedAt: [Date], signaledAt: Date) -> Bool {
        guard signaledAt.timeIntervalSince1970 > 0 else { return false }
        return bridgedRowsCreatedAt.contains { $0 > signaledAt }
    }
}

@MainActor
enum GroupsBridgeRestoreConvergence {

    private static let logger = Logger(subsystem: "com.yala", category: "CloudSync")

    // Desde la activación se llega por `AppBootstrapper.convergeGroupsBridgeInSession`, con la puerta del store listo del
    // arranque. Hasta el 1-dic-2026 había aquí una espera propia al import de CloudKit, que en la nube no llega nunca.

    /// Converge si la intención está puesta, y la retira solo si terminó. **Precondición del llamador:** haber
    /// probado que el store personal está listo (la quiescencia del import).
    ///
    /// Dos condiciones antes de escribir, y las dos son de seguridad, no de rendimiento:
    /// 1. **Ya hay sesión privada.** En una sesión solo-grupos el bridge borra las transacciones reales que
    ///    re-puentea; si la app murió antes de completar la activación, se espera a que se complete.
    /// 2. **El bridge está abierto** (sello de «empiezo de cero» y activación a medias, fuera).
    ///
    /// Devuelve si convergió (y retiró la intención): quien converge con la app ya montada avisa a las pantallas.
    /// ¿Se vio el import en este proceso? En iCloud, el primer import del espejo; en la nube, el primer tirón del motor.
    /// Sustituible en los tests.
    nonisolated(unsafe) static var restoreImportSeen: @MainActor () -> Bool = {
        switch StorageModeSignalRouter.quiescenceSource(mode: CloudSyncFlags.storageMode) {
        case .icloudImport: return iCloudSyncService.shared.hasCompletedFirstImport
        case .cloudEngine: return SyncQuiescenceCoordinator.shared.hasCompletedFirstPull
        }
    }

    @discardableResult
    static func convergeIfPending(context: ModelContext, defaults: UserDefaults = .standard,
                                  now: Date = .now) -> Bool {
        guard GroupsBridgeRestoreConvergenceStore.isPending(defaults) else { return false }
        guard SessionState.shared.hasPrivateSession else { return false }
        guard GroupTransactionBridge.isDomainOpenForBridge(defaults: defaults) else { return false }
        do {
            // Sin lo que repone el origen de un vaciado, si la petición lo trae (`GroupsRemoteWipeDivision`).
            let exclusion = GroupsBridgeRestoreConvergenceStore.exclusion(defaults)
            let expenseIDs = GroupsBridgeRestoreConvergenceLogic.expensesToConverge(
                local: Set(try context.fetch(FetchDescriptor<SplitExpense>()).map(\.id)),
                excluded: exclusion?.expenseIDs ?? [])
            let attended = try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: Array(expenseIDs))
            // **Lo NO atendido no se da por convergido** (review adversarial). `bridgeRemoteExpenses` devuelve
            // solo lo que atendió de verdad: un gasto cuyo member propio aún no resuelve vuelve sin tocar, y
            // retirar la intención con él dentro lo dejaría DOS veces en lo personal para siempre. Se entrega a
            // la intención durable que ya existe para eso, que lo reintenta en cada arranque con su tope de
            // intentos. Canal `.backend` porque todo grupo es hoy del backend: con `.cloudKit` el retome lo
            // clasificaría como abandonado y lo soltaría sin intentarlo.
            let unattended = GroupsBridgeRestoreConvergenceLogic.unattended(requested: expenseIDs, attended: attended)
            let settlementLegsPending = GroupsBridgeRestoreConvergenceStore.isSettlementLegsPending(defaults)
            // La petición de liquidaciones heredada de un «Vaciar datos» en solo-grupos espera a ver el import del
            // restaurar (opción B de Jürgen). Mientras espera, la petición se queda puesta y la vuelve a correr el arranque
            // siguiente; lo que repita un re-puente que se cruce con lo restaurado lo concilia la limpieza de cada
            // sincronización (`GroupBridgeRaceCleaner.convergeAfterSync`).
            let settlementsWait = settlementLegsPending && exclusion == nil
                && GroupsBridgeRestoreConvergenceLogic.settlementLegsWaitForRestoreImport(
                    isFromRestore: GroupsWholeConvergenceOrigin.isFromRestore(defaults),
                    importSeen: restoreImportSeen(),
                    waitingSince: GroupsBridgeRestoreConvergenceStore.settlementWaitSince(defaults, now: now),
                    now: now)
            let unattendedSettlements = settlementLegsPending && !settlementsWait
                ? try reBridgeSettlementLegs(context: context, excluded: exclusion?.settlementIDs ?? []) : []
            GroupsPendingBridgeIntent.arm(expenseIDs: unattended, settlementIDs: unattendedSettlements, channel: .backend)
            try dedupeSettlementVirtualLegs(context: context)
            guard !settlementsWait else {
                logger.notice("GroupsBridgeRestoreConvergence settlements deferred reason=restoreImportNotSeen")
                return true
            }
            GroupsBridgeRestoreConvergenceStore.clear(defaults)
            // La entera del restaurar ya corrió: la marca deja de describir ninguna petición. Sin esto, un borrado posterior
            // que pida su entera sin pasar por `markWipe` (los avisos de iCloud de `ContentView`) heredaba la espera al import
            // (revisor con checklist del 2026-12-14). Misma operación que la de un borrado.
            GroupsWholeConvergenceOrigin.markWipe(defaults)
            logger.notice("GroupsBridgeRestoreConvergence done unattended=\(unattended.count, privacy: .public) unattendedSettlements=\(unattendedSettlements.count, privacy: .public)")
            return true
        } catch {
            logger.notice("GroupsBridgeRestoreConvergence deferred reason=bridgeFailed")
            #if DEBUG
            print("GroupsBridgeRestoreConvergence: Error: \(error)")
            #endif
            return false
        }
    }

    /// Re-puentea las liquidaciones confirmadas que un borrado de filas dejó sin patas, y devuelve las que el bridge no
    /// atendió (member propio sin resolver): van a la intención durable con su tope, igual que los gastos.
    ///
    /// **Las de un grupo oculto no** (review adversarial del ticket `wipe-data-keeps-groups-but-drops-their-bridged-rows`).
    /// Un grupo borrado o retirado conserva su dominio con `isHiddenForAll`, y `bridgeSettlement`, a diferencia de
    /// `bridgeExpense`, no lo mira: re-puentearla dejaba la pata de la liquidación SIN la del gasto que la compensaba —el
    /// gasto de un grupo oculto no vuelve—, o sea una deuda fantasma en la cuenta de grupos y un borrador de un pago viejo.
    private static func reBridgeSettlementLegs(context: ModelContext, excluded: Set<String>) throws -> Set<UUID> {
        let hiddenZones = Set(try context.fetch(FetchDescriptor<SplitGroup>(
            predicate: #Predicate { $0.isHiddenForAll })).map(\.cloudKitZoneID))
        let confirmed = Set(try context.fetch(FetchDescriptor<SplitSettlement>())
            .filter { $0.isConfirmed && !hiddenZones.contains($0.groupZoneID) }.map(\.id))
        let legSettlementIDs = Set(try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitSettlementID != nil })).compactMap(\.splitSettlementID))
        let requested = GroupsBridgeRestoreConvergenceLogic.settlementsToReBridge(
            confirmed: confirmed, legSettlementIDs: legSettlementIDs, excluded: excluded)
        guard !requested.isEmpty else { return [] }
        let attended = try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: Array(requested))
        return GroupsBridgeRestoreConvergenceLogic.unattended(requested: requested, attended: attended)
    }

    private static func dedupeSettlementVirtualLegs(context: ModelContext) throws {
        let rows = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitSettlementID != nil }))
        // Una pata con la cuenta sin hidratar (ventana lazy) no entra en la decisión: no se sabe si es real.
        var candidates: [TransactionItem] = []
        var legs: [GroupsBridgeRestoreConvergenceLogic.SettlementLeg] = []
        for tx in rows {
            guard let settlementID = tx.splitSettlementID, let account = tx.account else { continue }
            candidates.append(tx)
            legs.append(.init(settlementID: settlementID, isSystemAccount: account.isSystemAccount,
                              createdAt: tx.createdAt, tiebreak: tx.syncID?.uuidString ?? ""))
        }
        let toDelete = GroupsBridgeRestoreConvergenceLogic.settlementLegsToDelete(legs)
        guard !toDelete.isEmpty else { return }
        for index in toDelete { context.delete(candidates[index]) }
        try context.save()
    }
}
