//
//  QuickExpenseIntent.swift
//  Yala
//
//  App Intent for quickly recording transactions via Shortcuts/Siri.
//

import AppIntents
import Foundation
import SwiftData
import SwiftUI

// MARK: - Quick Entry Intent

/// Atajo "Nuevo registro": abre la app con la pantalla de Nueva Transacción.
/// Reusa el mismo deep-link que el HomeScreen widget Yala — la UI del sheet
/// gestiona los defaults (cuenta, tipo, etc.) igual que cuando se abre desde el FAB.
struct QuickExpenseIntent: AppIntent {

    static var title: LocalizedStringResource = "shortcut.quickExpense.title"
    static var description = IntentDescription("shortcut.quickExpense.description")

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = WidgetURLHelper.url(for: "new-transaction") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

// MARK: - Voice Entry Intent

struct VoiceEntryIntent: AppIntent {

    static var title: LocalizedStringResource = "shortcut.voiceEntry.title"
    static var description = IntentDescription("shortcut.voiceEntry.description")

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = WidgetURLHelper.url(for: "voice-entry") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

// MARK: - Image Entry Intent

struct ImageEntryIntent: AppIntent {

    static var title: LocalizedStringResource = "shortcut.imageEntry.title"
    static var description = IntentDescription("shortcut.imageEntry.description")

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let url = WidgetURLHelper.url(for: "image-entry") {
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

// MARK: - Apple Pay: qué aviso sale tras encolar

/// YAL-56 · Qué hace la acción de Apple Pay después de intentar encolar el pago. Antes avisaba «por revisar» siempre,
/// aunque la pausa de Integraciones hubiera dejado el pago fuera de la Bandeja.
nonisolated enum ApplePayQueuedNoticeLogic {
    enum Outcome: Equatable {
        /// Encoló: el aviso de siempre (o la tarjeta, o el de unión).
        case reviewNotice
        /// Apple Pay en pausa: no sale nada.
        case silence
        /// No encoló sin pausa: el pago no se registró y el aviso lo dice.
        case failure
    }

    static func decide(enqueued: Bool, paused: Bool) -> Outcome {
        if enqueued { return .reviewNotice }
        return paused ? .silence : .failure
    }
}

// MARK: - Apple Pay Transaction Intent

/// `LiveActivityIntent` (Live Activities 2.4): con ella iOS deja abrir la tarjeta del pago desde la automatización de
/// Wallet, con Yala en segundo plano o cerrada (`LiveActivityStartingIntent` está obsoleta desde iOS 17 y Apple remite a
/// esta). Sin ella, `Activity.request` solo funciona con la app delante. Medirlo en el iPhone: guion del Paso 0.
struct ApplePayTransactionIntent: AppIntent {

    static var title: LocalizedStringResource = "shortcut.applePay.title"
    static var description = IntentDescription("shortcut.applePay.description")

    static var openAppWhenRun: Bool = false

    // MARK: - Parameter Summary (shows configurable fields in Shortcuts)

    static var parameterSummary: some ParameterSummary {
        Summary("Record from Apple Pay the fields amount: \(\.$amount) and merchant: \(\.$merchant)")
    }

    init() {}

    // MARK: - Parameters
    // Solo `amount` lleva inputConnectionBehavior — iOS auto-conecta el primer
    // String? con ese trait al primer output del trigger Wallet. Aplicarlo a
    // varios parameters hace que el matching falle silenciosamente, así que
    // `merchant` se conecta manualmente desde el editor de Atajos.

    @Parameter(
        title: "shortcut.applePay.param.amount",
        description: "shortcut.applePay.param.amount.description",
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var amount: String?

    @Parameter(
        title: "shortcut.applePay.param.merchant",
        description: "shortcut.applePay.param.merchant.description"
    )
    var merchant: String?

    /// La tarjeta con la que se pagó (dato «Tarjeta» de la automatización de Wallet). Opcional y fuera del resumen de la
    /// acción: sale en «Mostrar más» y la guía de Apple Pay explica cómo conectarla. Con ella, la app elige la cuenta que
    /// se llama así sin conexión (`CuentaSolaAlLeer`, 2026-11-20). Un atajo armado antes no la pasa y todo sigue igual.
    @Parameter(
        title: LocalizedStringResource("cuentaSola.applePay.param.card", table: "CuentaSolaAlLeer"),
        description: LocalizedStringResource("cuentaSola.applePay.param.card.description", table: "CuentaSolaAlLeer")
    )
    var card: String?

    // MARK: - Perform

    @MainActor
    func perform() async throws -> some IntentResult {
        // Con Yala solo en grupos no se registra nada (encargo S11e): el borrador caería en una Bandeja que esa shell no
        // enseña. El aviso dice cómo volver, y su toque abre la vuelta o la activación. El pago no se encola.
        if case .blocked(let entry) = GroupsOnlyIntentGate.current() {
            await NotificationService.shared.sendNotification(
                title: NSLocalizedString(GroupsOnlyIntentGate.applePayTitleKey, comment: ""),
                body: NSLocalizedString(GroupsOnlyIntentGate.applePayBodyKey(for: entry), comment: ""),
                deepLink: GroupsOnlyIntentGate.activationDeepLink
            )
            return .result()
        }
        guard let amountString = amount else {
            await notifyFailure()
            return .result()
        }

        // El intent NO toca SwiftData: encola el pago CRUDO en App Group y la app crea el
        // `InboxDraft` al abrir (`ApplePayDraftService`). Abrir un 2º `ModelContainer` aquí dejaba
        // una ventana de reconciliación que vaciaba la UI hasta un cold launch. Ver
        // `Bugs/applepay-shortcut-ios27-warm-launch-datos-vacios`.

        // Parseo PURO (sin base de datos) solo para formatear la notificación. La divisa ambigua
        // ($/kr) la resuelve la app al materializar; aquí, fallback razonable por símbolo.
        // Monto no parseable o cero (ej. auth/hold de $0) → no es un gasto real: avisar y no encolar.
        guard let parsed = ApplePayAmountParser.parse(amountString), parsed.amount != 0 else {
            await notifyFailure()
            return .result()
        }

        let merchantText = merchant?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let cardText = card?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // Telemetría propia: «usó Siri y Atajos» (la automatización de Apple Pay corre en Atajos). Uno al día.
        MetricsService.used(.siriAtajos)
        // Encolar el gasto para que la app lo materialice como borrador al abrir.
        let pendingExpense = ApplePayPendingExpense(
            rawAmount: amountString,
            merchant: merchantText.isEmpty ? nil : merchantText,
            savedAt: Date.now.timeIntervalSince1970,
            card: cardText.isEmpty ? nil : cardText
        )
        let enqueued = ApplePayPendingStore.append(pendingExpense)
        // YAL-56 · Con Apple Pay en pausa (Integraciones) el pago no entra en la Bandeja, así que tampoco sale «por
        // revisar», ni la tarjeta, ni el registro en el gateway: la persona pausó y no hay nada que revisar. Si no encoló
        // por otro motivo (sin App Group, no se pudo guardar), el aviso es el de error: el pago no se registró.
        switch ApplePayQueuedNoticeLogic.decide(
            enqueued: enqueued, paused: ApplePayPendingStore.isPaused()) {
        case .silence:
            return .result()
        case .failure:
            await notifyFailure()
            return .result()
        case .reviewNotice:
            break
        }
        IntentSignalBreadcrumb.set("applePay")

        // «Pago de S/ 25,90 en Tambo por revisar · Tócalo para aprobarlo.» (auditoría UX 2.2, lote 15, L15-8): es un
        // borrador por aprobar, no un registro. La moneda es la que pondrá el borrador (`ApplePayCurrencyHint`): sin
        // símbolo, la de la última cuenta usada; antes caía a dólares y contradecía a la Bandeja.
        let notifCurrency = ApplePayCurrencyHint.notificationCurrency(
            parsedCurrency: parsed.currency,
            ambiguousSymbol: parsed.ambiguousSymbol,
            hint: ApplePayCurrencyHint.read(),
            lastUsedAccountID: LastUsedAccountStore.read(),
            defaultCurrency: SiriIntentContextCache.read()?.defaultCurrency
        )
        let notifAmount = YalaFormatterStatic.currency(value: abs(parsed.amount), currencyCode: notifCurrency, forceFullPrecision: true)
        let notifTitle = L10n.Shortcut.Notification.applePayTitle(amount: notifAmount, merchant: merchantText)

        // Sin ProvidesDialog/ShowsSnippetView: la automation Wallet corre con la pantalla
        // bloqueada, donde iOS no puede presentar UI → reportaría "no se pudo ejecutar el
        // atajo". El único feedback es la notificación local (sí llega bloqueada). Se envía con
        // `await` (no Task.detached): sendNotification solo consulta permisos +
        // notificationCenter.add() (~ms), muy por debajo del budget, y await garantiza el envío
        // antes de que el proceso del intent termine.
        // Avisos que se limpian solos (2.3): el aviso dice de qué entrada de la cola sale su borrador, y la app apunta el
        // borrador al crearlo (`ApplePayDraftService`); así se retira cuando el borrador se aprueba, se rechaza o se une.
        let reference = NotificacionesQueSeLimpian.referenciaApplePay(pendingExpense.id)
        // Apple Pay y banco sin doble aviso (2.4): el pago se registra en el gateway para que el correo del banco del
        // mismo pago no mande su notificación (`ApplePayPendienteServidor`). Arranca aquí y corre a la vez que la tarjeta
        // y el aviso, que no lo esperan; el intent solo lo espera al final, con su límite (2,5 s). Sin el reenvío del
        // banco, sin la nube o sin sesión, no se registra nada.
        let registroServidor: Task<Void, Never>? = ApplePayPendienteServidor.debeRegistrarAhora()
            ? Task { @MainActor in
                await ApplePayPendienteServidor.registrar(
                    ApplePayPendienteRegistro.make(
                        referencia: reference, parsed: parsed, merchant: merchantText, card: cardText,
                        savedAt: pendingExpense.savedAt),
                    client: BankEmailDraftService.makeClient())
            }
            : nil
        // Apple Pay completa la tarjeta del correo (YAL-646): si el correo del banco de este mismo pago llegó antes y su
        // tarjeta sigue en pantalla, el pago no abre otra ni manda aviso propio. Esa tarjeta se queda con «Aprobar en Yala»
        // y su hora de retiro, y el aviso del gasto es el suyo. Con duda, o sin ella, todo sigue como siempre.
        if await LiveActivities24ApplePay.completarTarjetaDelCorreo(pendiente: pendingExpense) {
            await registroServidor?.value
            return .result()
        }
        // Notificación sin duplicar (2.3): si el mismo pago ya está en la Bandeja por el correo o el aviso del banco, el
        // aviso dice que ya está unido en vez de «por revisar».
        let joined = Self.joinedNotice(
            amount: -abs(parsed.amount), currency: parsed.ambiguousSymbol == nil ? parsed.currency : nil,
            merchant: merchantText, card: cardText, at: Date(timeIntervalSince1970: pendingExpense.savedAt))
        // Live Activities 2.4 (recibo A1): si se puede, el pago sale como tarjeta con «Editar» y «Guardar», y este mismo
        // aviso espera 5 minutos por si nadie la toca. Un pago ya unido a otro borrador no abre tarjeta: su aviso dice
        // otra cosa. Con Live Activities apagadas o el aviso que hoy no saldría al momento, todo como siempre.
        if joined == nil,
           await LiveActivities24ApplePay.abrirConRespaldo(
               pendiente: pendingExpense, monto: notifAmount, titulo: notifTitle,
               cuerpo: L10n.Shortcut.Notification.applePayBody, referencia: reference) {
            await registroServidor?.value
            return .result()
        }
        await NotificationService.shared.sendNotification(
            title: joined?.titulo ?? notifTitle,
            body: joined?.cuerpo ?? L10n.Shortcut.Notification.applePayBody,
            deepLink: "inbox",
            identifier: NotificacionesQueSeLimpian.identificador(referencia: reference),
            userInfo: [NotificacionesQueSeLimpian.clavePendiente: reference],
            threadIdentifier: NotificacionesQueSeLimpian.identificador(referencia: reference)
        )
        await registroServidor?.value

        return .result()
    }

    /// El texto de unión si el pago calza fuerte con un pendiente de la Bandeja (`NotificacionSinDuplicar`, el mismo
    /// resumen que lee la extensión del correo). `nil`: el aviso de siempre.
    private static func joinedNotice(
        amount: Double, currency: String?, merchant: String, card: String, at date: Date
    ) -> (titulo: String, cuerpo: String)? {
        guard let folder = ResumenBandejaAlmacen.carpetaURL(appGroup: WidgetURLHelper.appGroupIdentifier) else { return nil }
        let arrival = NotificacionSinDuplicar.Llegada(
            fuente: .applePay, importe: amount, moneda: currency, fecha: date, conHora: true,
            cuenta: TarjetasConocidas.cuenta(de: card.isEmpty ? nil : card),
            ultimos4: InboxMatchLogic.normalizedLast4(card), comercio: merchant.isEmpty ? nil : merchant, referencia: nil)
        guard case .unido = NotificacionSinDuplicar.decidir(
            arrival, resumen: ResumenBandejaAlmacen.leerResumen(en: folder)) else { return nil }
        return NotificacionSinDuplicar.textoDeUnion(arrival, bundle: LanguageManager.bundle)
    }

    // MARK: - Helpers

    /// Notificación de fallo. Sin dialog ni throw: la automation Wallet corre con la
    /// pantalla bloqueada y cualquier UI haría que iOS reporte "no se pudo ejecutar el
    /// atajo". La notif local sí llega bloqueada, así el usuario sabe que su pago no se
    /// registró. `deepLink: nil` porque en los paths de fallo no hay draft que abrir.
    @MainActor
    private func notifyFailure() async {
        await NotificationService.shared.sendNotification(
            title: L10n.Shortcut.Notification.errorTitle,
            body: L10n.Shortcut.Notification.errorBody,
            deepLink: nil,
            // Un error del atajo no es de ningún borrador ni se retira al abrir Yala (`NotificacionesQueSeLimpian`).
            userInfo: [NotificacionesQueSeLimpian.claveTipo: NotificacionesQueSeLimpian.tipoErrorAtajo]
        )
    }

}

// MARK: - Siri Natural Language Entry Intent

struct SiriNaturalEntryIntent: AppIntent {

    static var title: LocalizedStringResource = "shortcut.siriNatural.title"
    static var description = IntentDescription("shortcut.siriNatural.description")

    /// En segundo plano siempre, salvo sin Pro: entonces abre Yala en la hoja de Pro (`continueInForeground`).
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "shortcut.siriNatural.param.text",
               requestValueDialog: "shortcut.siriNatural.dialog.askText")
    var text: String?

    // MARK: - Perform

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        // Step 0: con Yala solo en grupos no se anota (encargo S11e). Antes que Pro y antes de pedir el texto: dictarlo
        // para tirarlo sería perderlo. Siri lo dice y abre Yala en la vuelta o la activación.
        if case .blocked(let entry) = GroupsOnlyIntentGate.current() {
            return .result(dialog: await openFullModeActivation(entry), view: EmptyView())
        }

        // Step 1: ¿Pro? Se mira ANTES de pedir el texto: sin Pro, dictarlo para tirarlo era perderlo. Sin Pro, Siri lo
        // dice y abre Yala en la hoja de Pro de la voz (auditoría UX 2.2, lote 15, L15-6, opción B). Si el modelo del
        // iPhone está listo, el usuario gratis anota igual leyendo el texto en el teléfono (`SiriOnDeviceEntry`,
        // encendido el 2026-10-21). Cada invocación deja la señal del gate (`siriEntryRoute`), sin datos personales.
        let isProUser = UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier)?.bool(forKey: AppPreferences.Keys.isProUser) ?? false
        let modelState = SiriOnDeviceEntry.modelState
        let route = SiriEntryRoute.decide(
            isPro: isProUser,
            onDeviceEnabled: SiriOnDeviceEntry.isEnabled,
            model: modelState
        )
        MetricsService.canaryFromIntent(
            .siriEntryRoute, detail: "route=\(route.rawValue) model=\(modelState.rawValue)"
        )
        if route == .upgrade {
            return .result(dialog: await openProSheet(), view: EmptyView())
        }

        // Step 2: Get text (request if not provided via Siri phrase)
        let finalText: String
        if let existingText = text, !existingText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            finalText = existingText.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let requested = try await $text.requestValue(IntentSpeech.dialog("shortcut.siriNatural.dialog.askText"))
            guard !requested.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .result(dialog: IntentSpeech.dialog("shortcut.siriNatural.error.noText"), view: EmptyView())
            }
            finalText = requested.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Step 3: Leer el contexto cacheado por la app (subcategorías para el LLM + divisa + cuentas).
        // El intent NO abre SwiftData: un 2º `ModelContainer` sobre el store de la app dejaba una
        // ventana de reconciliación que vaciaba la UI hasta un cold launch. En su lugar hace SOLO el
        // parseo LLM (red) y encola el resultado; la app materializa los drafts al abrir
        // (`SiriDraftService`). Ver `Bugs/applepay-shortcut-ios27-warm-launch-datos-vacios`.
        let cachedContext = SiriIntentContextCache.read()

        // Guard de cuenta: bloqueamos SOLO si la caché EXISTE y confirma 0 cuentas reales. Si es nil
        // (primer uso, app nunca abierta post-instalación) NO bloqueamos — encolamos igual y la app
        // crea el draft con "account" en needsUserInput (evita el falso "no hay cuentas" por caché
        // ausente/stale).
        if let cachedContext, !cachedContext.hasRealAccount {
            return .result(dialog: IntentSpeech.dialog("shortcut.error.noAccount"), view: EmptyView())
        }

        // Step 4: Parse with LLM (con offline fallback). Las subcategorías salen de la caché. Sin el consentimiento de
        // IA el texto no sale del teléfono: solo la lectura local del monto (auditoría UX 2.2, lote 15).
        // En el teléfono (`.onDevice`) el texto no sale de él, así que no hace falta ese consentimiento.
        // Aceptado con el texto VIGENTE, como la voz, la foto y la Bandeja: quien aceptó una versión anterior del
        // permiso no ha visto lo que viaja hoy (lote E de hallazgos 2.3.1).
        let aiConsentAccepted = AIConsentRevision.hasCurrentProcessingConsent()
        let (parsedTransactions, isOfflineFallback) = await Self.parseTransactions(
            finalText,
            consentAccepted: route == .onDevice || aiConsentAccepted
        ) { text in
            if route == .onDevice {
                let started = ContinuousClock.now
                do {
                    let parsed = try await SiriOnDeviceEntry.parse(
                        text,
                        expenseSubcategories: cachedContext?.expenseSubcategories ?? [],
                        incomeSubcategories: cachedContext?.incomeSubcategories ?? []
                    )
                    Self.reportOnDeviceParse(parsed.contains { $0.amount != nil } ? "ok" : "noAmount", since: started)
                    return parsed
                } catch {
                    // Cae a la lectura local del monto (`parseTransactions`): el borrador básico de siempre.
                    Self.reportOnDeviceParse(SiriOnDeviceEntry.failureDetail(error), since: started)
                    throw error
                }
            }
            return try await TranscriptionParserService.shared.parseMultiple(
                text: text,
                expenseSubcategories: cachedContext?.expenseSubcategories ?? [],
                incomeSubcategories: cachedContext?.incomeSubcategories ?? [],
                currency: cachedContext?.parserCurrency ?? .unknown
            )
        }

        // Pre-flight quality gate: descarta transactions sin amount. Si TODAS fallan → error.
        let validParsed = parsedTransactions.filter { $0.amount != nil }
        guard !validParsed.isEmpty else {
            return .result(dialog: IntentSpeech.dialog("shortcut.siriNatural.error.parsingFailedHelp"), view: EmptyView())
        }
        let partialFailures = parsedTransactions.count - validParsed.count

        // Step 5: Encolar el lote para que la app lo materialice como borrador(es) al abrir. El
        // conteo del dialog usa `validParsed.count`: la app crea un borrador por transacción válida
        // (sin dedup, igual que ApplePay), así que el conteo hablado coincide con lo que llega a la
        // Bandeja (salvo un reproceso raro tras crash, que duplicaría — recuperable).
        MetricsService.used(.siriAtajos)
        let pendingEntry = SiriPendingEntry(
            rawText: finalText,
            transactions: validParsed,
            savedAt: Date.now.timeIntervalSince1970
        )
        SiriPendingStore.append(pendingEntry)
        IntentSignalBreadcrumb.set("siriNatural")

        // Step 6: Notificación local (la app refresca la Bandeja al abrir).
        let firstParsed = validParsed.first
        let firstNote = (firstParsed?.note).flatMap { $0.isEmpty ? nil : $0 } ?? finalText
        // «(sin conexión)» solo es verdad si se intentó leer en el servidor y falló; sin consentimiento no se intentó.
        let notifBody = isOfflineFallback && aiConsentAccepted && route == .server
            ? String(localized: "shortcut.siriNatural.notification.bodyOffline")
            : String(localized: "shortcut.siriNatural.notification.body \(firstNote)")
        // Avisos que se limpian solos (2.3): de qué entrada salen los borradores (`SiriDraftService` los apunta al crearlos).
        let siriReference = NotificacionesQueSeLimpian.referenciaSiri(pendingEntry.id)
        await NotificationService.shared.sendNotification(
            title: String(localized: "shortcut.siriNatural.notification.title"),
            body: notifBody,
            deepLink: "inbox",
            identifier: NotificacionesQueSeLimpian.identificador(referencia: siriReference),
            userInfo: [NotificacionesQueSeLimpian.clavePendiente: siriReference],
            threadIdentifier: NotificacionesQueSeLimpian.identificador(referencia: siriReference)
        )

        // Step 7: Speak-back + snippet visual del primer movimiento (datos del PARSEO — cuenta/
        // subcategoría canónicas las resuelve la app; aquí placeholder/hint).
        let dialogText: String
        if isOfflineFallback {
            dialogText = String(localized: "shortcut.siriNatural.success.offline \(firstNote)")
        } else if partialFailures > 0 {
            dialogText = L10n.Shortcut.successPartial(validParsed.count, parsedTransactions.count)
        } else if validParsed.count == 1 {
            dialogText = String(localized: "shortcut.siriNatural.success.single \(firstNote)")
        } else {
            dialogText = String(localized: "shortcut.siriNatural.success.multiple \(validParsed.count)")
        }

        let expensesOnlyMode = UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier)?.bool(forKey: AppPreferences.Keys.expensesOnlyMode) ?? false
        let snippetIsExpense = expensesOnlyMode ? true : (firstParsed?.isExpense ?? true)
        let snippetAmount = firstParsed?.amount.map { abs(NSDecimalNumber(decimal: $0).doubleValue) } ?? 0
        let snippet = TransactionSnippetView(
            amount: snippetAmount,
            currencyCode: firstParsed?.currencyHint ?? cachedContext?.defaultCurrency ?? "USD",
            // La cuenta la elige la app al revisar el borrador: aquí no se sabe y la fila no se pinta (decisión 76).
            accountName: nil,
            subcategoryName: firstParsed?.subcategoryHint ?? firstNote,
            subcategoryIcon: "text.bubble",
            date: firstParsed?.date ?? Date.now,
            isExpense: snippetIsExpense,
            isDraft: true
        )
        return .result(dialog: IntentSpeech.resolved(dialogText), view: snippet)
    }

    /// Sin Pro: Siri dice «Activa Yala Pro…» y Yala se abre en la hoja de Pro de la voz (el atajo `voice-entry`, que sin
    /// Pro presenta esa hoja; con Pro —si el App Group iba atrasado—, la grabación de voz). Si la persona no deja abrir
    /// Yala, Siri se queda en el aviso, como antes.
    @MainActor
    private func openProSheet() async -> IntentDialog {
        let dialog = IntentSpeech.dialog("shortcut.siriNatural.error.proRequired")
        do {
            // Sin diálogo propio: el aviso va en el resultado, y pasarlo también aquí podía decirse dos veces.
            try await continueInForeground(nil, alwaysConfirm: false)
        } catch {
            #if DEBUG
            print("SiriNaturalEntryIntent: no se abrió Yala para la hoja de Pro: \(error)")
            #endif
            return dialog
        }
        if let url = WidgetURLHelper.url(for: "voice-entry") {
            await UIApplication.shared.open(url)
        }
        return dialog
    }

    /// Con Yala solo en grupos: Siri dice el aviso y Yala se abre en la vuelta a Yala completo (o en su activación), por
    /// el enlace de siempre. Si la persona no deja abrir Yala, Siri se queda en el aviso. Mismo molde que `openProSheet`.
    @MainActor
    private func openFullModeActivation(_ entry: UsageModeLogic.ReturnEntry) async -> IntentDialog {
        let dialog = IntentSpeech.resolved(GroupsOnlyIntentGate.message(for: entry))
        do {
            try await continueInForeground(nil, alwaysConfirm: false)
        } catch {
            #if DEBUG
            print("SiriNaturalEntryIntent: no se abrió Yala para volver a Yala completo: \(error)")
            #endif
            return dialog
        }
        if let url = WidgetURLHelper.url(for: GroupsOnlyIntentGate.activationDeepLink) {
            await UIApplication.shared.open(url)
        }
        return dialog
    }

    /// La señal de una lectura en el teléfono: cómo salió y cuánto tardó (para medirla frente al servidor).
    @MainActor
    private static func reportOnDeviceParse(_ detail: String, since started: ContinuousClock.Instant) {
        let elapsed = ContinuousClock.now - started
        let milliseconds = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
        MetricsService.canaryFromIntent(.siriOnDeviceParse, detail: detail, value: milliseconds.rounded())
    }

    /// Lee el texto dictado. Con el consentimiento de IA lo manda a `remote` (el LLM, a través del servidor) y, si
    /// falla, cae a la lectura local del monto. **Sin el consentimiento, `remote` no se llama**: el texto no sale del
    /// teléfono y queda la lectura local, como sin conexión. Hasta el lote 15 de la auditoría UX 2.2 el atajo mandaba
    /// el texto a OpenAI aunque la persona no hubiera aceptado el aviso de «Procesamiento de voz e imágenes»: la voz y
    /// la foto de la app lo piden siempre (`AppBootstrapper.executeAction`) y este atajo no lo miraba.
    @MainActor
    static func parseTransactions(
        _ text: String,
        consentAccepted: Bool,
        remote: (String) async throws -> [ParsedTransaction]
    ) async -> (transactions: [ParsedTransaction], isOfflineFallback: Bool) {
        if consentAccepted {
            do {
                return (try await remote(text), false)
            } catch {
                #if DEBUG
                print("SiriNaturalEntryIntent: LLM parsing failed: \(error)")
                #endif
            }
        }
        // Lectura local: AmountParser para extracción básica del monto.
        guard let parsed = AmountParser.parse(text) else { return ([], true) }
        return ([ParsedTransaction(
            amount: parsed.amount,
            date: nil,
            note: text,
            isExpense: true,
            subcategoryHint: nil,
            tagHints: [],
            currencyHint: nil,
            confidence: ParsedTransaction.TransactionConfidence(
                amount: parsed.confidence, date: 0.0, merchant: 0.0, subcategory: 0.0, tags: 0.0
            )
        )], true)
    }
}

// MARK: - Last Used Account Store (F5)

/// Memoria per-device (App Group) de la última cuenta usada al registrar una transacción.
/// Permite a QuickExpenseIntent saltarse la pregunta de cuenta cuando el atajo no la fija.
/// NO se sincroniza vía iCloud KV — la "última cuenta usada" es contextual al device.
enum LastUsedAccountStore {
    /// Lee el UUID-string de la última cuenta usada (o nil si no existe).
    nonisolated static func read() -> String? {
        UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier)?
            .string(forKey: AppPreferences.Keys.lastUsedAccountID)
    }

    /// Persiste el UUID-string de la cuenta. No-op si el valor ya está escrito (evita flush inútil de UserDefaults).
    nonisolated static func write(_ shortcutID: String) {
        guard read() != shortcutID else { return }
        UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier)?
            .set(shortcutID, forKey: AppPreferences.Keys.lastUsedAccountID)
    }
}

// Live Activities 2.4: abre la tarjeta tras encolar el pago. En extensión para que la firma del intent siga siendo la que
// leen los tests de cableado (`UsageModeWiringTests`).
extension ApplePayTransactionIntent: LiveActivityIntent {}
