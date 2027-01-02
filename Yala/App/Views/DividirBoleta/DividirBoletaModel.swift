//
//  DividirBoletaModel.swift
//  Yala
//
//  El motor de «Dividir una boleta» (maqueta 1A, 26-nov-2026). Las personas son valores escritos al vuelo: nada de
//  `SplitMember` ni de grupo, y nada se guarda salvo, si la persona lo pide, el borrador de su parte. La lectura es la de
//  Grupos (`ReceiptSplitService.readPhoto`, tarea `receipt.photo`, cupo diario de recibos) y se hace UNA vez, al tocar
//  «Repartir», con la frase de quién comió qué en la misma llamada.
//
//  Desde la 2.4 (YAL-942) la boleta llega por tres caminos: la foto, dictada entera (`ReceiptSplitService.readNote`, que va
//  con la nota ya transcrita y no gasta otro recibo) o escrita línea por línea, sin IA. Los tres acaban en `lines`.
//

import Observation
import SwiftUI

@MainActor
@Observable
final class DividirBoletaModel {

    /// Los pasos de la hoja.
    enum Step: Equatable {
        /// Foto (Cámara, Fotos o Archivo), dictar o escribir.
        case source
        /// ¿Entre quiénes?, ¿cómo lo dividimos? y la frase opcional. Aquí se lee la foto.
        case who
        /// Sin lectura (la IA no pudo o no hay cupo): el total escrito a mano.
        case manualTotal
        /// Las líneas, quién comió cada una y los extras.
        case review
        /// Quién pagó, lo que debe cada uno, la imagen y mi parte.
        case result
    }

    /// Por dónde llegó la boleta.
    enum Origin: Equatable {
        case photo, dictated, written
    }

    /// La lectura de la foto o de lo dictado. Una boleta escrita no se lee: nace `.read`.
    enum ReadPhase: Equatable {
        case idle
        case reading
        case failure(GroupCaptureFailure)
        case read
    }

    let currencyCode: String

    var step: Step = .source
    private(set) var origin: Origin = .photo
    private(set) var photo: UIImage?
    /// La boleta dictada, ya transcrita: se corrige en «¿Entre quiénes?» y se lee al tocar «Repartir».
    var note = ""
    private(set) var readPhase: ReadPhase = .idle
    private(set) var people: [DividirBoletaPerson]
    var mode: DividirBoletaMode = .byLines
    var phrase = ""
    var lines: [ReceiptSplitLine] = []
    private(set) var unmatchedNames: [String] = []
    /// Las propinas y servicios que añadió la persona: no son de la boleta, y el aviso de «el total impreso no cuadra»
    /// no los cuenta.
    private(set) var addedLineIDs: Set<UUID> = []
    private(set) var merchant: String?
    /// El nombre de la salida que lleva la imagen arriba («Cena del domingo»). Nace con el local que leyó la IA y la
    /// persona lo cambia en el resultado; vacío, la imagen no lleva título (nunca «BOLETA» a secas).
    var outingTitle = ""
    private(set) var readCurrency: String?
    /// La moneda que eligió la persona en la lista. Cambia la moneda de los montos, no los convierte.
    private(set) var chosenCurrency: String?
    private(set) var printedTotal: Double?
    /// Quién pagó. Por defecto, yo (Jürgen: «no asumamos que siempre pague yo», pero es lo normal).
    var payerID: String
    /// La imagen que se comparte: qué cuenta y con qué diseño.
    var imageKind: DividirBoletaImageKind = .summary
    var imageStyle: DividirBoletaImageStyle = .light
    /// Lo que se va marcando y escribiendo en la hoja de una línea. Vive aquí y no en la hoja: si iOS rehace la hoja sin
    /// cerrarla, no se pierde (regla de `swiftui-ds.md`). Solo cambia la línea al tocar Listo (`commitLineDraft`).
    var lineDraft = DividirBoletaLineDraft.empty
    /// La línea que se está escribiendo con «Agregar línea»: no entra en la boleta hasta guardarla.
    private(set) var newLine: ReceiptSplitLine?

    private var task: Task<Void, Never>?

    init(meName: String, currencyCode: String) {
        let me = DividirBoletaPerson(name: meName, isMe: true)
        self.people = [me]
        self.payerID = me.id
        self.currencyCode = currencyCode
    }

    var me: DividirBoletaPerson? { people.first(where: \.isMe) }
    var effectiveCurrency: String { chosenCurrency ?? readCurrency ?? currencyCode }
    var canSplitPeople: Bool { people.count >= 2 }
    /// «Repartir»: dos personas o más y, si la boleta es dictada y no se ha leído, algo que leer.
    var canSplit: Bool { canSplitPeople && (origin != .dictated || readPhase == .read || !trimmedNote.isEmpty) }
    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isReading: Bool { readPhase == .reading }

    /// El reparto ya hecho, para la revisión y el resultado.
    struct Calculation: Equatable {
        /// Lo que le toca a cada uno, en céntimos.
        let shares: [String: Int]
        let totalCents: Int
        let canContinue: Bool
        let summary: DividirBoletaLogic.Summary?
    }

    /// Lo que decide el reparto: si no cambia, el reparto tampoco.
    private struct CalculationKey: Equatable {
        let lines: [ReceiptSplitLine]
        let people: [DividirBoletaPerson]
        let mode: DividirBoletaMode
        let payerID: String
    }

    @ObservationIgnored private var cachedCalculation: (key: CalculationKey, value: Calculation)?

    /// El reparto se calcula una vez por cambio (encargo del 29-nov-2026): la revisión lo leía una vez por fila de
    /// «A cada uno», otra para el total, otra para el botón y otra para el borrador de mi parte, en cada pasada.
    var calculation: Calculation {
        let key = CalculationKey(lines: lines, people: people, mode: mode, payerID: payerID)
        if let cachedCalculation, cachedCalculation.key == key { return cachedCalculation.value }
        #if DEBUG
        DividirBoletaRenderProbe.countShareCalculation()
        #endif
        let shares = DividirBoletaLogic.shareCents(lines, people: people, mode: mode)
        let value = Calculation(
            shares: shares,
            totalCents: ReceiptSplitLogic.totalCents(DividirBoletaLogic.effectiveLines(lines, mode: mode)),
            canContinue: !shares.isEmpty && !shares.values.contains { $0 < 0 },
            summary: DividirBoletaLogic.summary(lines, people: people, mode: mode, payerID: payerID)
        )
        cachedCalculation = (key, value)
        return value
    }

    var summary: DividirBoletaLogic.Summary? { calculation.summary }

    var shareCents: [String: Int] { calculation.shares }

    var canContinueFromReview: Bool { calculation.canContinue }

    var payer: DividirBoletaPerson? { people.first { $0.id == payerID } }

    // MARK: - Foto

    /// Una foto nueva vuelve a empezar la lectura (lo leído de la anterior no vale para esta).
    func choosePhoto(_ image: UIImage) {
        begin(.photo)
        photo = image
        step = .who
    }

    /// Empieza una boleta por ese camino: lo que hubiera del anterior no vale para esta.
    private func begin(_ origin: Origin) {
        cancelReading()
        self.origin = origin
        photo = nil
        note = ""
        clearRead()
    }

    func failToOpenFile() {
        begin(.photo)
        readPhase = .failure(.unreadableFile)
        step = .who
    }

    func failCamera() {
        begin(.photo)
        readPhase = .failure(.camera)
        step = .who
    }

    /// «Otra foto» y ‹: de vuelta a foto, dictar o escribir, sin perder los nombres. Lo escrito a mano se conserva por si
    /// vuelve a elegir Escribir: nadie más lo tiene.
    func chooseAnotherPhoto() {
        if origin == .written { cancelReading() } else { begin(.photo) }
        step = .source
    }

    // MARK: - Dictar y escribir

    /// La boleta dictada entera: el texto se puede corregir y se lee al tocar «Repartir», con los nombres.
    func useDictated(_ text: String) {
        let heard = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !heard.isEmpty else { return }
        begin(.dictated)
        note = heard
        step = .who
    }

    /// Escribir la boleta: la misma lista de líneas, vacía. Si ya había una escrita, sigue donde estaba.
    func startWritten() {
        if origin != .written || readPhase != .read {
            begin(.written)
            readPhase = .read
        }
        step = .who
    }

    /// Lo dictado no se pudo leer: a la lista vacía, con las personas que ya están.
    func writeInstead() {
        startWritten()
        if canSplitPeople { step = .review }
    }

    func chooseCurrency(_ code: String) {
        guard CurrencyCode(rawValue: code) != nil, code != effectiveCurrency else { return }
        chosenCurrency = code
        DS.Haptic.selection()
    }

    // MARK: - Personas

    /// Añade a alguien por su nombre. `false` si el nombre está vacío, repetido o ya no caben más.
    @discardableResult
    func addPerson(named raw: String) -> Bool {
        guard people.count < DividirBoletaLogic.maxPeople,
              let name = DividirBoletaLogic.cleanedName(raw, existing: people) else { return false }
        people.append(DividirBoletaPerson(name: name))
        DS.Haptic.selection()
        return true
    }

    /// Lo dictado se suma a lo que ya estaba escrito, que la persona puede corregir antes de «Repartir».
    func appendDictated(_ text: String) {
        let heard = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !heard.isEmpty else { return }
        let current = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        phrase = current.isEmpty ? heard : "\(current) \(heard)"
    }

    /// Quita a alguien (nunca a mí). Sale también de las líneas y, si había pagado, paga «Yo».
    func removePerson(_ id: String) {
        guard let person = people.first(where: { $0.id == id }), !person.isMe else { return }
        people.removeAll { $0.id == id }
        lines = DividirBoletaLogic.removing(id, from: lines, order: people.map(\.id))
        if payerID == id, let me { payerID = me.id }
        DS.Haptic.selection()
    }

    // MARK: - Leer

    /// «Repartir»: si la foto (o lo dictado) ya se leyó, o la boleta es escrita, a la revisión sin volver a leer (no gasta
    /// otro recibo); si no, la lee.
    func split() {
        guard canSplit else { return }
        if readPhase == .read {
            step = .review
            return
        }
        switch origin {
        case .photo:
            guard let photo else { return }
            read { currency, people in
                try await ReceiptSplitService.shared.readPhoto(
                    image: photo, phrase: self.mode == .byLines ? self.phrase : "", currency: currency, people: people)
            }
        case .dictated:
            let text = trimmedNote
            read { currency, people in
                try await ReceiptSplitService.shared.readNote(text: text, currency: currency, people: people)
            }
        case .written:
            return
        }
    }

    /// Si la lectura lleva una frase que puede nombrar a alguien: entonces viajan los nombres de la boleta.
    var hasPhraseToRead: Bool {
        if origin == .dictated { return !trimmedNote.isEmpty }
        return mode == .byLines && !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func read(
        _ request: @escaping (VisionCurrencyContext, [ReceiptPeopleMatcher.Member]) async throws -> ReceiptSplitResponse
    ) {
        readPhase = .reading
        let currency = VisionCurrencyContext(mainCurrency: currencyCode, accountCurrencies: [currencyCode])
        let travelling = ReceiptNamesConsent.travelling(DividirBoletaLogic.matcherMembers(people))
        task = Task {
            #if DEBUG
            if let profile = UITestHooks.receiptSplitProfile {
                await uiTestReply(profile)
                return
            }
            #endif
            do {
                apply(try await request(currency, travelling))
            } catch {
                handle(error)
            }
        }
    }

    func cancelReading() {
        task?.cancel()
        task = nil
        if readPhase == .reading { readPhase = .idle }
    }

    /// Lo leído pasa a líneas con las personas de la boleta (el mismo casado de nombres que Grupos).
    func apply(_ response: ReceiptSplitResponse) {
        guard !Task.isCancelled else { return }
        // Lo que la frase dice de la propina, el servicio o los impuestos entra (encargo del 29-nov-2026).
        let draft = ReceiptSplitDraftLogic.draft(
            from: response, members: DividirBoletaLogic.matcherMembers(people), includesSaidExtras: true)
        lines = draft.lines
        unmatchedNames = draft.unmatchedNames
        addedLineIDs = []
        merchant = response.merchant?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        outingTitle = String((merchant ?? "").prefix(DividirBoletaLogic.maxTitleLength))
        readCurrency = response.currency.flatMap { CurrencyCode(rawValue: $0) != nil ? $0 : nil }
        printedTotal = response.printedTotal
        readPhase = .read
        step = .review
        DS.Haptic.success()
    }

    private func handle(_ error: Error) {
        guard !Task.isCancelled else { return }
        #if DEBUG
        print("DividirBoletaModel: Error: \(error)")
        #endif
        readPhase = .failure(GroupCaptureModel.failure(
            for: error,
            source: origin == .dictated ? .voice : .photo,
            isConnected: NetworkMonitor.shared.isConnected,
            isPro: FeatureGateService.shared.isProUser
        ))
        DS.Haptic.error()
    }

    private func clearRead() {
        readPhase = .idle
        lines = []
        addedLineIDs = []
        unmatchedNames = []
        merchant = nil
        outingTitle = ""
        readCurrency = nil
        chosenCurrency = nil
        printedTotal = nil
        newLine = nil
    }

    // MARK: - A mano

    /// «Apuntarlo a mano»: sin lectura, el total escrito se reparte por igual.
    func startManualTotal() {
        cancelReading()
        step = .manualTotal
    }

    func useManualTotal(_ amount: Double) {
        guard amount >= 0.01 else { return }
        lines = [ReceiptSplitLine(description: L10n.DividirBoleta.manualLineName, amount: amount, kind: .item)]
        unmatchedNames = []
        addedLineIDs = []
        merchant = nil
        outingTitle = ""
        readCurrency = nil
        chosenCurrency = nil
        printedTotal = nil
        mode = .equal
        readPhase = .read
        step = .review
    }

    // MARK: - Edición de líneas (la de Grupos)

    func update(_ id: UUID, _ change: (inout ReceiptSplitLine) -> Void) {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return }
        change(&lines[index])
        DS.Haptic.selection()
    }

    func setEveryone(for lineID: UUID) {
        update(lineID) { $0.assignees = []; $0.needsReview = false; $0.split = nil }
    }

    func toggle(_ personID: String, in lineID: UUID) {
        update(lineID) { line in
            line.needsReview = false
            if line.assignees.contains(personID) { line.assignees.remove(personID) } else { line.assignees.insert(personID) }
            if line.assignees.isEmpty { line.split = nil }
        }
    }

    /// Abre la hoja de una línea con lo que tiene hoy.
    func beginLineDraft(_ lineID: UUID) {
        newLine = nil
        guard let line = lines.first(where: { $0.id == lineID }) else { return }
        lineDraft = DividirBoletaLogic.lineDraft(for: line, people: people)
    }

    /// «Agregar línea»: una vacía, entre todos, en la misma hoja. También sirve para lo que la foto no leyó.
    func beginNewLine() {
        let line = ReceiptSplitLine(description: "", amount: 0, kind: .item)
        newLine = line
        lineDraft = DividirBoletaLogic.lineDraft(for: line, people: people)
    }

    /// Las líneas de la boleta, más la nueva mientras se escribe.
    private var linesInSheet: [ReceiptSplitLine] { lines + [newLine].compactMap { $0 } }

    /// La línea de la hoja, como está guardada.
    var lineInSheet: ReceiptSplitLine? { linesInSheet.first { $0.id == lineDraft.lineID } }

    /// Las líneas con el nombre y el monto escritos en la hoja, antes de guardar.
    var linesWithDraft: [ReceiptSplitLine] {
        DividirBoletaLogic.editing(lineDraft, in: linesInSheet, order: people.map(\.id))
    }

    /// Lo que vale la línea de la hoja ahora mismo, en céntimos.
    var draftLineCents: Int {
        DividirBoletaLogic.priceCents(lineDraft) ?? lineInSheet.map { ReceiptSplitLogic.cents($0.amount) } ?? 0
    }

    /// Si se puede guardar: un monto válido y, si se reparte por persona, que lo escrito cuadre con él.
    var canCommitLineDraft: Bool {
        guard lineInSheet != nil, let cents = DividirBoletaLogic.priceCents(lineDraft) else { return false }
        return mode == .equal || DividirBoletaLogic.canConfirm(lineDraft, lineCents: cents)
    }

    /// Listo en la hoja de la línea: la línea pasa a tener ese nombre, ese monto, esos marcados y ese reparto. Cancelar no
    /// llama aquí. Con «Por igual» la hoja no enseña a las personas, así que no toca quién la paga.
    func commitLineDraft() {
        guard canCommitLineDraft else { return }
        var saved = linesWithDraft
        if let newLine, let index = saved.firstIndex(where: { $0.id == newLine.id }), saved[index].description.isEmpty {
            saved[index].description = L10n.DividirBoleta.lineProduct
        }
        lines = mode == .equal ? saved : DividirBoletaLogic.applying(lineDraft, to: saved, order: people.map(\.id))
        newLine = nil
    }

    func setExtraShare(_ share: ReceiptExtraShare, for lineID: UUID) {
        update(lineID) { $0.extraShare = share; $0.assignees = [] }
    }

    func toggleExtraPerson(_ personID: String, in lineID: UUID) {
        update(lineID) { line in
            if line.extraShare != .people { line.extraShare = .people; line.assignees = [] }
            if line.assignees.contains(personID) { line.assignees.remove(personID) } else { line.assignees.insert(personID) }
            if line.assignees.isEmpty { line.extraShare = .excluded }
        }
    }

    /// Borrar un gasto rehace las propinas en %: la del 10 % sigue siendo el 10 % de lo que queda.
    func delete(_ ids: Set<UUID>) {
        lines = ReceiptSplitLogic.refreshingPercents(lines.filter { !ids.contains($0.id) })
        DS.Haptic.warning()
    }

    /// Guarda la hoja de una propina, servicio o impuesto: nueva, o una que ya estaba (de la IA o de la persona).
    func saveExtra(_ draft: DividirBoletaExtraDraft) {
        var saved = draft
        if saved.lineID == nil {
            let id = UUID()
            saved.lineID = id
            addedLineIDs.insert(id)
        }
        lines = DividirBoletaLogic.applying(saved, to: lines)
    }

    /// Lo que suman las líneas que trajo la boleta (sin lo añadido a mano): es lo que se compara con el total impreso. Una
    /// propina que pidió la frase tampoco cuenta si sin ella cuadra (`ReceiptSplitLogic.readTotal(_:against:)`).
    var readLinesTotal: Double {
        ReceiptSplitLogic.readTotal(lines.filter { !addedLineIDs.contains($0.id) }, against: printedTotal)
    }

    // MARK: - UI test

    #if DEBUG
    /// Lo que «lee» la hoja sin red con `-uitest-receipt-split`: la boleta de la maqueta, 7 líneas para Yo, Carla, Martín
    /// y Rocío, con la propina del 10 % aparte. `trial` y `daily` imitan los fallos del gateway.
    private func uiTestReply(_ profile: String) async {
        do {
            try await Task.sleep(for: .milliseconds(900))
        } catch {
            return
        }
        switch profile {
        case "trial": handle(ReceiptSplitError.network(ProxyErrorMapper.trialExhaustedResponse()))
        case "daily": handle(ReceiptSplitError.network(ProxyErrorMapper.quotaResponse(type: "yala_quota_daily")))
        case "boleta-propina": apply(Self.uiTestBoletaResponse(tipPeople: ["@all"]))
        case "boleta-nueve": apply(Self.uiTestNueveResponse(assigns: true))
        case "boleta-nueve-respaldo": apply(Self.uiTestNueveResponse(assigns: false))
        default: apply(Self.uiTestBoletaResponse())
        }
    }

    /// El caso dictado de YAL-908: nueve personas, «Llano» por Gianno, «Raquel» por Raqs y Pedro, que no está. `assigns`:
    /// con lo que contesta la IA cuando recibe los nombres; sin él, el respaldo (la respuesta del gateway anterior).
    static func uiTestNueveResponse(assigns: Bool) -> ReceiptSplitResponse {
        func item(_ name: String, _ amount: Double, _ people: [String], _ assigned: [String]) -> ReceiptSplitResponse.Line {
            .init(description: name, amount: amount, kind: "item", people: people, assigned: assigns ? assigned : nil)
        }
        return ReceiptSplitResponse(
            merchant: "Cevichería El Muelle",
            currency: "PEN",
            printedTotal: 230,
            lines: [
                item("Lomo saltado", 48, ["Llano"], ["Gianno"]),
                item("Ceviche clásico", 42, ["Raquel"], ["Raqs"]),
                item("Ají de gallina", 36, ["Raquel", "Llano"], ["Raqs", "Gianno"]),
                item("Arroz con mariscos", 45, ["Pedro"], ["?Pedro"]),
                item("Chicha morada 1 L", 24, ["@all"], ["@all"]),
                item("Cerveza ×2", 35, ["@me", "Davico"], ["@me", "Davico"]),
            ]
        )
    }

    /// `tipPeople`: `["@all"]` imita la propina que la persona dijo en el texto (perfil `boleta-propina`).
    static func uiTestBoletaResponse(tipPeople: [String] = []) -> ReceiptSplitResponse {
        ReceiptSplitResponse(
        merchant: "Cevichería El Muelle",
        currency: "PEN",
        printedTotal: 260.70,
        lines: [
            .init(description: "Ceviche clásico", amount: 42, kind: "item", people: ["@me"]),
            .init(description: "Lomo saltado", amount: 48, kind: "item", people: ["Martín"]),
            .init(description: "Ají de gallina", amount: 36, kind: "item", people: ["Carla"]),
            .init(description: "Arroz con mariscos", amount: 45, kind: "item", people: ["Rocío"]),
            .init(description: "Chicha morada 1 L", amount: 24, kind: "item", people: []),
            .init(description: "Gaseosa 500 ml ×2", amount: 14, kind: "item", people: ["Carla", "Martín"]),
            .init(description: "Leche de tigre para compartir", amount: 28, kind: "item", people: ["Rocío", "@me"]),
            .init(description: "Propina 10 %", amount: 23.70, kind: "tip", people: tipPeople),
        ]
        )
    }
    #endif
}

#if DEBUG
/// Cuenta el trabajo de la revisión para medir su scroll (encargo del 29-nov-2026): pasadas del cuerpo de la revisión, de
/// sus filas y repartos calculados. Cuenta en DEBUG; lo leen `PropinaYPorcentajeTests` y, con `-uitest-receipt-split`,
/// `DividirBoletaPersonalizadoYVozUITests` con el botón oculto `dividir_boleta_probe` de la revisión.
@MainActor
enum DividirBoletaRenderProbe {
    private(set) static var reviewBodies = 0
    private(set) static var rowBodies = 0
    private(set) static var shareCalculations = 0

    static var isOn: Bool { UITestHooks.receiptSplitProfile != nil }

    static func countReviewBody() { reviewBodies += 1 }
    static func countRowBody() { rowBodies += 1 }
    static func countShareCalculation() { shareCalculations += 1 }

    /// Lo contado hasta ahora, sin poner a cero: lo lee la sonda a la vista (`DividirBoletaRenderProbeView`).
    static var snapshot: String {
        "body=\(reviewBodies) rows=\(rowBodies) shares=\(shareCalculations)"
    }

    /// Lo contado desde el último `snapshotAndReset()`.
    static func snapshotAndReset() -> String {
        let text = "body=\(reviewBodies) rows=\(rowBodies) shares=\(shareCalculations)"
        reviewBodies = 0
        rowBodies = 0
        shareCalculations = 0
        return text
    }
}
#endif

#if DEBUG
/// La sonda a la vista de XCUITest: su valor se lee al consultarla, sin repintar nada, así que leerla no cambia lo que
/// mide (tocar un botón oculto caía sobre «Ver cuánto le toca a cada uno»).
///
/// Hasta el 30-nov-2026 se releía con un `TimelineView` cada medio segundo, y ese repintado no dejaba reposar la app en
/// toda la revisión: con iOS 27.2 cada toque de XCUITest esperaba 60 s a que la app quedara quieta (lote de pruebas
/// inestables 2.3). Una vista de UIKit que devuelve el recuento en su `accessibilityValue` da lo mismo sin animar.
struct DividirBoletaRenderProbeView: View {
    var body: some View {
        if DividirBoletaRenderProbe.isOn {
            ProbeLabel()
                .frame(width: 1, height: 1)
                .accessibilityIdentifier("dividir_boleta_probe")
        }
    }

    private struct ProbeLabel: UIViewRepresentable {
        func makeUIView(context: Context) -> LiveValueView { LiveValueView() }
        func updateUIView(_ uiView: LiveValueView, context: Context) {}
    }

    final class LiveValueView: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isAccessibilityElement = true
            accessibilityTraits = .staticText
            accessibilityLabel = "·"
        }

        required init?(coder: NSCoder) { nil }

        override var accessibilityValue: String? {
            get { DividirBoletaRenderProbe.snapshot }
            set {}
        }
    }
}
#endif

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
