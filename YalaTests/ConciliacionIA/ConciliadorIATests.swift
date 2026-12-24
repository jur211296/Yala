//
//  ConciliadorIATests.swift
//  YalaTests
//
//  La segunda pasada con IA del conciliador (YAL-712): que solo viajen sobrantes, qué se acepta de lo que contesta y que un
//  fallo, una espera larga o la falta de permiso no paren la conciliación. Datos inventados, sin red.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct ConciliadorIATests {

    typealias T = ConciliacionIAMotorTests

    /// Un pan que cuadró, un cobro sin nombre conocido, un kiosko sin pareja posible y un taxi de otro monto.
    private static func base() -> ConciliadorMotor.Resultado {
        T.conciliar([T.b(1, 5, -10, "PANADERIA SECRETA"), T.b(2, 11, -52, "DLX SERVICIOS"), T.b(3, 20, -7, "KIOSKO")],
                    [T.y("pan", 5, -10, "Panaderia"), T.y("luna", 10, -48.5, "Trattoria Luna"), T.y("taxi", 25, -25, "Taxi")])
    }

    private static func peticion(_ r: ConciliadorMotor.Resultado) -> ConciliadorIA.Peticion? {
        ConciliadorIA.peticion(r, moneda: "PEN", detalle: { id in
            id == "luna" ? .init(categoria: "Restaurantes", nota: "cena | con\nAna") : .init()
        }, calendar: T.calendario)
    }

    // MARK: - Qué viaja

    /// Mutante: mandar `coinciden` o todo `faltan` → aparecen la panadería o el kiosko.
    @Test func soloViajanSobrantesQueSePuedenComparar() throws {
        let texto = try #require(Self.peticion(Self.base())).usuario
        #expect(texto.contains("- b2 | 2026-11-11 Wed | -52.00 | DLX SERVICIOS"))
        #expect(texto.contains("- luna | 2026-11-10 Tue | -48.50 | Trattoria Luna | Restaurantes | cena con Ana"))
        for fuera in ["PANADERIA", "Panaderia", "KIOSKO", "Taxi", "- b1", "- b3"] { #expect(!texto.contains(fuera)) }
    }

    @Test func sinNadaQueCompararNoHayPeticion() {
        #expect(Self.peticion(T.conciliar([T.b(1, 5, -10, "PAN")], [T.y("a", 5, -10, "Pan")])) == nil)
        #expect(Self.peticion(T.conciliar([T.b(1, 5, -10, "PAN")], [T.y("a", 25, -90, "Cine")])) == nil)
    }

    /// La IA revisa también lo que sospecha la app: las reglas se pueden equivocar. Lo del mes anterior, no.
    /// Mutante: mandar `resultado` en vez de `paraLaIA` → no viaja.
    @Test func lasSospechasDeLaAppTambienViajan() throws {
        let r = T.conciliar([T.b(1, 9, -84.9, "SUPERMERCADO CENTRAL"), T.b(2, 2, -40, "SOL")],
                            [T.y("a", 6, -84.9, "Compras de la semana")], previos: [T.y("oct", -1, -40, "Cena")])
        #expect(r.posibles.count == 2)
        let texto = try #require(Self.peticion(r)).usuario
        #expect(texto.contains("- b1 ") && texto.contains("- a "))
        #expect(!texto.contains("Cena") && !texto.contains("- b2 "))
    }

    // MARK: - Qué se acepta

    private static func respuesta(_ json: String) throws -> ConciliadorIA.Respuesta {
        try JSONDecoder().decode(ConciliadorIA.Respuesta.self, from: Data(json.utf8))
    }

    /// Mutante: `confianzaMinima = 0` → se pregunta con 0,3.
    @Test func laConfianzaBajaNoPregunta() throws {
        let baja = try Self.respuesta(#"{"pairs":[{"bank_id":"b2","yala_id":"luna","confidence":0.3,"reason":"merchant_alias"}]}"#)
        #expect(ConciliadorIA.aplicar(baja, a: Self.base(), calendar: T.calendario) == Self.base())
        let alta = try Self.respuesta(#"{"pairs":[{"bank_id":"b2","yala_id":"luna","confidence":0.9,"reason":"exchange_rate"}]}"#)
        let r = ConciliadorIA.aplicar(alta, a: Self.base(), calendar: T.calendario)
        #expect(r.posibles.map(\.yala.id) == ["luna"])
        #expect(r.posibles.first?.motivo.porTipoDeCambio == true)
    }

    /// `RAPPI*` con otro monto es una sospecha de la app: si la IA dice que no, no se pregunta. Un monto idéntico, sí.
    /// Mutante: no devolver los iguales → se pierde la 1; no apartar las sospechas → queda la 2.
    @Test func laIAMandaSobreLasSospechasSalvoMontoIdentico() {
        let r = T.conciliar([T.b(1, 9, -84.9, "SUPERMERCADO CENTRAL"), T.b(2, 11, -52, "RAPPI*1187")],
                            [T.y("a", 6, -84.9, "Compras de la semana"), T.y("z", 10, -48.5, "Zapatos")])
        #expect(r.posibles.map(\.banco.id) == [1, 2])
        let despues = ConciliadorIA.aplicar(.init(pairs: []), a: r, calendar: T.calendario)
        #expect(despues.posibles.map(\.banco.id) == [1])
        #expect(despues.faltan.map(\.id) == [2])
        #expect(despues.soloEnYala.map(\.id) == ["z"])
    }

    /// La IA usa las compras para otro cobro de otro monto: el idéntico se sigue preguntando.
    /// Mutante: aplicar antes los pares de la IA → el 1 sale como nuevo y se duplica.
    @Test func unMontoIdenticoNoPierdeSuRegistro() {
        let r = T.conciliar([T.b(1, 9, -84.9, "SUPERMERCADO CENTRAL"), T.b(2, 9, -80, "RAPPI*1187")],
                            [T.y("a", 6, -84.9, "Compras de la semana")])
        let par = ConciliadorIA.Par(bankID: "b2", yalaID: "a", confidence: 0.7, reason: "tip_or_adjustment")
        let despues = ConciliadorIA.aplicar(.init(pairs: [par]), a: r, calendar: T.calendario)
        #expect(despues.posibles.map(\.banco.id) == [1])
        #expect(despues.faltan.map(\.id) == [2])
    }

    /// Entre dos registros idénticos, elige la IA. Mutante: aplicar antes las sospechas → gana el más cercano.
    @Test func entreDosIdenticosEligeLaIA() {
        let r = T.conciliar([T.b(1, 9, -25, "IZIPAY*LAVA RAPIDO")],
                            [T.y("cine", 6, -25, "Entradas"), T.y("lava", 5, -25, "Ropa limpia")])
        #expect(r.posibles.map(\.yala.id) == ["cine"])
        let par = ConciliadorIA.Par(bankID: "b1", yalaID: "lava", confidence: 0.9, reason: "merchant_alias")
        #expect(ConciliadorIA.aplicar(.init(pairs: [par]), a: r, calendar: T.calendario).posibles.map(\.yala.id) == ["lava"])
    }

    /// La IA cruza dos pares idénticos y calla el otro: se pregunta por lo que queda libre.
    /// Mutante: quitar `preguntandoIguales` de `aplicar` → el 2 sale como nuevo con «cena» libre.
    @Test func siLaIACruzaDosIdenticosSePreguntaElOtro() {
        let r = T.conciliar([T.b(1, 9, -25, "IZIPAY*UNO"), T.b(2, 9, -25, "IZIPAY*DOS")],
                            [T.y("cena", 6, -25, "Cena"), T.y("cine", 6, -25, "Cine")])
        let par = ConciliadorIA.Par(bankID: "b1", yalaID: "cine", confidence: 0.9, reason: "merchant_alias")
        let despues = ConciliadorIA.aplicar(.init(pairs: [par]), a: r, calendar: T.calendario)
        #expect(Set(despues.posibles.map { "\($0.banco.id)=\($0.yala.id)" }) == ["1=cine", "2=cena"])
        #expect(despues.faltan.isEmpty)
    }

    /// Lo que no cupo en la petición no lo descartó la IA. Mutante: no mirar `bancoVisto` → se pierde.
    @Test func loQueLaIANoVioSeSiguePreguntando() {
        let muchos = (1...ConciliadorIA.maxFilas).map { T.b($0, 10, -100 - Double($0) / 2, "TIENDA \($0)") }
        let r = T.conciliar(muchos + [T.b(99, 28, -52, "RAPPI*1187")],
                            [T.y("grande", 9, -115.25, "Muebles"), T.y("luna", 27, -48.5, "Trattoria Luna")])
        #expect(r.posibles.map(\.banco.id) == [99])
        #expect(!ConciliadorIA.sobrantes(ConciliadorIA.paraLaIA(r), calendar: T.calendario).banco.contains { $0.id == 99 })
        let despues = ConciliadorIA.aplicar(.init(pairs: []), a: r, calendar: T.calendario)
        #expect(despues.posibles.map(\.banco.id) == [99])
    }

    /// Dos candidatos que las reglas no distinguen: elige la IA.
    @Test func laIADecideEntreDosCandidatos() {
        let r = T.conciliar([T.b(1, 11, -52, "RAPPI*1187")], [T.y("a", 10, -48.5, "Trattoria Luna"), T.y("b", 10, -50, "Zapatos")])
        #expect(r.posibles.isEmpty)
        let par = ConciliadorIA.Par(bankID: "b1", yalaID: "a", confidence: 0.9, reason: "tip_or_adjustment")
        #expect(ConciliadorIA.aplicar(.init(pairs: [par]), a: r, calendar: T.calendario).posibles.map(\.yala.id) == ["a"])
    }

    @Test(arguments: ["x2", "2", "b", "b99", ""])
    func unIdInventadoNoHaceNada(_ id: String) throws {
        let r = try Self.respuesta(#"{"pairs":[{"bank_id":"\#(id)","yala_id":"luna","confidence":1,"reason":"merchant_alias"}]}"#)
        #expect(ConciliadorIA.aplicar(r, a: Self.base(), calendar: T.calendario) == Self.base())
    }

    // MARK: - El servicio

    private func conServicio(_ permiso: ConciliadorIAServicio.Permiso, _ transporte: @escaping @MainActor (ConciliadorIA.Peticion) async throws
        -> ConciliadorIA.Respuesta, _ cuerpo: () async -> Void) async {
        let antes = (ConciliadorIAServicio.permisoActual, ConciliadorIAServicio.transporte)
        defer { (ConciliadorIAServicio.permisoActual, ConciliadorIAServicio.transporte) = antes }
        ConciliadorIAServicio.permisoActual = { permiso }
        ConciliadorIAServicio.transporte = transporte
        await cuerpo()
    }

    private static let vacia = ConciliadorIA.Peticion(sistema: "", usuario: "")

    /// En la cuenta de Yala basta el permiso general; en iCloud hace falta el del conciliador.
    /// Mutante: ignorar `enLaNube` → en iCloud viajan registros sin haberlo dicho.
    @Test func cuandoHacePermiso() {
        typealias S = ConciliadorIAServicio
        #expect(S.permiso(general: true, enLaNube: true, propio: false) == .concedido)
        #expect(S.permiso(general: true, enLaNube: false, propio: false) == .falta)
        #expect(S.permiso(general: true, enLaNube: false, propio: true) == .concedido)
        #expect(S.permiso(general: false, enLaNube: true, propio: true) == .no)
    }

    @Test func aceptarYRetirarElPermiso() {
        let antes = ConciliadorIAServicio.almacen
        defer { ConciliadorIAServicio.almacen = antes }
        ConciliadorIAServicio.almacen = makeIsolatedDefaults()
        let clave = ConciliadorIAServicio.clavePermiso
        ConciliadorIAServicio.aceptarPermiso()
        #expect(ConciliadorIAServicio.almacen.bool(forKey: clave))
        ConciliadorIAServicio.retirarPermiso()
        #expect(!ConciliadorIAServicio.almacen.bool(forKey: clave))
    }

    /// Mutante: quitar el `guard` del permiso → se llama.
    @Test(arguments: [ConciliadorIAServicio.Permiso.falta, .no])
    func sinPermisoNoSeLlama(_ permiso: ConciliadorIAServicio.Permiso) async {
        var llamadas = 0
        await conServicio(permiso, { _ in llamadas += 1; return .init(pairs: []) }) {
            #expect(await ConciliadorIAServicio.pares(Self.vacia) == nil)
        }
        #expect(llamadas == 0)
    }

    @Test func siFallaDevuelveNil() async {
        await conServicio(.concedido, { _ in throw ConciliadorIAServicio.Fallo.sinRespuesta }) {
            #expect(await ConciliadorIAServicio.pares(Self.vacia) == nil)
        }
    }

    /// Una IA que no contesta y no atiende a la cancelación no retiene los resultados.
    /// Mutante: esperar a la llamada en vez de a la carrera → el test no termina.
    @Test(.timeLimit(.minutes(1))) func siTardaSigueSinElla() async {
        let (nunca, suelta) = AsyncStream<Void>.makeStream()
        await conServicio(.concedido, { _ in
            await Task.detached { for await _ in nunca {} }.value
            return .init(pairs: [])
        }) {
            #expect(await ConciliadorIAServicio.pares(Self.vacia, espera: .milliseconds(20)) == nil)
        }
        suelta.finish()
    }

    @Test func siContestaATiempoLlega() async {
        let par = ConciliadorIA.Par(bankID: "b2", yalaID: "luna", confidence: 0.9, reason: "merchant_alias")
        await conServicio(.concedido, { _ in .init(pairs: [par]) }) {
            #expect(await ConciliadorIAServicio.pares(Self.vacia) == .init(pairs: [par]))
        }
    }
}
