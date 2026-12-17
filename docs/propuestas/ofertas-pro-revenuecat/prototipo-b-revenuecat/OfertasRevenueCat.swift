// PROTOTIPO — no se compila ni se mergea a la app (vive en docs/). Opción B: ofertas con el SDK de RevenueCat.
// Lote P15. Para correrlo hace falta un proyecto de RevenueCat y su llave pública (`appl_…`): NO se creó, es paso de
// Jürgen. Paquete: https://github.com/RevenueCat/purchases-ios-spm (RevenueCat + RevenueCatUI).

import RevenueCat
import RevenueCatUI
import SwiftUI

// Arranque: sustituye a la mitad de `StoreKitManager` (productos, derecho, restaurar).
func configurarRevenueCat(usuarioYala: String?) {
    Purchases.logLevel = .warn
    Purchases.configure(withAPIKey: "<LLAVE_PUBLICA_DE_JURGEN>", appUserID: usuarioYala)
}

// ¿Tiene Pro? El derecho «pro» se define en el panel de RevenueCat.
func tienePro() async throws -> Bool {
    try await Purchases.shared.customerInfo().entitlements["pro"]?.isActive == true
}

// «Ya estuvo»: RevenueCat lo da hecho (lo mismo que hoy sacamos de `Transaction.all`).
func yaEstuvo() async throws -> Bool {
    let info = try await Purchases.shared.customerInfo()
    return info.entitlements["pro"].map { !$0.isActive } ?? false
}

// Pantalla de pago remota: el diseño, los textos y la oferta se cambian en el panel, sin build. Con «Targeting» el
// panel elige qué oferta ve cada segmento (país, quien ya estuvo, versión) y con «Experiments», la prueba A/B.
struct PaginaProRemota: View {
    var body: some View {
        PaywallView(displayCloseButton: true)
    }
}

// Ofertas promocionales sin servidor propio: RevenueCat firma por nosotros (subimos la llave .p8 a su panel).
func comprarConPromocion(_ producto: StoreProduct, _ descuento: StoreProductDiscount) async throws {
    let oferta = try await Purchases.shared.promotionalOffer(forProductDiscount: descuento, product: producto)
    _ = try await Purchases.shared.purchase(product: producto, promotionalOffer: oferta)
}

// Recuperación (win-back de Apple) y códigos de oferta: los mismos de App Store Connect; el SDK los presenta.
func canjearCodigo() { Purchases.shared.presentCodeRedemptionSheet() }
