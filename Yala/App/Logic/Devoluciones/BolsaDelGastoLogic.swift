//
//  BolsaDelGastoLogic.swift
//  Yala
//
//  «Mi parte» de un gasto con devoluciones (propuesta E, 2.4). Pagas S/ 100 por la mesa y te devuelven 30, 30 y 25: tu
//  parte es 15. El gasto y sus devoluciones llevan el mismo `TransactionItem.refundBagID`; aquí se decide, entre las filas
//  de esa unión, cuál es el gasto y cuánto te queda. Lógica pura sobre importes con signo, sin SwiftData: la web y el
//  servidor repiten estas reglas, y `YalaTests/DevolucionesECalculo/casos-mi-parte.json` tiene los casos para las tres.
//
//  - **El gasto es la fila en negativo; las devoluciones, las positivas.** Por el signo y no por la categoría, que en una
//    fila recién llegada por la nube puede no estar todavía.
//  - **Con dos gastos en la misma unión** (dos teléfonos que unieron sin conexión) manda uno, siempre el mismo: el más
//    antiguo; a igual fecha, el mayor. El otro cuenta entero, como un gasto suelto.
//  - **Sin gasto en la unión** (aún no llegó por la nube) no hay nada que repartir: cada devolución resta por su cuenta.
//  - **De más:** si te devuelven más de lo que pagaste, tu parte queda a favor y la categoría baja.
//

import Foundation

nonisolated enum BolsaDelGastoLogic {

    /// Una fila de la unión, con su importe con signo.
    struct Fila<ID: Hashable>: Equatable {
        let id: ID
        let importe: Double
        let fecha: Date
        /// Último criterio entre dos gastos iguales: un texto estable de la fila (su `syncID`).
        var desempate: String = ""
    }

    struct Reparto<ID: Hashable>: Equatable {
        let gasto: Fila<ID>
        let devoluciones: [Fila<ID>]
    }

    /// Cuál es el gasto y cuáles sus devoluciones. `nil` sin gasto o sin devoluciones: no hay nada que ajustar.
    static func reparto<ID: Hashable>(_ filas: [Fila<ID>]) -> Reparto<ID>? {
        let devoluciones = filas.filter { $0.importe > 0 }
        guard !devoluciones.isEmpty, let gasto = gastoQueManda(filas) else { return nil }
        return Reparto(gasto: gasto, devoluciones: devoluciones)
    }

    /// El gasto de la unión, tenga o no devoluciones.
    static func gastoQueManda<ID: Hashable>(_ filas: [Fila<ID>]) -> Fila<ID>? {
        filas.filter { $0.importe < 0 }.min { a, b in
            if a.fecha != b.fecha { return a.fecha < b.fecha }
            if a.importe != b.importe { return a.importe < b.importe }
            return a.desempate < b.desempate
        }
    }

    /// Las cifras de un gasto con devoluciones, en positivo y en la moneda del gasto.
    struct Resumen: Equatable, Sendable {
        /// Lo que pagaste.
        let total: Double
        /// Lo que te devolvieron.
        let devuelto: Double
        /// Cuántas devoluciones tiene.
        let cantidad: Int

        /// Lo que te queda. Negativo si te devolvieron de más: la categoría queda a favor.
        var miParte: Double { limpio(total - devuelto) }
        /// Lo que te devolvieron de más; 0 si no se pasa. Por debajo de medio céntimo no es de más: es redondeo.
        var deMas: Double { devuelto - total >= mediaUnidad ? devuelto - total : 0 }
        /// `true` si hay que avisar de que las devoluciones superan el gasto.
        var superaElGasto: Bool { deMas > 0 }

        /// Cómo quedaría al sumar otra devolución: para avisar antes de guardarla.
        func sumando(_ importe: Double) -> Resumen {
            Resumen(total: total, devuelto: devuelto + abs(importe), cantidad: cantidad + 1)
        }
    }

    /// `gasto` y `devoluciones` van en la moneda del gasto; se leen por su tamaño, sin signo.
    static func resumen(gasto: Double, devoluciones: [Double]) -> Resumen {
        Resumen(
            total: abs(gasto), devuelto: devoluciones.reduce(0) { $0 + abs($1) }, cantidad: devoluciones.count
        )
    }

    /// El gasto con su signo tras las devoluciones: −100 con 30, 30 y 25 es −15.
    static func neto(gasto: Double, devoluciones: [Double]) -> Double {
        limpio(devoluciones.reduce(gasto, +))
    }

    static let mediaUnidad = 0.005

    /// Sumar decimales deja restos (100 − 33,33 − 33,33 − 33,34 no da 0 exacto): por debajo de una millonésima es 0.
    static func limpio(_ importe: Double) -> Double {
        abs(importe) < 0.000_001 ? 0 : importe
    }
}
