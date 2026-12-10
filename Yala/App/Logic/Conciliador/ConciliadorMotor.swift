//
//  ConciliadorMotor.swift
//  Yala
//
//  El conciliador de 2.4 (ticket `2026-12-07-maquetas-conciliador-2-4`, resultado A1 elegido por Jürgen el 9-dic-2026):
//  compara los movimientos de un estado de cuenta con los registros de esa cuenta en ese mes y dice qué coincide, qué
//  falta en Yala, qué tiene otro monto y qué está solo en Yala. Lógica pura, sin SwiftData: lo prueba
//  `YalaTests/Conciliador/ConciliadorMotorTests`.
//
//  Cómo empareja:
//  1. Mismo monto (±0,01, la tolerancia de `InboxDuplicateCheck`) y fecha cercana: Yala hasta 2 días antes que el banco o
//     1 después (el banco asienta tarde). Cada registro se usa una vez; gana el más cercano en días y, a igual distancia,
//     el que se llama igual. Si los nombres no se parecen, la pareja es «otro nombre» (el banco usa la razón social).
//  2. Entre lo que queda: mismo signo, fecha cercana, nombre parecido y monto distinto ⇒ «monto distinto».
//  3. Lo que queda del banco falta en Yala; lo que queda de Yala está solo en Yala.
//  Los ajustes de saldo de Yala no se emparejan (el banco no los tiene), pero sí cuentan en el saldo.
//

import Foundation

enum ConciliadorMotor {

    /// La tolerancia de monto: la misma que la Bandeja usa para decir «ya lo tienes» (`InboxDuplicateCheck`).
    static let toleranciaMonto = 0.01
    /// Por debajo de medio céntimo, dos saldos son el mismo.
    static let toleranciaSaldo = 0.005
    /// Días que Yala puede ir por delante del banco (el banco asienta la compra uno o dos días después).
    static let diasYalaAntes = 2
    /// Días que Yala puede ir por detrás del banco.
    static let diasYalaDespues = 1

    // MARK: - Entradas

    /// Un movimiento del estado de cuenta.
    struct FilaBanco: Equatable, Identifiable {
        let id: Int
        let fecha: Date
        /// Firmado: negativo es un cargo, positivo un abono.
        let monto: Double
        /// El nombre que sugiere la lectura («Rappi Prime»).
        let nombre: String
        /// Lo que escribe el banco («RAPPI*RAPPIPRIME»).
        let crudo: String
        /// La moneda que leyó; `nil` si el documento no la dice.
        let moneda: String?
    }

    /// Un registro de Yala en esa cuenta.
    struct RegistroYala: Equatable, Identifiable {
        let id: String
        let fecha: Date
        let monto: Double
        let nombre: String
        /// Un ajuste de saldo o un saldo inicial: cuenta en el saldo, no se empareja.
        let esAjuste: Bool

        init(id: String, fecha: Date, monto: Double, nombre: String, esAjuste: Bool = false) {
            self.id = id
            self.fecha = fecha
            self.monto = monto
            self.nombre = nombre
            self.esAjuste = esAjuste
        }
    }

    // MARK: - Salida

    struct Pareja: Equatable {
        let banco: FilaBanco
        let yala: RegistroYala
        /// El mismo pago con otro nombre: Yala puede aprender el alias.
        let otroNombre: Bool
    }

    struct MontoDistinto: Equatable {
        let banco: FilaBanco
        let yala: RegistroYala
        /// Lo que cambia el saldo de Yala si se usa el monto del banco.
        var diferencia: Double { banco.monto - yala.monto }
    }

    struct Resultado: Equatable {
        var coinciden: [Pareja] = []
        var montoDistinto: [MontoDistinto] = []
        var faltan: [FilaBanco] = []
        var soloEnYala: [RegistroYala] = []
        /// Movimientos en otra moneda que la de la cuenta: no se comparan.
        var otraMoneda: [FilaBanco] = []
        /// Movimientos fechados fuera del mes: no se comparan.
        var fueraDelMes: [FilaBanco] = []
        /// El saldo de Yala al empezar el mes (lo de antes del mes).
        var saldoInicial: Double = 0
        /// Lo que el banco dice al final del mes: el inicial más todo lo del banco en el mes.
        var saldoBanco: Double = 0
        /// Lo que Yala dice al final del mes: el inicial más todo lo de Yala en el mes.
        var saldoYala: Double = 0

        /// Cuántos movimientos del banco se compararon.
        var comparados: Int { coinciden.count + montoDistinto.count + faltan.count }

        /// Nada falta, nada tiene otro monto, nada está solo en Yala y los saldos son el mismo.
        var cuadraSinCambios: Bool {
            faltan.isEmpty && montoDistinto.isEmpty && soloEnYala.isEmpty
                && ConciliadorMotor.cuadra(saldoYala, saldoBanco)
        }
    }

    // MARK: - Conciliar

    /// Compara el banco con Yala dentro del mes. `mes` cierra a las 23:59:59 del último día (`ConciliadorLogica.mes`).
    /// `monedaCuenta` deja fuera lo que el documento escribe en otra moneda; una fila sin moneda se toma como de la cuenta.
    static func conciliar(
        banco: [FilaBanco],
        yala: [RegistroYala],
        mes: DateInterval,
        monedaCuenta: String,
        saldoInicial: Double,
        calendar: Calendar = .current
    ) -> Resultado {
        var resultado = Resultado(saldoInicial: saldoInicial)

        var delBanco: [FilaBanco] = []
        for fila in banco {
            if let moneda = fila.moneda?.trimmingCharacters(in: .whitespaces), !moneda.isEmpty,
               moneda.uppercased() != monedaCuenta.uppercased() {
                resultado.otraMoneda.append(fila)
            } else if !mes.contains(fila.fecha) {
                resultado.fueraDelMes.append(fila)
            } else {
                delBanco.append(fila)
            }
        }
        let deYala = yala.filter { mes.contains($0.fecha) }
        let emparejables = deYala.filter { !$0.esAjuste }

        resultado.saldoBanco = saldoInicial + delBanco.map(\.monto).reduce(0, +)
        resultado.saldoYala = saldoInicial + deYala.map(\.monto).reduce(0, +)

        var bancoUsado = Set<Int>()
        var yalaUsado = Set<String>()

        // Pasada 1: mismo monto, fecha cercana.
        struct Candidata { let b: FilaBanco; let y: RegistroYala; let dias: Int; let nombre: Bool }
        var candidatas: [Candidata] = []
        for b in delBanco {
            for y in emparejables where mismoMonto(b.monto, y.monto) {
                guard let dias = distanciaEnDias(banco: b.fecha, yala: y.fecha, calendar: calendar) else { continue }
                candidatas.append(Candidata(b: b, y: y, dias: abs(dias), nombre: nombresCasan(y.nombre, b)))
            }
        }
        candidatas.sort { x, y in
            if x.dias != y.dias { return x.dias < y.dias }
            if x.nombre != y.nombre { return x.nombre }
            if x.b.id != y.b.id { return x.b.id < y.b.id }
            return x.y.id < y.y.id
        }
        for c in candidatas where !bancoUsado.contains(c.b.id) && !yalaUsado.contains(c.y.id) {
            bancoUsado.insert(c.b.id)
            yalaUsado.insert(c.y.id)
            resultado.coinciden.append(Pareja(banco: c.b, yala: c.y, otroNombre: !c.nombre))
        }

        // Pasada 2: mismo signo, fecha cercana, nombre parecido, otro monto.
        struct Distinta { let b: FilaBanco; let y: RegistroYala; let dias: Int; let delta: Double }
        var distintas: [Distinta] = []
        for b in delBanco where !bancoUsado.contains(b.id) {
            for y in emparejables where !yalaUsado.contains(y.id) {
                guard (b.monto < 0) == (y.monto < 0), !mismoMonto(b.monto, y.monto),
                      nombresCasan(y.nombre, b),
                      let dias = distanciaEnDias(banco: b.fecha, yala: y.fecha, calendar: calendar) else { continue }
                distintas.append(Distinta(b: b, y: y, dias: abs(dias), delta: abs(b.monto - y.monto)))
            }
        }
        distintas.sort { x, y in
            if x.dias != y.dias { return x.dias < y.dias }
            if x.delta != y.delta { return x.delta < y.delta }
            if x.b.id != y.b.id { return x.b.id < y.b.id }
            return x.y.id < y.y.id
        }
        for c in distintas where !bancoUsado.contains(c.b.id) && !yalaUsado.contains(c.y.id) {
            bancoUsado.insert(c.b.id)
            yalaUsado.insert(c.y.id)
            resultado.montoDistinto.append(MontoDistinto(banco: c.b, yala: c.y))
        }

        let porFecha: (FilaBanco, FilaBanco) -> Bool = { $0.fecha != $1.fecha ? $0.fecha < $1.fecha : $0.id < $1.id }
        resultado.faltan = delBanco.filter { !bancoUsado.contains($0.id) }.sorted(by: porFecha)
        resultado.soloEnYala = emparejables.filter { !yalaUsado.contains($0.id) }.sorted { $0.fecha < $1.fecha }
        resultado.coinciden.sort { porFecha($0.banco, $1.banco) }
        resultado.montoDistinto.sort { porFecha($0.banco, $1.banco) }
        return resultado
    }

    // MARK: - Saldo después de decidir

    /// El saldo con el que Yala terminaría el mes según lo que la persona marcó: suma lo que falta y registra, cambia los
    /// montos que corrige y quita lo que mueve a otra cuenta.
    static func saldoFinal(
        _ resultado: Resultado,
        faltasMarcadas: Set<Int>,
        montosCorregidos: Set<Int>,
        soloMovidos: Set<String>
    ) -> Double {
        let faltas = resultado.faltan.filter { faltasMarcadas.contains($0.id) }.map(\.monto).reduce(0, +)
        let corregidos = resultado.montoDistinto.filter { montosCorregidos.contains($0.banco.id) }
            .map(\.diferencia).reduce(0, +)
        let movidos = resultado.soloEnYala.filter { soloMovidos.contains($0.id) }.map(\.monto).reduce(0, +)
        return resultado.saldoYala + faltas + corregidos - movidos
    }

    /// Dos saldos cuadran si difieren en menos de medio céntimo.
    static func cuadra(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < toleranciaSaldo
    }

    // MARK: - Piezas

    static func mismoMonto(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) <= toleranciaMonto + 1e-9
    }

    /// Días de calendario de Yala menos el banco, si están dentro de la ventana; `nil` si no.
    static func distanciaEnDias(banco: Date, yala: Date, calendar: Calendar) -> Int? {
        guard let dias = calendar.dateComponents([.day], from: calendar.startOfDay(for: banco),
                                                 to: calendar.startOfDay(for: yala)).day else { return nil }
        return (-diasYalaAntes...diasYalaDespues).contains(dias) ? dias : nil
    }

    /// Si el nombre de Yala se parece al de la fila del banco (el sugerido o el crudo).
    static func nombresCasan(_ yala: String, _ fila: FilaBanco) -> Bool {
        nombresCasan(yala, fila.nombre) || nombresCasan(yala, fila.crudo)
    }

    /// Iguales, uno dentro del otro, o con una palabra de cuatro letras o más en común; sin tildes ni mayúsculas.
    static func nombresCasan(_ a: String, _ b: String) -> Bool {
        let pa = palabras(a), pb = palabras(b)
        guard !pa.isEmpty, !pb.isEmpty else { return false }
        let ja = pa.joined(), jb = pb.joined()
        if ja == jb { return true }
        if ja.count >= 4, jb.contains(ja) { return true }
        if jb.count >= 4, ja.contains(jb) { return true }
        let largas = Set(pa.filter { $0.count >= 4 })
        return pb.contains { $0.count >= 4 && largas.contains($0) }
    }

    static func palabras(_ texto: String) -> [String] {
        texto.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es"))
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}
