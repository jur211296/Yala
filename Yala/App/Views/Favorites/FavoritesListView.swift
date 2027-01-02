//
//  FavoritesListView.swift
//  Yala
//
//  List view for favorite payment templates.
//  Accessed from ProfileView (manage mode) or NewTransactionView star button (select mode).
//

import SwiftData
import SwiftUI

// MARK: - List Mode

enum FavoritesListMode {
    /// Manage favorites: add, edit, delete, reorder (from ProfileView - pushed)
    case manage
    /// Select a favorite to pre-fill a transaction (from NewTransactionView - sheet)
    case select
}

// MARK: - Favorites List View

struct FavoritesListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.editMode) private var editMode

    @State private var viewModel = FavoritesListViewModel()
    /// Lo respondido en el asistente de «Nuevo favorito». Vive aquí, en quien presenta la hoja, y se olvida al cerrarla:
    /// el contenido de una hoja puede rehacerse sin cerrarla (`swiftui-ds.md`).
    @State private var newFavoriteWizard = AsistenteFavoritoEstado()

    /// Se está guardando un favorito deslizado: un segundo toque no lo duplica.
    @State private var isRecording = false
    /// La pista de deslizar se enseña en una sola visita a la lista.
    @AppStorage(FavoriteSwipeHint.seenKey) private var swipeHintSeen = false
    @State private var showsSwipeHint = false
    @Environment(AppPreferences.self) private var appPreferences

    let mode: FavoritesListMode
    var onSelect: ((FavoritePayment) -> Void)?

    init(mode: FavoritesListMode = .manage, onSelect: ((FavoritePayment) -> Void)? = nil) {
        self.mode = mode
        self.onSelect = onSelect
    }

    var body: some View {
        // For manage mode (pushed from ProfileView), don't wrap in NavigationStack
        // For select mode (presented as sheet), wrap in NavigationStack
        if mode == .select {
            NavigationStack {
                content
            }
        } else {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        Group {
            if viewModel.isEmpty {
                emptyState
            } else {
                favoritesList
            }
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Favorites.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Leading button only for select mode (sheet)
            if mode == .select {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }

            // Toolbar trailing buttons
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: DS.Spacing.lg) {
                    // Edit/Done button
                    if mode == .manage && !viewModel.isEmpty {
                        if editMode?.wrappedValue.isEditing == true {
                            YalaSaveButton(action: {
                                editMode?.wrappedValue = .inactive
                            })
                        } else {
                            YalaToolbarTextButton(L10n.Action.edit) {
                                editMode?.wrappedValue = .active
                            }
                            .font(DS.Typography.headline)
                            .frame(height: 32)
                        }
                    }

                    // Add button (hide in edit mode)
                    if !(editMode?.wrappedValue.isEditing == true) {
                        YalaToolbarButton(systemName: "plus", label: L10n.Action.add) {
                            viewModel.openEditor(for: nil)
                        }
                        .accessibilityIdentifier("favorites_add_button")
                    }
                }
            }
        }
        .sheet(
            isPresented: $viewModel.showEditor,
            onDismiss: {
                newFavoriteWizard.olvidar()
                viewModel.closeEditor()
            }
        ) {
            // Crear abre el asistente por pasos, con «Usar formulario» arriba (encargo del 17-nov); editar sigue abriendo
            // el formulario.
            if let favorite = viewModel.favoriteToEdit {
                FavoriteEditorView(favorite: favorite)
            } else {
                NuevoFavoritoHoja(estado: newFavoriteWizard, alCerrar: { viewModel.showEditor = false })
            }
        }
        .alert(L10n.UXL7.Favorites.deleteConfirmTitle, isPresented: $viewModel.showDeleteConfirmation) {
            Button(L10n.Action.delete, role: .destructive) { viewModel.confirmPendingDeletion() }
            Button(L10n.Action.cancel, role: .cancel) { viewModel.cancelPendingDeletion() }
        } message: {
            Text(L10n.UXL7.Favorites.deleteConfirmMessage)
        }
        .alert(
            L10n.Common.error,
            isPresented: $viewModel.showSaveError,
            actions: {
                Button(L10n.Common.understood, role: .cancel) {}
            },
            message: {
                Text(L10n.Common.saveError)
            }
        )
        .onAppear {
            viewModel.setContext(modelContext)
            showSwipeHintOnce()
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack {
            Spacer()
            // Con botón para crear el primero (L7-14): antes solo estaba el «+» de arriba.
            YalaEmptyState(
                icon: "star",
                title: L10n.Empty.noFavorites,
                message: L10n.Favorites.createTemplate,
                actionTitle: L10n.UXL7.Favorites.createAction,
                action: { viewModel.openEditor(for: nil) },
                actionAccessibilityIdentifier: "favorites_empty_create"
            )
            Spacer()
        }
    }

    // MARK: - Favorites List (Native List with swipe-to-delete and reorder)

    private var favoritesList: some View {
        List {
            if showsSwipeHint {
                FavoriteSwipeHint()
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }
            ForEach(viewModel.displayedFavorites, id: \.persistentModelID) { favorite in
                let isReady = FavoritoRegistroDirecto.estaListo(favorite)
                FavoriteRowView(favorite: favorite, onRecord: isReady ? { record(favorite) } : nil) {
                    handleFavoriteTap(favorite)
                }
                // A la derecha, para no chocar con borrar. Sin deslizamiento completo: guardar pide un toque a propósito.
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    if isReady {
                        Button { record(favorite) } label: {
                            Label(MontoYFavoritoText.registrar, systemImage: "checkmark.circle")
                        }
                        .tint(Color.incomeFill)
                        .accessibilityIdentifier("favorites_swipe_record")
                    }
                }
                // Con una acción propia, SwiftUI deja de poner la de `onDelete` al deslizar: se declara aquí, y `onDelete`
                // queda para «Editar». Sin `role: .destructive`: la fila se iría antes de contestar la pregunta.
                .swipeActions(edge: .trailing) {
                    Button { requestDeletion(of: favorite) } label: {
                        Label(L10n.Action.delete, systemImage: "trash")
                    }
                    .tint(.red)
                }
                .accessibilityIdentifier("favorites_row_\(favorite.name)")
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }
            // Pregunta antes de borrar, como el editor (decisión 71 de 2.3).
            .onDelete(perform: viewModel.requestDeletion)
            // Una vibración de selección al soltar en su sitio (card C4; mapa de `DS.Haptic`).
            .onMove { source, destination in
                DS.Haptic.selection()
                viewModel.moveFavorites(from: source, to: destination)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .top) {
            if mode == .manage {
                ContextualGuideBanner.favoritesManage()
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
        }
    }

    // MARK: - Actions

    private func requestDeletion(of favorite: FavoritePayment) {
        guard let index = viewModel.displayedFavorites.firstIndex(where: {
            $0.persistentModelID == favorite.persistentModelID
        }) else { return }
        viewModel.requestDeletion(at: IndexSet(integer: index))
    }

    /// «Registrar»: guarda el favorito con fecha de hoy y avisa con «Deshacer».
    private func record(_ favorite: FavoritePayment) {
        guard !isRecording else { return }
        isRecording = true
        let name = favorite.name
        let context = modelContext
        Task {
            defer { isRecording = false }
            guard let saved = await FavoritoRegistroDirecto.registrar(favorite, context: context), let first = saved.first
            else {
                DS.Haptic.error()
                viewModel.showSaveError = true
                return
            }
            DS.Haptic.success()
            let amount = appPreferences.currency(
                abs(first.amount), currencyCode: first.currencyCode, forceFullPrecision: true)
            SavedRecordNotice.showSaved(
                message: MontoYFavoritoText.registrado(name, amount), recordIDs: saved.map(\.persistentModelID),
                context: context, opener: nil)
        }
    }

    private func showSwipeHintOnce() {
        guard !swipeHintSeen, viewModel.displayedFavorites.contains(where: FavoritoRegistroDirecto.estaListo) else { return }
        showsSwipeHint = true
        swipeHintSeen = true
    }

    private func handleFavoriteTap(_ favorite: FavoritePayment) {
        switch mode {
        case .manage:
            viewModel.openEditor(for: favorite)
        case .select:
            onSelect?(favorite)
            dismiss()
        }
    }
}

/// «Desliza un favorito hacia la derecha para registrarlo», sobre la primera fila.
private struct FavoriteSwipeHint: View {
    static let seenKey = "favorites.swipeHintSeen"

    var body: some View {
        Label(MontoYFavoritoText.pista, systemImage: "hand.draw")
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("favorites_swipe_hint")
    }
}

#Preview {
    FavoritesListView(mode: .manage)
}
