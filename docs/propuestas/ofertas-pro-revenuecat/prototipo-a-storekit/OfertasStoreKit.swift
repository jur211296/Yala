// PROTOTIPO — no se compila en la app (vive en docs/). Opción A: ofertas de Yala Pro con StoreKit 2 y el gateway.
// Lote P15 (card «Comparar ofertas de Pro»). Muestra el código que haría falta para cada tipo de oferta.

import StoreKit
import SwiftUI

// 1. Oferta de introducción (el mes gratis). YA EXISTE: la aplica Apple sola a quien tiene derecho
//    (`StoreKitManager.loadProducts` mide `isEligibleForIntroOffer`).

// 2. Oferta de recuperación (win-back, iOS 18+). Se configura en App Store Connect (duración pagada mínima de 1 a 24
//    meses, tiempo desde la última suscripción, espera entre ofertas). Apple la enseña sola en su hoja, o la app la
//    compra pasando la opción:
func comprarConRecuperacion(_ product: Product) async throws -> Product.PurchaseResult? {
    guard let status = try await product.subscription?.status.first,
          case .verified(let renewal) = status.renewalInfo,
          let offerID = renewal.eligibleWinBackOfferIDs.first,
          let offer = product.subscription?.winBackOffers.first(where: { $0.id == offerID }) else { return nil }
    return try await product.purchase(options: [.winBackOffer(offer)])
}

// 3. Códigos de oferta (Black Friday, campañas con influencers). Se crean en App Store Connect; la app solo abre la hoja.
struct CanjearCodigo: View {
    @State private var muestraHoja = false
    var body: some View {
        Button("Canjear código") { muestraHoja = true }
            .offerCodeRedemption(isPresented: $muestraHoja) { _ in }
    }
}

// 4. Ofertas promocionales (a quien ya está suscrito o estuvo: «3 meses a mitad de precio»). Necesitan una firma del
//    servidor con la llave de App Store Connect: un endpoint nuevo en el gateway (`POST /storekit/promo-signature`),
//    que devuelve la firma JWS. La app compra con ella:
func comprarConPromocion(_ product: Product, offerID: String, firmaJWS: String) async throws -> Product.PurchaseResult {
    try await product.purchase(options: [.promotionalOffer(offerID, compactJWS: firmaJWS)])
}

// 5. Campaña remota (qué oferta y en qué momento) sin build nueva: una fila de configuración en el gateway
//    (el mismo remote-config de hoy) con `campaña`, `desde`, `hasta`, `ofertaID` y `tope por persona`. La hoja de Pro la
//    lee al abrirse. Analítica: los avisos de App Store Server Notifications V2 que el gateway ya recibe
//    (`/webhooks/appstore`, evento `appstoreNotification`) más un campo `offerIdentifier`.
