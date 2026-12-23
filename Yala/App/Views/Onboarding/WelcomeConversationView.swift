//
//  WelcomeConversationView.swift
//  Yala
//
//  Bienvenida 2.3 · Y23-04 · la conversación de tres preguntas que sustituye al onboarding de ocho pasos en el alta.
//  La Gota pregunta una cosa a la vez (`MascotaPregunta`); la tarjeta «Tu Yala» se llena arriba con cada respuesta. Al terminar guarda lo
//  mismo que el alta de siempre —nombre, moneda, modo, categorías por defecto, avisos— y llama a `onComplete`, que es
//  la llegada (Y23-05). Con «Solo gastos» crea además la cuenta de gastos, como hoy.
//
//  Reglas de la ficha: Reducir movimiento deja solo fundidos; VoiceOver no avanza solo (cada pregunta espera a una
//  respuesta, y el «escribiendo…» no se usa con VoiceOver); texto grande no corta (todo en un scroll).
//

import SwiftData
import SwiftUI

struct WelcomeConversationView: View {
    typealias Step = WelcomeConversationLogic.Step
    typealias Tracking = WelcomeConversationLogic.Tracking

    /// El nombre que trae Google o Apple, si lo trae. Con iCloud llega `nil` y el nombre se escribe.
    let providerName: String?
    /// Dónde vivirán los datos: el pie de la tarjeta («En tu iCloud» / «En tu cuenta de Yala»).
    let livesInYalaAccount: Bool

    /// El pie sale del destino de los datos que eligió la bienvenida (el alta con cuenta escribe `.cloud` antes de la
    /// conversación), nunca de `CloudAuthService.hasSession`: la sesión del llavero sobrevive a una reinstalación y, con
    /// iCloud, puede ser la de Grupos.
    static func livesInYalaAccount(storageMode: StorageMode) -> Bool {
        storageMode == .cloud
    }
    /// Lo que trajo la copia de iCloud al «Traer mis datos» con el perfil a medias (`ContentView.prefilledOnboardingData`):
    /// el nombre guardado y la moneda principal. **Se proponen, no se saltan** (pulido de la build 14, 1-dic-2026): el
    /// resumen saludaba con el nombre y la conversación lo volvía a preguntar en blanco. La conversación sigue haciendo
    /// las tres preguntas, como pidió Jürgen el 13-nov («que pregunte todo»), pero con lo de la copia como propuesta.
    var restoredName: String? = nil
    var restoredCurrencyCode: String? = nil
    /// «Atrás» en la primera pregunta: vuelve a la bienvenida sin guardar nada.
    var onCancel: (() -> Void)? = nil
    /// Activar la parte personal desde solo Grupos (`FullModeActivationView`) usa esta misma conversación, y no es un
    /// alta: ni el embudo de pasos ni el «registro completado» cuentan como alta nueva (`MetricsUseFeature.closesSignUp`).
    var registrationMode: OnboardingFlowMode = .initial
    /// Quien necesita correr el guardado en su propio orden lo recibe aquí en vez de que la conversación lo haga sola: la
    /// activación a la nube promociona la cuenta ANTES de escribir nada personal. `nil` = guardar y seguir, como el alta.
    var beforeCommit: ((_ commit: @escaping () -> Void) -> Void)? = nil
    var onComplete: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences

    @State private var step: Step = .name
    /// «Yala está escribiendo…» entre pregunta y pregunta (no con VoiceOver ni con Reducir movimiento).
    @State private var typing = false
    @State private var name: String?
    @State private var currency: CurrencyCode?
    @State private var tracking: Tracking?
    /// «Prefiero otro nombre»: cambia la propuesta por el campo.
    @State private var wantsTypedName = false
    @State private var typedName = ""
    @State private var explained = false
    @State private var showCurrencyPicker = false
    @State private var pickedCurrency: CurrencyCode = CurrencyDefaults.detectCurrencyFromRegion()
    @State private var hasCompleted = false
    @FocusState private var nameFieldFocused: Bool
    @AccessibilityFocusState private var questionFocused: Bool

    private let regionCurrency = CurrencyDefaults.detectCurrencyFromRegion()

    private var proposedName: String? {
        WelcomeConversationLogic.proposedName(providerName: providerName, restoredName: restoredName)
    }

    /// La moneda propuesta: la de la copia si la trae; si no, la de la región.
    private var proposedCurrency: (currency: CurrencyCode, fromRegion: Bool) {
        WelcomeConversationLogic.proposedCurrency(restoredCode: restoredCurrencyCode, region: regionCurrency)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                        card
                            .id("card")
                        questionZone
                        answers
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.xs)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: step) { _, _ in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { proxy.scrollTo("card", anchor: .top) }
                }
            }
        }
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
            if step == .done, !typing {
                YalaPrimaryButton(L10n.Conversation.enterYala) { complete() }
                    .accessibilityIdentifier("welcome_chat_enter")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
        }
        .environment(\.mascotaPreguntaEnBienvenida, true)
        .background { WelcomeF2Background().ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .onAppear(perform: prefill)
        // «Otra moneda»: el selector de siempre. Cuenta como respuesta solo si la persona eligió una.
        .sheet(isPresented: $showCurrencyPicker, onDismiss: {
            guard step == .currency, currencyPickedInSheet else { return }
            answerCurrency(pickedCurrency)
        }) {
            NavigationStack {
                CurrencySelectorView(selectedCurrency: $pickedCurrency)
            }
            .onChange(of: pickedCurrency) { _, _ in currencyPickedInSheet = true }
        }
    }

    /// El selector deja la moneda en `pickedCurrency`; solo cuenta como respuesta si la persona la tocó.
    @State private var currencyPickedInSheet = false

    // MARK: - Cabecera

    private var progress: MascotaPreguntaAvance {
        let index = switch step {
        case .name: 0
        case .currency: 1
        case .tracking, .done: 2
        }
        return MascotaPreguntaAvance(indice: index, total: 3, terminado: step == .done)
    }

    /// Dónde vivirán los datos, junto al avance.
    private var destination: String {
        livesInYalaAccount ? L10n.Welcome.New.cloudTitle : L10n.Welcome.New.privateTitle
    }

    private var header: some View {
        MascotaPreguntaCabecera(
            titulo: L10n.Conversation.cardTitle,
            subtitulo: "\(step == .done ? L10n.Conversation.ready : MascotaPreguntaTexto.deTotal(progress)) · \(destination)",
            avance: progress,
            etiqueta: "\(L10n.Conversation.cardTitle), \(L10n.PrimerosPasos23.partOf(progress.actual, progress.total)), \(destination)",
            identificador: "welcome_chat_destination"
        ) {
            if step == .name, let onCancel {
                MascotaPreguntaBotonCabecera(icono: "chevron.left", etiqueta: L10n.Action.back, accion: onCancel)
                    .accessibilityIdentifier("welcome_chat_back")
            }
        }
    }

    // MARK: - Yala IA (mascota)

    /// Con la mascota apagada (Ajustes › Personalización › Yala IA), el saludo de siempre y la pregunta sin la Gota.
    private var conMascota: Bool { appPreferences.muestraMascota(en: .bienvenida) }

    // MARK: - Tarjeta «Tu Yala»

    private var card: some View {
        let filled = WelcomeConversationLogic.filledRows(name: name, currency: currency, tracking: tracking)
        // Tres celdas en una fila; con texto de accesibilidad, una debajo de otra.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: DS.Spacing.sm))
        return layout {
            cardCell("person.fill", L10n.Conversation.rowName, name, isNow: step == .name, id: "welcome_chat_row_name")
            cardCell("dollarsign.circle.fill", L10n.Conversation.rowCurrency, currency.map(currencyLabel),
                     isNow: step == .currency, id: "welcome_chat_row_currency")
            cardCell("list.bullet", L10n.Conversation.rowTracking, tracking.map(trackingLabel),
                     isNow: step == .tracking, id: "welcome_chat_row_tracking")
        }
        .padding(DS.Spacing.md)
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                .strokeBorder(filled == 3 ? Color.neonCyan.opacity(0.6) : .white.opacity(0.14), lineWidth: 1)
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: filled)
        .accessibilityElement(children: .contain)
    }

    private func cardCell(_ icon: String, _ label: String, _ value: String?, isNow: Bool, id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: value == nil ? icon : "checkmark.circle.fill")
                    .foregroundStyle(value == nil ? .white.opacity(0.6) : Color.neonCyan)
                Text(label).foregroundStyle(.white.opacity(0.7))
            }
            .font(DS.Typography.caption)
            if let value {
                Text(value).font(DS.Typography.bodyBold).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            } else {
                Capsule().fill(.white.opacity(isNow ? 0.4 : 0.2)).frame(width: 48, height: 6)
                    .padding(.vertical, DS.Spacing.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value.map { "\(label): \($0)" } ?? "\(label): \(L10n.Conversation.pending)")
        .accessibilityIdentifier(id)
    }

    // MARK: - Pregunta

    @ViewBuilder
    private var questionZone: some View {
        if typing {
            HStack(spacing: DS.Spacing.xs) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(.white.opacity(0.6)).frame(width: 7, height: 7) }
            }
            .padding(DS.Spacing.md)
            .background(.white.opacity(0.1), in: Capsule())
            .accessibilityLabel(L10n.Conversation.typing)
            .transition(.opacity)
        } else if step == .done {
            MascotaPreguntaFinal(
                titulo: name.map { L10n.Conversation.readyNamed($0) } ?? L10n.Conversation.ready,
                detalle: L10n.Conversation.yourYalaIsReady, identificador: "welcome_chat_question",
                foco: $questionFocused)
                .transition(.opacity)
        } else {
            MascotaPregunta(entrada: lead, pregunta: question, identidad: "\(step)-\(wantsTypedName)",
                            identificador: "welcome_chat_question", foco: $questionFocused)
                .id(step)
                .transition(.opacity)
        }
    }

    /// Lo que la Gota dice antes de la pregunta, por paso.
    private var lead: [String] {
        switch step {
        // «Prefiero otro nombre» deja solo la pregunta, como el prototipo.
        case .name: wantsTypedName ? [] : [conMascota ? MascotaBienvenidaText.hola : L10n.Conversation.hello]
        case .currency: [L10n.Conversation.niceToMeet(name ?? "")]
        case .tracking, .done: []
        }
    }

    private var question: String {
        switch step {
        case .name:
            if let proposedName, !wantsTypedName { return L10n.Conversation.askProposedName(proposedName) }
            return L10n.Conversation.askName
        case .currency: return L10n.Conversation.askCurrency
        case .tracking: return L10n.Conversation.askTracking
        case .done: return L10n.Conversation.yourYalaIsReady
        }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.Conversation.incomeAndExpenses).font(DS.Typography.bodyBold)
                Text(L10n.Conversation.incomeAndExpensesExplained).font(DS.Typography.subheadline).opacity(0.75)
            }
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.Conversation.expensesOnly).font(DS.Typography.bodyBold)
                Text(L10n.Conversation.expensesOnlyExplained).font(DS.Typography.subheadline).opacity(0.75)
            }
        }
        .foregroundStyle(.white)
        .fixedSize(horizontal: false, vertical: true)
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("welcome_chat_explanation")
        .transition(.opacity)
    }

    // MARK: - Respuestas

    @ViewBuilder
    private var answers: some View {
        if !typing {
            VStack(spacing: DS.Spacing.sm) {
                switch step {
                case .name:
                    if let proposedName, !wantsTypedName {
                        option(L10n.Conversation.yesCallMe(proposedName), highlighted: true, id: "welcome_chat_name_yes") {
                            answerName(proposedName)
                        }
                        option(L10n.Conversation.otherName, id: "welcome_chat_name_other") {
                            wantsTypedName = true
                            nameFieldFocused = true
                        }
                    } else {
                        nameField
                    }
                case .currency:
                    ForEach(WelcomeConversationLogic.currencyOptions(region: proposedCurrency.currency), id: \.self) { option in
                        self.option(currencyLabel(option),
                                    detail: option == proposedCurrency.currency && proposedCurrency.fromRegion
                                        ? L10n.Conversation.byRegion : nil,
                                    highlighted: option == proposedCurrency.currency,
                                    id: "welcome_chat_currency_\(option.rawValue.lowercased())") {
                            answerCurrency(option)
                        }
                    }
                    option(L10n.Conversation.otherCurrency, id: "welcome_chat_currency_other") {
                        currencyPickedInSheet = false
                        showCurrencyPicker = true
                    }
                case .tracking:
                    option(L10n.Conversation.incomeAndExpenses, id: "welcome_chat_tracking_both") { answerTracking(.incomeAndExpenses) }
                    option(L10n.Conversation.expensesOnly, id: "welcome_chat_tracking_expenses") { answerTracking(.expensesOnly) }
                    if explained {
                        explanation
                            .padding(.top, DS.Spacing.sm)
                    } else {
                        Button {
                            DS.Haptic.selection()
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { explained = true }
                        } label: {
                            Text(L10n.Conversation.whatsTheDifference)
                                .font(DS.Typography.subheadlineEmphasized)
                                .foregroundStyle(Color.neonCyan)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("welcome_chat_difference")
                    }
                case .done:
                    EmptyView()
                }
            }
        }
    }

    private var nameField: some View {
        HStack(spacing: DS.Spacing.sm) {
            TextField("", text: $typedName, prompt: Text(L10n.Conversation.namePlaceholder).foregroundStyle(.white.opacity(0.45)))
                .font(DS.Typography.headline)
                .foregroundStyle(.white)
                .textContentType(.givenName)
                .submitLabel(.send)
                .focused($nameFieldFocused)
                .onSubmit(sendTypedName)
                .padding(.horizontal, DS.Spacing.md)
                .frame(minHeight: 54)
                .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .strokeBorder(Color.electricIndigo, lineWidth: 1.5))
                .accessibilityIdentifier("welcome_chat_name_field")
            Button(action: sendTypedName) {
                Image(systemName: "arrow.up")
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(WelcomeConversationLogic.acceptedName(typedName) == nil ? .white.opacity(0.4) : .white)
                    .frame(width: 54, height: 54)
                    .background(WelcomeConversationLogic.acceptedName(typedName) == nil ? .white.opacity(0.15) : Color.electricIndigo,
                                in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(WelcomeConversationLogic.acceptedName(typedName) == nil)
            .accessibilityLabel(L10n.Conversation.send)
            .accessibilityIdentifier("welcome_chat_name_send")
        }
    }

    private func option(_ title: String, detail: String? = nil, highlighted: Bool = false, id: String,
                        action: @escaping () -> Void) -> some View {
        MascotaPreguntaOpcion(titulo: title, detalle: detail, sugerida: highlighted, id: id, accion: action)
    }

    // MARK: - Avance

    private func sendTypedName() {
        guard let accepted = WelcomeConversationLogic.acceptedName(typedName) else { return }
        nameFieldFocused = false
        answerName(accepted)
    }

    private func answerName(_ value: String) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { name = value }
        advance()
    }

    private func answerCurrency(_ value: CurrencyCode) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { currency = value }
        advance()
    }

    private func answerTracking(_ value: Tracking) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { tracking = value }
        advance()
    }

    /// La siguiente pregunta. Con VoiceOver o Reducir movimiento sale sin el «escribiendo…»; con VoiceOver, el foco va
    /// a la pregunta nueva (no avanza solo: espera a la respuesta).
    private func advance() {
        let next = WelcomeConversationLogic.step(after: step)
        recordStepReached(next)
        if voiceOver || reduceMotion {
            step = next
            if next == .done { DS.Haptic.success() }
            Task { @MainActor in questionFocused = true }
            return
        }
        withAnimation(.easeInOut(duration: 0.2)) { typing = true }
        Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(650))
            } catch {
                #if DEBUG
                print("WelcomeConversationView: Error: \(error)")
                #endif
            }
            withAnimation(.easeInOut(duration: 0.25)) {
                typing = false
                step = next
            }
            if next == .done { DS.Haptic.success() }
        }
    }

    /// Embudo del alta: el paso al que se llegó, con los nombres del onboarding de siempre.
    private func recordStepReached(_ reached: Step) {
        guard MetricsUseFeature.closesSignUp(mode: registrationMode.rawValue),
              let feature = MetricsUseFeature.onboardingStep(trackingName: reached.trackingName) else { return }
        MetricsService.used(feature)
    }

    private func prefill() {
        recordStepReached(.name)
    }

    // MARK: - Etiquetas

    private func currencyLabel(_ code: CurrencyCode) -> String {
        code == .usd ? L10n.Conversation.dollars : code.shortPluralName.capitalized
    }

    private func trackingLabel(_ value: Tracking) -> String {
        switch value {
        case .incomeAndExpenses: L10n.Conversation.incomeAndExpenses
        case .expensesOnly: L10n.Conversation.expensesOnly
        }
    }

    // MARK: - Guardar

    /// Lo mismo que el alta de siempre (`OnboardingView.completeOnboarding`), sin la cuenta ni el saldo: la primera
    /// cuenta es el paso 1 de «Primeros pasos». Con «Solo gastos», la cuenta de gastos que Yala crea sola.
    private func complete() {
        guard !hasCompleted, let tracking else { return }
        hasCompleted = true
        let chosenCurrency = currency ?? proposedCurrency.currency
        let chosenName = name
        let mode = registrationMode
        let context = modelContext
        let session = sessionState
        let finish = onComplete
        // Lo elegido se copia ahora: el guardado puede correr más tarde (la activación lo pone detrás de la promoción).
        let commit = {
            WelcomeConversationCommit.commit(
                name: chosenName, currency: chosenCurrency, tracking: tracking, mode: mode,
                context: context, sessionState: session)
            finish()
        }
        if let beforeCommit { beforeCommit(commit) } else { commit() }
    }
}

/// La escritura del alta de la conversación, aparte de la vista para poder probarla con un contexto en memoria.
enum WelcomeConversationCommit {
    @MainActor
    static func commit(name: String?, currency: CurrencyCode, tracking: WelcomeConversationLogic.Tracking,
                       mode: OnboardingFlowMode = .initial,
                       context: ModelContext, sessionState: SessionState) {
        let sync = PreferenceSyncService.shared
        let finalName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        sync.set(string: finalName.isEmpty ? L10n.Profile.defaultName : finalName, forKey: "userName")
        sync.set(string: currency.rawValue, forKey: "defaultCurrencyCode")
        sync.set(string: DetailPeriod.thisMonth.rawValue, forKey: "defaultPeriod")
        sessionState.selectedPeriod = .thisMonth
        let expensesOnly = tracking == .expensesOnly
        sync.set(bool: expensesOnly, forKey: "expensesOnlyMode")
        sessionState.isExpensesOnlyMode = expensesOnly
        sync.set(string: tracking.mindset, forKey: "financialMindset")
        sessionState.financialMindset = tracking.mindset

        writeStore(currency: currency, tracking: tracking, context: context)

        do {
            try context.save()
            DS.Haptic.success()
        } catch {
            #if DEBUG
            print("WelcomeConversationCommit: Error saving onboarding data: \(error)")
            #endif
        }

        MetricsService.localRegistrationCompleted(mode: mode.rawValue)
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        PreferenceSyncService.shared.signalOnboardingCompleted()

        Task {
            await ExchangeRateService.shared.forceUpdateToday(context: context)
            SessionState.shared.needsExchangeRateWidgetRefresh = true
        }
    }

    /// Lo que el alta deja en el almacén: categorías por defecto siempre y los tipos de aviso. Sin cuenta, en los dos
    /// modos: la primera es el paso 1 de «Primeros pasos» (con «Solo gastos» también desde el 25-nov-2026). Aparte de las
    /// preferencias para probarlo con un contexto en memoria.
    @MainActor
    static func writeStore(currency: CurrencyCode, tracking: WelcomeConversationLogic.Tracking, context: ModelContext) {
        // Las categorías van siempre por defecto: «Prefiero crearlas yo» salió del alta.
        _ = seedDefaultCategoriesOnUserRequest(in: context)

        OnboardingDefaultNotifications.seedIfNeeded(in: context)
    }
}
