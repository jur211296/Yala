//
//  CategoryReorderList.swift
//  Yala
//
//  El modo «Editar» de Categorías y de sus subcategorías: «−» para eliminar y arrastrar para ordenar (YAL-848).
//

import SwiftUI

/// Una lista del tamaño de su contenido, para ir dentro del `ScrollView` de la pantalla. Molde de las etiquetas activas en
/// `TagsSettingsListView`.
struct CategoryReorderList<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let deleteLabel: String
    let deleteIdentifier: (Item) -> String
    /// Las de sistema no se eliminan: sin «−», pero con su hueco, para que las filas sigan alineadas.
    let canDelete: (Item) -> Bool
    let onDelete: (Item) -> Void
    let onMove: (IndexSet, Int) -> Void
    @ViewBuilder let row: (Item) -> Row

    /// El círculo de la fila y su aire arriba y abajo.
    private static var rowHeight: CGFloat { 36 + DS.Spacing.sm * 2 }

    var body: some View {
        List {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: DS.Spacing.sm) {
                    Button {
                        onDelete(item)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(DS.Typography.title)
                            .foregroundStyle(DS.Semantic.errorForeground)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(deleteLabel)
                    .accessibilityIdentifier(deleteIdentifier(item))
                    .opacity(canDelete(item) ? 1 : 0)
                    .disabled(!canDelete(item))
                    .accessibilityHidden(!canDelete(item))

                    row(item)
                }
                .listRowInsets(EdgeInsets(
                    top: DS.Spacing.sm, leading: DS.Spacing.lg, bottom: DS.Spacing.sm, trailing: DS.Spacing.lg))
                .listRowBackground(Color.clear)
                .listRowSeparator(index == 0 ? .hidden : .visible, edges: .top)
                .listRowSeparator(index == items.count - 1 ? .hidden : .visible, edges: .bottom)
            }
            // Una vibración de selección al soltar en su sitio (card C4; mapa de `DS.Haptic`).
            .onMove { source, destination in
                DS.Haptic.selection()
                onMove(source, destination)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .contentSizedListHeight(estimated: CGFloat(items.count) * Self.rowHeight)
        .environment(\.editMode, .constant(.active))
    }
}
