//
//  GroupDetailViewModel+MarcarTodo.swift
//  Yala
//
//  «Marcar todo como pagado» (YAL-892, GRU-30): un pago por deuda, con el mismo servicio que «Saldar».
//

import Foundation
import SwiftData

extension GroupDetailViewModel {

    /// Los pagos apuntados, o `nil` si no quedó ninguno: si uno falla, se quitan los que entraron. A medias, la cifra del
    /// grupo no diría ni lo de antes ni lo pedido. `apuntar` solo lo cambian las pruebas.
    func marcarTodoComoPagado(
        _ pedidas: [Debt], apuntar: ((Debt) throws -> SplitSettlement)? = nil
    ) -> [SplitSettlement]? {
        loadData()
        guard RecordarYMarcarTodoLogic.siguenIgual(pedidas, ahora: pagosPorMarcar) else {
            surfaceActionError(L10n.SaldosDeGrupo.cambiaron)
            return nil
        }
        var saved: [SplitSettlement] = []
        do {
            for debt in pedidas {
                saved.append(try (apuntar ?? apuntarPago)(debt))
            }
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error marking all as paid: \(error)")
            #endif
            // Si tampoco se pudo quitar lo que entró, se dice: queda un pago a la vista para borrarlo a mano.
            surfaceActionError(quitarPagos(saved)
                ? GroupsUserFacingErrorLogic.message(for: error) : L10n.Groups.Settlement.deleteFailed)
            return nil
        }
        DS.Haptic.success()
        loadData()
        return saved
    }

    /// Lo que «Marcar todo» puede apuntar con lo que hay guardado ahora. Mirar solo las deudas no basta: un pago por
    /// confirmar que llegó con la pregunta abierta no las cambia, y se pagaría dos veces.
    private var pagosPorMarcar: [Debt] {
        RecordarYMarcarTodoLogic.pagosPorMarcar(
            debts: debts, currentUserMemberID: currentMemberID,
            activeMemberIDs: Set(activeMembers.map { $0.id.uuidString }),
            payments: settlements.map {
                .init(fromMemberID: $0.fromMemberID, toMemberID: $0.toMemberID, amount: $0.amount,
                      currencyCode: $0.currencyCode, isConfirmed: $0.isConfirmed)
            },
            debtsWereConverted: debtsWereConverted)
    }

    /// El mismo pago que apunta «Saldar» con todo el importe.
    func apuntarPago(_ debt: Debt) throws -> SplitSettlement {
        try GroupExpenseService.shared.createSettlement(
            in: group,
            fromMemberID: debt.fromMemberID,
            toMemberID: debt.toMemberID,
            amount: debt.amount,
            currencyCode: debt.currencyCode,
            note: nil,
            date: .now,
            confirmed: SettlementSaldar23Logic.confirmsOnRecord(
                recorderMemberID: currentMemberID, fromMemberID: debt.fromMemberID, toMemberID: debt.toMemberID))
    }

    /// «Deshacer» del aviso: quita los pagos que siguen ahí, con un solo háptico.
    func deshacerMarcarTodo(_ settlements: [SplitSettlement]) {
        guard quitarPagos(settlements) else {
            surfaceActionError(L10n.Groups.Settlement.deleteFailed)
            return
        }
        DS.Haptic.success()
    }

    /// `false` si alguno no se pudo quitar. Lo que ya borró otro teléfono no cuenta como fallo.
    private func quitarPagos(_ settlements: [SplitSettlement]) -> Bool {
        guard !group.isDeleted, group.modelContext != nil else { return true }
        var todos = true
        for settlement in settlements where !settlement.isDeleted && settlement.modelContext != nil {
            do {
                try GroupExpenseService.shared.deleteSettlement(settlement, in: group)
            } catch {
                #if DEBUG
                print("GroupDetailViewModel: Error undoing mark all: \(error)")
                #endif
                todos = false
            }
        }
        loadData()
        return todos
    }
}
