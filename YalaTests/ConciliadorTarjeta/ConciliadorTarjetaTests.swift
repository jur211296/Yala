//
//  ConciliadorTarjetaTests.swift
//  YalaTests
//
//  El conciliador en tarjetas de crédito (card YAL-565): el ciclo de corte como período, el reparto de un estado de
//  cuenta en S/ y US$ entre la principal y su línea, las cuotas de compras ya registradas y el pago a la tarjeta. Una
//  cuenta normal tiene que dar lo mismo que antes. Cada regla nueva nombra el mutante que la pone en rojo (ver el PR).
//

import Foundation
import Testing

@testable import Yala

struct ConciliadorTarjetaTests {

    // MARK: - Andamio

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func dia(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s)) ?? .distantPast
    }

    /// El ciclo con corte el 20 que cierra el 20-feb-2027 (febrero de 28 días).
    private static let cicloFebrero = ConciliadorTarjeta.periodo(que: dia(2027, 2, 10), statementDay: 20, paymentDay: 10,
                                                                 calendar: calendario)

    private static func fila(_ id: Int, _ fecha: Date, _ monto: Double, _ nombre: String,
                             moneda: String? = "PEN") -> ConciliadorMotor.FilaBanco {
        ConciliadorMotor.FilaBanco(id: id, fecha: fecha, monto: monto, nombre: nombre, crudo: nombre.uppercased(),
                                   moneda: moneda)
    }

    private static func registro(_ id: String, _ fecha: Date, _ monto: Double, _ nombre: String,
                                 esAjuste: Bool = false,
                                 cuotas: CompraEnCuotasLogic.Terminos? = nil) -> ConciliadorMotor.RegistroYala {
        ConciliadorMotor.RegistroYala(id: id, fecha: fecha, monto: monto, nombre: nombre, esAjuste: esAjuste,
                                      cuotas: cuotas)
    }

    private static func conciliar(_ banco: [ConciliadorMotor.FilaBanco], _ yala: [ConciliadorMotor.RegistroYala],
                                  anteriores: [ConciliadorMotor.RegistroYala] = [], pago: Date? = nil,
                                  inicial: Double = 0) -> ConciliadorMotor.Resultado {
        ConciliadorMotor.conciliar(banco: banco, yala: yala, mes: cicloFebrero, monedaCuenta: "PEN",
                                   saldoInicial: inicial, cuotasAnteriores: anteriores, pagoDelPeriodo: pago,
                                   calendar: calendario)
    }

    /// Un celular de S/ 600 en 6 cuotas sin intereses: S/ 100 cada una.
    private static func celular(_ id: String, fecha: Date, primerPago: Date) -> ConciliadorMotor.RegistroYala {
        registro(id, fecha, -600, "Celular Ripley",
                 cuotas: CompraEnCuotasLogic.Terminos(monto: 600, cuotas: 6, tea: 0, primerPago: primerPago))
    }

    // MARK: - El ciclo

    struct Borde: CustomTestStringConvertible {
        let caso: String
        let fecha: Date
        let entra: Bool
        var testDescription: String { caso }
    }

    // Mutantes: quitar el `-1 s` del final (el 21-feb a medianoche entraría) o empezar en el corte anterior en vez del
    // día siguiente (el 20-ene entraría).
    @Test("Los bordes del ciclo con corte el 20 (febrero de 28 días)", arguments: [
        Borde(caso: "el día de corte a las 23:59 entra", fecha: dia(2027, 2, 20, 23, 59, 59), entra: true),
        Borde(caso: "el día siguiente al corte a medianoche va al ciclo siguiente", fecha: dia(2027, 2, 21, 0), entra: false),
        Borde(caso: "el día siguiente al corte anterior a medianoche entra", fecha: dia(2027, 1, 21, 0), entra: true),
        Borde(caso: "el corte anterior a las 23:59 no entra", fecha: dia(2027, 1, 20, 23, 59, 59), entra: false),
        Borde(caso: "el 28 de febrero no es el corte: va al ciclo de marzo", fecha: dia(2027, 2, 28), entra: false),
    ])
    func bordesDelCiclo(_ borde: Borde) {
        #expect(Self.cicloFebrero.contains(borde.fecha) == borde.entra)
    }

    @Test("Un movimiento del día siguiente al corte cae solo en el ciclo siguiente")
    func elDiaSiguienteEnUnSoloCiclo() {
        let medianoche = Self.dia(2027, 2, 21, 0)
        let siguiente = ConciliadorTarjeta.periodo(que: medianoche, statementDay: 20, calendar: Self.calendario)
        #expect(siguiente.start == medianoche)
        #expect(siguiente.end == Self.dia(2027, 3, 20, 23, 59, 59))
        #expect(!Self.cicloFebrero.contains(medianoche))
    }

    @Test("El ciclo por defecto es el último cerrado: el día de corte, el anterior")
    func cicloPorDefecto() {
        let elDiaDeCorte = ConciliadorTarjeta.periodoPorDefecto(statementDay: 20, ahora: Self.dia(2027, 2, 20, 15),
                                                                calendar: Self.calendario)
        #expect(elDiaDeCorte.end == Self.dia(2027, 1, 20, 23, 59, 59))
        let elDiaSiguiente = ConciliadorTarjeta.periodoPorDefecto(statementDay: 20, ahora: Self.dia(2027, 2, 21, 9),
                                                                  calendar: Self.calendario)
        #expect(elDiaSiguiente == Self.cicloFebrero)
    }

    @Test("Los elegibles: el ciclo en curso y los doce cerrados, seguidos y sin huecos")
    func ciclosElegibles() {
        let ahora = Self.dia(2027, 2, 25)
        let ciclos = ConciliadorTarjeta.periodosElegibles(statementDay: 20, ahora: ahora, calendar: Self.calendario)
        #expect(ciclos.count == 13)
        #expect(ciclos.first?.contains(ahora) == true)
        #expect(ciclos[1] == Self.cicloFebrero)
        for (nuevo, viejo) in zip(ciclos, ciclos.dropFirst()) {
            #expect(viejo.end.addingTimeInterval(1) == nuevo.start)
        }
    }

    @Test("El ajuste va el día de corte a mediodía y la cuota la dice el pago de ese ciclo")
    func ajusteYPago() {
        #expect(ConciliadorTarjeta.fechaDelAjuste(Self.cicloFebrero, calendar: Self.calendario) == Self.dia(2027, 2, 20))
        let pago = ConciliadorTarjeta.pagoDelPeriodo(Self.cicloFebrero, statementDay: 20, paymentDay: 10,
                                                     calendar: Self.calendario)
        #expect(pago == Self.dia(2027, 3, 10, 0))
    }

    @Test("Sin día de corte, el mes calendario de siempre")
    func sinDiaDeCorte() {
        let ahora = Self.dia(2027, 2, 21)
        #expect(ConciliadorTarjeta.periodo(que: ahora, statementDay: nil, calendar: Self.calendario)
                == ConciliadorLogica.mes(de: ahora, calendar: Self.calendario))
        #expect(ConciliadorTarjeta.periodoPorDefecto(statementDay: nil, ahora: ahora, calendar: Self.calendario)
                == ConciliadorLogica.mesPorDefecto(ahora: ahora, calendar: Self.calendario))
        #expect(ConciliadorTarjeta.periodosElegibles(statementDay: nil, ahora: ahora, calendar: Self.calendario)
                == ConciliadorLogica.mesesElegibles(ahora: ahora, calendar: Self.calendario))
        #expect(ConciliadorTarjeta.periodo(que: ahora, statementDay: 31, calendar: Self.calendario)
                == ConciliadorLogica.mes(de: ahora, calendar: Self.calendario))
        #expect(ConciliadorTarjeta.pagoDelPeriodo(Self.cicloFebrero, statementDay: nil, paymentDay: 10) == nil)
    }

    // MARK: - Dos monedas

    private static let soles = ConciliadorTarjeta.Linea(id: UUID(), moneda: "PEN")
    private static let dolares = ConciliadorTarjeta.Linea(id: UUID(), moneda: "USD")

    // Mutante: mandar la fila sin moneda a la última línea en vez de a la principal, o comparar la moneda sin
    // `uppercased` («usd» se quedaría en «otra moneda»).
    @Test("Las filas se reparten por moneda; sin moneda, a la principal; en EUR, a «otra moneda»")
    func repartoPorMoneda() {
        let f = [Self.fila(0, Self.dia(2027, 2, 1), -10, "Wong"),
                 Self.fila(1, Self.dia(2027, 2, 2), -5, "Amazon", moneda: "usd"),
                 Self.fila(2, Self.dia(2027, 2, 3), -7, "Tambo", moneda: nil),
                 Self.fila(3, Self.dia(2027, 2, 4), -9, "Hotel", moneda: "EUR")]
        let reparto = ConciliadorTarjeta.repartir(f, entre: [Self.soles, Self.dolares])
        #expect(reparto.porLinea[Self.soles.id]?.map(\.id) == [0, 2])
        #expect(reparto.porLinea[Self.dolares.id]?.map(\.id) == [1])
        #expect(reparto.otraMoneda.map(\.id) == [3])
    }

    @Test("Un PDF con S/ y US$ da un resultado por línea y cada saldo cuadra con la suma a mano")
    func dosLineasConSuSaldo() {
        let banco = [Self.fila(0, Self.dia(2027, 2, 1), -120.40, "Wong"),
                     Self.fila(1, Self.dia(2027, 2, 5), -64.50, "Restaurante"),
                     Self.fila(2, Self.dia(2027, 2, 3), -45.99, "Amazon", moneda: "USD"),
                     Self.fila(3, Self.dia(2027, 2, 9), -10.99, "Spotify", moneda: "USD"),
                     Self.fila(4, Self.dia(2027, 2, 9), -30, "Hotel", moneda: "EUR")]
        let entradas = [
            ConciliadorTarjeta.EntradaLinea(linea: Self.soles, yala: [Self.registro("s1", Self.dia(2027, 2, 1), -120.40, "Wong")],
                                            saldoInicial: -300),
            ConciliadorTarjeta.EntradaLinea(linea: Self.dolares,
                                            yala: [Self.registro("d1", Self.dia(2027, 2, 3), -45.99, "Amazon")],
                                            saldoInicial: -20),
        ]
        let r = ConciliadorTarjeta.conciliar(banco: banco, entradas: entradas, periodo: Self.cicloFebrero,
                                             calendar: Self.calendario)
        #expect(r.map(\.linea) == [Self.soles, Self.dolares])
        let pen = r[0].resultado, usd = r[1].resultado
        #expect(pen.coinciden.map(\.banco.id) == [0])
        #expect(pen.faltan.map(\.id) == [1])
        #expect(pen.otraMoneda.map(\.id) == [4])
        #expect(ConciliadorMotor.cuadra(pen.saldoBanco, -300 - 120.40 - 64.50))
        #expect(usd.coinciden.map(\.banco.id) == [2])
        #expect(usd.faltan.map(\.id) == [3])
        #expect(usd.otraMoneda.isEmpty)
        #expect(ConciliadorMotor.cuadra(usd.saldoBanco, -20 - 45.99 - 10.99))
        #expect(ConciliadorMotor.cuadra(usd.saldoYala, -20 - 45.99))
    }

    @Test("Un documento en la otra moneda de la tarjeta no abre «otra cuenta»; uno en EUR sí")
    func pantallaConDosMonedas() {
        let r = ConciliadorMotor.Resultado(faltan: [Self.fila(0, Self.dia(2027, 2, 1), -10, "Wong")])
        let usd = ConciliadorLogica.pantalla(desenlace: .completo(registros: 1), monedaDocumento: "USD",
                                             monedasCuenta: ["PEN", "USD"], resultados: [r, r],
                                             seguirConLoLeido: false, aceptaLaCuenta: false)
        #expect(usd != .otraCuenta(monedaDocumento: "USD"))
        let eur = ConciliadorLogica.pantalla(desenlace: .completo(registros: 1), monedaDocumento: "EUR",
                                             monedasCuenta: ["PEN", "USD"], resultados: [r, r],
                                             seguirConLoLeido: false, aceptaLaCuenta: false)
        #expect(eur == .otraCuenta(monedaDocumento: "EUR"))
    }

    // MARK: - Cuotas

    struct Texto: CustomTestStringConvertible {
        let texto: String
        let marca: ConciliadorTarjeta.MarcaDeCuota?
        var testDescription: String { texto }
    }

    @Test("Qué texto es una cuota", arguments: [
        Texto(texto: "CUOTA 02/06 RIPLEY", marca: .init(numero: 2, de: 6)),
        Texto(texto: "Ripley cuota 2 de 6", marca: .init(numero: 2, de: 6)),
        Texto(texto: "SAGA CTA 03/12", marca: .init(numero: 3, de: 12)),
        Texto(texto: "CUOTAS 1-3 OECHSLE", marca: .init(numero: 1, de: 3)),
        Texto(texto: "Compra en cuotas", marca: .init(numero: nil, de: nil)),
        Texto(texto: "PAGO CTA CTE", marca: nil),
        Texto(texto: "12/05 WONG", marca: nil),
        Texto(texto: "Wong", marca: nil),
    ])
    func marcaDeCuota(_ caso: Texto) {
        #expect(ConciliadorTarjeta.marcaDeCuota(caso.texto) == caso.marca)
    }

    // Mutantes: sumar las cuotas registradas al saldo del banco, dejarlas en «faltan», o marcarlas por defecto en el
    // saldo final.
    @Test("La CUOTA 02/06 de una compra registrada sale en «cuotas registradas», desmarcada y fuera del saldo")
    func cuotaDeCompraRegistrada() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 1, 5), primerPago: Self.dia(2027, 2, 10, 0))
        let banco = [Self.fila(0, Self.dia(2027, 2, 12), -100, "CUOTA 02/06 CELULAR RIPLEY"),
                     Self.fila(1, Self.dia(2027, 2, 3), -120.40, "Wong")]
        let yala = [Self.registro("w", Self.dia(2027, 2, 3), -120.40, "Wong")]
        let r = Self.conciliar(banco, yala, anteriores: [compra], pago: Self.dia(2027, 3, 10, 0), inicial: -900)
        #expect(r.cuotasRegistradas.map(\.banco.id) == [0])
        #expect(r.cuotasRegistradas.first?.compra.id == "c")
        #expect(r.cuotasRegistradas.first?.numero == 2)
        #expect(r.cuotasRegistradas.first?.de == 6)
        #expect(r.faltan.isEmpty)
        #expect(r.comparados == 2)
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -900 - 120.40))
        #expect(r.cuadraSinCambios)
        let sinMarcar = ConciliadorMotor.saldoFinal(r, faltasMarcadas: [], montosCorregidos: [], soloMovidos: [])
        #expect(ConciliadorMotor.cuadra(sinMarcar, r.saldoYala))
        let marcada = ConciliadorMotor.saldoFinal(r, faltasMarcadas: [], montosCorregidos: [], soloMovidos: [],
                                                  cuotasMarcadas: [0])
        #expect(ConciliadorMotor.cuadra(marcada, r.saldoYala - 100))
    }

    @Test("Sin número en el texto, la cuota la dice el pago del ciclo")
    func cuotaSinNumero() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 1, 5), primerPago: Self.dia(2027, 2, 10, 0))
        let r = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 12), -100, "Cuota Ripley")], [], anteriores: [compra],
                               pago: Self.dia(2027, 3, 10, 0))
        #expect(r.cuotasRegistradas.first?.numero == 2)
    }

    @Test("Una cuota que no es de ninguna compra: otro número de cuotas, otro monto, o dos compras sin nombre que decida")
    func cuotasQueNoCasan() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 1, 5), primerPago: Self.dia(2027, 2, 10, 0))
        let otroN = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 12), -100, "CUOTA 02/12 CELULAR")], [],
                                   anteriores: [compra])
        #expect(otroN.cuotasRegistradas.isEmpty)
        #expect(otroN.faltan.map(\.id) == [0])
        let otroMonto = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 12), -150, "CUOTA 02/06 CELULAR")], [],
                                       anteriores: [compra])
        #expect(otroMonto.cuotasRegistradas.isEmpty)
        let gemela = Self.registro("g", Self.dia(2027, 1, 7), -600, "Televisor Saga",
                                   cuotas: CompraEnCuotasLogic.Terminos(monto: 600, cuotas: 6, tea: 0,
                                                                        primerPago: Self.dia(2027, 2, 10, 0)))
        let celularSinNombre = Self.registro("c", Self.dia(2027, 1, 5), -600, "Tienda",
                                             cuotas: compra.cuotas)
        let ambigua = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 12), -100, "CUOTA 02/06 COMPRA")], [],
                                     anteriores: [celularSinNombre, gemela])
        #expect(ambigua.cuotasRegistradas.isEmpty)
        #expect(ambigua.faltan.map(\.id) == [0])
    }

    @Test("Una compra en cuotas de este ciclo con su CUOTA 01/06 es una coincidencia «en cuotas» y el saldo cuadra")
    func compraDelCicloConSuPrimeraCuota() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 2, 2), primerPago: Self.dia(2027, 3, 10, 0))
        let r = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 2), -100, "CUOTA 01/06 CELULAR RIPLEY")], [compra],
                               pago: Self.dia(2027, 3, 10, 0), inicial: -50)
        #expect(r.coinciden.map(\.banco.id) == [0])
        #expect(r.coinciden.first?.enCuotas == true)
        #expect(r.soloEnYala.isEmpty)
        #expect(r.montoDistinto.isEmpty)
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -650))
        #expect(r.cuadraSinCambios)
    }

    @Test("Su primera cuota sin la palabra «cuota», con el mismo nombre, tampoco es «monto distinto»")
    func compraDelCicloConCuotaSinMarca() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 2, 2), primerPago: Self.dia(2027, 3, 10, 0))
        let r = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 2), -100, "Celular Ripley")], [compra])
        #expect(r.coinciden.first?.enCuotas == true)
        #expect(r.montoDistinto.isEmpty)
        #expect(r.cuadraSinCambios)
    }

    @Test("Una compra en cuotas de este ciclo sin fila del banco no sale como «solo en Yala» y cuenta en los dos saldos")
    func compraDelCicloSinFila() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 2, 2), primerPago: Self.dia(2027, 4, 10, 0))
        let r = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 3), -20, "Tambo")],
                               [compra, Self.registro("t", Self.dia(2027, 2, 3), -20, "Tambo")])
        #expect(r.soloEnYala.isEmpty)
        #expect(r.comprasEnCuotasSinFila.map(\.id) == ["c"])
        #expect(ConciliadorMotor.cuadra(r.saldoBanco, -620))
        #expect(r.cuadraSinCambios)
    }

    @Test("Si el banco lista la compra entera y además su CUOTA 01/06, la cuota no se cuenta dos veces")
    func compraEnteraYSuCuota() {
        let compra = Self.celular("c", fecha: Self.dia(2027, 2, 2), primerPago: Self.dia(2027, 3, 10, 0))
        let r = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 2), -600, "Celular Ripley"),
                                Self.fila(1, Self.dia(2027, 2, 2), -100, "CUOTA 01/06 CELULAR RIPLEY")], [compra])
        #expect(r.coinciden.map(\.banco.id) == [0])
        #expect(r.coinciden.first?.enCuotas == false)
        #expect(r.cuotasRegistradas.map(\.banco.id) == [1])
        #expect(r.faltan.isEmpty)
        #expect(r.cuadraSinCambios)
    }

    // MARK: - Pagos

    @Test("El pago a la tarjeta coincide con la pata de la transferencia")
    func pagoALaTarjeta() {
        let pata = Self.registro("p", Self.dia(2027, 2, 8), 500, "Pago Visa",
                                 esAjuste: ConciliadorLogica.esAjuste(tipo: TransactionItem.adjustmentTypeTransfer))
        let r = Self.conciliar([Self.fila(0, Self.dia(2027, 2, 9), 500, "PAGO VISA BANCA MOVIL")], [pata])
        #expect(r.coinciden.map(\.banco.id) == [0])
        #expect(r.faltan.isEmpty)
        #expect(r.cuadraSinCambios)
    }

    struct Tipo: CustomTestStringConvertible {
        let tipo: String?
        let esAjuste: Bool
        var testDescription: String { tipo ?? "nil" }
    }

    // Mutante: volver a `tipo != nil` (la transferencia dejaría de emparejarse).
    @Test("Qué no se empareja: el saldo inicial y los ajustes sí; una transferencia no", arguments: [
        Tipo(tipo: nil, esAjuste: false),
        Tipo(tipo: TransactionItem.adjustmentTypeTransfer, esAjuste: false),
        Tipo(tipo: "initial_balance", esAjuste: true),
        Tipo(tipo: "adjustment", esAjuste: true),
        Tipo(tipo: TransactionItem.adjustmentTypeReceivable, esAjuste: true),
    ])
    func queEsAjuste(_ caso: Tipo) {
        #expect(ConciliadorLogica.esAjuste(tipo: caso.tipo) == caso.esAjuste)
    }

    // MARK: - Cuenta normal

    @Test("Sin compras en cuotas, una fila que dice «CUOTA» se compara como siempre y el resultado es el de antes")
    func cuentaNormalIdentica() {
        let banco = [Self.fila(0, Self.dia(2027, 2, 2), -100, "CUOTA 02/06 PRESTAMO"),
                     Self.fila(1, Self.dia(2027, 2, 5), -30, "Tambo"),
                     Self.fila(2, Self.dia(2027, 2, 7), -45, "Wong")]
        let yala = [Self.registro("a", Self.dia(2027, 2, 2), -100, "Préstamo"),
                    Self.registro("b", Self.dia(2027, 2, 7), -44, "Wong"),
                    Self.registro("c", Self.dia(2027, 2, 9), -12, "Taxi")]
        let antes = ConciliadorMotor.conciliar(banco: banco, yala: yala, mes: Self.cicloFebrero, monedaCuenta: "PEN",
                                               saldoInicial: 10, calendar: Self.calendario)
        let ahora = Self.conciliar(banco, yala, pago: Self.dia(2027, 3, 10, 0), inicial: 10)
        #expect(antes == ahora)
        #expect(ahora.coinciden.map(\.banco.id) == [0])
        #expect(ahora.montoDistinto.map(\.banco.id) == [2])
        #expect(ahora.faltan.map(\.id) == [1])
        #expect(ahora.soloEnYala.map(\.id) == ["c"])
        #expect(ahora.cuotasRegistradas.isEmpty)
        #expect(ahora.comprasEnCuotasSinFila.isEmpty)
    }
}
