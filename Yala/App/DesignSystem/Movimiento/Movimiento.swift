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

/// Qué enseña la cifra grande de Estadísticas entre que se elige un período y llegan sus cifras.
///
/// La de antes se queda en su sitio y rueda hasta la nueva: taparla con el esqueleto la rehacía, y una cifra rehecha no
/// rueda. Pero con datos pesados se quedaba unos segundos bajo el rótulo nuevo como si fuera la suya (barrido de la build 8),
/// así que, si la última pasada fue larga, espera atenuada. No sirve un temporizador: el cálculo ocupa el hilo principal y el
/// aviso llegaría cuando ya terminó. El tope es lo que tarda en asentarse la lista de debajo, que cambia desde el primer
/// instante.
enum RelevoDePeriodo {
    enum Cifras: Equatable {
        /// Son las del período elegido.
        case alDia
        /// Son las de antes, por un instante: se quedan como están y ruedan.
        case conserva
        /// Son las de antes y pueden tardar: se atenúan, VoiceOver no las lee, y ruedan al llegar las nuevas.
        case enEspera
    }

    static let pasadaCorta: Duration = .milliseconds(600)
    static let opacidadEnEspera: Double = 0.3

    /// Sin movimiento no hay rueda que esperar: la de antes se atenúa siempre, sin animación.
    static func cifras(pendientes: Bool, movimiento: Bool, ultimaPasada: Duration?) -> Cifras {
        guard pendientes else { return .alDia }
        guard movimiento, let ultimaPasada, ultimaPasada <= pasadaCorta else { return .enEspera }
        return .conserva
    }
}

/// Una cifra que es de otro período mientras se calcula el elegido: atenuada y callada. Modificadores fijos con valor
/// condicional, porque quitarlos y ponerlos rehace la cifra y la nueva no rodaría.
struct CifraEnEsperaModifier: ViewModifier {
    let enEspera: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            // Solo la opacidad: lo de dentro tiene sus propias animaciones.
            .animation(Movimiento.activo(reduceMotion: reduceMotion) ? Movimiento.aparicion : nil) {
                $0.opacity(enEspera ? RelevoDePeriodo.opacidadEnEspera : 1)
            }
            .accessibilityHidden(enEspera)
    }
}

extension View {
    func cifraEnEspera(_ enEspera: Bool) -> some View { modifier(CifraEnEsperaModifier(enEspera: enEspera)) }
}
