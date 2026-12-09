//
//  PaginaOcultaEspera.swift
//  Yala
//
//  Tirones de 2.3.1 (5-dic-2026). La barra monta las seis páginas desde el arranque, así que un aviso de datos nuevos
//  (`dataVersion`: un guardado, lo que baja la nube, un cambio remoto pendiente que la siguiente pantalla aplica al
//  aparecer) recalculaba EN EL HILO PRINCIPAL todas las páginas montadas, también las que nadie miraba. Medido con la
//  cuenta real de Jürgen en el iPhone 14 (TestFlight 2.3.1, 3.078 registros): abrir Flujo de caja recargó a la vez
//  Registros (341 ms), Estadísticas (754 ms, de una vez) y el Panel (617 ms), todos ocultos, y dejó bloqueos de 1,1 y
//  1,5 s. Reportes ya esperaba a estar a la vista desde el encargo de fluidez del 20-nov (`scheduleRecalculate`); el
//  Panel, Estadísticas y Registros, no.
//
//  La regla, una para las tres: lo que piden sus observadores (datos, filtros, preferencias) con la página oculta se
//  APUNTA y lo hace la siguiente aparición, que ya sabe ver trabajo pendiente (`hasInterruptedWork` del Panel,
//  `calculationInFlight`/`pendingReload` de Estadísticas y Registros). Lo que pide la propia aparición (entrar, cambiar
//  de chip, volver del segundo plano con la página a la vista) corre siempre.
//

import Foundation

nonisolated enum PaginaOcultaEspera {

    enum Decision: Equatable {
        /// La página se ve, o lo pide su aparición: se calcula ya.
        case calcularAhora
        /// La página está montada pero oculta: se apunta y lo hace la siguiente aparición.
        case apuntarParaAlAparecer
    }

    /// - Parameters:
    ///   - paginaVisible: la página es la que la barra enseña (`\.isRootPageShown`, o su `onAppear`/`onDisappear`).
    ///   - desdeLaEntrada: lo pide la aparición de la página. Corre aunque el entorno aún no haya dicho «visible»: el
    ///     `onAppear` puede llegar antes que el valor nuevo de `isRootPageShown`, y apuntarlo ahí no lo haría nadie.
    static func decidir(paginaVisible: Bool, desdeLaEntrada: Bool = false) -> Decision {
        (paginaVisible || desdeLaEntrada) ? .calcularAhora : .apuntarParaAlAparecer
    }
}
