//
//  PrediccionDelPresupuesto.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3. Cómo cierra el mes un presupuesto mensual, para los avisos inteligentes y
//  las sugerencias. La predicción buena es la del lote 1 (`Logic/PrediccionGasto/`), que se construye a la vez y aún no
//  está en la rama: esta es la interfaz pequeña que pide el encargo, con una implementación mínima por historia. Cuando
//  el lote 1 entre, basta con otra implementación de `PrediccionDelPresupuesto`.
//

import Foundation

/// Un mes completo anterior de un presupuesto: cuánto se gastó en total y cuánto llevaba gastado al final de cada día.
struct MesDelPresupuesto: Equatable, Sendable {
    /// Primer instante del mes (medianoche del día 1).
    var inicio: Date
    var total: Double
    /// Lo gastado hasta el final de cada día: índice 0 = día 1. Tantos elementos como días tiene el mes.
    var acumuladoPorDia: [Double]
    /// El límite que tenía ese mes (el de entonces, no el de hoy: ver `LimitesAnterioresDelPresupuesto`).
    var limite: Double
    /// La parte de `total` convertida con una tasa aproximada (Σ magnitudes dudosas, `currency-fx.md`).
    var dudoso: Double = 0

    /// Lo gastado hasta el final del día `dia` (1…). Fuera de rango, lo más cercano.
    func acumulado(hastaElDia dia: Int) -> Double {
        guard !acumuladoPorDia.isEmpty else { return 0 }
        let i = min(max(dia, 1), acumuladoPorDia.count) - 1
        return acumuladoPorDia[i]
    }
}

/// Lo que hace falta para predecir el cierre del mes en curso.
struct EntradaPrediccion: Equatable, Sendable {
    /// Lo gastado en el mes en curso hasta ahora.
    var gastado: Double
    /// Día del mes de hoy (1…).
    var diaDeHoy: Int
    /// Días que tiene el mes en curso.
    var diasDelMes: Int
    /// Meses completos anteriores, del más viejo al más reciente.
    var meses: [MesDelPresupuesto]
}

/// El cierre predicho y su rango.
struct CierrePredicho: Equatable, Sendable {
    var cifra: Double
    var minimo: Double
    var maximo: Double
    /// Meses completos con los que se predijo (sin los aislados).
    var mesesUsados: Int
}

/// La interfaz que usan los avisos y las sugerencias. El lote 1 trae la suya.
protocol PrediccionDelPresupuesto {
    /// `nil` sin ningún mes completo: sin historia no se predice.
    func cierre(_ entrada: EntradaPrediccion) -> CierrePredicho?
}

/// La implementación mínima: lo gastado hasta hoy + lo que la persona suele gastar del día siguiente a fin de mes en sus
/// meses completos anteriores, sin los meses aislados que ya detecta el Flujo de caja (`mesesAislados`).
struct PrediccionPorHistoria: PrediccionDelPresupuesto {

    func cierre(_ entrada: EntradaPrediccion) -> CierrePredicho? {
        let utiles = Self.mesesSinAislados(entrada.meses)
        guard !utiles.isEmpty else { return nil }
        let quedanAhora = max(0, entrada.diasDelMes - entrada.diaDeHoy)
        // Lo que se gastó en esos meses de mañana a fin de mes, escalado a los días que quedan de ESTE mes: un mes de 31
        // tiene un día más por delante que uno de 30.
        let restos = utiles.map { mes -> Double in
            let resto = max(0, mes.total - mes.acumulado(hastaElDia: entrada.diaDeHoy))
            let quedabanEntonces = max(0, mes.acumuladoPorDia.count - entrada.diaDeHoy)
            guard quedabanEntonces > 0 else { return 0 }
            return resto * Double(quedanAhora) / Double(quedabanEntonces)
        }
        let media = restos.reduce(0, +) / Double(restos.count)
        let gastado = max(0, entrada.gastado)
        return CierrePredicho(
            cifra: gastado + media,
            minimo: gastado + (restos.min() ?? media),
            maximo: gastado + (restos.max() ?? media),
            mesesUsados: utiles.count
        )
    }

    /// Los meses que no son aislados, con la regla del Flujo de caja (por mes, contra la mediana).
    static func mesesSinAislados(_ meses: [MesDelPresupuesto]) -> [MesDelPresupuesto] {
        var totales: [Date: Double] = [:]
        for mes in meses { totales[mes.inicio] = mes.total }
        let aislados = FlujoProyeccionInteligente.mesesAislados(totales)
        return meses.filter { !aislados.contains($0.inicio) }
    }
}
