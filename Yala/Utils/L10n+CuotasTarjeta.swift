//
//  L10n+CuotasTarjeta.swift
//  Yala
//
//  Los textos de las cuotas dentro de la tarjeta (card YAL-397): las tres partes de la hoja de la tarjeta («Pagas en el
//  corte», «Próximo corte», «En cuotas · baja sola»), el enlace a la lista y la fila de cada compra con su fin. Viven en
//  `Localizable.strings` (16 idiomas), junto a los del estado de cuenta (`creditCardStatement.*`), con el prefijo
//  `cuotasTarjeta.`. No van en `HojaCuentaTarjeta.strings`: esa tabla es solo de la hoja y su test fija sus claves.
//

import Foundation

extension L10n {
    enum CuotasTarjeta {
        private static func s(_ key: String) -> String { cadena("cuotasTarjeta.\(key)") }

        /// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → la clave).
        static func cadena(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            let variante = NSLocalizedString(key, bundle: resolution.bundle, value: sentinel, comment: "")
            if variante != sentinel { return variante }
            if let parent = resolution.parentBundle {
                let padre = NSLocalizedString(key, bundle: parent, value: sentinel, comment: "")
                if padre != sentinel { return padre }
            }
            let main = NSLocalizedString(key, bundle: .main, value: sentinel, comment: "")
            return main == sentinel ? key : main
        }
        private static func f(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        // MARK: Hoja de la tarjeta

        /// «Pagas en el corte»: lo facturado que falta pagar (antes «Facturado»).
        static var pagasEnElCorte: String { s("payAtStatement") }
        /// «Próximo corte»: solo lo gastado desde el corte.
        static var proximoCorte: String { s("nextStatement") }
        /// «En cuotas · baja sola»: lo que las cuotas aún no facturan.
        static var enCuotas: String { s("inInstallments") }
        /// «Compras: 5». Sin plural a propósito: la tabla no tiene `.stringsdict` y el polaco o el japonés no caben en
        /// «una / varias» (`l10n.md`), como «Compras en cuotas: %d» del chip.
        static func compras(_ n: Int) -> String { f("purchases %d", n) }
        /// «Ver ›» al lado de las compras: abre la lista.
        static var ver: String { s("view") }
        /// VoiceOver del título de «En cuotas», sin el «· baja sola» que ya dice el detalle.
        static var enCuotasVoz: String { s("a11y.inInstallments") }
        /// VoiceOver de «En cuotas»: «baja sola con cada cuota».
        static var enCuotasDetalleVoz: String { s("a11y.inInstallmentsDetail") }
        /// VoiceOver del enlace: «Ver tus compras en cuotas».
        static var verComprasVoz: String { s("a11y.viewPurchases") }

        // MARK: Lista de cuotas de una tarjeta

        /// «Este corte bajan»: la cifra de arriba de la lista de una tarjeta.
        static var esteCorteBajan: String { s("list.thisStatement") }
        /// «Cuota 3 de 12 · S/ 533.25».
        static func cuotaDe(_ k: Int, _ n: Int, _ monto: String) -> String { f("row.installment", k, n, monto) }
        /// «queda · termina en oct 2027», bajo lo que queda.
        static func quedaTermina(_ mes: String) -> String { f("row.leftEndsIn", mes) }
        /// «Termina en oct 2027», cuando la compra aún no empieza.
        static func termina(_ mes: String) -> String { f("row.endsIn", mes) }
        /// VoiceOver de la fila: «Laptop, cuota 3 de 12, S/ 533.25 al mes, quedan S/ 4,799.25, termina en octubre de 2027».
        static func filaVoz(titulo: String, k: Int, n: Int, cuota: String, quedan: String, mes: String) -> String {
            f("row.a11y", titulo, k, n, cuota, quedan, mes)
        }
    }
}
