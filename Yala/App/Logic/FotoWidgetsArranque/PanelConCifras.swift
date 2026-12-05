//
//  PanelConCifras.swift
//  Yala
//
//  Tirones 2.3.1 · 5 (5-dic-2026). En el arranque en frío, con la cuenta real de Jürgen (3.078 registros, iPhone 14), el
//  hilo principal estaba al ~90 % durante 5 s: el cálculo del Panel (1,2 s) compartía el hilo con la foto de los widgets
//  (619 ms) y la reconciliación de Spotlight (627 ms), que empezaban 1-2 s después del arranque y se metían entre las
//  etapas del Panel. Las dos van por tramos que ceden, pero cada tramo que corre mientras el Panel calcula retrasa sus
//  cifras.
//
//  Ahora las dos esperan a que el Panel termine su primer cálculo. Con techo: si el Panel no se monta o no llega a
//  calcular (la shell de solo grupos, la bienvenida, un almacén vacío que espera a la nube), abren igual. El techo se
//  cuenta desde la PRIMERA espera, que llega en el paso 9 del arranque; una petición posterior al techo no espera nada.
//  El paso a segundo plano no pasa por aquí: `WidgetDataCache.flushPendingUpdate` hace la foto en el acto.
//

import Foundation

@MainActor
enum PanelConCifras {

    /// Lo que se espera como mucho al Panel desde la primera espera (los tests lo acortan).
    private(set) static var techo: Duration = .seconds(6)

    /// En el host de los unit tests no hay Panel que calcule: abierta, para que la foto pedida por un test no espere
    /// el techo. Sus propios tests la cierran con `reiniciarParaTests`.
    private(set) static var abierto = SwiftDataConfiguration.isRunningTests
    private static var esperando: [CheckedContinuation<Void, Never>] = []
    private static var reloj: Task<Void, Never>?

    /// El Panel terminó su primer cálculo: lo que esperaba, sigue.
    static func marcar() {
        abrir()
    }

    /// Vuelve cuando el Panel ya enseña sus cifras, o al vencer el techo. Una tarea cancelada vuelve igual (al abrir):
    /// quien espera mira `Task.isCancelled` después.
    static func esperar() async {
        guard !abierto else { return }
        if reloj == nil {
            reloj = Task { @MainActor in
                do {
                    try await Task.sleep(for: techo)
                } catch {
                    return
                }
                abrir()
            }
        }
        await withCheckedContinuation { continuation in
            esperando.append(continuation)
        }
    }

    private static func abrir() {
        guard !abierto else { return }
        abierto = true
        reloj?.cancel()
        reloj = nil
        let pendientes = esperando
        esperando = []
        pendientes.forEach { $0.resume() }
    }

    #if DEBUG
    /// Solo para los tests: vuelve a cerrar la puerta (sin nadie esperando) y fija el techo.
    static func reiniciarParaTests(abierto valor: Bool = false, techo nuevoTecho: Duration = .seconds(6)) {
        abrir()
        abierto = valor
        techo = nuevoTecho
    }

    static var esperandoParaTests: Int { esperando.count }
    #endif
}
