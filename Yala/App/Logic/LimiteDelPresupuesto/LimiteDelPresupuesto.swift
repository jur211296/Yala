//
//  LimiteDelPresupuesto.swift
//  Yala
//
//  El límite de un presupuesto en un mes, en UN sitio (Presupuestos y avisos con IA 2.4, lote 2; decisión de Jürgen del
//  9-dic-2026, «todo lo recomendado»: A1 con P1, «tú eliges» la regla). La persona elige cómo se fija:
//
//  - **Un monto fijo**, como siempre (`Budget.limitAmount`). Es la regla de todo presupuesto de antes.
//  - **Según lo que ganas**: un porcentaje de los ingresos del mes, que son lo cobrado más los ingresos fijos que detecta
//    el Flujo de caja (`FlujoProyeccionInteligente`) y aún no llegan. Un fijo que pasó su día sin llegar deja de contar
//    ese mismo día, y se dice.
//  - **Según lo que gastas**: el gasto típico de los 3 meses completos anteriores, sin aislados. Cambia solo el día 1.
//
//  **No se guarda un límite por mes: se deriva** de los datos, para que dos teléfonos con la misma regla calculen la
//  misma cifra. Lo que se guarda es la regla y el porcentaje (`Budget.limitRule`, `Budget.limitRulePercent`).
//  `limitAmount` sigue siendo el monto que la persona escribió: es el respaldo cuando la regla aún no tiene datos y lo
//  que leen las versiones de antes.
//
//  Este fichero es la parte pura (sin SwiftData). Leer los movimientos es `LimiteDelPresupuestoEntrada` y la entrada
//  de todas las pantallas es `LimiteDelPresupuesto.delPeriodo` (`LimiteDelPresupuestoResolver.swift`). La regla es
//  gratis y no llama a la IA (P1).
//

import Foundation

enum LimiteDelPresupuesto {

    // MARK: - La regla

    /// Cómo se fija el límite. El valor crudo es el que se guarda en `Budget.limitRule` y viaja por iCloud: no cambia.
    enum Regla: String, CaseIterable, Sendable {
        case fijo = "fixed"
        case segunIngresos = "incomePercent"
        case segunGasto = "typicalSpending"

        /// Lo guardado, o «fijo» si no se entiende (un presupuesto de antes, o un valor de una versión posterior).
        init(guardada raw: String) {
            self = Regla(rawValue: raw) ?? .fijo
        }
    }

    /// Meses completos que mira «según lo que gastas».
    static let mesesDeGastoTipico = 3

    /// Solo los presupuestos mensuales siguen una regla: la regla habla de los ingresos del mes y se recalcula el 1.
    /// Semanal, anual y único se quedan en el monto fijo.
    static func admiteRegla(periodType: String) -> Bool {
        periodType == BudgetPeriodType.monthly.rawValue
    }

    // MARK: - Lo que se dice junto al límite

    enum Nota: Equatable, Sendable {
        /// Un ingreso fijo que suele llegar el día `dia` no llegó: el límite bajó `bajada` respecto a contarlo.
        case ingresoNoLlego(nombre: String?, monto: Double, dia: Int, bajada: Double)
        /// No hay ingresos ni fijos en el mes: se usa el monto fijo hasta que llegue el primero.
        case sinIngresos
        /// «Según lo que gastas» con menos de 3 meses completos: el límite sale de los que hay y es provisional.
        case provisional(meses: Int)
        /// «Según lo que gastas» sin un mes completo de registros: se usa el monto fijo.
        case sinHistoria
    }

    struct Resultado: Equatable, Sendable {
        /// La cifra del mes, la misma en todas las pantallas.
        let limite: Double
        /// La regla que eligió la persona.
        let reglaElegida: Regla
        /// `true` si la cifra salió de la regla; `false` si es el monto fijo (regla fija, presupuesto no mensual, o una
        /// regla que aún no tiene datos).
        let siguioLaRegla: Bool
        let notas: [Nota]
        /// Los ingresos que usó «según lo que ganas» (lo cobrado más lo que aún espera), para el detalle del editor.
        var ingresosDelMes: Double? = nil
        /// Cuánto de esos ingresos salió de una tasa aproximada (para su «≈»).
        var ingresosAproximados: Double = 0
        /// Cuánto del límite salió de una tasa aproximada: el numerador de su «≈» (`ApproximateMarkThreshold`), como
        /// `spentApproximateMagnitudes` lo es de lo gastado.
        var magnitudAproximada: Double = 0

        /// El límite lleva «≈»: lo aproximado pesa en la cifra (`ApproximateMarkThreshold`). Un límite fijo nunca.
        var esAproximado: Bool {
            ApproximateMarkThreshold.marks(approximate: magnitudAproximada, total: limite)
        }

        static func fijo(_ limite: Double, elegida: Regla = .fijo, notas: [Nota] = []) -> Resultado {
            Resultado(limite: limite, reglaElegida: elegida, siguioLaRegla: false, notas: notas)
        }

        /// El ingreso fijo que no llegó, si lo hay (el primero: el que más pesa va primero).
        var ingresoQueNoLlego: Nota? {
            notas.first { if case .ingresoNoLlego = $0 { return true } else { return false } }
        }
    }

    // MARK: - Según lo que ganas

    /// Un ingreso fijo del mes, ya medido: cuánto suele traer, qué día y cuánto llegó.
    struct FijoDelMes: Equatable, Sendable {
        let nombre: String?
        let monto: Double
        let dia: Int
        let unaVezAlMes: Bool
        let recibido: Double
    }

    /// Cuándo se mira el mes: en curso (con el día de hoy), uno que ya cerró o uno que aún no empieza.
    enum Momento: Equatable, Sendable {
        case enCurso(dia: Int)
        case cerrado
        case futuro
    }

    struct IngresosDelMes: Equatable, Sendable {
        /// Lo cobrado en el mes, con signo (una devolución resta), en la divisa del presupuesto.
        let cobrado: Double
        let fijos: [FijoDelMes]
        let momento: Momento
        /// Cuánto de lo cobrado se convirtió con una tasa aproximada (suma de magnitudes).
        var cobradoAproximado: Double = 0
    }

    /// Lo que aún se espera de los fijos y los que no llegaron. Un fijo de una vez al mes que pasó su día sin llegar ya
    /// no se espera: «el límite baja ese día». Uno que llega varias veces al mes (una quincena) se espera entero hasta que
    /// el mes cierra. En un mes cerrado no se espera nada: lo que llegó, llegó.
    static func esperado(_ ingresos: IngresosDelMes) -> (pendiente: Double, noLlegaron: [FijoDelMes]) {
        var pendiente = 0.0
        var noLlegaron: [FijoDelMes] = []
        for fijo in ingresos.fijos where fijo.monto > 0 {
            guard !FlujoProyeccionInteligente.yaLlego(fijo.recibido, de: fijo.monto) else { continue }
            let falta = max(fijo.monto - max(fijo.recibido, 0), 0)
            switch ingresos.momento {
            case .cerrado:
                continue
            case .futuro:
                pendiente += falta
            case .enCurso(let hoy):
                if fijo.unaVezAlMes, hoy > fijo.dia {
                    noLlegaron.append(fijo)
                } else {
                    pendiente += falta
                }
            }
        }
        return (pendiente, noLlegaron.sorted { ($0.monto, $1.dia) > ($1.monto, $0.dia) })
    }

    /// El límite según lo que ganas: `porcentaje` % de lo cobrado más lo que se espera. Sin ingresos ni fijos, el monto
    /// fijo («aún no sé cuánto ganas»). El porcentaje se acota a 0…100.
    static func segunIngresos(_ ingresos: IngresosDelMes, porcentaje: Double, limiteFijo: Double) -> Resultado {
        let pct = acotado(porcentaje)
        if ingresos.cobrado <= 0, ingresos.fijos.isEmpty {
            return .fijo(limiteFijo, elegida: .segunIngresos, notas: [.sinIngresos])
        }
        let (pendiente, noLlegaron) = esperado(ingresos)
        let total = max(ingresos.cobrado, 0) + pendiente
        let notas: [Nota] = noLlegaron.map { fijo in
            let falta = max(fijo.monto - max(fijo.recibido, 0), 0)
            return .ingresoNoLlego(nombre: fijo.nombre, monto: fijo.monto, dia: fijo.dia,
                                   bajada: centimos(falta * pct / 100))
        }
        var resultado = Resultado(limite: centimos(total * pct / 100), reglaElegida: .segunIngresos,
                                  siguioLaRegla: true, notas: notas)
        resultado.ingresosDelMes = centimos(total)
        resultado.ingresosAproximados = centimos(min(ingresos.cobradoAproximado, total))
        resultado.magnitudAproximada = centimos(min(ingresos.cobradoAproximado, total) * pct / 100)
        return resultado
    }

    // MARK: - Según lo que gastas

    /// Un gasto de un mes anterior: su importe en la divisa del presupuesto (sin signo, como lo cuenta el presupuesto) y
    /// su grupo (subcategoría, categoría o sin categoría) para saber si se repite.
    struct GastoAnterior: Equatable, Sendable {
        let importe: Double
        let grupo: String
        /// Lo que de ese importe salió de una tasa aproximada (0 o el importe).
        var aproximado: Double = 0
    }

    struct MesDeGasto: Equatable, Sendable {
        let mes: Date
        /// Lo gastado en el mes, con la misma suma que Planificación (`BudgetsViewModel.calculateSpending`).
        let total: Double
        let gastos: [GastoAnterior]
    }

    /// El gasto típico de los meses dados (los completos anteriores, como mucho 3) y cuántos hubo. Con 3 meses se quitan
    /// los aislados con los umbrales del Flujo de caja (`FlujoProyeccionInteligente.Umbrales`): un gasto de al menos 3
    /// meses típicos que no se repite en su grupo. Con menos, nada es aislado (lo conservador, como el Flujo de caja). El
    /// típico es la mediana de los totales. `nil` sin ningún mes.
    struct GastoTipico: Equatable, Sendable {
        let valor: Double
        let meses: Int
        /// La parte del típico que salió de tasas aproximadas: la proporción de lo aproximado en los meses que cuentan.
        var aproximado: Double = 0
    }

    static func gastoTipico(_ meses: [MesDeGasto]) -> GastoTipico? {
        guard !meses.isEmpty else { return nil }
        var totales = Dictionary(meses.map { ($0.mes, $0.total) }, uniquingKeysWith: +)
        var aproximadoTotal = meses.reduce(0.0) { $0 + $1.gastos.reduce(0.0) { $0 + $1.aproximado } }
        if meses.count >= mesesDeGastoTipico {
            // El mayor de cada grupo en cada mes: «se repite» mira los otros meses.
            var mayorPorGrupoYMes: [String: [Date: Double]] = [:]
            for mes in meses {
                for gasto in mes.gastos where gasto.importe > 0 {
                    mayorPorGrupoYMes[gasto.grupo, default: [:]][mes.mes] =
                        max(mayorPorGrupoYMes[gasto.grupo]?[mes.mes] ?? 0, gasto.importe)
                }
            }
            let candidatos = meses.flatMap { mes in mes.gastos.map { (mes: mes.mes, gasto: $0) } }
                .filter { $0.gasto.importe > 0 }
                .sorted { ($0.gasto.importe, $0.mes) > ($1.gasto.importe, $1.mes) }
            var porDevolver: [String: Double] = [:]
            for candidato in candidatos {
                var sinEl = totales
                sinEl[candidato.mes, default: 0] -= candidato.gasto.importe
                let tipico = max(FlujoMotorMes.mediana(sinEl.values.filter { $0 > 0 }), 0)
                guard tipico > 0,
                      candidato.gasto.importe >= FlujoProyeccionInteligente.Umbrales.factorAislado * tipico else { continue }
                let seRepite = (mayorPorGrupoYMes[candidato.gasto.grupo] ?? [:]).contains { mes, mayor in
                    mes != candidato.mes && mayor >= FlujoProyeccionInteligente.Umbrales.repeticion * candidato.gasto.importe
                }
                guard !seRepite else { continue }
                totales = sinEl
                aproximadoTotal -= candidato.gasto.aproximado
                porDevolver[candidato.gasto.grupo, default: 0] += candidato.gasto.importe
            }
            // La devolución de un aislado sale con él, como en `FlujoProyeccionInteligente`: si no, su mes quedaría en negativo.
            let devoluciones = meses.flatMap { mes in mes.gastos.map { (mes: mes.mes, gasto: $0) } }
                .filter { $0.gasto.importe < 0 }
                .sorted { ($0.gasto.importe, $0.mes) < ($1.gasto.importe, $1.mes) }
            for devolucion in devoluciones {
                guard let resta = porDevolver[devolucion.gasto.grupo],
                      -devolucion.gasto.importe <= resta + 0.005 else { continue }
                porDevolver[devolucion.gasto.grupo] = resta + devolucion.gasto.importe
                totales[devolucion.mes, default: 0] -= devolucion.gasto.importe
                aproximadoTotal -= devolucion.gasto.aproximado
            }
        }
        let valor = max(FlujoMotorMes.mediana(Array(totales.values)), 0)
        let suma = totales.values.reduce(0, +)
        // Con devoluciones la suma puede quedar en cero o en negativo: sin contra qué medir la duda, todo es dudoso.
        let dudoso = max(aproximadoTotal, 0)
        let proporcion = suma > 0 ? min(dudoso / suma, 1) : (dudoso > 0.005 ? 1 : 0)
        return GastoTipico(valor: centimos(valor), meses: meses.count, aproximado: centimos(valor * proporcion))
    }

    /// El límite según lo que gastas. Sin un mes completo, el monto fijo; con menos de 3, provisional.
    static func segunGasto(_ tipico: GastoTipico?, limiteFijo: Double) -> Resultado {
        guard let tipico, tipico.meses > 0 else {
            return .fijo(limiteFijo, elegida: .segunGasto, notas: [.sinHistoria])
        }
        let notas: [Nota] = tipico.meses < mesesDeGastoTipico ? [.provisional(meses: tipico.meses)] : []
        var resultado = Resultado(limite: tipico.valor, reglaElegida: .segunGasto, siguioLaRegla: true, notas: notas)
        resultado.magnitudAproximada = tipico.aproximado
        return resultado
    }

    // MARK: - Piezas

    static func acotado(_ porcentaje: Double) -> Double {
        guard porcentaje.isFinite else { return 0 }
        return min(max(porcentaje, 0), 100)
    }

    /// Al céntimo: la misma cifra en dos teléfonos aunque la suma de coma flotante llegue en otro orden.
    static func centimos(_ valor: Double) -> Double {
        guard valor.isFinite else { return 0 }
        return (valor * 100).rounded() / 100
    }
}
