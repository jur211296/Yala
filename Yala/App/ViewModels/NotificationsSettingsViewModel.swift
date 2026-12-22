//
//  NotificationsSettingsViewModel.swift
//  Yala
//
//  ViewModel for NotificationsSettingsView - handles notification items and operations.
//  Fase D: Arquitectura - @Query → ViewModels
//

import Foundation
import SwiftData
import SwiftUI
import UserNotifications

@MainActor
@Observable
final class NotificationsSettingsViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?

    // MARK: - Data

    private(set) var notifications: [NotificationItem] = []

    // MARK: - UI State

    var selectedNotification: NotificationItem?
    var isCreatingNew = false
    var showPermissionAlert = false
    var permissionStatus: UNAuthorizationStatus = .notDetermined

    // MARK: - Ajustes 2.4 (App Group, no el modelo sincronizado)

    /// Mientras se cargan de disco no se guardan ni se reprograma nada.
    private var cargandoAjustes24 = false

    /// «Avisos de Yala»: apagado, no suena ni se programa nada (la Bandeja lo sigue guardando).
    var avisosGeneral = true {
        didSet { guardarAjustes24 { Ajustes24Almacen.guardarGeneral(avisosGeneral) } }
    }

    /// «Gastos por revisar» (Apple Pay, Siri y correo del banco): no tenía dueño antes de 2.4.
    var gastosPorRevisar = true {
        didSet { guardarAjustes24 { Ajustes24Almacen.guardar(.gastosPorRevisar, gastosPorRevisar) } }
    }

    /// «Pago de tarjetas».
    var tarjeta = true {
        didSet { guardarAjustes24 { Ajustes24Almacen.guardar(.tarjeta, tarjeta) } }
    }

    /// «Préstamos con personas»: el aviso del día acordado.
    var prestamos = true {
        didSet { guardarAjustes24 { Ajustes24Almacen.guardar(.prestamos, prestamos) } }
    }

    /// «Avisos inteligentes» de presupuesto (2.4, lote 3): a punto de pasarte, ritmo alto y buena racha. Encendidos,
    /// los presupuestos mensuales se quedan sin los umbrales de 50, 75 y 90 % (el de 100 % sigue).
    var avisosInteligentes = false {
        didSet { guardarAjustes24 { AvisosInteligentesAjuste.guardar(avisosInteligentes) } }
    }

    /// Las horas de silencio.
    var silencio: Silencio24 = .deFabrica {
        didSet {
            guard silencio != oldValue else { return }
            guardarAjustes24 { Ajustes24Almacen.guardarSilencio(silencio) }
        }
    }

    /// El inicio del silencio como hora del día, para el selector de hora.
    var silencioDesde: Date {
        get { Self.fecha(minuto: silencio.desde) }
        set { silencio.desde = Self.minuto(de: newValue) }
    }

    /// El final del silencio como hora del día.
    var silencioHasta: Date {
        get { Self.fecha(minuto: silencio.hasta) }
        set { silencio.hasta = Self.minuto(de: newValue) }
    }

    private var reprogramacion: Task<Void, Never>?

    // MARK: - Computed Properties

    var isEmpty: Bool {
        notifications.isEmpty
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext) {
        self.modelContext = context
        loadNotifications()
        loadAjustes24()
    }

    // MARK: - Ajustes 2.4

    func loadAjustes24(_ defaults: UserDefaults = Ajustes24Almacen.defaults) {
        cargandoAjustes24 = true
        defer { cargandoAjustes24 = false }
        let leidos = Ajustes24Almacen.leer(defaults)
        avisosGeneral = leidos.general
        gastosPorRevisar = leidos.estaEncendido(.gastosPorRevisar)
        tarjeta = leidos.estaEncendido(.tarjeta)
        prestamos = leidos.estaEncendido(.prestamos)
        silencio = leidos.silencio
        avisosInteligentes = AvisosInteligentesAjuste.encendidos(defaults)
    }

    /// Guarda y vuelve a programar lo que depende de estos ajustes (recordatorios, tarjeta y préstamos), una sola vez si
    /// llegan varios cambios seguidos (el selector de hora cambia minuto a minuto).
    private func guardarAjustes24(_ guardar: () -> Void) {
        guard !cargandoAjustes24 else { return }
        guardar()
        reprogramacion?.cancel()
        let items = notifications
        reprogramacion = Task {
            do {
                try await Task.sleep(for: .milliseconds(400))
            } catch {
                return
            }
            if !Ajustes24Almacen.leer().general { await NotificationService.shared.retirarAplazados24() }
            await NotificationService.shared.rescheduleAllNotifications(items: items)
            CreditCardReminderScheduler.shared.requestReplan()
            // Apagar «Préstamos con personas» (o el general) retira lo programado; encenderlo lo vuelve a poner.
            GroupSettlementReminderService.shared.sincronizarTodosLosPrestamos(context: modelContext)
        }
    }

    nonisolated static func fecha(minuto: Int, calendar: Calendar = .current) -> Date {
        let inicio = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        return calendar.date(byAdding: .minute, value: minuto, to: inicio) ?? inicio
    }

    nonisolated static func minuto(de fecha: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: fecha)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// El item de un tipo de sistema (pagos, grupos, fin del día), si existe.
    func item(_ tipo: NotificationType) -> NotificationItem? {
        notifications.first { $0.notificationType == tipo }
    }

    /// Lo que no suena y se edita aquí: informes, «Hora de comer» y los recordatorios propios.
    var enLaBandeja: [NotificationItem] {
        notifications.filter { ![.scheduledPayments, .groups, .endOfDay].contains($0.notificationType) }
    }

    // MARK: - Data Loading

    func loadNotifications() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<NotificationItem>(sortBy: [SortDescriptor(\NotificationItem.sortOrder)])
        do {
            notifications = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("NotificationsSettingsViewModel: Error loading notifications: \(error)")
            #endif
            notifications = []
        }
    }

    // MARK: - Notification Operations

    /// `true` si se guardó: el editor vibra éxito solo entonces (card C4).
    @discardableResult
    func insertNotification(_ notification: NotificationItem) -> Bool {
        guard let context = modelContext else { return false }
        context.insert(notification)
        do {
            try context.save()
            loadNotifications()
            return true
        } catch {
            #if DEBUG
            print("NotificationsSettingsViewModel: Error inserting notification: \(error)")
            #endif
            return false
        }
    }

    /// `true` si se guardó: el editor vibra éxito solo entonces (card C4).
    @discardableResult
    func saveContext() -> Bool {
        guard let context = modelContext else { return false }
        do {
            try context.save()
            loadNotifications()
            return true
        } catch {
            #if DEBUG
            print("NotificationsSettingsViewModel: Error saving context: \(error)")
            #endif
            return false
        }
    }

    func deleteNotification(_ notification: NotificationItem) {
        guard let context = modelContext else { return }
        context.delete(notification)
        do {
            try context.save()
            // El aviso se borra al tocar la papelera, sin pregunta: el toque es la confirmación (card C4).
            DS.Haptic.warning()
            loadNotifications()
        } catch {
            #if DEBUG
            print("NotificationsSettingsViewModel: Error deleting notification: \(error)")
            #endif
        }
    }

    func openEditor(for notification: NotificationItem?) {
        if let notification = notification {
            selectedNotification = notification
        } else {
            isCreatingNew = true
        }
    }

    func closeEditor() {
        selectedNotification = nil
        isCreatingNew = false
        loadNotifications()
    }
}
