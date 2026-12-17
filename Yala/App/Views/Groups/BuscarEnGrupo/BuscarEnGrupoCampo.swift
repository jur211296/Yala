//
//  BuscarEnGrupoCampo.swift
//  Yala
//
//  Buscar dentro de un grupo (lote P09, card YAL-13). El molde es el de «Buscar en Registros» (decisión 14 de 2.3): un
//  campo dentro del scroll, arriba de la lista, que asoma al tirar hacia abajo y está siempre a la vista con VoiceOver o
//  con texto. No es `.searchable`: el cajón de la barra hace saltar el contenido en las páginas montadas (`swiftui-ds.md`).
//
//  Va dentro del contenido que se desplaza, así que su superficie es sólida (`contentControlFill`), no vidrio.
//

import SwiftUI

/// El campo. Lo pinta `GroupRecordsView` como primer elemento del scroll cuando debe verse.
struct BuscarEnGrupoCampo: View {
    @Binding var texto: String
    var onBorrar: () -> Void

    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(
                L10n.BuscarEnGrupo.placeholder,
                text: $texto,
                prompt: Text(L10n.BuscarEnGrupo.placeholder)
            )
            .font(DS.Typography.body)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .accessibilityIdentifier("group_search_field")
            Button(action: onBorrar) {
                Image(systemName: "xmark.circle.fill")
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: DS.Button.actionSize, minHeight: DS.Button.actionSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.BuscarEnGrupo.borrar)
            .accessibilityIdentifier("group_search_clear")
        }
        .padding(.leading, DS.Spacing.md)
        .frame(minHeight: DS.Button.actionSize)
        .contentControlFill(Capsule())
    }
}

/// Lo que se ve en lugar de los gastos cuando la búsqueda no encuentra nada. Distinto de «Sin gastos».
struct BuscarEnGrupoSinResultados: View {
    let texto: String

    var body: some View {
        YalaEmptyState(
            icon: "magnifyingglass",
            title: L10n.BuscarEnGrupo.sinResultadosTitulo,
            message: L10n.BuscarEnGrupo.sinResultadosMensaje(texto)
        )
        .padding(.top, DS.Spacing.xl)
        .accessibilityIdentifier("group_search_no_results")
    }
}

extension View {
    /// En el `ScrollView` de los gastos: al tirar de la lista hacia abajo estando arriba, asoma el campo.
    func asomaBuscarEnGrupoAlTirar(activo: Bool, asomado: Binding<Bool>) -> some View {
        onScrollGeometryChange(for: Bool.self) { geometry in
            BuscarEnGrupoLogic.asoma(sobretiro: -(geometry.contentOffset.y + geometry.contentInsets.top))
        } action: { _, tirado in
            guard activo, tirado, !asomado.wrappedValue else { return }
            asomado.wrappedValue = true
        }
    }
}
