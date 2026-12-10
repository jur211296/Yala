//
//  PrestamosLogic.swift
//  Yala
//
//  Préstamos con personas (2.4, propuesta A1 de Jürgen del 9-dic-2026): «Le presté» y «Me prestó» en la ficha de una
//  persona de Compartido, con abonos y saldo por persona. Pura: recibe los pagos ya leídos y devuelve préstamos, desglose,
//  avisos y líneas del flujo de caja. Sin `ModelContext`.
//
//  QUÉ ES UN PRÉSTAMO. Un pago marcado (`SplitSettlement.isLoan`) entre tú y la persona: «Le presté» es un pago tuyo a
//  ella, «Me prestó» uno suyo a ti. Así el saldo con la persona sale de la cuenta de siempre (te debe lo que le prestaste)
//  y el puente lo deja en «Por cobrar» o «Por pagar», no en gastos ni en ingresos.
//
//  ABONOS. Un pago normal en sentido contrario al préstamo. Se aplica primero a los préstamos de ese sentido, del más
//  viejo al más nuevo, y lo que sobre va al resto de lo compartido («Sin grupo»). Es determinista: todos los dispositivos
//  que vean los mismos pagos reparten igual.
//

import Foundation

nonisolated enum PrestamosLogic {

    // MARK: - Entrada

    /// Un pago confirmado entre tú y la persona, ya leído.
    struct Pago: Equatable, Sendable {
        let id: UUID
        /// `true` si lo pagaste tú a la persona; `false` si te lo pagó ella.
        let deMi: Bool
        let montoCentimos: Int
        let divisa: String
        let fecha: Date
        let esPrestamo: Bool
        let fechaAcordada: Date?
        let recordarme: Bool
        let nota: String?
    }

    /// Hacia dónde va el préstamo.
    enum Sentido: String, Sendable {
        /// Le prestaste: te debe.
        case lePreste
        /// Te prestó: le debes.
        case mePresto
    }

    // MARK: - Préstamos

    struct Prestamo: Equatable, Sendable, Identifiable {
        let id: UUID
        let sentido: Sentido
        let montoCentimos: Int
        let abonadoCentimos: Int
        let divisa: String
        let fecha: Date
        let fechaAcordada: Date?
        let recordarme: Bool
        let nota: String?
        /// Los abonos que le tocaron, en orden: cuánto y cuándo.
        let abonos: [Abono]

        var pendienteCentimos: Int { max(0, montoCentimos - abonadoCentimos) }
        var estaLiquidado: Bool { pendienteCentimos == 0 }
        /// Lo abonado sobre el total, de 0 a 1 (la barra).
        var fraccionAbonada: Double {
            guard montoCentimos > 0 else { return 0 }
            return min(1, Double(abonadoCentimos) / Double(montoCentimos))
        }
        /// Con signo: positivo si te deben, negativo si debes.
        var pendienteConSigno: Int { sentido == .lePreste ? pendienteCentimos : -pendienteCentimos }
    }

    struct Abono: Equatable, Sendable {
        let pagoID: UUID
        let centimos: Int
        let fecha: Date
    }

    /// Los préstamos con lo que cada uno lleva abonado. Ordenados del más viejo al más nuevo.
    static func prestamos(_ pagos: [Pago]) -> [Prestamo] {
        let ordenados = pagos.sorted(by: Self.antes)
        var resultado: [Prestamo] = []
        for sentido in [Sentido.lePreste, .mePresto] {
            // «Le presté» es un pago tuyo; lo abona un pago normal de la persona. «Me prestó», al revés.
            let prestamoEsMio = sentido == .lePreste
            for divisa in Set(ordenados.map(\.divisa)).sorted() {
                let prestamos = ordenados.filter { $0.esPrestamo && $0.deMi == prestamoEsMio && $0.divisa == divisa }
                guard !prestamos.isEmpty else { continue }
                var abonosPendientes = ordenados
                    .filter { !$0.esPrestamo && $0.deMi != prestamoEsMio && $0.divisa == divisa }
                    .map { Abono(pagoID: $0.id, centimos: $0.montoCentimos, fecha: $0.fecha) }
                for prestamo in prestamos {
                    var falta = prestamo.montoCentimos
                    var suyos: [Abono] = []
                    var indice = 0
                    while falta > 0, indice < abonosPendientes.count {
                        let abono = abonosPendientes[indice]
                        // Un abono anterior al préstamo no lo paga: pagaba otra cosa.
                        guard abono.fecha >= prestamo.fecha else { indice += 1; continue }
                        let usa = min(falta, abono.centimos)
                        suyos.append(Abono(pagoID: abono.pagoID, centimos: usa, fecha: abono.fecha))
                        falta -= usa
                        if usa == abono.centimos {
                            abonosPendientes.remove(at: indice)
                        } else {
                            abonosPendientes[indice] = Abono(
                                pagoID: abono.pagoID, centimos: abono.centimos - usa, fecha: abono.fecha)
                            indice += 1
                        }
                    }
                    resultado.append(Prestamo(
                        id: prestamo.id, sentido: sentido, montoCentimos: prestamo.montoCentimos,
                        abonadoCentimos: prestamo.montoCentimos - falta, divisa: divisa, fecha: prestamo.fecha,
                        fechaAcordada: prestamo.fechaAcordada, recordarme: prestamo.recordarme, nota: prestamo.nota,
                        abonos: suyos))
                }
            }
        }
        return resultado.sorted { ($0.fecha, $0.id.uuidString) < ($1.fecha, $1.id.uuidString) }
    }

    /// Orden estable entre dispositivos: fecha y, si empatan, el id.
    private static func antes(_ a: Pago, _ b: Pago) -> Bool {
        if a.fecha != b.fecha { return a.fecha < b.fecha }
        return a.id.uuidString < b.id.uuidString
    }

    // MARK: - Desglose del saldo

    /// Una línea del desglose: un préstamo abierto o el resto de lo compartido.
    struct LineaDesglose: Equatable, Sendable, Identifiable {
        enum Tipo: Equatable, Sendable {
            case prestamo(Prestamo)
            /// Lo que no es préstamo: gastos sin grupo y pagos que no abonaron un préstamo.
            case resto
        }
        let tipo: Tipo
        /// Con signo: positivo si te deben.
        let centimos: Int
        let divisa: String

        var id: String {
            switch tipo {
            case .prestamo(let prestamo): return prestamo.id.uuidString
            case .resto: return "resto-\(divisa)"
            }
        }
    }

    /// El saldo de una divisa con la persona, partido en préstamos abiertos y el resto. `netoCentimos` es el saldo total
    /// con signo (positivo si te deben), el mismo que enseña la cabecera. Las líneas suman exactamente el neto.
    static func desglose(netoCentimos: Int, divisa: String, prestamos: [Prestamo]) -> [LineaDesglose] {
        let abiertos = prestamos.filter { $0.divisa == divisa && !$0.estaLiquidado }
        guard !abiertos.isEmpty else { return [] }
        var lineas = abiertos.map { LineaDesglose(tipo: .prestamo($0), centimos: $0.pendienteConSigno, divisa: divisa) }
        let resto = netoCentimos - abiertos.reduce(0) { $0 + $1.pendienteConSigno }
        if resto != 0 { lineas.append(LineaDesglose(tipo: .resto, centimos: resto, divisa: divisa)) }
        return lineas
    }

    /// La persona tiene algún préstamo abierto: su tarjeta lleva la marca «Préstamo».
    static func tienePrestamoAbierto(_ prestamos: [Prestamo]) -> Bool {
        prestamos.contains { !$0.estaLiquidado }
    }

    // MARK: - Recordatorio

    /// La hora del aviso: las 9:00 del día acordado.
    static let horaDelAviso = 9

    /// Cuándo suena el aviso de un préstamo, o `nil` si no lleva. Solo a quien prestó, con fecha, con el recordatorio
    /// encendido y algo pendiente.
    static func momentoDelAviso(_ prestamo: Prestamo, calendar: Calendar = .current) -> Date? {
        guard prestamo.sentido == .lePreste, prestamo.recordarme, !prestamo.estaLiquidado,
              let fecha = prestamo.fechaAcordada else { return nil }
        return calendar.date(bySettingHour: horaDelAviso, minute: 0, second: 0, of: calendar.startOfDay(for: fecha))
    }

    /// El aviso ya tocó: es el momento o después. Antes de las 9:00 del día acordado, no.
    static func avisoVencido(_ prestamo: Prestamo, ahora: Date, calendar: Calendar = .current) -> Bool {
        guard let momento = momentoDelAviso(prestamo, calendar: calendar) else { return false }
        return ahora >= momento
    }

    // MARK: - Flujo de caja

    /// Lo que un préstamo abierto mueve en el flujo de caja: «Diego te devuelve» (+) o «A mamá» (−).
    struct LineaFlujo: Equatable, Sendable, Identifiable {
        let id: UUID
        let persona: String
        let sentido: Sentido
        /// Con signo: positivo si entra.
        let centimos: Int
        let divisa: String
        /// La fecha acordada; sin ella, el último instante del mes en curso, en gris y fuera del «te queda».
        let fecha: Date
        let sinFecha: Bool
    }

    /// Las líneas del flujo de caja de los préstamos abiertos con una persona. Un préstamo saldado no sale.
    static func lineasFlujo(persona: String, prestamos: [Prestamo], ahora: Date,
                            calendar: Calendar = .current) -> [LineaFlujo] {
        prestamos.filter { !$0.estaLiquidado }.map { prestamo in
            let fecha = prestamo.fechaAcordada ?? finDelMes(ahora, calendar: calendar)
            return LineaFlujo(
                id: prestamo.id, persona: persona, sentido: prestamo.sentido, centimos: prestamo.pendienteConSigno,
                divisa: prestamo.divisa, fecha: fecha, sinFecha: prestamo.fechaAcordada == nil)
        }
    }

    /// El mes de una fecha como intervalo cerrado que acaba a las 23:59:59 de su último día: el instante 00:00 del día 1
    /// es solo de su mes, nunca también del anterior (regla de `DateInterval` del CLAUDE.md).
    static func intervaloDelMes(_ fecha: Date, calendar: Calendar = .current) -> DateInterval {
        let inicio = calendar.dateInterval(of: .month, for: fecha)?.start ?? calendar.startOfDay(for: fecha)
        return DateInterval(start: inicio, end: finDelMes(fecha, calendar: calendar))
    }

    static func finDelMes(_ fecha: Date, calendar: Calendar = .current) -> Date {
        guard let mes = calendar.dateInterval(of: .month, for: fecha),
              let fin = calendar.date(byAdding: .second, value: -1, to: mes.end) else { return fecha }
        return fin
    }

    /// Las líneas que caen en el mes de `mes`, sin contar dos veces el borde.
    static func lineasDelMes(_ lineas: [LineaFlujo], mes: Date, calendar: Calendar = .current) -> [LineaFlujo] {
        let intervalo = intervaloDelMes(mes, calendar: calendar)
        return lineas.filter { intervalo.contains($0.fecha) }.sorted { ($0.sinFecha ? 1 : 0, $0.fecha) < ($1.sinFecha ? 1 : 0, $1.fecha) }
    }

    /// Lo que suma al «te queda» del mes: solo lo que tiene fecha. Lo de sin fecha se muestra en gris y no cuenta.
    static func sumaQueCuenta(_ lineas: [LineaFlujo], divisa: String) -> Int {
        lineas.filter { !$0.sinFecha && $0.divisa == divisa }.reduce(0) { $0 + $1.centimos }
    }

    // MARK: - Céntimos

    static func centimos(_ monto: Double) -> Int { Int((monto * 100).rounded()) }
    static func monto(_ centimos: Int) -> Double { Double(centimos) / 100 }
}
