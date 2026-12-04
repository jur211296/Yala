//
//  CompartidoHojaPresentacion.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): la hoja del botón «Compartido», colgada igual en Bandeja, Esto leí,
//  Nuevo registro y Editar gasto. Lo que se pide en la hoja corre cuando la hoja YA se cerró (`onDismiss`): el
//  formulario compartido, crear el grupo o la persona nueva abren otra presentación, y dos seguidas del mismo ancla sin
//  esperar a que la primera se cierre se pierden (`swiftui-ds.md`). Una persona nueva se da de alta aquí y se entrega como
//  si se hubiera elegido.
//

import SwiftData
import SwiftUI

struct CompartidoHojaPresentacion: ViewModifier {
    @Binding var isPresented: Bool
    let groups: [SplitGroup]
    let selectedGroupID: UUID?
    /// «Crear grupo»: sin él, la hoja no lo ofrece.
    var onCreateGroup: (() -> Void)?
    /// «No compartir» (la Bandeja, con un grupo ya elegido).
    var onClear: (() -> Void)?
    /// Lo elegido, o la persona recién creada, ya con la hoja cerrada.
    let onPick: (SplitGroup) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @State private var pendingPick: SplitGroup?
    @State private var pendingName: String?
    @State private var wantsNewGroup = false
    @State private var personError: String?
    @State private var showsPersonError = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: dismissed) { sheet }
            .alert(L10n.Common.error, isPresented: $showsPersonError) {
                Button(L10n.Common.ok) { personError = nil }
            } message: {
                Text(personError ?? "")
            }
    }

    private var sheet: some View {
        GroupPickerSheet(
            groups: groups,
            selectedGroupID: selectedGroupID,
            memberCount: { _ in 0 },
            onNewPerson: { name in
                pendingName = name
                isPresented = false
            },
            onCreateGroup: onCreateGroup.map { _ in { wantsNewGroup = true; isPresented = false } },
            onClear: onClear.map { clear in { clear(); isPresented = false } },
            opensAtMediumHeight: true
        ) { picked in
            pendingPick = picked
            isPresented = false
        }
    }

    private func dismissed() {
        if wantsNewGroup {
            wantsNewGroup = false
            onCreateGroup?()
        } else if let name = pendingName {
            pendingName = nil
            Task { await createPerson(name) }
        } else if let picked = pendingPick {
            pendingPick = nil
            onPick(picked)
        }
    }

    private func createPerson(_ name: String) async {
        switch await CompartidoPersonaNueva.crear(
            nombre: name, moneda: appPreferences.defaultCurrencyCode.rawValue, contexto: modelContext) {
        case .creada(let person):
            onPick(person)
        case .error(let message):
            personError = message
            showsPersonError = true
        }
    }
}

extension View {
    /// La hoja del botón «Compartido».
    func compartidoHoja(
        isPresented: Binding<Bool>,
        groups: [SplitGroup],
        selectedGroupID: UUID? = nil,
        onCreateGroup: (() -> Void)? = nil,
        onClear: (() -> Void)? = nil,
        onPick: @escaping (SplitGroup) -> Void
    ) -> some View {
        modifier(CompartidoHojaPresentacion(
            isPresented: isPresented, groups: groups, selectedGroupID: selectedGroupID,
            onCreateGroup: onCreateGroup, onClear: onClear, onPick: onPick))
    }
}
