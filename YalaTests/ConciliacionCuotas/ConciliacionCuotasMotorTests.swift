//
//  ConciliacionCuotasMotorTests.swift
//  YalaTests
//
//  Las cuotas del estado de cuenta contra Yala (YAL-715): la tabla aparte de cuotas y las filas «CUOTA 03/12», con y sin
//  interés, contra las compras que Yala ya tiene; y la compra completa que se propone cuando no la tiene. Datos inventados.
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct ConciliacionCuotasMotorTests {

    // MARK: - Andamio

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func dia(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    /// El ciclo del 21 de octubre al 20 de noviembre de 2026, que se paga el 10 de diciembre.
    private static let ciclo = ConciliadorTarjeta.periodo(que: dia(2026, 11, 1), statementDay: 20, paymentDay: 10,
                                                          calendar: calendario)
    private static let pago = dia(2026, 12, 10, 0)

    /// Una laptop inventada: S/ 2,400 el 14 de septiembre en 12 cuotas al 34.9 % anual. En este ciclo toca la 3.
    private static let terminos = CompraEnCuotasLogic.Terminos(monto: 2_400, cuotas: 12, tea: 0.349,
                                                               primerPago: dia(2026, 10, 10, 0))
    private static let tercera = terminos.plan?.filas[2] ?? CuotasCalculo.Fila(numero: 3, interes: 0, capital: 0, cuota: 0, saldo: 0)

    private static func registro(_ id: String, _ fecha: Date, _ monto: Double, _ nombre: String,
                                 cuotas: CompraEnCuotasLogic.Terminos? = nil,
                                 interesDe: ConciliadorMotor.InteresDeCuota? = nil) -> ConciliadorMotor.RegistroYala {
        .init(id: id, fecha: fecha, monto: monto, nombre: nombre, cuotas: cuotas, interesDe: interesDe)
    }

    private static let laptop = registro("laptop", dia(2026, 9, 14), -2_400, "Electro Andina", cuotas: terminos)
    private static let interesDeLaTercera = registro("i3", dia(2026, 11, 20, 0), -tercera.interes, "Interés",
                                                     interesDe: .init(compra: "laptop", numero: 3))

    private static func texto(_ id: Int, _ fecha: Date, _ monto: Double, _ crudo: String) -> ConciliadorMotor.FilaBanco {
        .init(id: id, fecha: fecha, monto: monto, nombre: crudo, crudo: crudo, moneda: "PEN")
    }

    /// Una fila de la tabla de cuotas, como la arma el modelo.
    private static func tabla(_ id: Int, _ cuota: VisionInstallment, compra: Date?) -> ConciliadorMotor.FilaBanco {
        .init(id: id, fecha: dia(2026, 11, 20, 0), monto: -(cuota.importeDelMes ?? 0), nombre: cuota.merchant ?? "",
              crudo: cuota.merchant ?? "", moneda: "PEN",
              cuota: ConciliadorTarjeta.cuotaDelBanco(cuota, fechaCompra: compra))
    }

    private static var filaLaptop: VisionInstallment {
        VisionInstallment(purchaseDate: "2026-09-14", merchant: "ELECTRO ANDINA", originalAmount: 2_400, current: 3, total: 12,
                          principal: tercera.capital, interest: tercera.interes, monthlyAmount: tercera.cuota, currency: "PEN")
    }

    private static func conciliar(_ banco: [ConciliadorMotor.FilaBanco], _ yala: [ConciliadorMotor.RegistroYala] = [],
                                  anteriores: [ConciliadorMotor.RegistroYala] = [], inicial: Double = 0,
                                  contexto: ConciliadorMotor.ContextoDeCuotas = .init(propone: true))
        -> ConciliadorMotor.Resultado {
        ConciliadorMotor.conciliar(banco: banco, yala: yala, mes: ciclo, monedaCuenta: "PEN", saldoInicial: inicial,
                                   cuotasAnteriores: anteriores, pagoDelPeriodo: pago, contexto: contexto,
                                   calendar: calendario)
    }

    // MARK: - Contra una compra que Yala ya tiene

    // Mutantes: no llevarse el interés con la cuota (sale «solo en Yala» y el saldo no cuadra), o sumarlo dos veces.
    @Test("La cuota con interés de una compra registrada, en la tabla o en el texto, sale ya registrada y el saldo cuadra",
          arguments: [true, false])
    func cuotaConInteresRegistrada(enTabla: Bool) {
        let fila = enTabla ? Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))
                           : Self.texto(0, Self.dia(2026, 11, 20), -Self.tercera.cuota, "ELECTRO ANDINA CUOTA 03/12")
        let r = Self.conciliar([fila], [Self.interesDeLaTercera], anteriores: [Self.laptop], inicial: -2_500)
        #expect(r.cuotasRegistradas.map(\.banco.id) == [0])
        #expect(r.cuotasRegistradas.first?.numero == 3)
        #expect(r.cuotasRegistradas.first?.interes?.id == "i3")
        #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty && r.montoDistinto.isEmpty && r.propuestas.isEmpty)
        #expect(r.cuadraSinCambios)
    }

    @Test("Si el banco lista el capital y el interés en dos filas, las dos casan y el saldo cuadra")
    func interesEnOtraFila() {
        let banco = [Self.texto(0, Self.dia(2026, 11, 20), -Self.tercera.capital, "ELECTRO ANDINA CUOTA 03/12"),
                     Self.texto(1, Self.dia(2026, 11, 20), -Self.tercera.interes, "INTERESES")]
        let r = Self.conciliar(banco, [Self.interesDeLaTercera], anteriores: [Self.laptop], inicial: -2_500)
        #expect(r.cuotasRegistradas.map(\.banco.id) == [0])
        #expect(r.coinciden.map(\.banco.id) == [1])
        #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty)
        #expect(r.cuadraSinCambios)
    }

    @Test("Yala tiene la compra sin interés y el banco lo cobra: la cuota sigue siendo la de esa compra")
    func yalaNoSabeDelInteres() {
        let sinInteres = Self.registro("c", Self.dia(2026, 9, 14), -2_400, "Electro Andina",
                                       cuotas: .init(monto: 2_400, cuotas: 12, tea: 0, primerPago: Self.dia(2026, 10, 10, 0)))
        for fila in [Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14)),
                     Self.texto(0, Self.dia(2026, 11, 20), -Self.tercera.cuota, "ELECTRO ANDINA CUOTA 03/12")] {
            let r = Self.conciliar([fila], anteriores: [sinInteres], inicial: -2_400)
            #expect(r.cuotasRegistradas.map(\.compra.id) == ["c"])
            #expect(r.faltan.isEmpty && r.montoDistinto.isEmpty)
            #expect(r.cuadraSinCambios)
        }
    }

    // Mutante: quitar la vuelta exacta. La fila de 210 se llevaría la compra de la de 200.
    @Test("Dos compras de la misma tienda: la cuota exacta se queda con la suya y la otra con la que queda")
    func laExactaPrimero() {
        let a = Self.registro("a", Self.dia(2026, 9, 2), -2_400, "Electro Andina",
                              cuotas: .init(monto: 2_400, cuotas: 12, tea: 0, primerPago: Self.dia(2026, 10, 10, 0)))
        let b = Self.registro("b", Self.dia(2026, 9, 3), -2_400, "Electro Andina",
                              cuotas: .init(monto: 2_400, cuotas: 12, tea: 0, primerPago: Self.dia(2026, 10, 10, 0)))
        let r = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 1), -210, "ELECTRO ANDINA CUOTA 03/12"),
                                Self.texto(1, Self.dia(2026, 11, 2), -200, "ELECTRO ANDINA CUOTA 03/12")], anteriores: [a, b])
        #expect(Set(r.cuotasRegistradas.map(\.compra.id)) == ["a", "b"])
        #expect(r.faltan.isEmpty)
    }

    @Test("Otra compra no se confunde: otro número de cuotas, otro monto original o una tasa increíble")
    func noEsEsaCompra() {
        var otroMonto = Self.filaLaptop
        otroMonto.originalAmount = 3_100
        otroMonto.monthlyAmount = 310
        otroMonto.principal = nil
        otroMonto.interest = nil
        for fila in [Self.texto(0, Self.dia(2026, 11, 20), -Self.tercera.cuota, "ELECTRO ANDINA CUOTA 03/18"),
                     Self.texto(0, Self.dia(2026, 11, 20), -600, "ELECTRO ANDINA CUOTA 03/12"),
                     Self.tabla(0, otroMonto, compra: Self.dia(2026, 9, 20))] {
            let r = Self.conciliar([fila], anteriores: [Self.laptop])
            #expect(r.cuotasRegistradas.isEmpty)
            #expect(r.faltan.map(\.id) == [0])
        }
    }

    // MARK: - La compra que Yala tiene como un solo gasto

    // Mutantes: crear la compra (saldría en «faltan»), o contar el gasto dos veces en el saldo del banco.
    @Test("El gasto entero de otro mes: con el total del banco es seguro; solo con «CUOTA 03/12», se pregunta",
          arguments: [true, false])
    func gastoEnteroDeOtroMes(enTabla: Bool) throws {
        let entero = Self.registro("e", Self.dia(2026, 9, 15), -2_400, "Electro Andina")
        let fila = enTabla ? Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))
                           : Self.texto(0, Self.dia(2026, 11, 20), -Self.tercera.cuota, "ELECTRO ANDINA CUOTA 03/12")
        let r = Self.conciliar([fila], inicial: -2_400, contexto: .init(historial: [entero], propone: true))
        let par = try #require(r.convertibles.first)
        #expect(par.yala.id == "e" && par.segura == enTabla)
        #expect(par.compra.monto == 2_400 && par.compra.numero == 3 && par.compra.cuotas == 12)
        #expect(par.compra.fecha == entero.fecha)
        #expect(abs(par.compra.tea - 0.349) < 0.002)
        #expect(r.faltan.isEmpty && r.cuotasRegistradas.isEmpty && !r.cuadraSinCambios)
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -2_400) && ConciliadorMotor.cuadra(r.saldoYala, -2_400))
        // Pasarlo a cuotas suma solo el interés, en los dos saldos.
        let final = ConciliadorMotor.saldoFinal(r, faltasMarcadas: [], montosCorregidos: [], soloMovidos: [], comprasCompletas: [0])
        #expect(final < -2_400 - Self.tercera.interes)
        #expect(ConciliadorMotor.cuadra(final, ConciliadorMotor.saldoBanco(r, comprasCompletas: [0])))
        // «No es esta»: la cuota falta, con su compra propuesta.
        let aparte = ConciliadorMotor.separando([0], en: r)
        #expect(aparte.convertibles.isEmpty && aparte.faltan.map(\.id) == [0] && aparte.propuestas[0] != nil)
        #expect(ConciliadorMotor.cuadra(aparte.saldoBanco, -2_400 - Self.tercera.cuota))
    }

    // Mutante: mirar los convertibles después de «monto distinto», que cambiaría S/ 900 por S/ 150.
    @Test("El gasto entero de este mismo ciclo no sale como «monto distinto» ni como «solo en Yala»")
    func gastoEnteroDeEsteCiclo() {
        let entero = Self.registro("m", Self.dia(2026, 11, 3), -900, "Muebles Nogal")
        let r = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 3), -150, "MUEBLES NOGAL CUOTA 01/06")], [entero])
        #expect(r.convertibles.map(\.yala.id) == ["m"])
        #expect(r.montoDistinto.isEmpty && r.soloEnYala.isEmpty && r.faltan.isEmpty)
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -900) && ConciliadorMotor.cuadra(r.saldoYala, -900))
        let aparte = ConciliadorMotor.separando([0], en: r)
        #expect(aparte.soloEnYala.map(\.id) == ["m"])
        #expect(ConciliadorMotor.cuadra(aparte.saldoBanco, -150))
    }

    @Test("El banco lista la compra entera y su cuota, y Yala la tiene como gasto: se cuenta una vez")
    func gastoEnteroListadoDosVeces() {
        let nueva = VisionInstallment(purchaseDate: "2026-11-03", merchant: "MUEBLES NOGAL", originalAmount: 900, current: 1,
                                      total: 6, monthlyAmount: 150, currency: "PEN")
        let r = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 3), -900, "MUEBLES NOGAL"),
                                Self.tabla(1, nueva, compra: Self.dia(2026, 11, 3))],
                               [Self.registro("m", Self.dia(2026, 11, 3), -900, "Muebles Nogal")])
        #expect(r.coinciden.map(\.banco.id) == [0])
        #expect(r.convertibles.map(\.banco.id) == [1])
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -900) && ConciliadorMotor.cuadra(r.saldoYala, -900))
    }

    @Test("No se confunde con otro gasto de la misma tienda: un monto que la cuota no explica, u otra fecha")
    func otroGastoDeLaTienda() {
        let fila = Self.texto(0, Self.dia(2026, 11, 20), -Self.tercera.cuota, "ELECTRO ANDINA CUOTA 03/12")
        for gasto in [Self.registro("x", Self.dia(2026, 9, 15), -80, "Electro Andina"),
                      Self.registro("x", Self.dia(2026, 9, 15), -5_000, "Electro Andina"),
                      Self.registro("x", Self.dia(2026, 5, 15), -2_400, "Electro Andina"),
                      Self.registro("x", Self.dia(2026, 9, 15), -2_400, "Otra tienda")] {
            let r = Self.conciliar([fila], contexto: .init(historial: [gasto], propone: true))
            #expect(r.convertibles.isEmpty)
            #expect(r.faltan.map(\.id) == [0])
        }
    }

    @Test("La cuota de este mes ya se registró suelta, otro día del ciclo: coincide")
    func cuotaSueltaDeEsteMes() {
        let suelta = Self.registro("s", Self.dia(2026, 10, 28), -Self.tercera.cuota, "Electro Andina cuota")
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))], [suelta])
        #expect(r.coinciden.map(\.yala.id) == ["s"])
        #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty)
        #expect(r.cuadraSinCambios)
    }

    // MARK: - La compra que se propone

    @Test("Con la tabla: el total, la cuota k de n, la fecha original y la tasa que da la cuota del banco")
    func propuestaDeLaTabla() throws {
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))])
        #expect(r.faltan.map(\.id) == [0])
        let p = try #require(r.propuestas[0])
        #expect(p.monto == 2_400)
        #expect(!p.montoAproximado && !p.fechaAproximada)
        #expect(p.numero == 3 && p.cuotas == 12)
        #expect(p.fecha == Self.dia(2026, 9, 14))
        #expect(abs(p.tea - 0.349) < 0.002)
        #expect(p.interesDelMes == Self.tercera.interes)
        #expect(p.primerPago == Self.dia(2026, 10, 10, 0))
        #expect(p.aviso == nil)
        // Al mes siguiente, la cuota 4 del banco es la de esta compra.
        let cuarta = Self.terminos.plan?.filas[3].cuota ?? 0
        let guardada = Self.registro("n", p.fecha, -p.monto, "Electro Andina", cuotas: p.terminos)
        #expect(ConciliadorMotor.numeroConInteres(Self.texto(9, Self.dia(2026, 12, 20), -cuarta, "ELECTRO ANDINA CUOTA 04/12"),
                                                  de: guardada, marca: .init(numero: 4, de: 12)) == .some(4))
    }

    @Test("Sin el total: del capital y el interés sale el mismo; solo con «CUOTA 03/12», la cuota por 12")
    func propuestaAproximada() throws {
        var sinTotal = Self.filaLaptop
        sinTotal.originalAmount = nil
        let deCapital = try #require(Self.conciliar([Self.tabla(0, sinTotal, compra: nil)]).propuestas[0])
        #expect(abs(deCapital.monto - 2_400) < 1)
        #expect(abs(deCapital.tea - 0.349) < 0.002)
        #expect(deCapital.montoAproximado && deCapital.fechaAproximada)

        let soloTexto = try #require(
            Self.conciliar([Self.texto(0, Self.dia(2026, 11, 12), -100, "MUEBLES NOGAL CUOTA 03/12")]).propuestas[0])
        #expect(soloTexto.monto == 1_200)
        #expect(soloTexto.tea == 0)
        #expect(soloTexto.montoAproximado)
        #expect(soloTexto.fecha == Self.dia(2026, 9, 12))
    }

    // Mutante: sumar la compra completa solo a uno de los dos lados.
    @Test("Registrar la compra completa mueve los dos saldos lo mismo: la compra y el interés de las cuotas ya cobradas")
    func saldoConLaCompraCompleta() throws {
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))], inicial: -100)
        func final(_ completas: Set<Int>) -> Double {
            ConciliadorMotor.saldoFinal(r, faltasMarcadas: [0], montosCorregidos: [], soloMovidos: [], comprasCompletas: completas)
        }
        #expect(ConciliadorMotor.cuadra(final([]), -100 - Self.tercera.cuota))
        #expect(ConciliadorMotor.cuadra(final([]), ConciliadorMotor.saldoBanco(r, comprasCompletas: [])))
        let intereses = Self.terminos.plan?.filas.prefix(3).map(\.interes).reduce(0, +) ?? 0
        #expect(abs(final([0]) - (-100 - 2_400 - intereses)) < 0.05)
        #expect(ConciliadorMotor.cuadra(final([0]), ConciliadorMotor.saldoBanco(r, comprasCompletas: [0])))
    }

    @Test("Avisa si la compra completa contaría algo dos veces: cuotas sueltas de antes, o una tarjeta más nueva que la compra")
    func avisos() {
        let fila = Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))
        let sueltas = [Self.registro("1", Self.dia(2026, 9, 20), -Self.tercera.cuota, "Electro Andina"),
                       Self.registro("2", Self.dia(2026, 10, 20), -Self.tercera.cuota, "Electro Andina"),
                       Self.registro("x", Self.dia(2026, 10, 20), -Self.tercera.cuota, "Otra tienda")]
        #expect(Self.conciliar([fila], contexto: .init(historial: sueltas, propone: true)).propuestas[0]?.aviso
                == .cuotasComoGastos(2))
        #expect(Self.conciliar([fila], contexto: .init(cuentaDesde: Self.dia(2026, 10, 1), propone: true)).propuestas[0]?.aviso
                == .antesDelSaldo)
        #expect(Self.conciliar([fila], contexto: .init(cuentaDesde: Self.dia(2026, 9, 14), propone: true)).propuestas[0]?.aviso
                == nil)
    }

    @Test("El banco lista la compra entera y su cuota 1 en la tabla: falta una vez, con su propuesta")
    func compraEnteraYTabla() {
        let nueva = VisionInstallment(purchaseDate: "2026-11-03", merchant: "MUEBLES NOGAL", originalAmount: 900, current: 1,
                                      total: 6, monthlyAmount: 150, currency: "PEN")
        let r = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 3), -900, "MUEBLES NOGAL"),
                                Self.tabla(1, nueva, compra: Self.dia(2026, 11, 3))])
        #expect(r.faltan.map(\.id) == [1])
        #expect(r.propuestas[1]?.monto == 900)
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -150))
    }

    // MARK: - Lo que contaría algo dos veces (revisor con checklist, 23-dic-2026)

    // Mutante: exigir nombre parecido también con el total del banco → se crea otra compra de 2,400.
    @Test("El gasto entero con otro nombre, mismo total y misma fecha: se pregunta en vez de crear otro")
    func gastoEnteroConOtroNombre() {
        let entero = Self.registro("e", Self.dia(2026, 9, 14), -2_400, "Laptop nueva")
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))],
                               contexto: .init(historial: [entero], propone: true))
        #expect(r.convertibles.map(\.yala.id) == ["e"])
        #expect(r.convertibles.first?.segura == false)
        #expect(r.faltan.isEmpty)
    }

    @Test("Con dos gastos que encajan, el de la fecha del banco, y se pregunta")
    func dosGastosIguales() {
        let gastos = [Self.registro("a", Self.dia(2026, 9, 17), -2_400, "Electro Andina"),
                      Self.registro("b", Self.dia(2026, 9, 14), -2_400, "Electro Andina")]
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))],
                               contexto: .init(historial: gastos, propone: true))
        #expect(r.convertibles.map(\.yala.id) == ["b"])
        #expect(r.convertibles.first?.segura == false)
    }

    @Test("Un gasto de grupo no se pasa a cuotas")
    func gastoDeGrupo() {
        var deGrupo = Self.registro("g", Self.dia(2026, 9, 14), -2_400, "Electro Andina")
        deGrupo.admiteCuotas = false
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))],
                               contexto: .init(historial: [deGrupo], propone: true))
        #expect(r.convertibles.isEmpty)
        #expect(r.propuestas[0]?.aviso == .registroParecido, "Se crearía otra compra encima del gasto de grupo.")
    }

    // Mutante: una sola vuelta → la primera fila se lleva los zapatos y la segunda los crea otra vez.
    @Test("Una fila con otro nombre no le quita el gasto a la que sí se llama igual")
    func elGastoEsDeLaQueSeLlamaIgual() {
        func cuota(_ nombre: String) -> VisionInstallment {
            VisionInstallment(merchant: nombre, originalAmount: 500, current: 2, total: 5, monthlyAmount: 100)
        }
        let r = Self.conciliar([Self.tabla(0, cuota("ELECTRO ANDINA"), compra: Self.dia(2026, 10, 9)),
                                Self.tabla(1, cuota("ZAPATERIA ANDARIEGA"), compra: Self.dia(2026, 10, 9))],
                               contexto: .init(historial: [Self.registro("z", Self.dia(2026, 10, 9), -500, "Zapatería")],
                                               propone: true))
        #expect(r.convertibles.map(\.banco.id) == [1])
        #expect(r.convertibles.first?.segura == true)
        #expect(r.faltan.map(\.id) == [0])
    }

    @Test("La misma compra guardada con otro número de cuotas avisa en vez de venir elegida")
    func otroNumeroDeCuotas() {
        let enDiez = Self.registro("d", Self.dia(2026, 9, 14), -2_400, "Laptop",
                                   cuotas: .init(monto: 2_400, cuotas: 10, tea: 0, primerPago: Self.dia(2026, 10, 10, 0)))
        let r = Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))], anteriores: [enDiez])
        #expect(r.propuestas[0]?.aviso == .registroParecido)
    }

    @Test("El total del banco con unos céntimos de más es la misma compra; con otra cuota, avisa que ya hay una parecida")
    func compraParecida() {
        var redondeada = Self.filaLaptop
        redondeada.originalAmount = 2_399.90
        redondeada.monthlyAmount = 234.33
        redondeada.principal = nil
        redondeada.interest = nil
        let misma = Self.conciliar([Self.tabla(0, redondeada, compra: Self.dia(2026, 9, 14))], [Self.interesDeLaTercera],
                                   anteriores: [Self.laptop], inicial: -2_500)
        #expect(misma.cuotasRegistradas.map(\.compra.id) == ["laptop"])
        #expect(misma.cuadraSinCambios)

        let rara = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 20), -600, "ELECTRO ANDINA CUOTA 03/12")],
                                  anteriores: [Self.laptop])
        #expect(rara.faltan.map(\.id) == [0])
        #expect(rara.propuestas[0]?.aviso == .registroParecido)

        // Otra compra de la misma tienda, con otro total: no avisa.
        var otra = Self.filaLaptop
        otra.originalAmount = 5_000
        otra.monthlyAmount = 500
        otra.principal = nil
        otra.interest = nil
        let distinta = Self.conciliar([Self.tabla(0, otra, compra: Self.dia(2026, 9, 14))], anteriores: [Self.laptop])
        #expect(distinta.propuestas[0] != nil && distinta.propuestas[0]?.aviso == nil)
    }

    @Test("Una compra de antes del último ajuste de saldo avisa: el ajuste ya puede incluirla")
    func antesDelAjuste() {
        func aviso(_ ajuste: Date) -> ConciliadorTarjeta.CompraPropuesta.Aviso? {
            Self.conciliar([Self.tabla(0, Self.filaLaptop, compra: Self.dia(2026, 9, 14))],
                           contexto: .init(cuentaDesde: Self.dia(2026, 1, 1), ultimoAjuste: ajuste, propone: true)).propuestas[0]?.aviso
        }
        #expect(aviso(Self.dia(2026, 10, 1)) == .antesDelSaldo)
        #expect(aviso(Self.dia(2026, 9, 1)) == nil)
    }

    /// Lo que arma el modelo cuando el banco lista «ELECTRO ANDINA» por el capital: la fila de la tabla entra por él.
    private static func porElCapital(_ id: Int) -> ConciliadorMotor.FilaBanco {
        let f = tabla(id, filaLaptop, compra: dia(2026, 9, 14))
        return .init(id: id, fecha: f.fecha, monto: -tercera.capital, nombre: f.nombre, crudo: f.crudo, moneda: f.moneda,
                     cuota: f.cuota)
    }

    // Mutante: no quitar la fila de intereses → 51.74 se cuenta con la compra y otra vez como gasto, y «cuadra».
    @Test("El interés que el banco lista aparte va con la compra completa, y con «Solo esta cuota» vuelve a faltar")
    func interesAparteDeUnaCompraQueFalta() {
        let r = Self.conciliar([Self.porElCapital(0), Self.texto(1, Self.dia(2026, 11, 20), -Self.tercera.interes, "INTERESES")])
        #expect(Set(r.faltan.map(\.id)) == [0, 1])
        let completa = ConciliadorMotor.sinInteresesIncluidos(r, comprasCompletas: [0])
        #expect(completa.faltan.map(\.id) == [0])
        let final = ConciliadorMotor.saldoFinal(completa, faltasMarcadas: [0], montosCorregidos: [], soloMovidos: [],
                                                comprasCompletas: [0])
        #expect(ConciliadorMotor.cuadra(final, completa.propuestas[0]?.montoEnYala ?? 0))
        #expect(ConciliadorMotor.cuadra(final, ConciliadorMotor.saldoBanco(completa, comprasCompletas: [0])))
        #expect(ConciliadorMotor.sinInteresesIncluidos(r, comprasCompletas: []) == r)
    }

    // Mutante: buscar la fila de interés solo por el monto → desaparece el café.
    @Test("Un gasto del mismo monto que el interés no se quita")
    func unCafeNoEsUnInteres() {
        let r = Self.conciliar([Self.porElCapital(0), Self.texto(1, Self.dia(2026, 11, 3), -Self.tercera.interes, "CAFE DEL PARQUE")])
        #expect(ConciliadorMotor.sinInteresesIncluidos(r, comprasCompletas: [0]) == r)
    }

    @Test("Una sola fila con el interés de dos cuotas se queda con el de la que no se guarda completa")
    func interesesJuntos() {
        let otra = VisionInstallment(merchant: "VIAJES HORIZONTE", originalAmount: 1_000, current: 2, total: 6, principal: 160,
                                     interest: 28.26, monthlyAmount: 188.26)
        let leida = Self.tabla(1, otra, compra: Self.dia(2026, 10, 1))
        let viajes = leida.conMonto(-160)
        let r = Self.conciliar([Self.porElCapital(0), viajes,
                                Self.texto(2, Self.dia(2026, 11, 20), -(Self.tercera.interes + 28.26), "INTERESES")])
        let una = ConciliadorMotor.sinInteresesIncluidos(r, comprasCompletas: [0])
        let queda = una.faltan.first { $0.id == 2 }?.monto ?? 0
        #expect(abs(queda + 28.26) < 0.005)
        #expect(ConciliadorMotor.cuadra(una.saldoBanco, r.saldoBanco + Self.tercera.interes))
        #expect(!ConciliadorMotor.sinInteresesIncluidos(r, comprasCompletas: [0, 1]).faltan.contains { $0.id == 2 })
    }

    // MARK: - Lo que no cambia

    @Test("Sin cuotas en el estado de cuenta, el resultado es el mismo con y sin lo nuevo")
    func sinCuotasIgual() {
        let banco = [Self.texto(0, Self.dia(2026, 11, 1), -32.80, "FARMACIA SAN JUAN"),
                     Self.texto(1, Self.dia(2026, 11, 14), -14.50, "CAFE DEL PARQUE")]
        let yala = [Self.registro("f", Self.dia(2026, 11, 1), -32.80, "Farmacia San Juan")]
        let antes = Self.conciliar(banco, yala, contexto: .init())
        #expect(Self.conciliar(banco, yala, contexto: .init(historial: yala, cuentaDesde: Self.dia(2026, 1, 1), propone: true))
                == antes)
        #expect(antes.faltan.map(\.id) == [1])
    }

    @Test("«INTERES CUOTA 03/12» falta como un gasto, sin proponer una compra que no existe")
    func elInteresNoEsUnaCompra() {
        let r = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 20), -51.74, "INTERES CUOTA 03/12")])
        #expect(r.faltan.map(\.id) == [0])
        #expect(r.propuestas.isEmpty)
    }

    @Test("Fuera de una tarjeta no se propone nada")
    func soloEnTarjetas() {
        let r = Self.conciliar([Self.texto(0, Self.dia(2026, 11, 12), -100, "MUEBLES NOGAL CUOTA 03/12")], contexto: .init())
        #expect(r.faltan.map(\.id) == [0])
        #expect(r.propuestas.isEmpty)
    }
}
