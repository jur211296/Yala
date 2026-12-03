//
//  MemberPickerView.swift
//  Yala
//
//  Selector de un miembro (single select). El título lo pone quien lo abre: hoy solo lo usa
//  Saldos iniciales, y con el «Pagado por» fijo de antes sus dos selectores decían algo falso.
//

import SwiftUI

struct MemberPickerView: View {

    @Environment(\.dismiss) private var dismiss

    /// Qué se elige (p. ej. «Quién debe»). Sin valor por defecto a propósito.
    let title: String
    let members: [SplitMember]
    let groupColorHex: String

    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 36 // A11Y-DT: @ScaledMetric

    @Binding var selectedMemberID: String

    /// Abre a media altura con el fondo de «Configurar panel»: glass del sistema; `.subtle` al estirarla.
    @State private var selectedDetent: PresentationDetent = .medium

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.none) {
                    ForEach(members, id: \.id) { member in
                        let id = member.id.uuidString

                        singleRow(member: member, id: id)

                        if member.id != members.last?.id {
                            Divider()
                                .padding(.leading, DS.FormRow.paddingH)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                        .fill(.thCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                        .stroke(.thCardBorder, lineWidth: 1)
                )
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
            }
            .yalaScreenBackground(selectedDetent == .large ? .subtle : .transparent)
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
        .presentationDetents([.medium, .large], selection: $selectedDetent)
    }

    // MARK: - Row

    private func singleRow(member: SplitMember, id: String) -> some View {
        Button {
            selectedMemberID = id
            dismiss()
        } label: {
            HStack(spacing: DS.Spacing.md) {
                memberAvatar(member)
                memberName(member)
                Spacer()
                if selectedMemberID == id {
                    Image(systemName: "checkmark")
                        .font(DS.Typography.body)
                        .foregroundStyle(.thAccentText)
                }
            }
            .padding(.horizontal, DS.FormRow.paddingH)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Components

    private func memberAvatar(_ member: SplitMember) -> some View {
        ZStack {
            Circle()
                .fill(Color(hex: groupColorHex).opacity(0.2))
                .frame(width: avatarSize, height: avatarSize)

            Text(String(member.resolvedDisplayName.prefix(1)).uppercased())
                .font(DS.Typography.label)
                .foregroundStyle(Color(hex: groupColorHex))
        }
    }

    /// Mis filas, por fila: el flag o la identidad resuelta (`resolveAllCurrentUserMembers`). El pull no enciende el flag
    /// del recién llegado por enlace hasta reabrir la app, y su nombre salía sin «(tú)» (card del lote L08, 2.3.1).
    private var selfMemberIDs: Set<String> {
        Set(GroupExpenseService.resolveAllCurrentUserMembers(from: members).map(\.id.uuidString))
    }

    private func memberName(_ member: SplitMember) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Text(member.resolvedDisplayName)
                .font(DS.Typography.body)
                .foregroundStyle(member.isActive ? .primary : .secondary)

            if selfMemberIDs.contains(member.id.uuidString) {
                Text(L10n.Groups.Member.you)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }

            if !member.isActive {
                Text(member.memberStatus == .left ? L10n.Groups.Member.left : L10n.Groups.Member.removed)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
