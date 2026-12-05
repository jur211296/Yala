//
//  RecargaApuntadaAlVolver.swift
//  Yala
//
//  Tirones de 2.3.1 (encargo 1, 5-dic-2026). Presupuestos y Pagos planificados recargaban con cada `dataVersion`
//  aunque Planificación estuviera oculta. Su `onAppear` no recarga (solo calcula), así que no basta con callar el
//  observador: lo que llega oculto se APUNTA y se recarga al volver a la vista.
//
//  Dos sitios lo recogen, porque ninguno solo llega siempre: el `onAppear` de la lista (síncrono, antes de su cálculo:
//  `cargarLoApuntado` de cada vista) y la vuelta de la página a la vista (`\.isRootPageShown`), que es lo único que corre cuando la lista tiene
//  un detalle encima —el detalle de un presupuesto sigue a su fila de la lista y se quedaría con las cifras de antes—.
//  El que llega primero se lo lleva; el otro no repite.
//

import SwiftUI

struct RecargaApuntadaAlVolver: ViewModifier {
    let dataVersion: Int
    let paginaVisible: Bool
    @Binding var recargaApuntada: Bool
    /// La recarga de siempre (con su freno de 150 ms).
    let recargar: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: dataVersion) { alLlegarDatos() }
            .onChange(of: paginaVisible) { _, visible in alVolverALaVista(visible) }
    }

    private func alLlegarDatos() {
        guard PaginaOcultaEspera.decidir(paginaVisible: paginaVisible) == .calcularAhora else {
            recargaApuntada = true
            return
        }
        recargar()
    }

    private func alVolverALaVista(_ visible: Bool) {
        guard visible, recargaApuntada else { return }
        recargaApuntada = false
        recargar()
    }
}
