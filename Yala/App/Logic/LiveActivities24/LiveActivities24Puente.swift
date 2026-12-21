//
//  LiveActivities24Puente.swift
//  Yala
//
//  Lo que hacen los botones de las tarjetas. Los `LiveActivityIntent` se compilan en la app y en la extensión de widgets,
//  pero iOS los ejecuta en el proceso de la app: esta versión es la de la app. La de la extensión
//  (`YalaWidgets/LiveActivities24/LiveActivities24Puente.swift`) no hace nada.
//

import ActivityKit
import Foundation
import SwiftData
import UserNotifications

@MainActor
enum LiveActivities24Puente {

    static func atender(_ accion: TarjetaVivaAccion, referencia: String) async {
        // «Guardar» en una de dos tarjetas del mismo gasto: la gemela se va. Se busca ANTES de guardar, porque guardar
        // resuelve el borrador y con él el vínculo que dice que son el mismo gasto.
        switch accion {
        case .guardarApplePay, .guardarCorreo:
            let gemela = LiveActivities24TarjetaGemela.buscar(de: referencia)
            await hacer(accion, referencia: referencia)
            if let gemela { cerrarGemela(gemela) }
        default:
            await hacer(accion, referencia: referencia)
        }
    }

    private static func hacer(_ accion: TarjetaVivaAccion, referencia: String) async {
        switch accion {
        case .abrir: break
        case .guardarApplePay: await LiveActivities24ApplePay.guardar(referencia: referencia)
        case .deshacerApplePay: await LiveActivities24ApplePay.deshacer(referencia: referencia)
        case .guardarCorreo: await LiveActivities24Correo.guardar(referencia: referencia)
        case .marcarPagado: await LiveActivities24Pago.marcarPagado(referencia: referencia)
        case .deshacerPago: await LiveActivities24Pago.deshacer(referencia: referencia)
        case .vozListo: LiveActivities24Voz.shared.pedirListo()
        case .vozCancelar: LiveActivities24Voz.shared.pedirCancelar()
        case .vozSeguir: LiveActivities24Voz.shared.pedirSeguir()
        }
    }

    /// Tocar una tarjeta (o «Editar», «Completar», «Elegir cuenta») la usa: el aviso de respaldo ya no sale y la tarjeta
    /// se retira, porque la persona ya está en Yala con eso delante.
    ///
    /// Si Apple Pay y el correo del mismo pago abrieron dos tarjetas, la gemela se va con ella (`LiveActivities24TarjetaGemela`).
    static func alTocar(respaldo: String) {
        let gemela = LiveActivities24TarjetaGemela.buscar(de: respaldo)
        cerrarSolo(respaldo: respaldo)
        if let gemela { cerrarGemela(gemela) }
    }

    /// La gemela, como si la hubieran tocado: su aviso de respaldo no sale y, si es la del correo, el servidor se entera
    /// de que se usó (`LiveActivities24Correo.alTocar`) y no manda el suyo. Sin buscar otra gemela: el par es uno a uno.
    private static func cerrarGemela(_ referencia: String) {
        let respaldo = TarjetaBancoCorreoReferencia.mailDraftID(referencia) != nil
            ? referencia : NotificacionesQueSeLimpian.identificador(referencia: referencia)
        cerrarSolo(respaldo: respaldo)
    }

    private static func cerrarSolo(respaldo: String) {
        LiveActivities24Respaldo.cancelar(identificador: respaldo)
        LiveActivities24Correo.alTocar(respaldo: respaldo)
        LiveActivities24ApplePay.alTocar(respaldo: respaldo)
        Task { @MainActor in
            for actividad in Activity<TarjetaApplePayAtributos>.activities
            where NotificacionesQueSeLimpian.identificador(referencia: actividad.attributes.referencia) == respaldo {
                await LiveActivities24Gestor.cerrar(actividad)
            }
            for actividad in Activity<TarjetaPagoAtributos>.activities
            where "liveActivities24.pago." + actividad.attributes.pagoID == respaldo {
                await LiveActivities24Gestor.cerrar(actividad)
            }
            for actividad in Activity<TarjetaPresupuestoAtributos>.activities
            where "liveActivities24.presupuesto.\(actividad.attributes.presupuestoID.lowercased()).\(actividad.attributes.umbral)"
                == respaldo {
                await LiveActivities24Gestor.cerrar(actividad)
            }
        }
    }
}

// MARK: - La tarjeta gemela

/// Apple Pay y el correo del banco del MISMO pago abren cada uno su tarjeta (hallazgo H7 de la auditoría de Live
/// Activities, card YAL-632). Usar una cierra también la otra. Qué las hace gemelas, en este orden:
///
/// 1. **El borrador que comparten.** El de Apple Pay se encuentra por su vínculo (`VinculosDeAvisos`) y el del correo por
///    su identidad o su instante de creación; si la Bandeja los unió (`InboxJoinRecord`), el que sostiene el consumo
///    guarda el instante del absorbido. Con los dos encontrados, la respuesta es definitiva: mismo borrador, gemelas;
///    borradores distintos, otro gasto.
/// 2. **Sin esa relación** (la tarjeta se abrió antes de que llegara el borrador, o la app no tiene almacén), la regla
///    fuerte de la Bandeja con lo que enseñan las tarjetas: mismo importe (±0,01), misma moneda dicha en las dos y
///    comercio parecido (`InboxMatchLogic.merchantsLookAlike`, con los dos comercios presentes).
///
/// **Uno a uno, o nada.** Dos cafés iguales por Apple Pay son dos tarjetas que casan con el mismo correo: no se sabe cuál
/// es su gemela y no se cierra ninguna. Una tarjeta que ya enseña su resultado no cuenta.
enum LiveActivities24TarjetaGemela {

    /// Lo que se mira de una tarjeta de Apple Pay viva.
    struct ApplePay: Equatable {
        var referencia: String
        var importe: Double?
        var moneda: String?
        var comercio: String
    }

    /// Lo que se mira de una tarjeta del correo viva. `cifra` y `comercio` son lo que pintó el servidor.
    struct Correo: Equatable {
        var referencia: String
        var cifra: String
        var comercio: String
    }

    /// Lo que dice el borrador compartido de un par.
    enum Vinculo: Equatable {
        case mismoGasto
        case otroGasto
        /// Falta alguno de los dos borradores: decide la regla fuerte.
        case noSe
    }

    /// Un borrador de la Bandeja, visto para buscar a quién pertenece: sus claves (la suya y las de lo que absorbió) y su
    /// identidad en la nube.
    struct Borrador: Equatable {
        var claves: Set<String>
        var syncID: UUID?
    }

    // MARK: Lo puro

    /// La referencia de la gemela de `referencia`, o `nil` si no tiene una sin dudas.
    static func gemela(de referencia: String, applePays: [ApplePay], correos: [Correo],
                       vinculo: (ApplePay, Correo) -> Vinculo) -> String? {
        enum Veredicto { case mismo, parecido, no }
        func veredicto(_ a: ApplePay, _ c: Correo) -> Veredicto {
            switch vinculo(a, c) {
            case .mismoGasto: return .mismo
            case .otroGasto: return .no
            case .noSe: return mismoGastoPorDatos(a, c) ? .parecido : .no
            }
        }
        let pares = applePays.flatMap { a in correos.map { c in (a: a.referencia, c: c.referencia, v: veredicto(a, c)) } }
        let ref = referencia.lowercased()
        let esCorreo = TarjetaBancoCorreoReferencia.mailDraftID(ref) != nil
        func propio(_ par: (a: String, c: String, v: Veredicto)) -> String { esCorreo ? par.c : par.a }
        func otro(_ par: (a: String, c: String, v: Veredicto)) -> String { esCorreo ? par.a : par.c }
        let mios = pares.filter { propio($0).lowercased() == ref && $0.v != .no }

        // El borrador compartido manda.
        let seguros = Set(mios.filter { $0.v == .mismo }.map(otro))
        if seguros.count == 1 { return seguros.first }
        guard seguros.isEmpty else { return nil }

        // Sin él, la regla fuerte, uno a uno: una sola candidata, que solo casa conmigo y no es gemela segura de otra.
        let candidatas = Set(mios.map(otro))
        guard candidatas.count == 1, let candidata = candidatas.first else { return nil }
        let suyos = pares.filter { otro($0) == candidata && $0.v != .no }
        guard Set(suyos.map(propio)).count == 1, !suyos.contains(where: { $0.v == .mismo }) else { return nil }
        return candidata
    }

    /// La regla fuerte con lo que enseñan las dos tarjetas.
    static func mismoGastoPorDatos(_ a: ApplePay, _ c: Correo) -> Bool {
        guard let importe = a.importe, let moneda = a.moneda?.uppercased(), !moneda.isEmpty,
              let (importeCorreo, monedaCorreo) = importeYMoneda(cifra: c.cifra),
              moneda == monedaCorreo, abs(abs(importe) - importeCorreo) <= 0.01,
              !InboxMatchLogic.merchantTokens(a.comercio).isEmpty, !InboxMatchLogic.merchantTokens(c.comercio).isEmpty
        else { return false }
        return InboxMatchLogic.merchantsLookAlike(a.comercio, c.comercio)
    }

    /// El importe y la moneda de la cifra que pinta el servidor («S/ 25.00», «US$ 12.50», «COP 1,000.00»; gateway,
    /// `formatNoticeAmount`). `nil` si no dice la moneda sin dudas: «$» y «kr» solos son de varias.
    static func importeYMoneda(cifra: String) -> (Double, String)? {
        let texto = cifra.trimmingCharacters(in: .whitespacesAndNewlines)
        let primera = texto.split(separator: " ").first.map(String.init) ?? ""
        if primera.count == 3, primera == primera.uppercased(), CurrencyCode(rawValue: primera) != nil {
            let resto = String(texto.dropFirst(primera.count))
            guard let parsed = ApplePayAmountParser.parse(resto) else { return nil }
            return (abs(parsed.amount), primera)
        }
        guard let parsed = ApplePayAmountParser.parse(texto), let moneda = parsed.currency else { return nil }
        if parsed.ambiguousSymbol != nil {
            guard primera == "US$" else { return nil }
            return (abs(parsed.amount), "USD")
        }
        return (abs(parsed.amount), moneda)
    }

    /// Lo que dice el borrador compartido. `clavesApplePay`: las de los borradores de ese pago; `claveCorreo` y
    /// `identidadCorreo`: el borrador del correo creado en este teléfono, o el que trae su identidad de la nube.
    static func vinculo(clavesApplePay: Set<String>, claveCorreo: String?, identidadCorreo: UUID?,
                        borradores: [Borrador]) -> Vinculo {
        guard !clavesApplePay.isEmpty, claveCorreo != nil || identidadCorreo != nil else { return .noSe }
        let delPago = borradores.filter { !$0.claves.isDisjoint(with: clavesApplePay) }
        let delCorreo = borradores.filter { b in
            (claveCorreo.map { b.claves.contains($0) } ?? false) || (identidadCorreo != nil && b.syncID == identidadCorreo)
        }
        guard !delPago.isEmpty, !delCorreo.isEmpty else { return .noSe }
        return delPago.contains(where: { delCorreo.contains($0) }) ? .mismoGasto : .otroGasto
    }

    // MARK: Lo que lee

    /// La gemela de la tarjeta con esa referencia (o ese respaldo), entre las que siguen en pantalla.
    static func buscar(de referencia: String) -> String? {
        let propia = referenciaDe(respaldo: referencia)
        let esApplePay = propia.hasPrefix("applepay:")
        guard esApplePay || TarjetaBancoCorreoReferencia.mailDraftID(propia) != nil else { return nil }
        let applePays = tarjetasApplePay()
        let correos = tarjetasCorreo()
        guard !applePays.isEmpty, !correos.isEmpty else { return nil }
        var borradores: [Borrador] = []
        if let context = LiveActivities24Contexto.actual { borradores = borradoresRecientes(context) }
        let vinculos = VinculosDeAvisos.pendientes()
        return gemela(de: propia, applePays: applePays, correos: correos) { a, c in
            guard let id = TarjetaBancoCorreoReferencia.mailDraftID(c.referencia) else { return .noSe }
            return vinculo(
                clavesApplePay: Set(vinculos[a.referencia.lowercased()] ?? []),
                claveCorreo: AvisoBancoPush.Localizador.createdAt(mailDraftID: id).map(ClaveBorrador.de),
                identidadCorreo: CorreoCompartido.identidad(mailDraftID: id), borradores: borradores)
        }
    }

    /// La referencia de la tarjeta: el respaldo de Apple Pay es su identificador de aviso; el del correo, la referencia.
    private static func referenciaDe(respaldo: String) -> String {
        for actividad in Activity<TarjetaApplePayAtributos>.activities
        where NotificacionesQueSeLimpian.identificador(referencia: actividad.attributes.referencia) == respaldo {
            return actividad.attributes.referencia.lowercased()
        }
        return respaldo.lowercased()
    }

    private static func tarjetasApplePay() -> [ApplePay] {
        var vistas: [String: ApplePay] = [:]
        for actividad in Activity<TarjetaApplePayAtributos>.activities
        where actividad.activityState != .dismissed && !actividad.content.state.terminado {
            let ref = actividad.attributes.referencia.lowercased()
            let datos = ApplePayPedidosTarjeta.datos(ref, defaults: LiveActivities24ApplePay.defaults)
            vistas[ref] = ApplePay(referencia: ref, importe: datos?.importe, moneda: datos?.moneda,
                                   comercio: datos?.comercio ?? "")
        }
        return vistas.values.sorted { $0.referencia < $1.referencia }
    }

    private static func tarjetasCorreo() -> [Correo] {
        var vistas: [String: Correo] = [:]
        for actividad in Activity<TarjetaBancoCorreoAtributos>.activities
        where actividad.activityState != .dismissed && actividad.activityState != .ended
            && !actividad.content.state.terminado {
            let ref = actividad.attributes.referencia.lowercased()
            vistas[ref] = Correo(referencia: ref, cifra: actividad.content.state.cifra,
                                 comercio: actividad.content.state.detalle)
        }
        return vistas.values.sorted { $0.referencia < $1.referencia }
    }

    /// Los borradores donde puede estar el de una tarjeta: los de los últimos días y los que sostienen una unión.
    private static func borradoresRecientes(_ context: ModelContext) -> [Borrador] {
        let desde = Date.now.addingTimeInterval(-3 * 24 * 3600)
        let descriptor = FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
            $0.createdAt >= desde || $0.joinRecordRaw != nil
        })
        do {
            return try context.fetch(descriptor).map { draft in
                var claves: Set<String> = [ClaveBorrador.de(draft.createdAt)]
                if case .record(let registro) = InboxJoinRecord.read(draft.joinRecordRaw) {
                    claves.formUnion(registro.members.map { ClaveBorrador.de($0.createdAt) })
                }
                return Borrador(claves: claves, syncID: draft.syncID)
            }
        } catch {
            #if DEBUG
            print("LiveActivities24TarjetaGemela: Error leyendo borradores: \(error)")
            #endif
            return []
        }
    }
}
