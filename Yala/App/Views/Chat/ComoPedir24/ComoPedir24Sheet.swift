//
//  ComoPedir24Sheet.swift
//  Yala
//
//  «Cómo pedirle cosas a Yala IA» (tutoriales 2.4, parte 3, opción G1): la hoja del «?» del chat y de la fila de la
//  biblioteca. Mismo molde que la hoja «?» de Integraciones (`IntegracionesAyudaSheet`): barra con el título en línea y
//  «Listo», lista de Ajustes, media altura o grande. Arriba, para qué sirve y las tres pestañas; luego «Así funciona
//  mejor» (cada ejemplo se toca) y «Mejor evita» (cada uno con su porqué); al pie, «¿Tienes problemas?».
//
//  Tocar un ejemplo NO lo envía: quien abre la hoja recibe el texto en `onElegir` al cerrarse la hoja y decide qué hacer
//  con él (`ComoPedir24Catalogo.alTocar`). La hoja solo se cierra.
//

import SwiftUI

struct ComoPedir24Sheet: View {
    let origen: ComoPedir24Origen
    let tienePro: Bool
    /// El chat sin conexión: el ejemplo queda escrito y se envía al volver internet.
    var sinConexion: Bool = false
    /// El ejemplo elegido. Se llama antes de cerrar; quien presenta actúa en el `onDismiss` de su `.sheet`.
    let onElegir: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pestana: ComoPedir24Pestana = ComoPedir24Catalogo.pestanaInicial
    @State private var detent: PresentationDetent = .large
    @State private var muestraProblemas = false

    var body: some View {
        NavigationStack {
            YalaSettingsList {
                cabecera
                YalaSettingsSection(L10n.ComoPedir24.sectionGood) {
                    ForEach(ComoPedir24Catalogo.buenos(pestana)) { ejemplo in filaBuena(ejemplo) }
                } footer: {
                    if pestana == .anotar {
                        Text(L10n.ComoPedir24.anotarTip)
                    }
                }
                YalaSettingsSection(L10n.ComoPedir24.sectionAvoid) {
                    ForEach(ComoPedir24Catalogo.evita(pestana)) { ejemplo in filaEvita(ejemplo) }
                }
                Section {
                    Tutorial24BotonProblemas { muestraProblemas = true }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle(L10n.ComoPedir24.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(L10n.ComoPedir24.done) { dismiss() }
                        .accessibilityIdentifier("comoPedir24_done")
                }
            }
            .yalaScreenBackground(detent == .large ? .subtle : .transparent)
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .sheet(isPresented: $muestraProblemas) {
            Tutorial24ProblemasSheet(tutorial: .yalaIA)
        }
        .accessibilityIdentifier("comoPedir24_sheet")
    }

    // MARK: - Arriba

    private var cabecera: some View {
        Section {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                Text(L10n.ComoPedir24.subtitle(origen, tienePro: tienePro))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("comoPedir24_subtitle")
                if sinConexion && tienePro {
                    Label(L10n.ComoPedir24.offline, systemImage: "wifi.slash")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("comoPedir24_offline")
                }
                pestanas
                    .accessibilityIdentifier("comoPedir24_tabs")
            }
            // Aire lateral como la cabecera de «Aprende Yala»: la fila no lleva márgenes.
            .padding(.horizontal, DS.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, DS.Spacing.sm)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
        }
    }

    /// Las tres pestañas en la píldora de la app. A tamaños de accesibilidad no caben en una fila (a AX5 partían «Anotar»
    /// en tres trozos): van una debajo de otra, con el mismo relleno para la elegida.
    @ViewBuilder
    private var pestanas: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: DS.Spacing.xs) {
                ForEach(ComoPedir24Pestana.allCases) { opcion in
                    Button {
                        guard opcion != pestana else { return }
                        DS.Haptic.selection()
                        pestana = opcion
                    } label: {
                        Text(L10n.ComoPedir24.tab(opcion))
                            .font(DS.Typography.label.weight(opcion == pestana ? .semibold : .medium))
                            .foregroundStyle(opcion == pestana ? theme.onAccent : Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .padding(.horizontal, DS.Spacing.lg)
                            .background(Capsule().fill(opcion == pestana ? theme.accent : Color.clear))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(opcion == pestana ? .isSelected : [])
                }
            }
            .padding(DS.Spacing.xs)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(.thCard))
            .dsAnimation(DS.Animation.selection, value: pestana, reduceMotion: reduceMotion)
        } else {
            GenericSegmentedPill(
                options: ComoPedir24Pestana.allCases,
                selection: $pestana,
                labelProvider: { L10n.ComoPedir24.tab($0) },
                selectedFillColorProvider: { _ in theme.accent }
            )
        }
    }

    // MARK: - Filas

    /// Un ejemplo bueno: se toca y se escribe (o abre Yala IA, o la oferta de Pro). Toda la fila es el botón.
    private func filaBuena(_ ejemplo: ComoPedir24Ejemplo) -> some View {
        Button {
            DS.Haptic.selection()
            onElegir(ejemplo.texto)
            dismiss()
        } label: {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.ComoPedir24.quoted(ejemplo.texto))
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if let porQue = ejemplo.porQue {
                        Text(porQue)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: tienePro ? "square.and.pencil" : "lock.fill")
                    .font(DS.Typography.subheadline.weight(.semibold))
                    .foregroundStyle(theme.accentText)
                    .frame(minWidth: 24, minHeight: 24)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, DS.Spacing.xxs)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(L10n.ComoPedir24.exampleHint(origen, tienePro: tienePro))
        .accessibilityIdentifier("comoPedir24_example_\(ejemplo.id)")
    }

    /// Un ejemplo que funciona peor: no se toca; dice por qué.
    private func filaEvita(_ ejemplo: ComoPedir24Ejemplo) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            Image(systemName: "xmark.circle.fill")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
                .frame(minWidth: 24, minHeight: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.ComoPedir24.quoted(ejemplo.texto))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if let porQue = ejemplo.porQue {
                    Text(porQue)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, DS.Spacing.xxs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L10n.ComoPedir24.avoidLabel): \(L10n.ComoPedir24.quoted(ejemplo.texto)). \(ejemplo.porQue ?? "")")
        .accessibilityIdentifier("comoPedir24_avoid_\(ejemplo.id)")
    }
}
