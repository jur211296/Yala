//
//  RefrescoTrasPintar.swift
//  Yala
//
//  Tirones 2.3.1 · 5 (5-dic-2026). Entrar en Pagos planificados congelaba el hilo principal 902 ms con la cuenta real de
//  Jürgen (TestFlight, iPhone 14): las dos tarjetas de arriba —«Pagos que se repiten» (S1) y los avisos de precio y de
//  baja (S2)— leían el historial y detectaban en su `onAppear`, antes de que la página pintara su primer cuadro. La
//  detección sigue en el hilo principal (lee `@Model`), pero ahora corre DESPUÉS de pintar: la página entra sin esperar y
//  las tarjetas aparecen en cuanto terminan.
//
//  El contexto se ata a la generación del almacén (`BoundStoreContext`): entre la petición y el trabajo puede haber un
//  cambio de almacén en caliente (cierre de sesión), y leer con el contexto del almacén soltado aborta en el iPhone.
//

import SwiftData

@MainActor
final class RefrescoTrasPintar {

    /// Lo que espera el trabajo: un cuadro y algo, para que la página pinte antes de detectar.
    static let espera: Duration = .milliseconds(50)

    private var tarea: Task<Void, Never>?

    /// `true` mientras hay un refresco pedido que aún no corrió.
    var estaPendiente: Bool { tarea != nil }

    /// Pide el trabajo para después de pintar. Si ya había uno pedido, se queda ese: lee los datos al correr, así que ve
    /// también lo que cambió entre medias.
    func pedir(context: ModelContext, trabajo: @escaping @MainActor (ModelContext) -> Void) {
        guard tarea == nil else { return }
        var atado = BoundStoreContext()
        atado.bind(context)
        tarea = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: Self.espera)
            } catch {
                return
            }
            self?.tarea = nil
            guard let vivo = atado.liveContext else { return }
            trabajo(vivo)
        }
    }
}
