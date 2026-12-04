//
//  GroupBridgeChosenCategoryLogic.swift
//  Yala
//
//  Card «Compartido: ¿tu registro sigue la categoría nueva al editar un gasto de grupo?» (decisión A de Jürgen, 3-dic-2026)
//  · qué hace el puente con la categoría de TU registro de un gasto de grupo cuando el gasto cambia de categoría, en
//  «Editar» en tu teléfono o desde el de otro miembro. Hasta ese día el puente solo rellenaba una categoría vacía: tu
//  registro se quedaba con la vieja aunque nunca la hubieras tocado.
//
//  La regla: **si la categoría la elegiste tú, se respeta; si vino del grupo sin que la tocaras, tu registro sigue la
//  nueva.** Para saberlo, tu registro guarda qué categoría le puso el grupo (`TransactionItem.subcategoryFromGroupID`, el
//  `Subcategory.shortcutID`). Si sigue teniendo esa, no la tocaste. Si tiene otra, la cambiaste tú por cualquier camino —
//  el formulario, la Bandeja, la edición múltiple, mover registros de categoría, un teléfono con una versión anterior—, y
//  ninguno de esos caminos necesita marcar nada: el único que escribe el campo es el puente.
//
//  Un registro de antes de esta versión no tiene el campo y no se sabe de dónde salió su categoría: se conserva, que es lo
//  que hacía Yala. Si en una pasada ya tiene la del grupo, se apunta (`adopt`) y desde ahí la sigue.
//
//  Como la regla de la cuenta (card 8933, `GroupBridgeEditedAccountLogic`), es una decisión pura y el puente solo la aplica.
//

import Foundation

nonisolated enum GroupBridgeChosenCategoryLogic {

    enum Decision: Equatable {
        /// No cambia ni la categoría ni el campo.
        case keep
        /// Tu registro no tenía categoría y el grupo resuelve una: se pone la del grupo y se apunta.
        case fill
        /// Tu registro tenía la que puso el grupo y el grupo cambió: se pone la nueva y se apunta.
        case follow
        /// Tu registro ya tiene la del grupo pero no estaba apuntada (registro de antes, o la elegiste tú y el grupo pasó a
        /// esa misma): se apunta, sin tocar la categoría, para que siga el próximo cambio.
        case adopt
    }

    /// - Parameters:
    ///   - currentSubcategoryID: la categoría que tiene hoy tu registro (`nil` si no tiene).
    ///   - groupSubcategoryID: la que el gasto del grupo resuelve en este teléfono (`nil` si no resuelve ninguna que tu
    ///     registro pueda llevar: sin coincidencia, de sistema o de ingreso fuera de una venta).
    ///   - fromGroupRaw: lo que guarda `TransactionItem.subcategoryFromGroupID` (`nil` en un registro de antes).
    static func decide(
        currentSubcategoryID: UUID?,
        groupSubcategoryID: UUID?,
        fromGroupRaw: String?
    ) -> Decision {
        // Sin categoría que seguir no hay nada que hacer: tampoco se borra la tuya.
        guard let groupSubcategoryID else { return .keep }
        guard let currentSubcategoryID else { return .fill }
        let fromGroup = fromGroupRaw.flatMap(UUID.init(uuidString:))
        if currentSubcategoryID == groupSubcategoryID {
            return fromGroup == groupSubcategoryID ? .keep : .adopt
        }
        // Distinta de la del grupo: la sigue solo si es justo la que el grupo le había puesto (no la tocaste). Sin campo o
        // con otra cosa apuntada, la elegiste tú (o no se sabe): se respeta.
        guard let fromGroup, fromGroup == currentSubcategoryID else { return .keep }
        return .follow
    }

    /// ¿La decisión pone la categoría del grupo en el registro?
    static func setsGroupSubcategory(_ decision: Decision) -> Bool {
        switch decision {
        case .fill, .follow: return true
        case .keep, .adopt: return false
        }
    }

    /// ¿La decisión apunta la categoría del grupo en el campo?
    static func stampsFromGroup(_ decision: Decision) -> Bool {
        switch decision {
        case .fill, .follow, .adopt: return true
        case .keep: return false
        }
    }
}
