//
//  BandejaIAServicioTests.swift
//  YalaTests
//
//  Capa de IA liviana de la Bandeja (2.3.1), de punta a punta con la IA fingida: dos cobros de Apple Pay «APPLE.COM/BILL»
//  entran por `ApplePayDraftService` con Apple One e iCloud planificados; la capa limpia el nombre, apunta la pareja que
//  dice la IA y la Bandeja (`InboxViewModel`) pregunta por las dos parejas correctas. Apagada, nada cambia. Sin el
//  permiso de IA aceptado con su texto vigente, ninguno de los tres caminos (Apple Pay, aviso y correo del banco) llama
//  a la IA (decisión de Jürgen del 3-dic-2026).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite(.serialized, .lastUsedAccountIsolated)
@MainActor
struct BandejaIAServicioTests {

    private let applePayDefaults: UserDefaults
    private let bankNoticeDefaults: UserDefaults

    init() {
        applePayDefaults = testDefaults(suiteName: "test.bandejaIA.applePay.\(UUID().uuidString)")!
        bankNoticeDefaults = testDefaults(suiteName: "test.bandejaIA.bankNotice.\(UUID().uuidString)")!
        iCloudSyncService.shared._testReset()
    }

    private func dic(_ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func planned(_ name: String, _ amount: Double, account: Account, context: ModelContext) throws -> ScheduledPayment {
        let payment = ScheduledPayment(name: name, amount: amount, currencyCode: account.currencyCode, account: account,
                                       nextDueDate: dic(2), dayOfMonth: 2, isVariableAmount: false)
        context.insert(payment)
        _ = ScheduledPaymentDraftService.createDraftForOccurrence(from: payment, date: payment.nextDueDate, context: context)
        try context.save()
        return payment
    }

    private func applePay(_ rawAmount: String, at date: Date, context: ModelContext) -> Int {
        ApplePayPendingStore.append(
            ApplePayPendingExpense(rawAmount: rawAmount, merchant: "APPLE.COM/BILL", savedAt: date.timeIntervalSince1970),
            defaults: applePayDefaults)
        return ApplePayDraftService.processPending(context: context, pendingStoreDefaults: applePayDefaults,
                                                   importQuiescent: true)
    }

    /// La IA fingida: nombre limpio y la candidata de importe más parecido. Apunta lo que recibió.
    private final class IAFingida {
        var peticiones: [BandejaIALogica.Peticion] = []
        var falla = false
    }

    private func encender(_ ia: IAFingida, almacen: UserDefaults = makeIsolatedDefaults(), permiso: Bool = true) {
        BandejaIAInterruptor.forzada = true
        BandejaIAServicio.permisoIA = { permiso }
        BandejaIAServicio.almacen = almacen
        BandejaIAServicio.transporte = { cargo, peticion in
            ia.peticiones.append(peticion)
            if ia.falla { throw URLError(.notConnectedToInternet) }
            return BandejaIAUITestRespuesta.responder(cargo, peticion)
        }
    }

    private func restaurar() {
        BandejaIAInterruptor.forzada = nil
        BandejaIAServicio.permisoIA = { AIConsentRevision.hasCurrentProcessingConsent() }
        BandejaIAServicio.almacen = .standard
        BandejaIAServicio.transporte = { _, peticion in try await BandejaIAServicio.pedir(peticion) }
    }

    private func appleOneEiCloud(_ context: ModelContext) throws -> (appleOne: ScheduledPayment, iCloud: ScheduledPayment) {
        let visa = makeTestAccount(context: context, name: "BCP Visa", currencyCode: "USD")
        return (try planned("Apple One", 14.58, account: visa, context: context),
                try planned("iCloud", 12.76, account: visa, context: context))
    }

    private func pendientesDeApplePay(_ context: ModelContext) throws -> [InboxDraft] {
        try context.fetch(FetchDescriptor<InboxDraft>()).filter { $0.status == .pending && $0.sourceType == .applePay }
    }

    @Test("Encendida: cada cobro limpia su nombre y la Bandeja pregunta por la pareja correcta (Apple One y iCloud)")
    func encendida_casoDeLaCard() async throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults()
        let ia = IAFingida()
        encender(ia, almacen: defaults)
        defer { restaurar() }
        let (appleOne, iCloud) = try appleOneEiCloud(context)

        #expect(applePay("$14.80", at: dic(1, 23, 50), context: context) == 1)
        await BandejaIAServicio.ultimaTanda?.value
        #expect(applePay("$12.72", at: dic(2, 1), context: context) == 1)
        await BandejaIAServicio.ultimaTanda?.value

        #expect(ia.peticiones.count == 2)
        #expect(ia.peticiones.allSatisfy { $0.candidatas.map(\.nombre).sorted() == ["Apple One", "iCloud"] })
        let cobros = try pendientesDeApplePay(context)
        #expect(cobros.count == 2)
        #expect(cobros.allSatisfy { $0.note == "Apple" }, "el nombre queda limpio")

        #expect(BandejaIAParejas.todas(defaults).count == 2)
        let vm = InboxViewModel()
        vm.distinctDefaults = defaults
        vm.setContext(context)
        let porImporte = Dictionary(uniqueKeysWithValues: vm.plannedQuestions.compactMap { q in
            q.arriving.amount.map { ($0, q.paymentID) }
        })
        #expect(vm.plannedQuestions.count == 2)
        #expect(porImporte[-14.80] == appleOne.id)
        #expect(porImporte[-12.72] == iCloud.id)
    }

    @Test("Dos cobros en la MISMA tanda de Apple Pay: cada pareja queda con su cobro aunque nazcan en el mismo milisegundo")
    func mismaTanda_cadaParejaConSuCobro() async throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults()
        let ia = IAFingida()
        encender(ia, almacen: defaults)
        defer { restaurar() }
        let (appleOne, iCloud) = try appleOneEiCloud(context)

        for (raw, at) in [("$14.80", dic(1, 23, 50)), ("$12.72", dic(2, 1))] {
            ApplePayPendingStore.append(
                ApplePayPendingExpense(rawAmount: raw, merchant: "APPLE.COM/BILL", savedAt: at.timeIntervalSince1970),
                defaults: applePayDefaults)
        }
        #expect(ApplePayDraftService.processPending(context: context, pendingStoreDefaults: applePayDefaults,
                                                    importQuiescent: true) == 2)
        await BandejaIAServicio.ultimaTanda?.value

        let cobros = try pendientesDeApplePay(context)
        let claves = Set(cobros.map { BandejaIAParejas.clave(of: $0) })
        #expect(claves.count == 2, "dos cobros, dos claves")
        #expect(BandejaIAParejas.todas(defaults).count == 2)
        let vm = InboxViewModel()
        vm.distinctDefaults = defaults
        vm.setContext(context)
        let porImporte = Dictionary(uniqueKeysWithValues: vm.plannedQuestions.compactMap { q in
            q.arriving.amount.map { ($0, q.paymentID) }
        })
        #expect(porImporte[-14.80] == appleOne.id)
        #expect(porImporte[-12.72] == iCloud.id)
    }

    @Test("La clave de un cargo distingue la fecha y el importe aunque coincida el instante de llegada")
    func clave_distingue() {
        let llegada = Date(timeIntervalSinceReferenceDate: 1_000)
        let k1 = BandejaIAParejas.clave(draftKey: "applePay@1", fecha: llegada, importe: -14.80)
        let k2 = BandejaIAParejas.clave(draftKey: "applePay@1", fecha: llegada.addingTimeInterval(3600), importe: -12.72)
        #expect(k1 != k2)
        #expect(k1 == BandejaIAParejas.clave(draftKey: "applePay@1", fecha: llegada, importe: -14.80))
    }

    @Test("Apagada: no se llama a la IA y la Bandeja pregunta con las reglas (desde L09, las dos parejas por importe)")
    func apagada_comoAntes() async throws {
        let context = try makeTestContext()
        let ia = IAFingida()
        encender(ia)
        BandejaIAInterruptor.forzada = false
        defer { restaurar() }
        _ = try appleOneEiCloud(context)

        #expect(applePay("$14.80", at: dic(1, 23, 50), context: context) == 1)
        #expect(applePay("$12.72", at: dic(2, 1), context: context) == 1)
        await BandejaIAServicio.ultimaTanda?.value

        #expect(ia.peticiones.isEmpty)
        #expect(try pendientesDeApplePay(context).allSatisfy { $0.note == "APPLE.COM/BILL" })
        let vm = InboxViewModel()
        vm.distinctDefaults = makeIsolatedDefaults()
        vm.setContext(context)
        #expect(vm.plannedQuestions.count == 2)
    }

    @Test("Con la IA caída no cambia nada: las reglas siguen y no se apunta ninguna pareja")
    func iaCaida_respaldoDeReglas() async throws {
        let context = try makeTestContext()
        let ia = IAFingida()
        ia.falla = true
        let defaults = makeIsolatedDefaults()
        encender(ia, almacen: defaults)
        defer { restaurar() }
        _ = try appleOneEiCloud(context)

        #expect(applePay("$14.80", at: dic(1, 23, 50), context: context) == 1)
        await BandejaIAServicio.ultimaTanda?.value

        #expect(ia.peticiones.count == 1)
        #expect(try pendientesDeApplePay(context).first?.note == "APPLE.COM/BILL")
        #expect(BandejaIAParejas.todas(defaults).isEmpty)
    }

    @Test("La descripción que la persona ya cambió no se pisa con el nombre limpio")
    func notaEditada_noSePisa() async throws {
        let context = try makeTestContext()
        let ia = IAFingida()
        encender(ia)
        defer { restaurar() }
        let draft = InboxDraft(note: "Mi plan familiar", amount: -14.80, date: dic(1), sourceType: .applePay,
                               evidence: "APPLE.COM/BILL", status: .pending)
        context.insert(draft)
        try context.save()

        let cambio = await BandejaIAServicio.ordenar(
            BandejaIAServicio.Pendiente(draft: draft, via: .applePay, comercio: "APPLE.COM/BILL", divisa: "USD",
                                        medioDePago: nil), context: context)
        #expect(!cambio)
        #expect(draft.note == "Mi plan familiar")
    }

    @Test("Las parejas: una nueva del mismo cargo sustituye a la anterior, y «Vaciar datos» las retira")
    func parejas_almacen() {
        let defaults = makeIsolatedDefaults()
        let a = UUID(), b = UUID()
        BandejaIAParejas.apuntar(draftKey: "applePay@1", paymentID: a, defaults)
        BandejaIAParejas.apuntar(draftKey: "applePay@1", paymentID: b, defaults)
        BandejaIAParejas.apuntar(draftKey: "emailAlert@2", paymentID: a, defaults)
        #expect(BandejaIAParejas.todas(defaults) == ["applePay@1": b, "emailAlert@2": a])
        DataWipeService.removeRowDerivedKeys(from: defaults)
        #expect(BandejaIAParejas.todas(defaults).isEmpty)
    }

    // MARK: - El permiso de IA (decisión de Jürgen, 3-dic-2026)

    enum Camino: String, CaseIterable, CustomTestStringConvertible {
        case applePay, avisoBanco, correoBanco
        var testDescription: String { rawValue }
    }

    /// Hace llegar un cargo por `camino` con Apple One e iCloud planificados y devuelve cuántas veces se llamó a la IA.
    private func llamadas(por camino: Camino, permiso: Bool) async throws -> Int {
        let context = try makeTestContext()
        let ia = IAFingida()
        encender(ia, permiso: permiso)
        defer { restaurar() }
        _ = try appleOneEiCloud(context)

        switch camino {
        case .applePay:
            #expect(applePay("$14.80", at: dic(1, 23, 50), context: context) == 1)
        case .avisoBanco:
            let text = "Consumo con tu tarjeta\nRealizaste un consumo de S/ 12.50 con tu Tarjeta de Débito BCP ****4417 en TAMBO+ MIRAFLORES."
            let reading = try #require(BankNoticeParser.read(text, bankHint: .bcp))
            BankNoticePendingStore.append(
                BankNoticePendingEntry(rawText: text, bank: .bcp, reading: reading, receivedAt: dic(2).timeIntervalSince1970),
                defaults: bankNoticeDefaults)
            #expect(BankNoticeDraftService.processPending(
                context: context, pendingStoreDefaults: bankNoticeDefaults, importQuiescent: true) == 1)
        case .correoBanco:
            let json: [String: Any] = [
                "id": UUID().uuidString.lowercased(), "received_at_ms": dic(2).timeIntervalSince1970 * 1000,
                "kind": "expense", "amount": 14.8, "currency": "USD", "merchant": "APPLE.COM/BILL",
                "date": "2026-12-02", "bank": "BCP", "account_last4": "4321",
            ]
            let dto = try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: json))
            #expect(BankEmailDraftService.materialize([dto], context: context, defaults: makeIsolatedDefaults()) == 1)
        }
        await BandejaIAServicio.ultimaTanda?.value
        return ia.peticiones.count
    }

    @Test("Sin el permiso de IA no sale nada a la IA, por ningún camino", arguments: Camino.allCases)
    func sinPermiso_ceroLlamadas(_ camino: Camino) async throws {
        #expect(try await llamadas(por: camino, permiso: false) == 0)
    }

    @Test("Con el permiso de IA, cada camino llama a la IA", arguments: Camino.allCases)
    func conPermiso_llama(_ camino: Camino) async throws {
        #expect(try await llamadas(por: camino, permiso: true) == 1)
    }

    @Test("Sin el permiso, Apple Pay no cae en la sugerencia de 2.3: la capa lo toma y el borrador queda como llegó")
    func sinPermiso_applePayQuedaComoLlego() async throws {
        let context = try makeTestContext()
        let ia = IAFingida()
        encender(ia, permiso: false)
        defer { restaurar() }
        let draft = InboxDraft(note: "APPLE.COM/BILL", amount: -14.80, date: dic(1), sourceType: .applePay,
                               evidence: "APPLE.COM/BILL", status: .pending)
        context.insert(draft)
        try context.save()
        let pendiente = BandejaIAServicio.Pendiente(draft: draft, via: .applePay, comercio: "APPLE.COM/BILL",
                                                    divisa: "USD", medioDePago: nil)

        #expect(BandejaIAServicio.lanzar([pendiente], context: context), "sin permiso la capa toma el cargo y no hace nada")
        await BandejaIAServicio.ultimaTanda?.value
        // Retirado entre la llegada y la llamada: `ordenar` vuelve a mirarlo.
        #expect(await BandejaIAServicio.ordenar(pendiente, context: context) == false)
        #expect(ia.peticiones.isEmpty)
        #expect(draft.note == "APPLE.COM/BILL")
    }
}
