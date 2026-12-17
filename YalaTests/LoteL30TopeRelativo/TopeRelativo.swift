//
//  TopeRelativo.swift
//  YalaTests
//
//  Tope de tiempo relativo a la máquina que corre la prueba (YAL-514). Un tope fijo en segundos («3.000 registros en
//  menos de 3 s») pasa en la Mac y cae en el CI, que es varias veces más lento y va cargado, sin que el código esté mal.
//  Aquí la misma operación se mide también sobre `filasReferencia` registros en la misma prueba, y la grande tiene que
//  crecer como mucho `holgura` veces más que en línea recta. Lo que busca la prueba es la regresión cuadrática (las
//  relaciones fila a fila que arregló el lote L30): con 30 veces más filas cuesta cientos de veces más, y eso cae igual en
//  una máquina rápida que en una lenta, porque las dos medidas se hacen en la misma.
//

import Foundation
import Testing

enum TopeRelativo {

    /// Filas de la referencia: lo bastante pocas para que lo cuadrático no asome en ella (con 300, el código de antes ya
    /// era cuadrático en la referencia y su crecimiento se quedaba en ×29-×72, pegado al del código bueno), y lo bastante
    /// muchas para que la medida no sea solo el coste fijo de la operación (10-60 ms en la Mini).
    static let filasReferencia = 100

    /// Cuántas veces por encima de la línea recta se deja crecer la operación grande: con 3.000 filas, 60 veces la
    /// referencia. Medido en la Mini el 2026-12-16 (ticket `2026-12-16-prueba-deshacer-importacion-falla-en-ci`): el
    /// código de hoy crece entre ×13 y ×29 de 100 a 3.000, con y sin la máquina cargada, y el de antes del lote L30
    /// (relaciones fila a fila), entre ×101 y ×353. 60 deja el doble de margen al primero y cae 1,7 veces por debajo del
    /// segundo.
    static let holgura: Double = 2

    /// Por debajo de esto no se juzga el crecimiento: una referencia de pocos milisegundos multiplica el ruido del
    /// planificador, y una operación grande que termina antes está bien en cualquier máquina.
    static let piso: Duration = .milliseconds(500)

    /// Solo para cazar cuelgues: ninguna máquina, por lenta que sea, tarda esto con el código bueno.
    static let cuelgue: Duration = .seconds(60)

    typealias Tiempos = [String: Duration]

    /// La mayor de dos medidas de cada paso: la referencia se mide antes y después de la operación grande para que una
    /// carga que cambia a mitad de la prueba no la deje más barata que lo que de verdad cuesta en ese momento.
    static func mayor(_ a: Tiempos, _ b: Tiempos) -> Tiempos {
        a.merging(b) { Swift.max($0, $1) }
    }

    /// El límite de la operación grande para una referencia medida.
    static func limite(referencia: Duration, filas: Int) -> Duration {
        let lineal = Double(filas) / Double(filasReferencia)
        return Swift.max(referencia * (lineal * holgura), piso)
    }

    /// Comprueba un paso. El mensaje lleva las dos cifras, para que un rojo del CI diga si fue el crecimiento o la
    /// máquina.
    static func comprobar(
        _ paso: String, medido: Duration, referencia: Duration?, filas: Int,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let referencia else {
            Issue.record("\(paso): falta la medida de referencia", sourceLocation: sourceLocation)
            return
        }
        let tope = limite(referencia: referencia, filas: filas)
        let cifras = "\(paso) \(filas) tardó \(ms(medido)) ms; con \(filasReferencia), \(ms(referencia)) ms "
            + "(×\(String(format: "%.1f", razon(medido, referencia))); límite \(ms(tope)) ms)"
        print("TOPE-L30 \(cifras)")
        #expect(medido <= tope, "creció más que en línea recta: \(cifras)", sourceLocation: sourceLocation)
        #expect(medido < cuelgue, "pasó el tope de cuelgue de \(ms(cuelgue)) ms: \(cifras)", sourceLocation: sourceLocation)
    }

    static func ms(_ d: Duration) -> Int {
        Int(d.components.seconds * 1_000 + d.components.attoseconds / 1_000_000_000_000_000)
    }

    private static func razon(_ a: Duration, _ b: Duration) -> Double {
        let segundos = { (d: Duration) in Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18 }
        return segundos(b) > 0 ? segundos(a) / segundos(b) : .infinity
    }
}
