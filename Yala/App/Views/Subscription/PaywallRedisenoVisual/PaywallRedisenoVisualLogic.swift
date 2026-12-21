//
//  PaywallRedisenoVisualLogic.swift
//  Yala
//
//  Las decisiones del rediseño visual del paywall (card YAL-637), sin vistas, para probarlas: qué dice el botón, en qué
//  orden va la línea de tiempo, qué línea lleva el anual y cómo se escribe un importe en la moneda de la tienda.
//

import Foundation

// MARK: - Botón único

nonisolated enum PaywallBotonLogic {
    /// Un solo nombre por estado (antes eran seis en seis hojas).
    enum Estado: Equatable {
        case procesando
        /// «Empezar mi mes gratis»
        case mesGratis
        /// «Empezar mis N días gratis»: una prueba que no es de un mes de calendario.
        case diasGratis(Int)
        /// Sin prueba: «Suscribirse» o «Volver a Pro» (`ProPresentation.subscribeButtonTitle`).
        case sinPrueba
    }

    static func estado(procesando: Bool, diasDePrueba: Int?, pruebaEsUnMes: Bool) -> Estado {
        if procesando { return .procesando }
        guard let dias = diasDePrueba else { return .sinPrueba }
        return pruebaEsUnMes ? .mesGratis : .diasGratis(dias)
    }
}

// MARK: - Línea de tiempo en orden de calendario

nonisolated enum PaywallLineaDeTiempoLogic {
    enum Paso: Equatable {
        /// Hoy: tienes todo Pro y no pagas nada.
        case hoy
        /// El aviso antes del cobro (solo si se puede agendar).
        case aviso(Date)
        /// El último día para cancelar sin pagar: un día antes del cobro.
        case cancelaHasta(Date)
        /// El primer cobro.
        case cobro(Date)

        var fecha: Date? {
            switch self {
            case .hoy: return nil
            case .aviso(let d), .cancelaHasta(let d), .cobro(let d): return d
            }
        }
    }

    /// El último día para cancelar sin pagar: el día anterior al cobro.
    static func ultimoDiaParaCancelar(cobro: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: -1, to: cobro)
    }

    /// Los pasos de hoy al cobro, en orden de calendario. Antes, «Hasta un día antes» iba DESPUÉS del cobro y el aviso no
    /// tenía sitio fijo. `aviso` es la fecha que de verdad se agenda (o `nil`: no se promete).
    static func pasos(cobro: Date, aviso: Date?, calendar: Calendar) -> [Paso] {
        var fechados: [Paso] = [.cobro(cobro)]
        if let cancela = ultimoDiaParaCancelar(cobro: cobro, calendar: calendar) { fechados.append(.cancelaHasta(cancela)) }
        if let aviso, aviso < cobro { fechados.append(.aviso(aviso)) }
        // Orden de calendario; a igual fecha, el aviso antes que el último día y este antes que el cobro.
        let rango: (Paso) -> Int = {
            switch $0 {
            case .hoy: return 0
            case .aviso: return 1
            case .cancelaHasta: return 2
            case .cobro: return 3
            }
        }
        let ordenados = fechados.sorted { a, b in
            let fa = a.fecha ?? .distantPast, fb = b.fecha ?? .distantPast
            return fa == fb ? rango(a) < rango(b) : fa < fb
        }
        return [.hoy] + ordenados
    }
}

// MARK: - La línea del anual

nonisolated enum PaywallPlanLineaLogic {
    enum Linea: Equatable {
        /// «Sale a S/ 8.32 al mes · ahorras 35 %»
        case equivalenteYAhorro(String, Int)
        /// «Sale a S/ 8.32 al mes»: sin precio mensual con que comparar.
        case soloEquivalente(String)
    }

    /// La línea bajo el importe anual (App Store 3.1.2: el importe que se cobra manda; esto va debajo). `nil` en el
    /// mensual o sin equivalente.
    static func linea(esAnual: Bool, equivalenteMensual: String?, ahorroPorcentaje: Int?) -> Linea? {
        guard esAnual, let equivalente = equivalenteMensual, !equivalente.isEmpty else { return nil }
        if let ahorro = ahorroPorcentaje, ahorro > 0 { return .equivalenteYAhorro(equivalente, ahorro) }
        return .soloEquivalente(equivalente)
    }
}

// MARK: - Importes en la moneda de la tienda

nonisolated enum PaywallMontoLogic {
    /// Escribe `valor` con la forma del precio de referencia (su símbolo, su separador decimal y sus decimales):
    /// «S/ 99.90» con 0 da «S/ 0.00»; «29,99 €» con 18.5 da «18,50 €»; «¥1,200» con 0 da «¥0». Es el respaldo cuando no
    /// hay `Product` del que sacar su `priceFormatStyle` (precios de prueba). Sin número en la referencia, `nil`.
    static func monto(_ valor: Decimal, comoEn referencia: String) -> String? {
        guard let rango = referencia.range(of: #"\d(?:[\d.,\u{00A0}\u{202F} ]*\d)?"#, options: .regularExpression) else {
            return nil
        }
        let numero = referencia[rango]
        // Separador decimal: el último «.» o «,» seguido de exactamente dos cifras al final del número.
        var separador: Character?
        if numero.count >= 3 {
            let fin = numero.suffix(3)
            if let primero = fin.first, primero == "." || primero == ",", fin.dropFirst().allSatisfy(\.isNumber) {
                separador = primero
            }
        }
        let redondeado = NSDecimalNumber(decimal: valor).rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .plain, scale: separador == nil ? 0 : 2,
            raiseOnExactness: false, raiseOnOverflow: false, raiseOnUnderflow: false, raiseOnDivideByZero: false))
        var texto: String
        if let separador {
            texto = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), redondeado.doubleValue)
            if separador == "," { texto = texto.replacingOccurrences(of: ".", with: ",") }
        } else {
            texto = String(format: "%.0f", locale: Locale(identifier: "en_US_POSIX"), redondeado.doubleValue)
        }
        return referencia.replacingCharacters(in: rango, with: texto)
    }
}

// MARK: - La vitrina de funciones

nonisolated enum PaywallVitrinaLogic {
    /// Lo más vendedor de Pro, en el orden en que se enseña: apuntar sin escribir primero.
    enum Funcion: Int, CaseIterable, Identifiable {
        case voz, foto, ia, sinLimites
        var id: Int { rawValue }
    }

    /// Cuánto se queda cada función a la vista antes de pasar a la siguiente.
    static let segundosPorFuncion: Double = 3.6

    /// La que sigue, en bucle.
    static func siguiente(_ funcion: Funcion) -> Funcion {
        Funcion(rawValue: (funcion.rawValue + 1) % Funcion.allCases.count) ?? .voz
    }

    /// El avance de la demostración (0…1) a `segundos` de haber empezado la función. Con «Reducir movimiento», siempre el
    /// final: se ve el resultado quieto.
    static func avance(segundos: Double, reducirMovimiento: Bool) -> Double {
        if reducirMovimiento { return 1 }
        return min(max(segundos / segundosPorFuncion, 0), 1)
    }
}
