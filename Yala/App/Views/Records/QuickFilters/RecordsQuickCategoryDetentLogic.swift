//
//  RecordsQuickCategoryDetentLogic.swift
//  Yala
//
//  A qué altura va la hoja de «Categoría ▾» de Registros (Jürgen, 23-nov, pruebas de 2.3 en el iPhone). Tocar una
//  categoría saca sus subcategorías DEBAJO de la rejilla, y a media altura quedaban fuera de la vista: no se notaba que
//  habían aparecido. Ahora la hoja abre a media altura solo si no hay nada elegido; con algo elegido, abre grande; y
//  al elegir una categoría sube a grande y se desplaza hasta sus subcategorías, para que se vean enteras.
//
//  SwiftUI no mueve una hoja ya presentada al cambiar su `selection` (medido, `swiftui-ds.md`): la sube
//  `growsSheetToLarge`, por la hoja de UIKit. Esto solo decide CUÁNDO.
//

import SwiftUI

enum RecordsQuickCategoryDetentLogic {
    private typealias Selection = RecordsQuickCategorySelectionLogic

    /// Hay alguna categoría elegida (entera o a medias) entre las que se ofrecen.
    static func hasChosenCategory<C: Hashable, S: Hashable>(
        _ entries: [RecordsQuickCategorySelectionLogic.Entry<C, S>],
        in expanded: Set<S>
    ) -> Bool {
        entries.contains { Selection.isChosen($0, in: expanded) }
    }

    /// Al abrir: media altura sin nada elegido; grande si ya había una categoría elegida, para ver sus subcategorías.
    static func initialDetent<C: Hashable, S: Hashable>(
        _ entries: [RecordsQuickCategorySelectionLogic.Entry<C, S>],
        expanded: Set<S>
    ) -> PresentationDetent {
        hasChosenCategory(entries, in: expanded) ? .large : .medium
    }

    /// La categoría que el toque acaba de elegir (antes no lo estaba), o `nil`. Sus subcategorías salen debajo: la hoja
    /// sube y se desplaza hasta ellas. Quitar una categoría, o tocar una subcategoría, no da ninguna.
    static func newlyChosen<C: Hashable, S: Hashable>(
        _ entries: [RecordsQuickCategorySelectionLogic.Entry<C, S>],
        before: Set<S>,
        after: Set<S>
    ) -> C? {
        entries.first { !Selection.isChosen($0, in: before) && Selection.isChosen($0, in: after) }?.id
    }

    /// Dónde queda el borde de arriba de la vista al enseñar las subcategorías de la categoría recién elegida, en puntos del
    /// contenido de la hoja (0 = arriba del todo). La rejilla y un grupo de subcategorías no caben juntos en un iPhone, y
    /// bajar «hasta el final» dejaba la fila de arriba medio tapada por la barra de la hoja (Jürgen, 28-nov): para elegir
    /// otra de esa fila había que subir un poco. Ahora se baja lo justo para que el grupo quepa entero y se para en el
    /// borde de una fila: la de arriba se ve entera o no se ve.
    /// - Parameters:
    ///   - rowTops: el borde de arriba de cada fila de la rejilla que ya se pintó.
    ///   - groupTop, groupBottom: el grupo de subcategorías que hay que enseñar.
    ///   - viewport: el alto que se ve, sin la barra de arriba ni la de «Listo».
    ///   - margin: el aire sobre la fila de arriba y bajo el grupo.
    static func revealTop(
        rowTops: [CGFloat], groupTop: CGFloat, groupBottom: CGFloat, viewport: CGFloat, margin: CGFloat
    ) -> CGFloat {
        let needed = groupBottom + margin - viewport
        guard needed > 0 else { return 0 }
        if let row = rowTops.sorted().first(where: { $0 - margin >= needed && $0 < groupTop }) {
            return row - margin
        }
        // Ninguna fila deja el grupo entero a la vista: el grupo, arriba.
        return max(0, groupTop - margin)
    }

    /// El aire que hace falta bajo el último grupo para poder parar en el borde de una fila: sin él, la hoja no baja más
    /// allá del final y volvería a cortar la fila de arriba. Con `slack` de más siempre que baje, de margen frente al
    /// redondeo de los altos medidos: si falta un punto, la hoja topa antes y la fila vuelve a quedar cortada.
    static func extraBottomRoom(revealTop: CGFloat, contentHeight: CGFloat, viewport: CGFloat, slack: CGFloat) -> CGFloat {
        guard revealTop > 0 else { return 0 }
        return max(0, (revealTop + viewport - contentHeight).rounded(.up)) + slack
    }

    /// El borde de arriba de cada fila de la rejilla: el más alto de sus tarjetas (una tarjeta más baja va centrada).
    static func rowTops(tileTops: [Int: CGFloat], columns: Int) -> [CGFloat] {
        guard columns > 0 else { return [] }
        let rows = Dictionary(grouping: tileTops, by: { $0.key / columns })
        return rows.keys.sorted().compactMap { rows[$0]?.map(\.value).min() }
    }

    /// El toque eligió una categoría nueva: la hoja sube a grande.
    static func growsToLarge<C: Hashable, S: Hashable>(
        _ entries: [RecordsQuickCategorySelectionLogic.Entry<C, S>],
        before: Set<S>,
        after: Set<S>
    ) -> Bool {
        newlyChosen(entries, before: before, after: after) != nil
    }
}
