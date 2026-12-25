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
//  Entre la 1 y la 2, la liquidación (YAL-712, 22-dic-2026): el banco asienta el lunes lo del viernes. Mismo monto, nombre
//  parecido, 3 a 5 días después y un fin de semana en medio (como mucho 2 días hábiles) coincide solo si no hay otra
//  pareja posible para ninguno de los dos. Lo que se parece sin ser obvio no se decide aquí: sale en `posibles`, la
//  pregunta «¿Son el mismo gasto?», y no cuenta como falta ni como «solo en Yala» hasta que la persona contesta
//  (`responder`). La IA añade más pares sobre lo que sobra (`ConciliadorIA`, `proponiendo`).
//  Los ajustes de saldo de Yala no se emparejan (el banco no los tiene), pero sí cuentan en el saldo.
//
//  En una tarjeta de crédito (card YAL-565) hay además compras en cuotas: Yala guarda la compra UNA vez, entera, el día de
//  la compra; el banco lista cada mes «CUOTA 02/06». Con alguna compra en cuotas en juego, las filas con esa marca
//  (`ConciliadorTarjeta.marcaDeCuota`) esperan a la pasada 1 y se cruzan con las compras cuyo plan da ese monto en esa
//  cuota: la de una compra de antes del período es una «cuota ya registrada» (desmarcada, fuera del saldo del banco y de
//  «faltan»); la de una compra del período es su pareja «en cuotas». El saldo se compara en el modelo de Yala: una compra
//  en cuotas cuenta entera en su fecha en los dos lados. Sin compras en cuotas, todo es exactamente como antes.
//
//  Con interés (YAL-715) el banco cobra capital + interés y Yala apunta el interés aparte, el día del corte
//  (`InteresCuotasService`): la cuota se reconoce por su total, por su capital o, con el mismo «k/n» y nombre parecido, por
//  una tasa creíble; y su interés en Yala va con ella, no a «solo en Yala». Lo mismo vale para las filas de la tabla de
//  cuotas del banco (`ConciliadorTarjeta.CuotaDelBanco`), que además se reconocen por el monto original. Una cuota sin
//  compra en Yala sigue en `faltan` y lleva su compra completa en `propuestas`. Si Yala tiene la compra como un solo gasto,
//  sin cuotas, no falta: va en `convertibles`, para pasar ESE gasto a cuotas en vez de crear otro.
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
    /// Lo más que tarda el banco en asentar una compra con un fin de semana o un feriado en medio.
    static let diasLiquidacion = 5
    /// Con más días hábiles que estos entre la compra y el banco, el fin de semana ya no lo explica: se pregunta.
    static let diasHabilesLiquidacion = 2
    /// Cuánto puede variar el monto (propina, ajuste de delivery, tipo de cambio) para preguntar si es el mismo gasto.
    static let variacionMaxima = 0.25
    /// La TEA más alta con la que una cuota más cara que la de Yala se explica por el interés.
    static let teaCreible = 1.5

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
        /// La subcategoría que la persona ya enlazó con este texto del banco («Sí, es el mismo» de otro mes).
        var subcategoriaAprendida: UUID?
        /// Lo que dice la tabla de compras en cuotas del banco, si la fila viene de ahí. Su `fecha` no es la del cobro.
        var cuota: ConciliadorTarjeta.CuotaDelBanco?

        func conMonto(_ monto: Double) -> FilaBanco {
            FilaBanco(id: id, fecha: fecha, monto: monto, nombre: nombre, crudo: crudo, moneda: moneda,
                      subcategoriaAprendida: subcategoriaAprendida, cuota: cuota)
        }
    }

    /// De qué compra y de qué cuota es un gasto de interés que apuntó Yala.
    struct InteresDeCuota: Equatable {
        /// El id del registro de la compra.
        let compra: String
        let numero: Int
    }

    /// Lo que hace falta saber de antes del período para las cuotas. Vacío, no se propone nada.
    struct ContextoDeCuotas: Equatable {
        /// Los gastos de antes del período que no son compras en cuotas.
        var historial: [RegistroYala] = []
        /// El primer día con registros de la cuenta.
        var cuentaDesde: Date?
        /// El último saldo inicial o ajuste de saldo hasta el final del período: puede incluir lo comprado antes.
        var ultimoAjuste: Date?
        var propone = false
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
        var subcategoria: UUID?
        /// El interés de una cuota que apuntó Yala.
        var interesDe: InteresDeCuota?
        /// Un gasto de grupo o una transferencia no se pasan a cuotas (la regla de la ficha del registro).
        var admiteCuotas = true
        /// Un registro de antes del período que el banco aún no había asentado cuando se cerró con «Ajustar»: el id del ajuste
        /// que lo compensó.
        var ajusteQueLoCompensa: String?

        init(id: String, fecha: Date, monto: Double, nombre: String, esAjuste: Bool = false,
             cuotas: CompraEnCuotasLogic.Terminos? = nil, subcategoria: UUID? = nil, interesDe: InteresDeCuota? = nil) {
            self.interesDe = interesDe
            self.id = id
            self.fecha = fecha
            self.monto = monto
            self.nombre = nombre
            self.esAjuste = esAjuste
            self.cuotas = cuotas
            self.subcategoria = subcategoria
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
        /// La persona dijo «Sí, es el mismo» con otro monto: al guardar, el registro toma el del banco.
        var tomaMontoDelBanco = false
        /// La persona dijo «Sí, es el mismo» de un registro que el ajuste del período anterior ya había compensado: al guardar,
        /// esa parte del ajuste se deshace.
        var deshaceAjuste = false
    }

    /// Un cobro del banco y un registro de Yala que pueden ser el mismo gasto: se pregunta antes de darlo por nuevo.
    struct ParPosible: Equatable, Identifiable {
        let banco: FilaBanco
        let yala: RegistroYala
        let motivo: Motivo
        /// El registro es de los últimos días del período anterior: ya cuenta en el saldo inicial.
        var previo = false
        /// Con un «Sí», el ajuste del período anterior deja de compensar este registro.
        var deshaceAjuste: Bool { previo && yala.ajusteQueLoCompensa != nil }
        var pregunta: Pregunta { Pregunta(banco: banco.id, yala: yala.id) }
        var id: Pregunta { pregunta }
    }

    /// Qué se preguntó: un «No» vale para ese registro, no para todos los que encajan con el cobro.
    nonisolated struct Pregunta: Hashable, Sendable {
        let banco: Int
        let yala: String
    }

    /// Por qué se pregunta. Lo calcula la app con las dos filas, no la IA: así sale en los 16 idiomas y no puede inventar.
    struct Motivo: Equatable {
        /// Días de calendario que el banco va por detrás de Yala (negativo si va por delante).
        let dias: Int
        let otroNombre: Bool
        /// El banco escribe a quien procesa el cobro (`RAPPI*`, `NIUBIZ*`), no al comercio.
        let intermediario: Bool
        /// Lo que el banco cobró de más respecto a Yala (negativo si cobró menos); 0 si es el mismo monto.
        let deMas: Double
        /// La IA ve la diferencia como tipo de cambio, no como propina o ajuste.
        var porTipoDeCambio = false
    }

    /// Un par que propone la IA: el id de la fila del banco y el del registro.
    struct Propuesta: Equatable {
        let banco: Int
        let yala: String
        var porTipoDeCambio = false
    }

    enum Respuesta: Equatable { case esElMismo, aparte }

    /// Una cuota del banco de una compra en cuotas que Yala ya tiene entera: registrarla la contaría dos veces.
    struct CuotaRegistrada: Equatable {
        let banco: FilaBanco
        /// La compra a la que pertenece.
        let compra: RegistroYala
        /// Qué cuota es (1…n), si se supo.
        let numero: Int?
        /// De cuántas.
        let de: Int
        /// El interés de esa cuota en Yala: va dentro de lo que cobró el banco.
        var interes: RegistroYala?
    }

    /// Una compra que Yala tiene como un solo gasto y el banco cobra en cuotas. Ni la cuota falta ni el gasto está solo en Yala.
    struct Convertible: Equatable {
        let banco: FilaBanco
        let yala: RegistroYala
        /// Las cuotas que tendría ese gasto, con su monto y su fecha de Yala.
        let compra: ConciliadorTarjeta.CompraPropuesta
        /// El banco dice el total y es el de Yala. Si no, sale de la cuota y se pregunta.
        let segura: Bool
        /// El gasto ya cuenta en el saldo del banco: es de antes del período, o el banco también lo listó entero.
        let yaContada: Bool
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
        /// «¿Son el mismo gasto?»: ni faltan ni están solo en Yala hasta que la persona contesta.
        var posibles: [ParPosible] = []
        /// Los registros de los últimos días de antes del período que ningún par usa: también pueden ser un cobro de este.
        var previosLibres: [RegistroYala] = []
        /// La compra en cuotas completa de una fila que falta (o que se pregunta), por el id de la fila.
        var propuestas: [Int: ConciliadorTarjeta.CompraPropuesta] = [:]
        var convertibles: [Convertible] = []
        /// El saldo de Yala al empezar el mes (lo de antes del mes).
        var saldoInicial: Double = 0
        /// Lo que el banco dice al final del mes: el inicial más todo lo del banco en el mes.
        var saldoBanco: Double = 0
        /// Lo que Yala dice al final del mes: el inicial más todo lo de Yala en el mes.
        var saldoYala: Double = 0

        /// Cuántos movimientos del banco se compararon.
        var comparados: Int { coinciden.count + montoDistinto.count + faltan.count + cuotasRegistradas.count + posibles.count + convertibles.count }

        /// Nada falta, nada tiene otro monto, nada está solo en Yala y los saldos son el mismo.
        var cuadraSinCambios: Bool {
            faltan.isEmpty && montoDistinto.isEmpty && soloEnYala.isEmpty && posibles.isEmpty && convertibles.isEmpty
                && ConciliadorMotor.cuadra(saldoYala, saldoBanco)
        }
    }

    // MARK: - Conciliar

    /// Compara el banco con Yala dentro del mes. `mes` cierra a las 23:59:59 del último día (`ConciliadorLogica.mes`), o
    /// en una tarjeta a las 23:59:59 del día de corte (`ConciliadorTarjeta.periodo`).
    /// `monedaCuenta` deja fuera lo que el documento escribe en otra moneda; una fila sin moneda se toma como de la cuenta.
    /// `cuotasAnteriores` son las compras en cuotas de la cuenta de antes del período; `pagoDelPeriodo`, la fecha de pago
    /// del ciclo, dice qué cuota toca cuando el banco no escribe el número. `previos` son los registros de los últimos días
    /// de antes del período: el banco pudo asentarlos ya dentro, y solo se preguntan, nunca se emparejan solos.
    static func conciliar(
        banco: [FilaBanco],
        yala: [RegistroYala],
        mes: DateInterval,
        monedaCuenta: String,
        saldoInicial: Double,
        cuotasAnteriores: [RegistroYala] = [],
        pagoDelPeriodo: Date? = nil,
        previos: [RegistroYala] = [],
        contexto: ContextoDeCuotas = ContextoDeCuotas(),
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
        let hayCuotas = !comprasDelPeriodo.isEmpty || !anteriores.isEmpty || delBanco.contains { $0.cuota != nil }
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
        // El interés de una cuota ya registrada: el banco lo cobró dentro de ella.
        var interesesDelBanco = 0.0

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
            // Pasada de cuotas: cada fila con «CUOTA» o de la tabla de cuotas, con la compra cuyo plan da ese monto en esa
            // cuota. Una compra del período sin pareja todavía es su pareja «en cuotas»; una de antes (o una del período que
            // el banco ya listó entera en la pasada 1) es una cuota ya registrada. Primero las que cuadran al céntimo: una
            // que solo se parece no le quita la compra a otra.
            var compraUsada = Set<String>()
            let candidatas = comprasDelPeriodo + anteriores
            let conMarca = delBanco.filter { marcas[$0.id] != nil }
                .sorted { $0.fecha != $1.fecha ? $0.fecha < $1.fecha : $0.id < $1.id }

            /// La fila `b` es la cuota `numero` de `compra`: se lleva también su interés, salvo que el banco lo liste aparte.
            func anotar(_ b: FilaBanco, _ compra: RegistroYala, numero: Int?, de: Int) {
                compraUsada.insert(compra.id)
                bancoUsado.insert(b.id)
                let suyos = emparejables.filter { $0.interesDe?.compra == compra.id && !yalaUsado.contains($0.id) }
                let soloCapital = interesFueraDeLaFila(b) != nil || compra.cuotas?.plan?.filas.contains {
                    $0.numero == numero && $0.interes > 0 && mismoMonto(-b.monto, $0.capital)
                } == true
                let interes = soloCapital ? nil : suyos.first { $0.interesDe?.numero == numero } ?? suyos.first
                if let interes { yalaUsado.insert(interes.id) }
                if emparejables.contains(where: { $0.id == compra.id }), !yalaUsado.contains(compra.id) {
                    yalaUsado.insert(compra.id)
                    enCuotas[b.id] = compra.monto + (interes?.monto ?? 0)
                    resultado.coinciden.append(Pareja(banco: b, yala: compra, otroNombre: !nombresCasan(compra.nombre, b),
                                                      enCuotas: true))
                } else {
                    interesesDelBanco += interes?.monto ?? 0
                    resultado.cuotasRegistradas.append(
                        CuotaRegistrada(banco: b, compra: compra, numero: numero, de: de, interes: interes))
                }
            }

            for exacta in [true, false] {
                for b in conMarca where !bancoUsado.contains(b.id) {
                    guard let marca = marcas[b.id] else { continue }
                    let opciones = candidatas.compactMap { compra -> (RegistroYala, Int?)? in
                        guard !compraUsada.contains(compra.id) else { return nil }
                        let numero = exacta
                            ? numeroDeCuota(b, de: compra, marca: marca, pago: pagoDelPeriodo, calendar: calendar)
                            : numeroConInteres(b, de: compra, marca: marca)
                        return numero.map { (compra, $0) }
                    }
                    guard let (compra, numero) = elegir(opciones, para: b), let terminos = compra.cuotas else { continue }
                    anotar(b, compra, numero: numero, de: terminos.cuotas)
                }
            }

            // La cuota de este mes ya se registró como un gasto suelto. La fecha de una fila de la tabla no es la del cobro, así
            // que la ventana de días no sirve.
            for b in conMarca where b.cuota != nil && !bancoUsado.contains(b.id) {
                guard let suelta = emparejables.first(where: {
                    !yalaUsado.contains($0.id) && $0.cuotas == nil && mismoMonto($0.monto, b.monto) && nombresCasan($0.nombre, b)
                }) else { continue }
                bancoUsado.insert(b.id)
                yalaUsado.insert(suelta.id)
                resultado.coinciden.append(Pareja(banco: b, yala: suelta, otroNombre: false))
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
                let interes = emparejables.first { $0.interesDe?.compra == compra.id && !yalaUsado.contains($0.id) }
                if let interes { yalaUsado.insert(interes.id) }
                enCuotas[b.id] = compra.monto + (interes?.monto ?? 0)
                resultado.coinciden.append(Pareja(banco: b, yala: compra, otroNombre: false, enCuotas: true))
            }

            // Las filas con «CUOTA» que no son de ninguna compra en cuotas se comparan como cualquier otra.
            mismoMontoYFecha(delBanco.filter { marcas[$0.id] != nil })
        }

        // La compra que Yala tiene como un solo gasto. Va antes de «monto distinto», que ofrecería cambiar el total por la cuota.
        if contexto.propone {
            var tomadas = Set<String>()
            // Primero las que casan por nombre: una con otro nombre no le quita el gasto a la suya.
            for soloPorNombre in [true, false] {
                for b in delBanco where !bancoUsado.contains(b.id) {
                    let gastos = (emparejables + contexto.historial).filter {
                        !tomadas.contains($0.id) && (!soloPorNombre || nombresCasan($0.nombre, b))
                    }
                    guard let par = convertible(b, en: gastos, pago: pagoDelPeriodo, fin: mes.end, calendar: calendar)
                    else { continue }
                    let yaContada = yalaUsado.contains(par.yala.id) || par.yala.fecha < mes.start
                    bancoUsado.insert(b.id)
                    yalaUsado.insert(par.yala.id)
                    tomadas.insert(par.yala.id)
                    enCuotas[b.id] = yaContada ? 0 : par.yala.monto
                    resultado.convertibles.append(Convertible(banco: b, yala: par.yala, compra: par.compra, segura: par.segura,
                                                              yaContada: yaContada))
                }
            }
            resultado.convertibles.sort { porFecha($0.banco, $1.banco) }
        }

        // La liquidación: mismo monto y nombre parecido, con un fin de semana en medio y sin otra pareja posible.
        let asentadas = delBanco.filter { !bancoUsado.contains($0.id) }.flatMap { b in
            emparejables.filter { y in
                !yalaUsado.contains(y.id) && y.cuotas == nil && mismoMonto(b.monto, y.monto)
                    && (diasYalaAntes + 1...diasLiquidacion).contains(diasDespues(b, y, calendar))
            }.map { (b: b, y: $0) }
        }
        for par in asentadas
        where (nombresCasan(par.y.nombre, par.b) || yaEnlazados(par.b, par.y))
            && diasHabiles(de: par.y.fecha, a: par.b.fecha, calendar: calendar) <= diasHabilesLiquidacion
            && asentadas.filter({ $0.b.id == par.b.id || $0.y.id == par.y.id }).count == 1 {
            bancoUsado.insert(par.b.id)
            yalaUsado.insert(par.y.id)
            resultado.coinciden.append(Pareja(banco: par.b, yala: par.y,
                                              otroNombre: !nombresCasan(par.y.nombre, par.b)))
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

        // Lo que se parece sin ser obvio: se pregunta.
        let sinPareja = emparejables.filter { !yalaUsado.contains($0.id) && $0.cuotas == nil }
        let anterioresAlPeriodo = previos.filter { !$0.esAjuste && $0.cuotas == nil && $0.fecha < mes.start }
        for par in posibles(banco: delBanco.filter { !bancoUsado.contains($0.id) }, yala: sinPareja,
                            previos: anterioresAlPeriodo,
                            calendar: calendar) {
            bancoUsado.insert(par.banco.id)
            yalaUsado.insert(par.yala.id)
            resultado.posibles.append(par)
        }
        resultado.previosLibres = anterioresAlPeriodo.filter { !yalaUsado.contains($0.id) }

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
        resultado.saldoBanco = saldoInicial + delBancoEnYala.reduce(0, +) + interesesDelBanco
            + resultado.comprasEnCuotasSinFila.map(\.monto).reduce(0, +)
        // Lo del período anterior ya está en el saldo inicial: mientras no se diga que va aparte, el banco no lo suma otra
        // vez. Si no, «Ajustar» lo descontaría dos veces.
        resultado.saldoBanco -= resultado.posibles.filter(\.previo).map(\.banco.monto).reduce(0, +)
        resultado.saldoYala = saldoInicial + deYala.map(\.monto).reduce(0, +)
        if contexto.propone {
            for fila in resultado.faltan + resultado.posibles.map(\.banco) + resultado.convertibles.map(\.banco) {
                guard var propuesta = ConciliadorTarjeta.propuesta(fila, pago: pagoDelPeriodo, hasta: mes.end,
                                                                   calendar: calendar) else { continue }
                propuesta.aviso = aviso(propuesta, de: fila, contexto: contexto, registros: emparejables + anteriores + contexto.historial,
                                        pago: pagoDelPeriodo, calendar: calendar)
                resultado.propuestas[fila.id] = propuesta
                // El banco listó además la compra entera: es la misma, y ya va en la propuesta.
                guard let original = fila.cuota?.montoOriginal, let fecha = fila.cuota?.fechaCompra else { continue }
                let repetidas = resultado.faltan.filter { otra in
                    otra.id != fila.id && otra.cuota == nil && mismoMonto(-otra.monto, original) && nombresCasan(otra.nombre, fila)
                        && abs(diasEntre(otra.fecha, fecha, calendar)) <= diasLiquidacion
                }
                guard let entera = repetidas.first else { continue }
                resultado.faltan.removeAll { $0.id == entera.id }
                resultado.saldoBanco -= entera.monto
            }
        }
        return resultado
    }

    nonisolated static func porFecha(_ a: FilaBanco, _ b: FilaBanco) -> Bool {
        a.fecha != b.fecha ? a.fecha < b.fecha : a.id < b.id
    }

    // MARK: - ¿Son el mismo gasto?

    /// Los pares que la app ve sin IA, cada fila y cada registro una vez, el más parecido primero:
    /// - mismo monto, asentado de 3 a 5 días después, se llame como se llame;
    /// - nombre parecido y monto casi igual en esa misma ventana;
    /// - un cobro de intermediario (`RAPPI*`) con monto casi igual, si es el único registro que encaja;
    /// - lo de los últimos días de antes del período que el banco asentó ya dentro, con el mismo monto.
    private static func posibles(banco: [FilaBanco], yala: [RegistroYala], previos: [RegistroYala],
                                 calendar: Calendar) -> [ParPosible] {
        var candidatos: [ParPosible] = []
        for b in banco {
            for y in yala {
                let par = ParPosible(banco: b, yala: y, motivo: motivo(b, y, calendar: calendar))
                guard sePuedePreguntar(b, y, calendar: calendar) else { continue }
                let tarde = par.motivo.dias > diasYalaAntes
                if tarde, mismoMonto(b.monto, y.monto) || !par.motivo.otroNombre {
                    candidatos.append(par)
                } else if par.motivo.intermediario,
                          yala.filter({ sePuedePreguntar(b, $0, calendar: calendar) }).count == 1 {
                    candidatos.append(par)
                }
            }
            for y in previos where mismoMonto(b.monto, y.monto) && sePuedePreguntar(b, y, calendar: calendar) {
                candidatos.append(ParPosible(banco: b, yala: y, motivo: motivo(b, y, calendar: calendar), previo: true))
            }
        }
        candidatos.sort { x, z in
            let dx = abs(x.motivo.deMas), dz = abs(z.motivo.deMas)
            if dx != dz { return dx < dz }
            if x.motivo.otroNombre != z.motivo.otroNombre { return !x.motivo.otroNombre }
            if abs(x.motivo.dias) != abs(z.motivo.dias) { return abs(x.motivo.dias) < abs(z.motivo.dias) }
            if x.banco.id != z.banco.id { return x.banco.id < z.banco.id }
            return x.yala.id < z.yala.id
        }
        var bancoVisto = Set<Int>(), yalaVisto = Set<String>()
        return candidatos.filter { par in
            guard !bancoVisto.contains(par.banco.id), !yalaVisto.contains(par.yala.id) else { return false }
            bancoVisto.insert(par.banco.id)
            yalaVisto.insert(par.yala.id)
            return true
        }.sorted { porFecha($0.banco, $1.banco) }
    }

    /// Lo mínimo para preguntar por un par, venga de la app o de la IA: mismo signo, el banco entre 1 día antes y 5 después
    /// y un monto que no varíe más de `variacionMaxima`.
    static func sePuedePreguntar(_ b: FilaBanco, _ y: RegistroYala, calendar: Calendar) -> Bool {
        guard !y.esAjuste, y.cuotas == nil, (b.monto < 0) == (y.monto < 0), y.monto != 0,
              (-diasYalaDespues...diasLiquidacion).contains(diasDespues(b, y, calendar)) else { return false }
        return abs(b.monto - y.monto) <= abs(y.monto) * variacionMaxima + toleranciaMonto
    }

    static func motivo(_ b: FilaBanco, _ y: RegistroYala, calendar: Calendar) -> Motivo {
        let otro = !nombresCasan(y.nombre, b)
        return Motivo(dias: diasDespues(b, y, calendar), otroNombre: otro, intermediario: otro && esIntermediario(b),
                      deMas: mismoMonto(b.monto, y.monto) ? 0 : abs(b.monto) - abs(y.monto))
    }

    /// Suma a `resultado` los pares que propone la IA sobre lo que sobra. Descarta los que no están entre los sobrantes, los
    /// repetidos y los que no pasan `sePuedePreguntar`: la IA elige, no decide las reglas.
    static func proponiendo(_ pares: [Propuesta], en resultado: Resultado,
                            calendar: Calendar = .current) -> Resultado {
        var r = resultado
        for par in pares {
            guard let b = r.faltan.first(where: { $0.id == par.banco }),
                  let y = r.soloEnYala.first(where: { $0.id == par.yala }),
                  sePuedePreguntar(b, y, calendar: calendar) else { continue }
            r.faltan.removeAll { $0.id == b.id }
            r.soloEnYala.removeAll { $0.id == y.id }
            var porque = motivo(b, y, calendar: calendar)
            porque.porTipoDeCambio = par.porTipoDeCambio && porque.deMas != 0
            r.posibles.append(ParPosible(banco: b, yala: y, motivo: porque))
        }
        r.posibles.sort { porFecha($0.banco, $1.banco) }
        return r
    }

    /// El resultado con lo que la persona contestó. Parte siempre del original, así que deshacer es quitar la respuesta. «Es
    /// el mismo» pasa a «coinciden» y toma el monto del banco. «Aparte» suelta el registro y deja el cobro en lo que falta,
    /// y entonces `preguntandoIguales` mira si queda otro que encaje, para ese cobro o para cualquiera.
    ///
    /// Los «Sí» van antes que los «No» (YAL-742): con varios cobros idénticos, un «No» que soltaba un registro ya confirmado
    /// para otro cobro lo ponía en otra pregunta, y la persona tenía que contestar dos veces lo mismo.
    static func responder(_ respuestas: [Pregunta: Respuesta], en resultado: Resultado,
                          calendar: Calendar = .current) -> Resultado {
        var r = resultado
        var cambia = false
        /// Deshace una pregunta: el cobro vuelve a faltar y el registro queda libre.
        func soltar(_ par: ParPosible) {
            r.posibles.removeAll { $0.pregunta == par.pregunta }
            r.faltan.append(par.banco)
            if par.previo {
                r.previosLibres.append(par.yala)
                r.saldoBanco += par.banco.monto
            } else {
                r.soloEnYala.append(par.yala)
            }
            cambia = true
        }
        let confirmadas = respuestas.filter { $0.value == .esElMismo }.map(\.key)
            .sorted { ($0.banco, $0.yala) < ($1.banco, $1.yala) }
        for pregunta in confirmadas {
            let preguntado = r.posibles.first { $0.pregunta == pregunta }
            for par in r.posibles where par.banco.id == pregunta.banco || par.yala.id == pregunta.yala { soltar(par) }
            guard let banco = r.faltan.first(where: { $0.id == pregunta.banco }) else { continue }
            let previo = r.previosLibres.first { $0.id == pregunta.yala }
            guard let yala = previo ?? r.soloEnYala.first(where: { $0.id == pregunta.yala }) else { continue }
            r.faltan.removeAll { $0.id == banco.id }
            r.previosLibres.removeAll { $0.id == yala.id }
            r.soloEnYala.removeAll { $0.id == yala.id }
            confirmar(preguntado ?? ParPosible(banco: banco, yala: yala, motivo: motivo(banco, yala, calendar: calendar),
                                               previo: previo != nil), en: &r)
            cambia = true
        }
        for par in r.posibles where respuestas[par.pregunta] == .aparte { soltar(par) }
        if cambia { r = preguntandoIguales(en: r, respuestas: respuestas, calendar: calendar) }
        r.faltan.sort(by: porFecha)
        r.soloEnYala.sort { $0.fecha < $1.fecha }
        r.coinciden.sort { porFecha($0.banco, $1.banco) }
        return r
    }

    /// «Sí, es el mismo», con el cobro y el registro ya sacados de donde estaban.
    private static func confirmar(_ par: ParPosible, en r: inout Resultado) {
        let cambia = par.motivo.deMas != 0
        r.coinciden.append(Pareja(banco: par.banco, yala: par.yala, otroNombre: par.motivo.otroNombre,
                                  tomaMontoDelBanco: cambia, deshaceAjuste: par.deshaceAjuste))
        if cambia { r.saldoYala += par.banco.monto - par.yala.monto }
        guard par.previo else { return }
        if par.deshaceAjuste {
            // El período anterior se cerró con el saldo del banco, que aún no tenía este cobro: el ajuste lo sacó de Yala. Ahora
            // que el banco lo asentó, los dos empiezan sin contarlo dos veces ni perderlo.
            r.saldoInicial += par.yala.monto
            r.saldoYala += par.yala.monto
        } else {
            r.saldoBanco -= par.banco.monto
        }
    }

    /// Ningún cobro se da por nuevo mientras quede libre un registro del mismo monto que la persona no haya descartado para
    /// él: se pregunta. Primero los que ya tienen un «Sí» (si no, al recalcular se lo quitaría otro) y luego el más cercano.
    static func preguntandoIguales(en resultado: Resultado, respuestas: [Pregunta: Respuesta] = [:],
                                   calendar: Calendar = .current) -> Resultado {
        var r = resultado
        while true {
            let libres = r.soloEnYala.map { (y: $0, previo: false) } + r.previosLibres.map { (y: $0, previo: true) }
            let candidatos = r.faltan.flatMap { b in
                libres.filter { libre in
                    mismoMonto(b.monto, libre.y.monto) && sePuedePreguntar(b, libre.y, calendar: calendar)
                        && respuestas[Pregunta(banco: b.id, yala: libre.y.id)] != .aparte
                }.map { ParPosible(banco: b, yala: $0.y, motivo: motivo(b, $0.y, calendar: calendar), previo: $0.previo) }
            }
            func orden(_ par: ParPosible) -> (Int, Int, Int, String) {
                (respuestas[par.pregunta] == .esElMismo ? 0 : 1, abs(par.motivo.dias), par.banco.id, par.yala.id)
            }
            guard let par = candidatos.min(by: { orden($0) < orden($1) }) else { break }
            r.faltan.removeAll { $0.id == par.banco.id }
            r.soloEnYala.removeAll { $0.id == par.yala.id }
            r.previosLibres.removeAll { $0.id == par.yala.id }
            if par.previo { r.saldoBanco -= par.banco.monto }
            r.posibles.append(par)
        }
        r.posibles.sort { porFecha($0.banco, $1.banco) }
        return r
    }

    /// Quien procesa el cobro y firma con su nombre en el estado de cuenta, en vez del comercio.
    static let intermediarios: Set<String> = [
        "rappi", "niubiz", "izipay", "mercadopago", "mercpago", "culqi", "pedidosya", "ubereats", "didifood", "paypal",
        "payu", "sumup", "ifood", "glovo", "openpay", "kushki", "dlocal",
    ]

    static func esIntermediario(_ fila: FilaBanco) -> Bool {
        [fila.crudo, fila.nombre].contains { texto in
            let junto = palabras(texto).joined()
            return intermediarios.contains { junto.hasPrefix($0) }
        }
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
            guard plan.filas.indices.contains(numero - 1), esElMonto(b, de: plan.filas[numero - 1]) else { return nil }
            return .some(numero)
        }
        return plan.filas.contains { esElMonto(b, de: $0) } ? .some(nil) : nil
    }

    /// La cuota entera, o solo su capital cuando el banco lista el interés en otra fila.
    private static func esElMonto(_ b: FilaBanco, de fila: CuotasCalculo.Fila) -> Bool {
        mismoMonto(-b.monto, fila.cuota) || (fila.interes > 0 && mismoMonto(-b.monto, fila.capital))
    }

    /// La cuota que dice el banco cuando el monto no es el del plan de Yala porque cobra un interés que Yala no sabe o calcula
    /// distinto. Exige el número escrito, las mismas cuotas y, o bien el mismo monto original (la tabla lo dice), o bien un
    /// nombre parecido y una cuota que una tasa creíble explique.
    static func numeroConInteres(_ b: FilaBanco, de compra: RegistroYala, marca: ConciliadorTarjeta.MarcaDeCuota) -> Int?? {
        guard b.monto < 0, let terminos = compra.cuotas, let numero = marca.numero, marca.de == terminos.cuotas
        else { return nil }
        let parecido = nombresCasan(compra.nombre, b)
        if let original = b.cuota?.montoOriginal {
            // El banco redondea o suma un cargo: con el mismo nombre, hasta medio punto o 1 de diferencia es la misma compra.
            let margen = parecido ? max(1, terminos.monto * 0.005) : toleranciaMonto
            return abs(original - terminos.monto) <= margen + 1e-9 ? .some(numero) : nil
        }
        guard parecido else { return nil }
        let cuota = b.cuota?.delMes ?? -b.monto
        switch InteresCuotasLogic.teaDesdeCuota(monto: terminos.monto, cuota: cuota, cuotas: terminos.cuotas) {
        case .sinIntereses: return .some(numero)
        case .tea(let tasa): return tasa <= teaCreible ? .some(numero) : nil
        case .noAlcanza, .muyAlta, .faltanDatos: return nil
        }
    }

    /// El gasto de Yala, sin cuotas, que es la compra entera de la cuota `b`:
    /// - si el banco dice el total, ese mismo monto y como mucho `diasLiquidacion` días de diferencia. Es segura con un nombre
    ///   parecido y sin otro gasto que encaje igual; si no, se pregunta;
    /// - si solo dice «k/n», un nombre parecido, un monto que la cuota explique con una tasa creíble y una fecha del mes de la
    ///   compra: se pregunta siempre.
    private static func convertible(_ b: FilaBanco, en gastos: [RegistroYala], pago: Date?, fin: Date, calendar: Calendar)
        -> (yala: RegistroYala, compra: ConciliadorTarjeta.CompraPropuesta, segura: Bool)? {
        guard var compra = ConciliadorTarjeta.propuesta(b, pago: pago, hasta: fin, calendar: calendar) else { return nil }
        let opciones = gastosQueEncajan(b, compra: compra, en: gastos.filter(\.admiteCuotas), calendar: calendar)
        guard let mejor = opciones.first else { return nil }
        compra.monto = -mejor.yala.monto
        compra.montoAproximado = false
        compra.fecha = mejor.yala.fecha
        compra.fechaAproximada = false
        compra.tea = mejor.tea
        let unica = opciones.filter { $0.nombre == mejor.nombre }.count == 1
        return (mejor.yala, compra, b.cuota?.montoOriginal != nil && mejor.nombre && unica)
    }

    private struct GastoQueEncaja {
        let yala: RegistroYala
        let tea: Double
        let dias: Int
        /// Con un nombre parecido al del banco.
        let nombre: Bool
    }

    /// Los gastos enteros que pueden ser la compra de la cuota `b`, el mejor primero: nombre, tasa y días.
    private static func gastosQueEncajan(_ b: FilaBanco, compra: ConciliadorTarjeta.CompraPropuesta, en gastos: [RegistroYala],
                                         calendar: Calendar) -> [GastoQueEncaja] {
        let original = b.cuota?.montoOriginal
        return gastos.compactMap { y -> GastoQueEncaja? in
            guard y.cuotas == nil, y.interesDe == nil, !y.esAjuste, y.monto < 0 else { return nil }
            let nombre = nombresCasan(y.nombre, b), dias = diasEntre(y.fecha, compra.fecha, calendar)
            // Sin la fecha de la compra, la estimada puede ir hasta un ciclo por detrás.
            guard compra.fechaAproximada ? (-diasLiquidacion...45).contains(dias) : abs(dias) <= diasLiquidacion else { return nil }
            func encaja(_ tea: Double) -> GastoQueEncaja { .init(yala: y, tea: tea, dias: abs(dias), nombre: nombre) }
            if let original {
                return mismoMonto(-y.monto, original) && (nombre || !compra.fechaAproximada) ? encaja(compra.tea) : nil
            }
            guard nombre else { return nil }
            switch InteresCuotasLogic.teaDesdeCuota(monto: -y.monto, cuota: compra.cuotaDelMes, cuotas: compra.cuotas) {
            case .sinIntereses: return encaja(0)
            case .tea(let tasa): return tasa <= teaCreible ? encaja(tasa) : nil
            case .noAlcanza, .muyAlta, .faltanDatos: return nil
            }
        }.sorted { a, z in
            if a.nombre != z.nombre { return a.nombre }
            if a.tea != z.tea { return a.tea < z.tea }
            return a.dias != z.dias ? a.dias < z.dias : a.yala.id < z.yala.id
        }
    }

    /// «No es esta»: la cuota vuelve a faltar, con su propuesta, y el gasto a «solo en Yala» si es del período.
    static func separando(_ filas: Set<Int>, en resultado: Resultado) -> Resultado {
        var r = resultado
        for par in r.convertibles where filas.contains(par.banco.id) {
            r.faltan.append(par.banco)
            r.saldoBanco += par.banco.monto
            guard !par.yaContada else { continue }
            r.saldoBanco -= par.yala.monto
            r.soloEnYala.append(par.yala)
        }
        r.convertibles.removeAll { filas.contains($0.banco.id) }
        r.faltan.sort(by: porFecha)
        r.soloEnYala.sort { $0.fecha < $1.fecha }
        return r
    }

    /// Si el banco dice que esa fila es un interés. Sin eso no se quita nada: un café del mismo monto no lo es.
    static func esFilaDeIntereses(_ fila: FilaBanco) -> Bool {
        let texto = (fila.crudo + " " + fila.nombre).folding(options: [.caseInsensitive, .diacriticInsensitive],
                                                             locale: Locale(identifier: "es")).lowercased()
        return ["interes", "interet", "juros", "financ", "zins", "rente", "odsetk", "利息", "手数料"].contains { texto.contains($0) }
    }

    /// Una cuota que entró por su capital: el banco lista su interés en otra fila.
    private struct InteresAparte {
        let banco: Int
        let interes: Double
        /// El interés que Yala ya apuntó de esa cuota y que ninguna fila del banco usó. Solo si la compra ya está en cuotas.
        var enYala: RegistroYala?

        /// Yala ya lleva este interés, o lo llevará al guardar la compra completa.
        func vaConSuCompra(_ comprasCompletas: Set<Int>) -> Bool { comprasCompletas.contains(banco) || enYala != nil }
    }

    /// El resultado sin el interés que ya va con su compra. El banco cobró la cuota en dos filas, capital e interés, y Yala
    /// apunta ese interés con la compra que se guarda completa, o ya lo apuntó si la compra estaba en cuotas. Una fila por cuota
    /// sale entera; una sola con el interés de varias se queda con el de las que Yala no apunta.
    static func sinInteresesIncluidos(_ resultado: Resultado, comprasCompletas: Set<Int>) -> Resultado {
        if let junto = sinInteresJunto(resultado, comprasCompletas) { return junto }
        var r = resultado
        var libres = r.faltan.filter { esInteresSuelto($0) }
        for aparte in interesesPorGuardar(r) + interesesDeLasRegistradas(r) {
            guard let indice = libres.firstIndex(where: { mismoMonto(-$0.monto, aparte.interes) }) else { continue }
            let fila = libres.remove(at: indice)
            guard aparte.vaConSuCompra(comprasCompletas) else { continue }
            quitar([aparte], a: fila, resta: -fila.monto, en: &r)
        }
        return r
    }

    /// Una sola fila del banco con el interés de varias cuotas, o `nil` si no la hay. La suma es la de todas o, si no cuadra, sin
    /// las registradas cuyo interés Yala no apuntó (o el banco ya cobró en su propia fila), o solo la de las que faltan.
    private static func sinInteresJunto(_ resultado: Resultado, _ comprasCompletas: Set<Int>) -> Resultado? {
        var r = resultado
        // La fila junta y el interés que apuntó Yala se llaman parecido, y sale «monto distinto»: no son el mismo cobro.
        let confundidos = resultado.montoDistinto.filter { $0.yala.interesDe != nil && esInteresSuelto($0.banco) }
        r.montoDistinto.removeAll { confundidos.contains($0) }
        r.faltan += confundidos.map(\.banco)
        r.soloEnYala += confundidos.map(\.yala)
        let porGuardar = interesesPorGuardar(r), registradas = interesesDeLasRegistradas(r)
        for juntas in [porGuardar + registradas, porGuardar + registradas.filter { $0.enYala != nil }, porGuardar]
        where juntas.count > 1 {
            let suma = juntas.map(\.interes).reduce(0, +)
            guard let junta = r.faltan.first(where: { esInteresSuelto($0) && mismoMonto(-$0.monto, suma) }) else { continue }
            let suyos = juntas.filter { $0.vaConSuCompra(comprasCompletas) }
            guard !suyos.isEmpty else { return resultado }
            quitar(suyos, a: junta, resta: suyos.map(\.interes).reduce(0, +), en: &r)
            // Los demás «monto distinto» se quedan como estaban.
            for par in confundidos where par.banco.id != junta.id && r.soloEnYala.contains(par.yala) {
                r.faltan.removeAll { $0.id == par.banco.id }
                r.soloEnYala.removeAll { $0.id == par.yala.id }
                r.montoDistinto.append(par)
            }
            r.montoDistinto.sort { porFecha($0.banco, $1.banco) }
            r.faltan.sort(by: porFecha)
            r.soloEnYala.sort { $0.fecha < $1.fecha }
            return r
        }
        return nil
    }

    /// Le quita `resta` a la fila de intereses (si no queda nada, deja de faltar) y da por cobrado el interés que Yala ya había
    /// apuntado: deja de estar «solo en Yala».
    private static func quitar(_ intereses: [InteresAparte], a fila: FilaBanco, resta: Double, en r: inout Resultado) {
        guard let indice = r.faltan.firstIndex(where: { $0.id == fila.id }) else { return }
        let queda = fila.monto + resta
        if abs(queda) <= toleranciaMonto {
            r.faltan.remove(at: indice)
            r.saldoBanco -= fila.monto
        } else {
            r.faltan[indice] = fila.conMonto(queda)
            r.saldoBanco += resta
        }
        for registro in intereses.compactMap(\.enYala) {
            r.soloEnYala.removeAll { $0.id == registro.id }
            r.saldoBanco += registro.monto
        }
    }

    private static func esInteresSuelto(_ fila: FilaBanco) -> Bool {
        fila.cuota == nil && fila.monto < 0 && esFilaDeIntereses(fila)
    }

    /// Las cuotas que faltan (o cuyo gasto puede pasar a cuotas) y entraron por su capital.
    private static func interesesPorGuardar(_ r: Resultado) -> [InteresAparte] {
        (r.faltan + r.convertibles.map(\.banco)).compactMap { fila in
            interesFueraDeLaFila(fila).map { InteresAparte(banco: fila.id, interes: $0) }
        }
    }

    /// El interés que la tabla dice de una cuota que entró solo por su capital; `nil` si la fila ya lo trae.
    private static func interesFueraDeLaFila(_ fila: FilaBanco) -> Double? {
        guard let cuota = fila.cuota, let interes = cuota.interes, let capital = cuota.capital,
              mismoMonto(-fila.monto, capital), !mismoMonto(-fila.monto, cuota.delMes) else { return nil }
        return interes
    }

    /// Las cuotas de compras que ya están en cuotas y entraron por su capital: las de antes del período y las de este. El
    /// interés, el que dice la tabla del banco o el del plan de Yala.
    private static func interesesDeLasRegistradas(_ r: Resultado) -> [InteresAparte] {
        let cuotas = r.cuotasRegistradas.filter { $0.interes == nil }.map { (banco: $0.banco, compra: $0.compra, numero: $0.numero) }
            + r.coinciden.filter(\.enCuotas).map {
                (banco: $0.banco, compra: $0.yala, numero: ConciliadorTarjeta.marcaDeCuota($0.banco)?.numero)
            }
        return cuotas.compactMap { cuota -> InteresAparte? in
            let delPlan = cuota.compra.cuotas?.plan?.filas.first {
                (cuota.numero == nil || $0.numero == cuota.numero) && $0.interes > 0 && mismoMonto(-cuota.banco.monto, $0.capital)
            }
            guard let interes = interesFueraDeLaFila(cuota.banco) ?? delPlan?.interes else { return nil }
            let suyos = r.soloEnYala.filter { $0.interesDe?.compra == cuota.compra.id }
            let numero = cuota.numero ?? delPlan?.numero
            return InteresAparte(banco: cuota.banco.id, interes: interes,
                                 enYala: suyos.first { $0.interesDe?.numero == numero } ?? suyos.first)
        }
    }

    /// Si registrar la compra completa contaría algo dos veces.
    private static func aviso(_ propuesta: ConciliadorTarjeta.CompraPropuesta, de fila: FilaBanco, contexto: ContextoDeCuotas,
                              registros: [RegistroYala], pago: Date?,
                              calendar: Calendar) -> ConciliadorTarjeta.CompraPropuesta.Aviso? {
        // Una compra en cuotas que ya está y se le parece, aunque su cuota no cuadre: puede ser la misma.
        let original = fila.cuota?.montoOriginal
        let enCuotas = registros.contains { compra in
            guard let terminos = compra.cuotas else { return false }
            if let original, !propuesta.fechaAproximada, abs(original - terminos.monto) <= max(1, terminos.monto * 0.005),
               abs(diasEntre(compra.fecha, propuesta.fecha, calendar)) <= diasLiquidacion { return true }
            guard terminos.cuotas == propuesta.cuotas, nombresCasan(compra.nombre, fila) else { return false }
            if let original { return abs(original - terminos.monto) <= terminos.monto * 0.05 }
            guard let pago, let suya = CompraEnCuotasLogic.numeroDeCuota(terminos, enPagoDe: pago, calendar: calendar)
            else { return true }
            return abs(suya - propuesta.numero) <= 1
        }
        // O un gasto que es esa compra y no puede pasar a cuotas (de grupo).
        let deGrupo = !gastosQueEncajan(fila, compra: propuesta, en: registros.filter { !$0.admiteCuotas }, calendar: calendar).isEmpty
        if enCuotas || deGrupo { return .registroParecido }
        let desde = calendar.date(byAdding: .day, value: -diasLiquidacion, to: propuesta.fecha) ?? propuesta.fecha
        let sueltas = contexto.historial.filter {
            $0.fecha >= desde && !$0.esAjuste && mismoMonto($0.monto, fila.monto) && nombresCasan($0.nombre, fila)
        }.count
        if sueltas > 0 { return .cuotasComoGastos(sueltas) }
        let compra = calendar.startOfDay(for: propuesta.fecha)
        if let cuentaDesde = contexto.cuentaDesde, compra < calendar.startOfDay(for: cuentaDesde) { return .antesDelSaldo }
        if let ajuste = contexto.ultimoAjuste, compra <= calendar.startOfDay(for: ajuste) { return .antesDelSaldo }
        return nil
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
    /// `comprasCompletas` son las filas que se guardan como su compra en cuotas completa: una falta, creándola; un convertible,
    /// pasando a cuotas el gasto que ya está.
    static func saldoFinal(
        _ resultado: Resultado,
        faltasMarcadas: Set<Int>,
        montosCorregidos: Set<Int>,
        soloMovidos: Set<String>,
        cuotasMarcadas: Set<Int> = [],
        comprasCompletas: Set<Int> = []
    ) -> Double {
        let faltas = resultado.faltan.filter { faltasMarcadas.contains($0.id) }
            .map { $0.monto + deMasPorCompleta($0, en: resultado, comprasCompletas) }.reduce(0, +)
            + resultado.cuotasRegistradas.filter { cuotasMarcadas.contains($0.banco.id) }.map(\.banco.monto).reduce(0, +)
        let corregidos = resultado.montoDistinto.filter { montosCorregidos.contains($0.banco.id) }
            .map(\.diferencia).reduce(0, +)
        let movidos = resultado.soloEnYala.filter { soloMovidos.contains($0.id) }.map(\.monto).reduce(0, +)
        return resultado.saldoYala + faltas + corregidos - movidos + interesDeLosConvertidos(resultado, comprasCompletas)
    }

    /// Lo que el banco dice en el modelo de Yala según lo elegido: una compra que se registra completa cuenta entera en los dos
    /// lados, se marque o no.
    static func saldoBanco(_ resultado: Resultado, comprasCompletas: Set<Int>) -> Double {
        resultado.saldoBanco + resultado.faltan.map { deMasPorCompleta($0, en: resultado, comprasCompletas) }.reduce(0, +)
            + interesDeLosConvertidos(resultado, comprasCompletas)
    }

    /// Pasar un gasto a cuotas no cambia su monto; solo suma el interés de las cuotas ya cobradas.
    private static func interesDeLosConvertidos(_ resultado: Resultado, _ completas: Set<Int>) -> Double {
        resultado.convertibles.filter { completas.contains($0.banco.id) }.map { $0.compra.montoEnYala - $0.yala.monto }.reduce(0, +)
    }

    private static func deMasPorCompleta(_ fila: FilaBanco, en resultado: Resultado, _ completas: Set<Int>) -> Double {
        guard completas.contains(fila.id), let propuesta = resultado.propuestas[fila.id] else { return 0 }
        return propuesta.montoEnYala - fila.monto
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

    /// Si la persona ya dijo que este texto del banco es de esa subcategoría. Vale como nombre parecido solo con el mismo
    /// monto: con otro, «RAPPI» casaría con cualquier restaurante.
    static func yaEnlazados(_ b: FilaBanco, _ y: RegistroYala) -> Bool {
        guard let aprendida = b.subcategoriaAprendida else { return false }
        return aprendida == y.subcategoria
    }

    /// Días de calendario que el banco va por detrás de Yala.
    static func diasDespues(_ b: FilaBanco, _ y: RegistroYala, _ calendar: Calendar) -> Int {
        diasEntre(y.fecha, b.fecha, calendar)
    }

    /// Días de calendario de `a` a `b`.
    static func diasEntre(_ a: Date, _ b: Date, _ calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? .max
    }

    /// Días de semana entre dos fechas, sin contar el primero: de viernes a lunes hay 1. Los feriados no se saben por país.
    static func diasHabiles(de inicio: Date, a fin: Date, calendar: Calendar) -> Int {
        var dia = calendar.startOfDay(for: inicio), ultimo = calendar.startOfDay(for: fin), cuenta = 0
        if dia > ultimo { swap(&dia, &ultimo) }
        while dia < ultimo, let siguiente = calendar.date(byAdding: .day, value: 1, to: dia) {
            dia = siguiente
            if !calendar.isDateInWeekend(dia) { cuenta += 1 }
        }
        return cuenta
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
