//
//  NotificationService.swift
//  Yala
//
//  Servicio para gestionar notificaciones locales.
//

import Foundation
import SwiftData
import UIKit
import UserNotifications

// MARK: - NotificationService

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private let notificationCenter = UNUserNotificationCenter.current()

    private override init() {
        super.init()
    }

    /// Pone el servicio como delegado del centro de notificaciones: enseña los avisos con la app delante
    /// (`willPresent`) y recibe el toque (`didReceive`).
    ///
    /// **Lo llama `YalaAppDelegate.application(_:didFinishLaunchingWithOptions:)` y nadie más.** Apple pide asignar
    /// el delegado antes de que termine el lanzamiento: con la app cerrada, el toque que la abre se entrega justo
    /// después, y sin delegado se pierde. Hasta el 2026-10-11 lo asignaba este `init`, cuyo primer acceso era el paso 1
    /// de `AppBootstrapper.bootstrap`, en el `.task` de `ContentView`: tarde (ticket
    /// `notification-delegate-assigned-after-launch`). Por eso el `init` ya no lo asigna: un solo escritor.
    static func installAsCenterDelegate() {
        shared.notificationCenter.delegate = shared
        // Los botones del aviso del pago automático (2.4): se registran con el delegado, antes del primer aviso.
        shared.notificationCenter.setNotificationCategories(Avisos24Categorias.todas())
        Avisos24Siembra.vaciarAlArrancarPruebas()
        #if DEBUG
        // La vista ampliada del aviso (2.4, parte 2) en una vitrina, para XCUITest y capturas.
        Avisos24AprobarVitrina.montarSiLaPiden()
        #endif
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Show notifications even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Con la app delante, cada aviso respeta su nivel (2.4): lo que no suena va solo a la lista. Un aviso sin nivel
        // (push del servidor o de antes de 2.4) se muestra como siempre.
        let info = notification.request.content.userInfo
        if let raw = info[Interrupcion24.claveUserInfo] as? String, let interrupcion = Interrupcion24(rawValue: raw) {
            completionHandler(interrupcion.opcionesConLaAppDelante)
            return
        }
        completionHandler([.banner, .sound, .badge])
    }

    /// Handle notification tap - navigate to deep link destination
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        // Con varias ventanas, la notificación tocada trae la escena a la que el sistema la entrega: lo que encole va
        // sellado a ESA ventana (fase 4 del carril adaptativo).
        let targetSessionID = response.targetScene?.session.persistentIdentifier

        // Los botones del aviso del pago automático (2.4). «Aprobar» y «Recordar» no abren Yala.
        let accion = response.actionIdentifier
        if accion == Avisos24Categorias.aprobar || accion == Avisos24Categorias.recordar {
            let request = response.notification.request
            let clave = (userInfo[NotificacionesQueSeLimpian.claveDraftID] as? String) ?? ""
            let delCorreo = AvisoBancoPush.mailDraftID(fromPush: userInfo)
            Task { @MainActor in
                if accion == Avisos24Categorias.aprobar, let delCorreo {
                    // Un gasto del correo del banco (2.4, YAL-561): su borrador puede no haber llegado al teléfono.
                    await LiveActivities24Correo.aprobarDesdeElAviso(mailDraftID: delCorreo)
                } else if accion == Avisos24Categorias.aprobar {
                    await Avisos24PagoAutomatico.aprobar(clave: clave)
                } else {
                    await Avisos24PagoAutomatico.recordarEnUnaHora(request)
                }
                completionHandler()
            }
            return
        }

        if let destination = userInfo["deepLink"] as? String {
            // El push del servidor (`yala`) avisa de un cambio que puede no haber bajado aún; los avisos locales de Grupos
            // (recordatorio de saldar, alerta de presupuesto, «te aprobaron») no traen nada que bajar (card th4n).
            let awaitsRemoteChange = userInfo["yala"] != nil
            Task { @MainActor in
                Self.noteAction(accion, deepLink: destination)
                Self.routeTap(deepLink: destination, targetSessionID: targetSessionID, awaitsRemoteChange: awaitsRemoteChange)
            }
        }

        completionHandler()
    }

    /// Lo que hace el toque en una notificación: lleva a su destino por el router. Antes de que el arranque termine,
    /// `RouterEntryGate` aplaza el `.navigate` en `DeferredIntentBuffer` y el paso 20 del arranque lo drena.
    ///
    /// Separado de `didReceive` porque `UNNotificationResponse` no tiene inicializador público: es lo que permite
    /// probar el camino entero del toque en frío (`NotificationColdLaunchTapTests`).
    @MainActor
    static func routeTap(deepLink destination: String, targetSessionID: String?, awaitsRemoteChange: Bool = false) {
        // El aviso de Apple Pay con Yala solo en grupos (encargo S11e): abre la vuelta a Yala completo o su activación.
        // Si la persona ya volvió, `ContentView` no hace nada con él.
        if destination == GroupsOnlyIntentGate.activationDeepLink {
            if let targetSessionID {
                SceneRegistry.shared.noteFocused(sessionID: targetSessionID)
            }
            RouterEntryGate.shared.submit(.presentFullModeActivation)
            return
        }
        guard let dest = parseDestination(destination) else { return }
        // Una alerta de presupuesto lleva su id (`budgets/<uuid>`): se apunta antes de navegar y Presupuestos abre ese
        // detalle al llegar (UX 2.2 · L9-5).
        if let budgetID = BudgetAlertRouting.budgetID(fromDeepLink: destination) {
            BudgetAlertRouting.shared.request(budgetID)
        }
        // Recordatorio de un pago (`scheduledPayments/<uuid>`) y aviso de la tarjeta (`accounts/<uuid>`): abren ese
        // pago y esa ficha al llegar (UX 2.2 · L10-13, L10-14).
        if let paymentID = AlertDeepLink.scheduledPayment.id(fromDeepLink: destination) {
            AlertDeepLinkTarget.scheduledPayment.request(paymentID)
        }
        if let accountID = AlertDeepLink.account.id(fromDeepLink: destination) {
            AlertDeepLinkTarget.account.request(accountID)
        }
        // Recordatorio de un préstamo (`compartido/<uuid>`): abre la ficha de esa persona (YAL-127).
        if let personID = AlertDeepLink.person.id(fromDeepLink: destination) {
            AlertDeepLinkTarget.person.request(personID)
        }
        // Informe (`statistics/insights/last7Days`): abre esa pestaña con ese período (UX 2.2 · L11-2).
        if let statisticsRequest = StatisticsDeepLink.request(fromDeepLink: destination) {
            StatisticsDeepLinkTarget.shared.request(statisticsRequest)
        }
        // El aviso del banco (`inbox/mail/<id>`, 2.3): la Bandeja abre ese borrador en cuanto existe (si la app estaba
        // cerrada, lo trae la vuelta a primer plano).
        if let mailDraftID = AvisoBancoPush.mailDraftID(fromDeepLink: destination) {
            AvisoBancoApertura.shared.pedir(mailDraftID: mailDraftID)
            // Y se busca: el borrador puede no estar todavía (otro teléfono de la cuenta se lo llevó de la cola, o la
            // pregunta de la vuelta a primer plano chocó con la del push). Ticket
            // `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`.
            AppBootstrapper.shared.buscarAvisoDelBanco(mailDraftID: mailDraftID)
        }
        // El aviso del pago automático (`inbox/draft/<clave>`, 2.4): la Bandeja abre ese borrador al llegar.
        if let clave = Avisos24PagoAutomatico.clave(fromDeepLink: destination) {
            // Con lo que se eligió en la vista ampliada («Otra…», «Cambiar en Yala»), si se eligió algo (parte 2).
            Avisos24AprobarCola.alAbrirBorrador(clave: clave)
            Avisos24AperturaBorrador.shared.pedir(clave)
        }
        // Lo tocado desde Bandeja › Avisos o desde iOS queda leído.
        AvisosGuardados24Almacen.marcarLeidoPorDestino(destination)
        // El aviso de un grupo (`groups/<id>`) del servidor: el grupo se abre con el cambio que avisa, no con lo de antes
        // (card th4n).
        if awaitsRemoteChange, case .groupDetail(let groupID) = dest {
            GroupNotificationOpening.shared.request(groupID)
        }
        if let targetSessionID {
            SceneRegistry.shared.noteFocused(sessionID: targetSessionID)
        }
        RouterEntryGate.shared.submit(.navigate(dest))
    }

    /// Lo que pide un botón del aviso además de su enlace. «Ajustar a S/ X» del aviso «a punto» (lote 4) abre el editor
    /// sobre el detalle del presupuesto (`EditorDesdeElAviso`); el detalle lo abre el enlace, como el toque.
    @MainActor
    static func noteAction(_ action: String, deepLink destination: String) {
        guard action == Avisos24Categorias.ajustarPresupuesto,
              let budgetID = BudgetAlertRouting.budgetID(fromDeepLink: destination) else { return }
        EditorDesdeElAviso.shared.pedir(budgetID)
    }

    /// Parse deep link string to DeepLinkDestination
    static func parseDestination(_ destination: String) -> DeepLinkDestination? {
        // Group-specific deep link: "groups/{UUID}"
        if destination.hasPrefix("groups/") {
            let groupID = String(destination.dropFirst("groups/".count))
            return .groupDetail(groupID: groupID)
        }

        // Alerta de un presupuesto: "budgets/{UUID}". El destino es Presupuestos; el id lo apunta `routeTap`.
        if BudgetAlertRouting.budgetID(fromDeepLink: destination) != nil {
            return .budgets
        }

        // Recordatorio de un pago planificado: "scheduledPayments/{UUID}" (L10-13).
        if AlertDeepLink.scheduledPayment.id(fromDeepLink: destination) != nil {
            return .scheduledPayments
        }
        // Aviso de pago de la tarjeta: "accounts/{UUID}" abre su ficha en el Panel; "accounts" a secas (avisos que ya
        // estaban programados con la versión anterior) abre el Panel, donde están las cuentas (L10-14).
        if destination == "accounts" || AlertDeepLink.account.id(fromDeepLink: destination) != nil {
            return .panel
        }
        // Recordatorio de un préstamo: "compartido/{UUID}" abre la ficha de la persona; "compartido" a secas (los que ya
        // estaban programados o guardados en la Bandeja) abre Compartido (YAL-127).
        if destination == "compartido" || AlertDeepLink.person.id(fromDeepLink: destination) != nil {
            return .groups
        }
        // Informe con pestaña y período: "statistics/<pestaña>[/<período>]" (L11-2). La petición la apunta `routeTap`.
        if StatisticsDeepLink.request(fromDeepLink: destination) != nil {
            return .statistics
        }
        // Aviso del banco: "inbox/mail/{id}" abre la Bandeja; el borrador lo apunta `routeTap` (2.3).
        if AvisoBancoPush.mailDraftID(fromDeepLink: destination) != nil {
            return .inbox
        }
        // El aviso del pago automático (2.4): "inbox/draft/<clave>" abre la Bandeja con ese borrador.
        if Avisos24PagoAutomatico.clave(fromDeepLink: destination) != nil {
            return .inbox
        }

        switch destination {
        case "statistics": return .statistics
        case "planning": return .planning
        case "budgets": return .budgets
        case "records": return .records
        case "categories": return .categories
        case "inbox": return .inbox
        case "scheduledPayments": return .scheduledPayments
        case "recordsStandalone": return .recordsStandalone
        case "groups": return .groups
        default:
            #if DEBUG
            print("NotificationService: Unknown deep link: \(destination)")
            #endif
            return nil
        }
    }

    // MARK: - Permission

    /// Request notification permission from user
    func requestPermission() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
            return granted
        } catch {
            #if DEBUG
            print("Error requesting notification permission: \(error)")
            #endif
            return false
        }
    }

    /// Y23-18: el aviso antes del primer cobro de la prueba de Pro, tras confirmarla en la hoja de pago. Sin pedir permiso
    /// (Y23-17; ni diálogo ni provisional): solo se agenda si ya lo hay, y quien llama solo promete el aviso si quedó
    /// agendado. Uno solo: una prueba nueva lo sustituye; si ya está pendiente con la misma fecha, no se toca. Devuelve si
    /// queda agendado.
    @discardableResult
    func scheduleProTrialChargeReminder(chargeDate: Date, now: Date = .now, calendar: Calendar = .current) async -> Bool {
        let fireDate = SetupCompleteTrialOfferLogic.reminderDate(chargeDate: chargeDate, calendar: calendar)
        guard SetupCompleteTrialOfferLogic.schedulesReminder(at: fireDate, now: now), let fireDate,
              SetupCompleteTrialOfferLogic.canScheduleReminder(await checkPermissionStatus()) else { return false }
        let identifier = SetupCompleteTrialOfferLogic.reminderIdentifier
        // 2.4: la prueba de Pro suena, pero dentro del silencio espera a que termine (sin sonar). Con el interruptor
        // general apagado no se agenda, y quien llama no promete el aviso.
        guard let programado = DecidirAviso24.programado(.pruebaPro, para: fireDate, ajustes: Ajustes24Almacen.leer(),
                                                         calendar: calendar) else { return false }
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: programado.fecha)
        let pending = await notificationCenter.pendingNotificationRequests().first { $0.identifier == identifier }
        if let trigger = pending?.trigger as? UNCalendarNotificationTrigger, trigger.dateComponents == components {
            return true
        }
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
        let content = UNMutableNotificationContent()
        content.title = L10n.PrimerosPasos23.Final.reminderTitle
        content.body = L10n.PrimerosPasos23.Final.reminderMessage(ProPresentation.longDate(chargeDate))
        content.sound = .default
        Avisos24Envio.aplicar(programado.interrupcion, tipo: .pruebaPro, a: content)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        do {
            try await notificationCenter.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        } catch {
            #if DEBUG
            print("NotifService: Error agendando el aviso de la prueba de Pro: \(error)")
            #endif
            return false
        }
        // Un `add` aceptado no garantiza que iOS lo retenga (límite de 64): se comprueba.
        return await notificationCenter.pendingNotificationRequests().contains { $0.identifier == identifier }
    }

    /// Y23-18: con el aviso prometido en la oferta del final, cada vez que cambia la suscripción: si la prueba sigue y
    /// renueva, se repone (un borrado de datos o un cierre de sesión lo quitan con todos los avisos); si se canceló o
    /// terminó, se retira y se olvida. Sin promesa no hace nada.
    func reconcileProTrialChargeReminder(isTrial: Bool, willAutoRenew: Bool?, chargeDate: Date?,
                                         defaults: UserDefaults = .standard) async {
        let owed = defaults.bool(forKey: SetupCompleteTrialOfferLogic.reminderOwedKey)
        switch SetupCompleteTrialOfferLogic.reconcile(
            owed: owed, isTrial: isTrial, willAutoRenew: willAutoRenew, chargeDate: chargeDate) {
        case .nothing:
            break
        case .ensure(let chargeDate):
            await scheduleProTrialChargeReminder(chargeDate: chargeDate)
        case .removeAndForget:
            notificationCenter.removePendingNotificationRequests(
                withIdentifiers: [SetupCompleteTrialOfferLogic.reminderIdentifier])
            defaults.removeObject(forKey: SetupCompleteTrialOfferLogic.reminderOwedKey)
        }
    }

    /// Check current permission status
    func checkPermissionStatus() async -> UNAuthorizationStatus {
        let settings = await notificationCenter.notificationSettings()
        return settings.authorizationStatus
    }

    /// Check if notifications are authorized
    func isAuthorized() async -> Bool {
        let status = await checkPermissionStatus()
        return status == .authorized || status == .provisional
    }

    // MARK: - Scheduling

    /// Schedule a notification
    /// Note: Dynamic content types (dailyReport, weeklyReport, monthlyReport) are NOT scheduled
    /// here because UNCalendarNotificationTrigger freezes content at schedule time.
    /// They are handled by background tasks and foreground checks instead.
    func scheduleNotification(for item: NotificationItem) async {
        guard item.isActive else {
            await cancelNotification(for: item)
            return
        }

        // Dynamic content types are handled by background tasks, not iOS scheduling
        if item.notificationType.requiresDynamicContent {
            // Cancel any previously scheduled static notifications for this type
            await cancelNotification(for: item)
            #if DEBUG
            print("NotificationService: Skipping iOS scheduling for dynamic type: \(item.notificationType.rawValue)")
            #endif
            return
        }

        // Card p0iu: con «Solo grupos» elegido sobre Yala completo, los recordatorios personales esperan
        // (`PersonalRemindersPause`). Solo llegan aquí los repetitivos (fin del día, almuerzo, personalizados): los de
        // grupos son dinámicos y salen arriba. Al volver, `UsageModeService` los reprograma.
        if PersonalRemindersPause.isPaused() {
            await cancelNotification(for: item)
            return
        }

        // Check permission first
        guard await isAuthorized() else { return }
        // §5.2.1 — choke point: con un wipe personal armado, este `item` pertenece a la cuenta saliente
        // y su fila muere con el store. Reprogramarlo dejaría un repetitivo huérfano. Ver `isPersonalWipeArmed`.
        guard !isPersonalWipeArmed else { return }

        // Cancel existing notifications for this item first
        await cancelNotification(for: item)

        // 2.4: el interruptor general apaga también lo programado; al encenderlo, Ajustes lo reprograma todo.
        let ajustes = Ajustes24Almacen.leer()
        guard ajustes.general else { return }
        let tipo = Self.tipoProgramado(item.notificationType)

        // Create content
        let content = UNMutableNotificationContent()
        content.title = item.localizedName
        content.body = item.displayText
        content.sound = .default

        // Deep link for static reminder notifications
        switch item.notificationType {
        case .endOfDay, .lunchTime, .custom:
            content.userInfo = ["deepLink": "recordsStandalone"]
        default:
            break
        }

        // «Si hoy no anotaste nada»: avisos sueltos de los próximos días, y hoy no si ya hay un registro de hoy. Lo
        // refresca cada vuelta a primer plano (`refrescarSiHoyNoAnotaste`).
        if item.notificationType == .endOfDay {
            await programarSiHoyNoAnotaste(item, content: content, tipo: tipo, ajustes: ajustes)
            return
        }

        // Check if notification has specific weekdays selected
        let selectedWeekdays = item.selectedWeekdays

        if item.notificationType.supportsWeekdaySelection && !selectedWeekdays.isEmpty {
            // Create separate request for each selected weekday
            for weekday in selectedWeekdays {
                guard let hora = Self.horaProgramada(tipo, hora: item.hour, minuto: item.minute, ajustes: ajustes)
                else { continue }
                var dateComponents = DateComponents()
                dateComponents.hour = hora.hora
                dateComponents.minute = hora.minuto
                // Corrido al final del silencio pasada la medianoche: es el día siguiente.
                dateComponents.weekday = hora.diaSiguiente ? weekday % 7 + 1 : weekday
                let contenido = content.mutableCopy() as? UNMutableNotificationContent ?? content
                Avisos24Envio.aplicar(hora.interrupcion, tipo: tipo, a: contenido)

                let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
                let request = UNNotificationRequest(
                    identifier: "\(item.id.uuidString)-\(weekday)",
                    content: contenido,
                    trigger: trigger
                )

                // La pausa, también en el instante del `add` (como `isPersonalWipeArmed`): una pasada que ya iba en
                // marcha al entrar en «Solo grupos» no puede agendar detrás de la cancelación (review p0iu).
                guard !PersonalRemindersPause.isPaused() else { return }
                do {
                    try await notificationCenter.add(request)
                } catch {
                    #if DEBUG
                    print("Error scheduling notification for weekday \(weekday): \(error)")
                    #endif
                }
            }
        } else {
            guard let hora = Self.horaProgramada(tipo, hora: item.hour, minuto: item.minute, ajustes: ajustes)
            else { return }
            Avisos24Envio.aplicar(hora.interrupcion, tipo: tipo, a: content)
            // Standard trigger (daily or based on type)
            let trigger = createTrigger(for: item, hora: hora.hora, minuto: hora.minuto)

            let request = UNNotificationRequest(
                identifier: item.id.uuidString,
                content: content,
                trigger: trigger
            )

            guard !PersonalRemindersPause.isPaused() else { return }
            do {
                try await notificationCenter.add(request)
            } catch {
                #if DEBUG
                print("Error scheduling notification: \(error)")
                #endif
            }
        }
    }

    // MARK: - Avisos 2.4 programados

    /// Vuelve a programar lo que depende de los ajustes de 2.4: recordatorios, tarjeta y préstamos.
    func reprogramarPorAjustes24(items: [NotificationItem], context: ModelContext?) async {
        if !Ajustes24Almacen.leer().general { await retirarAplazados24() }
        await rescheduleAllNotifications(items: items)
        CreditCardReminderScheduler.shared.requestReplan()
        // Apagar «Préstamos con personas» (o el general) retira lo programado; encenderlo lo vuelve a poner.
        GroupSettlementReminderService.shared.sincronizarTodosLosPrestamos(context: context)
    }

    /// Con «Avisos de Yala» apagado, lo que esperaba al final del silencio tampoco sale.
    func retirarAplazados24() async {
        let ids = await notificationCenter.pendingNotificationRequests().filter(Self.esAvisoAplazado24).map(\.identifier)
        if !ids.isEmpty { notificationCenter.removePendingNotificationRequests(withIdentifiers: ids) }
    }

    /// Un aviso de `sendNotification` que espera al final del silencio. Los recordatorios llevan también el tipo, pero
    /// esos sí se reprograman desde su fila.
    nonisolated static func esAvisoAplazado24(_ request: UNNotificationRequest) -> Bool {
        guard let raw = request.content.userInfo[Interrupcion24.claveTipo] as? String,
              let tipo = TipoAviso24(rawValue: raw) else { return false }
        return tipo != .recordatorio && tipo != .recordatorioLibre
    }

    /// Los recordatorios programados: «Si hoy no anotaste nada» suena; «Hora de comer» y los tuyos van a la Bandeja.
    nonisolated static func tipoProgramado(_ tipo: NotificationType) -> TipoAviso24 {
        tipo == .endOfDay ? .recordatorio : .recordatorioLibre
    }

    /// La hora efectiva de un recordatorio que se repite: si suena y cae dentro del silencio, se corre al final, sin
    /// sonar. `diaSiguiente` cuando el corrimiento cruza la medianoche. `nil` si no se manda.
    nonisolated static func horaProgramada(_ tipo: TipoAviso24, hora: Int, minuto: Int, ajustes: Ajustes24)
        -> (hora: Int, minuto: Int, interrupcion: Interrupcion24, diaSiguiente: Bool)?
    {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let referencia = cal.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: hora, minute: minuto))
            ?? Date(timeIntervalSinceReferenceDate: 0)
        guard let p = DecidirAviso24.programado(tipo, para: referencia, ajustes: ajustes, calendar: cal) else { return nil }
        let c = cal.dateComponents([.day, .hour, .minute], from: p.fecha)
        return (c.hour ?? hora, c.minute ?? minuto, p.interrupcion, (c.day ?? 1) != 1)
    }

    /// Días que se programan por adelantado de «Si hoy no anotaste nada».
    nonisolated static let diasSiHoyNoAnotaste = 7

    /// Las fechas de «Si hoy no anotaste nada»: los próximos días a su hora, sin hoy si ya pasó o ya anotaste. Dentro
    /// del silencio no se corre a la mañana (no tendría sentido): sale a su hora, sin sonar.
    nonisolated static func fechasSiHoyNoAnotaste(hora: Int, minuto: Int, ahora: Date, anotasteHoy: Bool,
                                                  ajustes: Ajustes24, calendar: Calendar = .current)
        -> [(fecha: Date, interrupcion: Interrupcion24)]
    {
        let hoy = calendar.startOfDay(for: ahora)
        return (0..<diasSiHoyNoAnotaste).compactMap { offset in
            guard let dia = calendar.date(byAdding: .day, value: offset, to: hoy),
                  let fecha = calendar.date(bySettingHour: hora, minute: minuto, second: 0, of: dia),
                  fecha > ahora, !(offset == 0 && anotasteHoy),
                  let p = DecidirAviso24.programado(.recordatorio, para: fecha, ajustes: ajustes, calendar: calendar)
            else { return nil }
            return p.fecha == fecha ? p : (fecha, .pasivo)
        }
    }

    private func programarSiHoyNoAnotaste(_ item: NotificationItem, content: UNMutableNotificationContent,
                                          tipo: TipoAviso24, ajustes: Ajustes24) async {
        let fechas = Self.fechasSiHoyNoAnotaste(hora: item.hour, minuto: item.minute, ahora: .now,
                                                anotasteHoy: Self.anotasteHoy(en: item.modelContext), ajustes: ajustes)
        for (indice, programado) in fechas.enumerated() {
            let contenido = content.mutableCopy() as? UNMutableNotificationContent ?? content
            Avisos24Envio.aplicar(programado.interrupcion, tipo: tipo, a: contenido)
            let componentes = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: programado.fecha)
            // Los sufijos 1-7 son los que `cancelNotification` ya retira (`scheduledRequestIdentifiers`).
            let request = UNNotificationRequest(
                identifier: "\(item.id.uuidString)-\(indice + 1)", content: contenido,
                trigger: UNCalendarNotificationTrigger(dateMatching: componentes, repeats: false))
            guard !PersonalRemindersPause.isPaused() else { return }
            do {
                try await notificationCenter.add(request)
            } catch {
                #if DEBUG
                print("NotificationService: Error programando «si hoy no anotaste»: \(error)")
                #endif
            }
        }
    }

    /// ¿Hay algún registro creado hoy? Sin contexto o sin poder leer, `false`: avisar de más es mejor que callar.
    static func anotasteHoy(en context: ModelContext?, ahora: Date = .now) -> Bool {
        guard let context else { return false }
        let inicio = Calendar.current.startOfDay(for: ahora)
        var descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.createdAt >= inicio })
        descriptor.fetchLimit = 1
        do {
            return try context.fetchCount(descriptor) > 0
        } catch {
            #if DEBUG
            print("NotificationService: Error contando los registros de hoy: \(error)")
            #endif
            return false
        }
    }

    /// Cada vuelta a primer plano: «Si hoy no anotaste nada» se vuelve a programar (salta hoy si ya anotaste y
    /// mantiene los próximos días puestos).
    func refrescarSiHoyNoAnotaste(context: ModelContext) async {
        let tipoRaw = NotificationType.endOfDay.rawValue
        let descriptor = FetchDescriptor<NotificationItem>(predicate: #Predicate { $0.typeRaw == tipoRaw && $0.isActive })
        do {
            for item in try context.fetch(descriptor) { await scheduleNotification(for: item) }
        } catch {
            #if DEBUG
            print("NotificationService: Error leyendo «si hoy no anotaste»: \(error)")
            #endif
        }
    }

    /// Cancel a scheduled notification
    func cancelNotification(for item: NotificationItem) async {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: Self.scheduledRequestIdentifiers(for: item.id))
    }

    /// Los identificadores con los que `scheduleNotification` programa un aviso: el del aviso y uno por día de la semana
    /// (1-7). Quien borra una fila de `NotificationItem` sin quitarlos deja un aviso repetitivo vivo que nadie apaga.
    nonisolated static func scheduledRequestIdentifiers(for id: UUID) -> [String] {
        [id.uuidString] + (1...7).map { "\(id.uuidString)-\($0)" }
    }

    /// Send an immediate notification with optional deep link
    /// - Parameters:
    ///   - title: Notification title
    ///   - body: Notification body text
    ///   - deepLink: Optional deep link destination (e.g., "statistics", "planning", "budgets")
    /// - Returns: `true` SOLO si iOS aceptó el request (`notificationCenter.add` sin error).
    ///   Todo caller que deduplique por "ya notifiqué" DEBE marcar su dedup únicamente con `true`:
    ///   marcar tras un `false` quema la supresión del día sin banner entregado (bug del ticket
    ///   pagos-planificados-notifs-incoherentes-y-dedup-sin-entrega).
    ///   - identifier: el identificador del aviso. Sin él, uno al azar (`notification-<UUID>`). Los avisos de un borrador
    ///     usan `draft-<referencia>` (`NotificacionesQueSeLimpian.identificador`) para poder retirarlos al resolverlo.
    ///   - userInfo: lo que se suma al `userInfo` además del `deepLink` (`yala.pendingId`, `yala.kind`…).
    ///   - threadIdentifier: el hilo del Centro de Notificaciones (por borrador en los avisos de un borrador).
    ///   - tipo: qué aviso es (2.4). Sin él, se reconoce por lo que trae (`Avisos24Envio.tipo`). Decide si suena, si espera
    ///     al final de las horas de silencio y si queda en Bandeja › Avisos.
    ///   - categoria: los botones del aviso (`Avisos24Categorias`).
    ///   Con los avisos apagados por la persona (interruptor general o el de su tipo) devuelve `true` sin mandar nada: es
    ///   su decisión, y quien deduplica no debe reintentarlo en cada pasada.
    @discardableResult
    func sendNotification(
        title: String, body: String, deepLink: String? = nil, identifier: String? = nil,
        userInfo extraUserInfo: [String: String] = [:], threadIdentifier: String? = nil,
        tipo: TipoAviso24? = nil, categoria: String? = nil
    ) async -> Bool {
        // §5.2.1 — choke point: con un wipe personal armado, esta entrega llevaría montos y nombres de
        // la cuenta que acaba de cerrar sesión. Ver `isPersonalWipeArmed`.
        guard !isPersonalWipeArmed else { return false }
        let tipoAviso = tipo ?? Avisos24Envio.tipo(
            identificador: identifier, enlace: deepLink, userInfo: extraUserInfo, cuerpo: body)
        // Sin identificador, uno estable por día y texto: un aviso que se reintenta no se duplica en la Bandeja.
        let requestID = identifier ?? Self.identificadorEstable(title: title, body: body, deepLink: deepLink)
        // Bandeja › Avisos lo guarda también con los avisos de iOS apagados: «igual los ves aquí».
        Avisos24Envio.guardar(tipo: tipoAviso, id: requestID, titulo: title, cuerpo: body, destino: deepLink)
        let decision = DecidirAviso24.decidir(tipoAviso, ajustes: Ajustes24Almacen.leer(), ahora: .now)
        if decision == .noSeManda { return true }

        let settings = await notificationCenter.notificationSettings()
        let authorized = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        #if DEBUG
        print("NotifService[#16-debug]: sendNotification title=\"\(title)\" authStatus=\(settings.authorizationStatus.rawValue) authorized=\(authorized) alert=\(settings.alertSetting.rawValue) center=\(settings.notificationCenterSetting.rawValue) lockScreen=\(settings.lockScreenSetting.rawValue)")
        #endif
        guard authorized else { return false }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var info: [String: String] = extraUserInfo
        if let deepLink = deepLink {
            info["deepLink"] = deepLink
        }
        if !info.isEmpty {
            content.userInfo = info
        }
        if let threadIdentifier {
            content.threadIdentifier = threadIdentifier
        }
        if let categoria {
            content.categoryIdentifier = categoria
        }

        // Ahora (en 1 s) o, dentro de las horas de silencio, al terminar: llega sin sonar.
        let trigger: UNNotificationTrigger
        switch decision {
        case .ahora(let interrupcion):
            Avisos24Envio.aplicar(interrupcion, tipo: tipoAviso, a: content)
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        case .aplazado(let hasta):
            Avisos24Envio.aplicar(.pasivo, tipo: tipoAviso, a: content)
            let componentes = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: hasta)
            trigger = UNCalendarNotificationTrigger(dateMatching: componentes, repeats: false)
        case .noSeManda:
            return true
        }

        let request = UNNotificationRequest(
            identifier: requestID,
            content: content,
            trigger: trigger
        )

        do {
            try await notificationCenter.add(request)
            #if DEBUG
            print("NotifService[#16-debug]: notificationCenter.add OK identifier=\(request.identifier)")
            #endif
            return true
        } catch {
            #if DEBUG
            print("NotifService[#16-debug]: Error sending notification: \(error)")
            #endif
            return false
        }
    }

    /// El identificador de un aviso que no trae uno: el día y un hash FNV-1a del texto y el destino (`hashValue` cambia en
    /// cada arranque y no sirve para reconocer el mismo aviso).
    nonisolated static func identificadorEstable(title: String, body: String, deepLink: String?, ahora: Date = .now,
                                                 calendar: Calendar = .current) -> String {
        let dia = calendar.dateComponents([.year, .month, .day], from: ahora)
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in "\(title)|\(body)|\(deepLink ?? "")".utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return "aviso24-\(dia.year ?? 0)-\(dia.month ?? 0)-\(dia.day ?? 0)-\(String(hash, radix: 16))"
    }

    /// Send a test notification immediately (for preview) - wrapper for compatibility
    func sendTestNotification(title: String, body: String) async {
        await sendNotification(title: title, body: body, deepLink: nil)
    }

    // MARK: - Scheduled Payment Daily Summaries (canal AGENDADO del modelo híbrido)

    /// Prefijo de los identifiers de las summaries diarias (`spDailySummary_<yyyyMMdd>`).
    /// Los wipes de frontera de cuenta no necesitan conocerlo: todos pasan por
    /// `cancelAllNotifications()`/`deleteAllNotifications` (removeAll pending).
    static let summaryIdentifierPrefix = "spDailySummary_"

    /// Resultado del replace de summaries — el caller reconcilia sus marcas SOLO con esto.
    struct SummaryReplaceOutcome {
        /// dayKeys VERIFICADOS presentes en pending tras los adds (no basta "add no lanzó":
        /// iOS descarta en silencio sobre el límite de 64 — marcar un día jamás retenido
        /// suprimiría el fallback oportunista, la clase exacta del bug dedup-sin-entrega).
        let scheduledDayKeys: [String]
        /// dayKeys que este replace INTENTÓ agendar (plan efectivo tras el drop de "hoy ya
        /// disparó") — la base correcta para "planificado-pero-fallido" del reconcile.
        let attemptedDayKeys: [String]
        /// dayKeys cuyo pending fue RETIRADO por este replace (estaban vivos ⇒ NO habían
        /// disparado). Si hoy está aquí y no se re-agendó, su marca miente y debe caer.
        let removedPendingDayKeys: [String]
    }

    /// Reemplaza TODAS las summaries agendadas por el plan dado (one-shot por día, a la
    /// hora configurada).
    /// - Parameters:
    ///   - todayKey: dayKey de hoy (`yyyyMMdd`).
    ///   - todayAlreadyMarked: si el tracker tiene marca de summary para hoy — con marca
    ///     puesta y SIN pending vivo, la summary de hoy YA DISPARÓ: re-agendar hoy (cambio
    ///     de hora a más tarde) sería el segundo banner del día.
    func replaceScheduledPaymentSummaries(
        _ plans: [ScheduledPaymentSummaryPlanner.DayPlan],
        todayKey: String,
        todayAlreadyMarked: Bool
    ) async -> SummaryReplaceOutcome {
        let prefix = Self.summaryIdentifierPrefix
        // Siempre retirar las pendientes del prefijo (también con plan vacío: toggle OFF
        // o pagos eliminados deben LIMPIAR lo agendado).
        let removedDayKeys = await pendingSummaryDayKeys()
        let stale = removedDayKeys.map { prefix + $0 }

        // Anti doble-banner: marca de hoy + ningún pending de hoy vivo ⇒ ya disparó.
        var effectivePlans = plans
        // Card p0iu: en «Solo grupos» sobre Yala completo se retiran las pendientes (arriba) y no se agenda ninguna.
        if PersonalRemindersPause.isPaused() { effectivePlans = [] }
        if todayAlreadyMarked && !removedDayKeys.contains(todayKey) {
            effectivePlans.removeAll { $0.dayKey == todayKey }
        }
        let attempted = effectivePlans.map(\.dayKey)

        if !stale.isEmpty {
            notificationCenter.removePendingNotificationRequests(withIdentifiers: stale)
        }

        guard !effectivePlans.isEmpty else {
            return SummaryReplaceOutcome(scheduledDayKeys: [], attemptedDayKeys: attempted, removedPendingDayKeys: removedDayKeys)
        }
        guard await isAuthorized() else {
            return SummaryReplaceOutcome(scheduledDayKeys: [], attemptedDayKeys: attempted, removedPendingDayKeys: removedDayKeys)
        }

        var addedKeys: [String] = []
        for plan in effectivePlans {
            // §5.2.1 — mismo choke point que sendNotification, evaluado POR ITERACIÓN (el
            // invariante de `isPersonalWipeArmed`: "en el instante del add"): un arm que
            // aterrice a mitad del loop corta las iteraciones restantes.
            guard !isPersonalWipeArmed, !PersonalRemindersPause.isPaused() else { break }
            // El `now` del planner envejece durante los round-trips al center: un trigger
            // con fecha ya pasada es aceptado por add() pero JAMÁS dispara — no agendarlo
            // (la oportunista dueToday cubre el día como fallback, que es el diseño).
            guard plan.fireDate > Date.now else { continue }

            let content = UNMutableNotificationContent()
            content.title = L10n.Notifications.scheduledPaymentsName
            content.body = L10n.Notifications.scheduledPaymentsSummaryBody(plan.count)
            content.sound = .default
            content.userInfo = ["deepLink": "scheduledPayments"]

            // Componentes CON year: one-shot inequívoco — sin year, un trigger repeats:false
            // podría re-matchear el mismo día/mes de otro año si sobreviviera.
            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: plan.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: prefix + plan.dayKey,
                content: content,
                trigger: trigger
            )

            do {
                try await notificationCenter.add(request)
                addedKeys.append(plan.dayKey)
            } catch {
                #if DEBUG
                print("NotifService: Error scheduling payment summary \(plan.dayKey): \(error)")
                #endif
            }
        }

        // Verificación post-add contra el center (límite 64 silencioso).
        let retained = Set(await pendingSummaryDayKeys())
        let scheduledKeys = addedKeys.filter { retained.contains($0) }

        #if DEBUG
        print("NotifService: payment summaries replaced — removed=\(stale.count) scheduled=\(scheduledKeys.count)/\(effectivePlans.count)")
        #endif
        return SummaryReplaceOutcome(scheduledDayKeys: scheduledKeys, attemptedDayKeys: attempted, removedPendingDayKeys: removedDayKeys)
    }

    // MARK: - Aviso antes de pagar la tarjeta (card nmtk)

    /// Un aviso de tarjeta listo para programar (`CreditCardReminderScheduler`).
    struct CreditCardReminderRequest: Equatable {
        let identifier: String
        let accountID: UUID
        /// Inicio del día del aviso: la marca del tracker va por día.
        let day: Date
        let title: String
        let body: String
        let deepLink: String
        let fireDate: Date
        let calendar: Calendar
    }

    struct CreditCardReplaceOutcome: Equatable {
        /// Los que el centro conserva tras programar (el límite de 64 pendientes es silencioso).
        let scheduled: Set<String>
        /// Los que estaban PENDIENTES (sin disparar) y se retiraron: su marca de dedup ya no dice la verdad.
        let removedPending: Set<String>
    }

    /// Retira TODOS los avisos de tarjeta programados y programa `requests`. Con plan vacío solo limpia: tarjeta borrada,
    /// aviso apagado o ya pagado.
    func replaceCreditCardReminders(_ requests: [CreditCardReminderRequest]) async -> CreditCardReplaceOutcome {
        let prefix = CreditCardReminderScheduler.identifierPrefix
        let stale = await notificationCenter.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
        if !stale.isEmpty {
            notificationCenter.removePendingNotificationRequests(withIdentifiers: stale)
        }
        guard !requests.isEmpty, await isAuthorized() else {
            return CreditCardReplaceOutcome(scheduled: [], removedPending: Set(stale))
        }

        // 2.4: interruptor general, el de «Pago de tarjetas» y el silencio (dentro, se corre al final sin sonar).
        let ajustes = Ajustes24Almacen.leer()
        for request in requests {
            // §5.2.1 — el mismo choke point que `sendNotification`, en el instante de cada `add`; y la pausa de «Solo
            // grupos» (card p0iu), como en los resúmenes.
            guard !isPersonalWipeArmed, !PersonalRemindersPause.isPaused() else { break }
            // Un trigger con fecha pasada se acepta y no dispara nunca: el aviso de hoy ya pasado lo manda el
            // programador al momento.
            guard request.fireDate > Date.now,
                  let programado = DecidirAviso24.programado(.tarjeta, para: request.fireDate, ajustes: ajustes,
                                                            calendar: request.calendar)
            else { continue }

            let content = UNMutableNotificationContent()
            content.title = request.title
            content.body = request.body
            content.sound = .default
            content.userInfo = ["deepLink": request.deepLink]
            Avisos24Envio.aplicar(programado.interrupcion, tipo: .tarjeta, a: content)

            // Con año: un trigger que no se repite no puede volver a casar el mismo día de otro año.
            let components = request.calendar.dateComponents(
                [.year, .month, .day, .hour, .minute], from: programado.fecha)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            do {
                try await notificationCenter.add(
                    UNNotificationRequest(identifier: request.identifier, content: content, trigger: trigger))
            } catch {
                #if DEBUG
                print("NotifService: Error scheduling credit card reminder \(request.identifier): \(error)")
                #endif
            }
        }

        let retained = Set(await notificationCenter.pendingNotificationRequests().map(\.identifier))
        #if DEBUG
        print("NotifService: credit card reminders replaced — removed=\(stale.count) scheduled=\(retained.filter { $0.hasPrefix(prefix) }.count)/\(requests.count)")
        #endif
        return CreditCardReplaceOutcome(scheduled: Set(requests.map(\.identifier)).intersection(retained),
                                        removedPending: Set(stale))
    }

    /// dayKeys de las summaries actualmente pendientes en el center (identifier = prefijo
    /// + dayKey, biyectivo por construcción).
    private func pendingSummaryDayKeys() async -> [String] {
        let pending = await notificationCenter.pendingNotificationRequests()
        return pending.map(\.identifier)
            .filter { $0.hasPrefix(Self.summaryIdentifierPrefix) }
            .map { String($0.dropFirst(Self.summaryIdentifierPrefix.count)) }
    }

    /// ¿Hay un wipe del store PERSONAL armado (sign-out `.cloud` o salida de sesión secundaria M1)?
    ///
    /// Guard del CHOKE POINT (§5.2.1): cancelar las notificaciones al armar el wipe no basta por sí solo
    /// —`AppBootstrapper.handleBecameActive` lanza un `Task` NO estructurado (`ensureNotificationsScheduled`
    /// + `sendDueReports`) con decenas de puntos de suspensión, y su guard de arm se evalúa AL LANZARLO. Un
    /// background→active durante el push-all (fase `.working`, todavía sin arm) deja esa tarea suspendida;
    /// al reanudar, ya con el wipe armado, reprogramaría los recordatorios de la cuenta saliente y podría
    /// ENTREGAR un banner con montos suyos sobre el cover de relanzamiento. Evaluarlo aquí, en el instante
    /// del `add`, cierra la ventana para CUALQUIER productor —presente o futuro— sin rastrear tareas.
    ///
    /// NO incluye `groupsOnlyWipeArmed`: en ese camino el store personal sobrevive y sus recordatorios
    /// siguen siendo válidos (misma asimetría deliberada que en los boot-hooks).
    private var isPersonalWipeArmed: Bool {
        StorageModePersistence.isSignOutWipeArmed()
    }

    /// Cancel all notifications
    func cancelAllNotifications() {
        notificationCenter.removeAllPendingNotificationRequests()
    }

    /// Retira las notificaciones YA ENTREGADAS del Centro de Notificaciones.
    ///
    /// SEPARADO de `cancelAllNotifications()` A PROPÓSITO — NO fusionar: aquel corre en
    /// `rescheduleAllNotifications` (y por tanto en cada toggle de Ajustes y en cada
    /// `ensureNotificationsScheduled` del foreground), donde borrar el historial entregado del
    /// usuario sería una regresión visible. Este es exclusivo de las FRONTERAS DE CUENTA
    /// (boot-cleanup del sign-out `.cloud`, salida/entrada de sesión secundaria M1): los banners
    /// entregados llevan montos y nombres de comercios de la cuenta saliente y no deben sobrevivirle.
    func clearDeliveredNotifications() {
        notificationCenter.removeAllDeliveredNotifications()
        // El resumen de la Bandeja que lee la extensión de notificaciones lleva importes y comercios de la misma cuenta.
        AvisosDeBandeja.borrarTodo()
        // Bandeja › Avisos también (2.4): sus avisos llevan importes y nombres de la cuenta que se va.
        AvisosGuardados24Almacen.borrarTodo()
        // Y lo elegido en la vista ampliada del aviso que aún no se aplicó (2.4, parte 2).
        Avisos24AprobarAlmacen.borrarTodo()
        // La tarjeta del correo del banco: sus pedidos, los nombres de las cuentas y su registro en el servidor.
        LiveActivities24Correo.borrarTodo()
    }

    // MARK: - Avisos que se limpian solos (2.3)

    /// Retira lo que ya no sirve: con `incluyeGenerales` (al pasar a primer plano), las generales entregadas; siempre, los
    /// avisos de borradores que ya no están en `pendientes` (claves de `ClaveBorrador`). Best-effort: no bloquea nada.
    func limpiarAvisos(pendientes: Set<String>, incluyeGenerales: Bool) async {
        // Lo que la vista ampliada del aviso dejó en la cola del App Group y no llegó a aplicarse (2.4, parte 2).
        await Avisos24AprobarCola.alActualizar(pendientes: pendientes)
        let avisos = await avisosParaLimpiar()
        let vinculos = vinculosDeAvisos()
        let intocables: Set<String> = [SetupCompleteTrialOfferLogic.reminderIdentifier]
        let ids = incluyeGenerales
            ? NotificacionesQueSeLimpian.alAbrir(avisos, pendientes: pendientes, vinculos: vinculos, intocables: intocables)
            : NotificacionesQueSeLimpian.trasCambio(avisos, pendientes: pendientes, vinculos: vinculos, intocables: intocables)
        retirar(ids, de: avisos)
    }

    /// Retira los avisos de estos borradores, sigan o no pendientes (guardado editado, aprobado, rechazado, borrado).
    func limpiarAvisos(deBorradores claves: Set<String>) async {
        // Bandeja › Avisos: lo resuelto deja de pedir algo.
        for clave in claves { AvisosGuardados24Almacen.descartar(NotificacionesQueSeLimpian.identificador(referencia: clave)) }
        guard !claves.isEmpty else { return }
        let avisos = await avisosParaLimpiar()
        let ids = NotificacionesQueSeLimpian.deBorradores(
            claves, en: avisos, vinculos: vinculosDeAvisos(), intocables: [SetupCompleteTrialOfferLogic.reminderIdentifier])
        retirar(ids, de: avisos)
    }

    private func retirar(_ ids: [String], de avisos: [NotificacionesQueSeLimpian.Aviso]) {
        guard !ids.isEmpty else { return }
        let elegidos = Set(ids)
        let entregados = avisos.filter { $0.entregado && elegidos.contains($0.id) }.map(\.id)
        let agendados = avisos.filter { !$0.entregado && elegidos.contains($0.id) }.map(\.id)
        if !entregados.isEmpty { notificationCenter.removeDeliveredNotifications(withIdentifiers: entregados) }
        if !agendados.isEmpty { notificationCenter.removePendingNotificationRequests(withIdentifiers: agendados) }
        #if DEBUG
        print("NotifService: limpieza entregados=\(entregados.count) agendados=\(agendados.count)")
        #endif
    }

    private func avisosParaLimpiar() async -> [NotificacionesQueSeLimpian.Aviso] {
        let entregados = await notificationCenter.deliveredNotifications().map {
            Self.aviso(de: $0.request, entregado: true)
        }
        let agendados = await notificationCenter.pendingNotificationRequests().map { Self.aviso(de: $0, entregado: false) }
        return entregados + agendados
    }

    nonisolated static func aviso(de request: UNNotificationRequest, entregado: Bool) -> NotificacionesQueSeLimpian.Aviso {
        let info = request.content.userInfo
        let yala = info["yala"] as? [AnyHashable: Any]
        return NotificacionesQueSeLimpian.Aviso(
            id: request.identifier,
            deepLink: info["deepLink"] as? String,
            claveBorrador: info[NotificacionesQueSeLimpian.claveDraftID] as? String,
            pendiente: info[NotificacionesQueSeLimpian.clavePendiente] as? String,
            tipo: info[NotificacionesQueSeLimpian.claveTipo] as? String,
            correo: AvisoBancoPush.mailDraftID(fromPush: info),
            esRemoto: request.trigger is UNPushNotificationTrigger || yala != nil,
            entregado: entregado)
    }

    private func vinculosDeAvisos() -> NotificacionesQueSeLimpian.Vinculos {
        let correos = (UserDefaults.standard.dictionary(forKey: AvisoBancoPush.Localizador.key) as? [String: Double] ?? [:])
            .mapValues { ClaveBorrador.de(Date(timeIntervalSinceReferenceDate: $0)) }
        return NotificacionesQueSeLimpian.Vinculos(pendientes: VinculosDeAvisos.pendientes(), correos: correos)
    }

    /// Retira SOLO las notificaciones entregadas del dominio GRUPOS (deep link `groups/<uuid>`,
    /// `GroupNotificationService`), dejando intactas las personales.
    ///
    /// Existe porque el cierre de sesión SOLO-GRUPOS borra el store `YalaGroups` pero CONSERVA el
    /// personal: un barrido total ahí borraría el historial del usuario que NO se fue. Al tocar una
    /// entregada huérfana, `GroupsContainerView.openPendingGroupIfAvailable` no encuentra el grupo y
    /// retorna sin limpiar `pendingGroupID`, suprimiendo el onboarding del tab in-session.
    ///
    /// Best-effort: `getDeliveredNotifications` es async, así que el call-site del boot lo invoca
    /// desde un `Task` desacoplado (no toca SwiftData ni bloquea el arranque).
    func clearDeliveredGroupNotifications() async {
        let delivered = await notificationCenter.deliveredNotifications()
        let groupIDs = delivered
            .filter { ($0.request.content.userInfo["deepLink"] as? String)?.hasPrefix("groups/") == true }
            .map(\.request.identifier)
        guard !groupIDs.isEmpty else { return }
        notificationCenter.removeDeliveredNotifications(withIdentifiers: groupIDs)
    }

    /// Retira lo PENDIENTE que no es de Grupos (card p0iu): al pasar a «Solo grupos» sobre Yala completo, los
    /// recordatorios repetitivos ya agendados dejarían de esperar a la pausa. Los avisos de grupos llevan el enlace
    /// `groups/<uuid>` y se quedan. Lo entregado no se toca: es historial de la persona.
    ///
    /// **Los resúmenes de pagos (`spDailySummary_*`) no se retiran aquí**: los retira un replan con la pausa puesta
    /// (`replaceScheduledPaymentSummaries`), que es quien reconcilia sus marcas del tracker. Retirarlos a mano dejaba la
    /// marca de hoy viva, y al volver el replan creía que el resumen de hoy ya había salido: ese día no llegaba ningún
    /// aviso de los pagos que vencen (review adversarial de p0iu).
    func cancelPendingPersonalNotifications() async {
        let pending = await notificationCenter.pendingNotificationRequests()
        let personal = pending
            .filter { ($0.content.userInfo["deepLink"] as? String)?.hasPrefix("groups/") != true }
            .map(\.identifier)
            // Los resúmenes y el aviso de la tarjeta los retira su replan con la pausa puesta (`UsageModeService`): así
            // sus marcas del tracker quedan al día.
            .filter { !$0.hasPrefix(Self.summaryIdentifierPrefix) && !$0.hasPrefix(CreditCardReminderScheduler.identifierPrefix) }
            // El aviso antes del cobro de la prueba de Pro (Y23-18) es de la suscripción de Apple, no de los datos: se queda.
            .filter { $0 != SetupCompleteTrialOfferLogic.reminderIdentifier }
        guard !personal.isEmpty else { return }
        notificationCenter.removePendingNotificationRequests(withIdentifiers: personal)
    }

    /// Cancel any previously scheduled dynamic notifications (reports)
    /// Called during bootstrap to clean up old scheduled notifications that would have static content
    @MainActor
    func cancelDynamicNotifications(context: ModelContext) async {
        let descriptor = FetchDescriptor<NotificationItem>(
            predicate: #Predicate {
                $0.typeRaw == "dailyReport" ||
                $0.typeRaw == "weeklyReport" ||
                $0.typeRaw == "monthlyReport"
            }
        )

        let items: [NotificationItem]
        do {
            items = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("NotificationService: Error fetching notification items: \(error)")
            #endif
            return
        }

        for item in items {
            await cancelNotification(for: item)
        }

        #if DEBUG
        print("NotificationService: Cancelled \(items.count) dynamic notification schedules")
        #endif
    }

    /// Reschedule all active notifications
    ///
    /// Cancela SOLO lo que NO es summary de pagos (`spDailySummary_*`): este método corre en
    /// cada toggle de Ajustes de notificaciones y en el reconciler de foreground — un
    /// `removeAllPendingNotificationRequests` aquí barría el canal agendado de pagos SIN
    /// re-plan, dejando las marcas del tracker mintiendo ("hay summary") y el día en silencio
    /// (hallazgo del review adversarial 2026-07-22). `cancelAllNotifications()` queda para las
    /// FRONTERAS DE CUENTA, que sí deben barrer todo.
    func rescheduleAllNotifications(items: [NotificationItem]) async {
        let pending = await notificationCenter.pendingNotificationRequests()
        // Tampoco el aviso de la tarjeta (`creditCardReminder_*`, card nmtk): este método no lo vuelve a programar, y
        // su marca de dedup se puso al programarlo, así que borrarlo aquí perdía el aviso del día.
        // Ni el aviso antes del cobro de la prueba de Pro (Y23-18): se agenda una vez, al confirmar la prueba.
        // Ni los avisos 2.4 aplazados al final del silencio (`sendNotification`): nadie los vuelve a mandar.
        let nonSummaryIDs = pending.filter { !Self.esAvisoAplazado24($0) }.map(\.identifier).filter {
            !$0.hasPrefix(Self.summaryIdentifierPrefix) && !$0.hasPrefix(CreditCardReminderScheduler.identifierPrefix)
                && $0 != SetupCompleteTrialOfferLogic.reminderIdentifier
        }
        if !nonSummaryIDs.isEmpty {
            notificationCenter.removePendingNotificationRequests(withIdentifiers: nonSummaryIDs)
        }

        // Schedule active ones
        for item in items where item.isActive {
            await scheduleNotification(for: item)
        }
    }

    // MARK: - Trigger Creation

    private func createTrigger(for item: NotificationItem, hora: Int? = nil, minuto: Int? = nil) -> UNNotificationTrigger {
        var dateComponents = DateComponents()
        dateComponents.hour = hora ?? item.hour
        dateComponents.minute = minuto ?? item.minute

        switch item.notificationType {
        case .weeklyReport:
            // Weekly based on day preference
            let config = item.reportConfig
            // Sunday = 1, Monday = 2 in Calendar
            dateComponents.weekday = config.dayPreference == .sunday ? 1 : 2
            return UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

        case .monthlyReport:
            // Monthly based on day preference
            let config = item.reportConfig
            if config.dayPreference == .lastDay {
                // Last day of month - we'll use day 28 as approximation
                // (proper implementation would need to recalculate each month)
                dateComponents.day = 28
            } else {
                // First day of month
                dateComponents.day = 1
            }
            return UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

        default:
            // Daily at specified time (endOfDay, lunchTime, dailyReport, scheduledPayments, custom)
            return UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        }
    }

    // MARK: - Seed Default Notifications

    /// Create default notifications if none exist (verified by type to avoid duplicates)
    @MainActor
    func seedDefaultNotificationsIfNeeded(context: ModelContext) {
        // Gate de quiescencia: este `save()` toca el store personal; durante el import del restore
        // de iCloud dispararía el `_assertionFailure` interno de SwiftData. Si no está quieto, salta
        // (idempotente: re-corre en el próximo arranque/quiescencia) y NO deja inserts pendientes.
        guard iCloudSyncService.shared.isImportQuiescent else {
            SaveBreadcrumb.deferred("NotificationService.seedDefaults", "import not quiescent")
            return
        }

        // Fetch existing notifications to check by type
        let descriptor = FetchDescriptor<NotificationItem>()

        let existing: [NotificationItem]
        do {
            existing = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("NotificationService: Error checking existing notifications: \(error)")
            #endif
            return
        }

        // Clean up legacy announcements notifications
        let legacyAnnouncements = existing.filter { $0.typeRaw == "announcements" }
        for item in legacyAnnouncements {
            context.delete(item)
        }

        // Build set of existing types
        let existingTypes = Set(existing.map { $0.typeRaw })

        // Create defaults only for missing types
        let defaults = NotificationItem.createDefaults()
        var inserted = 0

        for item in defaults where !existingTypes.contains(item.typeRaw) {
            context.insert(item)
            inserted += 1
        }

        guard inserted > 0 else { return }

        do {
            SaveBreadcrumb.willSave("NotificationService.seedDefaults")
            try context.save()
            SaveBreadcrumb.didSave("NotificationService.seedDefaults")
            #if DEBUG
            print("NotificationService: Seeded \(inserted) missing notification types")
            #endif
        } catch {
            #if DEBUG
            print("NotificationService: Error saving default notifications: \(error)")
            #endif
            return
        }

        // 2.4 (decisión 8 del encargo): una instalación nueva nace con los avisos de Grupos y de deudas encendidos;
        // quien actualiza conserva lo suyo. Sin permiso de iOS no suena nada igual: la tarjeta de Grupos lo sigue pidiendo.
        let esInstalacionNueva = existing.allSatisfy { $0.typeRaw == "announcements" }
        Avisos24Envio.migrarSiHaceFalta(
            esInstalacionNueva: esInstalacionNueva,
            encenderGrupos: {
                let tipoGrupos = NotificationType.groups.rawValue
                do {
                    let grupos = try context.fetch(FetchDescriptor<NotificationItem>(
                        predicate: #Predicate { $0.typeRaw == tipoGrupos }))
                    for item in grupos { item.isActive = true }
                    try context.save()
                } catch {
                    #if DEBUG
                    print("NotificationService: Error encendiendo los avisos de Grupos: \(error)")
                    #endif
                }
            },
            encenderDeudas: {
                // Por `PreferenceSyncService`, como la hoja de permiso: la clave viaja a los otros dispositivos.
                PreferenceSyncService.shared.set(bool: true, forKey: AppPreferences.Keys.groupSettlementRemindersEnabled)
            })
    }

    /// Borra los avisos de sistema duplicados y se queda con uno por tipo (el activo, si lo hay). Qué se junta lo decide
    /// `NotificationDeduplicationLogic`: los recordatorios de la persona (`custom`) no se juntan nunca.
    /// R9: Guards against CloudKit delivering synced notifications between fetch and save in onboarding.
    ///
    /// Lo que borra también lo desprograma, tras guardar: sin eso el aviso repetitivo de la fila borrada seguía sonando
    /// hasta que alguien abriera Ajustes › Notificaciones. `removePendingRequests` es el seam de los tests; en producción,
    /// el centro de notificaciones.
    @MainActor
    func deduplicateNotifications(context: ModelContext, removePendingRequests: (([String]) -> Void)? = nil) {
        // Gate de quiescencia: save del store personal — diferir durante el import del restore.
        // Dedupe tras la quiescencia ve el estado final del import (mejor que a mitad de camino).
        guard iCloudSyncService.shared.isImportQuiescent else {
            SaveBreadcrumb.deferred("NotificationService.dedupe", "import not quiescent")
            return
        }
        let descriptor = FetchDescriptor<NotificationItem>()
        let all: [NotificationItem]
        do {
            all = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("NotificationService: Error fetching notifications: \(error)")
            #endif
            return
        }

        let candidates = all.map { NotificationDeduplicationLogic.Candidate(typeRaw: $0.typeRaw, isActive: $0.isActive) }
        let duplicates = NotificationDeduplicationLogic.indicesToDelete(candidates).map { all[$0] }
        guard !duplicates.isEmpty else { return }
        let identifiers = duplicates.flatMap { Self.scheduledRequestIdentifiers(for: $0.id) }
        let hadChangesBeforeDedup = context.hasChanges
        for duplicate in duplicates {
            context.delete(duplicate)
        }
        // Lote L07: firmado como mantenimiento de la app, para que el cierre de sesión no lo cuente como un cambio de la
        // persona (`PrivateSignOutExportGateLogic.appMaintenanceAuthor`).
        // Solo si el contexto no traía cambios de la persona sin guardar: este `save()` los guardaría firmados y el cierre
        // de sesión dejaría de contarlos (review del lote L07). Con cambios suyos, el guardado va sin firma, como antes.
        let previousAuthor = context.author
        if !hadChangesBeforeDedup { context.author = PrivateSignOutExportGateLogic.appMaintenanceAuthor }
        defer { context.author = previousAuthor }
        do {
            SaveBreadcrumb.willSave("NotificationService.dedupe")
            try context.save()
            SaveBreadcrumb.didSave("NotificationService.dedupe")
            let remove = removePendingRequests ?? { [notificationCenter] in
                notificationCenter.removePendingNotificationRequests(withIdentifiers: $0)
            }
            remove(identifiers)
            #if DEBUG
            print("NotificationService: Deduplicated \(duplicates.count) notification(s)")
            #endif
        } catch {
            #if DEBUG
            print("NotificationService: Error deduplicating: \(error)")
            #endif
        }
    }

    /// Delete all notifications (used in data wipe)
    @MainActor
    func deleteAllNotifications(context: ModelContext) {
        let descriptor = FetchDescriptor<NotificationItem>()

        let items: [NotificationItem]
        do {
            items = try context.fetch(descriptor)
        } catch {
            cancelAllNotifications()
            #if DEBUG
            print("NotificationService: Error fetching notifications for deletion: \(error)")
            #endif
            return
        }
        deleteNotifications(items, context: context)
    }

    /// Borra esas notificaciones y cancela TODO lo programado en el sistema. Lo cancela entero también cuando se quedan
    /// otras —el borrado reactivo a la señal de otro dispositivo conserva las creadas después—: el arranque siguiente
    /// reprograma las activas (`AppBootstrapper`), y así no queda viva ninguna de las borradas.
    @MainActor
    func deleteNotifications(_ items: [NotificationItem], context: ModelContext) {
        cancelAllNotifications()

        for item in items {
            context.delete(item)
        }

        do {
            try context.save()
        } catch {
            #if DEBUG
            print("NotificationService: Error saving after deleting notifications: \(error)")
            #endif
        }
    }
}


// MARK: - Avisos que cambian desde la nube (YAL-599)

/// Lo que decide cómo se programa un recordatorio o un reporte: si cambia, hay que volver a programarlo.
///
/// La web (paridad 8/9) y los otros iPhone cambian la hora y el encendido de los avisos, y el cambio llega por la nube.
/// Hasta el 2026-12-18 nada lo reprogramaba: el arranque solo reprograma si faltan avisos pendientes
/// (`AppBootstrapper.ensureNotificationsScheduled`), así que el aviso salía a la hora vieja, o seguía saliendo apagado,
/// hasta abrir Ajustes › Notificaciones.
nonisolated struct HuellaAvisoProgramado: Equatable, Sendable {
    let isActive: Bool
    let hour: Int
    let minute: Int
    let typeRaw: String
    let weekdaysRaw: String?
    let configurationData: Data?
    let name: String
    let text: String
}

/// Qué avisos reprogramar tras un cambio que llegó de la nube, comparando la huella de antes con la de ahora.
///
/// En memoria a propósito: sin huella previa (el primer aviso de sync del proceso) se reprograman todos. Es idempotente
/// —`scheduleNotification` quita lo suyo antes de volver a ponerlo— y cubre el cambio que bajó con la app cerrada.
nonisolated enum AvisosDesdeNube {
    struct Plan: Equatable, Sendable {
        /// Avisos nuevos o con algún cambio: se vuelven a programar (o se cancelan, si llegaron apagados).
        var reprogramar: Set<UUID>
        /// Avisos que estaban y ya no están (borrados en otro dispositivo): se retiran sus pendientes.
        var retirar: Set<UUID>

        var estaVacio: Bool { reprogramar.isEmpty && retirar.isEmpty }
    }

    static func plan(antes: [UUID: HuellaAvisoProgramado]?, ahora: [UUID: HuellaAvisoProgramado]) -> Plan {
        guard let antes else { return Plan(reprogramar: Set(ahora.keys), retirar: []) }
        let cambiados = ahora.compactMap { id, huella in antes[id] == huella ? nil : id }
        let idos = antes.keys.filter { ahora[$0] == nil }
        return Plan(reprogramar: Set(cambiados), retirar: Set(idos))
    }
}

extension NotificationItem {
    var huellaProgramada: HuellaAvisoProgramado {
        HuellaAvisoProgramado(isActive: isActive, hour: hour, minute: minute, typeRaw: typeRaw,
                              weekdaysRaw: weekdaysRaw, configurationData: configurationData, name: name, text: text)
    }
}

extension NotificationService {
    /// La huella con la que se programó cada aviso la última vez que llegó un cambio de la nube.
    @MainActor private static var huellaUltimaSync: [UUID: HuellaAvisoProgramado]?
    @MainActor private static var reprogramandoDesdeNube = false
    @MainActor private static var otraPasadaPendiente = false

    /// Tras aplicar cambios remotos (Modo Nube o espejo de iCloud): reprograma SOLO los avisos que cambiaron.
    ///
    /// Va por `scheduleNotification`, aviso a aviso, y no por `rescheduleAllNotifications`: aquel retira además lo pendiente
    /// de los pagos programados, los presupuestos y los grupos, que esta pasada no vuelve a poner. `scheduleNotification`
    /// ya respeta `PersonalRemindersPause`, el interruptor general y el borrado de cuenta armado, y cancela el aviso apagado.
    /// Sin permiso de notificaciones no hace nada ni apunta la huella: la primera pasada con permiso lo programa todo.
    @MainActor
    func reprogramarAvisosCambiadosDesdeLaNube(context: ModelContext) async {
        guard !Self.reprogramandoDesdeNube else {
            Self.otraPasadaPendiente = true
            return
        }
        Self.reprogramandoDesdeNube = true
        defer { Self.reprogramandoDesdeNube = false }
        repeat {
            Self.otraPasadaPendiente = false
            guard await isAuthorized() else { return }
            let items: [NotificationItem]
            do {
                items = try context.fetch(FetchDescriptor<NotificationItem>())
            } catch {
                // No pude leer no es «no hay avisos»: no se retira nada y se reintenta en el siguiente cambio.
                #if DEBUG
                print("NotificationService: Error leyendo avisos tras un cambio de la nube: \(error)")
                #endif
                return
            }
            let ahora = Dictionary(items.map { ($0.id, $0.huellaProgramada) }, uniquingKeysWith: { primero, _ in primero })
            let plan = AvisosDesdeNube.plan(antes: Self.huellaUltimaSync, ahora: ahora)
            Self.huellaUltimaSync = ahora
            guard !plan.estaVacio else { continue }
            for id in plan.retirar {
                notificationCenter.removePendingNotificationRequests(withIdentifiers: Self.scheduledRequestIdentifiers(for: id))
            }
            for item in items where plan.reprogramar.contains(item.id) {
                await scheduleNotification(for: item)
            }
        } while Self.otraPasadaPendiente
    }

    #if DEBUG
    /// Solo para pruebas: olvida la huella, como un proceso nuevo.
    @MainActor static func _olvidarHuellaAvisosDesdeNube() { huellaUltimaSync = nil }
    #endif
}
