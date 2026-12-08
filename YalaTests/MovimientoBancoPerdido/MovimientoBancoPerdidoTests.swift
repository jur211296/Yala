//
//  MovimientoBancoPerdidoTests.swift
//  YalaTests
//
//  El movimiento del banco avisado por notificación que nunca llegó a la Bandeja (ticket
//  `2026-12-07-movimiento-banco-perdido-bandeja`, build 4 de 2.3.1). Medido en producción: el correo llegó al gateway,
//  el borrador entró en la cola y se avisó a los DOS teléfonos de la cuenta. Uno lo trajo al despertarse en segundo
//  plano, confirmó la cola —el gateway la vació— y no llegó a subirlo a la nube. El teléfono donde se tocó la
//  notificación preguntó a una cola vacía, buscó 30 s y se rindió sin decir nada.
//
//  Aquí: (1) el camino exacto con dos teléfonos y una cola que se vacía al confirmar, como la de `gateway/src/mail/store.ts`;
//  (2) que el aviso en segundo plano no pase por la cola (el cableado de `AppBootstrapper`); (3) que la Bandeja diga que
//  no llegó en vez de quitar el aviso en silencio.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

private let idDelCorreo = "aaaaaaaa-1068-4aaa-8aaa-aaaaaaaaaaaa"
private let otroCorreo = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"

private func avisoDe10_68USD() throws -> BankEmailDraftDTO {
    let json: [String: Any] = [
        "id": idDelCorreo, "received_at_ms": 1_796_665_760_000, "kind": "expense", "amount": 10.68,
        "currency": "USD", "merchant": "PRUEBA-COMERCIO", "date": "2026-12-07", "bank": "BCP",
    ]
    return try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: json))
}

private func repoSource(_ path: String) throws -> String {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
}

/// La cola de la cuenta en el gateway: lo que se confirma se BORRA (`ackDrafts`), y ningún otro teléfono lo vuelve a ver.
private final class ColaDelGateway {
    var borradores: [BankEmailDraftDTO]
    init(_ borradores: [BankEmailDraftDTO]) { self.borradores = borradores }
    func confirmar(_ ids: [String]) { borradores.removeAll { ids.contains($0.id) } }
}

/// Un teléfono de la cuenta, con su store y su `UserDefaults`. Trae, crea y confirma como
/// `BankEmailDraftService.syncIfNeeded`, pero solo si la política deja preguntar desde ese origen.
@MainActor
private struct Telefono {
    let context: ModelContext
    let defaults: UserDefaults

    init(_ nombre: String) throws {
        context = try makeTestContext(fileID: "MovimientoBancoPerdido/\(nombre)")
        defaults = makeIsolatedDefaults(prefix: "movimiento-banco-perdido-\(nombre)")
    }

    func pregunta(desde origen: AvisoBancoPush.OrigenDeLaPregunta, a cola: ColaDelGateway) {
        guard AvisoBancoPush.traeLaCola(desde: origen) else { return }
        let traidos = cola.borradores
        guard BankEmailDraftService.materialize(traidos, context: context, defaults: defaults) != nil else { return }
        cola.confirmar(traidos.map(\.id))
    }

    func borradoresDelCorreo() throws -> [InboxDraft] {
        let correo = DraftSourceType.emailAlert.rawValue
        return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.sourceTypeRaw == correo }))
    }

    func estado() -> EstadoBorradorAviso? {
        BorradorDeAvisoBanco.estado(mailDraftID: idDelCorreo, in: context, defaults: defaults)
    }
}

// MARK: - El camino de hoy, con dos teléfonos

@MainActor
@Suite("Movimiento del banco perdido · dos teléfonos y una cola", .serialized)
struct MovimientoBancoPerdidoDosTelefonosTests {

    @Test func quienTraeLaCola_soloElTelefonoDondeSeMira() {
        #expect(!AvisoBancoPush.traeLaCola(desde: .avisoEnSegundoPlano),
                "Un teléfono que el aviso despierta en segundo plano no vacía la cola: puede no llegar a subirlo nunca.")
        #expect(AvisoBancoPush.traeLaCola(desde: .toqueDelAviso))
        #expect(AvisoBancoPush.traeLaCola(desde: .primerPlano))
    }

    /// El caso del 7-dic: el aviso despierta al otro teléfono en segundo plano y después se toca en este. Sin el arreglo
    /// el otro vaciaba la cola y este se quedaba sin el movimiento.
    @Test func elOtroTelefonoDespiertoEnSegundoPlano_noSeLoLleva_yElQueToca_loTiene() throws {
        let cola = ColaDelGateway([try avisoDe10_68USD()])
        let otro = try Telefono("otro")
        let elQueToca = try Telefono("toca")

        otro.pregunta(desde: .avisoEnSegundoPlano, a: cola)
        #expect(cola.borradores.map(\.id) == [idDelCorreo], "La cola se vació en un teléfono donde nadie mira.")
        #expect(try otro.borradoresDelCorreo().isEmpty)

        elQueToca.pregunta(desde: .toqueDelAviso, a: cola)
        let creados = try elQueToca.borradoresDelCorreo()
        #expect(creados.count == 1, "El movimiento avisado no llegó a la Bandeja del teléfono donde se tocó.")
        #expect(creados.first?.amount == -10.68)
        #expect(creados.first?.cachedCurrencyCode == "USD", "Sin cuenta, sale en la divisa del aviso.")
        guard case .pendiente = elQueToca.estado() else {
            Issue.record("La Bandeja no reconoce el borrador del aviso: \(String(describing: elQueToca.estado()))")
            return
        }
        #expect(cola.borradores.isEmpty, "El que lo tiene delante confirma la cola.")
    }

    /// Dos teléfonos con la app abierta preguntan a la vez, antes de que ninguno confirme: los dos crean el borrador con
    /// la MISMA identidad, y lo que baje de uno cae en la fila que el otro ya tiene (el pull busca por esa identidad).
    @Test func dosTelefonosALaVez_creanElMismoBorrador_yLaNubeLosJunta() throws {
        let aviso = try avisoDe10_68USD()
        let a = try Telefono("a")
        let b = try Telefono("b")

        a.pregunta(desde: .primerPlano, a: ColaDelGateway([aviso]))
        b.pregunta(desde: .primerPlano, a: ColaDelGateway([aviso]))

        let identidad = try #require(CorreoCompartido.identidad(mailDraftID: idDelCorreo))
        #expect(try a.borradoresDelCorreo().map(\.syncID) == [identidad])
        #expect(try b.borradoresDelCorreo().map(\.syncID) == [identidad])
        #expect(try EntityApplyMap.findInboxDraft(bySyncID: identidad, context: a.context) != nil)
    }

    /// El cableado: el aviso en segundo plano pregunta a la política ANTES de tocar la cola. Sin esta guarda, la política
    /// de arriba podría estar bien y la app seguir vaciando la cola al despertarse.
    @Test func elAvisoEnSegundoPlano_consultaLaPoliticaAntesDeTraerLaCola() throws {
        let fuente = try repoSource("Yala/App/AppBootstrapper.swift")
        let inicio = try #require(fuente.range(of: "func syncBankEmailFromPush("))
        let cuerpo = String(fuente[inicio.upperBound...].prefix(2_000))
        let guarda = try #require(
            cuerpo.range(of: "guard AvisoBancoPush.traeLaCola(desde: .avisoEnSegundoPlano) else { return 0 }"),
            "syncBankEmailFromPush ya no consulta la política antes de traer la cola.")
        let trae = try #require(cuerpo.range(of: "BankEmailDraftService.syncFromPush"))
        #expect(guarda.lowerBound < trae.lowerBound)
    }
}

// MARK: - La Bandeja dice que no llegó

/// Motor falso de la búsqueda: no espera, y el borrador llega en la pregunta que diga el test (o nunca).
@MainActor
private final class MotorDeLaBusqueda {
    var llegaEnPregunta: Int?
    var preguntas = 0
    var encontrados = 0

    var motor: BusquedaAvisoBanco.Motor {
        BusquedaAvisoBanco.Motor(
            listo: { true },
            estado: { [unowned self] _ in
                guard let n = self.llegaEnPregunta, self.preguntas >= n else { return .noLlego }
                return .resuelto
            },
            pedirLoNuevo: { [unowned self] in self.preguntas += 1 },
            alEncontrar: { [unowned self] in self.encontrados += 1 },
            dormir: { _ in }
        )
    }
}

@MainActor
@Suite("Movimiento del banco perdido · la Bandeja dice que no llegó", .serialized)
struct MovimientoBancoPerdidoAvisoTests {

    @Test func siNoLlega_laBandejaLoDice_enVezDeQuitarElAviso() async {
        let falso = MotorDeLaBusqueda()
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: idDelCorreo, motor: falso.motor)
        #expect(busqueda.sinLlegar == nil, "Mientras busca, todavía no se sabe.")
        await busqueda.esperarFin()
        #expect(busqueda.buscando == nil)
        #expect(busqueda.sinLlegar == idDelCorreo, "Se rindió y la Bandeja volvió al vacío sin decir que no llegó.")
    }

    @Test func reintentar_vuelveABuscar_yAlLlegarSeQuitaElAviso() async {
        let falso = MotorDeLaBusqueda()
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: idDelCorreo, motor: falso.motor)
        await busqueda.esperarFin()
        let preguntasDeLaPrimera = falso.preguntas

        falso.llegaEnPregunta = preguntasDeLaPrimera + 1
        busqueda.reintentar()
        #expect(busqueda.buscando == idDelCorreo, "«Reintentar» no volvió a buscar.")
        #expect(busqueda.sinLlegar == nil)
        await busqueda.esperarFin()
        #expect(falso.preguntas == preguntasDeLaPrimera + 1)
        #expect(falso.encontrados == 1)
        #expect(busqueda.sinLlegar == nil, "Llegó y el aviso de que no llegó sigue puesto.")
    }

    @Test func siLlegaDespuesPorOtraVia_seOlvidaElAviso_soloDeEseMovimiento() async {
        let falso = MotorDeLaBusqueda()
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: idDelCorreo, motor: falso.motor)
        await busqueda.esperarFin()

        busqueda.olvidarSinLlegar(otroCorreo)
        #expect(busqueda.sinLlegar == idDelCorreo, "Llegó OTRO movimiento y se quitó el aviso de este.")
        busqueda.olvidarSinLlegar(idDelCorreo)
        #expect(busqueda.sinLlegar == nil)
    }

    @Test func otroToque_reemplazaElAvisoAnterior() async {
        let falso = MotorDeLaBusqueda()
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: idDelCorreo, motor: falso.motor)
        await busqueda.esperarFin()
        busqueda.empezar(mailDraftID: otroCorreo, motor: falso.motor)
        #expect(busqueda.sinLlegar == nil)
        busqueda.terminar()
    }
}
