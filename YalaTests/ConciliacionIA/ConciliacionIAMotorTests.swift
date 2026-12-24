//
//  ConciliacionIAMotorTests.swift
//  YalaTests
//
//  «¿Son el mismo gasto?» (YAL-712) en el motor: la liquidación del banco con un fin de semana en medio, los pares que se
//  preguntan sin IA, los que propone la IA y qué hace cada respuesta con las listas y los saldos. Datos inventados.
//

import Foundation
import Testing

@testable import Yala

struct ConciliacionIAMotorTests {

    typealias Motor = ConciliadorMotor

    static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    /// Noviembre de 2026: el 6 es viernes, el 9 lunes, el 1 domingo.
    static func dia(_ d: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 11, day: d, hour: 12)) ?? .distantPast
    }

    static func b(_ id: Int, _ d: Int, _ monto: Double, _ crudo: String, nombre: String? = nil) -> Motor.FilaBanco {
        .init(id: id, fecha: dia(d), monto: monto, nombre: nombre ?? crudo, crudo: crudo, moneda: nil)
    }

    static func y(_ id: String, _ d: Int, _ monto: Double, _ nombre: String, ajuste: Bool = false) -> Motor.RegistroYala {
        .init(id: id, fecha: dia(d), monto: monto, nombre: nombre, esAjuste: ajuste)
    }

    static func conciliar(_ banco: [Motor.FilaBanco], _ yala: [Motor.RegistroYala], previos: [Motor.RegistroYala] = [],
                          inicial: Double = 0) -> Motor.Resultado {
        Motor.conciliar(banco: banco, yala: yala, mes: ConciliadorLogica.mes(de: dia(1), calendar: calendario),
                        monedaCuenta: "PEN", saldoInicial: inicial, previos: previos, calendar: calendario)
    }

    static func responder(_ dichas: [(Int, String, Motor.Respuesta)], _ r: Motor.Resultado) -> Motor.Resultado {
        Motor.responder(Dictionary(uniqueKeysWithValues: dichas.map { (.init(banco: $0.0, yala: $0.1), $0.2) }), en: r,
                        calendar: calendario)
    }

    // MARK: - La ventana de liquidación

    /// Viernes → lunes con el mismo nombre es obvio: coincide sin preguntar ni llamar a la IA.
    /// Mutante: `diasLiquidacion = 2` → falta.
    @Test func delViernesAlLunesCoincide() {
        let r = Self.conciliar([Self.b(1, 9, -84.9, "WONG BENAVIDES")], [Self.y("a", 6, -84.9, "Wong")])
        #expect(r.coinciden.map(\.banco.id) == [1])
        #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty && r.posibles.isEmpty)
    }

    /// De martes a viernes no hay fin de semana que lo explique (puede ser un feriado): se pregunta.
    /// Mutante: quitar `diasHabiles` → coincide solo.
    @Test func tresDiasHabilesSePreguntan() {
        let r = Self.conciliar([Self.b(1, 6, -30, "GRIFO")], [Self.y("a", 3, -30, "Grifo")])
        #expect(r.coinciden.isEmpty)
        #expect(r.posibles.map(\.banco.id) == [1])
        #expect(r.posibles.first?.motivo == .init(dias: 3, otroNombre: false, intermediario: false, deMas: 0))
    }

    /// Lo que la persona enlazó otro mes vale como nombre, con el mismo monto. Con otro monto se sigue preguntando.
    /// Mutante: quitar `yaEnlazados` → se pregunta otra vez.
    @Test func loYaEnlazadoNoSeVuelveAPreguntar() {
        let pelo = UUID()
        var banco = Self.b(1, 9, -60, "IZIPAY*ESTUDIO 21")
        banco.subcategoriaAprendida = pelo
        var corte = Self.y("a", 6, -60, "Corte de pelo")
        corte.subcategoria = pelo
        #expect(Self.conciliar([banco], [corte]).coinciden.map(\.banco.id) == [1])
        var conPropina = Self.y("a", 6, -55, "Corte de pelo")
        conPropina.subcategoria = pelo
        #expect(Self.conciliar([banco], [conPropina]).posibles.map(\.banco.id) == [1])
        corte.subcategoria = UUID()
        #expect(Self.conciliar([banco], [corte]).posibles.map(\.banco.id) == [1])
    }

    /// Seis días ya no es liquidación. Mutante: `diasLiquidacion = 6` → se pregunta.
    @Test func seisDiasDespuesFalta() {
        let r = Self.conciliar([Self.b(1, 12, -30, "GRIFO")], [Self.y("a", 6, -30, "Grifo")])
        #expect(r.faltan.map(\.id) == [1])
        #expect(r.soloEnYala.map(\.id) == ["a"])
        #expect(r.posibles.isEmpty)
    }

    /// Dos cafés iguales, viernes y lunes, y uno solo en Yala: el del viernes se queda con su par y el del lunes falta.
    /// Mutante: hacer la liquidación antes que la pasada 1 → se cruza.
    @Test func dosComprasIgualesNoSeCruzan() {
        let r = Self.conciliar([Self.b(1, 6, -14.5, "CAFE DEL PARQUE"), Self.b(2, 9, -14.5, "CAFE DEL PARQUE")],
                               [Self.y("a", 6, -14.5, "Café del Parque")])
        #expect(r.coinciden.map(\.banco.id) == [1])
        #expect(r.faltan.map(\.id) == [2])
        #expect(r.posibles.isEmpty)
    }

    /// Dos registros iguales para un cobro: no se elige solo, se pregunta por el más cercano.
    /// Mutante: quitar el `count == 1` → coincide solo.
    @Test func conDosParejasPosiblesSePregunta() {
        let r = Self.conciliar([Self.b(1, 9, -20, "TAXI SUR")], [Self.y("vie", 6, -20, "Taxi"), Self.y("jue", 5, -20, "Taxi")])
        #expect(r.coinciden.isEmpty)
        #expect(r.posibles.map(\.yala.id) == ["vie"])
        #expect(r.soloEnYala.map(\.id) == ["jue"])
    }

    // MARK: - Lo que se pregunta sin IA

    /// Viernes → lunes con otro nombre. Mutante: exigir nombre parecido → falta.
    @Test func otroNombreTrasElFinDeSemanaSePregunta() {
        let r = Self.conciliar([Self.b(1, 9, -84.9, "SUPERMERCADO CENTRAL")], [Self.y("a", 6, -84.9, "Compras de la semana")])
        #expect(r.posibles.map(\.yala.id) == ["a"])
        #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty)
        #expect(r.posibles.first?.motivo.otroNombre == true)
    }

    /// `RAPPI*` frente al restaurante, con propina. Mutante: quitar la rama del intermediario → falta.
    @Test(arguments: ["RAPPI*1187", "NIUBIZ*00412", "IZIPAY*ESTUDIO", "MERCADOPAGO*TIENDA", "Mercado Pago *X"])
    func elIntermediarioConPropinaSePregunta(_ crudo: String) {
        let r = Self.conciliar([Self.b(1, 11, -52, crudo)], [Self.y("a", 10, -48.5, "Trattoria Luna")])
        #expect(r.posibles.map(\.yala.id) == ["a"])
        #expect(r.posibles.first?.motivo.intermediario == true)
        #expect(abs((r.posibles.first?.motivo.deMas ?? 0) - 3.5) < 0.001)
    }

    /// Con dos restaurantes que encajan, el intermediario no dice cuál: queda para la IA.
    @Test func elIntermediarioConDosCandidatosNoSeAdivina() {
        let r = Self.conciliar([Self.b(1, 11, -52, "RAPPI*1187")],
                               [Self.y("a", 10, -48.5, "Trattoria Luna"), Self.y("b", 10, -50, "Chifa Sol")])
        #expect(r.posibles.isEmpty)
        #expect(r.faltan.map(\.id) == [1])
    }

    /// Un monto que varía demasiado, un signo contrario o un ajuste de saldo no se preguntan.
    @Test func loQueNoSePuedePreguntar() {
        let banco = Self.b(1, 11, -52, "RAPPI*1187")
        #expect(!Motor.sePuedePreguntar(banco, Self.y("a", 10, -30, "Trattoria Luna"), calendar: Self.calendario))
        #expect(!Motor.sePuedePreguntar(banco, Self.y("a", 10, 52, "Trattoria Luna"), calendar: Self.calendario))
        #expect(!Motor.sePuedePreguntar(banco, Self.y("a", 10, -52, "Ajuste", ajuste: true), calendar: Self.calendario))
        #expect(!Motor.sePuedePreguntar(banco, Self.y("a", 13, -52, "Trattoria Luna"), calendar: Self.calendario))
        #expect(Motor.sePuedePreguntar(banco, Self.y("a", 6, -48.5, "Trattoria Luna"), calendar: Self.calendario))
    }

    @Test func diasHabiles() {
        #expect(Motor.diasHabiles(de: Self.dia(6), a: Self.dia(9), calendar: Self.calendario) == 1)
        #expect(Motor.diasHabiles(de: Self.dia(3), a: Self.dia(6), calendar: Self.calendario) == 3)
        #expect(Motor.diasHabiles(de: Self.dia(9), a: Self.dia(6), calendar: Self.calendario) == 1)
    }

    // MARK: - Lo que propone la IA

    /// Mutante: no comprobar que el id está entre los sobrantes → se rompe una pareja que ya cuadró.
    @Test func laIASoloMueveSobrantes() {
        let base = Self.conciliar(
            [Self.b(1, 5, -10, "PAN"), Self.b(2, 11, -52, "DLX SERVICIOS"), Self.b(3, 20, -7, "KIOSKO")],
            [Self.y("pan", 5, -10, "Pan"), Self.y("luna", 10, -48.5, "Trattoria Luna")])
        #expect(base.faltan.map(\.id) == [2, 3])
        let r = Motor.proponiendo([.init(banco: 1, yala: "luna"), .init(banco: 2, yala: "pan"), .init(banco: 9, yala: "luna"),
                                   .init(banco: 3, yala: "luna"), .init(banco: 2, yala: "luna", porTipoDeCambio: true),
                                   .init(banco: 2, yala: "luna")],
                                  en: base, calendar: Self.calendario)
        #expect(r.posibles.map { "\($0.banco.id)=\($0.yala.id)" } == ["2=luna"])
        #expect(r.posibles.first?.motivo.porTipoDeCambio == true)
        #expect(r.faltan.map(\.id) == [3])
        #expect(r.soloEnYala.isEmpty)
        #expect(r.coinciden == base.coinciden)
        #expect(r.saldoBanco == base.saldoBanco && r.saldoYala == base.saldoYala)
    }

    // MARK: - Las respuestas

    static func conPropina() -> Motor.Resultado {
        conciliar([b(1, 11, -52, "RAPPI*1187"), b(2, 20, -7, "KIOSKO")], [y("a", 10, -48.5, "Trattoria Luna")], inicial: 100)
    }

    /// Sin contestar, no falta ni está solo en Yala, y la pantalla no dice «cuadra».
    @Test func sinContestarNoSeDuplica() {
        let r = Self.conPropina()
        #expect(r.faltan.map(\.id) == [2])
        #expect(r.soloEnYala.isEmpty)
        #expect(r.comparados == 2)
        #expect(!r.cuadraSinCambios)
    }

    /// Mutante: no sumar la diferencia a `saldoYala` → no cuadra.
    @Test func siEsElMismoTomaElMontoDelBancoYCuadra() {
        let r = Self.responder([(1, "a", .esElMismo)], Self.conPropina())
        #expect(r.posibles.isEmpty)
        #expect(r.coinciden.map(\.banco.id) == [1])
        #expect(r.coinciden.first?.otroNombre == true)
        #expect(r.coinciden.first?.tomaMontoDelBanco == true)
        let final = Motor.saldoFinal(r, faltasMarcadas: [2], montosCorregidos: [], soloMovidos: [])
        #expect(Motor.cuadra(final, r.saldoBanco))
        #expect(abs(r.saldoBanco - 41) < 0.001)
    }

    /// Con el mismo monto no hay nada que cambiar en el registro.
    @Test func siEsElMismoConMontoIgualNoCambiaNada() {
        let base = Self.conciliar([Self.b(1, 9, -60, "IZIPAY*X")], [Self.y("a", 6, -60, "Corte de pelo")])
        let r = Self.responder([(1, base.posibles[0].yala.id, .esElMismo)], base)
        #expect(r.coinciden.first?.tomaMontoDelBanco == false)
        #expect(r.saldoYala == base.saldoYala)
        #expect(r.cuadraSinCambios)
    }

    /// Mutante: no devolver el registro a «solo en Yala» → desaparece.
    @Test func aparteLoDejaComoNuevo() {
        let r = Self.responder([(1, "a", .aparte)], Self.conPropina())
        #expect(r.faltan.map(\.id) == [1, 2])
        #expect(r.soloEnYala.map(\.id) == ["a"])
        #expect(r.coinciden.isEmpty && r.posibles.isEmpty)
    }

    /// Dos taxis iguales: «No» al del viernes pregunta por el del jueves, y solo el segundo «No» lo da por nuevo.
    /// Mutante: quitar `siguiente` → al primer «No» falta, y se registra un tercer taxi.
    @Test func trasUnNoPreguntaPorElOtroRegistroIgual() {
        let base = Self.conciliar([Self.b(1, 9, -20, "TAXI SUR")],
                                  [Self.y("vie", 6, -20, "Taxi"), Self.y("jue", 5, -20, "Taxi")])
        let uno = Self.responder([(1, "vie", .aparte)], base)
        #expect(uno.posibles.map(\.yala.id) == ["jue"])
        #expect(uno.faltan.isEmpty)
        #expect(uno.soloEnYala.map(\.id) == ["vie"])
        let si = Self.responder([(1, "vie", .aparte), (1, "jue", .esElMismo)], base)
        #expect(si.coinciden.map(\.yala.id) == ["jue"] && si.faltan.isEmpty)
        let no = Self.responder([(1, "vie", .aparte), (1, "jue", .aparte)], base)
        #expect(no.faltan.map(\.id) == [1])
        #expect(Set(no.soloEnYala.map(\.id)) == ["vie", "jue"])
    }

    /// Dos cobros y dos registros iguales, preguntados al revés: soltar el segundo vuelve a preguntar por el primero.
    /// Mutante: mirar solo el cobro contestado → el 1 sale como nuevo con «Cine» libre.
    @Test func losParesCruzadosSeDescruzan() {
        let base = Self.conciliar([Self.b(1, 9, -25, "IZIPAY*UNO"), Self.b(2, 9, -25, "IZIPAY*DOS")],
                                  [Self.y("cena", 6, -25, "Cena"), Self.y("cine", 6, -25, "Cine")])
        #expect(base.posibles.map { "\($0.banco.id)=\($0.yala.id)" } == ["1=cena", "2=cine"])
        let dos = Self.responder([(1, "cena", .aparte), (2, "cine", .aparte)], base)
        #expect(Set(dos.posibles.map { "\($0.banco.id)=\($0.yala.id)" }) == ["1=cine", "2=cena"])
        #expect(dos.faltan.isEmpty && dos.soloEnYala.isEmpty)
        let fin = Self.responder([(1, "cena", .aparte), (2, "cine", .aparte), (1, "cine", .esElMismo),
                                  (2, "cena", .esElMismo)], base)
        #expect(fin.coinciden.count == 2 && fin.faltan.isEmpty && fin.posibles.isEmpty)
        #expect(Motor.cuadra(fin.saldoYala, fin.saldoBanco))
    }

    /// «No» a uno del mes anterior pregunta por el otro, y los saldos no se mueven hasta el final.
    @Test func dosDelMesAnteriorSePreguntanLosDos() {
        let base = Self.conciliar([Self.b(1, 2, -20, "TAXI SUR")], [],
                                  previos: [Self.y("oct30", -1, -20, "Taxi"), Self.y("oct29", -2, -20, "Taxi")], inicial: 500)
        let uno = Self.responder([(1, "oct30", .aparte)], base)
        #expect(uno.posibles.map(\.yala.id) == ["oct29"] && uno.faltan.isEmpty)
        #expect(abs(uno.saldoBanco - 500) < 0.001)
        let dos = Self.responder([(1, "oct30", .aparte), (1, "oct29", .aparte)], base)
        #expect(dos.faltan.map(\.id) == [1])
        #expect(abs(dos.saldoBanco - 480) < 0.001)
    }

    @Test func deshacerEsQuitarLaRespuesta() {
        let base = Self.conPropina()
        #expect(Self.responder([], base) == base)
        #expect(Self.responder([(99, "a", .aparte)], base) == base)
    }

    // MARK: - El borde del mes

    /// Pagado el viernes 30 de octubre y asentado el lunes 2 de noviembre: ya está en el saldo inicial. Se pregunta y, si es
    /// el mismo, el banco no lo suma otra vez. Mutante: no tocar `saldoBanco` → no cuadra por 40.
    @Test func loDelMesAnteriorSePreguntaYNoCuentaDosVeces() {
        let previo = Self.y("oct", -1, -40, "Cena")
        let base = Self.conciliar([Self.b(1, 2, -40, "RESTAURANTE SOL")], [], previos: [previo], inicial: 500)
        #expect(base.posibles.first?.previo == true)
        #expect(base.faltan.isEmpty && base.soloEnYala.isEmpty)
        // Sin contestar tampoco cuenta dos veces: «Ajustar» descontaría la cena otra vez.
        #expect(Motor.cuadra(base.saldoYala, base.saldoBanco))
        let si = Self.responder([(1, base.posibles[0].yala.id, .esElMismo)], base)
        #expect(Motor.cuadra(si.saldoYala, si.saldoBanco))
        #expect(abs(si.saldoBanco - 500) < 0.001)
        let no = Self.responder([(1, base.posibles[0].yala.id, .aparte)], base)
        #expect(no.faltan.map(\.id) == [1])
        #expect(no.soloEnYala.isEmpty)
        #expect(Motor.cuadra(Motor.saldoFinal(no, faltasMarcadas: [1], montosCorregidos: [], soloMovidos: []), no.saldoBanco))
    }

    /// La medianoche del día 1 es del período, no del anterior: un registro a esa hora no sale dos veces.
    @Test func laMedianocheDelDiaUnoEsDelPeriodo() {
        let inicio = ConciliadorLogica.mes(de: Self.dia(1), calendar: Self.calendario).start
        let y = Motor.RegistroYala(id: "a", fecha: inicio, monto: -40, nombre: "Cena")
        let r = Self.conciliar([Self.b(1, 4, -40, "RESTAURANTE SOL")], [y], previos: [y])
        #expect(r.posibles.map(\.previo) == [false])
        #expect(Motor.cuadra(r.saldoYala, r.saldoBanco))
    }
}
