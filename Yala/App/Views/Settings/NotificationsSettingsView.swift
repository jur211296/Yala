//
//  NotificationsSettingsView.swift
//  Yala
//
//  Perfil › Notificaciones (2.4, propuesta B1): un interruptor general, la lista corta de lo que SUENA, las horas de
//  silencio y, aparte, lo que llega a la Bandeja sin sonar (informes, «Hora de comer» y los recordatorios propios).
//

import SwiftData
import SwiftUI

struct NotificationsSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var appPreferences

    @State private var viewModel = NotificationsSettingsViewModel()

    private var isGroupsOnlyShell: Bool { SessionState.shared.isGroupsFocusedShell }

    /// El maestro de avisos de Grupos (`NotificationItem` de tipo `.groups`).
    ///
    /// **Mismo criterio que el gate del servicio** (`GroupSettlementReminderService` `isGroupsNotificationActive`),
    /// incluido el fail-CERRADO cuando el item no existe: si el servicio no va a avisar, «Deudas que esperan» no debe
    /// dejar encender nada. Se lee de `viewModel.notifications` para reaccionar al interruptor de Grupos en la misma
    /// pantalla.
    private var isGroupsMasterActive: Bool {
        viewModel.item(.groups)?.isActive ?? false
    }

    /// Lo que va en «En la Bandeja, sin sonar». En solo-grupos no hay nada: son avisos personales
    /// (`GroupsOnlyVisibilityPolicy`).
    private var inboxItems: [NotificationItem] {
        let visibleTypes = Set(GroupsOnlyVisibilityPolicy.visibleNotificationTypes(
            NotificationType.allCases, isGroupsOnlyShell: isGroupsOnlyShell))
        return viewModel.enLaBandeja.filter { visibleTypes.contains($0.notificationType) }
    }

    private var isGeneralOff: Bool { !viewModel.avisosGeneral }

    var body: some View {
        YalaSettingsList {
            if viewModel.permissionStatus == .denied {
                iosOffSection
            }
            generalSection
            soundingSection
            loansSection
            quietHoursSection
            if !isGroupsOnlyShell {
                inboxSection
            }
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Notifications.title)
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
            if !isGroupsOnlyShell {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarButton(systemName: "plus", label: L10n.Action.add) {
                        viewModel.isCreatingNew = true
                    }
                    .accessibilityIdentifier("notifications_add")
                }
            }
        }
        .sheet(isPresented: $viewModel.isCreatingNew, onDismiss: { viewModel.closeEditor() }) {
            NotificationEditorSheet(notification: nil) { newNotification in
                if viewModel.insertNotification(newNotification) { DS.Haptic.success() }
                Task {
                    await NotificationService.shared.scheduleNotification(for: newNotification)
                    replanPaymentSummariesIfNeeded(for: newNotification)
                }
            }
        }
        .sheet(item: $viewModel.selectedNotification, onDismiss: { viewModel.closeEditor() }) { notification in
            NotificationEditorSheet(notification: notification) { _ in
                if viewModel.saveContext() { DS.Haptic.success() }
                Task {
                    await NotificationService.shared.scheduleNotification(for: notification)
                    // Cambiar la HORA del item mueve el disparo de las summaries agendadas —
                    // sin re-plan quedarían clavadas a la hora vieja.
                    replanPaymentSummariesIfNeeded(for: notification)
                }
            }
        }
        .alert(
            L10n.Notifications.permissionRequired,
            isPresented: $viewModel.showPermissionAlert
        ) {
            Button(L10n.Notifications.openSettings) {
                openIOSSettings()
            }
            Button(L10n.Action.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Notifications.permissionMessage)
        }
        .onAppear {
            Avisos24Siembra.sembrarSiHaceFalta(context: modelContext)
            viewModel.setContext(modelContext)
        }
        // Se cambiaron en otro teléfono o en la web con esta pantalla abierta: sin releer, el siguiente toque guardaría lo viejo.
        .onReceive(NotificationCenter.default.publisher(for: .ajustesDeAvisosCambiaron)) { _ in viewModel.loadAjustes24() }
        .task {
            // En UI tests no se solicita el permiso de notificaciones del sistema: el prompt nativo no es determinista y
            // bloquearía la automatización (estilo F1c). El estado «iOS los tiene apagados» se finge con su seam.
            guard !UITestHooks.isActive else {
                if Avisos24Siembra.iosApagado { viewModel.permissionStatus = .denied }
                return
            }

            viewModel.permissionStatus = await NotificationService.shared.checkPermissionStatus()

            // Request permission on first visit if not determined
            if viewModel.permissionStatus == .notDetermined {
                let granted = await NotificationService.shared.requestPermission()
                viewModel.permissionStatus = granted ? .authorized : .denied

                // If granted, schedule all active notifications
                if granted {
                    await NotificationService.shared.rescheduleAllNotifications(items: viewModel.notifications)
                }
            } else if viewModel.permissionStatus == .authorized || viewModel.permissionStatus == .provisional {
                // Ensure active notifications are scheduled
                await NotificationService.shared.rescheduleAllNotifications(items: viewModel.notifications)
            }
            // Con `.denied` ya no sale una alerta al entrar: el aviso de arriba lo dice y ofrece «Abrir Ajustes».
        }
    }

    /// Re-plan de las summaries diarias agendadas cuando el item tocado es el de pagos
    /// planificados (toggle u hora). Idempotente; no aplica a los demás tipos.
    private func replanPaymentSummariesIfNeeded(for notification: NotificationItem) {
        guard notification.notificationType == .scheduledPayments else { return }
        ScheduledPaymentNotificationService.shared.requestSummaryReplan()
    }

    private func openIOSSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }

    // MARK: - iOS apagado

    private var iosOffSection: some View {
        YalaSettingsSection {
            Avisos24IOSOffRow(onOpenSettings: openIOSSettings)
        }
    }

    // MARK: - General

    private var generalSection: some View {
        YalaSettingsSection {
            Avisos24ToggleRow(title: Avisos24Text.Ajustes.general, isOn: $viewModel.avisosGeneral)
                .accessibilityIdentifier("avisos24_general")
        } footer: {
            if isGeneralOff {
                Text(Avisos24Text.Ajustes.generalPie)
            }
        }
    }

    // MARK: - Suenan

    private var soundingSection: some View {
        @Bindable var prefs = appPreferences
        return YalaSettingsSection(Avisos24Text.Ajustes.suenan) {
            if !isGroupsOnlyShell {
                Avisos24ToggleRow(title: Avisos24Text.Ajustes.gastosPorRevisar,
                                  detail: Avisos24Text.Ajustes.gastosPorRevisarDetalle,
                                  isOn: $viewModel.gastosPorRevisar, isDisabled: isGeneralOff)
                    .accessibilityIdentifier("avisos24_gastosPorRevisar")
                itemRow(.scheduledPayments, title: Avisos24Text.Ajustes.pagos,
                        detail: Avisos24Text.Ajustes.pagosDetalle, identifier: "avisos24_pagos")
                Avisos24ToggleRow(title: Avisos24Text.Ajustes.tarjeta, isOn: $viewModel.tarjeta, isDisabled: isGeneralOff)
                    .accessibilityIdentifier("avisos24_tarjeta")
            }
            itemRow(.groups, title: Avisos24Text.Ajustes.grupos, detail: Avisos24Text.Ajustes.gruposDetalle,
                    identifier: "avisos24_grupos")
            // Con el maestro de Grupos apagado el servicio no entrega NADA: que no se pueda encender, y que diga por qué
            // (decisión de Jürgen del 2026-09-08).
            Avisos24ToggleRow(title: Avisos24Text.Ajustes.deudas,
                              detail: isGroupsMasterActive ? Avisos24Text.Ajustes.deudasDetalle
                                                           : Avisos24Text.Ajustes.deudasSinGrupos,
                              isOn: $prefs.groupSettlementRemindersEnabled,
                              isDisabled: isGeneralOff || !isGroupsMasterActive)
                .accessibilityIdentifier("avisos24_deudas")
            if !isGroupsOnlyShell {
                Avisos24ToggleRow(title: Avisos24Text.Ajustes.presupuesto,
                                  detail: Avisos24Text.Ajustes.presupuestoDetalle,
                                  isOn: $prefs.budgetAlertsEnabled, isDisabled: isGeneralOff)
                    .accessibilityIdentifier("avisos24_presupuesto")
                Avisos24ToggleRow(title: PresupuestosIAAvisosText.Ajustes.inteligentes,
                                  detail: PresupuestosIAAvisosText.Ajustes.inteligentesDetalle,
                                  isOn: $viewModel.avisosInteligentes,
                                  isDisabled: isGeneralOff || !prefs.budgetAlertsEnabled)
                    .accessibilityIdentifier("presupuestosIA_avisosInteligentes")
                itemRow(.endOfDay, title: Avisos24Text.Ajustes.sinAnotar,
                        detail: viewModel.item(.endOfDay).map { Avisos24Text.Ajustes.sinAnotarDetalle($0.formattedTime) },
                        identifier: "avisos24_sinAnotar")
            }
        } footer: {
            if !isGroupsOnlyShell {
                Text(Avisos24Text.Ajustes.suenanPie)
            }
        }
    }

    // MARK: - Préstamos con personas

    /// Sección propia y sin título: no suena, así que no va en «Suenan», y tampoco en «En la Bandeja», que se oculta en
    /// solo-grupos (los préstamos viven en Compartido) y cuyo pie habla de cambiar la hora.
    private var loansSection: some View {
        YalaSettingsSection {
            Avisos24ToggleRow(title: Avisos24Text.Ajustes.prestamos, detail: Avisos24Text.Ajustes.prestamosDetalle,
                              isOn: $viewModel.prestamos, isDisabled: isGeneralOff)
                .accessibilityIdentifier("avisos24_prestamos")
        }
    }

    /// Una fila cuyo interruptor es el de un `NotificationItem` de sistema. Sin item (aún sin sembrar), no se pinta.
    @ViewBuilder
    private func itemRow(_ type: NotificationType, title: String, detail: String?, identifier: String) -> some View {
        if let item = viewModel.item(type) {
            Avisos24ItemToggleRow(item: item, title: title, detail: detail, isDisabled: isGeneralOff) { isActive in
                itemToggled(item, isActive: isActive)
            }
            .accessibilityIdentifier(identifier)
        }
    }

    // MARK: - Horas de silencio

    private var quietHoursSection: some View {
        let desde = Silencio24.texto(minuto: viewModel.silencio.desde)
        let hasta = Silencio24.texto(minuto: viewModel.silencio.hasta)
        return YalaSettingsSection(Avisos24Text.Ajustes.silencio) {
            Avisos24ToggleRow(title: Avisos24Text.Ajustes.silencioRango(desde, hasta),
                              detail: Avisos24Text.Ajustes.silencioDetalle(hasta),
                              isOn: $viewModel.silencio.encendido, isDisabled: isGeneralOff)
                .accessibilityIdentifier("avisos24_silencio")
            if viewModel.silencio.encendido {
                DatePicker(Avisos24Text.Ajustes.silencioDesde, selection: $viewModel.silencioDesde,
                           displayedComponents: .hourAndMinute)
                    .font(DS.Typography.body)
                    .disabled(isGeneralOff)
                    .accessibilityIdentifier("avisos24_silencio_desde")
                DatePicker(Avisos24Text.Ajustes.silencioHasta, selection: $viewModel.silencioHasta,
                           displayedComponents: .hourAndMinute)
                    .font(DS.Typography.body)
                    .disabled(isGeneralOff)
                    .accessibilityIdentifier("avisos24_silencio_hasta")
            }
        } footer: {
            if viewModel.silencio.encendido {
                Text(Avisos24Text.Ajustes.silencioPie)
            }
        }
    }

    // MARK: - En la Bandeja, sin sonar

    private var inboxSection: some View {
        YalaSettingsSection(Avisos24Text.Ajustes.enLaBandeja) {
            ForEach(inboxItems) { item in
                Avisos24InboxReminderRow(item: item, isDisabled: isGeneralOff,
                                         onOpen: { viewModel.selectedNotification = item },
                                         onToggle: { itemToggled(item, isActive: $0) })
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if item.notificationType.isDeletable {
                            Button(L10n.Action.delete, role: .destructive) { deleteNotification(item) }
                        }
                    }
            }
        } footer: {
            Text(Avisos24Text.Ajustes.enLaBandejaPie)
        }
    }

    // MARK: - Actions

    /// Lo que pasa al cambiar el interruptor de un `NotificationItem` (el item ya trae el valor nuevo).
    private func itemToggled(_ notification: NotificationItem, isActive: Bool) {
        viewModel.saveContext()
        Task {
            if isActive {
                let status = await NotificationService.shared.checkPermissionStatus()

                switch status {
                case .notDetermined:
                    let granted = await NotificationService.shared.requestPermission()
                    viewModel.permissionStatus = granted ? .authorized : .denied
                    if granted {
                        await NotificationService.shared.scheduleNotification(for: notification)
                    } else {
                        notification.isActive = false
                        viewModel.saveContext()
                    }

                case .denied:
                    notification.isActive = false
                    viewModel.saveContext()
                    viewModel.showPermissionAlert = true

                case .authorized, .provisional, .ephemeral:
                    await NotificationService.shared.scheduleNotification(for: notification)

                @unknown default:
                    break
                }
            } else {
                await NotificationService.shared.cancelNotification(for: notification)
            }
            // Toggle honesto del item de pagos: re-plan de las summaries agendadas (desde 2.4, retira lo que quede).
            replanPaymentSummariesIfNeeded(for: notification)
        }
    }

    private func deleteNotification(_ notification: NotificationItem) {
        Task {
            await NotificationService.shared.cancelNotification(for: notification)
        }
        viewModel.deleteNotification(notification)
    }
}

// MARK: - Filas

/// Fila con interruptor y, debajo del título, una línea que dice cuándo suena. La fila entera es el interruptor (como
/// en Ajustes de iOS); tocar el título no lo cambia.
private struct Avisos24ToggleRow: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool
    var isDisabled = false

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(title)
                    .font(DS.Typography.body)
                    .foregroundStyle(isDisabled ? .thSecondaryText : .thPrimaryText)
                if let detail {
                    Text(detail)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                }
            }
            .padding(.vertical, DS.Spacing.xxs)
        }
        .disabled(isDisabled)
    }
}

/// La misma fila, atada al `isActive` de un `NotificationItem`.
private struct Avisos24ItemToggleRow: View {
    @Bindable var item: NotificationItem
    let title: String
    let detail: String?
    let isDisabled: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        Avisos24ToggleRow(title: title, detail: detail, isOn: $item.isActive, isDisabled: isDisabled)
            .onChange(of: item.isActive) { oldValue, newValue in
                guard oldValue != newValue else { return }
                onToggle(newValue)
            }
    }
}

/// Un recordatorio de «En la Bandeja»: tocar el nombre abre su editor; el interruptor, a la derecha, lo enciende.
/// Dos controles en la misma fila de una `List`: cada uno con su estilo, o la fila entera se queda el toque.
private struct Avisos24InboxReminderRow: View {
    @Bindable var item: NotificationItem
    let isDisabled: Bool
    let onOpen: () -> Void
    let onToggle: (Bool) -> Void

    private var detail: String {
        item.notificationType.isEventDriven ? item.displayText : item.formattedTime
    }

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(item.localizedName)
                        .font(DS.Typography.body)
                        .foregroundStyle(isDisabled ? .thSecondaryText : .thPrimaryText)
                    Text(detail)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, DS.Spacing.xxs)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!item.notificationType.isEditable)

            Toggle(item.localizedName, isOn: $item.isActive)
                .labelsHidden()
                .disabled(isDisabled)
        }
        .onChange(of: item.isActive) { oldValue, newValue in
            guard oldValue != newValue else { return }
            onToggle(newValue)
        }
    }
}

/// «iOS tiene los avisos de Yala apagados», con la salida a Ajustes de iOS.
private struct Avisos24IOSOffRow: View {
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                Image(systemName: "bell.slash.fill")
                    .foregroundStyle(DS.Semantic.warningForeground)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(Avisos24Text.Ajustes.iosApagadoTitulo)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thPrimaryText)
                    Text(Avisos24Text.Ajustes.iosApagadoCuerpo)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // La zona de toque (44 pt) va DENTRO de la etiqueta: fuera del botón solo agranda el hueco.
            Button(action: onOpenSettings) {
                Text(Avisos24Text.Ajustes.abrirAjustes)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thAccentText)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("avisos24_abrir_ajustes")
        }
        .padding(.vertical, DS.Spacing.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("avisos24_ios_apagado")
    }
}

#Preview {
    NavigationStack {
        NotificationsSettingsView()
    }
    .previewAppPreferences()
}
