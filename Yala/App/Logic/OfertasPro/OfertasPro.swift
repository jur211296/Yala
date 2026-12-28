//
//  OfertasPro.swift
//  Yala
//
//  Qué campaña de Yala Pro se enseña ahora (YAL-42): cruza las campañas de la configuración remota con quién es la persona y
//  con los precios de StoreKit. Sin campaña vigente, o sin su oferta en la App Store, todo da `nil` y la app se ve como
//  siempre. El tope de veces del aviso del Panel se lleva aquí, por teléfono: el servidor no guarda quién vio qué.
//

import Foundation

@MainActor @Observable
final class OfertasPro {

    static let shared = OfertasPro()

    /// `SubscriptionView(source:)` cuando se llega desde el aviso de una campaña.
    static let origenAviso = "campaignBanner"

    private static let vistasKey = "pro.ofertas.vistas"

    private let defaults: UserDefaults
    private let publico: @MainActor () -> ProCampaignLogic.Publico?
    private let precio: @MainActor (ProCampaign, ProCampaignLogic.Publico) -> OfertaProPrecio?
    private let ahora: () -> Date
    private let releerConfig: @MainActor () -> Void

    private(set) var campanas: [ProCampaign] = []
    /// Las que el servidor o Apple rechazaron al comprar: no vuelven a salir en este arranque.
    private var retiradas: Set<String> = []
    /// Cuándo se enseñó el aviso de cada campaña.
    private var vistas: [String: [Date]]
    /// El día en que este arranque enseñó cada aviso: ese día sigue a la vista aunque el tope ya esté gastado.
    private var ensenadaEl: [String: String] = [:]
    /// Los avisos que la persona cerró en este arranque.
    private var cerradas: Set<String> = []

    /// Quién es la persona y cuánto cuesta la oferta salen de StoreKit; los tests los sustituyen, y también la
    /// relectura de `/config`, que va a la red.
    init(
        defaults: UserDefaults = .standard,
        publico: @escaping @MainActor () -> ProCampaignLogic.Publico? = { StoreKitManager.shared.publicoDeCampanas },
        precio: @escaping @MainActor (ProCampaign, ProCampaignLogic.Publico) -> OfertaProPrecio? = {
            StoreKitManager.shared.precioDeOferta(offerID: $0.offerId, productID: $0.productId, publico: $1)
        },
        ahora: @escaping () -> Date = { .now },
        releerConfig: @escaping @MainActor () -> Void = {
            Task { await RemoteConfigClient.shared.refreshIfDue(force: true) }
        }
    ) {
        self.defaults = defaults
        self.publico = publico
        self.precio = precio
        self.ahora = ahora
        self.releerConfig = releerConfig
        self.vistas = Self.leerVistas(defaults)
        recargar()
    }

    // MARK: Las campañas

    /// Relee la copia guardada de `/config`. La llama `RemoteConfigClient` cada vez que baja una nueva.
    func recargar() {
        #if DEBUG
        if UITestHooks.isActive {
            usar(OfertasProDePrueba.campanas)
            return
        }
        #endif
        // Bajo unit tests la copia de `.standard` puede ser de una corrida a mano: ahí las campañas se inyectan con `usar`.
        guard !SwiftDataConfiguration.isRunningTests else { return }
        usar(CloudRemoteConfigStore.readSnapshot(defaults)?.pro?.campaigns ?? [])
    }

    func usar(_ nuevas: [ProCampaign]) {
        if campanas != nuevas { campanas = nuevas }
    }

    // MARK: Qué se enseña

    /// La primera campaña de la lista que le toca a la persona hoy en `momento`.
    func visible(en momento: ProCampaignLogic.Momento) -> OfertaProVisible? {
        guard !campanas.isEmpty, let publico = publico() else { return nil }
        let hoy = ProCampaignLogic.dia(ahora())
        for campana in campanas where !retiradas.contains(campana.id) {
            guard ProCampaignLogic.leToca(campana, a: publico, en: momento, hoy: hoy),
                  let hasta = ProCampaignLogic.fecha(campana.endsOn),
                  let precio = precio(campana, publico)
            else { continue }
            return OfertaProVisible(campana: campana, publico: publico, precio: precio, hasta: hasta)
        }
        return nil
    }

    /// La de la página de Pro. Quien llega desde el aviso del Panel ve esa misma oferta, aunque la campaña no pida la página.
    func enLaPagina(origen: String) -> OfertaProVisible? {
        visible(en: .proPage) ?? (origen == Self.origenAviso ? visible(en: .panelNotice) : nil)
    }

    /// La del aviso del Panel, si no la cerró y no pasa de su tope.
    var enElPanel: OfertaProVisible? {
        guard let oferta = visible(en: .panelNotice), !cerradas.contains(oferta.campana.id) else { return nil }
        let id = oferta.campana.id
        if ensenadaEl[id] == ProCampaignLogic.dia(ahora()) { return oferta }
        return ProCampaignLogic.puedeAvisar(vistas: vistas[id] ?? [], tope: oferta.campana.frequencyCap, ahora: ahora())
            ? oferta : nil
    }

    // MARK: Lo que pasa con ella

    /// El aviso apareció: cuenta una vez por día y arranque.
    func avisoEnsenado(_ oferta: OfertaProVisible) {
        let id = oferta.campana.id
        let hoy = ProCampaignLogic.dia(ahora())
        guard ensenadaEl[id] != hoy else { return }
        ensenadaEl[id] = hoy
        // Con las últimas `maxTimes` basta para el tope; lo de campañas que ya no existen se va.
        let vigentes = Set(campanas.map(\.id))
        vistas = vistas.filter { vigentes.contains($0.key) }
        vistas[id] = Array(((vistas[id] ?? []) + [ahora()]).suffix(max(1, oferta.campana.frequencyCap.maxTimes)))
        defaults.set(vistas.mapValues { $0.map(\.timeIntervalSince1970) }, forKey: Self.vistasKey)
    }

    func cerrarAviso(_ oferta: OfertaProVisible) {
        cerradas.insert(oferta.campana.id)
    }

    /// El servidor o Apple dijeron que ya no vale: se quita la banda y se relee `/config`.
    func retirar(_ oferta: OfertaProVisible) {
        retiradas.insert(oferta.campana.id)
        releerConfig()
    }

    private static func leerVistas(_ defaults: UserDefaults) -> [String: [Date]] {
        let guardadas = defaults.dictionary(forKey: vistasKey) as? [String: [Double]] ?? [:]
        return guardadas.mapValues { $0.map { Date(timeIntervalSince1970: $0) } }
    }
}

#if DEBUG
/// `-uitest-pro-campaign <anual|meses|gratis|fuera>` (con `-uitest-fake-prices`): una campaña y su oferta de mentira, para
/// ver y probar la banda sin App Store ni gateway. `fuera`: la campaña existe y su oferta no está en la App Store.
enum OfertasProDePrueba {
    static let offerID = "uitest.anual"

    static var forma: String? {
        let args = ProcessInfo.processInfo.arguments
        guard UITestHooks.isActive, let i = args.firstIndex(of: "-uitest-pro-campaign"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static var campanas: [ProCampaign] {
        guard forma != nil else { return [] }
        let fin = Calendar.current.date(byAdding: .day, value: 9, to: .now) ?? .now
        return [ProCampaign(
            id: "uitest-ano-nuevo", title: ["es": "Oferta de Año Nuevo", "en": "New Year offer"],
            productId: StoreKitManager.proYearlyID, offerId: offerID, audience: ["hadPro", "hasPro"],
            moments: ["proPage", "panelNotice"], startsOn: ProCampaignLogic.dia(.now), endsOn: ProCampaignLogic.dia(fin),
            frequencyCap: .init(maxTimes: 50, perDays: 1))]
    }

    static func precio(productID: String) -> OfertaProPrecio? {
        let esAnual = productID == StoreKitManager.proYearlyID
        let normal = esAnual ? "$29.99" : "$4.99"
        func oferta(_ precio: String, _ modo: OfertaProPrecio.Modo, _ unidad: OfertaProPrecio.Unidad, _ n: Int) -> OfertaProPrecio {
            OfertaProPrecio(productID: productID, esAnual: esAnual, via: .promocional(offerID: offerID), precio: precio,
                            precioNormal: normal, modo: modo, unidad: unidad, porPeriodo: n, periodos: 1)
        }
        switch forma {
        case "anual": return oferta("$19.99", .pagoUnico, .ano, 1)
        case "meses": return oferta("$9.99", .pagoUnico, .mes, 6)
        case "gratis": return oferta("$0.00", .gratis, .mes, 3)
        default: return nil
        }
    }
}
#endif
