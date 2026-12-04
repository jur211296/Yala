//
//  AvisosDeBandeja.swift
//  Yala
//
//  El punto de la app que mantiene al día lo que miran los avisos (2.3): el resumen de la Bandeja que lee la extensión de
//  notificaciones (`ResumenBandeja`) y la limpieza de avisos de borradores resueltos (`NotificacionesQueSeLimpian`).
//
//  Cuándo corre: al pasar a primer plano (`YalaApp`, un solo punto) y tras cualquier guardado de SwiftData, con una espera
//  corta para juntar los guardados seguidos (`ModelContext.didSave` lo publica cualquier contexto: la Bandeja, la hoja de
//  edición, la aprobación en bloque, los intents, el widget y el motor de la nube). Lee una vez los pendientes de la
//  Bandeja y con esa lectura escribe el resumen y limpia. Si la lectura falla no hace nada: «no pude leer» no es «no hay
//  pendientes», y limpiar con eso borraría avisos que siguen valiendo.
//
//  No guarda el contexto: lo pide cada vez al host del contenedor, que lo suelta en el cambio de almacén.
//

import Foundation
import SwiftData

@MainActor
final class AvisosDeBandeja {

    static let shared = AvisosDeBandeja()

    /// Lo que espera tras un guardado antes de mirar: junta los guardados seguidos de una misma acción.
    static let espera: Duration = .milliseconds(600)

    private var observador: NSObjectProtocol?
    private var programada: Task<Void, Never>?

    /// Empieza a escuchar los guardados. Idempotente. En el host de unit tests no escucha nada.
    func empezar() {
        guard observador == nil, !SwiftDataConfiguration.isRunningTests else { return }
        observador = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AvisosDeBandeja.shared.programarTrasCambio() }
        }
    }

    /// Yala pasó a primer plano: resumen al día, generales entregadas fuera y avisos de borradores resueltos fuera.
    func alAbrir() {
        empezar()
        programada?.cancel()
        programada = nil
        Task { await actualizar(incluyeGenerales: true) }
    }

    func programarTrasCambio() {
        programada?.cancel()
        programada = Task {
            do {
                try await Task.sleep(for: Self.espera)
            } catch {
                return
            }
            await actualizar(incluyeGenerales: false)
        }
    }

    /// Lee los pendientes, escribe el resumen y limpia. Sin almacén montado, con un cierre de sesión armado o con la
    /// lectura fallida, no hace nada.
    func actualizar(incluyeGenerales: Bool) async {
        guard let context = PersonalContainerHost.shared.container?.mainContext,
              !StorageModePersistence.isSignOutWipeArmed(),
              let pendientes = Self.pendientes(in: context) else { return }
        let cuentas = DraftBuilder.fetchActiveAccounts(context: context)
        if let carpeta = ResumenBandejaAlmacen.carpetaURL(appGroup: WidgetURLHelper.appGroupIdentifier) {
            var resumen = Self.resumen(de: pendientes, cuentas: cuentas, ahora: .now)
            resumen.tasas = Self.tablaDeTasas(consumos: resumen.consumos, ahora: .now) { codigos, aMoneda, fechas in
                CurrencyConverter.shared.rateFactors(for: codigos, to: aMoneda, on: fechas)
            }
            ResumenBandejaAlmacen.escribirResumen(resumen, en: carpeta)
        }
        Self.apuntarCorreosCompartidos(pendientes)
        let claves = Set(pendientes.map { ClaveBorrador.de($0.createdAt) })
        await NotificationService.shared.limpiarAvisos(pendientes: claves, incluyeGenerales: incluyeGenerales)
    }

    /// Un borrador de correo que creó OTRO teléfono llega por la nube con el id del correo como identidad
    /// (`CorreoCompartido`): aquí se apunta su pareja, para que su aviso se limpie también en este teléfono al resolverlo.
    static func apuntarCorreosCompartidos(_ pendientes: [InboxDraft], defaults: UserDefaults = .standard) {
        let correo = DraftSourceType.emailAlert.rawValue
        let apuntadas = defaults.dictionary(forKey: AvisoBancoPush.Localizador.key) as? [String: Double] ?? [:]
        let leidos = pendientes.map {
            CorreoCompartido.Pendiente(esCorreo: $0.sourceTypeRaw == correo, syncID: $0.syncID, creadoEn: $0.createdAt)
        }
        for pareja in CorreoCompartido.parejasPorApuntar(leidos, apuntadas: apuntadas) {
            AvisoBancoPush.Localizador.apuntar(mailDraftID: pareja.mailDraftID, createdAt: pareja.creadoEn, defaults: defaults)
        }
    }

    /// Los borradores pendientes, o `nil` si la lectura falla.
    static func pendientes(in context: ModelContext) -> [InboxDraft]? {
        let raw = DraftStatus.pending.rawValue
        do {
            return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { $0.statusRaw == raw }))
                .filter { !$0.isDeleted }
        } catch {
            #if DEBUG
            print("AvisosDeBandeja: Error: \(error)")
            #endif
            return nil
        }
    }

    // MARK: - El resumen

    /// Un consumo por pendiente que entra en el emparejador, con lo que ya tiene unido (`InboxArrivalJoin.consumption`, el
    /// mismo que usa la Bandeja al unir).
    static func resumen(de pendientes: [InboxDraft], cuentas: [Account], ahora: Date) -> ResumenBandeja {
        let alias = ultimos4DeCuentas(cuentas)
        let consumos: [ResumenBandeja.Consumo] = pendientes.compactMap { draft in
            guard let consumo = InboxArrivalJoin.consumption(of: draft) else { return nil }
            let miembros = consumo.members.map { candidato in
                ResumenBandeja.Miembro(
                    fuente: candidato.source.rawValue, importe: candidato.amount, moneda: candidato.currencyCode,
                    fecha: candidato.date, conHora: candidato.hasExactTime, cuenta: candidato.accountID,
                    ultimos4: InboxMatchLogic.normalizedLast4(candidato.last4) ?? candidato.accountID.flatMap { alias[$0] },
                    comercio: candidato.merchant)
            }
            return ResumenBandeja.Consumo(clave: ClaveBorrador.de(draft.createdAt), miembros: miembros)
        }
        return ResumenBandeja(escritoEn: ahora, consumos: consumos)
    }

    // MARK: - Las tasas del día (pulido 2.3, 30-nov-2026)

    /// Las tasas que lee el aviso para un cargo en otra moneda. Las mismas que usa la Bandeja al unir
    /// (`InboxArrivalJoin.appRates`, `CurrencyConverter` con la fecha del cargo), pero solo las EXACTAS: con una
    /// aproximada la Bandeja pregunta, y entonces el aviso sale aparte igual. Por cada moneda de un pendiente reciente,
    /// el día del pendiente y sus vecinos (el correo trae el día del cargo a mediodía), leídos al mediodía local
    /// (`BalanceValuation.rateDay`). Pendientes más viejos que la ventana del emparejador no piden nada.
    static func tablaDeTasas(
        consumos: [ResumenBandeja.Consumo], ahora: Date, calendar: Calendar = .current,
        factores: (Set<String>, String, [Date]) -> [Date: [String: RateFactor]]
    ) -> [ResumenBandeja.TasasDelDia] {
        let desde = ahora.addingTimeInterval(-(InboxMatchLogic.doubtfulTimeWindow + 86_400))
        var diasPorMoneda: [String: Set<Date>] = [:]
        for miembro in consumos.flatMap(\.miembros) {
            guard let moneda = miembro.moneda?.uppercased(), miembro.fecha >= desde else { continue }
            for salto in -1...1 {
                guard let dia = calendar.date(byAdding: .day, value: salto, to: miembro.fecha),
                      let mediodia = calendar.date(bySettingHour: 12, minute: 0, second: 0,
                                                   of: calendar.startOfDay(for: dia)) else { continue }
                diasPorMoneda[moneda, default: []].insert(mediodia)
            }
        }
        var tabla: [ResumenBandeja.TasasDelDia] = []
        for (moneda, dias) in diasPorMoneda.sorted(by: { $0.key < $1.key }) {
            let otras = Set(CurrencyCode.allCases.map(\.rawValue)).subtracting([moneda])
            let fechas = dias.sorted()
            let leidas = factores(otras, moneda, fechas)
            for fecha in fechas {
                var porMoneda: [String: Double] = [:]
                for (codigo, tasa) in leidas[fecha] ?? [:] where tasa.quality.isExact {
                    let valor = NSDecimalNumber(decimal: tasa.factor).doubleValue
                    if valor.isFinite, valor > 0 { porMoneda[codigo] = valor }
                }
                tabla.append(ResumenBandeja.TasasDelDia(
                    dia: ResumenBandeja.clave(dia: fecha, calendar: calendar), aMoneda: moneda, factores: porMoneda))
            }
        }
        return tabla
    }

    /// Los últimos 4 del número de cada cuenta, solo si la escalera de la app (`DraftBuilder.findAccount`) lleva esos 4 a
    /// esa misma cuenta. Así la extensión, que no ve las cuentas, compara el correo («****9523») contra el pendiente como
    /// la app lo compararía tras elegir la cuenta del correo.
    static func ultimos4DeCuentas(_ cuentas: [Account]) -> [UUID: String] {
        var alias: [UUID: String] = [:]
        for cuenta in cuentas where !cuenta.isArchived && !cuenta.isSystemAccount {
            guard let ultimos4 = InboxMatchLogic.normalizedLast4(cuenta.accountNumber),
                  DraftBuilder.findAccount(paymentMention: nil, last4: ultimos4, dictatedCurrency: nil, in: cuentas)?
                    .shortcutID == cuenta.shortcutID else { continue }
            alias[cuenta.shortcutID] = ultimos4
        }
        return alias
    }

    // MARK: - Frontera de cuenta

    /// Cerrar sesión o cambiar de persona: el resumen, las predicciones, los vínculos y las tarjetas recordadas llevan datos
    /// de quien se va.
    nonisolated static func borrarTodo() {
        if let carpeta = ResumenBandejaAlmacen.carpetaURL(appGroup: WidgetURLHelper.appGroupIdentifier) {
            ResumenBandejaAlmacen.borrarTodo(en: carpeta)
        }
        VinculosDeAvisos.borrar()
        TarjetasConocidas.borrar()
    }
}

/// La tarjeta de Wallet que la app ya llevó a una cuenta, para que el atajo de Apple Pay —que no abre SwiftData— sepa la
/// cuenta del pago al decidir su aviso. Solo lo que la tarjeta decidió sola (sin el comercio).
nonisolated enum TarjetasConocidas {
    static let key = "notificacionSinDuplicar.tarjetas"
    static let limite = 30

    static func normalizada(_ tarjeta: String) -> String {
        tarjeta.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func apuntar(tarjeta: String, cuenta: UUID, defaults: UserDefaults = .standard) {
        let clave = normalizada(tarjeta)
        guard !clave.isEmpty else { return }
        var mapa = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        mapa[clave] = cuenta.uuidString
        if mapa.count > limite, let sobra = mapa.keys.sorted().first(where: { $0 != clave }) { mapa.removeValue(forKey: sobra) }
        defaults.set(mapa, forKey: key)
    }

    static func cuenta(de tarjeta: String?, defaults: UserDefaults = .standard) -> UUID? {
        guard let tarjeta else { return nil }
        let mapa = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        return mapa[normalizada(tarjeta)].flatMap(UUID.init(uuidString:))
    }

    static func borrar(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}
