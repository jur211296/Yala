//
//  BandejaUnirLimpiaAvisosTests.swift
//  YalaTests
//
//  Card YAL-716: «Es el mismo» es definitivo. Unir y aprobar deja un solo gasto y ningún pendiente, y las claves de los
//  dos borradores (el que queda y el absorbido) llegan al cierre de tarjetas, a la limpieza de notificaciones y al aviso
//  al servidor por el correo y por Apple Pay.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Las claves del absorbido

struct BandejaUnirClavesDeAbsorbidosTests {

    /// El registro guarda milisegundos desde 1970: la fecha vuelve con otros bits en la mitad de los casos.
    @Test("La clave original del absorbido está siempre entre las que da su fecha guardada")
    func laClaveOriginalSobreviveAlRegistro() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        var cambiadas = 0
        var perdidas = 0
        for paso in 0..<2_000 {
            let original = Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(paso) * 7_919.123_457)
            var guardada = original
            // Tres viajes: el registro se reescribe cada vez que se une otro.
            for _ in 0..<3 { guardada = try #require(decoder.decode([Date].self, from: encoder.encode([guardada])).first) }
            if guardada != original { cambiadas += 1 }
            if !ClavesDeAbsorbidos.claves(deFechaGuardada: guardada).contains(ClaveBorrador.de(original)) { perdidas += 1 }
        }
        #expect(perdidas == 0)
        #expect(cambiadas > 0, "control: si el viaje ya no cambiara la fecha, bastaría la clave a secas")
    }

    @Test("Un milisegundo de diferencia ya es otro borrador")
    func noAlcanzaAOtroBorrador() {
        let fecha = Date(timeIntervalSinceReferenceDate: 800_000_000.25)
        let claves = ClavesDeAbsorbidos.claves(deFechaGuardada: fecha)
        #expect(!claves.contains(ClaveBorrador.de(fecha.addingTimeInterval(0.001))))
        #expect(!claves.contains(ClaveBorrador.de(fecha.addingTimeInterval(-0.001))))
    }

    @Test("Sin unión, o con un registro que no se entiende, no hay claves de más", arguments: [nil, "", "{roto"])
    func sinRegistroNoHayAbsorbidos(_ raw: String?) {
        #expect(ClavesDeAbsorbidos.de(joinRecordRaw: raw).isEmpty)
    }
}

// MARK: - Unir y resolver

@Suite("Bandeja · unir y resolver limpia los avisos de los dos", .serialized)
@MainActor
struct BandejaUnirYResolverTests {

    private struct Fixture {
        let context: ModelContext
        let applePay: InboxDraft
        let correo: InboxDraft
        let claveApplePay: String
        let claveCorreo: String
        var ambas: Set<String> { [claveApplePay, claveCorreo] }
    }

    private final class Recibidas {
        var avisos: [Set<String>] = []
        var tarjetas: [Set<String>] = []
    }

    /// Un pago de Apple Pay y el correo del banco del mismo gasto, con las categorías puestas para poder aprobar.
    private func fixture() throws -> Fixture {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "PRUEBA-Visa", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "PRUEBA-Comida")
        let sub = makeTestSubcategory(context: context, name: "PRUEBA-Delivery", category: categoria)
        let pago = Date(timeIntervalSinceReferenceDate: 818_000_000)
        let applePay = InboxDraft(note: "PRUEBA-Rappi", amount: -89.90, date: pago, account: cuenta, subcategory: sub,
                                  sourceType: .applePay, rawText: "S/89.90", evidence: "PRUEBA-Rappi", needsUserInput: [])
        applePay.createdAt = pago.addingTimeInterval(3.141_592_653)
        let correo = InboxDraft(note: "PRUEBA-RAPPI*PE", amount: -89.90, date: pago.addingTimeInterval(60), account: cuenta,
                                subcategory: sub, sourceType: .emailAlert, rawText: "BCP · ****0000",
                                evidence: "BCP · ****0000", needsUserInput: [])
        correo.createdAt = pago.addingTimeInterval(62.718_281_828)
        context.insert(applePay)
        context.insert(correo)
        try context.save()
        DraftService.shared.setContext(context)
        return Fixture(context: context, applePay: applePay, correo: correo,
                       claveApplePay: ClaveBorrador.de(applePay.createdAt), claveCorreo: ClaveBorrador.de(correo.createdAt))
    }

    private func escuchar() -> Recibidas {
        let recibidas = Recibidas()
        DraftService.shared.onNoticeKeysForTests = { recibidas.avisos.append($0) }
        DraftService.shared.onLiveCardKeysForTests = { recibidas.tarjetas.append($0) }
        return recibidas
    }

    private func soltar() {
        DraftService.shared.onNoticeKeysForTests = nil
        DraftService.shared.onLiveCardKeysForTests = nil
        DraftService.shared.setContext(nil)
    }

    private func pendientes(_ context: ModelContext) throws -> Int {
        try context.fetch(FetchDescriptor<InboxDraft>()).filter { $0.status == .pending }.count
    }

    @Test("Unir y aprobar: un gasto, cero pendientes, y las claves de los dos llegan a tarjetas y avisos")
    func unirYAprobar() throws {
        let f = try fixture()
        defer { soltar() }
        #expect(InboxArrivalJoin.joinPending(f.correo, into: f.applePay, context: f.context))
        let recibidas = escuchar()

        _ = try DraftService.shared.approveDraft(f.applePay, currencyConverter: CurrencyConverter())

        #expect(try f.context.fetchCount(FetchDescriptor<TransactionItem>()) == 1)
        #expect(try pendientes(f.context) == 0)
        #expect(recibidas.avisos.count == 1)
        #expect(recibidas.tarjetas.count == 1)
        #expect(recibidas.avisos.allSatisfy { f.ambas.isSubset(of: $0) })
        #expect(recibidas.tarjetas.allSatisfy { f.ambas.isSubset(of: $0) })
    }

    @Test("Descartar y borrar el unido también llevan las dos claves, y no queda ningún gasto", arguments: [true, false])
    func unirYDescartarOBorrar(_ borra: Bool) throws {
        let f = try fixture()
        defer { soltar() }
        #expect(InboxArrivalJoin.joinPending(f.correo, into: f.applePay, context: f.context))
        let recibidas = escuchar()

        if borra { try DraftService.shared.deleteDraft(f.applePay) } else { try DraftService.shared.rejectDraft(f.applePay) }

        #expect(try f.context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)
        #expect(try pendientes(f.context) == 0)
        #expect(recibidas.avisos.contains { f.ambas.isSubset(of: $0) })
        #expect(recibidas.tarjetas.contains { f.ambas.isSubset(of: $0) })
    }

    @Test("En lote (aprobar, descartar, borrar) las tarjetas del absorbido también se cierran", arguments: 0..<3)
    func unirYResolverEnLote(_ camino: Int) throws {
        let f = try fixture()
        defer { soltar() }
        #expect(InboxArrivalJoin.joinPending(f.correo, into: f.applePay, context: f.context))
        let recibidas = escuchar()

        switch camino {
        case 0: _ = try DraftService.shared.bulkApproveOutcome([f.applePay], currencyConverter: CurrencyConverter())
        case 1: try DraftService.shared.bulkReject([f.applePay])
        default: try DraftService.shared.bulkDelete([f.applePay])
        }

        #expect(try pendientes(f.context) == 0)
        #expect(recibidas.tarjetas.contains { f.ambas.isSubset(of: $0) })
    }

    @Test("Transferir el unido lleva las dos claves")
    func unirYConvertirEnTransferencia() throws {
        let f = try fixture()
        defer { soltar() }
        let ahorros = makeTestAccount(context: f.context, name: "PRUEBA-Ahorros", currencyCode: "PEN")
        try f.context.save()
        #expect(InboxArrivalJoin.joinPending(f.correo, into: f.applePay, context: f.context))
        let recibidas = escuchar()

        _ = try DraftService.shared.approveDraftAsTransfer(
            f.applePay, counterparty: ahorros, currencyConverter: CurrencyConverter())

        #expect(recibidas.avisos.contains { f.ambas.isSubset(of: $0) })
        #expect(recibidas.tarjetas.contains { f.ambas.isSubset(of: $0) })
    }

    /// De punta a punta hasta la llamada: con las claves del borrador unido, se avisa por los dos lados.
    @Test("Las claves del unido señalan la fila de Apple Pay y la del correo en el servidor")
    func elServidorSeEnteraPorLosDosLados() throws {
        let f = try fixture()
        defer { soltar() }
        #expect(InboxArrivalJoin.joinPending(f.correo, into: f.applePay, context: f.context))
        let vinculos = ["applepay:prueba-pago": [f.claveApplePay], "applepay:ajeno": ["otra"]]
        let creadoCorreo = f.applePay.createdAt.addingTimeInterval(59)
        let tarjetas = LiveActivities24CierreBandejaLogica.tarjetas(
            deBorradores: DraftService.draftKeys([f.applePay]), vinculos: vinculos,
            correos: ["prueba-correo": f.claveCorreo, "ajeno": "otra"])
        let avisa = LiveActivities24CierreBandejaLogica.paraElServidor(
            tarjetas, enLista: .init(), vinculos: vinculos, correos: ["prueba-correo": creadoCorreo],
            ahora: f.applePay.createdAt.addingTimeInterval(120))
        #expect(avisa == .init(applePay: ["applepay:prueba-pago"], correo: ["prueba-correo"]))
    }
}

// MARK: - A quién se avisa

struct BandejaUnirAvisoAlServidorTests {

    typealias L = LiveActivities24CierreBandejaLogica
    private let ahora = Date(timeIntervalSinceReferenceDate: 818_000_000)

    @Test("Un pago viejo sin tarjeta no se avisa; con la tarjeta aún en la lista, sí")
    func frescura() {
        let vieja = ClaveBorrador.de(ahora.addingTimeInterval(-3_600))
        let vinculos = ["ApplePay:A": [vieja]]
        let tarjetas = L.Tarjetas(applePay: ["applepay:a"], correo: ["m"])
        let correos = ["M": ahora.addingTimeInterval(-3_600)]
        #expect(L.paraElServidor(tarjetas, enLista: .init(), vinculos: vinculos, correos: correos, ahora: ahora) == .init())
        #expect(L.paraElServidor(tarjetas, enLista: tarjetas, vinculos: vinculos, correos: correos, ahora: ahora) == tarjetas)
    }

    @Test("La fecha sale de la clave, exacta, y manda el borrador más nuevo")
    func fechaDeLaClave() {
        let antes = ahora.addingTimeInterval(-500.123)
        #expect(L.creadoEn(claves: [ClaveBorrador.de(antes), ClaveBorrador.de(ahora), "no-es-una-clave"]) == ahora)
        #expect(L.creadoEn(claves: []) == nil)
    }
}

// MARK: - El cableado que los unit tests no ejecutan

struct BandejaUnirCableadoTests {

    private func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    private func cuerpo(_ texto: String, desde firma: String) throws -> Substring {
        let inicio = try #require(texto.range(of: firma))
        let resto = texto[inicio.upperBound...]
        return resto[..<(resto.range(of: "\n    }\n")?.lowerBound ?? resto.endIndex)]
    }

    @Test("«Es el mismo» retira las notificaciones de los dos en cuanto se unen, no antes")
    func esElMismoLimpiaDirecto() throws {
        let unir = try cuerpo(fuente("Yala/App/Views/Inbox/InboxView.swift"), desde: "private func joinSameExpense(")
        let union = try #require(unir.range(of: "InboxArrivalJoin.joinPending("))
        let limpia = try #require(unir.range(of: "NotificationService.shared.limpiarAvisos(deBorradores: liveCardKeys)"))
        #expect(union.lowerBound < limpia.lowerBound)
        let salida = try #require(unir.range(of: "return\n"))
        #expect(salida.upperBound <= limpia.lowerBound)
    }

    @Test("El cierre avisa al servidor por Apple Pay y por el correo")
    func elCierreAvisaPorLosDosLados() throws {
        let cierre = try cuerpo(fuente("Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift"),
                                desde: "static func cerrar(deBorradores claves: Set<String>")
        #expect(cierre.contains("for referencia in paraElServidor.applePay {"))
        #expect(cierre.contains("LiveActivities24ApplePay.avisarUsada(referencia: referencia, resultado: resultado)"))
        #expect(cierre.contains("for id in paraElServidor.correo {"))
        #expect(cierre.contains(".avisarTarjetaCorreo(.usada, [\"draftId\": id, \"resultado\": resultado])"))
    }
}
