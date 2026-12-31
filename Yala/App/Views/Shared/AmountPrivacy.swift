//
//  AmountPrivacy.swift
//  Yala
//
//  «Ocultar montos»: el ojo junto a la cifra grande del Panel cambia `AppPreferences.panelAmountsHidden` y, desde el
//  30-dic-2026 (YAL-882, decisión 9 de Jürgen), **tapa los montos de TODA la app**, como en Yala web. Hasta entonces, solo
//  los del Panel y la lista de Compartido. Cada aparato guarda el suyo.
//
//  Quién tapa:
//  - `AppPreferences.currency`, `number` y compañía devuelven el texto ya tapado. Es por donde pasa casi todo.
//  - `AmountText` y las gráficas leen `\.amountsHidden`, que `tapaMontosConElOjo()` pone en la raíz de cada ventana. Las
//    hojas lo heredan: el detalle de algo también sale tapado.
//  - Un texto que ya trae el monto dentro (lo que escribe Yala IA, una frase guardada) va en `TextoConMontos`.
//  - Un eje o una etiqueta con formato propio, con `AmountPrivacy.text(_:hidden:)`.
//
//  Qué se sigue viendo, a propósito: el campo donde se escribe un monto, los ejemplos (no son dinero de la persona) y lo
//  que se manda a otros, que con viñetas no les diría nada (`currencySinTapar`).
//
//  La máscara tiene SIEMPRE el mismo largo: un número de más dígitos no puede delatarse por el ancho.
//  Las gráficas mantienen su forma (barras, líneas, tartas y porcentajes): dicen proporciones, no cuánto hay.
//  Dentro de una `.annotation` de Swift Charts el entorno no llega: ahí se pasa el valor leído en la vista.
//

import SwiftUI

enum AmountPrivacy {
    /// Lo que se pinta en el sitio de la cifra.
    static let mask = "•••••"

    /// El texto de un monto ya formateado, oculto: se queda con lo que va antes de la cifra (`S/`, `≈ PEN`) y cambia
    /// la cifra por la máscara. Un monto sin símbolo («2,3k» en un eje) queda solo en la máscara.
    ///
    /// Formato esperado, el de `AppPreferences.currency`: `[≈ ]<símbolo> [signo]<cifra>`. Lo que no tenga espacios es
    /// la cifra entera.
    static func masked(_ formatted: String) -> String {
        let parts = formatted
            .trimmingCharacters(in: .whitespaces)
            .split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count > 1 else { return mask }
        return parts.dropLast().joined(separator: " ") + " " + mask
    }

    /// `masked(_:)` si los montos están ocultos; si no, el texto tal cual.
    static func text(_ formatted: String, hidden: Bool) -> String {
        hidden ? masked(formatted) : formatted
    }

    /// Para una etiqueta de VoiceOver: «Monto oculto» en vez de la cifra. La máscara se leería viñeta a viñeta.
    @MainActor
    static func spoken(_ formatted: String, hidden: Bool) -> String {
        hidden ? L10n.Panel.amountHidden : formatted
    }

    /// El ojo, para un texto que se arma fuera de una vista (un ViewModel, una lógica). Lee lo guardado, así que no
    /// repinta nada al cambiar: una vista usa `\.amountsHidden` o `AppPreferences`.
    @MainActor
    static var ojoCerrado: Bool {
        UserDefaults.standard.bool(forKey: AppPreferences.Keys.panelAmountsHidden) && !SessionState.shared.isGroupsFocusedShell
    }

    // MARK: - Un texto con montos dentro

    /// Un importe dentro de una frase: la divisa (su símbolo o su código) pegada a una cifra, por delante o por detrás.
    /// «3 días», «38 %» o «2026» no llevan divisa y se quedan.
    private static let importe: NSRegularExpression? = {
        let nombres = Set(CurrencyCode.allCases.flatMap { [$0.rawValue, CurrencyCode.symbol(for: $0.rawValue)] })
            .filter { !$0.isEmpty }
            .sorted { $0.count == $1.count ? $0 < $1 : $0.count > $1.count }
            .map(NSRegularExpression.escapedPattern(for:))
            .joined(separator: "|")
        let espacio = "[ \\u00A0\\u202F]?"
        let cifra = "\\d+(?:[.,'’\\u00A0\\u202F]\\d+)*(?:[kKmM](?!\\p{L}))?"
        // Un código («PEN») empieza palabra; un símbolo puede ir pegado a unas letras («US$80»).
        let delante = "(?:(?<!\\p{L})|(?!\\p{L}))(\(nombres))(\(espacio))[-−+]?\(espacio)\(cifra)"
        let detras = "[-−+]?\(cifra)(\(espacio))(\(nombres))(?!\\p{L})"
        // «En 2026 S/ 1,200» o «1.234 € 3 veces»: con la divisa entre dos cifras no se sabe de cuál es, y se tapan las dos.
        let enMedio = "[-−+]?\(cifra)(\(espacio)(?:\(nombres))\(espacio))[-−+]?\(cifra)"
        do {
            return try NSRegularExpression(pattern: "\(enMedio)|\(delante)|\(detras)")
        } catch {
            #if DEBUG
            print("AmountPrivacy: Error compiling the amount pattern: \(error)")
            #endif
            return nil
        }
    }()

    /// La frase con cada importe tapado y su divisa a la vista. El formato (negrita, enlaces) se conserva.
    static func masked(in text: AttributedString) -> AttributedString {
        let plano = String(text.characters)
        guard let importe else { return text }
        var result = text
        let hallados = importe.matches(in: plano, range: NSRange(plano.startIndex..., in: plano))
        for hallado in hallados.reversed() {
            guard let rango = Range(hallado.range, in: plano) else { continue }
            let trozo = { (i: Int) in Range(hallado.range(at: i), in: plano).map { String(plano[$0]) } ?? "" }
            let hay = { (i: Int) in hallado.range(at: i).location != NSNotFound }
            let tapado = if hay(1) {
                mask + trozo(1) + mask
            } else if hay(2) {
                trozo(2) + (trozo(3).isEmpty ? " " : trozo(3)) + mask
            } else {
                mask + trozo(4) + trozo(5)
            }
            let desde = result.characters.index(result.startIndex, offsetBy: plano.distance(from: plano.startIndex, to: rango.lowerBound))
            let hasta = result.characters.index(desde, offsetBy: plano.distance(from: rango.lowerBound, to: rango.upperBound))
            var nuevo = AttributedString(tapado)
            nuevo.mergeAttributes(result[desde..<hasta].runs.first?.attributes ?? AttributeContainer())
            result.replaceSubrange(desde..<hasta, with: nuevo)
        }
        return result
    }

    static func masked(in text: String) -> String {
        String(masked(in: AttributedString(text)).characters)
    }
}

/// Un texto que ya trae los importes escritos (lo que cuenta Yala IA, una frase guardada): con el ojo cerrado los tapa.
struct TextoConMontos: View {
    private let texto: AttributedString
    @Environment(\.amountsHidden) private var amountsHidden

    init(_ texto: AttributedString) { self.texto = texto }
    init(_ texto: String) { self.texto = AttributedString(texto) }

    var body: some View {
        Text(amountsHidden ? AmountPrivacy.masked(in: texto) : texto)
    }
}

extension View {
    /// Baja el ojo a toda la ventana, hojas incluidas. Va en la raíz (`YalaApp.rootView`), por dentro de `AppPreferences`.
    func tapaMontosConElOjo() -> some View { modifier(TapaMontosConElOjo()) }
}

private struct TapaMontosConElOjo: ViewModifier {
    @Environment(AppPreferences.self) private var appPreferences

    func body(content: Content) -> some View {
        content.environment(\.amountsHidden, appPreferences.tapaMontos)
    }
}

extension EnvironmentValues {
    /// `true` con «Ocultar montos» puesto, en toda la ventana. Ver `AmountPrivacy`.
    @Entry var amountsHidden: Bool = false
}
