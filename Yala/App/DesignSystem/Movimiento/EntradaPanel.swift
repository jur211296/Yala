//
//  EntradaPanel.swift
//  Yala
//
//  Abrir el Panel (YAL-29, opción C): al terminar la carga, lo que va debajo del saldo sube en cascada desde más abajo,
//  con desenfoque, y sus barras se llenan. Una vez por arranque: volver a la pestaña no la repite.
//

import SwiftUI

/// En qué momento de abrirse está el Panel. Lo crea `PanelView` y lo leen sus bloques por el entorno.
///
/// Al terminar la carga (`isReady`) el Panel todavía hace su primer cálculo, que ocupa el hilo principal. Quitar ahí el
/// esqueleto y pedir la cascada dejaba la pantalla vacía bajo el saldo unas cuatro décimas, y la cascada no llegaba a
/// verse. Por eso el esqueleto aguanta hasta que están las cifras, y se va mientras entran los bloques.
@MainActor
@Observable
final class EntradaPanel {
    enum Fase { case cubierto, descubierto, dentro }

    private(set) var fase: Fase = .cubierto

    /// Con muchos registros el primer cálculo tarda más que esto: el Panel no espera por él, y entra con el sitio de cada
    /// tarjeta en gris, como siempre.
    static let esperaMaxima: Duration = .milliseconds(500)
    /// Sin el esqueleto «con forma de datos», los bloques se montan al destaparlos: montarlos ocupa el hilo principal, y
    /// necesitan haberse pintado fuera de su sitio para poder entrar. A la vez da tiempo a que el esqueleto se aclare: con
    /// él aún opaco, lo que se perdía era el recorrido.
    static let esperaDelMontaje: Duration = .milliseconds(90)

    /// Lo que decide la espera, como valor: cambia y la tarea de `PanelView` vuelve a mirar.
    struct Momento: Equatable {
        let cargado: Bool
        let calculado: Bool
    }

    /// Destapa el Panel y mete sus bloques, una vez. Cortada (`Task` cancelada), solo la espera del cálculo se deja para la
    /// siguiente; una vez destapado, termina: un bloque a medias sería un Panel vacío.
    func avanzar(_ momento: Momento) async {
        guard momento.cargado, fase != .dentro else { return }
        if !momento.calculado {
            do { try await Task.sleep(for: Self.esperaMaxima) } catch { return }
        }
        fase = .descubierto
        do { try await Task.sleep(for: Self.esperaDelMontaje) } catch { /* destapado: se termina igual */ }
        fase = .dentro
    }
}

/// Qué turno le toca a cada bloque. El primero que de verdad sale entra sin espera: contar los que no salen (los avisos,
/// casi siempre) era parte del hueco vacío bajo el saldo.
struct TurnosDeEntrada: Equatable {
    let avisos: Int
    let finanzas: Int
    let widgets: Int

    init(hayAvisos: Bool, hayFinanzas: Bool) {
        avisos = 0
        finanzas = hayAvisos ? 1 : 0
        widgets = finanzas + (hayFinanzas ? 1 : 0)
    }
}

private struct EntradaDeBloque: ViewModifier {
    let turno: Int

    @Environment(EntradaPanel.self) private var entrada: EntradaPanel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.redactionReasons) private var redaccion

    /// Bajo el esqueleto de primera vez el bloque ES el esqueleto: se queda a la vista.
    private var fuera: Bool {
        guard let entrada, Movimiento.activo(reduceMotion: reduceMotion) else { return false }
        return entrada.fase != .dentro && !redaccion.contains(.placeholder)
    }

    func body(content: Content) -> some View {
        let fuera = fuera
        let espera = Double(turno) * Movimiento.pasoEntreBloques
        // `animation(_:body:)`: anima solo estos efectos, no lo que cambie dentro del bloque en la misma pasada.
        content
            .animation(Movimiento.resorte.delay(espera)) {
                $0
                    .scaleEffect(fuera ? Movimiento.escalaDeBloque : 1, anchor: .top)
                    .offset(y: fuera ? Movimiento.subidaDeBloque : 0)
                    .blur(radius: fuera ? Movimiento.desenfoqueDeBloque : 0)
            }
            .animation(Movimiento.aparicion.delay(espera)) {
                $0.opacity(fuera ? 0 : 1)
            }
    }
}

// MARK: - Barras

private struct BarraViva<Valor: Equatable>: ViewModifier {
    let valor: Valor

    @Environment(EntradaPanel.self) private var entrada: EntradaPanel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var aparecida = false

    func body(content: Content) -> some View {
        let activo = Movimiento.activo(reduceMotion: reduceMotion)
        // Solo en el Panel se llena desde cero: las páginas de Estadísticas se rehacen al cambiar de chip y sus barras se
        // llenarían cada vez.
        let vacia = activo && entrada.map { $0.fase != .dentro || !aparecida } ?? false
        content
            .animation(activo ? Movimiento.resorte : nil, value: valor)
            .animation(Movimiento.llenado) {
                $0.scaleEffect(x: vacia ? 0.001 : 1, anchor: .leading)
            }
            .onAppear { aparecida = true }
    }
}

extension View {
    /// El bloque entra en la cascada del Panel, en su turno.
    func entradaDePanel(turno: Int) -> some View {
        modifier(EntradaDeBloque(turno: turno))
    }

    /// El relleno de una barra: cambia de largo con el resorte y, en el Panel, nace en cero.
    func barraViva(_ valor: some Equatable) -> some View {
        modifier(BarraViva(valor: valor))
    }
}
