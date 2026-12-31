//
//  HomeScreenTutorialPages.swift
//  Yala
//
//  Y23-16 · Las piezas del paso 7 de Primeros pasos (prototipo oficial v35, pestaña 8): cada parte de la página corta
//  con su ilustración y cada mini tutorial con sus pasos. Lo que ya existe se reutiliza tal cual: los pasos y la
//  garantía de la guía de Apple Pay de Tutoriales, las frases de «Siri y Atajos» y el botón que abre los atajos de Yala.
//  Los importes y el recibo son de ejemplo (la ficha: los datos del prototipo son solo para mostrar).
//

import SwiftUI

// MARK: - Una historia

/// Una historia del paso 7 (opción B de Jürgen, 20-nov-2026): el ejemplo de cómo se ve en el centro y el beneficio en
/// grande abajo, en tono de invitación. Compartir y Siri se ven distintos: un recibo que llega por chat y una
/// conversación con Siri.
struct HomeScreenStoryPart: View {
    let method: HomeScreenTutorialLogic.Method

    private typealias S = PrimerosPasosPaso7Text.Story
    private typealias T = L10n.PrimerosPasos23.Home

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            example
                .frame(maxWidth: .infinity)
                .padding(.top, DS.Spacing.md)
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    Text(title)
                        .font(DS.Typography.welcomeHeadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if method.isPro { ProBadge(size: .small) }
                }
                Text(message)
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var title: String {
        switch method {
        case .widget: S.widgetTitle
        case .applePay: S.applePayTitle
        case .share: S.shareTitle
        case .mail: S.mailTitle
        case .siri: S.siriTitle
        case .ai: L10n.ConectaTuIA.paso7StoryTitle
        }
    }

    private var message: String {
        switch method {
        case .widget: S.widgetMessage
        case .applePay: S.applePayMessage
        case .share: S.shareMessage
        case .mail: T.mailPartMessage
        case .siri: S.siriMessage
        case .ai: L10n.ConectaTuIA.paso7StoryMessage
        }
    }

    @ViewBuilder
    private var example: some View {
        switch method {
        case .widget: HomeScreenWidgetIllustration()
        case .applePay: HomeScreenApplePayStory()
        case .share: HomeScreenShareStory()
        case .mail: HomeScreenMailIllustration()
        case .siri: HomeScreenSiriStory()
        case .ai: ConectaTuIAStory()
        }
    }
}

// MARK: - Ilustraciones

/// Una pantalla de inicio con iconos de apps, el widget «Nuevo registro» y el de gastos del mes.
private struct HomeScreenWidgetIllustration: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.md) {
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: DS.Radius.md)
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 52, height: 52)
                }
            }
            HStack(spacing: DS.Spacing.sm) {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Label {
                        Text(verbatim: "Yala")
                    } icon: {
                        Image(systemName: "sparkles")
                    }
                    .font(DS.Typography.captionSmall.weight(.semibold))
                    .foregroundStyle(.secondary)
                    Text(L10n.Accessibility.newRecord)
                        .font(DS.Typography.headline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .font(DS.Typography.title3.weight(.bold))
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(theme.accent))
            }
            .padding(DS.Spacing.md)
            .frame(maxWidth: 260)
            .background(RoundedRectangle(cornerRadius: DS.Radius.xl).fill(theme.card))
            // El otro uso: cuánto llevas gastado, sin abrir la app (la maqueta del tema 1).
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(PrimerosPasosPaso7Text.Story.widgetSpent)
                    .font(DS.Typography.captionSmall.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(verbatim: spent)
                    .font(DS.Typography.title3.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(DS.Spacing.md)
            .frame(maxWidth: 260, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: DS.Radius.xl).fill(theme.card))
        }
        .padding(DS.Spacing.lg)
        .background(RoundedRectangle(cornerRadius: DS.Radius.xl).fill(Color.primary.opacity(0.05)))
        .accessibilityHidden(true)
    }

    /// Importe de ejemplo, en la moneda de la persona.
    private var spent: String {
        appPreferences.currencySinTapar(1240.5, currencyCode: appPreferences.defaultCurrencyCode.rawValue)
    }
}

/// Un pago de Apple Pay y el aviso de Yala que llega por revisar.
private struct HomeScreenApplePayIllustration: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    private var amount: String {
        appPreferences.currencySinTapar(18.5, currencyCode: appPreferences.defaultCurrencyCode.rawValue)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.md) {
                RoundedRectangle(cornerRadius: DS.Radius.sm)
                    .fill(Color.electricIndigo)
                    .frame(width: 56, height: 36)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.PrimerosPasos23.Home.applePayPartPaid(amount))
                        .font(DS.Typography.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: "Apple Pay")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
            HomeScreenExamplePush(text: L10n.PrimerosPasos23.Home.applePayPartPush(amount))
        }
        .accessibilityHidden(true)
    }
}

/// Un aviso del banco de ejemplo y lo que deja en la Bandeja (Y23-19).
private struct HomeScreenMailIllustration: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    private var amount: String {
        appPreferences.currencySinTapar(23.5, currencyCode: appPreferences.defaultCurrencyCode.rawValue)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "envelope.fill")
                    .font(DS.Typography.title3)
                    .foregroundStyle(Color.blue)
                    .frame(width: 44, height: 36)
                    .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(Color.blue.opacity(0.18)))
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.PrimerosPasos23.Home.mailPartMail(amount))
                        .font(DS.Typography.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L10n.PrimerosPasos23.Home.mailPartFrom)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
            HomeScreenExamplePush(text: L10n.PrimerosPasos23.Home.mailPartPush(amount))
        }
        .accessibilityHidden(true)
    }
}

/// Un aviso de ejemplo de Yala, como una notificación.
private struct HomeScreenExamplePush: View {
    let text: String

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            Image(systemName: "sparkles")
                .font(DS.Typography.body.weight(.semibold))
                .foregroundStyle(theme.onAccent)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(theme.accent))
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(verbatim: "Yala").font(DS.Typography.subheadline.weight(.semibold))
                Text(text)
                    .font(DS.Typography.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
    }
}

/// La hoja de compartir de iOS con un recibo y Yala entre las apps.
struct HomeScreenShareIllustration: View {
    @Environment(\.yalaTheme) private var theme

    private static let apps: [(name: String, color: Color, isYala: Bool)] = [
        ("messages", .green, false), ("whatsapp", .green, false), ("Yala", .electricIndigo, true),
        ("mail", .blue, false), ("notes", .yellow, false),
    ]

    private var receipt: UIImage? {
        let supported: Set<String> = ["de", "en", "es", "fr", "it", "pt"]
        let lang = LanguageManager.baseLanguageCode(of: Bundle.main.preferredLocalizations.first ?? "en")
        return UIImage(named: "ExampleImages/example-receipt-\(supported.contains(lang) ? lang : "en")")
    }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            if let receipt {
                Image(uiImage: receipt)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 120, height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            }
            HStack(spacing: DS.Spacing.md) {
                ForEach(Self.apps, id: \.name) { app in
                    VStack(spacing: DS.Spacing.xxs) {
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .fill(app.color.opacity(app.isYala ? 1 : 0.5))
                            .frame(width: 44, height: 44)
                            .overlay {
                                if app.isYala {
                                    Image(systemName: "sparkles").foregroundStyle(.white)
                                }
                            }
                            .overlay {
                                if app.isYala {
                                    RoundedRectangle(cornerRadius: DS.Radius.sm + 3)
                                        .stroke(theme.accentText, lineWidth: 2)
                                        .padding(-3)
                                }
                            }
                        // Solo el nombre de Yala: los de las demás apps cambian con el idioma de iOS.
                        Text(verbatim: app.isYala ? app.name : " ")
                            .font(DS.Typography.captionSmall.weight(.semibold))
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: DS.Radius.xl).fill(theme.card))
        .accessibilityHidden(true)
    }
}

/// Apple Pay de punta a punta: el pago, el aviso de Yala y la fila que espera en la Bandeja con «Aprobar».
private struct HomeScreenApplePayStory: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    private var amount: String {
        appPreferences.currencySinTapar(18.5, currencyCode: appPreferences.defaultCurrencyCode.rawValue)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            HomeScreenApplePayIllustration()
            Image(systemName: "arrow.down")
                .font(DS.Typography.caption.weight(.bold))
                .foregroundStyle(.secondary)
            HStack(spacing: DS.Spacing.md) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(PrimerosPasosPaso7Text.Story.applePayMerchant)
                        .font(DS.Typography.subheadline.weight(.semibold))
                    Text(PrimerosPasosPaso7Text.Story.applePayInboxDetail)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: DS.Spacing.sm)
                Text(verbatim: amount)
                    .font(DS.Typography.subheadline.weight(.semibold))
                Text(PrimerosPasosPaso7Text.Story.applePayApprove)
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xxs)
                    .background(Capsule().fill(theme.accent))
            }
            .padding(DS.Spacing.md)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
        }
        .accessibilityHidden(true)
    }
}

/// Compartir: el recibo llega por un chat, se comparte con Yala y queda leído, por revisar.
private struct HomeScreenShareStory: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    private var amount: String {
        appPreferences.currencySinTapar(74.5, currencyCode: appPreferences.defaultCurrencyCode.rawValue)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Label(PrimerosPasosPaso7Text.Story.shareSentBy, systemImage: "bubble.left.fill")
                    .font(DS.Typography.captionSmall.weight(.semibold))
                    .foregroundStyle(.secondary)
                HomeScreenShareIllustration()
            }
            Image(systemName: "arrow.down")
                .font(DS.Typography.caption.weight(.bold))
                .foregroundStyle(.secondary)
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "doc.text.viewfinder")
                    .font(DS.Typography.body.weight(.semibold))
                    .foregroundStyle(Color.teal)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(Color.teal.opacity(0.18)))
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(PrimerosPasosPaso7Text.Story.shareMerchant)
                        .font(DS.Typography.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(PrimerosPasosPaso7Text.Story.shareRead)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: DS.Spacing.sm)
                Text(verbatim: amount)
                    .font(DS.Typography.subheadline.weight(.semibold))
            }
            .padding(DS.Spacing.md)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
        }
        .accessibilityHidden(true)
    }
}

/// Siri: dos frases de verdad («Nuevo registro en Yala», «Cuánto gasté en Yala») y lo que pasa con la primera.
private struct HomeScreenSiriStory: View {
    @Environment(\.yalaTheme) private var theme

    private func app(_ key: String) -> String { L10n.PrimerosPasos23.appText(key) }
    private func quoted(_ phrase: String) -> String { String(format: app("siriShortcuts.quotedPhrase"), phrase) }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            Circle()
                .fill(AngularGradient(colors: [.purple, .hotPink, .teal, .electricIndigo, .purple], center: .center))
                .frame(width: 56, height: 56)
            bubble(quoted(L10n.PrimerosPasos23.Home.siriNewRecordPhrase), mine: true)
            bubble(PrimerosPasosPaso7Text.Story.siriNewRecordAnswer, mine: false)
            bubble(quoted(app("siriShortcuts.phrase.spending")), mine: true)
        }
        .accessibilityHidden(true)
    }

    private func bubble(_ text: String, mine: Bool) -> some View {
        Text(text)
            .font(DS.Typography.subheadline.weight(mine ? .semibold : .regular))
            .fixedSize(horizontal: false, vertical: true)
            .padding(DS.Spacing.md)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(mine ? theme.accent.opacity(0.25) : theme.card))
            .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }
}

// MARK: - Un mini tutorial

struct HomeScreenMethodPage: View {
    let method: HomeScreenTutorialLogic.Method
    let methods: [HomeScreenTutorialLogic.Method]
    let onDone: () -> Void
    /// «‹»: vuelve a su historia sin darla por hecha (desde el 20-nov-2026 omitir es pasar la historia).
    let onBack: () -> Void

    private typealias T = L10n.PrimerosPasos23.Home

    @Environment(\.openURL) private var openURL
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    // La cabecera de Yala IA (pieza 4 de la mascota): una vez, arriba del mini tutorial.
                    MascotaCabeceraTutorial(tema: MascotaCabeceraTema.de(metodo: method))
                    HomeScreenMethodTile(method: method)
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Text(title)
                            .font(DS.Typography.welcomeHeadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("home_tutorial_method_title")
                        Text(subtitle)
                            .font(DS.Typography.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, DS.Spacing.lg)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
            footer
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.bottom, DS.Spacing.md)
        }
    }

    /// «‹» para volver a la historia y «Tutorial · 2 de 4 · Apple Pay».
    private var header: some View {
        HStack {
            YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back, action: onBack)
                .accessibilityIdentifier("home_tutorial_method_back")
            Spacer()
            Text(PrimerosPasosPaso7Text.Story.eyebrow(HomeScreenTutorialLogic.position(of: method, in: methods),
                                                      methods.count, HomeScreenMethodText.name(method)))
                .font(DS.Typography.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
    }

    private var title: String {
        switch method {
        case .widget: T.widgetTitle
        case .applePay: L10n.Tutorials.applePayTitle
        case .share: T.shareTitle
        case .mail: T.mailTitle
        case .siri: T.siriTitle
        case .ai: L10n.ConectaTuIA.paso7MethodTitle
        }
    }

    private var subtitle: String {
        switch method {
        case .widget: T.widgetSubtitle
        case .applePay: L10n.Tutorials.applePayIntroDesc
        case .share: T.shareSubtitle
        case .mail: T.mailSubtitle
        case .siri: T.siriSubtitle
        case .ai: L10n.ConectaTuIA.paso7MethodSubtitle
        }
    }

    @ViewBuilder
    private var content: some View {
        switch method {
        case .widget:
            HomeScreenNumberedSteps(steps: [T.widgetStep1, T.widgetStep2, T.widgetStep3, T.widgetStep4])
        case .applePay:
            HomeScreenNumberedSteps(steps: Tutorial.applePay.steps.map { step in
                HomeScreenNumberedSteps.Step(title: step.title, detail: step.description)
            })
            guarantee(L10n.Tutorials.applePayGuarantee)
            // En el contenido y no abajo: abajo va un solo botón (nunca uno debajo de otro).
            YalaSecondaryButton(L10n.Tutorials.applePayOpenShortcuts, icon: "arrow.up.forward.app") {
                if let url = URL(string: "shortcuts://") { openURL(url) }
            }
            .accessibilityIdentifier("home_tutorial_open_shortcuts")
            .primerosPasosButtonText()
        case .share:
            HomeScreenShareIllustration()
            HomeScreenNumberedSteps(steps: [T.shareStep1, T.shareStep2, T.shareStep3])
        case .mail:
            HomeScreenMailAddressCard()
            HomeScreenNumberedSteps(steps: [T.mailStep1, T.mailStep2, T.mailStep3])
            Label {
                Text(T.mailStep3Detail).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "info.circle").foregroundStyle(.secondary)
            }
            .font(DS.Typography.subheadline)
            .foregroundStyle(.secondary)
            Label {
                Text(T.mailSoon).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "sparkles").foregroundStyle(.thAccentText)
            }
            .font(DS.Typography.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("home_tutorial_mail_soon")
        case .siri:
            HomeScreenSiriPhrases()
            // El botón de Yala se ve; el toque lo recibe el de Apple, encima y transparente (como en «Siri y Atajos»).
            YalaSecondaryButton(L10n.PrimerosPasos23.appText("siriShortcuts.openShortcuts"), icon: "square.on.square") {}
                .primerosPasosButtonText()
                .allowsHitTesting(false)
                .overlay { ShortcutsPageButtonOverlay() }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.PrimerosPasos23.appText("siriShortcuts.openShortcuts"))
                .accessibilityAddTraits(.isButton)
        case .ai:
            ConectaTuIAPuertaGuide()
        }
    }

    private func guarantee(_ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "checkmark.shield.fill").foregroundStyle(Color.incomeAmount)
        }
        .font(DS.Typography.subheadline)
        .foregroundStyle(.secondary)
    }

    /// Un solo botón abajo: el que da la manera por hecha y pasa a la siguiente historia.
    @ViewBuilder
    private var footer: some View {
        switch method {
        case .widget: doneButton(T.widgetDone)
        case .applePay: doneButton(T.applePayDone)
        case .share: doneButton(L10n.Common.understood)
        case .mail, .siri, .ai: doneButton(L10n.Action.done)
        }
    }

    private func doneButton(_ title: String) -> some View {
        YalaPrimaryButton(title, action: onDone)
            .accessibilityIdentifier("home_tutorial_method_done")
            .primerosPasosButtonText()
    }
}

/// «Tu dirección de Yala» con «Copiar»: la misma dirección que Ajustes › Correo del banco (`BankEmailModel`, que la pide al
/// gateway). Mientras llega, «Cargando…»; si falla, «Reintentar». El modelo vive en la tarjeta: si iOS rehace la pantalla,
/// la vuelve a pedir, y la dirección de una cuenta no cambia.
private struct HomeScreenMailAddressCard: View {
    @State private var model = BankEmailModel()
    @State private var copied = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.PrimerosPasos23.Home.mailAddressCaption)
                .font(DS.Typography.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            switch model.phase {
            case .loading:
                HStack(spacing: DS.Spacing.sm) {
                    ProgressView()
                    Text(L10n.BankEmail.addressLoading)
                        .foregroundStyle(.secondary)
                }
                .transition(.loadingPlaceholder)
            case .failed:
                Text(L10n.BankEmail.addressError)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L10n.BankEmail.retry) {
                    Task { await model.refresh() }
                }
                .font(DS.Typography.body.weight(.semibold))
                .foregroundStyle(.thAccentText)
                .frame(minHeight: 44)
                .accessibilityIdentifier("home_tutorial_mail_retry")
            case .ready(let info):
                Text(verbatim: info.address)
                    .font(DS.Typography.bodyBold)
                    .textSelection(.enabled)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("home_tutorial_mail_address")
                YalaSecondaryButton(copied ? L10n.BankEmail.copied : L10n.PrimerosPasos23.Home.mailCopy,
                                    icon: copied ? "checkmark" : "doc.on.doc") {
                    UIPasteboard.general.string = info.address
                    copied = true
                    DS.Haptic.success()
                }
                .primerosPasosButtonText()
                .accessibilityIdentifier("home_tutorial_mail_copy")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.md)
        .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
        .task { await model.refresh() }
    }
}

/// Pasos numerados, con su título y, si lo hay, el detalle debajo.
struct HomeScreenNumberedSteps: View {
    struct Step {
        let title: String
        var detail: String?
    }

    let steps: [Step]

    init(steps: [Step]) { self.steps = steps }
    init(steps: [String]) { self.steps = steps.map { Step(title: $0) } }

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    Text(verbatim: "\(index + 1)")
                        .font(DS.Typography.subheadline.weight(.bold))
                        .foregroundStyle(theme.onAccent)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(theme.accent))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(step.title)
                            .font(step.detail == nil ? DS.Typography.body : DS.Typography.body.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail = step.detail {
                            Text(detail)
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(DS.Spacing.md)
                .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("home_tutorial_step_\(index + 1)")
            }
        }
    }
}

/// Las frases de «Siri y Atajos» que la ficha enseña, con la insignia Pro donde la llevan.
private struct HomeScreenSiriPhrases: View {
    @Environment(\.yalaTheme) private var theme

    private func app(_ key: String) -> String { L10n.PrimerosPasos23.appText(key) }

    private var phrases: [(phrase: String, detail: String, isPro: Bool)] {
        [
            (app("siriShortcuts.siri.phrase"), app("siriShortcuts.siri.description"), true),
            (L10n.PrimerosPasos23.Home.siriNewRecordPhrase, app("siriShortcuts.desc.quick"), false),
            (app("siriShortcuts.phrase.voice"), app("siriShortcuts.desc.voice"), true),
            (app("siriShortcuts.phrase.image"), app("siriShortcuts.desc.image"), true),
            (app("siriShortcuts.phrase.spending"), app("siriShortcuts.desc.spending"), false),
            (app("siriShortcuts.phrase.balance"), app("siriShortcuts.desc.balance"), false),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            ForEach(phrases, id: \.phrase) { item in
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    HStack(spacing: DS.Spacing.sm) {
                        Text(String(format: app("siriShortcuts.quotedPhrase"), item.phrase))
                            .font(DS.Typography.body.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if item.isPro { ProBadge(size: .small) }
                    }
                    Text(item.detail)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Spacing.md)
                .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
                .accessibilityElement(children: .combine)
            }
        }
    }
}
