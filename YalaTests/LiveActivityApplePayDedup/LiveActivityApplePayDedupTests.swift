//
//  LiveActivityApplePayDedupTests.swift
//  YalaTests
//
//  Hallazgo H4 de la auditoría de Live Activities (card YAL-630): el «Guardar» de la tarjeta de Apple Pay no buscaba
//  repetidos y, con la tarjeta del correo del mismo pago en pantalla (Granja Azul, S/ 55.00), el gasto podía guardarse
//  dos veces. Ahora busca con el mismo criterio que la tarjeta del correo: si parece repetido, o si la búsqueda no se deja
//  leer, no guarda y la tarjeta ofrece «Aprobar en Yala». Vale también para el «Guardar» pedido con Yala cerrada.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Live Activity de Apple Pay — «Guardar» busca repetidos", .serialized)
struct LiveActivityApplePayDedupTests {

    private struct ErrorDeLectura: Error {}

    private struct Fixture {
        let context: ModelContext
        let cuenta: Account
        let sub: Subcategory
    }

    /// 15 de octubre de 2026 a la hora dada: fijo y en el pasado.
    private func oct15(_ hora: Int, _ minuto: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 15, hour: hora, minute: minuto))
            ?? .distantPast
    }

    private func fixture() throws -> Fixture {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "BCP Visa", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "Comida")
        let sub = makeTestSubcategory(context: context, name: "Restaurantes", category: categoria)
        return Fixture(context: context, cuenta: cuenta, sub: sub)
    }

    /// El borrador de Apple Pay que dejó el pago, completo (cuenta y categoría), como lo encuentra «Guardar».
    private func borradorApplePay(_ f: Fixture, monto: Double = -55) -> InboxDraft {
        let draft = InboxDraft(note: "Granja Azul", amount: monto, date: oct15(13, 5), account: f.cuenta,
                               subcategory: f.sub, sourceType: .applePay, needsUserInput: [])
        f.context.insert(draft)
        return draft
    }

    /// El mismo pago ya guardado desde la tarjeta del correo del banco.
    @discardableResult
    private func guardadoDesdeElCorreo(_ f: Fixture, monto: Double = -55) -> TransactionItem {
        let registro = TransactionItem(date: oct15(13, 7), amount: monto, currencyCode: "PEN")
        registro.note = "GRANJA AZUL"
        registro.account = f.cuenta
        f.context.insert(registro)
        let correo = InboxDraft(note: "GRANJA AZUL", amount: monto, date: oct15(13, 7), account: f.cuenta,
                                subcategory: f.sub, sourceType: .emailAlert, needsUserInput: [])
        correo.status = .approved
        f.context.insert(correo)
        correo.approvedTransaction = registro
        return registro
    }

    private func registros(_ f: Fixture) throws -> Int {
        try f.context.fetchCount(FetchDescriptor<TransactionItem>())
    }

    // MARK: - «Guardar» con Yala abierta

    @Test func repetido_noGuardaYElGastoSigueEnLaBandeja() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        guardadoDesdeElCorreo(f)
        let draft = borradorApplePay(f)
        try f.context.save()

        let guardo = LiveActivities24ApplePay.aprobar(
            draft, cuentaID: nil, subcategoriaID: nil, context: f.context,
            repetido: LiveActivities24ApplePay.buscarRepetido)

        #expect(!guardo, "Con el pago ya guardado desde el correo, «Guardar» lo guardó otra vez.")
        #expect(draft.status == .pending)
        #expect(try registros(f) == 1)
    }

    @Test func sinRepetido_guardaComoSiempre() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        // Otro importe: no es el mismo pago.
        guardadoDesdeElCorreo(f, monto: -12)
        let draft = borradorApplePay(f)
        try f.context.save()

        let guardo = LiveActivities24ApplePay.aprobar(
            draft, cuentaID: nil, subcategoriaID: nil, context: f.context,
            repetido: LiveActivities24ApplePay.buscarRepetido)

        #expect(guardo)
        #expect(draft.status == .approved)
        #expect(try registros(f) == 2)
    }

    @Test func busquedaQueFalla_noGuarda() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        let draft = borradorApplePay(f)
        try f.context.save()

        let guardo = LiveActivities24ApplePay.aprobar(
            draft, cuentaID: nil, subcategoriaID: nil, context: f.context,
            repetido: { _, _ in throw ErrorDeLectura() })

        #expect(!guardo, "Una búsqueda de repetidos que no se deja leer no es «no hay repetido».")
        #expect(draft.status == .pending)
        #expect(try registros(f) == 0)
    }

    /// La búsqueda corre con la cuenta que enseñó la tarjeta ya puesta: el repetido está en esa cuenta, no en la que
    /// traía el borrador.
    @Test func laBusquedaMiraLaCuentaQueEnsenoLaTarjeta() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        let otra = makeTestAccount(context: f.context, name: "Interbank", currencyCode: "PEN")
        guardadoDesdeElCorreo(f)
        let draft = borradorApplePay(f)
        draft.account = otra
        try f.context.save()

        let guardo = LiveActivities24ApplePay.aprobar(
            draft, cuentaID: f.cuenta.shortcutID.uuidString, subcategoriaID: nil, context: f.context,
            repetido: LiveActivities24ApplePay.buscarRepetido)

        #expect(!guardo)
        #expect(try registros(f) == 1)
    }

    // MARK: - «Guardar» pedido con Yala cerrada

    @Test func pedidoConYalaCerrada_repetido_noGuardaYRetiraElPedido() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        let defaults = makeIsolatedDefaults()
        guardadoDesdeElCorreo(f)
        let draft = borradorApplePay(f)
        try f.context.save()
        let ref = "applepay-dedup-1"
        ApplePayPedidosTarjeta.pedirGuardar(ref, defaults: defaults)

        let guardados = LiveActivities24ApplePay.alCrearBorradores(
            [(referencia: ref, tarjeta: nil, draft: draft)], context: f.context, defaults: defaults)

        #expect(guardados == 0)
        #expect(draft.status == .pending)
        #expect(try registros(f) == 1)
        #expect(ApplePayPedidosTarjeta.pedidosGuardar(defaults: defaults).isEmpty)
    }

    @Test func pedidoConYalaCerrada_sinRepetido_guarda() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        let defaults = makeIsolatedDefaults()
        let draft = borradorApplePay(f)
        try f.context.save()
        let ref = "applepay-dedup-2"
        ApplePayPedidosTarjeta.pedirGuardar(ref, defaults: defaults)

        let guardados = LiveActivities24ApplePay.alCrearBorradores(
            [(referencia: ref, tarjeta: nil, draft: draft)], context: f.context, defaults: defaults)

        #expect(guardados == 1)
        #expect(draft.status == .approved)
        #expect(try registros(f) == 1)
    }

    @Test func pedidoConYalaCerrada_busquedaQueFalla_noGuarda() throws {
        let f = try fixture()
        defer { DraftService.shared.setContext(nil) }
        let defaults = makeIsolatedDefaults()
        let draft = borradorApplePay(f)
        try f.context.save()
        let ref = "applepay-dedup-3"
        ApplePayPedidosTarjeta.pedirGuardar(ref, defaults: defaults)

        let guardados = LiveActivities24ApplePay.alCrearBorradores(
            [(referencia: ref, tarjeta: nil, draft: draft)], context: f.context, defaults: defaults,
            repetido: { _, _ in throw ErrorDeLectura() })

        #expect(guardados == 0)
        #expect(draft.status == .pending)
        #expect(try registros(f) == 0)
    }

    // MARK: - Lo que enseña la tarjeta

    /// Lo que deja «Guardar» cuando no guarda (`pideFormulario`): la tarjeta solo ofrece «Aprobar en Yala».
    @Test func sinGuardar_laTarjetaOfreceAprobarEnYala() {
        let datos = ApplePayTarjetaDatos(
            referencia: "applepay-dedup-4", monto: "S/ 55.00", comercio: "Granja Azul", tarjeta: "Visa",
            cuentaID: "c", cuentaNombre: "BCP Visa", subcategoriaID: "s", subcategoriaNombre: "Restaurantes",
            clave: nil, creadaEn: 1, pideFormulario: true)

        let estado = LiveActivities24ApplePay.estado(datos, fase: .propuesta)

        #expect(estado.botones.count == 1)
        #expect(estado.botones.first?.titulo == LiveActivities24Texto.Boton.completar)
        #expect(estado.botones.first?.accion == .abrir)
        #expect(!estado.botones.contains { $0.accion == .guardarApplePay })
    }

    // MARK: - Cableado (source-scan): los dos «Guardar» buscan repetidos

    private static func codigo() throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift"), encoding: .utf8)
        return fuente.split(separator: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? String(linea) }
            .joined()
            .filter { !$0.isWhitespace }
    }

    private static func tramo(_ codigo: String, desde: String, hasta: String) throws -> String {
        let inicio = try #require(codigo.range(of: desde))
        let fin = try #require(codigo.range(of: hasta, range: inicio.upperBound..<codigo.endIndex))
        return String(codigo[inicio.lowerBound..<fin.lowerBound])
    }

    @Test func elGuardarDeLaTarjetaPasaLaBusqueda() throws {
        let cuerpo = try Self.tramo(try Self.codigo(), desde: "staticfuncguardar(referencia:String)",
                                    hasta: "staticfuncdeshacer(referencia:String)")
        #expect(cuerpo.contains("context:context,repetido:buscarRepetido)"))
    }

    @Test func elPedidoConYalaCerradaPasaLaBusqueda() throws {
        let cuerpo = try Self.tramo(try Self.codigo(), desde: "staticfuncalCrearBorradores(",
                                    hasta: "privatestaticfuncponerAlDia(")
        #expect(cuerpo.contains("letrepetido=repetido??buscarRepetido"))
        #expect(cuerpo.contains("context:context,repetido:repetido)"))
    }
}
