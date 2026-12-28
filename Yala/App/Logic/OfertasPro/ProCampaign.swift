//
//  ProCampaign.swift
//  Yala
//
//  Ofertas y campañas de Yala Pro (YAL-42): la campaña tal como la sirve `GET /config` → `pro.campaigns`, a quién le toca y
//  cuántas veces se enseña su aviso. Contrato: `docs/propuestas/ofertas-pro-revenuecat/contrato-servidor.md`. Los precios no
//  viajan en la campaña: salen de StoreKit (`OfertaProPrecio`).
//

import Foundation

nonisolated struct ProCampaign: Codable, Equatable, Identifiable, Sendable {
    struct FrequencyCap: Codable, Equatable, Sendable {
        let maxTimes: Int
        let perDays: Int
    }

    let id: String
    /// Por idioma, con los códigos de `Yala/Resources/*.lproj`. El servidor manda siempre `es` y `en`.
    let title: [String: String]
    let productId: String
    let offerId: String
    /// `hadPro`, `hasPro`. Texto y no enum: un valor que esta versión no conozca no le toca a nadie, sin romper la lista.
    let audience: [String]
    /// `proPage`, `panelNotice`.
    let moments: [String]
    /// Primer y último día, `AAAA-MM-DD`, los dos incluidos, en el calendario de la persona.
    let startsOn: String
    let endsOn: String
    let frequencyCap: FrequencyCap

    /// El título en `idioma` («es-PE»): exacto, luego su base recortando por detrás (`zh-Hans-CN` → `zh-Hans` → `zh`) y al
    /// final inglés.
    func titulo(idioma: String) -> String {
        var partes = idioma.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
        while !partes.isEmpty {
            if let titulo = title[partes.joined(separator: "-")], !titulo.isEmpty { return titulo }
            partes.removeLast()
        }
        return title["en"] ?? title["es"] ?? ""
    }
}

/// La lista de campañas, a prueba de una campaña mal formada: `/config` trae también los interruptores de la nube y el
/// mínimo de versión, y un campo raro aquí no puede dejar a la app sin ellos. Lo que no se entiende, se descarta.
nonisolated struct ProCampaignList: Codable, Equatable, Sendable {
    var campaigns: [ProCampaign]

    init(campaigns: [ProCampaign]) { self.campaigns = campaigns }

    private enum CodingKeys: String, CodingKey { case campaigns }

    private struct Suelta: Decodable {
        let campana: ProCampaign?
        init(from decoder: Decoder) {
            do {
                campana = try ProCampaign(from: decoder)
            } catch {
                #if DEBUG
                print("ProCampaignList: campaña descartada: \(error)")
                #endif
                campana = nil
            }
        }
    }

    init(from decoder: Decoder) {
        do {
            let caja = try decoder.container(keyedBy: CodingKeys.self)
            campaigns = try caja.decodeIfPresent([Suelta].self, forKey: .campaigns)?.compactMap(\.campana) ?? []
        } catch {
            #if DEBUG
            print("ProCampaignList: lista descartada: \(error)")
            #endif
            campaigns = []
        }
    }
}

// MARK: - A quién le toca

enum ProCampaignLogic {
    enum Publico: Equatable {
        /// Ya estuvo en Pro y hoy no: ve «Vuelve a Yala Pro».
        case estuvo
        /// Pro hoy con el plan mensual: puede pasar al anual.
        case loTiene
    }

    enum Momento: String { case proPage, panelNotice }

    /// Quién es esta persona para una campaña. `nil` = no le toca ninguna.
    /// - Nunca tuvo Pro, se lo reembolsaron o aún tiene la prueba (`vuelve == false`): el mes gratis de siempre.
    /// - Sin una compra en este Apple ID (Pro solo de la cuenta de Yala): no hay transacción que firmar.
    /// - Pro hoy: solo el mensual ya pagado. Al anual no se le ofrece nada, tampoco a quien ya va a renovar al anual; y en
    ///   la prueba gratis pasar al anual la cortaría y cobraría ese mismo día.
    static func publico(esPro: Bool, plan: ProActivePlan?, vuelve: Bool, tieneCompra: Bool) -> Publico? {
        guard tieneCompra else { return nil }
        guard esPro else { return vuelve ? .estuvo : nil }
        guard let plan, !plan.isYearly, !plan.isTrial, !plan.nextChargeIsYearly else { return nil }
        return .loTiene
    }

    /// «2026-12-28»: hoy en gregoriano y en la hora de la persona, para comparar con los días de la campaña.
    static func dia(_ fecha: Date, zona: TimeZone = .current) -> String {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = zona
        let c = calendario.dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", locale: Locale(identifier: "en_US_POSIX"), c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// El mediodía de un día «AAAA-MM-DD», para pintarlo. `nil` si no es un día de verdad.
    static func fecha(_ dia: String, zona: TimeZone = .current) -> Date? {
        let partes = dia.split(separator: "-").compactMap { Int($0) }
        guard dia.count == 10, partes.count == 3 else { return nil }
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = zona
        let componentes = DateComponents(year: partes[0], month: partes[1], day: partes[2], hour: 12)
        guard let fecha = calendario.date(from: componentes), Self.dia(fecha, zona: zona) == dia else { return nil }
        return fecha
    }

    /// Si la campaña le toca a este público hoy y en este momento de la app.
    static func leToca(_ campana: ProCampaign, a publico: Publico, en momento: Momento, hoy: String) -> Bool {
        guard campana.moments.contains(momento.rawValue),
              fecha(campana.startsOn) != nil, fecha(campana.endsOn) != nil,
              campana.startsOn <= hoy, hoy <= campana.endsOn else { return false }
        switch publico {
        case .estuvo:
            return campana.audience.contains("hadPro")
                && [StoreKitManager.proYearlyID, StoreKitManager.proMonthlyID].contains(campana.productId)
        case .loTiene:
            return campana.audience.contains("hasPro") && campana.productId == StoreKitManager.proYearlyID
        }
    }

    // MARK: Tope de frecuencia del aviso

    /// Como mucho `maxTimes` veces cada `perDays` días de calendario. `vistas`: cuándo se enseñó antes.
    static func puedeAvisar(vistas: [Date], tope: ProCampaign.FrequencyCap, ahora: Date, calendario: Calendar = .current) -> Bool {
        guard tope.maxTimes > 0, tope.perDays > 0 else { return false }
        let hoy = calendario.startOfDay(for: ahora)
        let recientes = vistas.filter { vista in
            let dias = calendario.dateComponents([.day], from: calendario.startOfDay(for: vista), to: hoy).day ?? 0
            return dias < tope.perDays
        }
        return recientes.count < tope.maxTimes
    }
}
