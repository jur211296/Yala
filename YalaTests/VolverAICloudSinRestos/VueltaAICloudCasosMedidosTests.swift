//
//  VueltaAICloudCasosMedidosTests.swift
//  YalaTests
//
//  Lote L21 · «Volver a iCloud sin restos». Lo que se MIDIÓ en los casos 2, 3 y 4, fijado en pruebas puras:
//
//  - Caso 2 (`reverse-exit-leaves-a-partial-copy-in-icloud`): la salida conserva la copia parcial de iCloud a propósito
//    (un reintento la aprovecha), y la vuelta al modo privado NO la baja sin avisar: la puerta privada del Welcome pregunta
//    con cifras cuando iCloud tiene datos.
//  - Caso 3 (`reverse-mount-can-reimport-a-late-leader-identity`): en una vuelta DIRECTA no hay pull después del montaje del
//    espejo —la verificación va antes—, así que lo que el espejo re-importe no choca con la copia de la nube. El único camino
//    con duplicado es la salida, y lo cierra `SalidaDeLaVueltaSinRestosTests`.
//  - Caso 4 (`reverse-of-a-migrated-account-sums-records-written-after-the-migration`): una cuenta migrada no pregunta qué
//    sumaría, aunque la sonda encontrara registros ajenos. Se REPRODUCE: el cambio es una decisión de producto que queda
//    propuesta en el artifact del lote, no se toma aquí.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote L21 · la vuelta a iCloud: lo medido en los casos 2, 3 y 4")
struct VueltaAICloudCasosMedidosTests {

    private typealias Machine = MigrationStateMachine

    // MARK: - Caso 2 · la copia parcial de iCloud

    @Test("caso 2 · la salida de la espera no toca la zona de iCloud: re-arma el apagado y descongela, nada más")
    func salida_noLimpiaLaZona() {
        for event in [MigrationEvent.reverseUploadCancelled(returnTo: .done),
                      .reverseUploadStalled(stalledSeconds: 259_200, definitiveStalledSeconds: 0,
                                            cause: .unknown, returnTo: .done)] {
            let outcome = Machine.transition(from: .reverseUpload, event: event, policy: .default)
            guard case let .transition(next, effects) = outcome else {
                Issue.record("\(event): la salida tiene que ser una transición"); continue
            }
            #expect(next == .done)
            #expect(effects == [.rearmMirrorOff, .reverseRollback],
                    "sin borrar el marcador ni lo exportado: la copia se conserva y un reintento la aprovecha")
        }
    }

    @Test("caso 2 · volver al modo privado con una copia en iCloud pregunta, con cifras, antes de bajar nada")
    func vueltaAPrivado_conCopiaEnICloud_pregunta() {
        let copiaParcial = ICloudPersonalCorpus(transactions: 120, accounts: 2, categories: 9, budgets: 0,
                                                oldestTransactionDate: nil, truncated: false)
        for device in [WelcomePrivateICloudGateLogic.DeviceDataReading.none, .present, .unreadable] {
            let decision = WelcomePrivateICloudGateLogic.decide(
                skipValidation: false, outcome: .measured(copiaParcial), deviceData: device)
            #expect(decision == .foundData(copiaParcial), "\(device): aviso con cifras y tres salidas, nunca seguir a ciegas")
        }
    }

    // MARK: - Caso 3 · en una vuelta directa no hay pull después del montaje

    @Test("caso 3 · la verificación (el pull de la vuelta) va ANTES del montaje del espejo")
    func verificacion_antesDelMontaje() {
        var phase = MigrationPhase.reverseVerify
        var visited: [MigrationPhase] = [phase]
        let script: [MigrationEvent] = [
            .reverseVerifyOutcome(.match), .reverseBackendFrozen, .reverseMirrorMounted, .reverseQuiescenceReached,
            .reverseZombiesDeleted, .reverseUUIDsRebound, .reverseDedupHealed,
        ]
        for event in script {
            guard case let .transition(next, _) = Machine.transition(from: phase, event: event, policy: .default) else {
                Issue.record("\(phase) + \(event) no es una transición"); return
            }
            phase = next
            visited.append(next)
        }
        #expect(phase == .reverseUpload)
        let mount = visited.firstIndex(of: .reverseMountMirror) ?? -1
        let verify = visited.firstIndex(of: .reverseVerify) ?? Int.max
        #expect(verify < mount, "el pull de la verificación nunca ve lo que importa el espejo")
    }

    @Test("caso 3 · ninguna fase posterior al montaje vuelve a drenar ni a verificar")
    func trasElMontaje_nadaVuelveAlPull() {
        let postMount: [MigrationPhase] = [
            .reverseMountMirror, .reverseReconcile(.awaitingQuiescence), .reverseReconcile(.deletingZombies),
            .reverseReconcile(.rebindingUUIDs), .reverseReconcile(.dedupHealed), .reverseUpload,
        ]
        let events: [MigrationEvent] = [
            .fatalError, .reverseVerifyOutcome(.mismatch(retriesSoFar: 0)), .reverseVerifyOutcome(.match),
            .reverseDrainCompleted, .reverseMirrorMounted, .reverseQuiescenceReached, .reverseZombiesDeleted,
            .reverseUUIDsRebound, .reverseDedupHealed, .reverseUploadCompleted,
            .reverseUploadCancelled(returnTo: .done),
        ]
        for phase in postMount {
            for event in events {
                guard case let .transition(next, _) = Machine.transition(from: phase, event: event, policy: .default)
                else { continue }
                #expect(next != .reverseDrainAll && next != .reverseVerify, "\(phase) + \(event) → \(next)")
            }
        }
    }

    // MARK: - Caso 4 · la cuenta migrada pregunta (YAL-26)

    /// Medido el 14-dic: con registros ajenos en la zona, la cuenta migrada no preguntaba y el espejo los sumaba. Desde la
    /// opción A de Jürgen pregunta, con el texto del otro dispositivo, y solo si la sonda encuentra algo.
    @Test("caso 4 · ARREGLADO: con registros ajenos en la zona, una cuenta migrada pregunta con su texto")
    func cuentaMigrada_pregunta() {
        let deOtroDispositivo = ICloudForeignCorpus(transactions: 3, groupTransactions: 0, accounts: 0, budgets: 0,
                                                    otherRecords: 0, truncated: false, fieldsUnread: false)
        #expect(ReverseICloudPriorDataLogic.gate(.measured(deOtroDispositivo)) == .ask(deOtroDispositivo))
        #expect(ReverseICloudPriorDataLogic.gate(.measured(.empty)) == .proceed)
        #expect(ReverseICloudPriorDataLogic.Origin(isBornCloud: false) == .migrated)
        #expect(ReturnToICloudSheetLogic.priorTitle(.migrated) == VueltaCuentaMigradaText.title)
        #expect(ReturnToICloudSheetLogic.priorTitle(.migrated) != ReturnToICloudSheetLogic.priorTitle(.bornCloud))
    }
}
