//
//  ConciliadorSignosTarjeta.swift
//  Yala
//
//  El banco imprime los consumos de una tarjeta en positivo y, si la lectura los copia así, la página entera entra como
//  ingreso (card YAL-732). Aquí solo se decide si se avisa: los signos no se cambian.
//

import Foundation

enum ConciliadorSignosTarjeta {
    /// Con menos movimientos, unos pagos o devoluciones seguidos ya darían el aviso.
    static let minimoDeMovimientos = 5
    /// Se avisa por ENCIMA de esta parte de ingresos.
    static let parteDeIngresos = 0.8

    /// `paginas`: los montos leídos de cada página. Cuenta el documento entero y cada página sola, porque el error es de
    /// página: en un estado de cuenta de tres, una al revés no llega al umbral del total.
    static func avisa(esTarjeta: Bool, paginas: [[Double]]) -> Bool {
        guard esTarjeta else { return false }
        return ([paginas.flatMap { $0 }] + paginas).contains { casiTodoEntra($0) }
    }

    private static func casiTodoEntra(_ montos: [Double]) -> Bool {
        let conMonto = montos.filter { $0 != 0 }
        guard conMonto.count >= minimoDeMovimientos else { return false }
        return Double(conMonto.filter { $0 > 0 }.count) / Double(conMonto.count) > parteDeIngresos
    }
}
