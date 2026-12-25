//
//  SepararConFechaExactaTests.swift
//  YalaTests
//
//  Card YAL-722: el registro de una unión guarda la fecha en milisegundos y vuelve con otros bits en la mitad de los
//  casos. «Separar» recreaba el gasto con esa fecha y su aviso y su tarjeta ya no se iban; y la tarjeta gemela no
//  reconocía al absorbido.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote chico · Separar y la tarjeta gemela usan la fecha exacta", .serialized)
@MainActor
struct SepararConFechaExactaTests {

    /// Una fecha que cambia al pasar por milisegundos desde 1970, buscada (no supuesta) a partir de `base`.
    static func fechaQueCambia(desde base: Date) throws -> Date {
        for paso in 0..<200 {
            let fecha = base.addingTimeInterval(1 + Double(paso) * 0.123_457)
            let vuelta = Date(timeIntervalSince1970: (fecha.timeIntervalSince1970 * 1000) / 1000)
            if ClaveBorrador.de(vuelta) != ClaveBorrador.de(fecha) { return fecha }
        }
        throw SinFecha()
    }
    struct SinFecha: Error {}

    private struct Fixture {
        let context: ModelContext
        let applePay: InboxDraft
        let correo: InboxDraft
        let claveApplePay: String
        let claveCorreo: String
        let syncIDCorreo: UUID
    }

    /// Un pago de Apple Pay y el correo del banco del mismo gasto, ya unidos: el correo es el absorbido, con una fecha que
    /// cambia al guardarse.
    private func unidos() throws -> Fixture {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "PRUEBA-Visa", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "PRUEBA-Comida")
        let sub = makeTestSubcategory(context: context, name: "PRUEBA-Delivery", category: categoria)
        // `borradoresRecientes` mira los últimos tres días por el reloj: la fecha del fixture tiene que ser de hoy.
        let pago = Date.now.addingTimeInterval(-3600)
        let applePay = InboxDraft(note: "PRUEBA-Rappi", amount: -89.90, date: pago, account: cuenta, subcategory: sub,
                                  sourceType: .applePay, rawText: "S/89.90", evidence: "PRUEBA-Rappi", needsUserInput: [])
        applePay.createdAt = pago
        let correo = InboxDraft(note: "PRUEBA-RAPPI*PE", amount: -89.90, date: pago.addingTimeInterval(60), account: cuenta,
                                subcategory: sub, sourceType: .emailAlert, rawText: "BCP · ****0000",
                                evidence: "BCP · ****0000", needsUserInput: [])
        correo.createdAt = try Self.fechaQueCambia(desde: pago)
        context.insert(applePay)
        context.insert(correo)
        try context.save()
        DraftService.shared.setContext(context)
        let claveCorreo = ClaveBorrador.de(correo.createdAt)
        let syncID = correo.syncID ?? UUID()
        try #require(InboxArrivalJoin.joinPending(correo, into: applePay, context: context))
        guard case .record(let registro) = InboxJoinRecord.read(applePay.joinRecordRaw) else { throw SinFecha() }
        let guardada = try #require(registro.members.first).createdAt
        try #require(ClaveBorrador.de(guardada) != claveCorreo, "control: la fecha del registro llega con otros bits")
        return Fixture(context: context, applePay: applePay, correo: correo,
                       claveApplePay: ClaveBorrador.de(applePay.createdAt), claveCorreo: claveCorreo, syncIDCorreo: syncID)
    }

    private func soltar() {
        DraftService.shared.onNoticeKeysForTests = nil
        DraftService.shared.onLiveCardKeysForTests = nil
        DraftService.shared.setContext(nil)
    }

    @Test("El gasto separado recupera su fecha al bit, y al resolverlo se van su aviso y su tarjeta")
    func separarDevuelveLaFechaExacta() throws {
        let f = try unidos()
        defer { soltar() }
        let separado = try #require(InboxArrivalJoin.separate(f.applePay, context: f.context)?.first)
        #expect(ClaveBorrador.de(separado.createdAt) == f.claveCorreo)

        var avisos: Set<String> = []
        var tarjetas: Set<String> = []
        DraftService.shared.onNoticeKeysForTests = { avisos.formUnion($0) }
        DraftService.shared.onLiveCardKeysForTests = { tarjetas.formUnion($0) }
        _ = try DraftService.shared.approveDraft(separado, currencyConverter: CurrencyConverter())
        #expect(avisos.contains(f.claveCorreo))
        #expect(tarjetas.contains(f.claveCorreo))
    }

    @Test("La tarjeta gemela reconoce la unión aunque el absorbido traiga la fecha redondeada")
    func laGemelaReconoceLaUnion() throws {
        let f = try unidos()
        defer { soltar() }
        let borradores = LiveActivities24TarjetaGemela.borradoresRecientes(f.context)
        #expect(LiveActivities24TarjetaGemela.vinculo(
            clavesApplePay: [f.claveApplePay], claveCorreo: f.claveCorreo, identidadCorreo: nil,
            borradores: borradores) == .mismoGasto)
    }

    @Test("Un registro de antes, sin la fecha exacta, se lee y se separa; unos bits ajenos no se usan")
    func registroAntiguo() throws {
        let f = try unidos()
        defer { soltar() }
        let nuevo = try #require(f.applePay.joinRecordRaw)
        var json = try #require(JSONSerialization.jsonObject(with: Data(nuevo.utf8)) as? [String: Any])
        var miembros = try #require(json["members"] as? [[String: Any]])
        try #require(miembros[0]["createdAtBits"] != nil, "control: el registro de hoy la trae")

        miembros[0]["createdAtBits"] = ClaveBorrador.de(.distantPast)
        json["members"] = miembros
        #expect(try miembro(json).createdAtExacta == miembro(json).createdAt)
        miembros[0]["createdAtBits"] = "no-es-una-fecha"
        json["members"] = miembros
        #expect(try miembro(json).createdAtExacta == miembro(json).createdAt)

        miembros[0]["createdAtBits"] = nil
        json["members"] = miembros
        let antiguo = try miembro(json)
        #expect(antiguo.createdAtBits == nil)
        f.applePay.joinRecordRaw = try texto(json)
        let separado = try #require(InboxArrivalJoin.separate(f.applePay, context: f.context)?.first)
        #expect(separado.createdAt == antiguo.createdAt)
        #expect(separado.amount == -89.90)
    }

    private func texto(_ json: [String: Any]) throws -> String {
        try #require(String(data: JSONSerialization.data(withJSONObject: json), encoding: .utf8))
    }

    private func miembro(_ json: [String: Any]) throws -> InboxJoinRecord.Member {
        guard case .record(let registro) = InboxJoinRecord.read(try texto(json)) else { throw SinFecha() }
        return try #require(registro.members.first)
    }
}
