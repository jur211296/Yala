//
//  CompartidoHojaContenido.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): lo de dentro de la hoja con quién compartir. Arriba «Grupo | Persona»;
//  en cada lado, primero la acción («Crear grupo» o «Escribir un nombre») y debajo los grupos o las personas como bolitas
//  (avatar redondo y nombre debajo), por actividad reciente. Lo elegido lleva su marca. La monta `GroupPickerSheet`, así
//  que la heredan todos los que la presentan (Paso 0, D1).
//

import SwiftData
import SwiftUI

struct CompartidoHojaContenido: View {
    let groups: [SplitGroup]
    let selectedGroupID: UUID?
    let onSelect: (SplitGroup) -> Void
    /// «Escribir un nombre»: sin él, Persona solo enseña a las personas que ya tienes.
    var onNewPerson: ((String) -> Void)?
    /// «Crear grupo»: sin él, Grupo solo enseña los grupos.
    var onCreateGroup: (() -> Void)?
    /// «No compartir», con algo ya elegido (la Bandeja).
    var onClear: (() -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var bubbleWidth: CGFloat = 76
    /// Bajo `-uitest`, el último lado usado vive en memoria del proceso: `-uitest-reset` no borra la marca de
    /// `UserDefaults`, y una corrida dejaba la hoja abierta en Persona para la siguiente.
    private static var ultimoEnPruebas: AccesoCompartidoLogic.Segmento?
    @State private var segment: AccesoCompartidoLogic.Segmento = .grupo
    @State private var didPickInitialSegment = false
    @State private var lastActivity: [UUID: Date] = [:]
    @State private var gridWidth: CGFloat = 0
    @State private var isWritingName = false
    @State private var newName = ""
    @FocusState private var nameFocused: Bool

    private var destinos: [AccesoCompartidoLogic.Destino] {
        groups.map { .init(id: $0.id, nombre: $0.name, esPersona: $0.isPerson, creadoEn: $0.createdAt) }
    }

    /// Con personas o con forma de añadirlas, la hoja tiene dos lados; si no, solo los grupos de siempre.
    private var showsSegments: Bool {
        onNewPerson != nil || groups.contains(where: \.isPerson)
    }

    private var shown: [SplitGroup] {
        let effective = showsSegments ? segment : .grupo
        let ordered = AccesoCompartidoLogic.destinos(destinos, en: effective, ultimaActividad: lastActivity)
        let byID = Dictionary(groups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ordered.compactMap { byID[$0.id] }
    }

    private var columns: [GridItem] {
        let count = AccesoCompartidoLogic.columnas(
            ancho: gridWidth, anchoBolita: bubbleWidth, separacion: DS.Spacing.md,
            esAccesibilidad: dynamicTypeSize.isAccessibilitySize)
        return Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.md, alignment: .top), count: count)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.xl) {
            if showsSegments {
                segmentPicker
            }
            topAction
            if shown.isEmpty {
                emptyLine
            } else {
                bubbles
            }
            if onClear != nil, selectedGroupID != nil {
                clearButton
            }
        }
        .onAppear(perform: pickInitialSegment)
        .task(id: groups.map(\.id)) { loadLastActivity() }
    }

    // MARK: - Grupo | Persona

    private var segmentPicker: some View {
        Picker(L10n.AccesoCompartido.segmentos, selection: $segment) {
            Text(L10n.AccesoCompartido.grupo).tag(AccesoCompartidoLogic.Segmento.grupo)
            Text(L10n.AccesoCompartido.persona).tag(AccesoCompartidoLogic.Segmento.persona)
        }
        .pickerStyle(.segmented)
        .accessibilityLabel(L10n.AccesoCompartido.segmentos)
        .accessibilityIdentifier("acceso_compartido_segmentos")
        .overlay { segmentTapTargets }
        .onChange(of: segment) { _, new in segmentChanged(new) }
    }

    /// Ids estables por lado para XCUITest (un `Picker` segmentado no pasa el id a sus segmentos): dos zonas
    /// transparentes encima, solo bajo `-uitest`. Fuera de las pruebas no existen y VoiceOver lee el selector del sistema.
    @ViewBuilder
    private var segmentTapTargets: some View {
        if UITestHooks.isActive {
            HStack(spacing: 0) {
                ForEach(AccesoCompartidoLogic.Segmento.allCases, id: \.self) { item in
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { segment = item }
                        .accessibilityElement()
                        .accessibilityLabel(
                            item == .grupo ? L10n.AccesoCompartido.grupo : L10n.AccesoCompartido.persona)
                        .accessibilityAddTraits(segment == item ? [.isButton, .isSelected] : .isButton)
                        .accessibilityIdentifier("acceso_compartido_segmento_\(item.rawValue)")
                }
            }
        }
    }

    // MARK: - La acción de arriba

    @ViewBuilder
    private var topAction: some View {
        if showsSegments && segment == .persona {
            if onNewPerson != nil {
                CompartidoNewPersonBox(
                    isWriting: $isWritingName, name: $newName, focused: $nameFocused, onAdd: addPerson)
            }
        } else if let onCreateGroup {
            SectionBox(title: "") {
                Button {
                    DS.Haptic.selection()
                    onCreateGroup()
                } label: {
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: "plus.circle.fill")
                            .font(DS.Typography.headline)
                            .foregroundStyle(.thAccentText)
                            .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)
                        Text(L10n.AccesoCompartido.crearGrupo)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thAccentText)
                        Spacer()
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.md)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(L10n.AccesoCompartido.crearGrupoHint)
                .accessibilityIdentifier("acceso_compartido_crear_grupo")
            }
        }
    }

    private var emptyLine: some View {
        Text(showsSegments && segment == .persona ? L10n.AccesoCompartido.vacioPersona : L10n.AccesoCompartido.vacioGrupo)
            .font(DS.Typography.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DS.Spacing.lg)
            .accessibilityIdentifier("acceso_compartido_vacio")
    }

    // MARK: - Bolitas

    private var bubbles: some View {
        LazyVGrid(columns: columns, alignment: .center, spacing: DS.Spacing.lg) {
            ForEach(shown, id: \.id) { group in
                CompartidoBolita(group: group, isSelected: group.id == selectedGroupID) {
                    remember(segment: AccesoCompartidoLogic.segmento(esPersona: group.isPerson))
                    onSelect(group)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
    }

    private var clearButton: some View {
        Button {
            DS.Haptic.selection()
            onClear?()
        } label: {
            Label(L10n.AccesoCompartido.quitar, systemImage: "xmark.circle")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .padding(.vertical, DS.Spacing.sm)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("draft_editor_group_none")
    }

    // MARK: - Acciones

    private func pickInitialSegment() {
        guard !didPickInitialSegment else { return }
        didPickInitialSegment = true
        let chosen = selectedGroupID.flatMap { id in groups.first { $0.id == id } }
        segment = AccesoCompartidoLogic.segmentoInicial(
            elegidoEsPersona: chosen?.isPerson,
            ultimoUsado: UITestHooks.isActive ? Self.ultimoEnPruebas : AccesoCompartidoUltimoSegmento.leer(),
            grupoTieneAlgo: onCreateGroup != nil || groups.contains { !$0.isPerson },
            personaTieneAlgo: onNewPerson != nil || groups.contains(where: \.isPerson))
    }

    private func segmentChanged(_ new: AccesoCompartidoLogic.Segmento) {
        DS.Haptic.selection()
        remember(segment: new)
        if new == .grupo { nameFocused = false }
    }

    private func remember(segment: AccesoCompartidoLogic.Segmento) {
        if UITestHooks.isActive {
            Self.ultimoEnPruebas = segment
        } else {
            AccesoCompartidoUltimoSegmento.guardar(segment)
        }
    }

    /// «Añadir»: si ya tienes a alguien con ese nombre, se elige esa persona; si no, quien presenta la hoja la crea.
    private func addPerson() {
        guard let name = CompartidoPersonaAltaLogic.cleanName(newName), let onNewPerson else { return }
        let known = groups.map { (id: $0.id, name: $0.name, isPerson: $0.isPerson) }
        if let existing = CompartidoPersonaAltaLogic.existingPerson(named: name, among: known),
           let person = groups.first(where: { $0.id == existing }) {
            remember(segment: .persona)
            onSelect(person)
            return
        }
        DS.Haptic.selection()
        remember(segment: .persona)
        onNewPerson(name)
    }

    /// El gasto más reciente de cada grupo o persona (D3). Uno por grupo, del más nuevo hacia atrás: los grupos son pocos
    /// y así no se lee el historial entero. Si falla, el orden cae a la fecha de creación.
    private func loadLastActivity() {
        var result: [UUID: Date] = [:]
        for group in groups where !group.isDeleted && group.modelContext != nil {
            let zone = group.cloudKitZoneID
            var descriptor = FetchDescriptor<SplitExpense>(
                predicate: #Predicate { $0.groupZoneID == zone },
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
            descriptor.fetchLimit = 1
            do {
                if let latest = try modelContext.fetch(descriptor).first {
                    result[group.id] = latest.createdAt
                }
            } catch {
                #if DEBUG
                print("CompartidoHojaContenido: Error: reading the last expense of a group: \(error)")
                #endif
            }
        }
        lastActivity = result
    }
}

/// Una bolita: el avatar redondo con su marca si está elegido, y el nombre debajo.
private struct CompartidoBolita: View {
    let group: SplitGroup
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .title) private var avatarSize: CGFloat = 56

    var body: some View {
        Button(action: action) {
            VStack(spacing: DS.Spacing.sm) {
                CompartidoAvatar(eleccion: CompartidoEleccion(group), size: avatarSize)
                    .padding(3)
                    .overlay(Circle().stroke(isSelected ? theme.accent : .clear, lineWidth: 2.5))
                    .overlay(alignment: .bottomTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(DS.Typography.headline)
                                .foregroundStyle(theme.onAccent, theme.accent)
                                .background(Circle().fill(theme.background).padding(2))
                                .accessibilityHidden(true)
                        }
                    }
                Text(group.name)
                    .font(DS.Typography.caption)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.thAccentText) : AnyShapeStyle(.primary))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(group.name)
        .accessibilityValue(isSelected ? L10n.AccesoCompartido.elegido : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("group_picker_row_\(group.id.uuidString)")
    }
}
