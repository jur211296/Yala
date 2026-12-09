#if DEBUG
import Combine
import SwiftUI

/// Recarga en caliente (solo simulador, `scripts/hot-reload/`). SwiftUI no vuelve a evaluar un `body` ya
/// montado cuando InjectionLite sustituye sus funciones, así que este modificador remonta la raíz al recibir
/// `INJECTION_BUNDLE_NOTIFICATION`. Precio medido: cada recarga cierra las hojas, sube el scroll y vuelve la
/// navegación a la raíz; los datos de SwiftData siguen. Sin el motor inyectado, la notificación nunca llega
/// y esto no hace nada. Fuera de DEBUG no existe: `docs/hot-reload-swift.md`, tabla «Binarios».
struct HotReloadRemount: ViewModifier {
    @State private var tick = 0

    func body(content: Content) -> some View {
        content
            .id(tick)
            .onReceive(
                NotificationCenter.default
                    .publisher(for: Notification.Name("INJECTION_BUNDLE_NOTIFICATION"))
                    .receive(on: DispatchQueue.main)
            ) { _ in
                tick &+= 1
            }
    }
}

extension View {
    func hotReloadRemount() -> some View {
        modifier(HotReloadRemount())
    }
}
#endif
