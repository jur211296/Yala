//
//  Avisos24Siembra.swift
//  Yala
//
//  Solo XCUITest. Siembra el estado de Bandeja › Avisos y de Perfil › Notificaciones sin tocar `UITestHooks`: la
//  llaman la Bandeja y los ajustes al aparecer, una vez por proceso.
//
//  - `-uitest-avisos24 <noLeidos|vacio|vencido|prestamo|prestamoAbierto|pagoAutomatico|pagoIncompleto>`: lo que hay en Bandeja ›
//    Avisos; `prestamo` pide además `-uitest-seed-person-loans` (el aviso abre la ficha de Diego). Para los dos
//    últimos, un borrador de pago automático con clave fija (`claveBorradorFija`), que el toque fingido abre con
//    `-uitest-inbox-notification-tap cold -uitest-notification-tap-link inbox/draft/<clave>`.
//  - `-uitest-avisos24-ios-apagado`: la pantalla de ajustes cree que iOS tiene los avisos apagados.
//  Todo lo sembrado se llama «PRUEBA-…».
//

import Foundation
import SwiftData

@MainActor
enum Avisos24Siembra {
    static let argumento = "-uitest-avisos24"
    static let argumentoIOSApagado = "-uitest-avisos24-ios-apagado"

    /// El instante de creación del borrador sembrado: su clave es `ClaveBorrador.de` de esta fecha.
    static let creadoEnFijo = Date(timeIntervalSinceReferenceDate: 820_000_000)
    static var claveBorradorFija: String { ClaveBorrador.de(creadoEnFijo) }

    private static var yaSembrado = false

    static var estado: String? {
        guard UITestHooks.isActive else { return nil }
        return UITestHooks.parseValue(after: argumento, from: ProcessInfo.processInfo.arguments)
    }

    static var iosApagado: Bool {
        UITestHooks.isActive
            && (ProcessInfo.processInfo.arguments.contains(argumentoIOSApagado) || UITestHooks.notificationsDenied)
    }

    /// Al arrancar un proceso de XCUITest, Bandeja › Avisos empieza vacía. El archivo vive en el App Group y sobrevive
    /// de una prueba a la siguiente: sin esto, lo que guardó una (sembrado o avisado) sale arriba de la Bandeja de la
    /// otra y empuja sus filas fuera de la pantalla (suite entera del 8-dic-2026). Lo llama
    /// `NotificationService.installAsCenterDelegate`, en el lanzamiento, antes de que nada pueda avisar.
    static func vaciarAlArrancarPruebas() {
        guard UITestHooks.isActive else { return }
        AvisosGuardados24Almacen.borrarTodo()
    }

    /// Una vez por proceso. Sin el argumento no hace nada.
    static func sembrarSiHaceFalta(context: ModelContext, ahora: Date = .now) {
        guard !yaSembrado, let estado else { return }
        yaSembrado = true
        AvisosGuardados24Almacen.borrarTodo()
        switch estado {
        case "noLeidos":
            sembrarAvisos(ahora: ahora)
        case "vencido":
            agregar(.vencido, "PRUEBA-Netflix · S/ 44.90 venció ayer", "Págalo y márcalo como pagado.",
                    destino: "scheduledPayments", haceMinutos: 5, leido: false, ahora: ahora)
        case "prestamo":
            sembrarPrestamo(context: context, ahora: ahora)
        case "prestamoAbierto":
            sembrarPrestamoAbierto(context: context, ahora: ahora)
        case "pagoAutomatico":
            sembrarBorrador(completo: true, context: context, ahora: ahora)
        case "pagoIncompleto":
            sembrarBorrador(completo: false, context: context, ahora: ahora)
        default:
            break // «vacio»: la Bandeja › Avisos queda limpia.
        }
    }

    private static func sembrarAvisos(ahora: Date) {
        agregar(.grupoSolicitud, "PRUEBA-Martín quiere unirse a Depa", "Pidió entrar con el enlace a las 19:10.",
                destino: "groups", haceMinutos: 10, leido: false, ahora: ahora)
        agregar(.presupuestoParcial, "PRUEBA-Comida fuera: 90 % usado", "Te quedan S/ 32.00 para 24 días.",
                destino: "budgets", haceMinutos: 60, leido: false, ahora: ahora)
        agregar(.grupoActividad, "PRUEBA-Carla agregó «Supermercado»", "Depa · te toca S/ 48.00",
                destino: "groups", haceMinutos: 120, leido: true, ahora: ahora)
        agregar(.informe, "PRUEBA-Hoy gastaste S/ 243.40", "4 gastos · resumen del día",
                destino: "statistics", haceMinutos: 180, leido: true, ahora: ahora)
        agregar(.grupoTePagaron, "PRUEBA-Diego te pagó S/ 30.00", "Depa · ayer, 23:40",
                destino: "groups", haceMinutos: 60 * 20, leido: true, ahora: ahora)
    }

    private static func agregar(_ tipo: TipoAviso24, _ titulo: String, _ cuerpo: String, destino: String,
                                haceMinutos: Int, leido: Bool, ahora: Date) {
        let fecha = ahora.addingTimeInterval(TimeInterval(-haceMinutos * 60))
        AvisosGuardados24Almacen.agregar(
            AvisoGuardado24(id: "prueba-\(tipo.rawValue)", tipoRaw: tipo.rawValue, titulo: titulo, cuerpo: cuerpo,
                            destino: destino, fecha: fecha, leido: leido),
            ahora: ahora)
    }

    /// El recordatorio de un préstamo con la persona sembrada (`-uitest-seed-person-loans`), con su enlace de verdad.
    private static func sembrarPrestamo(context: ModelContext, ahora: Date) {
        do {
            let personas = try context.fetch(FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.isPerson == true }))
            guard let persona = personas.first(where: { $0.name == UITestHooks.seededLoanPersonName }) else { return }
            agregar(.prestamoPersona, "PRUEBA-Hoy \(persona.name) te devuelve S/ 350.00", PrestamosTexto.bandejaCuerpo,
                    destino: GroupSettlementReminderService.enlacePrestamo(grupoID: persona.id),
                    haceMinutos: 5, leido: false, ahora: ahora)
        } catch {
            #if DEBUG
            print("Avisos24Siembra: Error: \(error)")
            #endif
        }
    }

    /// El recordatorio de verdad de un préstamo por cobrar (`-uitest-seed-person-loans-flujo`): su id es el del préstamo,
    /// así que la tarjeta trae sus dos botones (YAL-127).
    private static func sembrarPrestamoAbierto(context: ModelContext, ahora: Date) {
        do {
            let personas = try context.fetch(FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.isPerson == true }))
            let pagos = try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.isLoan == true }))
            guard let persona = personas.first(where: { $0.name == UITestHooks.seededLoanPersonName }),
                  let prestamo = pagos.first(where: { $0.groupZoneID == persona.cloudKitZoneID && $0.amount == 500 })
            else { return }
            prestamo.loanDueDate = Calendar.current.startOfDay(for: ahora)
            prestamo.loanRemindMe = true
            try context.save()
            AvisosGuardados24Almacen.agregar(
                AvisoGuardado24(
                    id: GroupSettlementReminderService.idPrestamo(prestamo.id), tipoRaw: TipoAviso24.prestamoPersona.rawValue,
                    titulo: "PRUEBA-Hoy \(persona.name) te devuelve S/ 350.00", cuerpo: PrestamosTexto.bandejaCuerpo,
                    destino: GroupSettlementReminderService.enlacePrestamo(grupoID: persona.id),
                    fecha: ahora.addingTimeInterval(-300), leido: false),
                ahora: ahora)
        } catch {
            #if DEBUG
            print("Avisos24Siembra: Error: \(error)")
            #endif
        }
    }

    private static func sembrarBorrador(completo: Bool, context: ModelContext, ahora: Date) {
        let cuenta = Account(name: "PRUEBA-Visa", currencyCode: "PEN", colorHex: "#5457E8", iconName: "creditcard",
                             type: AccountType.creditCard.rawValue)
        context.insert(cuenta)
        var subcategoria: Subcategory?
        do {
            var descriptor = FetchDescriptor<Subcategory>()
            descriptor.fetchLimit = 1
            subcategoria = try context.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("Avisos24Siembra: Error: \(error)")
            #endif
        }
        let borrador = InboxDraft(note: "PRUEBA-Netflix", amount: 44.90, date: ahora,
                                  account: completo ? cuenta : nil, subcategory: completo ? subcategoria : nil,
                                  sourceType: .scheduledPayment, needsUserInput: completo ? [] : ["account"])
        borrador.createdAt = creadoEnFijo
        context.insert(borrador)
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("Avisos24Siembra: Error: \(error)")
            #endif
        }
    }
}
