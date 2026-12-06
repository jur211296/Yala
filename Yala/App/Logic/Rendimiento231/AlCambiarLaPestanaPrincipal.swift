//
//  AlCambiarLaPestanaPrincipal.swift
//  Yala
//
//  Tirones 2.3.1 · 8 (6-dic-2026). Reaccionar al cambio de pestaña sin repintar la página entera.
//
//  Un `.onChange(of: navigation.selectedMainTab)` escrito en el `body` de una página LEE la pestaña elegida al evaluarlo,
//  y SwiftUI apunta esa lectura como dependencia de todo el `body`: cada cambio de pestaña, a cualquier pestaña, vuelve a
//  evaluar la página aunque esté oculta. Medido en el iPhone 14 con la cuenta real (TestFlight 2.3.1 (2)): al pasar a Más
//  o volver a Planificación, el hilo principal se iba en los `body` del Panel, Estadísticas, Registros y Reportes, ocultos
//  todos (`docs/rendimiento-2-3-1/verificacion/`, pilas de `mas-entrar` y `mas-volver-2`).
//
//  Este modificador hace la misma lectura dentro de SU `body`: al cambiar la pestaña solo se evalúa él, y la acción corre
//  igual que antes. ⇒ una página nueva que reaccione al cambio de pestaña pasa por aquí, no escribe el `onChange` a pelo.
//

import SwiftUI

private struct AlCambiarLaPestanaPrincipal: ViewModifier {
    @Environment(SceneNavigation.self) private var navigation
    let accion: (_ anterior: AppTab, _ nueva: AppTab) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: navigation.selectedMainTab) { anterior, nueva in accion(anterior, nueva) }
    }
}

extension View {
    /// `.onChange(of: navigation.selectedMainTab)` sin que la página que lo lleva se repinte en cada cambio de pestaña.
    func alCambiarLaPestanaPrincipal(_ accion: @escaping (_ anterior: AppTab, _ nueva: AppTab) -> Void) -> some View {
        modifier(AlCambiarLaPestanaPrincipal(accion: accion))
    }
}
