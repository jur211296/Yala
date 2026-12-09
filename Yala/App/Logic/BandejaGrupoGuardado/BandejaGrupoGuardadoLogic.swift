//
//  BandejaGrupoGuardadoLogic.swift
//  Yala
//
//  «Dejar para después» guarda el grupo elegido en el borrador de la Bandeja (decisión A de Jürgen del 4-dic-2026,
//  ticket `2026-12-03-bandeja-dejar-para-despues-pierde-el-grupo`). Antes el grupo vivía solo en el `@State` del editor
//  y el borrador volvía como gasto personal.
//
//  El campo es `InboxDraft.chosenGroupID`: el UUID del grupo en minúsculas. Un borrador sin el campo (de antes, o de una
//  versión que no lo conoce) vuelve personal, como siempre.
//

import Foundation

enum BandejaGrupoGuardadoLogic {

    /// Lo que se guarda en el borrador para el grupo elegido en el editor. `nil` sin grupo (borrador personal).
    static func storedValue(for chosenGroupID: UUID?) -> String? {
        chosenGroupID?.uuidString.lowercased()
    }

    /// El grupo con el que vuelve el editor al abrir el borrador. Un valor ilegible se lee como «sin grupo»: el borrador
    /// sale personal, que es lo que veía antes de 2.3.1.
    static func restoredGroupID(from stored: String?) -> UUID? {
        guard let stored, !stored.isEmpty else { return nil }
        return UUID(uuidString: stored)
    }

    /// El grupo del editor una vez resueltos los grupos elegibles: si la persona salió del grupo, se archivó o el
    /// registro ya no es un gasto, el botón «Compartido» vuelve vacío (la misma regla que al pasar a ingreso).
    static func reconciled(_ chosenGroupID: UUID?, isExpense: Bool, eligibleGroupIDs: Set<UUID>) -> UUID? {
        InboxDraftGroupChipLogic.keepsChosenGroup(chosenGroupID, isExpense: isExpense, eligibleGroupIDs: eligibleGroupIDs)
            ? chosenGroupID : nil
    }

    /// Un borrador con un grupo guardado no se aprueba deslizando ni en «Aprobar todo»: lo registraría como gasto
    /// personal. Se abre su editor, donde «Guardar» lo convierte en gasto del grupo (o el botón vuelve vacío si el grupo
    /// ya no es elegible, y entonces se aprueba como personal).
    static func blocksQuickApproval(storedGroupID: String?) -> Bool {
        restoredGroupID(from: storedGroupID) != nil
    }
}
