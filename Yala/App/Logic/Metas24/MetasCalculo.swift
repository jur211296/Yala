//
//  MetasCalculo.swift
//  Yala
//
//  El dinero de las metas de ahorro (Metas 2.4, lote P06). Pura: no lee SwiftData ni el reloj.
//
//  Lo que eligió Jürgen el 10-dic-2026 (t2340u-1, «todas las recomendadas»):
//  - `metas_base: A`: la meta arranca con lo que ya hay en sus cuentas (el apartado inicial por cuenta) y luego se llena
//    con lo que entra.
//  - `reparto: A` + `reparto_cuando: A`: de cada ingreso a una cuenta de metas, cada meta atada a esa cuenta recibe su
//    MONTO FIJO al mes, solo, al entrar. Lo que sobra queda «sin asignar» en la cuenta.
//  - `saldo_baja: A`: si la cuenta baja por un gasto ajeno, primero se usa lo sin asignar y luego la app pregunta.
//
//  El reparto NO se guarda al entrar el dinero: se DERIVA del historial de la cuenta cada vez. Así lo que entra sube la
//  meta sin otro registro (criterio 7 del ticket), dos teléfonos nunca reparten dos veces el mismo ingreso, y borrar o
//  editar un ingreso corrige la meta sola. Lo único que se guarda es lo que decide la persona: el apartado inicial y los
//  movimientos manuales (Agregar, Retirar, Usar, la respuesta a «¿de qué meta salen?» y el interés registrado).
//
//  Todo va en CÉNTIMOS enteros de la divisa de cada cuenta. El monto fijo es «al mes»: con dos ingresos en el mismo mes,
//  el segundo completa lo que le falte a la meta ese mes (así «S/ 300 al mes» y «de cada ingreso» dicen lo mismo con un
//  sueldo). El mes es el del calendario y cierra en 23:59:59 (`CLAUDE.md`, «Cálculos con fechas»): se agrupa por
//  componentes de año y mes, nunca por intervalos que compartan su borde.
//

import Foundation

nonisolated enum MetasCalculo {

    // MARK: - Entradas

    /// Un movimiento que decidió la persona. `monto` con signo, en céntimos de la divisa de `cuenta`: Agregar y el
    /// interés suman; Retirar, Usar y la respuesta a «¿de qué meta salen?» restan.
    struct Ajuste: Codable, Equatable, Sendable {
        enum Tipo: String, Codable, Sendable {
            case agregar
            case retirar
            case usar
            /// La respuesta a «¿de qué meta salen?» cuando la cuenta bajó por un gasto ajeno.
            case baja
            /// La parte de un interés registrado que le toca a la meta.
            case interes
        }

        let tipo: Tipo
        let cuenta: UUID
        let monto: Int64
        let fecha: Date
    }

    /// Una meta, tal como la guarda el modelo. `cuentas` en el orden elegido; `inicial` es el apartado de lo que ya había
    /// en cada cuenta al crearla.
    struct Meta: Equatable, Sendable {
        let id: UUID
        let objetivo: Int64
        let montoMensual: Int64
        let cuentas: [UUID]
        let creada: Date
        let inicial: [UUID: Int64]
        let ajustes: [Ajuste]
        /// Cuenta → divisa de la meta (multiplica). Sin entrada, la cuenta está en la divisa de la meta. Va en la meta y
        /// no en el cálculo: dos metas en divisas distintas pueden compartir una cuenta.
        let factor: [UUID: Double]

        init(
            id: UUID,
            objetivo: Int64,
            montoMensual: Int64,
            cuentas: [UUID],
            creada: Date,
            inicial: [UUID: Int64] = [:],
            ajustes: [Ajuste] = [],
            factor: [UUID: Double] = [:]
        ) {
            self.id = id
            self.objetivo = objetivo
            self.montoMensual = montoMensual
            self.cuentas = cuentas
            self.creada = creada
            self.inicial = inicial
            self.ajustes = ajustes
            self.factor = factor
        }
    }

    /// Un ingreso que se reparte: entró a `cuenta` y no es un ajuste de saldo, el interés ya registrado ni dinero que
    /// pasa entre dos cuentas de metas (lo decide `MetasEntradas`).
    struct Entrada: Equatable, Sendable {
        let cuenta: UUID
        let monto: Int64
        let fecha: Date
        /// Desempate entre dos ingresos de la misma fecha (el orden de alta).
        let orden: Date

        init(cuenta: UUID, monto: Int64, fecha: Date, orden: Date? = nil) {
            self.cuenta = cuenta
            self.monto = monto
            self.fecha = fecha
            self.orden = orden ?? fecha
        }
    }

    /// Año y mes del calendario.
    struct Mes: Hashable, Comparable, Sendable {
        let anio: Int
        let mes: Int

        static func < (a: Mes, b: Mes) -> Bool { (a.anio, a.mes) < (b.anio, b.mes) }

        static func de(_ fecha: Date, calendar: Calendar) -> Mes {
            let c = calendar.dateComponents([.year, .month], from: fecha)
            return Mes(anio: c.year ?? 0, mes: c.month ?? 1)
        }

        func sumando(_ meses: Int) -> Mes {
            let total = anio * 12 + (mes - 1) + meses
            return Mes(anio: total / 12, mes: total % 12 + 1)
        }

        /// Meses de `self` a `otro` (positivo si `otro` es después).
        func meses(hasta otro: Mes) -> Int { (otro.anio * 12 + otro.mes) - (anio * 12 + mes) }

        /// El primer instante del mes.
        func inicio(calendar: Calendar) -> Date? {
            calendar.date(from: DateComponents(year: anio, month: mes, day: 1))
        }
    }

    // MARK: - Resultado

    struct Estado: Equatable, Sendable {
        /// Lo apartado de cada meta en cada cuenta, en céntimos de la cuenta.
        var apartado: [UUID: [UUID: Int64]] = [:]
        /// Lo que el reparto automático le dio a cada meta en cada mes, en céntimos de la meta.
        var repartidoPorMes: [UUID: [Mes: Int64]] = [:]

        func apartado(meta: UUID, cuenta: UUID) -> Int64 { apartado[meta]?[cuenta] ?? 0 }

        /// Todo lo apartado de una meta. Con cuentas en otra divisa, `factor` pasa cada cuenta a la de la meta.
        func total(meta: UUID, factor: [UUID: Double] = [:]) -> Int64 {
            (apartado[meta] ?? [:]).reduce(0) { suma, par in suma + MetasCalculo.convertir(par.value, factor[par.key]) }
        }

        /// Todo lo apartado por las metas en una cuenta.
        func enMetas(cuenta: UUID) -> Int64 {
            apartado.values.reduce(0) { $0 + ($1[cuenta] ?? 0) }
        }

        func repartido(meta: UUID, mes: Mes) -> Int64 { repartidoPorMes[meta]?[mes] ?? 0 }
    }

    // MARK: - El reparto

    /// Recorre las metas y los ingresos en orden de fecha y devuelve lo apartado.
    ///
    /// Cada ingreso de una cuenta reparte, en el orden de `metas`, el monto del mes que le falte a cada meta atada a esa
    /// cuenta, sin pasarse de lo que entró ni de lo que le falta a la meta (una meta cumplida deja de apartar). Un ingreso
    /// anterior a la creación de la meta no la llena: eso ya está en su apartado inicial.
    static func estado(
        metas: [Meta],
        entradas: [Entrada],
        calendar: Calendar
    ) -> Estado {
        var estado = Estado()
        for meta in metas {
            var porCuenta: [UUID: Int64] = [:]
            for (cuenta, monto) in meta.inicial where monto != 0 { porCuenta[cuenta] = monto }
            estado.apartado[meta.id] = porCuenta
        }

        enum Evento {
            case entrada(Entrada)
            case ajuste(UUID, Ajuste)
            var fecha: Date {
                switch self {
                case .entrada(let e): return e.fecha
                case .ajuste(_, let a): return a.fecha
                }
            }
            var orden: Date {
                switch self {
                case .entrada(let e): return e.orden
                case .ajuste(_, let a): return a.fecha
                }
            }
        }

        var eventos: [Evento] = entradas.filter { $0.monto > 0 }.map { .entrada($0) }
        for meta in metas { eventos += meta.ajustes.map { .ajuste(meta.id, $0) } }
        eventos.sort { ($0.fecha, $0.orden) < ($1.fecha, $1.orden) }

        for evento in eventos {
            switch evento {
            case .ajuste(let metaID, let ajuste):
                estado.apartado[metaID, default: [:]][ajuste.cuenta, default: 0] += ajuste.monto
            case .entrada(let entrada):
                var queda = entrada.monto
                let mes = Mes.de(entrada.fecha, calendar: calendar)
                for meta in metas where queda > 0 && meta.cuentas.contains(entrada.cuenta) && meta.creada <= entrada.fecha {
                    // El monto del mes y lo repartido van en la divisa de la meta; `toca`, en la de la cuenta.
                    let faltaMes = desconvertir(
                        max(0, meta.montoMensual - estado.repartido(meta: meta.id, mes: mes)), meta.factor[entrada.cuenta])
                    let faltaObjetivo = max(0, meta.objetivo - estado.total(meta: meta.id, factor: meta.factor))
                    let faltaObjetivoCuenta = desconvertir(faltaObjetivo, meta.factor[entrada.cuenta])
                    let toca = min(queda, faltaMes, faltaObjetivoCuenta)
                    guard toca > 0 else { continue }
                    estado.apartado[meta.id, default: [:]][entrada.cuenta, default: 0] += toca
                    estado.repartidoPorMes[meta.id, default: [:]][mes, default: 0] += convertir(toca, meta.factor[entrada.cuenta])
                    queda -= toca
                }
            }
        }
        return estado
    }

    // MARK: - Lo sin asignar y la cuenta que baja

    /// Lo que hay en la cuenta sin meta. Negativo si la cuenta bajó por debajo de lo apartado.
    static func sinAsignar(saldo: Int64, cuenta: UUID, estado: Estado) -> Int64 {
        saldo - estado.enMetas(cuenta: cuenta)
    }

    /// `saldo_baja: A`. Si la cuenta quedó por debajo de lo que tienen sus metas, cuánto falta y qué metas tienen dinero
    /// ahí (en el orden de `metas`), para preguntar de cuál sale. `nil` si lo sin asignar alcanzó.
    struct Baja: Equatable, Sendable {
        let cuenta: UUID
        let faltan: Int64
        let metas: [UUID]
    }

    static func baja(saldo: Int64, cuenta: UUID, metas: [Meta], estado: Estado) -> Baja? {
        let libre = sinAsignar(saldo: saldo, cuenta: cuenta, estado: estado)
        guard libre < 0 else { return nil }
        let conDinero = metas.map(\.id).filter { estado.apartado(meta: $0, cuenta: cuenta) > 0 }
        guard !conDinero.isEmpty else { return nil }
        return Baja(cuenta: cuenta, faltan: -libre, metas: conDinero)
    }

    /// La respuesta a «¿de qué meta salen?»: lo que se descuenta de la meta elegida (nunca más de lo que tiene ahí).
    static func descuento(de meta: UUID, baja: Baja, estado: Estado) -> Int64 {
        min(baja.faltan, max(0, estado.apartado(meta: meta, cuenta: baja.cuenta)))
    }

    // MARK: - El interés

    /// TEM a partir de la TREA (fracción). 0 o menos = sin interés.
    static func tasaMensual(trea: Double) -> Double {
        guard trea > 0, trea.isFinite else { return 0 }
        return pow(1 + trea, 1.0 / 12.0) - 1
    }

    /// El interés de un mes sobre `saldo` a `trea`, en céntimos. Es una proyección: no cambia ningún saldo.
    static func interesDelMes(saldo: Int64, trea: Double) -> Int64 {
        guard saldo > 0 else { return 0 }
        return redondear(Double(saldo) * tasaMensual(trea: trea))
    }

    /// El interés de un depósito a plazo de `desde` a `vence`, en céntimos. Año de 360 días, como la TREA de la SBS.
    static func interesHastaVencer(saldo: Int64, trea: Double, desde: Date, vence: Date, calendar: Calendar) -> Int64 {
        guard saldo > 0, trea > 0, trea.isFinite, vence > desde else { return 0 }
        let dias = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: desde), to: calendar.startOfDay(for: vence)
        ).day ?? 0
        guard dias > 0 else { return 0 }
        return redondear(Double(saldo) * (pow(1 + trea, Double(dias) / 360.0) - 1))
    }

    /// Reparte un interés registrado entre las metas de la cuenta, en proporción a lo que cada una tiene ahí. La última
    /// meta con dinero absorbe el residuo de céntimos, así la suma cuadra con lo que les toca. Lo que corresponde a lo
    /// sin asignar se queda sin asignar.
    static func repartoDeInteres(monto: Int64, saldo: Int64, cuenta: UUID, metas: [UUID], estado: Estado) -> [UUID: Int64] {
        guard monto > 0, saldo > 0 else { return [:] }
        let tienen = metas.map { ($0, max(0, estado.apartado(meta: $0, cuenta: cuenta))) }.filter { $0.1 > 0 }
        let enMetas = tienen.reduce(0) { $0 + $1.1 }
        guard enMetas > 0 else { return [:] }
        let base = max(saldo, enMetas)
        let paraMetas = redondear(Double(monto) * Double(enMetas) / Double(base))
        var resultado: [UUID: Int64] = [:]
        var dado: Int64 = 0
        for (i, par) in tienen.enumerated() {
            let parte = i == tienen.count - 1
                ? paraMetas - dado
                : redondear(Double(paraMetas) * Double(par.1) / Double(enMetas))
            resultado[par.0] = parte
            dado += parte
        }
        return resultado
    }

    // MARK: - Cuándo llegas

    /// Lo que entró a la meta al mes: promedio de lo repartido y agregado en los 3 meses completos antes de `hoy` (solo
    /// los meses con la meta ya creada). Sin historia o sin nada entrado, su monto del mes.
    static func ritmo(meta: Meta, estado: Estado, hoy: Date, calendar: Calendar) -> Int64 {
        let actual = Mes.de(hoy, calendar: calendar)
        let creada = Mes.de(meta.creada, calendar: calendar)
        let meses = (1...3).map { actual.sumando(-$0) }.filter { $0 >= creada }
        guard !meses.isEmpty else { return meta.montoMensual }
        let suma = meses.reduce(Int64(0)) { $0 + entro(meta: meta, estado: estado, mes: $1, calendar: calendar) }
        let promedio = suma / Int64(meses.count)
        return promedio > 0 ? promedio : meta.montoMensual
    }

    /// Lo que entró a la meta en `mes`: lo repartido de lo que entró a sus cuentas más lo agregado a mano. Es la barra
    /// verde de la proyección y la base del ritmo.
    static func entro(meta: Meta, estado: Estado, mes: Mes, calendar: Calendar) -> Int64 {
        let agregado = meta.ajustes
            .filter { $0.tipo == .agregar && Mes.de($0.fecha, calendar: calendar) == mes }
            .reduce(Int64(0)) { $0 + convertir($1.monto, meta.factor[$1.cuenta]) }
        return estado.repartido(meta: meta.id, mes: mes) + agregado
    }

    /// El mes en que la meta llega a su objetivo a `ritmo` al mes con el interés `tasaMensual` sobre lo que lleva. `nil`
    /// si no llega en 20 años. El mes actual si ya llegó.
    static func llegas(actual: Int64, objetivo: Int64, ritmo: Int64, tasaMensual: Double, hoy: Date, calendar: Calendar) -> Mes? {
        let mes = Mes.de(hoy, calendar: calendar)
        guard actual < objetivo else { return mes }
        var lleva = Double(actual)
        for i in 1...240 {
            lleva = lleva * (1 + max(0, tasaMensual)) + Double(max(0, ritmo))
            if lleva >= Double(objetivo) { return mes.sumando(i) }
        }
        return nil
    }

    /// Una barra de la proyección del detalle: lo que entró en un mes pasado o lo que entraría a tu ritmo.
    struct Barra: Equatable, Sendable {
        let mes: Mes
        let monto: Int64
        let proyectada: Bool
        /// El mes en que llega al objetivo (la barra lleva ✓).
        let llega: Bool
    }

    /// Los `historia` meses completos antes de `hoy` (lo que entró) y `futuro` meses desde el actual (el ritmo más el
    /// interés de lo que llevaría). Un mes anterior a la meta pinta 0.
    static func barras(
        meta: Meta, estado: Estado, tasaMensual: Double, hoy: Date, calendar: Calendar, historia: Int = 3, futuro: Int = 5
    ) -> [Barra] {
        let actual = Mes.de(hoy, calendar: calendar)
        let creada = Mes.de(meta.creada, calendar: calendar)
        let ritmo = ritmo(meta: meta, estado: estado, hoy: hoy, calendar: calendar)
        let total = estado.total(meta: meta.id, factor: meta.factor)
        let llegaEn = llegas(actual: total, objetivo: meta.objetivo, ritmo: ritmo, tasaMensual: tasaMensual, hoy: hoy,
                             calendar: calendar)
        var barras: [Barra] = (1...max(1, historia)).reversed().map { atras in
            let mes = actual.sumando(-atras)
            let monto = mes >= creada ? entro(meta: meta, estado: estado, mes: mes, calendar: calendar) : 0
            return Barra(mes: mes, monto: monto, proyectada: false, llega: false)
        }
        var lleva = Double(total)
        for adelante in 0..<max(1, futuro) {
            let mes = actual.sumando(adelante)
            let interes = lleva * max(0, tasaMensual)
            let monto = total >= meta.objetivo ? 0 : redondear(interes) + max(0, ritmo)
            lleva += Double(monto)
            barras.append(Barra(mes: mes, monto: monto, proyectada: true, llega: llegaEn == mes && total < meta.objetivo))
        }
        return barras
    }

    /// Cuánto hace falta al mes para llegar en `fecha`: lo que falta entre los meses que quedan hasta el de la fecha
    /// (redondeado al céntimo hacia arriba). Con la fecha en el mes actual o ya pasada, todo lo que falta.
    static func necesitasAlMes(actual: Int64, objetivo: Int64, fecha: Date, hoy: Date, calendar: Calendar) -> Int64 {
        let falta = max(0, objetivo - actual)
        guard falta > 0 else { return 0 }
        let meses = Mes.de(hoy, calendar: calendar).meses(hasta: Mes.de(fecha, calendar: calendar))
        guard meses > 0 else { return falta }
        return (falta + Int64(meses) - 1) / Int64(meses)
    }

    // MARK: - El Flujo de caja

    /// `metas_flujo: A`. Lo que la regla aparta en `mes`: el monto del mes de cada meta que aún no llegó, sin pasarse de
    /// lo que le falta. En el mes en curso, solo lo que le falta repartir ese mes. Un mes pasado, lo que se repartió.
    static func paraMetas(
        mes: Mes,
        metas: [Meta],
        estado: Estado,
        hoy: Date,
        calendar: Calendar
    ) -> Int64 {
        let actual = Mes.de(hoy, calendar: calendar)
        if mes < actual {
            return metas.reduce(0) { $0 + estado.repartido(meta: $1.id, mes: mes) }
        }
        var total: Int64 = 0
        for meta in metas {
            guard Mes.de(meta.creada, calendar: calendar) <= mes else { continue }
            var falta = max(0, meta.objetivo - estado.total(meta: meta.id, factor: meta.factor))
            var cursor = actual
            while cursor <= mes, falta > 0 {
                let ya = cursor == actual ? estado.repartido(meta: meta.id, mes: cursor) : 0
                let aparta = min(falta, max(0, meta.montoMensual - ya))
                if cursor == mes { total += aparta }
                falta -= aparta
                cursor = cursor.sumando(1)
            }
        }
        return total
    }

    // MARK: - Tasa de ahorro

    /// Qué parte de lo que entró en `mes` fue a las metas, de 0 a 1. `nil` sin ingresos.
    static func tasaDeAhorro(mes: Mes, metas: [Meta], estado: Estado, ingresos: Int64) -> Double? {
        guard ingresos > 0 else { return nil }
        let apartado = metas.reduce(0) { $0 + estado.repartido(meta: $1.id, mes: mes) }
        return min(1, Double(apartado) / Double(ingresos))
    }

    // MARK: - Céntimos

    static func cents(_ value: Double) -> Int64 {
        guard value.isFinite else { return 0 }
        return redondear(value * 100)
    }

    static func importe(_ cents: Int64) -> Double { Double(cents) / 100 }

    static func redondear(_ value: Double) -> Int64 {
        guard value.isFinite, abs(value) < 9e17 else { return 0 }
        return Int64((value + (value >= 0 ? 0.5 : -0.5)).rounded(.towardZero))
    }

    static func convertir(_ cents: Int64, _ factor: Double?) -> Int64 {
        guard let factor, factor.isFinite, factor > 0, factor != 1 else { return cents }
        return redondear(Double(cents) * factor)
    }

    static func desconvertir(_ cents: Int64, _ factor: Double?) -> Int64 {
        guard let factor, factor.isFinite, factor > 0, factor != 1 else { return cents }
        return redondear(Double(cents) / factor)
    }
}
