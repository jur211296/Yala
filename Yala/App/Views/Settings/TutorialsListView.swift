//
//  TutorialsListView.swift
//  Yala
//
//  Ajustes › Tutoriales: «Aprende Yala» (tutoriales 2.4, parte 1; opciones A1 + L2 elegidas por Jürgen el 8-dic). Arriba,
//  la barra «Lo esencial · N de 6»; luego los seis esenciales y los nueve de «Cuando lo necesites», cada uno con cuánto
//  lleva y su estado («Hecho» solo cuando los datos lo prueban: `Tutorial24Logica`); al final, «Volver a ver las guías».
//  Los tutoriales con video de 2.3 y la sección aparte de Integraciones se retiran: correo y Apple Pay son filas de aquí
//  que abren su guía de Integraciones.
//

import SwiftData
import SwiftUI

struct TutorialsListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Lo medido de los datos, releído cada vez que la lista aparece (al volver de hacer algo, la fila ya dice «Hecho»).
    @State private var datos = Tutorial24Datos()
    @State private var correoEsperaDesde: Date?
    @State private var guiasReiniciadas = false
    /// «Cómo pedirle cosas a Yala IA» (parte 3): la fila abre la hoja del «?» del chat.
    @State private var muestraComoPedir = false

    var body: some View {
        YalaSettingsList {
            cabecera
            ForEach(Tutorial24Grupo.allCases, id: \.self) { grupo in
                YalaSettingsSection(L10n.Tutoriales24.groupTitle(grupo)) {
                    ForEach(Tutorial24.de(grupo)) { tutorial in fila(tutorial) }
                }
            }
            YalaSettingsSection(L10n.Tutoriales24.guidesSection) {
                volverAVerLasGuias
            }
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Tutoriales24.title)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            // Con la lista de Ajustes al lado, la lista es la vuelta (UX 2.2 · L16-20).
            if !settingsListIsAlongside {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                }
            }
        }
        .task { await medir() }
        .comoPedir24DesdeLaBiblioteca(isPresented: $muestraComoPedir)
        .navigationDestination(for: Tutorial24.self) { tutorial in
            // Apple Pay abre su guía de Integraciones tal cual; el correo, también, salvo que lleve 2 días esperando.
            if case .integracion(let guia) = tutorial.modo, tutorial != .correo {
                IntegracionGuiaView(guia)
            } else {
                Tutorial24FlujoView(tutorial: tutorial)
            }
        }
    }

    // MARK: - Arriba

    private var cabecera: some View {
        Section {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(L10n.Tutoriales24.title)
                    .font(DS.Typography.title2.bold())
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.Tutoriales24.subtitle)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                barraDeEsenciales
                    .padding(.top, DS.Spacing.xs)
            }
            // Aire lateral: la fila no lleva márgenes, y con el texto a punto de caber en una línea SwiftUI recorta los
            // bordes de los glifos (medido 2026-10-03 en la cabecera de Tutoriales de antes).
            .padding(.horizontal, DS.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, DS.Spacing.lg)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
        }
    }

    /// «Lo esencial · N de 6» y la barra, como el progreso de Primeros pasos.
    private var barraDeEsenciales: some View {
        let hechos = Tutorial24Logica.esencialesHechos(datos: datos)
        let total = Tutorial24.esenciales.count
        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(L10n.Tutoriales24.essentialsProgress(hechos, total))
                .font(DS.Typography.subheadline.weight(.semibold))
                .foregroundStyle(.thPrimaryText)
                .monospacedDigit()
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule()
                        .fill(theme.accent)
                        .frame(width: proxy.size.width * CGFloat(hechos) / CGFloat(max(total, 1)))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("tutorial24_essentials_progress")
    }

    // MARK: - Filas

    @ViewBuilder
    private func fila(_ tutorial: Tutorial24) -> some View {
        let estado = estadoDeLaFila(tutorial)
        if tutorial == .yalaIA {
            // Parte 3: abre la hoja «Cómo pedirle cosas», la misma del «?» del chat de Yala IA.
            Button {
                muestraComoPedir = true
            } label: {
                // El mismo chevron que pinta el `NavigationLink` de las demás filas.
                HStack(spacing: DS.Spacing.sm) {
                    etiqueta(tutorial, estado: estado)
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.chevron)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(tutorial.rowID)
            .accessibilityValue(L10n.Tutoriales24.status(estado) ?? "")
        } else if estado == .pronto {
            // Lo construyen las partes 2 y 3: la fila se ve, dice «Pronto» y no abre nada roto.
            etiqueta(tutorial, estado: estado)
                .accessibilityElement(children: .combine)
                .accessibilityHint(L10n.Tutoriales24.soonHint)
                .accessibilityIdentifier(tutorial.rowID)
        } else {
            // En una `List`, el `NavigationLink` pinta su propio chevron.
            NavigationLink(value: tutorial) {
                etiqueta(tutorial, estado: estado)
            }
            .accessibilityIdentifier(tutorial.rowID)
            .accessibilityValue(L10n.Tutoriales24.status(estado) ?? "")
        }
    }

    /// A tamaños de accesibilidad, el estado baja a su propia línea: con el icono y la cápsula al lado, el título se
    /// quedaba en una letra por línea (medido a AX5 en el iPhone 17 Pro).
    @ViewBuilder
    private func etiqueta(_ tutorial: Tutorial24, estado: Tutorial24Estado) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(L10n.Tutoriales24.rowTitle(tutorial))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(estado == .pronto ? .thSecondaryText : .thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L10n.Tutoriales24.rowMeta(minutes: tutorial.minutos))
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if let texto = L10n.Tutoriales24.status(estado) {
                    Tutorial24Chip(texto: texto, estado: estado)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        } else {
            etiquetaEnFila(tutorial, estado: estado)
        }
    }

    private func etiquetaEnFila(_ tutorial: Tutorial24, estado: Tutorial24Estado) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: tutorial.icono)
                .font(DS.Typography.subheadline).fontWeight(.medium)
                .foregroundStyle(theme.onFill(tutorial.color))
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 6).fill(tutorial.color))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.Tutoriales24.rowTitle(tutorial))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(estado == .pronto ? .thSecondaryText : .thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L10n.Tutoriales24.rowMeta(minutes: tutorial.minutos))
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thSecondaryText)
            }
            Spacer(minLength: DS.Spacing.sm)
            if let texto = L10n.Tutoriales24.status(estado) {
                Tutorial24Chip(texto: texto, estado: estado)
            }
        }
        .contentShape(Rectangle())
    }

    private func estadoDeLaFila(_ tutorial: Tutorial24) -> Tutorial24Estado {
        let base = Tutorial24Logica.estado(tutorial, datos: datos, correoEsperaDesde: correoEsperaDesde, ahora: .now)
        return tutorial == .yalaIA ? ComoPedir24Catalogo.estadoDeLaFila(base) : base
    }

    // MARK: - Volver a ver las guías

    private var volverAVerLasGuias: some View {
        Button {
            GuiasDePantallaReinicio.volverAVer()
            DS.Haptic.success()
            guiasReiniciadas = true
            UIAccessibility.post(notification: .announcement, argument: L10n.Tutoriales24.guidesResetDone)
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: guiasReiniciadas ? "checkmark" : "arrow.counterclockwise")
                    .font(DS.Typography.subheadline).fontWeight(.medium)
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Tutoriales24.guidesReset)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thPrimaryText)
                    Text(guiasReiniciadas ? L10n.Tutoriales24.guidesResetDone : L10n.Tutoriales24.guidesResetDetail)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tutorial24_guides_reset")
    }

    // MARK: - Datos

    private func medir() async {
        Tutorial24Pruebas.limpiarTrasElReset()
        anotarEsperaDelCorreo()
        correoEsperaDesde = Tutorial24CorreoEspera.desde()
        datos = Tutorial24Medicion.medir(modelContext, widgetsPuestos: 0)
        let widgets = await Tutorial24Medicion.widgetsPuestos()
        datos.widgetsPuestos = widgets
    }

    /// Si la guía del correo llegó a su último paso (el que espera el primer aviso), empieza a contar los 2 días.
    private func anotarEsperaDelCorreo() {
        let id = IntegracionGuiaID.correos.progresoID
        let eleccion = IntegracionGuiaEleccionHecha(codificada: IntegracionGuiaProgresoStore.eleccion(id))
        let total = IntegracionGuiaCatalogo.pasos(.correos, eleccion: eleccion).count
        let progreso = IntegracionGuiaProgresoStore.cargar(id, total: total)
        if Tutorial24CorreoEspera.llegoAlUltimoPaso(maxVisto: progreso.maxVisto, totalDePasos: total) {
            Tutorial24CorreoEspera.anotar()
        }
    }
}

/// El estado de una fila: «Hecho» con su marca, «Nuevo» en el acento, lo demás en gris.
private struct Tutorial24Chip: View {
    let texto: String
    let estado: Tutorial24Estado

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: DS.Spacing.xxs) {
            if estado == .hecho {
                Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
            }
            Text(texto)
        }
        .font(DS.Typography.labelSmall.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xxs)
        .background(Capsule().fill(fondo))
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
    }

    private var color: Color {
        switch estado {
        case .hecho, .nuevo, .esperandoAviso: theme.accentText
        case .noLlegaNada: Color.emphasisPinkFill
        default: .secondary
        }
    }

    private var fondo: Color {
        switch estado {
        case .hecho, .nuevo, .esperandoAviso: theme.accent.opacity(0.12)
        case .noLlegaNada: Color.emphasisPinkFill.opacity(0.12)
        default: Color.secondary.opacity(0.12)
        }
    }
}
