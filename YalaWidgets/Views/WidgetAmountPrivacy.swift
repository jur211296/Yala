//
//  WidgetAmountPrivacy.swift
//  YalaWidgets
//
//  Todo monto de un widget pasa por aquí: con el ojo de «Ocultar montos» cerrado sale el símbolo y la máscara, y VoiceOver
//  dice «Monto oculto». El criterio es el del Panel (`AmountPrivacy`): barras, aros, curvas y porcentajes se quedan,
//  porque dicen proporciones, no cuánto hay, y ningún widget deja a la vista una cifra con la que deducir las demás.
//  `YalaTests/WidgetsOjoYCurva/` vigila que ningún otro archivo escriba un monto por su cuenta.
//

import SwiftUI

enum WidgetAmountPrivacy {
    static var isHidden: Bool { WidgetDataService.amountsHidden }

    static var hiddenLabel: String { String(localized: "widget.ui.amountHidden", bundle: .main) }

    /// Un monto dentro de una frase o suelto en un texto: «S/ 1,200» o, con el ojo cerrado, «S/ •••••».
    static func text(
        value: Double,
        symbol: String,
        fractionDigits: Int,
        forceSign: Bool = false,
        isEstimate: Bool = false
    ) -> String {
        guard !isHidden else { return WidgetInsightsLogic.hiddenAmount(symbol: symbol, isEstimate: isEstimate) }
        return WidgetAmountSplitter.split(
            value: value,
            symbol: symbol,
            fractionDigits: fractionDigits,
            forceSign: forceSign,
            isEstimate: isEstimate
        ).accessibilityFormatted
    }

    /// La cifra corta de la pantalla bloqueada, que va sin símbolo: con el ojo cerrado, solo la máscara.
    static func compact(_ value: Double) -> String {
        isHidden ? WidgetInsightsLogic.amountMask : WidgetInsightsLogic.compactAmount(value, locale: .current)
    }

    /// El texto de VoiceOver de una frase que puede llevar montos.
    static func spoken(_ text: String) -> String {
        WidgetInsightsLogic.spokenHiddenAmounts(text, label: hiddenLabel)
    }
}

/// Un texto con montos dentro: se pinta tal cual y VoiceOver lee «Monto oculto» en vez de la máscara.
struct WidgetAmountPhrase: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .accessibilityLabel(Text(WidgetAmountPrivacy.spoken(text)))
    }
}
