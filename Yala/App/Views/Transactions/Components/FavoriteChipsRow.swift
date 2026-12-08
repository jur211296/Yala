//
//  FavoriteChipsRow.swift
//  Yala
//
//  El icono y el color de un favorito. Hasta la hoja B1 (2026-11-20) este fichero llevaba también la fila de favoritos
//  con nombre y monto (UX 2.2 · L2-13); la sustituye `IconFavoritesRow` (`NuevoRegistroB1Pieces.swift`), de solo icono.
//

import SwiftData
import SwiftUI

/// Icono y color de un favorito: los de su categoría; los de transferencia, los de su cuenta de destino (lote 2.4:
/// todas llevaban ⇄ y en la fila de solo iconos de Nuevo registro no se distinguían). Sin destino, o si esa cuenta ya no
/// existe, el ⇄ de transferencia (L2-14). Lo usan la lista de favoritos y la fila de Nuevo registro.
struct FavoriteChipStyle {
    let iconName: String
    let color: Color

    /// El icono y el color de un favorito de transferencia, sin vista ni SwiftData: los de su destino o, sin él, ⇄.
    struct Transferencia: Equatable {
        let iconName: String
        /// `nil`: el color de las transferencias (`TransactionType.transfer.color`).
        let colorHex: String?

        static let generica = Transferencia(iconName: "arrow.left.arrow.right", colorHex: nil)

        static func estilo(destinoIcono: String?, destinoColorHex: String?) -> Transferencia {
            guard let icono = destinoIcono, !icono.isEmpty, let color = destinoColorHex, !color.isEmpty else {
                return generica
            }
            return Transferencia(iconName: icono, colorHex: color)
        }
    }

    init(favorite: FavoritePayment) {
        if favorite.type == .transfer {
            let destino = favorite.destinationAccount.flatMap { $0.isDeleted ? nil : $0 }
            let estilo = Transferencia.estilo(destinoIcono: destino?.iconName, destinoColorHex: destino?.colorHex)
            iconName = estilo.iconName
            color = estilo.colorHex.map { Color(hex: $0) } ?? TransactionType.transfer.color
            return
        }
        iconName = favorite.subcategory?.iconName
            ?? favorite.subcategory?.category?.iconName
            ?? "star.fill"
        let colorHex = favorite.subcategory?.category?.colorHex
            ?? favorite.subcategory?.colorHex
            ?? AppConstants.defaultColorHex
        color = Color(hex: colorHex)
    }
}
