//
//  GroupPickerSheet.swift
//  Yala
//
//  Selector de grupo — al crear un gasto desde el FAB del tab Grupos hay que
//  elegir a qué grupo va. Espeja la estructura de `AccountSelectorSheet`.
//  Recibe los grupos ya cargados (no necesita ModelContext).
//
//  Compartido (lote 3, 26-nov-2026): con `onNewPerson` es «¿Con quién?». Las personas (`SplitGroup.isPerson`, un grupo de
//  dos por dentro) salen con su inicial y «Persona», y arriba «Escribir un nombre» da de alta a alguien nuevo. Es la
//  MISMA hoja para Nuevo gasto, Voz, Foto e Yala IA: Jürgen pidió que Personas use las pantallas de Grupos, sin otras.
//
//  Compartido estándar (29-nov-2026): por dentro es la hoja «Grupo | Persona» con bolitas (`CompartidoHojaContenido`), la
//  misma desde todos los accesos. Las bolitas conservan el id de las filas de antes (`group_picker_row_<id>`).
//

import SwiftUI

struct GroupPickerSheet: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.usesLargeSheets) private var usesLargeSheets

    let groups: [SplitGroup]
    /// El grupo ya elegido, con su marca. `nil` = ninguno marcado: al convertir un borrador de la Bandeja nadie ha elegido
    /// todavía, y marcar el primero parecía una decisión ya tomada (UX 2.2 · L13-11).
    let selectedGroupID: UUID?
    let memberCount: (SplitGroup) -> Int
    /// `true` = abre a media altura (`[.medium, .large]`) con el fondo de «Configurar panel»: glass del sistema a media
    /// altura, `.subtle` al estirarla. `false` = sin detents propios y `.subtle`, como la presenta Pagos planificados.
    /// Compartido: «Escribir un nombre». Con él la hoja se titula «¿Con quién?» y ofrece dar de alta a una persona; quien
    /// presenta la hoja la cierra y la crea (pide la cuenta si hace falta). `nil` = el selector de grupo de siempre.
    var onNewPerson: ((String) -> Void)? = nil
    /// Compartido estándar (29-nov-2026): «Crear grupo» arriba en Grupo. Quien presenta la hoja la cierra y lleva a crear el
    /// grupo en Compartido. `nil` = sin esa acción.
    var onCreateGroup: (() -> Void)? = nil
    /// «No compartir», con algo ya elegido (la Bandeja). `nil` = sin esa acción.
    var onClear: (() -> Void)? = nil
    var opensAtMediumHeight = false
    let onSelect: (SplitGroup) -> Void

    @State private var selectedDetent: PresentationDetent = .medium

    private var background: YalaBackgroundVariant {
        guard opensAtMediumHeight else { return .subtle }
        return selectedDetent == .large || usesLargeSheets ? .subtle : .transparent
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                CompartidoHojaContenido(
                    groups: groups,
                    selectedGroupID: selectedGroupID,
                    onSelect: onSelect,
                    onNewPerson: onNewPerson,
                    onCreateGroup: onCreateGroup,
                    onClear: onClear
                )
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxl)
            }
            .yalaScreenBackground(background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
        }
        .modifier(GroupPickerDetents(isPartial: opensAtMediumHeight, selection: $selectedDetent))
        .dismissKeyboardOnTap()
    }

    /// Con personas o con «Escribir un nombre», «¿Con quién lo compartes?»; el selector de grupo de siempre si no.
    private var title: String {
        onNewPerson != nil || groups.contains(where: \.isPerson) ? L10n.AccesoCompartido.hojaTitulo : L10n.Groups.selectGroup
    }
}

/// Los detents de la hoja cuando abre a media altura; sin ellos, decide quien la presenta.
private struct GroupPickerDetents: ViewModifier {
    let isPartial: Bool
    @Binding var selection: PresentationDetent

    @ViewBuilder
    func body(content: Content) -> some View {
        if isPartial {
            content.yalaSheetDetents([.medium, .large], selection: $selection)
        } else {
            content
        }
    }
}
