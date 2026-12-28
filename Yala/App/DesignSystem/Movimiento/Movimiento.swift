//
//  Movimiento.swift
//  Yala
//
//  El movimiento expresivo de Yala (YAL-29, opción C elegida por Jürgen el 27-dic-2026): los resortes y tiempos que
//  comparten abrir el Panel, cambiar de período y la píldora. La segunda pieza (guardar un gasto, abrir un presupuesto y
//  tocar el «+») parte de aquí: una curva nueva de este lenguaje se añade en este fichero, no suelta en una vista.
//
//  Con Reducir movimiento nada de esto existe: cada pieza queda como la app de antes. Y bajo `-uitest` tampoco, para que
//  ninguna prueba de interfaz espere a un resorte; las que miran el movimiento lo piden con `-uitest-movimiento`.
//

import SwiftUI

enum Movimiento {
    /// Lo que grabó Jürgen al elegir: el resorte de los bloques, las filas y las barras.
    static let resorte: Animation = .spring(duration: 0.65, bounce: 0.36)

    /// La cápsula de un selector: medio segundo, con rebote.
    static let pildora: Animation = .spring(duration: 0.5, bounce: 0.42)

    /// La rueda de un dígito. Menos rebote que un bloque: recorre hasta nueve cifras, y el resorte de los bloques la
    /// pasaba más de media cifra de largo.
    static let rueda: Animation = .spring(duration: 0.75, bounce: 0.22)

    /// Una barra que se llena desde cero al aparecer.
    static let llenado: Animation = .spring(duration: 0.95, bounce: 0)

    /// La opacidad de lo que entra. Llega antes que su movimiento: atada al resorte, el Panel quedaba vacío unas cuatro
    /// décimas entre el esqueleto y la primera tarjeta.
    static let aparicion: Animation = .easeOut(duration: 0.18)

    /// El esqueleto que se va mientras entra la cascada. Rápido: a 0,35 s tapaba el recorrido de los bloques.
    static let destape: Animation = .easeOut(duration: 0.24)

    /// Cuánto espera cada bloque del Panel a que salga el de antes.
    static let pasoEntreBloques: Double = 0.09
    /// Cuánto espera cada dígito al de su izquierda.
    static let pasoEntreDigitos: Double = 0.06
    /// Cuánto espera cada fila nueva a la de encima, con techo: una lista larga no se hace esperar.
    static let pasoEntreFilas: Double = 0.03
    static let maximoDeFilasEscalonadas = 6

    /// Desde dónde entra un bloque del Panel.
    static let subidaDeBloque: CGFloat = 56
    static let escalaDeBloque: CGFloat = 0.9
    static let desenfoqueDeBloque: CGFloat = 8

    /// Cuánto espera cada opción del «+» a la de antes, y cuánto espera la primera a que la hoja asome.
    static let pasoEntreOpciones: Double = 0.09
    static let esperaDeLaHoja: Double = 0.12
    static let subidaDeOpcion: CGFloat = 24
    static let escalaDeOpcion: CGFloat = 0.4

    /// La tarjeta de un presupuesto que crece hasta ser su detalle. Dura lo que dice: mientras corre, la pantalla nueva no
    /// recoge toques.
    static let duracionDeExpansion: TimeInterval = 0.62
    static let amortiguacionDeExpansion: CGFloat = 0.8

    /// `-uitest-movimiento` (con `-uitest`): enciende el movimiento en la prueba que lo mira.
    nonisolated static let argumentoDePrueba = "-uitest-movimiento"

    /// Si hay movimiento expresivo. `false` deja la pantalla como la app de antes.
    nonisolated static func activo(
        reduceMotion: Bool,
        enPruebasDeInterfaz: Bool = UITestHooks.isActive,
        argumentos: [String] = ProcessInfo.processInfo.arguments
    ) -> Bool {
        guard !reduceMotion else { return false }
        return !enPruebasDeInterfaz || argumentos.contains(argumentoDePrueba)
    }

    static func esperaDeOpcion(_ puesto: Int) -> Double {
        esperaDeLaHoja + Double(max(puesto, 0)) * pasoEntreOpciones
    }

    static func esperaDeFila(_ puesto: Int) -> Double {
        Double(min(max(puesto, 0), maximoDeFilasEscalonadas)) * pasoEntreFilas
    }
}

// MARK: - Cambiar de período

/// ¿Las cifras del período anterior pueden quedarse a la vista hasta que lleguen las nuevas, para rodar hasta ellas?
///
/// Estadísticas tapa sus cifras con el esqueleto mientras calcula (`StatsHeroPendingLogic`): con datos pesados, las del
/// período anterior se quedaban unos segundos bajo el rótulo nuevo (barrido de la build 8). El esqueleto rehace la cifra,
/// y una cifra rehecha no rueda. Así que solo se queda cuando la última pasada fue corta. No sirve un temporizador: el
/// cálculo ocupa el hilo principal y el aviso llegaría cuando ya terminó. El tope es lo que tarda en asentarse la lista de
/// debajo, que cambia desde el primer instante.
enum RelevoDePeriodo {
    static let pasadaCorta: Duration = .milliseconds(600)

    static func conservaLasCifras(movimiento: Bool, ultimaPasada: Duration?) -> Bool {
        guard movimiento, let ultimaPasada else { return false }
        return ultimaPasada <= pasadaCorta
    }
}
