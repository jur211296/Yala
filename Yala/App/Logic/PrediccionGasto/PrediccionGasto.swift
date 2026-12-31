//
//  PrediccionGasto.swift
//  Yala
//
//  Cómo cierra el mes un gasto (Presupuestos y avisos con IA 2.4, lote 1; decisión de Jürgen del 2026-12-09, «todo lo
//  recomendado»: A1 con P1, la predicción gratis y calculada en el teléfono). Sustituye a la cuenta en línea recta de la
//  hoja de la línea del Flujo de caja («Al ritmo de este mes llegarías a…»).
//
//  La cifra: lo gastado hasta hoy + lo que la persona suele gastar del día siguiente a fin de mes en sus meses
//  anteriores. Cada mes anterior aporta lo que gastó en su tramo final (mismo trecho del mes, a escala si tiene otro
//  número de días), corregido por los días de la semana que quedan este mes frente a los que tuvo aquel (los viernes y
//  sábados de una persona pesan más que sus martes). Los gastos aislados que detecta `FlujoProyeccionInteligente` (un
//  monto grande que no se repite) no entran en la curva: se reúsa su detección sin tocarla.
//
//  El rango se estrecha con la historia: con 1 mes, amplio y «poca certeza»; con 3 y 12, más estrecho. Con menos de un
//  mes completo no hay predicción y la pantalla dice desde cuándo la habrá. Las líneas de pagos planificados no se
//  predicen (cierran en lo que suman sus pagos) y los ingresos no se predicen por ritmo: eso lo decide quien llama.
//
//  Lógica pura: los movimientos ya vienen con su mes, su día y su importe (`FlujoMotorMes.Movimiento`, lo gastado en
//  positivo). El mes es el de calendario y cada movimiento cuenta en su día: no hay borde de medianoche que cruzar aquí.
//

import Foundation

enum PrediccionGasto {

    // MARK: - Umbrales

    /// Los números que deciden la predicción. Los fijan los tests de `YalaTests/PresupuestosIAPrediccion/`.
    enum Umbrales {
        /// Meses completos que se miran hacia atrás.
        static let mesesMaximos = 12
        /// Media anchura del rango, como fracción de lo que falta por gastar, según los meses de historia.
        static func anchoRelativo(meses: Int) -> Double {
            switch meses {
            case ...1: return 0.45
            case 2: return 0.35
            case 3...5: return 0.25
            case 6...11: return 0.18
            default: return 0.12
            }
        }
        /// Con 3 meses o más, el rango se abre o se cierra según lo que varían los meses (coeficiente de variación
        /// de su tramo final): a esta variación, el ancho de la tabla; el factor se queda entre `factorMinimo` y
        /// `factorMaximo`, para que la historia siga estrechándolo.
        static let variacionDeReferencia = 0.25
        static let factorMinimo = 0.75
        static let factorMaximo = 1.5
        /// Días «de más» con el gasto medio que suavizan el peso de cada día de la semana: con un mes de historia, un
        /// martes con una compra grande no puede pesar como si todos los martes fueran así.
        static let suavizadoDias = 2.0
        /// Los dos días de la semana más pesados se nombran si juntos llevan al menos esta parte del gasto (dos días
        /// de siete serían el 28,6 %).
        static let pesoDiasMinimo = 0.40
    }

    // MARK: - Salida

    enum Certeza: Equatable {
        /// 1 o 2 meses de historia.
        case poca
        /// De 3 a 11.
        case media
        /// 12 o más.
        case alta

        static func de(meses: Int) -> Certeza {
            switch meses {
            case ...2: return .poca
            case 3...11: return .media
            default: return .alta
            }
        }
    }

    /// Un gasto que no entró en la curva por aislado.
    struct Aislado: Equatable {
        let mes: Date
        let dia: Int
        let importe: Double
    }

    /// Los dos días de la semana que más pesan en el gasto (`Calendar` weekday: 1 = domingo).
    struct DiasPesados: Equatable {
        let dias: [Int]
        /// La parte del gasto, en porcentaje entero.
        let porcentaje: Int
    }

    struct Prediccion: Equatable {
        /// Lo gastado hasta hoy (lo que dice la pantalla).
        let gastado: Double
        /// La cifra del cierre.
        let cierre: Double
        let minimo: Double
        let maximo: Double
        /// Meses completos de historia que se miraron.
        let meses: Int
        let certeza: Certeza
        /// La cuenta de antes, en línea recta: lo gastado ÷ los días que van × los días del mes.
        let lineaRecta: Double
        /// El tramo que se predice: del día siguiente a hoy al último del mes.
        let diaDesde: Int
        let diaHasta: Int
        let aislados: [Aislado]
        let diasPesados: DiasPesados?

        /// Lo que se espera gastar de aquí a fin de mes.
        var falta: Double { cierre - gastado }
    }

    enum Resultado: Equatable {
        /// Menos de un mes completo de registros: la predicción llega el primer día de `desde`.
        case sinHistoria(desde: Date)
        /// Línea de pagos planificados: cierra en lo que suman, por su monto y su fecha.
        case pagosPlanificados(cierre: Double)
        case prediccion(Prediccion)

        var prediccion: Prediccion? {
            if case .prediccion(let prediccion) = self { return prediccion }
            return nil
        }
    }

    // MARK: - Predicción

    /// La predicción del mes en curso de un gasto.
    /// - Parameters:
    ///   - gastado: lo gastado este mes hasta hoy, la cifra que ya enseña la pantalla.
    ///   - historia: los movimientos del gasto (los de este mes también pueden venir: no se miran).
    ///   - primerMes: el mes del primer movimiento de TODA la historia de la persona (no solo de este gasto): un mes
    ///     sin gastos aquí, después de empezar a usar Yala, es un mes en cero.
    static func predecir(
        gastado: Double,
        historia: [FlujoMotorMes.Movimiento],
        primerMes: Date?,
        hoy: Date,
        calendar: Calendar
    ) -> Resultado {
        guard let mesEnCurso = calendar.dateInterval(of: .month, for: hoy)?.start,
              let diasDelMes = calendar.range(of: .day, in: .month, for: hoy)?.count else {
            return .sinHistoria(desde: hoy)
        }
        let siguiente = calendar.date(byAdding: .month, value: 1, to: mesEnCurso) ?? mesEnCurso
        guard let primerMes else { return .sinHistoria(desde: siguiente) }
        let ventana: [Date] = (1...Umbrales.mesesMaximos).compactMap {
            calendar.date(byAdding: .month, value: -$0, to: mesEnCurso)
        }.filter { $0 >= primerMes }
        guard !ventana.isEmpty else {
            // El primer movimiento es de este mes (o fechado más adelante): la predicción empieza al cerrar ese mes.
            let desdePrimero = calendar.date(byAdding: .month, value: 1, to: primerMes) ?? siguiente
            return .sinHistoria(desde: max(siguiente, desdePrimero))
        }
        let enVentana = Set(ventana)
        var gastos = historia.filter { !$0.esIngreso && !$0.esFechado && enVentana.contains($0.mes) }
        let aislados = quitarAislados(de: &gastos, primerMes: primerMes, mesEnCurso: mesEnCurso, calendar: calendar)

        let hoyDia = calendar.component(.day, from: hoy)
        let pesos = pesosPorDiaDeLaSemana(gastos, ventana: ventana, calendar: calendar)
        var pesoQueFalta = 0.0
        if hoyDia < diasDelMes {
            for dia in (hoyDia + 1)...diasDelMes {
                pesoQueFalta += diaDeLaSemana(mes: mesEnCurso, dia: dia, calendar: calendar).map { pesos[$0] } ?? 1
            }
        }

        // Por mes anterior: lo que gastó en su tramo final, a escala de los días de la semana que quedan este mes.
        var porDia: [Date: [Int: Double]] = [:]
        for gasto in gastos { porDia[gasto.mes, default: [:]][gasto.dia, default: 0] += gasto.importe }
        let tramos: [Double] = ventana.map { mes in
            guard pesoQueFalta > 0, let dias = calendar.range(of: .day, in: .month, for: mes)?.count else { return 0 }
            let corte = min(dias, max(0, Int((Double(hoyDia) * Double(dias) / Double(diasDelMes)).rounded())))
            guard corte < dias else { return 0 }
            var gastadoTramo = 0.0
            var pesoTramo = 0.0
            for dia in (corte + 1)...dias {
                gastadoTramo += porDia[mes]?[dia] ?? 0
                pesoTramo += diaDeLaSemana(mes: mes, dia: dia, calendar: calendar).map { pesos[$0] } ?? 1
            }
            guard pesoTramo > 0 else { return 0 }
            return max(0, gastadoTramo * pesoQueFalta / pesoTramo)
        }

        let meses = ventana.count
        let falta = tramos.reduce(0, +) / Double(meses)
        let medio = falta * Umbrales.anchoRelativo(meses: meses) * factorDeVariacion(tramos)
        let lineaRecta = hoyDia > 0 ? gastado / Double(hoyDia) * Double(diasDelMes) : gastado
        return .prediccion(Prediccion(
            gastado: gastado,
            cierre: gastado + falta,
            minimo: gastado + max(0, falta - medio),
            maximo: gastado + falta + medio,
            meses: meses,
            certeza: .de(meses: meses),
            lineaRecta: lineaRecta,
            diaDesde: min(hoyDia + 1, diasDelMes),
            diaHasta: diasDelMes,
            aislados: aislados,
            diasPesados: diasPesados(gastos, calendar: calendar)
        ))
    }

    // MARK: - Para llegar

    /// «Para llegar, unos S/ 16.87 por día de aquí al 31»: la misma cifra que el cupo del día del detalle del presupuesto
    /// («unos S/ 16.87 al día», `DailyAllowanceLogic`), para que la misma tarjeta no diga dos cantidades por día
    /// distintas. `nil` cuando el cupo no sale (ya no queda nada, período cerrado).
    static func porDiaParaLlegar(limite: Double, gastado: Double, gastadoHoy: Double, diasQueQuedan: Int) -> Double? {
        DailyAllowanceLogic.guide(
            limit: limite, spent: gastado, spentToday: gastadoHoy, daysRemaining: diasQueQuedan
        )?.perDay
    }

    /// El último día del mes de `hoy` (el «31» de «de aquí al 31»).
    static func ultimoDia(de hoy: Date, calendar: Calendar) -> Int {
        calendar.range(of: .day, in: .month, for: hoy)?.count ?? 30
    }

    // MARK: - Piezas

    /// Saca de `gastos` los aislados que detecta `FlujoProyeccionInteligente` (su ventana es de 6 meses: para los 12, se
    /// pregunta dos veces, la segunda desde hace 6 meses). Los devuelve para poder decirlo.
    private static func quitarAislados(
        de gastos: inout [FlujoMotorMes.Movimiento], primerMes: Date, mesEnCurso: Date, calendar: Calendar
    ) -> [Aislado] {
        let reciente = FlujoProyeccionInteligente.detectar(
            esIngreso: false, historia: gastos, primerMes: primerMes, mesEnCurso: mesEnCurso, calendar: calendar
        )
        var detectados = reciente.aisladosVentana
        var devoluciones = reciente.devolucionesDeAislados
        let ventanaDetector = FlujoProyeccionInteligente.Umbrales.mesesVentana
        if let antes = calendar.date(byAdding: .month, value: -ventanaDetector, to: mesEnCurso), antes > primerMes {
            let anterior = FlujoProyeccionInteligente.detectar(
                esIngreso: false, historia: gastos, primerMes: primerMes, mesEnCurso: antes, calendar: calendar
            )
            detectados += anterior.aisladosVentana
            devoluciones += anterior.devolucionesDeAislados
        }
        var fuera: [Aislado] = []
        for aislado in detectados {
            guard let i = gastos.firstIndex(where: {
                $0.mes == aislado.mes && abs($0.importe - aislado.importe) < 0.005
            }) else { continue }
            fuera.append(Aislado(mes: gastos[i].mes, dia: gastos[i].dia, importe: gastos[i].importe))
            gastos.remove(at: i)
        }
        // La devolución de un aislado sale con él: si no, dejaría en cero el tramo de su mes y bajaría el cierre.
        for devolucion in devoluciones {
            guard let i = gastos.firstIndex(where: {
                $0.mes == devolucion.mes && abs($0.importe - devolucion.importe) < 0.005
            }) else { continue }
            gastos.remove(at: i)
        }
        return fuera.sorted { ($0.mes, $0.dia) > ($1.mes, $1.dia) }
    }

    /// El peso de cada día de la semana (índice = `Calendar` weekday, 1…7; el 0 no se usa): lo que se gasta un día así
    /// frente al día medio de la historia, suavizado.
    static func pesosPorDiaDeLaSemana(
        _ gastos: [FlujoMotorMes.Movimiento], ventana: [Date], calendar: Calendar
    ) -> [Double] {
        var suma = [Double](repeating: 0, count: 8)
        var cuantos = [Double](repeating: 0, count: 8)
        for mes in ventana {
            let dias = calendar.range(of: .day, in: .month, for: mes)?.count ?? 0
            for dia in stride(from: 1, through: dias, by: 1) {
                if let semana = diaDeLaSemana(mes: mes, dia: dia, calendar: calendar) { cuantos[semana] += 1 }
            }
        }
        for gasto in gastos {
            if let semana = diaDeLaSemana(mes: gasto.mes, dia: gasto.dia, calendar: calendar) {
                suma[semana] += gasto.importe
            }
        }
        let totalDias = cuantos.reduce(0, +)
        let medio = totalDias > 0 ? suma.reduce(0, +) / totalDias : 0
        guard medio > 0 else { return [Double](repeating: 1, count: 8) }
        let k = Umbrales.suavizadoDias
        return (0..<8).map { semana in
            guard semana > 0 else { return 1 }
            return max(0, (suma[semana] + k * medio) / (cuantos[semana] + k) / medio)
        }
    }

    /// Los dos días de la semana que más pesan, si juntos pasan `pesoDiasMinimo`.
    static func diasPesados(_ gastos: [FlujoMotorMes.Movimiento], calendar: Calendar) -> DiasPesados? {
        var suma = [Double](repeating: 0, count: 8)
        for gasto in gastos where gasto.importe > 0 {
            if let semana = diaDeLaSemana(mes: gasto.mes, dia: gasto.dia, calendar: calendar) {
                suma[semana] += gasto.importe
            }
        }
        let total = suma.reduce(0, +)
        guard total > 0 else { return nil }
        let orden = (1...7).sorted { (suma[$0], -$0) > (suma[$1], -$1) }
        let dos = Array(orden.prefix(2))
        let parte = (suma[dos[0]] + suma[dos[1]]) / total
        guard parte >= Umbrales.pesoDiasMinimo else { return nil }
        // En el orden de la semana que empieza el lunes: «viernes y sábados», no «sábados y viernes».
        let ordenSemana = dos.sorted { (($0 + 5) % 7) < (($1 + 5) % 7) }
        return DiasPesados(dias: ordenSemana, porcentaje: Int((parte * 100).rounded()))
    }

    /// Con 3 meses o más, cuánto se abre o se cierra el rango según lo que varían los tramos; con menos, 1.
    static func factorDeVariacion(_ tramos: [Double]) -> Double {
        guard tramos.count >= 3 else { return 1 }
        let media = tramos.reduce(0, +) / Double(tramos.count)
        guard media > 0 else { return 1 }
        let varianza = tramos.reduce(0) { $0 + ($1 - media) * ($1 - media) } / Double(tramos.count)
        let variacion = varianza.squareRoot() / media
        return min(Umbrales.factorMaximo, max(Umbrales.factorMinimo, variacion / Umbrales.variacionDeReferencia))
    }

    static func diaDeLaSemana(mes: Date, dia: Int, calendar: Calendar) -> Int? {
        calendar.date(byAdding: .day, value: dia - 1, to: mes).map { calendar.component(.weekday, from: $0) }
    }
}
