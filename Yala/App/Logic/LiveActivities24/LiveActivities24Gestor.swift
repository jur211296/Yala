//
//  LiveActivities24Gestor.swift
//  Yala
//
//  Abre, cambia y cierra las tarjetas de Live Activities 2.4 con ActivityKit, y programa la notificación de respaldo.
//
//  **Con Live Activities apagadas en Ajustes de iOS todo sigue como hoy** (elección 7 de Jürgen): `abrir` devuelve `nil`
//  y quien llama manda su notificación de siempre, en el acto.
//
//  **Una tarjeta que nadie toca no se puede cerrar a los 5 minutos con código**: la app está suspendida. Se abre con
//  `staleDate` a 5 minutos (la tarjeta pasa a enseñar solo su título, sin botones), la notificación de respaldo sale a
//  los 5 minutos, y la tarjeta se retira en cuanto la app vuelve a correr (`barrer`) o iOS la quita (como mucho a las 8
//  horas). La de Apple Pay sí se va sola a su hora (`abrirConRetiro`): se da por terminada al abrirla, con
//  `dismissalPolicy: .after` a los 5 minutos, y desde entonces se cambia con `end`, no con `update` (medido en el ticket
//  `2026-12-12-live-activity-cuenta-categoria-y-cierre`).
//

import ActivityKit
import Foundation
import SwiftData
import UserNotifications

@MainActor
enum LiveActivities24Gestor {

    #if DEBUG
    /// Las pruebas unitarias las apagan aquí: el permiso de iOS no se puede cambiar desde una prueba.
    static var habilitadasEnPruebas: Bool?
    #endif

    /// Live Activities encendidas para Yala en Ajustes de iOS.
    static var habilitadas: Bool {
        #if DEBUG
        if let habilitadasEnPruebas { return habilitadasEnPruebas }
        if ProcessInfo.processInfo.arguments.contains("-uitest-live-activities-off") { return false }
        #endif
        return ActivityAuthorizationInfo().areActivitiesEnabled
    }

    /// Si el aviso de ese tipo saldría ahora mismo como hoy (interruptores y silencio de noche de la parte 1).
    static func permite(_ tipo: TipoAviso24, ahora: Date = .now) -> Bool {
        LiveActivities24Logica.abreTarjeta(DecidirAviso24.decidir(tipo, ajustes: Ajustes24Almacen.leer(), ahora: ahora))
    }

    /// Lo que vive una tarjeta sin usar. En DEBUG, `-uitest-live-vida <segundos>` lo acorta para medir el retiro.
    static var vidaSinUsar: TimeInterval {
        #if DEBUG
        if let texto = UITestHooks.parseValue(after: "-uitest-live-vida", from: ProcessInfo.processInfo.arguments),
           let segundos = TimeInterval(texto), segundos > 0 { return segundos }
        #endif
        return LiveActivities24Logica.vidaSinUsar
    }

    /// Abre una tarjeta. `nil` si iOS no la deja (apagadas, demasiadas, la app en segundo plano sin permiso). Con
    /// `push`, pide token para que el servidor la cambie (pieza 2b); si iOS no lo da, se abre sin él.
    @discardableResult
    static func abrir<A: ActivityAttributes>(_ atributos: A, estado: TarjetaVivaEstado, ahora: Date = .now,
                                             push: Bool = false)
        -> Activity<A>? where A.ContentState == TarjetaVivaEstado
    {
        guard habilitadas else { return nil }
        let contenido = ActivityContent(
            state: estado, staleDate: ahora.addingTimeInterval(vidaSinUsar), relevanceScore: 50)
        do {
            return try Activity.request(attributes: atributos, content: contenido, pushType: push ? .token : nil)
        } catch {
            #if DEBUG
            print("LiveActivities24Gestor: Error abriendo la tarjeta: \(error)")
            #endif
            return push ? abrir(atributos, estado: estado, ahora: ahora) : nil
        }
    }

    /// Abre la tarjeta de Apple Pay y la da por terminada en el acto, con su retiro a los 5 minutos: así iOS la quita
    /// sola a su hora aunque la app esté suspendida. Sigue en la pantalla bloqueada con sus botones hasta entonces.
    ///
    /// Con `cierrePorServidor` (pieza 2b, `LiveActivities24PushToken`) se abre con token y se le pregunta al servidor: si
    /// contesta que la cierra él, se queda viva (vuelve la isla) y no se termina aquí. Con cualquier otra respuesta, como
    /// siempre. Si mientras tanto un botón ya la cambió o la terminó, se respeta lo que enseña.
    static func abrirConRetiro(_ atributos: TarjetaApplePayAtributos, estado: TarjetaVivaEstado, ahora: Date = .now,
                               cierrePorServidor: ((Activity<TarjetaApplePayAtributos>) async -> Bool)? = nil)
        async -> Activity<TarjetaApplePayAtributos>? {
        guard let actividad = abrir(atributos, estado: estado, ahora: ahora, push: cierrePorServidor != nil)
        else { return nil }
        if let cierrePorServidor, await cierrePorServidor(actividad) { return actividad }
        guard actividad.activityState != .ended, actividad.activityState != .dismissed else { return actividad }
        let retiro = ahora.addingTimeInterval(vidaSinUsar)
        await actividad.end(ActivityContent(state: actividad.content.state, staleDate: retiro),
                            dismissalPolicy: .after(retiro))
        return actividad
    }

    /// Cambia el estado. Con `terminado`, la tarjeta enseña el resultado 2 minutos y se va. Una versión por tipo de
    /// tarjeta: con un genérico, el compilador no puede saber que la conformidad a `ActivityAttributes` no está aislada.
    ///
    /// La de Apple Pay ya está terminada desde que se abrió (`abrirConRetiro`), y a una tarjeta terminada iOS no le cambia
    /// el contenido: ni `update` ni otro `end` (medido el 12-dic en el simulador: «Guardar» corría y la tarjeta seguía
    /// igual). Así que se retira y se abre otra igual con el estado nuevo, que conserva su hora de retiro (`abierta`) o,
    /// con `terminado`, enseña el resultado sus 2 minutos. Lo pueden hacer los botones (corren en la app como
    /// `LiveActivityIntent`) y la app delante. **Primero se abre la nueva y solo si iOS la acepta se retira la vieja**:
    /// desde segundo plano, sin botón de por medio, iOS no deja abrirla, y retirar antes dejaba la pantalla sin tarjeta
    /// (medido el mismo día). En ese caso la vieja se queda como estaba hasta su hora.
    static func actualizar(_ actividad: Activity<TarjetaApplePayAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, abierta: Date? = nil, ahora: Date = .now) async {
        guard actividad.activityState == .ended else {
            await aplicar(estado, terminado: terminado, ahora: ahora,
                          cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
            return
        }
        let retiro = terminado
            ? LiveActivities24Logica.retiroApplePay(abierta: ahora, terminado: true, ahora: ahora)
            : (abierta ?? ahora).addingTimeInterval(vidaSinUsar)
        guard retiro > ahora else {
            await actividad.end(nil, dismissalPolicy: .immediate)
            return
        }
        guard let nueva = abrir(actividad.attributes, estado: estado, ahora: ahora) else { return }
        await nueva.end(ActivityContent(state: estado, staleDate: retiro), dismissalPolicy: .after(retiro))
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func actualizar(_ actividad: Activity<TarjetaPagoAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    static func actualizar(_ actividad: Activity<TarjetaVozAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    static func actualizar(_ actividad: Activity<TarjetaBancoCorreoAtributos>, estado: TarjetaVivaEstado,
                           terminado: Bool = false, ahora: Date = .now) async {
        await aplicar(estado, terminado: terminado, ahora: ahora,
                      cambiar: { await actividad.update($0) }, terminar: { await actividad.end($0, dismissalPolicy: $1) })
    }

    private static func aplicar(
        _ estado: TarjetaVivaEstado, terminado: Bool, ahora: Date,
        cambiar: (ActivityContent<TarjetaVivaEstado>) async -> Void,
        terminar: (ActivityContent<TarjetaVivaEstado>, ActivityUIDismissalPolicy) async -> Void
    ) async {
        if terminado {
            let contenido = ActivityContent(
                state: estado, staleDate: ahora.addingTimeInterval(LiveActivities24Logica.vidaDelResultado))
            await terminar(contenido, .after(ahora.addingTimeInterval(LiveActivities24Logica.vidaDelResultado)))
        } else {
            let contenido = ActivityContent(
                state: estado, staleDate: ahora.addingTimeInterval(LiveActivities24Logica.vidaSinUsar), relevanceScore: 50)
            await cambiar(contenido)
        }
    }

    /// Cierra en el acto (Cancelar de la voz, o una tarjeta que ya no tiene sentido).
    static func cerrar(_ actividad: Activity<TarjetaApplePayAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaPagoAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaPresupuestoAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaVozAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    static func cerrar(_ actividad: Activity<TarjetaBancoCorreoAtributos>) async {
        await actividad.end(nil, dismissalPolicy: .immediate)
    }

    /// Retira las tarjetas sin usar que pasaron sus 5 minutos, y toda tarjeta de presupuesto. Lo llama la vuelta a primer plano. La voz no entra: su
    /// tarjeta la cierra la hoja de voz. Solo con `alArrancar` se cierra la que dejó un proceso anterior: entonces no hay
    /// ningún dictado en marcha.
    static func barrer(alArrancar: Bool, ahora: Date = .now) async {
        if alArrancar { await cerrarVozHuerfana() }
        // La de Apple Pay está terminada desde que se abrió y espera su retiro: si iOS no la quitó a su hora, se quita aquí.
        for actividad in Activity<TarjetaApplePayAtributos>.activities
        where LiveActivities24Logica.retirarAlVolver(
            enPantalla: actividad.activityState == .active || actividad.activityState == .ended,
            staleDate: actividad.content.staleDate, ahora: ahora) {
            await cerrar(actividad)
        }
        // La del correo del banco la abrió el servidor; pasada su hora iOS la da por vieja (`.stale`) y se quita aquí.
        for actividad in Activity<TarjetaBancoCorreoAtributos>.activities
        where LiveActivities24Logica.vencida(
            estado: actividad.activityState == .active || actividad.activityState == .stale, staleDate: actividad.content.staleDate, ahora: ahora) {
            await cerrar(actividad)
        }
        for actividad in Activity<TarjetaPagoAtributos>.activities
        where LiveActivities24Logica.vencida(estado: actividad.activityState == .active, staleDate: actividad.content.staleDate, ahora: ahora) {
            await cerrar(actividad)
        }
        // La de presupuesto ya no se abre (YAL-689): la que dejó una versión anterior se cierra siempre, venza cuando venza.
        // Su aviso programado no se cancela: es la única notificación de ese umbral.
        for actividad in Activity<TarjetaPresupuestoAtributos>.activities {
            await cerrar(actividad)
        }
    }

    /// Cierra la tarjeta «Escuchando…» o «En pausa» de un dictado que murió con su proceso (YAL-684): la hoja que la
    /// cerraba ya no existe. **Solo en el arranque**, no en cada vuelta a Yala: ahí un dictado en pausa sigue vivo.
    private static func cerrarVozHuerfana() async {
        for actividad in Activity<TarjetaVozAtributos>.activities
        where esVozHuerfana(enMarcha: actividad.activityState == .active || actividad.activityState == .stale,
                            id: actividad.id, idPropio: LiveActivities24Voz.shared.idTarjeta) {
            await cerrar(actividad)
        }
    }

    /// `idPropio` protege el dictado que empezó en este arranque (un atajo que abre la voz). La que ya terminó («En tu
    /// Bandeja») no es huérfana: iOS la quita sola a los 2 minutos.
    nonisolated static func esVozHuerfana(enMarcha: Bool, id: String, idPropio: String?) -> Bool {
        enMarcha && id != idPropio
    }
}

// MARK: - La notificación de respaldo

/// Lo que el respaldo le pide a iOS. Las pruebas ponen uno de mentira y miran qué queda programado y para cuándo.
@MainActor
protocol CentroDeRespaldos {
    func autorizado() async -> Bool
    /// El contenido de la notificación si sigue programada; `nil` si ya salió, se canceló o nunca se programó.
    func pendiente(_ identificador: String) async -> UNNotificationContent?
    func programar(_ peticion: UNNotificationRequest) async throws
    func quitarPendiente(_ identificador: String)
}

struct CentroDeRespaldosDeIOS: CentroDeRespaldos {
    /// Sin aislar: es el valor por defecto de los parámetros, que Swift evalúa fuera del actor principal.
    nonisolated init() {}

    func autorizado() async -> Bool {
        let ajustes = await UNUserNotificationCenter.current().notificationSettings()
        return ajustes.authorizationStatus == .authorized || ajustes.authorizationStatus == .provisional
    }

    func pendiente(_ identificador: String) async -> UNNotificationContent? {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
            .first { $0.identifier == identificador }?.content
    }

    func programar(_ peticion: UNNotificationRequest) async throws {
        try await UNUserNotificationCenter.current().add(peticion)
    }

    func quitarPendiente(_ identificador: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identificador])
    }
}

/// La notificación de hoy, 5 minutos después de abrir la tarjeta. Si la tarjeta se usa, se cancela. Lleva el mismo
/// identificador que la de hoy, así que la limpieza de `NotificacionesQueSeLimpian` la retira igual.
@MainActor
enum LiveActivities24Respaldo {
    /// Las que se cancelaron en este proceso: su gasto ya se resolvió, y aplazarla no puede devolverla. Solo cuenta para las de
    /// Apple Pay, las únicas que se aplazan: su identificador es de un solo pago.
    private(set) static var cancelados: Set<String> = []

    static func programar(
        identificador: String, titulo: String, cuerpo: String, enlace: String?, userInfo: [String: String] = [:],
        tipo tipoDado: TipoAviso24? = nil, dentroDe segundos: TimeInterval = LiveActivities24Logica.vidaSinUsar,
        ahora: Date = .now, centro: any CentroDeRespaldos = CentroDeRespaldosDeIOS()
    ) async {
        guard !StorageModePersistence.isSignOutWipeArmed() else { return }
        let tipo = tipoDado ?? Avisos24Envio.tipo(identificador: identificador, enlace: enlace, userInfo: userInfo,
                                                  cuerpo: cuerpo)
        // Bandeja › Avisos lo guarda como hoy, aunque los avisos de iOS estén apagados.
        Avisos24Envio.guardar(tipo: tipo, id: identificador, titulo: titulo, cuerpo: cuerpo, destino: enlace)
        // Dentro del silencio de noche se corre al final y llega sin sonar (parte 1).
        guard let (fecha, interrupcion) = DecidirAviso24.programado(
            tipo, para: ahora.addingTimeInterval(segundos), ajustes: Ajustes24Almacen.leer()) else { return }
        guard await centro.autorizado() else { return }

        let contenido = UNMutableNotificationContent()
        contenido.title = titulo
        contenido.body = cuerpo
        contenido.sound = .default
        var info = userInfo
        if let enlace { info["deepLink"] = enlace }
        if !info.isEmpty { contenido.userInfo = info }
        Avisos24Envio.aplicar(interrupcion, tipo: tipo, a: contenido)
        await encolar(contenido, identificador: identificador, para: fecha, ahora: ahora, centro: centro)
    }

    /// Corre a `hasta` una que sigue programada, con el mismo identificador y el mismo texto. Si ya salió o se canceló, no la
    /// revive. `hasta` es una hora fija: repetirlo deja la misma.
    static func aplazar(identificador: String, hasta: Date, ahora: Date = .now,
                        centro: any CentroDeRespaldos = CentroDeRespaldosDeIOS()) async {
        guard hasta > ahora, let actual = await centro.pendiente(identificador), !cancelados.contains(identificador),
              let contenido = actual.mutableCopy() as? UNMutableNotificationContent else { return }
        // El tipo lo dejó escrito `programar`. La hora nueva pasa por el mismo silencio de noche que la primera.
        guard let tipoRaw = contenido.userInfo[Interrupcion24.claveTipo] as? String, let tipo = TipoAviso24(rawValue: tipoRaw),
              let (fecha, interrupcion) = DecidirAviso24.programado(tipo, para: hasta, ajustes: Ajustes24Almacen.leer())
        else { return }
        Avisos24Envio.aplicar(interrupcion, tipo: tipo, a: contenido)
        await encolar(contenido, identificador: identificador, para: fecha, ahora: ahora, centro: centro)
        // Se guardó el gasto mientras iOS la volvía a programar.
        if cancelados.contains(identificador) { centro.quitarPendiente(identificador) }
    }

    private static func encolar(_ contenido: UNNotificationContent, identificador: String, para fecha: Date, ahora: Date,
                                centro: any CentroDeRespaldos) async {
        let espera = max(1, fecha.timeIntervalSince(ahora))
        let peticion = UNNotificationRequest(
            identifier: identificador, content: contenido,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: espera, repeats: false))
        do {
            try await centro.programar(peticion)
        } catch {
            #if DEBUG
            print("LiveActivities24Respaldo: Error programando: \(error)")
            #endif
        }
    }

    /// La tarjeta se usó: la notificación ya no hace falta.
    /// Y sale de Bandeja › Avisos, donde se apuntó al abrir la tarjeta: lo que avisaba ya está resuelto.
    static func cancelar(identificador: String, centro: any CentroDeRespaldos = CentroDeRespaldosDeIOS()) {
        cancelados.insert(identificador)
        centro.quitarPendiente(identificador)
        Avisos24Envio.descartar(identificador)
    }
}

// MARK: - El contexto de la app

@MainActor
enum LiveActivities24Contexto {
    /// El contexto de la app si ya arrancó. Un botón de la tarjeta corre en el proceso de la app: si estaba suspendida,
    /// su contexto sigue ahí; si iOS la había cerrado, no hay y la acción espera en el App Group. Nunca se abre un
    /// segundo contenedor (ticket `applepay-shortcut-warm-launch-empty-data`).
    static var actual: ModelContext? {
        guard AppBootstrapper.shared.isInitialized else { return nil }
        // El del arranque, que se suelta en el cambio de almacén. El de los avisos de pagos solo se pone cuando esos
        // avisos se revisan, y con la app abierta podía faltar: «Guardar» esperaba al próximo pago (medido en XCUITest).
        return AppBootstrapper.shared.remoteChangeModelContext
    }
}

// MARK: - Lo que la Bandeja resuelve (card YAL-631)

/// Qué tarjetas son de unos borradores resueltos en la Bandeja. Pura: recibe los vínculos que la app ya apunta.
nonisolated enum LiveActivities24CierreBandejaLogica {

    struct Tarjetas: Equatable, Sendable {
        /// Referencias `applepay:<uuid>` de las tarjetas de Apple Pay.
        var applePay: Set<String> = []
        /// Ids de los borradores del correo (`mail:<id>` sin el prefijo).
        var correo: Set<String> = []
    }

    /// `vinculos`: entrada de la cola → claves de sus borradores (`VinculosDeAvisos.pendientes`). `correos`: id del
    /// borrador del correo → clave del borrador local (`AvisoBancoPush.Localizador`).
    static func tarjetas(deBorradores claves: Set<String>, vinculos: [String: [String]],
                         correos: [String: String]) -> Tarjetas {
        guard !claves.isEmpty else { return Tarjetas() }
        let apuntadas = vinculos.filter { $0.key.lowercased().hasPrefix("applepay:") }.values.flatMap { $0 } + correos.values
        let claves = conLasDeAntesDeLaNube(claves, apuntadas: Set(apuntadas))
        var resultado = Tarjetas()
        for (referencia, suyas) in vinculos
        where referencia.lowercased().hasPrefix("applepay:") && !claves.isDisjoint(with: suyas) {
            resultado.applePay.insert(referencia.lowercased())
        }
        for (id, clave) in correos where claves.contains(clave) {
            resultado.correo.insert(id.lowercased())
        }
        return resultado
    }

    /// Las claves, más las apuntadas de las que perdieron sus decimales en la nube. El servidor guarda la fecha del borrador
    /// en milisegundos: uno ya recortado, o uno que se unió en otro teléfono, trae otra clave que la que se apuntó con su
    /// tarjeta (YAL-833). Solo se busca por milisegundo la que no tiene pareja exacta y cae en un milisegundo justo; así
    /// dos pagos creados casi a la vez no se cierran la tarjeta el uno al otro.
    static func conLasDeAntesDeLaNube(_ claves: Set<String>, apuntadas: Set<String>) -> Set<String> {
        let recortadas = Set(claves.subtracting(apuntadas).compactMap(milisegundoJusto))
        guard !recortadas.isEmpty else { return claves }
        return claves.union(apuntadas.filter { apuntada in
            milisegundos(apuntada).flatMap { Int64(exactly: $0.rounded(.down)) }.map(recortadas.contains) ?? false
        })
    }

    private static func milisegundos(_ clave: String) -> Double? {
        creadoEn(claves: [clave]).map { $0.timeIntervalSince1970 * 1_000 }
    }

    /// El milisegundo de una clave cuya fecha no tiene nada por debajo de él (un microsegundo de margen), o `nil`.
    private static func milisegundoJusto(_ clave: String) -> Int64? {
        guard let ms = milisegundos(clave), abs(ms - ms.rounded()) < 0.001 else { return nil }
        return Int64(exactly: ms.rounded())
    }

    /// Lo que se le dice al servidor: solo acepta `guardado` o `editado` (`gateway/src/mail/liveactivityCorreo/rutas.ts`).
    /// Descartar o borrar cuenta como usarla en Yala: lo que importa es que no mande su aviso.
    static func resultadoParaElServidor(aprobado: Bool) -> String { aprobado ? "guardado" : "editado" }

    /// Se avisa al servidor si la tarjeta sigue en la lista de iOS o el borrador llegó hace poco (la tarjeta pudo
    /// quitarse a mano y el aviso del servidor sigue en camino). Más viejo, el servidor ya mandó lo suyo.
    static func avisarServidor(hayTarjeta: Bool, creadoEn: Date?, ahora: Date) -> Bool {
        if hayTarjeta { return true }
        guard let creadoEn else { return false }
        return ahora.timeIntervalSince(creadoEn) < 2 * LiveActivities24Logica.vidaSinUsar
    }

    /// De las tarjetas de unos borradores, las que se le dicen al servidor, por los dos lados: por Apple Pay evita la
    /// notificación única, que el servidor manda con el uuid del pago (YAL-716); por el correo, la suya. `enLista`: las
    /// que iOS aún tiene. `correos`: id del borrador del correo → cuándo se creó el borrador local.
    static func paraElServidor(_ tarjetas: Tarjetas, enLista: Tarjetas, vinculos: [String: [String]],
                               correos: [String: Date], ahora: Date) -> Tarjetas {
        let creadoPorPago = Dictionary(vinculos.map { ($0.key.lowercased(), creadoEn(claves: $0.value)) },
                                       uniquingKeysWith: { a, _ in a })
        let creadoPorCorreo = Dictionary(correos.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { a, _ in a })
        return Tarjetas(
            applePay: tarjetas.applePay.filter {
                avisarServidor(hayTarjeta: enLista.applePay.contains($0), creadoEn: creadoPorPago[$0] ?? nil, ahora: ahora)
            },
            correo: tarjetas.correo.filter {
                avisarServidor(hayTarjeta: enLista.correo.contains($0), creadoEn: creadoPorCorreo[$0], ahora: ahora)
            })
    }

    /// Cuándo se creó el más nuevo de estos borradores: la clave es su instante exacto (`ClaveBorrador`).
    static func creadoEn(claves: [String]) -> Date? {
        claves.compactMap { UInt64($0, radix: 16) }
            .map { Date(timeIntervalSinceReferenceDate: Double(bitPattern: $0)) }
            .max()
    }
}

/// Al aprobar, descartar o borrar un gasto en la Bandeja, sus tarjetas (Apple Pay y correo) se cierran, su notificación de
/// respaldo se cancela y el servidor se entera de que se usó, por el correo y por Apple Pay. Lo llaman `DraftService` y
/// «Es el mismo». Best-effort.
@MainActor
enum LiveActivities24CierreBandeja {

    static func cerrar(deBorradores claves: Set<String>, aprobado: Bool, ahora: Date = .now) {
        guard !claves.isEmpty else { return }
        let localizados = (UserDefaults.standard.dictionary(forKey: AvisoBancoPush.Localizador.key) as? [String: Double]
            ?? [:]).mapValues { Date(timeIntervalSinceReferenceDate: $0) }
        let vinculos = VinculosDeAvisos.pendientes()
        let tarjetas = LiveActivities24CierreBandejaLogica.tarjetas(
            deBorradores: claves, vinculos: vinculos,
            correos: localizados.mapValues { ClaveBorrador.de($0) })
        guard !tarjetas.applePay.isEmpty || !tarjetas.correo.isEmpty else { return }

        for referencia in tarjetas.applePay {
            LiveActivities24Respaldo.cancelar(identificador: NotificacionesQueSeLimpian.identificador(referencia: referencia))
        }
        for id in tarjetas.correo { PedidosTarjetaCorreo.retirar(id, en: LiveActivities24Correo.defaults) }
        let resultado = LiveActivities24CierreBandejaLogica.resultadoParaElServidor(aprobado: aprobado)
        Task { @MainActor in
            let delPago = Activity<TarjetaApplePayAtributos>.activities
                .filter { tarjetas.applePay.contains($0.attributes.referencia.lowercased()) }
            let correoPorReferencia = Dictionary(
                tarjetas.correo.map { (TarjetaBancoCorreoReferencia.de(mailDraftID: $0), $0) }, uniquingKeysWith: { a, _ in a })
            let delCorreo = Activity<TarjetaBancoCorreoAtributos>.activities
                .filter { correoPorReferencia[$0.attributes.referencia.lowercased()] != nil }
            // Antes de cerrarlas: cerradas, ya no están en la lista de iOS.
            let paraElServidor = LiveActivities24CierreBandejaLogica.paraElServidor(
                tarjetas,
                enLista: .init(applePay: Set(delPago.map { $0.attributes.referencia.lowercased() }),
                               correo: Set(delCorreo.compactMap { correoPorReferencia[$0.attributes.referencia.lowercased()] })),
                vinculos: vinculos, correos: localizados, ahora: ahora)

            // El lado de Apple Pay: sin esto el servidor manda la notificación única de un gasto ya resuelto (YAL-716).
            for referencia in paraElServidor.applePay {
                LiveActivities24ApplePay.avisarUsada(referencia: referencia, resultado: resultado)
            }
            for actividad in delPago { await LiveActivities24Gestor.cerrar(actividad) }
            for actividad in delCorreo where actividad.activityState != .ended && actividad.activityState != .dismissed {
                await LiveActivities24Gestor.cerrar(actividad)
            }
            guard puedeHablarConElServidor else { return }
            for id in paraElServidor.correo {
                _ = await BankEmailDraftService.makeClient()
                    .avisarTarjetaCorreo(.usada, ["draftId": id, "resultado": resultado])
            }
        }
    }

    /// El mismo criterio que `LiveActivities24Correo` (allí es privado y su archivo no entra en esta pieza).
    private static var puedeHablarConElServidor: Bool {
        #if DEBUG
        if UITestHooks.isActive { return false }
        #endif
        return ApplePayPendienteServidor.debeRegistrarAhora()
    }
}
