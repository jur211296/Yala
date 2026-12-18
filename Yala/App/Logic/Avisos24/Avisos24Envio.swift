//
//  Avisos24Envio.swift
//  Yala
//
//  Lo que la app hace con cada aviso en 2.4 (parte 1), entre la lógica pura (`DecidirAviso24`) y
//  `UNUserNotificationCenter`: qué tipo es, si suena, cuándo llega y qué queda en Bandeja › Avisos.
//

import Foundation
import UserNotifications

@MainActor
enum Avisos24Envio {

    /// Los formatos del idioma de la app con los que se reconoce un aviso por su texto. Se arman pasando los propios
    /// marcadores como argumentos: el resultado es el formato con sus posiciones (`%1$@`…).
    static func formatos() -> FormatosAvisos24 {
        FormatosAvisos24(
            presupuesto100: L10n.Budgets.alertMessage100("%1$@", "%2$@", "%3$@"),
            presupuestoDeGrupo: [50, 75, 90, 100].compactMap { L10n.Groups.Budget.alertBody(threshold: $0) },
            deuda: L10n.Notifications.Group.settlementReminder("%1$@", "%2$@"),
            deudaVarias: L10n.Notifications.Group.settlementReminderMultiple
        )
    }

    /// El tipo de un aviso que no lo dijo.
    static func tipo(identificador: String?, enlace: String?, userInfo: [String: String], cuerpo: String) -> TipoAviso24 {
        let tipo = ClasificadorAvisos24.clasificar(
            ClasificadorAvisos24.Entrada(
                identificador: identificador,
                enlace: enlace,
                tipoUserInfo: userInfo[Interrupcion24.claveTipo],
                kindUserInfo: userInfo[NotificacionesQueSeLimpian.claveTipo],
                pendiente: userInfo[NotificacionesQueSeLimpian.clavePendiente],
                cuerpo: cuerpo
            ),
            formatos: formatos()
        )
        // El presupuesto de un grupo al 100 % suena como el propio: «Presupuesto superado».
        if tipo == .grupoPresupuesto, cuerpo == formatos().presupuestoDeGrupo.last { return .presupuestoSuperado }
        return tipo
    }

    /// Pone el nivel en el contenido: `interruptionLevel`, el `userInfo` que lee `willPresent` y, si no suena, sin sonido.
    static func aplicar(_ interrupcion: Interrupcion24, tipo: TipoAviso24, a content: UNMutableNotificationContent) {
        content.interruptionLevel = interrupcion.nivelDeIOS
        content.sound = interrupcion == .pasivo ? nil : .default
        var info = content.userInfo
        info[Interrupcion24.claveUserInfo] = interrupcion.rawValue
        info[Interrupcion24.claveTipo] = tipo.rawValue
        content.userInfo = info
    }

    /// Lo apunta en Bandeja › Avisos (suene o no). El id es el del aviso: el mismo aviso repetido no se duplica.
    static func guardar(tipo: TipoAviso24, id: String, titulo: String, cuerpo: String, destino: String?, ahora: Date = .now) {
        guard tipo.seGuardaEnAvisos else { return }
        AvisosGuardados24Almacen.agregar(
            AvisoGuardado24(id: id, tipoRaw: tipo.rawValue, titulo: titulo, cuerpo: cuerpo, destino: destino,
                            fecha: ahora, leido: false),
            ahora: ahora
        )
    }

    // MARK: - Lo que iOS ya entregó

    static let claveRecogidos = "avisos24.recogidos"

    /// Los avisos programados (recordatorios, tarjeta, lo aplazado a la mañana) los entrega iOS sin pasar por la app.
    /// Al abrir la Bandeja se apuntan los que lleven tipo de 2.4 y no se hayan apuntado ya. Un aviso recogido no vuelve
    /// a entrar aunque se descarte: iOS lo sigue enseñando en el Centro de notificaciones.
    static func recogerEntregados(defaults: UserDefaults = Ajustes24Almacen.defaults) async {
        #if DEBUG
        PresupuestosIASiembra.avisoEnBandejaSiHaceFalta()
        #endif
        let entregadas = await UNUserNotificationCenter.current().deliveredNotifications()
        var recogidos = Set(defaults.stringArray(forKey: claveRecogidos) ?? [])
        let guardados = Set(AvisosGuardados24Almacen.leer().map(\.id))
        for notificacion in entregadas {
            let request = notificacion.request
            let info = request.content.userInfo
            guard let tipoRaw = info[Interrupcion24.claveTipo] as? String,
                  let tipo = TipoAviso24(rawValue: tipoRaw), tipo.seGuardaEnAvisos else { continue }
            let id = request.identifier
            guard !recogidos.contains(id) else { continue }
            recogidos.insert(id)
            // Ya apuntado al mandarlo: se anota como recogido para que descartarlo no lo traiga de vuelta.
            if guardados.contains(id) { continue }
            guardar(tipo: tipo, id: id, titulo: request.content.title, cuerpo: request.content.body,
                    destino: info["deepLink"] as? String, ahora: notificacion.date)
        }
        // Con tope: los avisos que iOS ya no enseña dejan de hacer falta.
        let vigentes = Set(entregadas.map(\.request.identifier))
        defaults.set(Array(recogidos.intersection(vigentes)), forKey: claveRecogidos)
    }

    /// Descartar desde la Bandeja: el aviso no vuelve con la próxima recogida.
    static func descartar(_ id: String, defaults: UserDefaults = Ajustes24Almacen.defaults) {
        var recogidos = defaults.stringArray(forKey: claveRecogidos) ?? []
        if !recogidos.contains(id) { recogidos.append(id) }
        defaults.set(recogidos, forKey: claveRecogidos)
        AvisosGuardados24Almacen.descartar(id)
    }

    // MARK: - Migración

    /// La primera vez que corre 2.4: nada de lo encendido se apaga; una instalación nueva nace con grupos y deudas.
    static func migrarSiHaceFalta(esInstalacionNueva: Bool, encenderGrupos: () -> Void,
                                  encenderDeudas: () -> Void, defaults: UserDefaults = Ajustes24Almacen.defaults) {
        guard let plan = Migracion24.plan(yaMigrado: defaults.bool(forKey: Ajustes24Almacen.claveMigrado),
                                          esInstalacionNueva: esInstalacionNueva) else { return }
        if plan.encenderGrupos { encenderGrupos() }
        if plan.encenderDeudas { encenderDeudas() }
        defaults.set(true, forKey: Ajustes24Almacen.claveMigrado)
    }
}

// MARK: - Categorías

/// Los botones del aviso del pago automático. La parte 2 añade la vista ampliada (`YalaNotificacionAprobar`) sobre estas
/// mismas categorías y la de «no se pudo guardar».
nonisolated enum Avisos24Categorias {
    /// Borrador completo: «Aprobar», «Recordar en 1 hora», «Cambiar en Yala».
    static let pagoListo = "yala.avisos24.pagoListo"
    /// Borrador al que le falta cuenta o subcategoría: solo «Completar en Yala».
    static let pagoIncompleto = "yala.avisos24.pagoIncompleto"

    /// «Aprobar» no pudo guardar (parte 2): solo «Abrir Yala para terminar».
    static let pagoNoGuardado = Avisos24AprobarBotones.categoriaNoGuardado

    /// Un gasto del correo del banco, que manda el servidor: «Aprobar» y «Cambiar en Yala».
    static let correoBanco = Avisos24AprobarBotones.categoriaCorreoBanco

    // Los mismos identificadores que rehace la vista ampliada (`Avisos24AprobarBotones`, compartido con la extensión).
    static let aprobar = Avisos24AprobarBotones.aprobar
    static let recordar = Avisos24AprobarBotones.recordar
    static let cambiar = Avisos24AprobarBotones.cambiar
    static let completar = Avisos24AprobarBotones.completar
    static let abrirParaTerminar = Avisos24AprobarBotones.abrirParaTerminar

    /// La categoría que le toca a un borrador. «Aprobar» solo sale con el borrador completo.
    static func categoria(borradorCompleto: Bool) -> String {
        borradorCompleto ? pagoListo : pagoIncompleto
    }

    // MARK: Presupuesto a punto de pasarse (2.4, lote 3)

    /// Prefijo de la categoría del aviso «a punto de pasarte»: una por presupuesto, porque el botón lleva el monto
    /// («Ajustar a S/ 1,050.00») y el título de un botón es de la categoría, no del aviso.
    static let presupuestoAPuntoPrefijo = "yala.avisos24.presupuestoAPunto."
    static let ajustarPresupuesto = "yala.avisos24.ajustarPresupuesto"
    static let verEnQueSeFue = "yala.avisos24.verEnQueSeFue"

    /// Los dos botones del aviso «a punto». Los dos abren el presupuesto (el enlace del aviso): su detalle enseña arriba
    /// «Ajustar a S/ X», que abre el editor con el monto escrito.
    @MainActor
    static func presupuestoAPunto(id: String, monto: String) -> UNNotificationCategory {
        let ajustar = UNNotificationAction(
            identifier: ajustarPresupuesto, title: PresupuestosIAAvisosText.Aviso.ajustar(monto),
            options: [.foreground], icon: UNNotificationActionIcon(systemImageName: "slider.horizontal.3"))
        let ver = UNNotificationAction(
            identifier: verEnQueSeFue, title: PresupuestosIAAvisosText.Aviso.verEnQueSeFue,
            options: [.foreground], icon: UNNotificationActionIcon(systemImageName: "list.bullet"))
        return UNNotificationCategory(identifier: id, actions: [ajustar, ver], intentIdentifiers: [], options: [])
    }

    /// Registra (o renueva) la categoría de un presupuesto sin pisar las demás, y devuelve su identificador.
    @MainActor
    static func registrarPresupuestoAPunto(budgetID: UUID, monto: String) async -> String {
        let id = presupuestoAPuntoPrefijo + budgetID.uuidString
        let centro = UNUserNotificationCenter.current()
        var categorias = await centro.notificationCategories().filter { $0.identifier != id }
        categorias.insert(presupuestoAPunto(id: id, monto: monto))
        centro.setNotificationCategories(categorias)
        // Se recuerda para volver a registrarla al arrancar (`todas()`): un aviso aplazado por el silencio llega
        // después y necesita sus botones.
        var montos = Ajustes24Almacen.defaults.dictionary(forKey: clavePresupuestosAPunto) as? [String: String] ?? [:]
        montos[id] = monto
        Ajustes24Almacen.defaults.set(montos, forKey: clavePresupuestosAPunto)
        return id
    }

    static let clavePresupuestosAPunto = "avisos24.presupuestosAPunto"

    /// Las categorías de presupuestos ya registradas alguna vez, para `todas()`.
    @MainActor
    static func presupuestosAPuntoRecordados() -> Set<UNNotificationCategory> {
        let montos = Ajustes24Almacen.defaults.dictionary(forKey: clavePresupuestosAPunto) as? [String: String] ?? [:]
        return Set(montos.map { presupuestoAPunto(id: $0.key, monto: $0.value) })
    }

    @MainActor
    static func todas() -> Set<UNNotificationCategory> {
        let aprobarAccion = UNNotificationAction(
            identifier: aprobar, title: Avisos24Text.PagoAutomatico.aprobar,
            options: [.authenticationRequired], icon: UNNotificationActionIcon(systemImageName: "checkmark"))
        let recordarAccion = UNNotificationAction(
            identifier: recordar, title: Avisos24Text.PagoAutomatico.recordarEnUnaHora,
            options: [], icon: UNNotificationActionIcon(systemImageName: "clock"))
        let cambiarAccion = UNNotificationAction(
            identifier: cambiar, title: Avisos24Text.PagoAutomatico.cambiarEnYala,
            options: [.foreground], icon: UNNotificationActionIcon(systemImageName: "chevron.right"))
        let completarAccion = UNNotificationAction(
            identifier: completar, title: Avisos24Text.PagoAutomatico.completarEnYala,
            options: [.foreground], icon: UNNotificationActionIcon(systemImageName: "chevron.right"))
        let terminarAccion = UNNotificationAction(
            identifier: abrirParaTerminar, title: AvisosAprobar24Text.abrirParaTerminar,
            options: [.foreground], icon: UNNotificationActionIcon(systemImageName: "chevron.right"))
        return presupuestosAPuntoRecordados().union([
            UNNotificationCategory(identifier: pagoListo, actions: [aprobarAccion, recordarAccion, cambiarAccion],
                                   intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: pagoIncompleto, actions: [completarAccion],
                                   intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: pagoNoGuardado, actions: [terminarAccion],
                                   intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: correoBanco, actions: [aprobarAccion, cambiarAccion],
                                   intentIdentifiers: [], options: []),
        ])
    }
}
