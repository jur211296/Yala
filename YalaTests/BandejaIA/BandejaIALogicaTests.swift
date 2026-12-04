//
//  BandejaIALogicaTests.swift
//  YalaTests
//
//  Capa de IA liviana de la Bandeja (lote L10 de 2.3.1): lo que se manda a la IA, cómo se valida lo que vuelve y cómo
//  su pareja cambia las preguntas «¿Es tu pago X?». El caso de la card: Apple One (−14,58) e iCloud (−12,76) frente a dos
//  cobros «APPLE.COM/BILL» de −14,80 y −12,72.
//

import Foundation
import Testing

@testable import Yala

@Suite
struct BandejaIALogicaTests {

    private typealias Logica = BandejaIALogica
    private typealias Match = BandejaPlanificadoMatchLogic

    private var lima: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func day(_ value: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        var components = DateComponents(year: 2026, month: 12, day: value, hour: hour, minute: minute)
        components.timeZone = TimeZone(identifier: "America/Lima")
        return Calendar(identifier: .gregorian).date(from: components)!
    }

    private let appleOneID = UUID()
    private let iCloudID = UUID()

    private func applePlanned() -> [Match.Planned] {
        [
            Match.Planned(paymentID: appleOneID, name: "Apple One", amount: -14.58, currencyCode: "USD", isEstimate: false,
                          occurrence: day(2)),
            Match.Planned(paymentID: iCloudID, name: "iCloud", amount: -12.76, currencyCode: "USD", isEstimate: false,
                          occurrence: day(2)),
        ]
    }

    private func appleArrivals() -> [Match.Arrival] {
        [
            Match.Arrival(amount: -14.80, currencyCode: "USD", date: day(1, 23, 50), merchants: ["APPLE.COM/BILL"],
                          sources: [.applePay]),
            Match.Arrival(amount: -12.72, currencyCode: "USD", date: day(2, 1, 0), merchants: ["APPLE.COM/BILL"],
                          sources: [.applePay]),
        ]
    }

    // MARK: - El caso de la card: antes y después

    /// Hasta el lote L09 (3-dic-2026) las reglas solas daban UNA pregunta, Apple One con el cobro equivocado (el más
    /// cercano en días) e iCloud sin pareja. Desde L09 un cobro de Apple casa como dudoso con cualquier planificado de
    /// Apple y entre iguales manda el importe: la IA ya no es la única que lo arregla.
    @Test("Solo reglas (desde el lote L09): cada cobro con su planificado, por importe, como pregunta")
    func reglasSolas_unaPregunta() {
        let questions = Match.questions(arrivals: appleArrivals(), planned: applePlanned(), calendar: lima)
        #expect(questions.count == 2)
        #expect(questions.first { $0.arrival == 0 }?.paymentID == appleOneID)
        #expect(questions.first { $0.arrival == 1 }?.paymentID == iCloudID)
        #expect(questions.allSatisfy { $0.level == .doubtful })
    }

    @Test("Después (reglas + IA): cada cobro con su planificado, por importe; las dos como pregunta, nunca solas")
    func conIA_dosPreguntasCorrectas() {
        let questions = Match.questions(
            arrivals: appleArrivals(), planned: applePlanned(), aiPairs: [0: appleOneID, 1: iCloudID], calendar: lima)
        #expect(questions.count == 2)
        #expect(questions.first { $0.arrival == 0 }?.paymentID == appleOneID)
        #expect(questions.first { $0.arrival == 1 }?.paymentID == iCloudID)
        #expect(questions.allSatisfy { $0.level == .doubtful }, "la IA nunca sube una pareja a fuerte")
    }

    @Test("La pareja de la IA retira, para ese cobro, lo que solo casaba por el nombre")
    func conIA_retiraLoQueSoloCasabaPorNombre() {
        // Solo el segundo cobro tiene respuesta de la IA (iCloud): ya no compite por Apple One, que va al primero.
        let questions = Match.questions(
            arrivals: appleArrivals(), planned: applePlanned(), aiPairs: [1: iCloudID], calendar: lima)
        #expect(questions.first { $0.arrival == 0 }?.paymentID == appleOneID)
        #expect(questions.first { $0.arrival == 1 }?.paymentID == iCloudID)
    }

    @Test("Un alias aprendido no lo quita la IA, y la pareja de la IA nunca baja de lo que daban las reglas")
    func aplicarPareja_respetaLasReglas() {
        let fuerte = Match.Comparison(identity: .strong, kind: .strong, time: .strong, amount: .strong, account: .strong,
                                      sources: .strong, dayGap: 0, amountGap: 0)
        #expect(Match.applyingAIPair(fuerte, chosenByAI: false).identity == .strong)
        #expect(Match.applyingAIPair(fuerte, chosenByAI: true).identity == .strong)
        var ninguna = fuerte
        ninguna.identity = .none
        #expect(Match.applyingAIPair(ninguna, chosenByAI: true).identity == .doubtful)
        #expect(Match.applyingAIPair(ninguna, chosenByAI: true).pairedByAI)
        var dudosa = fuerte
        dudosa.identity = .doubtful
        #expect(Match.applyingAIPair(dudosa, chosenByAI: false).identity == .none)
    }

    @Test("La IA no salta lo que las reglas descartan por importe o por fecha")
    func conIA_noSaltaImporteNiFecha() {
        let lejos = [Match.Planned(paymentID: iCloudID, name: "iCloud", amount: -12.76, currencyCode: "USD",
                                   isEstimate: false, occurrence: day(20))]
        #expect(Match.questions(arrivals: [appleArrivals()[1]], planned: lejos, aiPairs: [0: iCloudID], calendar: lima)
            .isEmpty)
        let caro = [Match.Planned(paymentID: iCloudID, name: "iCloud", amount: -99, currencyCode: "USD",
                                  isEstimate: false, occurrence: day(2))]
        #expect(Match.questions(arrivals: [appleArrivals()[1]], planned: caro, aiPairs: [0: iCloudID], calendar: lima)
            .isEmpty)
    }

    // MARK: - Candidatas

    @Test("Viajan los planificados posibles por tipo, fecha, importe y fuente; los más cercanos primero, con id corto")
    func candidatas_filtraYOrdena() {
        let alquiler = Match.Planned(paymentID: UUID(), name: "Alquiler", amount: -1500, currencyCode: "USD",
                                     isEstimate: false, occurrence: day(1))
        let sueldo = Match.Planned(paymentID: UUID(), name: "Sueldo", amount: 14.80, currencyCode: "USD",
                                   isEstimate: false, occurrence: day(1))
        let cuenta = UUID()
        let conCuenta = Match.Planned(paymentID: appleOneID, name: "Apple One", amount: -14.58, currencyCode: "USD",
                                      isEstimate: false, accountID: cuenta, occurrence: day(1))
        let lista = Logica.candidatas(
            para: appleArrivals()[0], entre: [alquiler, sueldo, applePlanned()[1], conCuenta],
            nombreCuenta: { $0 == cuenta ? "BCP Crédito" : nil }, calendar: lima)
        #expect(lista.map(\.nombre) == ["Apple One", "iCloud"])
        #expect(lista.map(\.id) == ["p1", "p2"])
        #expect(lista.first?.cuenta == "BCP Crédito")
    }

    // MARK: - La petición

    @Test("La petición lleva el cargo, las listas y las candidatas; nada de saldos ni números de cuenta")
    func peticion_contenido() {
        let candidatas = Logica.candidatas(para: appleArrivals()[0], entre: applePlanned(), calendar: lima)
        let cargo = Logica.Cargo(via: .applePay, comercio: "APPLE.COM/BILL", importe: -14.80, divisa: "USD",
                                 fecha: day(1, 23, 50), medioDePago: "BCP Visa")
        let p = Logica.peticion(
            cargo: cargo, subcategoriasGasto: ["Suscripciones", "Cafetería"], subcategoriasIngreso: ["Sueldo"],
            cuentas: [CuentaSolaAlLeerPeticion.Cuenta(name: "BCP Crédito", kind: .creditCard, currencyCode: "USD")],
            candidatas: candidatas, calendar: lima)
        #expect(p.sistema == Logica.sistema)
        #expect(p.usuario.contains("- Vía: Apple Pay"))
        #expect(p.usuario.contains("- Comercio: APPLE.COM/BILL"))
        #expect(p.usuario.contains("- Importe: -14.80 USD"))
        #expect(p.usuario.contains("- Fecha: 2026-12-01"))
        #expect(p.usuario.contains("- Medio de pago: BCP Visa"))
        #expect(p.usuario.contains("Subcategorías de GASTO de la persona: Suscripciones, Cafetería"))
        #expect(p.usuario.contains("- BCP Crédito | tarjeta de crédito | USD"))
        #expect(p.usuario.contains("- p1 | Apple One | -14.58 USD (fijo) | 2026-12-02 | sin cuenta"))
        #expect(p.usuario.contains("- p2 | iCloud | -12.76 USD (fijo) | 2026-12-02 | sin cuenta"))
        #expect(!p.usuario.contains(appleOneID.uuidString), "el id del pago no sale del teléfono")
    }

    @Test("Sin planificados cerca, la petición lo dice")
    func peticion_sinCandidatas() {
        let cargo = Logica.Cargo(via: .avisoBanco, comercio: "TAMBO+", importe: -5, divisa: "PEN", fecha: day(1),
                                 medioDePago: nil)
        let p = Logica.peticion(cargo: cargo, subcategoriasGasto: [], subcategoriasIngreso: [], cuentas: [],
                                candidatas: [], calendar: lima)
        #expect(p.usuario.contains("Candidatas: ninguna."))
        #expect(!p.usuario.contains("Medio de pago"))
    }

    // MARK: - Lo que vuelve

    @Test("Solo vale lo que está en las listas que se mandaron, y una pareja con confianza")
    func resultado_valida() {
        let candidatas = Logica.candidatas(para: appleArrivals()[0], entre: applePlanned(), calendar: lima)
        let bueno = Logica.resultado(
            .init(merchantName: " Apple ", subcategory: "suscripciones", subcategoryConfidence: 0.9, account: "bcp credito",
                  accountConfidence: 0.8, match: "P1", matchConfidence: 0.9),
            subcategorias: ["Suscripciones"], cuentas: ["BCP Crédito"], candidatas: candidatas)
        #expect(bueno.nombreLimpio == "Apple")
        #expect(bueno.subcategoria == "Suscripciones")
        #expect(bueno.cuenta == "BCP Crédito")
        #expect(bueno.pareja == appleOneID)

        let inventado = Logica.resultado(
            .init(merchantName: String(repeating: "A", count: 41), subcategory: "Lujo", subcategoryConfidence: 1,
                  account: "Otra", accountConfidence: 1, match: "p9", matchConfidence: 1),
            subcategorias: ["Suscripciones"], cuentas: ["BCP Crédito"], candidatas: candidatas)
        #expect(inventado == Logica.Resultado())

        let dudosa = Logica.resultado(.init(match: "p1", matchConfidence: 0.4), subcategorias: [], cuentas: [],
                                      candidatas: candidatas)
        #expect(dudosa.pareja == nil)
        #expect(Logica.nombreValido("1234") == nil, "sin letras no es un nombre")
    }

    @Test("Una respuesta con campos de otra forma no tumba la lectura: el campo se trata como no dicho")
    func respuesta_tolerante() throws {
        let json = #"{"merchant_name": 3, "subcategory": "Cafetería", "subcategory_confidence": "alta", "match": null}"#
        let r = try JSONDecoder().decode(Logica.Respuesta.self, from: Data(json.utf8))
        #expect(r.merchantName == nil)
        #expect(r.subcategory == "Cafetería")
        #expect(r.subcategoryConfidence == nil)
        #expect(r.match == nil)
    }

    // MARK: - Cuándo y qué se cambia

    @Test("Se pide con el interruptor encendido y un comercio; el correo, solo si hay planificados cerca")
    func pideIA() {
        #expect(!Logica.pideIA(encendida: false, via: .applePay, comercio: "STARBUCKS", hayCandidatas: true))
        #expect(!Logica.pideIA(encendida: true, via: .applePay, comercio: "  ", hayCandidatas: true))
        #expect(Logica.pideIA(encendida: true, via: .applePay, comercio: "STARBUCKS", hayCandidatas: false))
        #expect(Logica.pideIA(encendida: true, via: .avisoBanco, comercio: "WONG", hayCandidatas: false))
        #expect(!Logica.pideIA(encendida: true, via: .correoBanco, comercio: "WONG", hayCandidatas: false))
        #expect(Logica.pideIA(encendida: true, via: .correoBanco, comercio: "APPLE.COM/BILL", hayCandidatas: true))
    }

    @Test("La descripción se limpia solo si la persona no la tocó")
    func nota_soloSiNoLaToco() {
        #expect(Logica.nota(actual: "APPLE.COM/BILL", comercioQueLlego: "APPLE.COM/BILL", limpio: "Apple") == "Apple")
        #expect(Logica.nota(actual: "Mi suscripción", comercioQueLlego: "APPLE.COM/BILL", limpio: "Apple") == nil)
        #expect(Logica.nota(actual: "Apple", comercioQueLlego: "Apple", limpio: "Apple") == nil)
        #expect(Logica.nota(actual: "APPLE.COM/BILL", comercioQueLlego: "APPLE.COM/BILL", limpio: nil) == nil)
    }
}
