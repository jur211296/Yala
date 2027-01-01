//
//  AvisosEnLaCuenta.swift
//  Yala
//
//  Los ajustes de avisos de 2.4 que se guardaban solo en este teléfono (el general, las horas de silencio, «Gastos por
//  revisar», «Pago de tarjetas», «Préstamos con personas» y los avisos inteligentes) viajan con las demás preferencias
//  (YAL-884): los otros teléfonos y la web enseñan los mismos interruptores.
//
//  Lo que manda en este teléfono sigue en el App Group (`Ajustes24Almacen`), que es donde lo lee la extensión de avisos. En
//  `UserDefaults` queda la copia que viaja (`PrefSyncKey`), como `firstWeekday` con los widgets. Las horas van juntas en un texto
//  («1320-420»): por separado, dos aparatos podrían dejar el principio de uno y el final del otro.
//

import Foundation

extension Notification.Name {
    /// Otro aparato, o la web, cambió un ajuste de avisos: la pantalla abierta vuelve a leer.
    static let ajustesDeAvisosCambiaron = Notification.Name("ajustesDeAvisosCambiaron")
}

enum AvisosEnLaCuenta {
    /// Los que ya se subieron, llegaron de la cuenta o no se habían tocado. Por clave: que llegue uno no da por subidos los demás.
    nonisolated static let subidosKey = "avisos24.subidos"

    nonisolated static let claves: [PrefSyncKey] = [
        .avisosGeneral, .avisosSilencio, .avisosSilencioHoras, .avisosGastosPorRevisar, .avisosTarjeta, .avisosPrestamos,
        .avisosInteligentes,
    ]

    /// Todo lo que guarda cada uno en el App Group. La marca de la migración de 2.4 no: describe a este teléfono.
    nonisolated static let clavesDelGrupo = [
        Ajustes24Almacen.claveGeneral, Ajustes24Almacen.claveSilencioEncendido, Ajustes24Almacen.claveSilencioDesde,
        Ajustes24Almacen.claveSilencioHasta, Ajustes24Almacen.claveGastosPorRevisar, Ajustes24Almacen.claveTarjeta,
        Ajustes24Almacen.clavePrestamos, AvisosInteligentesAjuste.clave,
    ]

    // MARK: - Las horas

    nonisolated static func texto(_ s: Silencio24) -> String { "\(s.desde)-\(s.hasta)" }

    /// `nil` si no son dos minutos del día.
    nonisolated static func horas(_ texto: String) -> (desde: Int, hasta: Int)? {
        let partes = texto.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard partes.count == 2, let desde = partes[0], let hasta = partes[1],
              (0..<1440).contains(desde), (0..<1440).contains(hasta) else { return nil }
        return (desde, hasta)
    }

    // MARK: - De aquí a la cuenta

    /// Lo que vale ahora en este teléfono; `nil` si nadie lo ha tocado (rige el valor de fábrica).
    static func guardado(_ clave: PrefSyncKey, en grupo: UserDefaults) -> PrefValue? {
        let leidos = Ajustes24Almacen.leer(grupo)
        func hay(_ k: String) -> Bool { grupo.object(forKey: k) != nil }
        switch clave {
        case .avisosGeneral: return hay(Ajustes24Almacen.claveGeneral) ? .bool(leidos.general) : nil
        case .avisosSilencio: return hay(Ajustes24Almacen.claveSilencioEncendido) ? .bool(leidos.silencio.encendido) : nil
        case .avisosSilencioHoras:
            guard hay(Ajustes24Almacen.claveSilencioDesde) || hay(Ajustes24Almacen.claveSilencioHasta) else { return nil }
            return .string(texto(leidos.silencio))
        case .avisosGastosPorRevisar:
            return hay(Ajustes24Almacen.claveGastosPorRevisar) ? .bool(leidos.estaEncendido(.gastosPorRevisar)) : nil
        case .avisosTarjeta: return hay(Ajustes24Almacen.claveTarjeta) ? .bool(leidos.estaEncendido(.tarjeta)) : nil
        case .avisosPrestamos: return hay(Ajustes24Almacen.clavePrestamos) ? .bool(leidos.estaEncendido(.prestamos)) : nil
        case .avisosInteligentes: return hay(AvisosInteligentesAjuste.clave) ? .bool(AvisosInteligentesAjuste.encendidos(grupo)) : nil
        default: return nil
        }
    }

    static func foto(_ grupo: UserDefaults) -> [PrefSyncKey: PrefValue] {
        claves.reduce(into: [:]) { $0[$1] = guardado($1, en: grupo) }
    }

    /// Tras guardar en Ajustes: publica solo lo que cambió respecto a `antes`. Sin sesión en la nube no sale nada y le toca a
    /// `subirUnaVez`.
    static func publicar(desde antes: [PrefSyncKey: PrefValue], grupo: UserDefaults = Ajustes24Almacen.defaults) {
        let sync = PreferenceSyncService.shared
        let ahora = foto(grupo)
        for clave in claves {
            guard let valor = ahora[clave], valor != antes[clave] else { continue }
            enviar(clave, valor, por: sync)
            anotar(clave, defaults: .standard, resuelta: sync.canPublish)
        }
    }

    static func enviar(_ clave: PrefSyncKey, _ valor: PrefValue, por sync: PreferenceSyncService) {
        switch valor {
        case .string(let texto): sync.set(string: texto, forKey: clave.rawValue)
        case .bool(let encendido): sync.set(bool: encendido, forKey: clave.rawValue)
        case .int(let numero): sync.set(int: numero, forKey: clave.rawValue)
        }
    }

    /// Una vez por teléfono, al arrancar: sube lo que se cambió cuando se guardaba solo aquí. Lo que nadie tocó no viaja. Sin
    /// destino a mano no marca lo pendiente y lo intenta en el siguiente arranque. Molde: `InsightsVisibilityUpload`.
    static func subirUnaVez(
        defaults: UserDefaults = .standard, grupo: UserDefaults = Ajustes24Almacen.defaults, canPublish: Bool,
        publish: (PrefSyncKey, PrefValue) -> Void
    ) {
        let resueltas = Set(defaults.stringArray(forKey: subidosKey) ?? [])
        for clave in claves where !resueltas.contains(clave.rawValue) {
            if let valor = guardado(clave, en: grupo) {
                guard canPublish else { continue }
                publish(clave, valor)
            }
            anotar(clave, defaults: defaults, resuelta: true)
        }
    }

    /// `resuelta`: salió hacia la cuenta o llegó de ella; subirla otra vez pisaría un cambio más nuevo.
    static func anotar(_ clave: PrefSyncKey, defaults: UserDefaults, resuelta: Bool) {
        var guardadas = Set(defaults.stringArray(forKey: subidosKey) ?? [])
        let cambia = resuelta ? guardadas.insert(clave.rawValue).inserted : guardadas.remove(clave.rawValue) != nil
        if cambia { defaults.set(guardadas.sorted(), forKey: subidosKey) }
    }

    // MARK: - De la cuenta a aquí

    /// Llegó de otro aparato y ya está en `defaults`: lo pasa al App Group. Devuelve si cambió algo, que es cuando hay que volver a
    /// programar. Unas horas que no se entienden se ignoran.
    @discardableResult
    static func adoptar(_ clave: PrefSyncKey, defaults: UserDefaults, grupo: UserDefaults = Ajustes24Almacen.defaults) -> Bool {
        guard claves.contains(clave), defaults.object(forKey: clave.rawValue) != nil else { return false }
        anotar(clave, defaults: defaults, resuelta: true)
        let antes = Ajustes24Almacen.leer(grupo)
        let inteligentesAntes = AvisosInteligentesAjuste.encendidos(grupo)
        let encendido = defaults.bool(forKey: clave.rawValue)
        switch clave {
        case .avisosGeneral: Ajustes24Almacen.guardarGeneral(encendido, grupo)
        case .avisosSilencio: grupo.set(encendido, forKey: Ajustes24Almacen.claveSilencioEncendido)
        case .avisosSilencioHoras:
            guard let horas = horas(defaults.string(forKey: clave.rawValue) ?? "") else { return false }
            grupo.set(horas.desde, forKey: Ajustes24Almacen.claveSilencioDesde)
            grupo.set(horas.hasta, forKey: Ajustes24Almacen.claveSilencioHasta)
        case .avisosGastosPorRevisar: Ajustes24Almacen.guardar(.gastosPorRevisar, encendido, grupo)
        case .avisosTarjeta: Ajustes24Almacen.guardar(.tarjeta, encendido, grupo)
        case .avisosPrestamos: Ajustes24Almacen.guardar(.prestamos, encendido, grupo)
        case .avisosInteligentes: AvisosInteligentesAjuste.guardar(encendido, grupo)
        default: return false
        }
        return Ajustes24Almacen.leer(grupo) != antes || AvisosInteligentesAjuste.encendidos(grupo) != inteligentesAntes
    }

    /// «Vaciar datos», cerrar sesión y las altas solo-grupos: son de la persona, y quien entre después empieza con los de fábrica.
    static func borrarDelGrupo(_ grupo: UserDefaults?) {
        clavesDelGrupo.forEach { grupo?.removeObject(forKey: $0) }
    }
}
