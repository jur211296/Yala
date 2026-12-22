//
//  BandejaOrigenYalaWebTests.swift
//  YalaTests
//
//  YAL-31: lo apuntado en Yala web sale en la Bandeja con su etiqueta «Yala web». Se lee como `.yalaWeb` y se sigue
//  guardando como `automation` + «Yala web», para que un iPhone con otra versión y la propia web lo reconozcan.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Bandeja · origen «Yala web» (YAL-31)", .serialized)
@MainActor
struct BandejaOrigenYalaWebTests {

    private func webDTO() throws -> BankEmailDraftDTO {
        try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: [
            "id": "cccccccc-cccc-4ccc-8ccc-cccccccccccc", "received_at_ms": 1_800_000_000_000.0, "kind": "expense",
            "amount": 25.0, "currency": "PEN", "merchant": "Almuerzo", "date": "2027-01-15", "source": "web",
        ]))
    }

    // MARK: - Leer y guardar

    @Test("Lo guardado se lee por su valor y su evidencia; solo la evidencia exacta es la web")
    func resolve() {
        #expect(DraftSourceType.resolve(raw: "automation", evidence: "Yala web") == .yalaWeb)
        #expect(DraftSourceType.resolve(raw: "automation", evidence: "BCP") == .automation)
        #expect(DraftSourceType.resolve(raw: "automation", evidence: nil) == .automation)
        #expect(DraftSourceType.resolve(raw: "emailAlert", evidence: "Yala web") == .emailAlert)
        #expect(DraftSourceType.resolve(raw: "manual", evidence: "Yala web") == .manual)
        #expect(DraftSourceType.resolve(raw: "algoNuevo", evidence: "Yala web") == nil)
    }

    @Test("En disco sigue siendo «automation» con la evidencia, al crearlo y al cambiarle el origen")
    func storedValue() {
        #expect(DraftSourceType.yalaWeb.storedRaw == "automation")
        for type in [DraftSourceType.voice, .automation, .aiConnector, .bankStatement, .manual] {
            #expect(type.storedRaw == type.rawValue)
        }
        let created = InboxDraft(note: "x", amount: -1, sourceType: .yalaWeb)
        #expect(created.sourceTypeRaw == "automation" && created.evidence == "Yala web")
        #expect(created.sourceType == .yalaWeb)

        let changed = InboxDraft(note: "x", amount: -1, sourceType: .voice)
        changed.sourceType = .yalaWeb
        #expect(changed.sourceTypeRaw == "automation" && changed.evidence == "Yala web")
        #expect(changed.sourceType == .yalaWeb)
    }

    @Test("Un borrador de antes, ya guardado, toma la etiqueta sin migrar nada")
    func existingDraft() throws {
        let context = try makeTestContext()
        let old = InboxDraft(note: "Almuerzo", amount: -25, sourceType: .automation, evidence: "Yala web")
        context.insert(old)
        try context.save()
        let read = try #require(try context.fetch(FetchDescriptor<InboxDraft>()).first)
        #expect(read.sourceTypeRaw == "automation")
        #expect(read.sourceType == .yalaWeb)
        #expect(read.sourceDisplayName == "Yala web")
    }

    @Test("Lo que llega de la web por la cola entra con su origen y el valor guardado de siempre")
    func arrival() throws {
        let context = try makeTestContext()
        #expect(BankEmailDraftService.materialize(
            [try webDTO()], context: context, defaults: makeIsolatedDefaults(prefix: "yalaWebOrigen")) == 1)
        let draft = try #require(try context.fetch(FetchDescriptor<InboxDraft>()).first)
        #expect(draft.sourceType == .yalaWeb)
        #expect(draft.sourceTypeRaw == "automation" && draft.evidence == "Yala web" && draft.rawText == "Yala web")
    }

    // MARK: - Nombre e icono

    @Test("Etiqueta e icono propios; la automatización y el aviso del banco conservan los suyos")
    func nameAndIcon() {
        let web = InboxDraft(note: "x", amount: -1, sourceType: .yalaWeb)
        #expect(web.sourceDisplayName == L10n.Inbox.sourceYalaWeb)
        #expect(web.sourceIcon == "globe")
        let automation = InboxDraft(note: "x", amount: -1, sourceType: .automation, evidence: "Atajo propio")
        #expect(automation.sourceDisplayName == L10n.Inbox.sourceAutomation)
        #expect(automation.sourceIcon == "gearshape.fill")
        let bank = InboxDraft(note: "x", amount: -1, sourceType: .automation, evidence: "BCP")
        #expect(bank.sourceDisplayName != L10n.Inbox.sourceYalaWeb)
        #expect(bank.sourceDisplayName != L10n.Inbox.sourceAutomation)
    }

    @Test("La etiqueta está en los 16 idiomas y dice «Yala web»")
    func everyLanguage() throws {
        let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Yala/Resources")
        let folders = try FileManager.default.contentsOfDirectory(at: resources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "lproj" }
        #expect(folders.count == 16)
        for folder in folders {
            let strings = NSDictionary(contentsOf: folder.appendingPathComponent("Localizable.strings"))
            #expect(strings?["inbox.sourceYalaWeb"] as? String == "Yala web", "\(folder.lastPathComponent)")
        }
    }

    @Test("Unido a otra fuente, la web también sale con su nombre y su icono")
    func joinedSources() throws {
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let paidAt = Date(timeIntervalSince1970: 1_800_000_000)
        let applePay = InboxDraft(note: "Starbucks", amount: -27.3, date: paidAt, account: account, sourceType: .applePay,
                                  rawText: "S/27.30", evidence: "Starbucks")
        context.insert(applePay)
        try context.save()
        let web = InboxDraft(note: "Starbucks", amount: -27.3, date: paidAt, account: account, sourceType: .yalaWeb,
                             rawText: "Yala web")
        context.insert(web)
        let outcome = InboxArrivalJoin.joinBeforeSave(
            [InboxArrivalJoin.Arrival(draft: web, currencyCode: "PEN")], context: context)
        #expect(outcome.joinedCount == 1)
        let sources = try #require(applePay.joinedSources)
        #expect(sources.contains(InboxJoinedSource(name: "Yala web", icon: "globe")))
    }

    // MARK: - Lo que no cambia en la Bandeja

    @Test("Sale en Pendientes y no en «De tu IA»")
    func filters() throws {
        let context = try makeTestContext()
        context.insert(InboxDraft(note: "Web", amount: -25, sourceType: .yalaWeb))
        context.insert(InboxDraft(note: "IA", amount: -30, sourceType: .aiConnector, evidence: "Claude"))
        try context.save()
        let viewModel = InboxViewModel()
        viewModel.setContext(context)
        viewModel.loadData()
        #expect(Set(viewModel.filteredDrafts(for: .pending).map(\.note)) == ["Web", "IA"])
        #expect(viewModel.filteredDrafts(for: .fromAI).map(\.note) == ["IA"])
    }

    @Test("Conserva lo que ya podía hacer: compartir, hacer recurrente, unirse, aportar comercio, avisar y descartarse")
    func sameBehaviour() {
        #expect(DraftConversionEligibilityLogic.convertibleSources.contains(.yalaWeb))
        #expect(RecurringFromRecordLogic.offersApproveAndMakeRecurring(
            sourceType: .yalaWeb, sourceScheduledPaymentID: nil, isPending: true))
        #expect(InboxMatchLogic.source(for: .yalaWeb, isBankNotice: false) == .web)
        #expect(ComerciosEnComunTipo.sourceContributes(.yalaWeb))
        #expect(!DraftSourceType.yalaWeb.isFromGroup && !DraftSourceType.yalaWeb.blocksInboxDismissal)

        var notice = PendingInboxNotification()
        notice.count(sourceTypeRaw: InboxDraft(note: "x", amount: -1, sourceType: .yalaWeb).sourceTypeRaw)
        #expect(notice.automations == 1)
    }

    @Test("Lo de la web no cuenta como el primer aviso del banco que espera la guía de Avisos")
    func bankNoticeGuide() {
        let web = InboxDraft(note: "x", amount: -1, sourceType: .automation, evidence: "Yala web")
        let arrival = IntegracionGuiaLlegada(fuente: web.sourceType, creadoEn: .now, evidencia: web.evidence)
        #expect(!IntegracionGuiaEscucha.cuenta(arrival, guia: .avisos, desde: .now, app: .other))
    }
}
