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
//  En una tarjeta de crédito (card YAL-565) hay además compras en cuotas: Yala guarda la compra UNA vez, entera, el día de
//  la compra; el banco lista cada mes «CUOTA 02/06». Con alguna compra en cuotas en juego, las filas con esa marca
//  (`ConciliadorTarjeta.marcaDeCuota`) esperan a la pasada 1 y se cruzan con las compras cuyo plan da ese monto en esa
//  cuota: la de una compra de antes del período es una «cuota ya registrada» (desmarcada, fuera del saldo del banco y de
//  «faltan»); la de una compra del período es su pareja «en cuotas». El saldo se compara en el modelo de Yala: una compra
//  en cuotas cuenta entera en su fecha en los dos lados. Sin compras en cuotas, todo es exactamente como antes.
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
        /// Una compra en cuotas de una tarjeta (Cuotas 2.4): el banco la cobra por partes.
        let cuotas: CompraEnCuotasLogic.Terminos?

        init(id: String, fecha: Date, monto: Double, nombre: String, esAjuste: Bool = false,
             cuotas: CompraEnCuotasLogic.Terminos? = nil) {
            self.id = id
            self.fecha = fecha
            self.monto = monto
            self.nombre = nombre
            self.esAjuste = esAjuste
            self.cuotas = cuotas
        }
    }

    // MARK: - Salida

    struct Pareja: Equatable {
        let banco: FilaBanco
        let yala: RegistroYala
        /// El mismo pago con otro nombre: Yala puede aprender el alias.
        let otroNombre: Bool
        /// Una compra en cuotas de Yala con su cuota del banco: el monto no es el mismo y no hay nada que corregir.
        var enCuotas = false
    }

    /// Una cuota del banco de una compra en cuotas que Yala ya tiene entera: registrarla la contaría dos veces.
    struct CuotaRegistrada: Equatable {
        let banco: FilaBanco
        /// La compra a la que pertenece.
        let compra: RegistroYala
        /// Qué cuota es (1…n), si se supo.
        let numero: Int?
        /// De cuántas.
        let de: Int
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
        /// Cuotas del banco de compras en cuotas que Yala ya tiene: desmarcadas, no suman al saldo del banco ni faltan.
        var cuotasRegistradas: [CuotaRegistrada] = []
        /// Compras en cuotas de Yala en el período sin ninguna fila del banco (su primera cuota llega después): no son
        /// «solo en Yala» y cuentan enteras en los dos saldos.
        var comprasEnCuotasSinFila: [RegistroYala] = []
        /// El saldo de Yala al empezar el mes (lo de antes del mes).
        var saldoInicial: Double = 0
        /// Lo que el banco dice al final del mes: el inicial más todo lo del banco en el mes.
        var saldoBanco: Double = 0
        /// Lo que Yala dice al final del mes: el inicial más todo lo de Yala en el mes.
        var saldoYala: Double = 0

        /// Cuántos movimientos del banco se compararon.
        var comparados: Int { coinciden.count + montoDistinto.count + faltan.count + cuotasRegistradas.count }

        /// Nada falta, nada tiene otro monto, nada está solo en Yala y los saldos son el mismo.
        var cuadraSinCambios: Bool {
            faltan.isEmpty && montoDistinto.isEmpty && soloEnYala.isEmpty
                && ConciliadorMotor.cuadra(saldoYala, saldoBanco)
        }
    }

    // MARK: - Conciliar

    /// Compara el banco con Yala dentro del mes. `mes` cierra a las 23:59:59 del último día (`ConciliadorLogica.mes`), o
    /// en una tarjeta a las 23:59:59 del día de corte (`ConciliadorTarjeta.periodo`).
    /// `monedaCuenta` deja fuera lo que el documento escribe en otra moneda; una fila sin moneda se toma como de la cuenta.
    /// `cuotasAnteriores` son las compras en cuotas de la cuenta de antes del período; `pagoDelPeriodo`, la fecha de pago
    /// del ciclo, dice qué cuota toca cuando el banco no escribe el número.
    static func conciliar(
        banco: [FilaBanco],
        yala: [RegistroYala],
        mes: DateInterval,
        monedaCuenta: String,
        saldoInicial: Double,
        cuotasAnteriores: [RegistroYala] = [],
        pagoDelPeriodo: Date? = nil,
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

        // Con alguna compra en cuotas en juego, las filas con «CUOTA» esperan a la pasada de cuotas. Sin ninguna, nada
        // cambia: una cuenta normal da exactamente lo de siempre.
        let comprasDelPeriodo = emparejables.filter { $0.cuotas != nil }
        let anteriores = cuotasAnteriores.filter { $0.cuotas != nil && !mes.contains($0.fecha) }
        let hayCuotas = !comprasDelPeriodo.isEmpty || !anteriores.isEmpty
        var marcas: [Int: ConciliadorTarjeta.MarcaDeCuota] = [:]
        if hayCuotas {
            for fila in delBanco {
                if let marca = ConciliadorTarjeta.marcaDeCuota(fila) { marcas[fila.id] = marca }
            }
        }

        var bancoUsado = Set<Int>()
        var yalaUsado = Set<String>()
        // Las parejas en cuotas: en el saldo del banco cuentan por lo que Yala tiene (la compra entera).
        var enCuotas: [Int: Double] = [:]

        // Pasada 1: mismo monto, fecha cercana.
        struct Candidata { let b: FilaBanco; let y: RegistroYala; let dias: Int; let nombre: Bool }
        func mismoMontoYFecha(_ filas: [FilaBanco]) {
            var candidatas: [Candidata] = []
            for b in filas where !bancoUsado.contains(b.id) {
                for y in emparejables where !yalaUsado.contains(y.id) && mismoMonto(b.monto, y.monto) {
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
        }
        mismoMontoYFecha(delBanco.filter { marcas[$0.id] == nil })

        if hayCuotas {
            // Pasada de cuotas: cada fila con «CUOTA», con la compra cuyo plan da ese monto en esa cuota. Una compra del
            // período sin pareja todavía es su pareja «en cuotas»; una de antes (o una del período que el banco ya
            // listó entera en la pasada 1) es una cuota ya registrada.
            var compraUsada = Set<String>()
            let candidatas = comprasDelPeriodo + anteriores
            let conMarca = delBanco.filter { marcas[$0.id] != nil }
                .sorted { $0.fecha != $1.fecha ? $0.fecha < $1.fecha : $0.id < $1.id }
            for b in conMarca {
                guard let marca = marcas[b.id] else { continue }
                let opciones = candidatas.compactMap { compra -> (RegistroYala, Int?)? in
                    guard !compraUsada.contains(compra.id) else { return nil }
                    return numeroDeCuota(b, de: compra, marca: marca, pago: pagoDelPeriodo, calendar: calendar)
                        .map { (compra, $0) }
                }
                guard let (compra, numero) = elegir(opciones, para: b), let terminos = compra.cuotas else { continue }
                compraUsada.insert(compra.id)
                bancoUsado.insert(b.id)
                if comprasDelPeriodo.contains(where: { $0.id == compra.id }) && !yalaUsado.contains(compra.id) {
                    yalaUsado.insert(compra.id)
                    enCuotas[b.id] = compra.monto
                    resultado.coinciden.append(Pareja(banco: b, yala: compra, otroNombre: !nombresCasan(compra.nombre, b),
                                                      enCuotas: true))
                } else {
                    resultado.cuotasRegistradas.append(
                        CuotaRegistrada(banco: b, compra: compra, numero: numero, de: terminos.cuotas))
                }
            }

            // Una compra del período cuya cuota el banco lista sin la palabra: nombre parecido y el monto de una de sus
            // cuotas. Sin esto saldría como «monto distinto» contra su primera cuota.
            for b in delBanco where !bancoUsado.contains(b.id) && marcas[b.id] == nil && b.monto < 0 {
                let opcion = comprasDelPeriodo.first { compra in
                    guard !yalaUsado.contains(compra.id), let plan = compra.cuotas?.plan,
                          nombresCasan(compra.nombre, b) else { return false }
                    return plan.filas.contains { mismoMonto(-b.monto, $0.cuota) }
                }
                guard let compra = opcion else { continue }
                bancoUsado.insert(b.id)
                yalaUsado.insert(compra.id)
                enCuotas[b.id] = compra.monto
                resultado.coinciden.append(Pareja(banco: b, yala: compra, otroNombre: false, enCuotas: true))
            }

            // Las filas con «CUOTA» que no son de ninguna compra en cuotas se comparan como cualquier otra.
            mismoMontoYFecha(delBanco.filter { marcas[$0.id] != nil })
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
        let sobran = emparejables.filter { !yalaUsado.contains($0.id) }.sorted { $0.fecha < $1.fecha }
        resultado.soloEnYala = sobran.filter { $0.cuotas == nil }
        resultado.comprasEnCuotasSinFila = sobran.filter { $0.cuotas != nil }
        resultado.coinciden.sort { porFecha($0.banco, $1.banco) }
        resultado.montoDistinto.sort { porFecha($0.banco, $1.banco) }
        resultado.cuotasRegistradas.sort { porFecha($0.banco, $1.banco) }

        // Los saldos, en el modelo de Yala: la cuota de una compra ya registrada no suma al banco; la pareja en cuotas
        // suma lo que Yala tiene; la compra en cuotas sin fila cuenta en los dos lados.
        let cuotasFuera = Set(resultado.cuotasRegistradas.map(\.banco.id))
        let delBancoEnYala = delBanco.filter { !cuotasFuera.contains($0.id) }.map { enCuotas[$0.id] ?? $0.monto }
        resultado.saldoBanco = saldoInicial + delBancoEnYala.reduce(0, +)
            + resultado.comprasEnCuotasSinFila.map(\.monto).reduce(0, +)
        resultado.saldoYala = saldoInicial + deYala.map(\.monto).reduce(0, +)
        return resultado
    }

    /// Qué cuota de `compra` es la fila `b`, o `nil` si no lo es: un cargo, del número de cuotas que dice el banco, con el
    /// monto de esa cuota en el plan de Yala (tolerancia del motor). El número es el del texto; sin él, el que toca en el
    /// pago del ciclo; sin pago, cualquiera cuyo monto case (devuelve `.some(nil)`).
    static func numeroDeCuota(_ b: FilaBanco, de compra: RegistroYala, marca: ConciliadorTarjeta.MarcaDeCuota,
                              pago: Date?, calendar: Calendar) -> Int?? {
        guard b.monto < 0, let terminos = compra.cuotas, let plan = terminos.plan else { return nil }
        if let de = marca.de, de != terminos.cuotas { return nil }
        let numero = marca.numero
            ?? pago.flatMap { CompraEnCuotasLogic.numeroDeCuota(terminos, enPagoDe: $0, calendar: calendar) }
        if let numero {
            guard plan.filas.indices.contains(numero - 1), mismoMonto(-b.monto, plan.filas[numero - 1].cuota)
            else { return nil }
            return .some(numero)
        }
        return plan.filas.contains { mismoMonto(-b.monto, $0.cuota) } ? .some(nil) : nil
    }

    /// Entre las compras que podrían ser de la fila: la de nombre parecido (la primera por id si hay varias) o la única
    /// candidata. Con varias y ninguna de nombre parecido no se adivina.
    private static func elegir(_ opciones: [(RegistroYala, Int?)], para b: FilaBanco) -> (RegistroYala, Int?)? {
        let ordenadas = opciones.sorted { $0.0.id < $1.0.id }
        if let conNombre = ordenadas.first(where: { nombresCasan($0.0.nombre, b) }) { return conNombre }
        return ordenadas.count == 1 ? ordenadas.first : nil
    }

    // MARK: - Saldo después de decidir

    /// El saldo con el que Yala terminaría el mes según lo que la persona marcó: suma lo que falta y registra, cambia los
    /// montos que corrige y quita lo que mueve a otra cuenta.
    /// `cuotasMarcadas` son las cuotas ya registradas que la persona marca igual (salen desmarcadas): suman como una falta.
    static func saldoFinal(
        _ resultado: Resultado,
        faltasMarcadas: Set<Int>,
        montosCorregidos: Set<Int>,
        soloMovidos: Set<String>,
        cuotasMarcadas: Set<Int> = []
    ) -> Double {
        let faltas = resultado.faltan.filter { faltasMarcadas.contains($0.id) }.map(\.monto).reduce(0, +)
            + resultado.cuotasRegistradas.filter { cuotasMarcadas.contains($0.banco.id) }.map(\.banco.monto).reduce(0, +)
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
