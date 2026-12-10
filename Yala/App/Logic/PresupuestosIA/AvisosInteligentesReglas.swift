//
//  AvisosInteligentesReglas.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (puntos 8 y 9 del ticket `2026-12-07-maquetas-presupuestos-ia-2-4`): cuándo
//  sale cada aviso inteligente de un presupuesto mensual. Puro: no lee el almacén, no manda nada y no mira la hora (el
//  silencio lo aplica `DecidirAviso24` al mandar). Los avisos son calculados y gratis; la frase de la IA es aparte (Pro).
//

import Foundation

/// Los tres avisos inteligentes de un presupuesto.
enum AvisoInteligente: Equatable, Sendable {
    /// La predicción pasa el límite y quedan al menos 7 días. Suena (Te conviene saber). `ajuste` es el límite que se
    /// propone en «Ajustar a S/ X», ya redondeado.
    case aPunto(prediccion: Double, ajuste: Double)
    /// Va un 25 % o más por encima de lo normal a esta altura del mes. No suena (Te conviene saber).
    case ritmoAlto(porcentaje: Int)
    /// Segundo mes seguido dentro del límite. No suena (Para tu registro).
    case buenaRacha

    /// La clave del tope (`BudgetAlertTracker`): uno de cada clase por presupuesto y mes.
    var clave: String {
        switch self {
        case .aPunto: return "aPunto"
        case .ritmoAlto: return "ritmoAlto"
        case .buenaRacha: return "buenaRacha"
        }
    }

    /// El tipo con el que viaja a `NotificationService` y a Bandeja › Avisos.
    var tipo: TipoAviso24 {
        switch self {
        case .aPunto: return .presupuestoAPunto
        case .ritmoAlto: return .presupuestoRitmoAlto
        case .buenaRacha: return .presupuestoBuenaRacha
        }
    }
}

/// Todo lo de un presupuesto mensual que deciden las reglas.
struct EntradaAvisosInteligentes: Equatable, Sendable {
    var limite: Double
    var gastado: Double
    var diaDeHoy: Int
    var diasDelMes: Int
    /// Meses COMPLETOS anteriores, del más viejo al más reciente.
    var meses: [MesDelPresupuesto]
    /// Las claves ya avisadas en este mes (`AvisoInteligente.clave`).
    var yaAvisados: Set<String>
}

enum AvisosInteligentesReglas {

    /// Días que tienen que quedar para avisar «a punto de pasarte»: con menos ya no da para cambiar el rumbo.
    static let diasMinimosParaAPunto = 7
    /// Con un solo mes de historia, «a punto» solo desde este porcentaje de lo gastado.
    static let porcentajeConUnMes = 0.9
    /// «Ritmo alto»: lo gastado supera lo normal a esta altura en este factor.
    static let factorRitmoAlto = 1.25

    /// Los avisos que tocan ahora, en orden. Sin ningún mes completo, ninguno (queda solo el aviso del 100 %, que es el
    /// de siempre). Con uno, solo «a punto» y desde el 90 %.
    static func evaluar(_ e: EntradaAvisosInteligentes, prediccion: PrediccionDelPresupuesto = PrediccionPorHistoria())
        -> [AvisoInteligente]
    {
        let mesesCompletos = e.meses.count
        guard mesesCompletos >= 1, e.limite > 0 else { return [] }
        var avisos: [AvisoInteligente] = []

        // A punto de pasarte: uno por presupuesto y período.
        if !e.yaAvisados.contains("aPunto"),
           e.gastado < e.limite,
           e.diasDelMes - e.diaDeHoy >= diasMinimosParaAPunto,
           mesesCompletos >= 2 || e.gastado >= porcentajeConUnMes * e.limite,
           let cierre = prediccion.cierre(EntradaPrediccion(
               gastado: e.gastado, diaDeHoy: e.diaDeHoy, diasDelMes: e.diasDelMes, meses: e.meses)),
           cierre.cifra > e.limite
        {
            avisos.append(.aPunto(prediccion: cierre.cifra, ajuste: SugerenciaDeLimite.redondear(cierre.cifra)))
        }

        guard mesesCompletos >= 2 else { return avisos }

        // Ritmo alto: uno por línea al mes, y no el mismo mes que «a punto», que ya dice lo mismo y más.
        let utiles = PrediccionPorHistoria.mesesSinAislados(e.meses)
        if !e.yaAvisados.contains("ritmoAlto"), !e.yaAvisados.contains("aPunto"),
           !avisos.contains(where: { if case .aPunto = $0 { return true } else { return false } }),
           !utiles.isEmpty
        {
            let normal = utiles.map { $0.acumulado(hastaElDia: e.diaDeHoy) }.reduce(0, +) / Double(utiles.count)
            if normal > 0, e.gastado >= factorRitmoAlto * normal {
                let porcentaje = Int(((e.gastado / normal) - 1) * 100)
                avisos.append(.ritmoAlto(porcentaje: porcentaje))
            }
        }

        // Buena racha: los dos últimos meses completos dentro de su límite (el que tenían entonces). Uno al mes.
        if !e.yaAvisados.contains("buenaRacha") {
            let ultimos = e.meses.suffix(2)
            if ultimos.count == 2, ultimos.allSatisfy({ $0.limite > 0 && $0.total <= $0.limite }) {
                avisos.append(.buenaRacha)
            }
        }
        return avisos
    }
}

/// Las cifras que se proponen, siempre redondeadas igual: la misma función para el aviso, la tarjeta y «Presupuestos
/// para ti», así la cifra del botón y la que se guarda coinciden.
enum SugerenciaDeLimite {
    /// Hacia arriba, al múltiplo de 50 (de 10 por debajo de 200): «S/ 1,160» → «S/ 1,200».
    static func redondear(_ cifra: Double) -> Double {
        guard cifra.isFinite, cifra > 0 else { return 0 }
        let paso: Double = cifra < 200 ? 10 : 50
        return (cifra / paso).rounded(.up) * paso
    }

    /// Lo que la persona suele gastar al mes en un presupuesto: la media de sus meses completos sin aislados.
    static func tipico(_ meses: [MesDelPresupuesto]) -> Double? {
        let utiles = PrediccionPorHistoria.mesesSinAislados(meses)
        guard !utiles.isEmpty else { return nil }
        return utiles.map(\.total).reduce(0, +) / Double(utiles.count)
    }
}

/// El interruptor «Avisos inteligentes» y lo que hace con los umbrales de siempre (punto 9, `umbrales` recomendado).
enum AvisosInteligentesAjuste {
    /// Vive en el App Group, junto a los demás ajustes de avisos de 2.4 (`Ajustes24Almacen`).
    static let clave = "avisos24.presupuestoInteligente"

    static func encendidos(_ d: UserDefaults = Ajustes24Almacen.defaults) -> Bool { d.bool(forKey: clave) }

    static func guardar(_ valor: Bool, _ d: UserDefaults = Ajustes24Almacen.defaults) { d.set(valor, forKey: clave) }

    /// Con los avisos inteligentes encendidos se quitan los umbrales de 50, 75 y 90 %; el de 100 % se queda. Se aplica al
    /// evaluar, sin reescribir `Budget.alertThresholds`: apagarlos devuelve los de antes.
    static func umbralesEfectivos(_ configurados: Set<Int>, inteligentesEncendidos: Bool) -> Set<Int> {
        inteligentesEncendidos ? configurados.filter { $0 >= 100 } : configurados
    }
}
