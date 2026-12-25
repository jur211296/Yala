//
//  SaldoInicialEnCuotasLogic.swift
//  Yala
//
//  Pasar a cuotas una parte del saldo inicial de una tarjeta de crédito (card YAL-399, punto 4 del ticket
//  `2026-12-11-cuotas-en-la-tarjeta`). Si al crear la tarjeta en Yala la deuda del banco ya traía compras en cuotas, el
//  saldo inicial se facturaba entero. Ahora una parte se guarda como un ajuste de saldo en cuotas (la «parte») y el saldo
//  inicial baja en ese monto: lo que se debe no cambia, solo cómo lo factura la tarjeta.
//
//  La parte es un `TransactionItem` con `balanceAdjustmentType == "adjustment"` y cuotas
//  (`installmentCount`/`installmentFirstDueDate`): un ajuste no cuenta como gasto en ningún total, y la tarjeta factura
//  sus cuotas igual que las de una compra (`CreditCardStatementLogic` lee las cuotas de cualquier movimiento negativo).
//  Ningún ajuste normal lleva cuotas (el detalle y el chip de cuotas los excluyen), así que la marca no necesita campo
//  nuevo. Comparte la fecha del saldo inicial.
//
//  Dos teléfonos sin conexión (card YAL-741): el importe del saldo inicial es «lo que queda», y dos teléfonos que pasan
//  partes distintas guardan cada uno el suyo; al sincronizar gana uno solo y la parte del otro quedaba sin descontar. Por
//  eso el saldo inicial lleva en `metaRef` qué partes tiene YA descontadas y por cuánto, y cada parte, cuánto salió de él.
//  Todo lo que se debía es siempre «lo que queda + lo descontado», gane el guardado que gane, y la parte que falte se
//  descuenta después (`pendiente`). El importe sigue siendo lo que queda: lo suman la web, los widgets y las versiones
//  anteriores.
//
//  Devolver una parte y editar el saldo inicial (YAL-748) no caben en esa fila: si el otro teléfono guarda el último, su
//  guardado se los lleva. Por eso los dos REEMPLAZAN la fila del saldo inicial por otra (`SaldoInicialEnCuotasService
//  .rehacer`): el guardado del otro cae sobre la fila vieja, y la nueva trae qué se devolvió y cuándo se editó. Si las dos
//  llegan a convivir, `fundir` deja una.
//
//  Pura: recibe los datos, no lee SwiftData ni la hora.
//

import Foundation

nonisolated enum SaldoInicialEnCuotasLogic {

    /// El `balanceAdjustmentType` del saldo inicial y de la parte (`InitialBalanceService.typeInitialBalance` y
    /// `.typeAdjustment`; aquí copiados porque el servicio vive en el actor principal: un test fija la paridad).
    static let tipoSaldoInicial = "initial_balance"
    static let tipoParte = "adjustment"

    /// Las cuotas que quedan que se pueden elegir.
    static let cuotasRange = 1...60

    /// ¿Es una parte del saldo inicial pasada a cuotas?
    static func esParte(balanceAdjustmentType: String?, installmentCount: Int?) -> Bool {
        balanceAdjustmentType == tipoParte && installmentCount != nil
    }

    /// El detalle del saldo inicial ofrece «Pasar a cuotas una parte» solo en una tarjeta de crédito que debe algo.
    static func ofrecePasar(balanceAdjustmentType: String?, esTarjeta: Bool, amount: Double) -> Bool {
        balanceAdjustmentType == tipoSaldoInicial && esTarjeta && centavos(amount) < 0
    }

    // MARK: - Cuánto se puede pasar

    /// Lo que se puede pasar a cuotas: lo que debe el saldo inicial, más lo que ya tiene la parte que se edita. Los dos
    /// importes con su signo (una deuda es negativa).
    static func disponible(saldoInicial: Double, parteActual: Double = 0) -> Double {
        max(0, -dinero(centavos(saldoInicial) + centavos(parteActual)))
    }

    enum Problema: Equatable, Sendable {
        case sinMonto
        /// Más de lo que debe el saldo inicial: lo que debes cambiaría.
        case pasaDelSaldo(disponible: Double)
        case cuotasFueraDeRango
    }

    static func problema(monto: Double, cuotas: Int, disponible: Double) -> Problema? {
        guard monto.isFinite, centavos(monto) > 0 else { return .sinMonto }
        guard centavos(monto) <= centavos(disponible) else { return .pasaDelSaldo(disponible: disponible) }
        guard cuotasRange.contains(cuotas) else { return .cuotasFueraDeRango }
        return nil
    }

    // MARK: - Cómo queda

    struct Reparto: Equatable, Sendable {
        /// El nuevo importe del saldo inicial (con signo).
        let saldoInicial: Double
        /// El importe de la parte (negativo).
        let parte: Double
    }

    /// Lo que queda al guardar `monto` en cuotas: la suma del saldo inicial y la parte no cambia, al céntimo.
    /// `parteActual` es 0 al pasar una parte nueva.
    static func reparto(saldoInicial: Double, parteActual: Double = 0, monto: Double) -> Reparto {
        let total = centavos(saldoInicial) + centavos(parteActual)
        let parte = -abs(centavos(monto))
        return Reparto(saldoInicial: dinero(total - parte), parte: dinero(parte))
    }

    /// Lo que queda al devolver la parte entera al saldo inicial.
    static func alDevolver(saldoInicial: Double, parte: Double) -> Double {
        dinero(centavos(saldoInicial) + centavos(parte))
    }

    // MARK: - Lo ya descontado (viaja en `metaRef`)

    /// Lo que una parte dice de sí misma: de qué cuenta es el saldo inicial del que salió, su clave y cuánto salió de él.
    /// Editar la parte como un registro cualquiera cambia su importe, pero no esto: ahí la deuda cambia a propósito.
    /// «saldoEnCuotas:<cuenta>:<clave>:<céntimos>».
    struct Marca: Equatable, Sendable {
        let cuenta: UUID
        let clave: String
        let centavos: Int64

        static let prefijo = "saldoEnCuotas:"

        var texto: String { "\(Self.prefijo)\(cuenta.uuidString):\(clave):\(centavos)" }

        init(cuenta: UUID, clave: String, centavos: Int64) {
            self.cuenta = cuenta
            self.clave = clave
            self.centavos = centavos
        }

        init?(_ metaRef: String?) {
            guard let metaRef, metaRef.hasPrefix(Self.prefijo) else { return nil }
            let campos = metaRef.dropFirst(Self.prefijo.count).split(separator: ":")
            guard campos.count == 3, let cuenta = UUID(uuidString: String(campos[0])), let centavos = Int64(campos[2])
            else { return nil }
            self.init(cuenta: cuenta, clave: String(campos[1]), centavos: centavos)
        }
    }

    /// Lo que un saldo inicial tiene ya descontado: clave de la parte → céntimos.
    /// «saldoInicial:<clave>=<céntimos>,<clave>=<céntimos>», en orden: dos teléfonos con lo mismo escriben lo mismo.
    /// Lo demás que guarda va en la misma lista con claves que ninguna parte usa: una versión anterior lo conserva y no lo
    /// cuenta, porque solo mira las claves de las partes que ve.
    struct Descontado: Equatable, Sendable {
        var partes: [String: Int64] = [:]
        /// Las partes devueltas al saldo inicial. Una que falta y está aquí se repone; una que falta y no está, la borró la
        /// persona en Registros y la deuda baja.
        var devueltas: Set<String> = []
        /// Cuándo se escribió a mano lo que se debía, en milisegundos. 0 = nunca.
        var edicion: Int64 = 0
        /// Cuándo nació esta fila en lugar de otra, en milisegundos, y un número al azar que desempata igual en todos los
        /// teléfonos. 0 = es la fila de siempre.
        var version: Int64 = 0
        var desempate: Int64 = 0

        static let prefijo = "saldoInicial:"
        private static let claveEdicion = "edicion"
        private static let claveVersion = "version"
        private static let claveDesempate = "desempate"
        private static let prefijoDevuelta = "v"

        var texto: String {
            var todo = partes
            for clave in devueltas { todo[Self.prefijoDevuelta + clave] = 1 }
            if edicion != 0 { todo[Self.claveEdicion] = edicion }
            if version != 0 { todo[Self.claveVersion] = version }
            if desempate != 0 { todo[Self.claveDesempate] = desempate }
            return Self.prefijo + todo.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
        }

        init(partes: [String: Int64] = [:]) { self.partes = partes }

        /// `nil` = un saldo inicial de antes (o sin partes): su importe ya cuadra con las partes que hay.
        init?(_ metaRef: String?) {
            guard let metaRef, metaRef.hasPrefix(Self.prefijo) else { return nil }
            for par in metaRef.dropFirst(Self.prefijo.count).split(separator: ",") {
                let campos = par.split(separator: "=")
                // Un texto que no se entiende no se adivina: sin él no se toca ningún importe.
                guard campos.count == 2, let centavos = Int64(campos[1]) else { return nil }
                let clave = String(campos[0])
                switch clave {
                case Self.claveEdicion: edicion = centavos
                case Self.claveVersion: version = centavos
                case Self.claveDesempate: desempate = centavos
                case _ where clave.hasPrefix(Self.prefijoDevuelta): devueltas.insert(String(clave.dropFirst()))
                default: partes[clave] = centavos
                }
            }
        }
    }

    static func claveNueva() -> String { String(UUID().uuidString.prefix(8)) }

    /// La clave de una parte guardada antes de que llevara la suya: el segundo en que se creó, que es el mismo en todos los
    /// teléfonos (los milisegundos pueden no serlo).
    static func claveAntigua(creada: Date) -> String {
        let segundos = creada.timeIntervalSince1970.rounded(.down)
        guard segundos.isFinite, abs(segundos) < 9e15 else { return "a0" }
        return "a\(Int64(segundos))"
    }

    /// Lo que falta descontar del saldo inicial, en céntimos (positivo: lo que queda baja), y cómo queda la lista. `nil` si
    /// no falta nada. Una parte descontada que no está (borrada, o que aún no llegó) no cambia nada, salvo que conste
    /// devuelta: entonces vuelve al saldo inicial. `presentes` son las claves de TODAS las partes de la cuenta, también las
    /// que no llevan marca: una que sigue ahí no se da por devuelta (su borrado aún no llegó).
    static func pendiente(descontado: Descontado, partes: [Marca],
                          presentes: Set<String> = []) -> (centavos: Int64, descontado: Descontado)? {
        var lista = descontado
        var falta: Int64 = 0
        for parte in partes where lista.partes[parte.clave] != parte.centavos {
            falta += parte.centavos - (lista.partes[parte.clave] ?? 0)
            lista.partes[parte.clave] = parte.centavos
        }
        let vivas = presentes.union(partes.map(\.clave))
        for clave in lista.devueltas where !vivas.contains(clave) {
            if let centavos = lista.partes.removeValue(forKey: clave) { falta -= centavos }
        }
        return lista == descontado ? nil : (falta, lista)
    }

    /// Con varios saldos iniciales en la cuenta, cuál se queda (su posición) y su lista, con lo que los demás dicen que se
    /// devolvió. Se queda el editado más tarde; sin ediciones, el que nació después. La regla solo mira lo guardado: todos
    /// los teléfonos eligen el mismo. `nil` si no son el mismo saldo inicial (`creados`: el reemplazo conserva cuándo nació el
    /// primero; dos cuentas fundidas traen cada una el suyo) o si ninguno nació en lugar de otro: no se adivina.
    static func fundir(_ listas: [Descontado?], creados: [Date]) -> (posicion: Int, descontado: Descontado)? {
        guard let primero = creados.min(), let ultimo = creados.max(), ultimo.timeIntervalSince(primero) < 1 else { return nil }
        let candidatas = listas.enumerated().compactMap { i, lista in lista.map { (i, $0) } }.filter { $0.1.version != 0 }
        guard let (posicion, elegida) = candidatas.max(by: {
            ($0.1.edicion, $0.1.version, $0.1.desempate) < ($1.1.edicion, $1.1.version, $1.1.desempate)
        }) else { return nil }
        var lista = elegida
        for otra in listas { lista.devueltas.formUnion(otra?.devueltas ?? []) }
        return (posicion, lista)
    }

    /// Lo que queda del saldo inicial al descontarle `centavos`.
    static func alDescontar(saldoInicial: Double, centavos descuento: Int64) -> Double {
        dinero(centavos(saldoInicial) + descuento)
    }

    // MARK: - El monto y la cuota

    /// La cuota de cada mes, sin intereses (la última absorbe el residuo, como en cualquier compra en cuotas).
    static func cuota(monto: Double, cuotas: Int) -> Double {
        CuotasCalculo.plan(monto: monto, tea: 0, cuotas: cuotas)?.cuota ?? 0
    }

    /// Al cambiar la cuota a mano, el monto pasa a ser la cuota por las cuotas que quedan.
    static func monto(cuota: Double, cuotas: Int) -> Double {
        guard cuota.isFinite, cuota > 0, cuotas > 0 else { return 0 }
        return dinero(CuotasCalculo.cents(cuota) * Int64(cuotas))
    }

    // MARK: - La próxima cuota

    /// Las fechas que se ofrecen para la próxima cuota: el pago abierto de la tarjeta (el primero que aún no pasa, hoy
    /// incluido) y los siguientes, uno por mes. Vacío si la tarjeta no tiene día de pago: entonces se elige la fecha a
    /// mano. Con día de corte, el pago abierto es el del último corte si aún no llegó: en el banco esa cuota ya está
    /// facturada, y en Yala va en lo que se paga en ese corte, también si la tarjeta se creó después del corte con ese
    /// pago abierto (`CreditCardStatementLogic.Entry.isInStatement`).
    static func proximasCuotas(statementDay: Int?, paymentDay: Int?, hoy: Date, calendar: Calendar,
                               cuantas: Int = 12) -> [Date] {
        guard let primera = proximaCuota(statementDay: statementDay, paymentDay: paymentDay, hoy: hoy,
                                         calendar: calendar)
        else { return [] }
        return (1...max(1, cuantas)).map { CuotasCalculo.fecha(cuota: $0, primera: primera, calendar: calendar) }
    }

    /// La próxima cuota por defecto (ver `proximasCuotas`), o `nil` sin día de pago.
    static func proximaCuota(statementDay: Int?, paymentDay: Int?, hoy: Date, calendar: Calendar) -> Date? {
        guard let paymentDay = CreditCardStatementLogic.validDay(paymentDay) else { return nil }
        let today = calendar.startOfDay(for: hoy)
        if let statementDay = CreditCardStatementLogic.validDay(statementDay),
           let cycle = CreditCardStatementLogic.cycle(statementDay: statementDay, paymentDay: paymentDay, now: hoy,
                                                      calendar: calendar) {
            // Con el día de pago igual al de corte, el pago del ciclo anterior cae HOY (el día del corte nuevo).
            let candidatos = [
                CreditCardStatementLogic.previousCycle(before: cycle, statementDay: statementDay, paymentDay: paymentDay,
                                                       calendar: calendar)?.paymentDate,
                cycle.paymentDate,
                CreditCardStatementLogic.nextCycle(after: cycle, statementDay: statementDay, paymentDay: paymentDay,
                                                   calendar: calendar)?.paymentDate,
            ].compactMap { $0 }
            if let primera = candidatos.filter({ $0 >= today }).min() { return primera }
        }
        let day = calendar.component(.day, from: today)
        let parts = calendar.dateComponents([.year, .month], from: today)
        guard let monthStart = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: 1)),
              let month = calendar.date(byAdding: .month, value: paymentDay >= day ? 0 : 1, to: monthStart),
              let date = calendar.date(bySetting: .day, value: paymentDay, of: month)
        else { return nil }
        return calendar.startOfDay(for: date)
    }

    /// La fecha de la última cuota.
    static func ultimaCuota(proxima: Date, cuotas: Int, calendar: Calendar) -> Date {
        CuotasCalculo.fecha(cuota: max(1, cuotas), primera: proxima, calendar: calendar)
    }

    // MARK: - Céntimos

    private static func centavos(_ value: Double) -> Int64 {
        guard value.isFinite else { return 0 }
        return CuotasCalculo.cents(value)
    }

    private static func dinero(_ cents: Int64) -> Double { Double(cents) / 100 }
}
