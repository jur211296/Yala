//
//  LiveActivities24Correo.swift
//  Yala
//
//  La tarjeta de un gasto que llega por el correo del banco (2.4, card YAL-561). La abre el SERVIDOR con un push de inicio,
//  también con Yala cerrada; a los 5 minutos la cambia por la notificación de siempre, que se aprueba con pulsación larga.
//
//  Lo que hace la app:
//  - **Registra el permiso de inicio** (`registrarInicio`): el token que da iOS, con los textos en el idioma de Yala. Lo
//    repite si cambian el token, el idioma, la mascota o la moneda, y cada semana (en el servidor caduca a los 60 días).
//    Por la misma ruta dice si las Live Activities están apagadas en Ajustes de iOS (YAL-819): entonces el servidor manda la
//    notificación de siempre en el acto, sin esperar 5 minutos a una tarjeta que iOS no enseña.
//  - **Manda el token de cada tarjeta abierta** (`seguir`), para que el servidor la pueda cerrar. Si no sale, lo guarda y lo
//    reintenta al volver a primer plano, al desbloquear o al arrancar (`PermisosCierreCorreo`, YAL-634).
//  - **Guarda desde la tarjeta** (`guardar`). El borrador puede no haber llegado al teléfono: lo trae y lo aprueba. Con
//    Yala cerrada no hay almacén, y el pedido espera en el App Group hasta que se abra.
//  - **Aprueba desde el aviso** (`aprobarDesdeElAviso`), por la misma cola que el del pago automático.
//
//  El contrato con el servidor: `docs/propuestas/live-activity-correo-banco/servidor.md`.
//

import ActivityKit
import CryptoKit
import Foundation
import SwiftData
import UIKit

// MARK: - Los pedidos de «Guardar» que esperan a que Yala se abra

nonisolated enum PedidosTarjetaCorreo {
    static let clave = "liveActivities24.correo.guardar"
    /// Pasada una semana, guardar ya no es lo que la persona espera: el gasto sigue en la Bandeja.
    static let caducidad: TimeInterval = 7 * 24 * 3600

    static func pendientes(en defaults: UserDefaults?, ahora: Date = .now) -> [String] {
        crudo(defaults).filter { ahora.timeIntervalSince1970 - $0.value < caducidad }.keys.sorted()
    }

    static func pedir(_ mailDraftID: String, en defaults: UserDefaults?, ahora: Date = .now) {
        var mapa = crudo(defaults).filter { ahora.timeIntervalSince1970 - $0.value < caducidad }
        mapa[mailDraftID.lowercased()] = ahora.timeIntervalSince1970
        defaults?.set(mapa, forKey: clave)
    }

    static func retirar(_ mailDraftID: String, en defaults: UserDefaults?) {
        var mapa = crudo(defaults)
        guard mapa.removeValue(forKey: mailDraftID.lowercased()) != nil else { return }
        defaults?.set(mapa, forKey: clave)
    }

    static func borrarTodo(en defaults: UserDefaults?) { defaults?.removeObject(forKey: clave) }

    private static func crudo(_ defaults: UserDefaults?) -> [String: Double] {
        defaults?.dictionary(forKey: clave) as? [String: Double] ?? [:]
    }
}

// MARK: - Los permisos de cierre que aún no llegaron al servidor

/// El token de cada tarjeta abierta (`seguir`) es lo único con lo que el servidor puede cerrarla (YAL-634). Se guarda
/// antes de mandarlo y se quita cuando el servidor contesta que sí: si el envío falla, o Yala se cierra a mitad, queda
/// aquí y se reintenta en la siguiente ocasión (`LiveActivities24Correo.reintentarPermisosCierre`). De lo ya enviado
/// solo se guarda su resumen, para no mandarlo dos veces.
nonisolated enum PermisosCierreCorreo {
    static let clavePendientes = "liveActivities24.correo.cierrePendiente"
    static let claveEnviados = "liveActivities24.correo.cierreEnviado"
    /// La tarjeta vive como mucho 8 h; pasado un día, el permiso ya no sirve.
    static let caducidad: TimeInterval = 24 * 3600

    struct Pendiente: Equatable {
        let mailDraftID: String
        let token: String
        let sandbox: Bool
        let guardadoEn: Date
    }

    /// Lo que falta por mandar, sin lo caducado.
    static func pendientes(en defaults: UserDefaults?, ahora: Date = .now) -> [Pendiente] {
        crudo(defaults, clavePendientes).compactMap { id, valor -> Pendiente? in
            guard let dicc = valor as? [String: Any], let token = dicc["token"] as? String,
                  let en = dicc["en"] as? Double, ahora.timeIntervalSince1970 - en < caducidad else { return nil }
            return Pendiente(mailDraftID: id, token: token, sandbox: dicc["sandbox"] as? Bool ?? false,
                             guardadoEn: Date(timeIntervalSince1970: en))
        }.sorted { $0.mailDraftID < $1.mailDraftID }
    }

    /// Un token nuevo de la misma tarjeta reemplaza al anterior: el servidor solo necesita el último.
    static func guardar(_ id: String, token: String, sandbox: Bool, en defaults: UserDefaults?, ahora: Date = .now) {
        var mapa = crudo(defaults, clavePendientes)
        mapa[id.lowercased()] = ["token": token, "sandbox": sandbox, "en": ahora.timeIntervalSince1970] as [String: Any]
        defaults?.set(mapa, forKey: clavePendientes)
    }

    /// Lo quita solo si sigue siendo ese token: uno más nuevo, llegado mientras tanto, se queda para el próximo envío.
    static func quitar(_ id: String, siEs token: String? = nil, en defaults: UserDefaults?) {
        var mapa = crudo(defaults, clavePendientes)
        let clave = id.lowercased()
        guard let actual = mapa[clave] else { return }
        if let token, (actual as? [String: Any])?["token"] as? String != token { return }
        mapa.removeValue(forKey: clave)
        defaults?.set(mapa, forKey: clavePendientes)
    }

    /// Fuera lo que pasó de un día, en lo pendiente y en lo enviado.
    static func descartarCaducados(en defaults: UserDefaults?, ahora: Date = .now) {
        let vigentes = Set(pendientes(en: defaults, ahora: ahora).map(\.mailDraftID))
        let mapa = crudo(defaults, clavePendientes)
        if mapa.keys.contains(where: { !vigentes.contains($0) }) {
            defaults?.set(mapa.filter { vigentes.contains($0.key) }, forKey: clavePendientes)
        }
        let enviados = crudo(defaults, claveEnviados)
        let enviadosVigentes = enviados.filter { entrada in
            guard let en = (entrada.value as? [String: Any])?["en"] as? Double else { return false }
            return ahora.timeIntervalSince1970 - en < caducidad
        }
        if enviadosVigentes.count != enviados.count { defaults?.set(enviadosVigentes, forKey: claveEnviados) }
    }

    static func yaEnviado(_ id: String, token: String, en defaults: UserDefaults?, ahora: Date = .now) -> Bool {
        guard let dicc = crudo(defaults, claveEnviados)[id.lowercased()] as? [String: Any],
              let en = dicc["en"] as? Double, ahora.timeIntervalSince1970 - en < caducidad else { return false }
        return dicc["resumen"] as? String == resumen(token)
    }

    static func marcarEnviado(_ id: String, token: String, en defaults: UserDefaults?, ahora: Date = .now) {
        var mapa = crudo(defaults, claveEnviados)
        mapa[id.lowercased()] = ["resumen": resumen(token), "en": ahora.timeIntervalSince1970] as [String: Any]
        defaults?.set(mapa, forKey: claveEnviados)
    }

    static func borrarTodo(en defaults: UserDefaults?) {
        defaults?.removeObject(forKey: clavePendientes)
        defaults?.removeObject(forKey: claveEnviados)
    }

    private static func resumen(_ token: String) -> String {
        SHA256.hash(data: Data(token.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func crudo(_ defaults: UserDefaults?, _ clave: String) -> [String: Any] {
        defaults?.dictionary(forKey: clave) ?? [:]
    }
}

@MainActor
enum LiveActivities24Correo {

    nonisolated static var defaults: UserDefaults? { ApplePayPendingStore.appGroupDefaults }

    static func tarjeta(_ referencia: String) -> Activity<TarjetaBancoCorreoAtributos>? {
        Activity<TarjetaBancoCorreoAtributos>.activities.first {
            $0.attributes.referencia.lowercased() == referencia.lowercased()
                && $0.activityState != .ended && $0.activityState != .dismissed
        }
    }

    // MARK: Guardar

    /// Cómo terminó «Guardar».
    enum Desenlace: Equatable {
        case guardado
        /// Le falta algo, pide su formulario o parece repetido: se aprueba en Yala.
        case faltaAlgo
        /// Ya no está en la Bandeja: se aprobó, se descartó o se unió a otro gasto.
        case resuelto
    }

    /// «Guardar» de la tarjeta. Corre en el proceso de Yala, aunque esté cerrada.
    static func guardar(referencia: String) async {
        guard let id = TarjetaBancoCorreoReferencia.mailDraftID(referencia) else { return }
        let actividad = tarjeta(referencia)
        let completo = actividad.map { traeTodo($0.content.state) } ?? false
        let desenlace = await guardar(mailDraftID: id, completo: completo, context: LiveActivities24Contexto.actual)
        if let actividad {
            await LiveActivities24Gestor.actualizar(
                actividad, estado: estado(actividad.content.state, tras: desenlace, referencia: referencia),
                terminado: desenlace != .faltaAlgo)
        }
        guard desenlace == .guardado else { return }
        // Antes que el ciclo de la nube: el servidor manda el aviso a los 5 minutos si nadie le dice que ya se usó.
        await avisarUsada(id, resultado: "guardado")
        if LiveActivities24Contexto.actual != nil, let runtime = CloudSyncRuntime.shared {
            // El registro sube ya, para que los demás teléfonos no lo enseñen pendiente.
            await EsperaAcotada.comoMucho(segundos: 6) { _ = await runtime.cicloDesdeAviso() }
        }
    }

    /// Lo que decide «Guardar», sin la tarjeta. `traer` va a la cola del correo si el borrador aún no está.
    static func guardar(
        mailDraftID id: String, completo: Bool, context: ModelContext?, defaults: UserDefaults? = Self.defaults,
        traer: (@MainActor (ModelContext) async -> Void)? = nil
    ) async -> Desenlace {
        if let context {
            var estado = BorradorDeAvisoBanco.estado(mailDraftID: id, in: context)
            if estado == .noLlego {
                if let traer { await traer(context) } else { await traerLaCola(context) }
                estado = BorradorDeAvisoBanco.estado(mailDraftID: id, in: context)
            }
            switch estado {
            case .pendiente(let borrador): return aprobar(borrador, context: context) ? .guardado : .faltaAlgo
            case .resuelto: return .resuelto
            // `nil`: la Bandeja no se dejó leer. Como si no hubiera llegado: no se adivina.
            case .noLlego, nil: break
            }
        }
        // Sin Yala arrancada, o sin red para traerlo. La tarjeta solo dice «guardado» si enseñaba cuenta y categoría.
        guard completo else { return .faltaAlgo }
        PedidosTarjetaCorreo.pedir(id, en: defaults)
        return .guardado
    }

    /// La tarjeta traía su cuenta y su categoría: ninguna píldora pide elegir.
    nonisolated static func traeTodo(_ estado: TarjetaVivaEstado) -> Bool {
        estado.pildoras.count >= 2 && !estado.pildoras.contains { $0.tono == .saber }
    }

    private static func traerLaCola(_ context: ModelContext) async {
        if await BankEmailDraftService.syncFromPush(context: context) > 0 {
            AppBootstrapper.shared.sessionState.incrementDataVersion()
        }
    }

    private static func aprobar(_ id: PersistentIdentifier, context: ModelContext) -> Bool {
        guard !StorageModePersistence.isSignOutWipeArmed(), let draft = context.model(for: id) as? InboxDraft
        else { return false }
        // Posible repetido: como al deslizar, no se guarda sin que la persona lo vea.
        do {
            if try InboxDuplicateCheck.possibleDuplicate(of: draft, in: context) != nil { return false }
        } catch {
            #if DEBUG
            print("LiveActivities24Correo: Error buscando repetidos: \(error)")
            #endif
        }
        guard draft.account?.isArchived != true else { return false }
        return LiveActivities24ApplePay.aprobar(draft, cuentaID: nil, subcategoriaID: nil, context: context)
    }

    /// Lo que enseña la tarjeta después de «Guardar», a partir de lo que ya enseñaba.
    static func estado(_ antes: TarjetaVivaEstado, tras desenlace: Desenlace, referencia: String) -> TarjetaVivaEstado {
        typealias T = LiveActivities24Texto
        var estado = antes
        switch desenlace {
        case .guardado, .resuelto:
            let guardado = desenlace == .guardado
            estado.titulo = guardado ? T.ApplePay.guardadoTitulo : AvisosAprobar24Text.resueltoTitulo
            estado.detalle = guardado
                ? ([antes.cifra, antes.detalle] + antes.pildoras.filter { $0.tono != .saber }.map(\.texto))
                    .filter { !$0.isEmpty }.joined(separator: " · ")
                : AvisosAprobar24Text.resueltoDetalle(antes.detalle)
            estado.icono = guardado ? "checkmark.circle.fill" : "tray.fill"
            estado.tono = guardado ? .hecho : .saber
            estado.cifra = ""
            estado.pildoras = []
            estado.botones = []
            estado.compacto = "✓"
            estado.terminado = true
            estado.enlace = "\(WidgetURLHelper.urlScheme)://inbox"
        case .faltaAlgo:
            estado.tono = .saber
            estado.botones = [TarjetaVivaBoton(titulo: T.Boton.completar, accion: .abrir, principal: true,
                                               enlace: antes.enlace, etiquetaAccesible: T.Accesible.completar)]
        }
        estado.resumenAccesible = ([estado.titulo, estado.cifra, estado.detalle] + estado.pildoras.map(\.texto))
            .filter { !$0.isEmpty }.joined(separator: ", ")
        return estado
    }

    /// Lo que se pidió guardar con Yala cerrada. Lo que aún no llegó espera a la próxima; lo que no se puede guardar solo
    /// se queda en la Bandeja. Devuelve si guardó algo.
    @discardableResult
    static func cumplirPendientes(context: ModelContext, defaults: UserDefaults? = Self.defaults) -> Bool {
        var guardo = false
        for id in PedidosTarjetaCorreo.pendientes(en: defaults) {
            switch BorradorDeAvisoBanco.estado(mailDraftID: id, in: context) {
            case .pendiente(let borrador): if aprobar(borrador, context: context) { guardo = true }
            case .resuelto: break
            case .noLlego, nil: continue
            }
            PedidosTarjetaCorreo.retirar(id, en: defaults)
        }
        return guardo
    }

    /// «Editar» o tocar la tarjeta: Yala se abre en el borrador, así que la tarjeta se va y no llega el aviso.
    static func alTocar(respaldo: String) {
        guard let id = TarjetaBancoCorreoReferencia.mailDraftID(respaldo) else { return }
        PedidosTarjetaCorreo.retirar(id, en: defaults)
        Task { @MainActor in
            if let actividad = tarjeta(respaldo) { await LiveActivities24Gestor.cerrar(actividad) }
            await avisarUsada(id, resultado: "editado")
        }
    }

    private static func avisarUsada(_ id: String, resultado: String) async {
        guard puedeHablarConElServidor else { return }
        _ = await BankEmailDraftService.makeClient().avisarTarjetaCorreo(.usada, ["draftId": id, "resultado": resultado])
    }

    // MARK: El aviso con pulsación larga

    /// «Aprobar» del aviso. Sin almacén, o si el borrador no llegó, lo elegido se queda en la cola.
    static func aprobarDesdeElAviso(mailDraftID id: String) async {
        let clave = TarjetaBancoCorreoReferencia.de(mailDraftID: id)
        if Avisos24AprobarAlmacen.decision(para: clave) == nil {
            // El botón se pulsó sin abrir la vista (en el reloj): vale lo que el borrador ya trae.
            Avisos24AprobarAlmacen.encolar(.init(clave: clave, cuentaID: nil, subcategoriaID: nil, accion: .aprobar))
        }
        guard let context = Avisos24AprobarCola.contexto() else { return }
        if BorradorDeAvisoBanco.estado(mailDraftID: id, in: context) == .noLlego { await traerLaCola(context) }
        guard let local = adoptar(clave: clave, context: context) else { return }
        await Avisos24PagoAutomatico.aprobar(clave: local)
        if let runtime = CloudSyncRuntime.shared {
            await EsperaAcotada.comoMucho(segundos: 6) { _ = await runtime.cicloDesdeAviso() }
        }
    }

    /// La cola con las claves del correo cambiadas por las de sus borradores. Fuera quedan las que aún no llegaron (siguen
    /// en el almacén) y las caducadas o resueltas (se retiran). `pendientes` es lo que hay ahora en la Bandeja: un borrador
    /// recién creado que no esté ahí espera a la vuelta siguiente, para que `plan` no lo dé por resuelto.
    static func traducir(_ cola: [Avisos24AprobarDecision], pendientes: Set<String>, ahora: Date = .now)
        -> [Avisos24AprobarDecision]
    {
        guard cola.contains(where: { FichaCorreoBanco.esDelCorreo(clave: $0.clave) }) else { return cola }
        let context = Avisos24AprobarCola.contexto()
        for decision in cola where FichaCorreoBanco.esDelCorreo(clave: decision.clave) {
            if ahora.timeIntervalSince(decision.creada) > Avisos24AprobarLogica.caducidad {
                Avisos24AprobarAlmacen.quitar(ids: [decision.id])
            } else if let context {
                adoptar(clave: decision.clave, context: context, soloSi: pendientes)
            }
        }
        return Avisos24AprobarAlmacen.cola().filter { !FichaCorreoBanco.esDelCorreo(clave: $0.clave) }
    }

    /// Pasa la decisión `mail:<id>` a la clave del borrador local y la devuelve. `nil` si no llegó o ya se resolvió.
    @discardableResult
    private static func adoptar(clave: String, context: ModelContext, soloSi pendientes: Set<String>? = nil) -> String? {
        guard var decision = Avisos24AprobarAlmacen.decision(para: clave),
              let id = TarjetaBancoCorreoReferencia.mailDraftID(clave) else { return nil }
        switch BorradorDeAvisoBanco.estado(mailDraftID: id, in: context) {
        case .noLlego, nil: return nil
        case .resuelto:
            Avisos24AprobarAlmacen.quitar(ids: [decision.id])
            Avisos24AprobarAlmacen.marcarResueltos([clave])
            return nil
        case .pendiente(let borrador):
            guard let draft = context.model(for: borrador) as? InboxDraft else { return nil }
            let local = ClaveBorrador.de(draft.createdAt)
            if let pendientes, !pendientes.contains(local) { return nil }
            Avisos24AprobarAlmacen.quitar(ids: [decision.id])
            decision.clave = local
            Avisos24AprobarAlmacen.encolar(decision)
            return local
        }
    }

    /// «Cambiar en Yala» u «Otra…»: el borrador se abre con lo que se eligió en el aviso.
    static func alAbrirBorrador(mailDraftID id: String) {
        guard let context = Avisos24AprobarCola.contexto(),
              let local = adoptar(clave: TarjetaBancoCorreoReferencia.de(mailDraftID: id), context: context) else { return }
        Avisos24AprobarCola.alAbrirBorrador(clave: local)
    }

    /// Deja en el App Group lo que la extensión necesita para la ficha. Al irse a segundo plano: es lo último que vio.
    static func apuntarOpciones(context: ModelContext) {
        guard !StorageModePersistence.isSignOutWipeArmed() else { return }
        guard BankEmailSetupStore.isSetUp() else {
            FichaCorreoBancoAlmacen.borrar()
            return
        }
        FichaCorreoBancoAlmacen.escribir(Avisos24AprobarFichas.opcionesDelCorreo(context: context))
    }

    // MARK: Los tokens

    private static var escuchando = false
    private static var tokenDeInicio: String?
    private static var seguidas: Set<String> = []
    private static var registrando = false
    /// Algo cambió mientras salía un registro: al terminar se mira otra vez.
    private static var repetirRegistro = false
    static let claveFirma = "liveActivities24.correo.firmaInicio"
    static let claveFirmaEn = "liveActivities24.correo.firmaInicioEn"
    /// El servidor lo olvida a los 60 días; se renueva mucho antes.
    nonisolated static let renovarCada: TimeInterval = 7 * 24 * 3600

    private static var puedeHablarConElServidor: Bool {
        #if DEBUG
        if UITestHooks.isActive { return false }
        #endif
        return ApplePayPendienteServidor.debeRegistrarAhora()
    }

    /// Una vez por proceso, al arrancar: iOS despierta a Yala en segundo plano cuando el servidor abre una tarjeta, y solo
    /// en ese rato da su token.
    static func escuchar() {
        guard !escuchando else { return }
        escuchando = true
        Task { @MainActor in
            for await token in Activity<TarjetaBancoCorreoAtributos>.pushToStartTokenUpdates {
                tokenDeInicio = LiveActivities24PushToken.hex(token)
                await registrarInicio()
            }
        }
        // Apagar o encender las Live Activities en Ajustes de iOS (YAL-819). Con Yala suspendida, iOS lo entrega al volver a
        // correr; la vuelta a primer plano lo comprueba igual (`AppBootstrapper`).
        Task { @MainActor in
            let permiso = ActivityAuthorizationInfo()
            await observarPermiso(permiso.activityEnablementUpdates) { await registrarInicio() }
        }
        Task { @MainActor in
            for await actividad in Activity<TarjetaBancoCorreoAtributos>.activityUpdates { seguir(actividad) }
        }
        for actividad in Activity<TarjetaBancoCorreoAtributos>.activities { seguir(actividad) }
        // El permiso de cierre que no salió se reintenta al arrancar, al volver a primer plano y al desbloquear: con el
        // iPhone bloqueado el envío puede fallar (YAL-634).
        Task { @MainActor in await reintentarPermisosCierre() }
        for nombre in [UIApplication.didBecomeActiveNotification, UIApplication.protectedDataDidBecomeAvailableNotification] {
            Task { @MainActor in
                for await _ in NotificationCenter.default.notifications(named: nombre).map({ _ in () }) {
                    await reintentarPermisosCierre()
                }
            }
        }
        Task { @MainActor in
            for await _ in NotificationCenter.default.notifications(named: .languageDidChange).map({ _ in () }) {
                await registrarInicio()
            }
        }
    }

    private static func seguir(_ actividad: Activity<TarjetaBancoCorreoAtributos>) {
        guard let id = TarjetaBancoCorreoReferencia.mailDraftID(actividad.attributes.referencia),
              seguidas.insert(actividad.id).inserted else { return }
        Task { @MainActor in
            for await token in actividad.pushTokenUpdates {
                await mandarPermisoCierre(mailDraftID: id, token: LiveActivities24PushToken.hex(token),
                                          sandbox: LiveActivities24PushToken.esSandbox)
            }
        }
    }

    // MARK: El permiso de cierre, con reintento (YAL-634)

    /// Los borradores cuyo permiso está saliendo ahora: un segundo envío del mismo espera a que termine el primero.
    private static var enviandoCierre: Set<String> = []

    /// Un token nuevo de una tarjeta: se guarda primero y se manda después. Si ya se mandó bien, no se repite.
    static func mandarPermisoCierre(
        mailDraftID id: String, token: String, sandbox: Bool, defaults: UserDefaults? = Self.defaults,
        ahora: Date = .now, puedeEnviar: Bool? = nil,
        viva: @MainActor (String) -> Bool = { tarjeta(TarjetaBancoCorreoReferencia.de(mailDraftID: $0)) != nil },
        enviar: (String, String, Bool) async -> Bool? = enviarAlServidor
    ) async {
        guard !PermisosCierreCorreo.yaEnviado(id, token: token, en: defaults, ahora: ahora) else { return }
        PermisosCierreCorreo.guardar(id, token: token, sandbox: sandbox, en: defaults, ahora: ahora)
        await reintentarPermisosCierre(defaults: defaults, ahora: ahora, puedeEnviar: puedeEnviar, viva: viva,
                                       enviar: enviar)
    }

    /// Manda lo que quedó pendiente. Lo caducado o de una tarjeta que ya no está se descarta; lo que vuelve a fallar se
    /// queda para la próxima. Lo llaman el arranque, la vuelta a primer plano, el desbloqueo y cada token nuevo.
    static func reintentarPermisosCierre(
        defaults: UserDefaults? = Self.defaults, ahora: Date = .now, puedeEnviar: Bool? = nil,
        viva: @MainActor (String) -> Bool = { tarjeta(TarjetaBancoCorreoReferencia.de(mailDraftID: $0)) != nil },
        enviar: (String, String, Bool) async -> Bool? = enviarAlServidor
    ) async {
        PermisosCierreCorreo.descartarCaducados(en: defaults, ahora: ahora)
        for pendiente in PermisosCierreCorreo.pendientes(en: defaults, ahora: ahora) {
            let id = pendiente.mailDraftID
            guard viva(id) else {
                PermisosCierreCorreo.quitar(id, en: defaults)
                continue
            }
            guard puedeEnviar ?? puedeHablarConElServidor else { return }
            guard enviandoCierre.insert(id).inserted else { continue }
            defer { enviandoCierre.remove(id) }
            var enCurso: PermisosCierreCorreo.Pendiente? = pendiente
            // Si mientras salía llegó un token más nuevo, se manda también: el servidor necesita el último.
            while let actual = enCurso {
                guard await enviar(id, actual.token, actual.sandbox) == true else { break }
                PermisosCierreCorreo.quitar(id, siEs: actual.token, en: defaults)
                PermisosCierreCorreo.marcarEnviado(id, token: actual.token, en: defaults, ahora: ahora)
                enCurso = PermisosCierreCorreo.pendientes(en: defaults, ahora: ahora).first { $0.mailDraftID == id }
            }
        }
    }

    static func enviarAlServidor(_ id: String, _ token: String, _ sandbox: Bool) async -> Bool? {
        await BankEmailDraftService.makeClient().avisarTarjetaCorreo(
            .actividad, ["draftId": id, "token": token, "sandbox": sandbox])
    }

    /// Manda el permiso de inicio si hace falta. Lo llaman el token nuevo, el cambio de idioma y la vuelta a primer plano
    /// (que recoge los de la mascota y la moneda, y el correo recién conectado).
    ///
    /// Con las Live Activities apagadas manda `activas: false` (YAL-819), aunque iOS no dé token de inicio: al servidor le
    /// basta el de notificaciones. El estado va en la firma: cada cambio se manda una vez, y si no sale, a la siguiente ocasión.
    static func registrarInicio(
        ahora: Date = .now, defaults: UserDefaults = .standard, puedeEnviar: Bool? = nil,
        habilitadas: @MainActor () -> Bool = { LiveActivities24Gestor.habilitadas },
        tokenDeTarjeta: @MainActor () -> String? = { tokenDeInicio ?? tokenGuardadoPorIOS },
        tokenDeAviso: @MainActor () -> String? = { PushTokenRegistrar.shared.storedToken },
        enviar: @MainActor ([String: Any]) async -> Bool? = {
            await BankEmailDraftService.makeClient().avisarTarjetaCorreo(.inicio, $0)
        }
    ) async {
        guard !registrando else {
            repetirRegistro = true
            return
        }
        guard puedeEnviar ?? puedeHablarConElServidor else { return }
        registrando = true
        defer { registrando = false }
        repeat {
            repetirRegistro = false
            await registrarUnaVez(ahora: ahora, defaults: defaults, activas: habilitadas(), token: tokenDeTarjeta(),
                                  tokenAviso: tokenDeAviso(), enviar: enviar)
        } while repetirRegistro
    }

    private static func registrarUnaVez(
        ahora: Date, defaults: UserDefaults, activas: Bool, token: String?, tokenAviso: String?,
        enviar: @MainActor ([String: Any]) async -> Bool?
    ) async {
        // Encendidas, sin token no hay con qué abrir la tarjeta; apagadas, basta con que se sepa qué teléfono es.
        guard token != nil || (!activas && tokenAviso?.isEmpty == false) else { return }
        let cuerpo = cuerpoDeInicio(token: token, sandbox: LiveActivities24PushToken.esSandbox,
                                    mascota: TarjetaVivaMascota.visibleEnLaApp(), moneda: CurrencyDefaults.currentPreferred,
                                    resolution: LanguageManager.resolved, activas: activas, tokenAviso: tokenAviso)
        guard let firma = firma(cuerpo), tocaRegistrar(
            firma: firma, anterior: defaults.string(forKey: claveFirma),
            anteriorEn: defaults.object(forKey: claveFirmaEn) as? Date, ahora: ahora) else { return }
        guard await enviar(cuerpo) == true else { return }
        defaults.set(firma, forKey: claveFirma)
        defaults.set(ahora, forKey: claveFirmaEn)
    }

    /// Un registro por cada cambio que entrega iOS. Si el estado no cambió, la firma es la misma y no se manda nada.
    static func observarPermiso<Cambios: AsyncSequence>(
        _ cambios: Cambios, alCambiar: @MainActor () async -> Void
    ) async where Cambios.Element == Bool, Cambios.Failure == Never {
        for await _ in cambios { await alCambiar() }
    }

    private static var tokenGuardadoPorIOS: String? {
        Activity<TarjetaBancoCorreoAtributos>.pushToStartToken.map(LiveActivities24PushToken.hex)
    }

    /// - Parameter localeNumeros: la región de los números del iPhone (YAL-600). El servidor arma con ella la cifra y el
    ///   monto corto de la isla, con los separadores de Apple Pay (`montoCompacto` usa `Locale.current`). Va en la firma:
    ///   cambiar la región en Ajustes vuelve a registrar en la siguiente vuelta a primer plano.
    /// - Parameters:
    ///   - silencio: las horas de silencio de este teléfono (YAL-654). El servidor no conoce el silencio y abría la tarjeta
    ///     de noche, cuando la de Apple Pay no se abre: con esto, dentro de esas horas no la abre y el aviso sale sin sonar.
    ///     Va en la firma, así que cambiarlo en Ajustes vuelve a registrar en la siguiente vuelta a primer plano.
    ///   - huso: el huso del iPhone (IANA): el servidor mira la hora en él. Cambiar de huso también vuelve a registrar.
    ///   - activas: si las Live Activities están encendidas para Yala en Ajustes de iOS (YAL-819).
    ///   - tokenAviso: el token de notificaciones de este iPhone, para que el servidor sepa a cuál avisar en el acto.
    static func cuerpoDeInicio(token: String?, sandbox: Bool, mascota: Bool, moneda: String,
                               resolution: LocaleResolution,
                               localeNumeros: String = Locale.current.identifier,
                               silencio: Silencio24 = Ajustes24Almacen.leer().silencio,
                               huso: String = TimeZone.current.identifier,
                               activas: Bool = true, tokenAviso: String? = nil) -> [String: Any] {
        var plantilla: [String: Any] = LiveActivities24CorreoTextos.plantilla(resolution: resolution)
        plantilla["mascota"] = mascota
        plantilla["monedaPrincipal"] = moneda
        plantilla["localeNumeros"] = localeNumeros
        var cuerpo: [String: Any] = ["sandbox": sandbox, "plantilla": plantilla, "activas": activas,
                                     "silencio": cuerpoDeSilencio(silencio, huso: huso)]
        if let token { cuerpo["token"] = token }
        if let tokenAviso, !tokenAviso.isEmpty { cuerpo["tokenAviso"] = tokenAviso }
        return cuerpo
    }

    /// El silencio con los nombres que lee el servidor (`parseSilencio` en `gateway/src/mail/liveactivityCorreo/guardado.ts`).
    nonisolated static func cuerpoDeSilencio(_ silencio: Silencio24, huso: String) -> [String: Any] {
        ["encendido": silencio.encendido, "desde": silencio.desde, "hasta": silencio.hasta, "huso": huso]
    }

    nonisolated static func tocaRegistrar(firma: String, anterior: String?, anteriorEn: Date?, ahora: Date) -> Bool {
        guard firma == anterior, let anteriorEn else { return true }
        return ahora.timeIntervalSince(anteriorEn) >= renovarCada
    }

    /// Resumen de lo último que se registró: así no se guarda el token.
    nonisolated static func firma(_ cuerpo: [String: Any]) -> String? {
        do {
            let data = try JSONSerialization.data(withJSONObject: cuerpo, options: [.sortedKeys])
            return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        } catch {
            #if DEBUG
            print("LiveActivities24Correo: Error: \(error)")
            #endif
            return nil
        }
    }

    /// Al irse la cuenta: ni pedidos, ni nombres de cuentas, ni la firma (la cuenta siguiente registra la suya).
    static func borrarTodo() {
        PedidosTarjetaCorreo.borrarTodo(en: defaults)
        PermisosCierreCorreo.borrarTodo(en: defaults)
        UnionApplePayCorreo.borrarTodo(en: defaults)
        FichaCorreoBancoAlmacen.borrar()
        UserDefaults.standard.removeObject(forKey: claveFirma)
        UserDefaults.standard.removeObject(forKey: claveFirmaEn)
        Task { @MainActor in
            for actividad in Activity<TarjetaBancoCorreoAtributos>.activities { await LiveActivities24Gestor.cerrar(actividad) }
        }
    }
}

// MARK: - Apple Pay completa la tarjeta del correo (YAL-646)

/// El correo del banco llegó primero y su tarjeta sigue en pantalla; después llega el pago de Apple Pay del mismo gasto
/// (caso Granja Azul). No se abre otra tarjeta: la del correo se completa con la marca de Apple Pay y deja un solo botón,
/// «Aprobar en Yala» (decisión 1B del 21-dic-2026). Los 5 minutos siguen contando desde que se abrió la del correo
/// (decisión 2A) y la notificación es la que manda el servidor al vencer: el pago no programa la suya.
///
/// Por qué solo «Aprobar en Yala»: el pago entra a la Bandeja como un borrador más. «Guardar» aprobaría el del correo y
/// dejaría el de Apple Pay pendiente, que es el gasto doble. En la Bandeja los dos se ven unidos.
///
/// Qué tarjeta es la pareja: la regla de gemelas de la pieza P3 (`LiveActivities24TarjetaGemela.gemela`). En este instante
/// el pago acaba de entrar en la cola y aún no tiene borrador, así que no hay borrador compartido que mirar: decide la regla
/// fuerte (mismo importe, misma moneda dicha en las dos, comercio parecido), uno a uno. Cuentan también las tarjetas de
/// Apple Pay que ya están en pantalla: si otra casa con el mismo correo, hay duda y el pago abre la suya como siempre.
enum UnionApplePayCorreo {
    static let clave = "liveActivities24.correo.conApplePay"
    /// Una tarjeta del correo vive 5 minutos; pasada una hora, el apunte ya no protege nada.
    static let caducidad: TimeInterval = 3600
    /// La marca de que hubo Apple Pay. Es el nombre de la marca, igual en todos los idiomas.
    static let marcaApplePay = "Apple Pay"

    typealias G = LiveActivities24TarjetaGemela

    /// La referencia de la tarjeta del correo que completa este pago, o `nil` (no hay, o hay duda). `unidas`: las tarjetas
    /// del correo que ya completó otro pago, que no cuentan.
    static func tarjetaDelCorreo(para pago: G.ApplePay, enPantalla applePays: [G.ApplePay], correos: [G.Correo],
                                 unidas: Set<String>) -> String? {
        let libres = correos.filter { !unidas.contains($0.referencia.lowercased()) }
        guard !libres.isEmpty, pago.importe != nil else { return nil }
        let todos = applePays.filter { $0.referencia.lowercased() != pago.referencia.lowercased() } + [pago]
        return G.gemela(de: pago.referencia, applePays: todos, correos: libres) { _, _ in .noSe }
    }

    /// La tarjeta del correo, completada: lo que ya enseñaba (monto, comercio limpio, cuenta y categoría del correo), la
    /// marca de Apple Pay y solo «Aprobar en Yala», que abre ese gasto en la Bandeja.
    static func estado(_ antes: TarjetaVivaEstado) -> TarjetaVivaEstado {
        typealias T = LiveActivities24Texto
        var estado = antes
        if !estado.pildoras.contains(where: { $0.texto == marcaApplePay }) {
            estado.pildoras.append(TarjetaVivaPildora(texto: marcaApplePay, tono: nil))
        }
        estado.botones = [TarjetaVivaBoton(titulo: T.Boton.completar, accion: .abrir, principal: true,
                                           enlace: antes.enlace, etiquetaAccesible: T.Accesible.completar)]
        estado.resumenAccesible = ([estado.titulo, estado.cifra, estado.detalle] + estado.pildoras.map(\.texto))
            .filter { !$0.isEmpty }.joined(separator: ", ")
        return estado
    }

    /// El contenido nuevo de la tarjeta, con la MISMA hora de retiro que ya tenía (decisión 2A).
    static func contenido(_ antes: ActivityContent<TarjetaVivaEstado>) -> ActivityContent<TarjetaVivaEstado> {
        ActivityContent(state: estado(antes.state), staleDate: antes.staleDate, relevanceScore: 50)
    }

    /// Una tarjeta del correo que sigue viva: activa, sin resultado y sin pasar su hora de retiro.
    static func viva(activa: Bool, terminado: Bool, staleDate: Date?, ahora: Date) -> Bool {
        guard activa, !terminado else { return false }
        return staleDate.map { $0 > ahora } ?? true
    }

    // MARK: Lo apuntado (App Group)

    /// Las tarjetas del correo ya completadas por un pago (referencia del correo → la del pago).
    static func unidas(en defaults: UserDefaults?, ahora: Date = .now) -> [String: String] {
        crudo(defaults).filter { ahora.timeIntervalSince1970 - $0.value.en < caducidad }.mapValues(\.pago)
    }

    static func apuntar(correo: String, pago: String, en defaults: UserDefaults?, ahora: Date = .now) {
        var mapa = crudo(defaults).filter { ahora.timeIntervalSince1970 - $0.value.en < caducidad }
        mapa[correo.lowercased()] = Apunte(pago: pago.lowercased(), en: ahora.timeIntervalSince1970)
        do {
            defaults?.set(try JSONEncoder().encode(mapa), forKey: clave)
        } catch {
            #if DEBUG
            print("UnionApplePayCorreo: Error escribiendo: \(error)")
            #endif
        }
    }

    static func borrarTodo(en defaults: UserDefaults?) { defaults?.removeObject(forKey: clave) }

    private struct Apunte: Codable {
        var pago: String
        var en: Double
    }

    private static func crudo(_ defaults: UserDefaults?) -> [String: Apunte] {
        guard let data = defaults?.data(forKey: clave) else { return [:] }
        do {
            return try JSONDecoder().decode([String: Apunte].self, from: data)
        } catch {
            #if DEBUG
            print("UnionApplePayCorreo: Error leyendo: \(error)")
            #endif
            return [:]
        }
    }
}

extension LiveActivities24Correo {
    /// Si hay una tarjeta del correo viva del mismo gasto que este pago, la completa y devuelve `true`: el pago no abre la
    /// suya ni programa su aviso. `false`: no la hay, o hay duda, y todo sigue como siempre.
    static func completarConApplePay(_ pago: LiveActivities24TarjetaGemela.ApplePay, ahora: Date = .now) async -> Bool {
        guard LiveActivities24Gestor.habilitadas else { return false }
        var vivas: [String: Activity<TarjetaBancoCorreoAtributos>] = [:]
        for actividad in Activity<TarjetaBancoCorreoAtributos>.activities
        where UnionApplePayCorreo.viva(activa: actividad.activityState == .active,
                                       terminado: actividad.content.state.terminado,
                                       staleDate: actividad.content.staleDate, ahora: ahora) {
            vivas[actividad.attributes.referencia.lowercased()] = actividad
        }
        guard !vivas.isEmpty else { return false }
        let correos = vivas.map { ref, actividad in
            LiveActivities24TarjetaGemela.Correo(referencia: ref, cifra: actividad.content.state.cifra,
                                                 comercio: actividad.content.state.detalle)
        }.sorted { $0.referencia < $1.referencia }
        var applePays: [LiveActivities24TarjetaGemela.ApplePay] = []
        for actividad in Activity<TarjetaApplePayAtributos>.activities
        where actividad.activityState != .dismissed && !actividad.content.state.terminado {
            let ref = actividad.attributes.referencia.lowercased()
            let datos = ApplePayPedidosTarjeta.datos(ref, defaults: defaults)
            applePays.append(.init(referencia: ref, importe: datos?.importe, moneda: datos?.moneda,
                                   comercio: datos?.comercio ?? ""))
        }
        guard let ref = UnionApplePayCorreo.tarjetaDelCorreo(
                  para: pago, enPantalla: applePays, correos: correos,
                  unidas: Set(UnionApplePayCorreo.unidas(en: defaults, ahora: ahora).keys)),
              let actividad = vivas[ref.lowercased()]
        else { return false }
        await actividad.update(UnionApplePayCorreo.contenido(actividad.content))
        UnionApplePayCorreo.apuntar(correo: ref, pago: pago.referencia, en: defaults, ahora: ahora)
        return true
    }
}
