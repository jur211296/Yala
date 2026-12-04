//
//  NuevoRegistroACompartido.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): el botón «Compartido» de Nuevo registro. Elegido el grupo o la persona,
//  el registro que se estaba escribiendo pasa al formulario de gasto compartido con lo ya escrito (monto, moneda,
//  descripción, fecha, cuenta y categoría), con el mismo prellenado que al convertir un borrador de la Bandeja
//  (`DraftToGroupExpenseTemplateLogic`). No se guarda ningún registro personal antes: el gasto compartido nace del
//  formulario, y con la cuenta elegida el puente crea tu registro como siempre. Si se cancela, Nuevo registro sigue igual.
//

import SwiftData
import SwiftUI

/// Lo escrito en Nuevo registro al elegir el grupo, ya leído del formulario.
struct NuevoRegistroACompartidoRequest: Identifiable {
    let id = UUID()
    let group: SplitGroup
    let amount: Double
    let currencyCode: String
    let note: String
    let date: Date
    let account: Account?
    let subcategory: Subcategory?
}

enum NuevoRegistroACompartido {

    struct FormContext: Identifiable {
        let id = UUID()
        let group: SplitGroup
        let members: [SplitMember]
        let lookup: [String: String]
        let template: GroupExpensePrefillTemplate
    }

    /// Miembros, nombres y plantilla. `nil` si el grupo ya no se puede leer o no tiene miembros activos.
    @MainActor
    static func context(_ request: NuevoRegistroACompartidoRequest, modelContext: ModelContext) -> FormContext? {
        let group = request.group
        guard !group.isDeleted, group.modelContext != nil else { return nil }
        let members: [SplitMember]
        do {
            members = try GroupService.shared.fetchMembers(for: group, context: modelContext)
        } catch {
            #if DEBUG
            print("NuevoRegistroACompartido: Error: fetching members: \(error)")
            #endif
            return nil
        }
        let active = members.filter(\.isActive)
        guard !active.isEmpty else { return nil }
        let lookup = Dictionary(
            members.map { ($0.id.uuidString, $0.resolvedDisplayName) }, uniquingKeysWith: { first, _ in first })
        let template = DraftToGroupExpenseTemplateLogic.buildTemplate(
            amount: request.amount,
            cachedCurrencyCode: request.currencyCode,
            note: request.note.trimmingCharacters(in: .whitespacesAndNewlines),
            activeMemberIDs: active.map(\.id),
            groupCurrencyCode: group.currencyCode,
            accountPrefill: request.account,
            date: request.date,
            subcategory: request.subcategory
        )
        return FormContext(group: group, members: members, lookup: lookup, template: template)
    }
}

/// El formulario compartido colgado de Nuevo registro. `onFinished` recibe el grupo si el gasto se guardó, o `nil`.
struct NuevoRegistroACompartidoFlow: ViewModifier {
    @Binding var request: NuevoRegistroACompartidoRequest?
    let onFinished: (SplitGroup?) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var form: NuevoRegistroACompartido.FormContext?
    @State private var savedIn: SplitGroup?

    func body(content: Content) -> some View {
        content
            .onChange(of: request?.id) { _, id in if id != nil { start() } }
            .sheet(item: $form, onDismiss: finish) { ctx in formSheet(ctx) }
    }

    private func start() {
        guard let pending = request else { return }
        request = nil
        form = NuevoRegistroACompartido.context(pending, modelContext: modelContext)
    }

    private func formSheet(_ ctx: NuevoRegistroACompartido.FormContext) -> some View {
        GroupExpenseFormView(
            group: ctx.group,
            members: ctx.members,
            memberNameLookup: ctx.lookup,
            groupChip: .readOnly,
            initialTemplate: ctx.template,
            onSave: {},
            onExpenseCreated: { _ in savedIn = ctx.group },
            presentsSuccessScreen: false
        )
    }

    private func finish() {
        let group = savedIn
        savedIn = nil
        onFinished(group)
    }
}

extension View {
    /// El paso de Nuevo registro al gasto compartido.
    func nuevoRegistroACompartidoFlow(
        _ request: Binding<NuevoRegistroACompartidoRequest?>, onFinished: @escaping (SplitGroup?) -> Void
    ) -> some View {
        modifier(NuevoRegistroACompartidoFlow(request: request, onFinished: onFinished))
    }
}
