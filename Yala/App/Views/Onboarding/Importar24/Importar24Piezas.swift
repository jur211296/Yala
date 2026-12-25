//
//  Importar24Piezas.swift
//  Yala
//
//  Las piezas de «Empieza con tu último mes» que son del patrón de las guías de Integraciones (2.4, parte 2): las
//  rayitas de arriba que saltan a un paso ya visto, «‹ Atrás» y el botón de seguir abajo, y «¿Tienes problemas?». Las de
//  `IntegracionGuiaView` son privadas y su carpeta queda fuera de este encargo: estas pintan lo mismo, con los mismos
//  tokens, textos y avance (`IntegracionGuiaProgreso`). La próxima vez que se toque la guía de Integraciones, que use
//  estas o las suba a su carpeta.
//
//  También van aquí las tres hojas del paso: la contraseña del PDF (los textos de la hoja de la foto), «No lo tengo a
//  mano» y «¿Tienes problemas?».
//

import SwiftUI

// MARK: - Rayitas

struct Importar24Rayitas: View {
    let progreso: IntegracionGuiaProgreso
    let alSaltar: (Int) -> Void

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var alto: CGFloat = 6 // A11Y-DT: @ScaledMetric

    var body: some View {
        HStack(spacing: DS.Spacing.xs) {
            ForEach(0..<progreso.total, id: \.self) { indice in
                Button {
                    alSaltar(indice)
                } label: {
                    Capsule()
                        .fill(color(indice))
                        .frame(height: alto)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!progreso.puedeSaltar(a: indice))
                .accessibilityLabel(progreso.puedeSaltar(a: indice)
                                    ? L10n.IntegracionesGuias24.dotSeen(indice + 1)
                                    : L10n.IntegracionesGuias24.dotNotYet(indice + 1))
                .accessibilityAddTraits(indice == progreso.actual ? .isSelected : [])
                .accessibilityIdentifier("importar24_dot_\(indice)")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.IntegracionesGuias24.dots)
    }

    private func color(_ indice: Int) -> AnyShapeStyle {
        if indice == progreso.actual { return AnyShapeStyle(theme.accent) }
        if indice <= progreso.maxVisto { return AnyShapeStyle(theme.accent.opacity(0.4)) }
        return AnyShapeStyle(.quaternary)
    }
}

// MARK: - Abajo

/// «‹ Atrás» y el botón de seguir, siempre visibles; uno debajo del otro si no caben (texto grande, idiomas largos).
struct Importar24BotonesAbajo<Extra: View>: View {
    let atrasDesactivado: Bool
    let siguiente: String
    var siguienteIcono: String? = "chevron.right"
    var siguienteDesactivado = false
    var cargando = false
    /// Con texto de accesibilidad, el texto corto del patrón de Integraciones («Siguiente», «Guardar») y sin ícono: el
    /// botón es de una línea y a AX5 «Elegir el archivo» salía cortado.
    var siguienteCorto: String = L10n.IntegracionesGuias24.next
    let alAtras: () -> Void
    let alSiguiente: () -> Void
    @ViewBuilder var extra: () -> Extra

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            // `ViewThatFits` daba la fila por buena a AX5 porque el botón se corta en vez de crecer («Siguie…»).
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: DS.Spacing.sm) { seguir; atras }
            } else {
                ViewThatFits(in: .horizontal) {
                    FilaDeBotones(spacing: DS.Spacing.md) { atras; seguir }
                    VStack(spacing: DS.Spacing.sm) { seguir; atras }
                }
            }
            extra()
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private var atras: some View {
        YalaSecondaryButton(L10n.IntegracionesGuias24.back, icon: "chevron.left", isDisabled: atrasDesactivado,
                            action: alAtras)
            .accessibilityIdentifier("importar24_back")
    }

    private var seguir: some View {
        let corto = dynamicTypeSize.isAccessibilitySize
        return YalaPrimaryButton(corto ? siguienteCorto : siguiente, icon: corto ? nil : siguienteIcono,
                                 isDisabled: siguienteDesactivado, isLoading: cargando,
                                 keepsDisabledToneInBar: true, action: alSiguiente)
            .accessibilityLabel(siguiente)
            .accessibilityIdentifier("importar24_next")
    }
}

/// «¿Tienes problemas?», como en las guías de Integraciones.
struct Importar24Problemas: View {
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Text(L10n.IntegracionesGuias24.problems)
                .font(DS.Typography.subheadline)
                .underline()
                .foregroundStyle(.thPrimaryText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("importar24_problems")
    }
}

/// Un enlace de texto subrayado de 44 pt (las salidas «No lo tengo a mano», «Empezar en blanco», «Mejor a la Bandeja»).
struct Importar24Enlace: View {
    let texto: String
    let id: String
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Text(texto)
                .font(DS.Typography.subheadline.weight(.semibold))
                .underline()
                .foregroundStyle(.thPrimaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

// MARK: - Hoja de la contraseña

/// La contraseña del PDF, con los textos de la hoja de la foto. No se guarda: solo abre el archivo aquí.
struct Importar24ClaveSheet: View {
    let claveIncorrecta: Bool
    let alAbrir: (String) -> Void
    let alCancelar: () -> Void

    @State private var clave = ""
    @FocusState private var enfocado: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(L10n.Image.Entry.passwordMessage)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    SecureField(L10n.Image.Entry.passwordField, text: $clave)
                        .textContentType(.password)
                        .focused($enfocado)
                        .submitLabel(.go)
                        .onSubmit { abrir() }
                        .padding(DS.Spacing.md)
                        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                        .accessibilityIdentifier("importar24_password_field")
                    if claveIncorrecta {
                        Label(L10n.Image.Entry.passwordWrong, systemImage: "exclamationmark.circle")
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thPrimaryText)
                            .accessibilityIdentifier("importar24_password_wrong")
                    }
                    Text(L10n.Image.Entry.passwordHint)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    YalaPrimaryButton(L10n.Image.Entry.passwordOpen, isDisabled: clave.isEmpty) { abrir() }
                        .accessibilityIdentifier("importar24_password_open")
                }
                .padding(DS.Spacing.lg)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.Image.Entry.passwordTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarTextButton(L10n.Action.cancel, action: alCancelar)
                        .accessibilityIdentifier("importar24_password_cancel")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .onAppear { enfocado = true }
        .presentationDetents([.large])
        .interactiveDismissDisabled()
    }

    private func abrir() {
        guard !clave.isEmpty else { return }
        alAbrir(clave)
    }
}

// MARK: - «No lo tengo a mano»

struct Importar24NoLoTengoSheet: View {
    let alRecordar: () -> Void
    let alEmpezarAMano: () -> Void

    @State private var detent: PresentationDetent = .medium

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                Text(L10n.Importar24.notAtHandTitle)
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("importar24_notathand_title")
                Text(L10n.Importar24.notAtHandBody)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: DS.Spacing.sm) {
                    YalaPrimaryButton(L10n.Importar24.remindTomorrow, icon: "bell", action: alRecordar)
                        .accessibilityIdentifier("importar24_remind")
                    YalaSecondaryButton(L10n.Importar24.startByHand, action: alEmpezarAMano)
                        .accessibilityIdentifier("importar24_by_hand")
                }
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .yalaScreenBackground(detent == .large ? .subtle : .transparent)
        .yalaSheetDetents([.medium, .large], selection: $detent)
    }
}

// MARK: - «¿Tienes problemas?»

/// La guía de la web y «Escribirle a Yala», con los textos de Integraciones. No hay guía propia de importar todavía:
/// lleva al índice de las guías (`IntegracionesGuiasWeb.indice`).
struct Importar24ProblemasSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var muestraFormulario = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(L10n.Importar24.problemsBody)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: DS.Spacing.sm) {
                        if let guia = URL(string: IntegracionesGuiasWeb.indice) {
                            YalaPrimaryButton(L10n.Integraciones24.problemsWeb) { openURL(guia) }
                                .accessibilityIdentifier("importar24_problems_web")
                        }
                        YalaSecondaryButton(L10n.Integraciones24.problemsWrite) { muestraFormulario = true }
                            .accessibilityIdentifier("importar24_problems_write")
                    }
                }
                .padding(DS.Spacing.lg)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(L10n.Integraciones24.problems)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(L10n.Integraciones24.problemsClose) { dismiss() }
                        .accessibilityIdentifier("importar24_problems_close")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .yalaSheetDetents([.medium, .large])
        .sheet(isPresented: $muestraFormulario) {
            SupportFormSheet()
        }
    }
}
