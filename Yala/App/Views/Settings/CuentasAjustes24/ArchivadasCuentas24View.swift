//
//  ArchivadasCuentas24View.swift
//  Yala
//
//  Ajustes › Cuentas › Archivadas (cuentas 2.4, punto 5; diseño del 3-oct). Desarchivar varias a la vez como en la
//  Bandeja: «Seleccionar», marcar, «Desarchivar» abajo y un aviso con «Deshacer» que las vuelve a archivar. Con el plan
//  gratis, si desarchivar pasa de las cuentas activas que permite, se dice ANTES y se ofrece Pro: no se desarchiva
//  ninguna a medias. Tocar una (sin seleccionar) abre su formulario: la hoja de la cuenta no abre una archivada.
//

import SwiftData
import SwiftUI

struct ArchivadasCuentas24View: View {
    let archivadas: [Account]
    let saldos: [PersistentIdentifier: Double]
    /// Las cuentas activas que ya cuentan para el límite del plan gratis (`orderedActiveAccounts`).
    let activas: Int
    /// Tocar una fila fuera de la selección: su formulario.
    let onAbrir: (Account) -> Void
    /// Tras desarchivar o deshacer: la lista recarga.
    let onCambio: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var seleccionando = false
    @State private var seleccion: Set<PersistentIdentifier> = []
    @State private var mostrarAvisoLimite = false
    @State private var limiteDelAviso = 4
    @State private var mostrarPro = false
    /// Lo último desarchivado, para «Deshacer». `nil`: no hay aviso.
    @State private var devueltas: [Account]?
    @State private var cierreDelAviso: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if archivadas.isEmpty {
                    YalaEmptyState(icon: "archivebox", title: L10n.Cuentas24.archivadasVacio)
                        .padding(.top, DS.Spacing.sheetTop)
                } else {
                    if seleccionando {
                        HStack {
                            Spacer()
                            Button(L10n.Cuentas24.seleccionarTodo) {
                                seleccion = Set(archivadas.map(\.persistentModelID))
                            }
                            .font(DS.Typography.subheadlineEmphasized)
                            .accessibilityIdentifier("archived_select_all")
                        }
                    }
                    VStack(spacing: DS.Spacing.none) {
                        ForEach(Array(archivadas.enumerated()), id: \.element.id) { index, account in
                            fila(account)
                            if index < archivadas.count - 1 { SubsectionDivider() }
                        }
                    }
                    .solidCard()

                    Text(L10n.Cuentas24.archivadasPie)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, DS.Spacing.xs)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.xl)
        }
        .navigationTitle(L10n.Cuentas24.archivadas)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !archivadas.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(seleccionando ? L10n.Common.cancel : L10n.Cuentas24.seleccionar) {
                        seleccionando.toggle()
                        seleccion = []
                    }
                    .accessibilityIdentifier("archived_select_toggle")
                }
            }
        }
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
            barraInferior
        }
        .alert(
            L10n.Cuentas24.limiteTitulo(limiteDelAviso),
            isPresented: $mostrarAvisoLimite,
            actions: {
                Button(L10n.Cuentas24.verPro) { mostrarPro = true }
                Button(L10n.Cuentas24.ahoraNo, role: .cancel) {}
            },
            message: { Text(L10n.Cuentas24.limiteMensaje(seleccion.count)) }
        )
        .proUpgradeSheet(isPresented: $mostrarPro, feature: .accounts, context: .limitReached) {
            desarchivarSeleccion()
        }
        .onDisappear { cierreDelAviso?.cancel() }
    }

    @ViewBuilder
    private var barraInferior: some View {
        if seleccionando {
            HStack {
                Text(L10n.Cuentas24.seleccionadas(seleccion.count))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("archived_selected_count")
                Spacer()
                Button(L10n.Cuentas24.desarchivar, action: pedirDesarchivar)
                    .font(DS.Typography.subheadlineEmphasized)
                    .disabled(seleccion.isEmpty)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("archived_unarchive_button")
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal, DS.Spacing.lg)
        } else if let devueltas {
            DraftDiscardUndoToast(
                message: L10n.Cuentas24.devueltas(devueltas.count),
                systemImage: "tray.and.arrow.up",
                undoTitle: L10n.Cuentas24.deshacer,
                noticeIdentifier: "archived_unarchive_notice",
                undoIdentifier: "archived_unarchive_undo",
                onUndo: deshacer
            )
        }
    }

    private func fila(_ account: Account) -> some View {
        let id = account.persistentModelID
        let marcada = seleccion.contains(id)
        return Button {
            if seleccionando {
                DS.Haptic.selection()
                if marcada { seleccion.remove(id) } else { seleccion.insert(id) }
            } else {
                onAbrir(account)
            }
        } label: {
            HStack(spacing: DS.Spacing.md) {
                if seleccionando {
                    Image(systemName: marcada ? "checkmark.circle.fill" : "circle")
                        .font(DS.Typography.title3)
                        .foregroundStyle(marcada ? Color.electricIndigo : Color.secondary)
                        .accessibilityHidden(true)
                }
                CuentaFila24(account: account, saldo: saldos[id] ?? 0, muestraChevron: !seleccionando)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(seleccionando && marcada ? .isSelected : [])
        .accessibilityIdentifier("archived_row_\(account.name)")
    }

    // MARK: - Acciones

    private func pedirDesarchivar() {
        let decision = CuentasAjustes24Logica.desarchivar(
            seleccionadas: seleccion.count,
            activas: activas,
            limite: ProFeature.accounts.freeLimit,
            esPro: FeatureGateService.shared.isProUser
        )
        switch decision {
        case .cabe:
            desarchivarSeleccion()
        case .pasaDelLimite(let limite):
            DS.Haptic.error()
            limiteDelAviso = limite
            mostrarAvisoLimite = true
        }
    }

    /// Devuelve a Activas lo seleccionado, en un solo guardado, y deja el aviso con «Deshacer».
    private func desarchivarSeleccion() {
        let elegidas = archivadas.filter { seleccion.contains($0.persistentModelID) }
        guard !elegidas.isEmpty else { return }
        for account in elegidas { account.isArchived = false }
        guard guardar() else {
            for account in elegidas { account.isArchived = true }
            return
        }
        DS.Haptic.success()
        dsWithAnimation(reduceMotion, DS.Animation.appear) {
            seleccionando = false
            seleccion = []
            devueltas = elegidas
        }
        onCambio()
        programarCierreDelAviso()
    }

    private func deshacer() {
        guard let devueltas else { return }
        let vivas = devueltas.filter { !$0.isDeleted && $0.modelContext != nil }
        for account in vivas { account.isArchived = true }
        if guardar() { DS.Haptic.success() }
        cierreDelAviso?.cancel()
        dsWithAnimation(reduceMotion, DS.Animation.appear) { self.devueltas = nil }
        onCambio()
    }

    private func programarCierreDelAviso() {
        cierreDelAviso?.cancel()
        cierreDelAviso = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(6))
            } catch {
                return
            }
            dsWithAnimation(reduceMotion, DS.Animation.appear) { devueltas = nil }
        }
    }

    private func guardar() -> Bool {
        do {
            try modelContext.save()
            return true
        } catch {
            #if DEBUG
            print("ArchivadasCuentas24View: Error: \(error)")
            #endif
            return false
        }
    }
}
