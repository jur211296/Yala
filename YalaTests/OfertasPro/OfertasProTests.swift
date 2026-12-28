//
//  OfertasProTests.swift
//  YalaTests
//
//  Ofertas de Yala Pro (YAL-42): a quién le toca una campaña, hasta cuándo, cuántas veces se avisa y qué pasa si algo falla.
//  Cada «sí» con el vecino que NO debe dar lo mismo.
//

import Foundation
import StoreKit
import Testing

@testable import Yala

@MainActor
private enum Muestra {
    static func campana(
        id: String = "ano-nuevo", producto: String = "com.yala.pro.yearly", publico: [String] = ["hadPro", "hasPro"],
        momentos: [String] = ["proPage", "panelNotice"], desde: String = "2026-12-28", hasta: String = "2027-01-06",
        tope: ProCampaign.FrequencyCap = .init(maxTimes: 1, perDays: 3)
    ) -> ProCampaign {
        ProCampaign(id: id, title: ["es": "Oferta de Año Nuevo", "en": "New Year offer", "pt-BR": "Oferta de Ano Novo"],
                    productId: producto, offerId: "oferta", audience: publico, moments: momentos, startsOn: desde,
                    endsOn: hasta, frequencyCap: tope)
    }

    static let precio = OfertaProPrecio(
        productID: StoreKitManager.proYearlyID, esAnual: true, via: .promocional(offerID: "oferta"), precio: "$19.99",
        precioNormal: "$29.99", modo: .pagoUnico, unidad: .ano, porPeriodo: 1, periodos: 1)

    static func plan(anual: Bool, prueba: Bool = false, renuevaAnual: Bool? = nil) -> ProActivePlan {
        ProActivePlan(isYearly: anual, expirationDate: .now, isTrial: prueba, willAutoRenew: true, renewsYearly: renuevaAnual)
    }

    static func fecha(_ dia: String, hora: Int = 12) -> Date {
        let base = ProCampaignLogic.fecha(dia)!
        return Calendar.current.date(bySettingHour: hora, minute: 0, second: 0, of: base)!
    }
}

// MARK: - A quién le toca

@MainActor
@Suite("Ofertas de Pro · a quién le toca")
struct OfertasProPublicoTests {
    typealias L = ProCampaignLogic

    @Test("Nunca tuvo Pro, o aún tiene la prueba: ninguna campaña")
    func nunca() {
        #expect(L.publico(esPro: false, plan: nil, vuelve: false, tieneCompra: false) == nil)
        #expect(L.publico(esPro: false, plan: nil, vuelve: false, tieneCompra: true) == nil)
    }

    @Test("Ya estuvo: con una compra en este Apple ID sí; sin ella no hay nada que firmar")
    func estuvo() {
        #expect(L.publico(esPro: false, plan: nil, vuelve: true, tieneCompra: true) == .estuvo)
        #expect(L.publico(esPro: false, plan: nil, vuelve: true, tieneCompra: false) == nil)
    }

    @Test("Pro hoy: solo el mensual pagado que no va ya al anual")
    func loTiene() {
        #expect(L.publico(esPro: true, plan: Muestra.plan(anual: false), vuelve: false, tieneCompra: true) == .loTiene)
        #expect(L.publico(esPro: true, plan: Muestra.plan(anual: true), vuelve: false, tieneCompra: true) == nil)
        #expect(L.publico(esPro: true, plan: Muestra.plan(anual: true, renuevaAnual: false), vuelve: false, tieneCompra: true) == nil)
        #expect(L.publico(esPro: true, plan: Muestra.plan(anual: false, renuevaAnual: true), vuelve: false, tieneCompra: true) == nil)
        #expect(L.publico(esPro: true, plan: Muestra.plan(anual: false, prueba: true), vuelve: false, tieneCompra: true) == nil)
        // Pro de la cuenta de Yala: sin plan en este Apple ID.
        #expect(L.publico(esPro: true, plan: nil, vuelve: false, tieneCompra: true) == nil)
    }

    @Test("El público, el momento y el producto de la campaña mandan")
    func campana() {
        let hoy = "2026-12-30"
        #expect(L.leToca(Muestra.campana(), a: .estuvo, en: .proPage, hoy: hoy))
        #expect(!L.leToca(Muestra.campana(publico: ["hasPro"]), a: .estuvo, en: .proPage, hoy: hoy))
        #expect(!L.leToca(Muestra.campana(publico: ["hadPro"]), a: .loTiene, en: .proPage, hoy: hoy))
        #expect(!L.leToca(Muestra.campana(momentos: ["proPage"]), a: .estuvo, en: .panelNotice, hoy: hoy))
        #expect(!L.leToca(Muestra.campana(publico: ["neverHadPro"]), a: .estuvo, en: .proPage, hoy: hoy))
        // Una campaña del mensual: a quien vuelve sí, a quien ya lo tiene no.
        let mensual = Muestra.campana(producto: StoreKitManager.proMonthlyID)
        #expect(L.leToca(mensual, a: .estuvo, en: .proPage, hoy: hoy))
        #expect(!L.leToca(mensual, a: .loTiene, en: .proPage, hoy: hoy))
        #expect(!L.leToca(Muestra.campana(producto: "otro"), a: .estuvo, en: .proPage, hoy: hoy))
    }

    @Test("El primer y el último día cuentan; el de antes y el de después, no", arguments: [
        ("2026-12-27", false), ("2026-12-28", true), ("2027-01-06", true), ("2027-01-07", false),
    ])
    func fechas(_ hoy: String, _ sale: Bool) {
        #expect(L.leToca(Muestra.campana(), a: .estuvo, en: .proPage, hoy: hoy) == sale)
    }

    @Test("El día es el de la persona: el mismo instante es otro día en Lima y en Tokio")
    func husos() throws {
        let instante = Date(timeIntervalSince1970: 1_798_776_000) // 2027-01-01 04:00 UTC
        #expect(L.dia(instante, zona: try #require(TimeZone(identifier: "America/Lima"))) == "2026-12-31")
        #expect(L.dia(instante, zona: try #require(TimeZone(identifier: "Asia/Tokyo"))) == "2027-01-01")
    }

    @Test("Una fecha que no existe no vale", arguments: ["2027-02-30", "2027-1-6", "mañana", ""])
    func fechaMala(_ dia: String) {
        #expect(L.fecha(dia) == nil)
        #expect(!L.leToca(Muestra.campana(hasta: dia), a: .estuvo, en: .proPage, hoy: "2026-12-30"))
    }

    @Test("El título: idioma exacto, luego su base, al final inglés", arguments: [
        ("es-419", "Oferta de Año Nuevo"), ("es_PE", "Oferta de Año Nuevo"), ("pt-BR", "Oferta de Ano Novo"),
        ("pt-PT", "New Year offer"), ("zh-Hans-CN", "New Year offer"), ("en-GB", "New Year offer"),
    ])
    func titulo(_ idioma: String, _ esperado: String) {
        #expect(Muestra.campana().titulo(idioma: idioma) == esperado)
    }
}

// MARK: - Lo que se enseña

@MainActor
@Suite("Ofertas de Pro · banda y aviso", .serialized)
struct OfertasProVisiblesTests {

    @MainActor private final class Reloj { var hora = Muestra.fecha("2026-12-30") }

    private func defaults() throws -> UserDefaults {
        let nombre = "ofertas-pro-\(UUID().uuidString)"
        return try #require(testDefaults(suiteName: nombre))
    }

    private func ofertas(
        _ campanas: [ProCampaign], publico: ProCampaignLogic.Publico? = .estuvo, conPrecio: Bool = true,
        defaults: UserDefaults, reloj: Reloj? = nil, releer: @escaping @MainActor () -> Void = {}
    ) -> OfertasPro {
        let reloj = reloj ?? Reloj()
        let ofertas = OfertasPro(defaults: defaults, publico: { publico }, precio: { _, _ in conPrecio ? Muestra.precio : nil },
                                 ahora: { reloj.hora }, releerConfig: releer)
        ofertas.usar(campanas)
        return ofertas
    }

    @Test("Sin campaña, sin público o sin la oferta en la App Store, nada")
    func nada() throws {
        let d = try defaults()
        #expect(ofertas([], defaults: d).visible(en: .proPage) == nil)
        #expect(ofertas([Muestra.campana()], publico: nil, defaults: d).visible(en: .proPage) == nil)
        #expect(ofertas([Muestra.campana()], publico: nil, defaults: d).enElPanel == nil)
        #expect(ofertas([Muestra.campana()], conPrecio: false, defaults: d).visible(en: .proPage) == nil)
        #expect(ofertas([Muestra.campana()], defaults: d).visible(en: .proPage)?.precio == Muestra.precio)
    }

    @Test("Gana la primera de la lista que le toque")
    func orden() throws {
        let lista = [Muestra.campana(id: "futura", desde: "2027-02-01", hasta: "2027-02-10"),
                     Muestra.campana(id: "una"), Muestra.campana(id: "dos")]
        #expect(ofertas(lista, defaults: try defaults()).visible(en: .proPage)?.campana.id == "una")
    }

    @Test("Quien llega desde el aviso ve la oferta en la página aunque la campaña solo pida el Panel")
    func desdeElAviso() throws {
        let ofertas = ofertas([Muestra.campana(momentos: ["panelNotice"])], defaults: try defaults())
        #expect(ofertas.enLaPagina(origen: "profile") == nil)
        #expect(ofertas.enLaPagina(origen: OfertasPro.origenAviso)?.campana.id == "ano-nuevo")
    }

    @Test("El aviso respeta su tope: una vez cada tres días, también tras cerrar la app")
    func tope() throws {
        let d = try defaults()
        let reloj = Reloj()
        let primera = ofertas([Muestra.campana()], defaults: d, reloj: reloj)
        let oferta = try #require(primera.enElPanel)
        primera.avisoEnsenado(oferta)
        primera.avisoEnsenado(oferta)
        // Sigue a la vista ese día en el mismo arranque; en otro, el tope ya está gastado.
        #expect(primera.enElPanel != nil)
        #expect(ofertas([Muestra.campana()], defaults: d, reloj: reloj).enElPanel == nil)
        reloj.hora = Muestra.fecha("2027-01-01", hora: 23)
        #expect(ofertas([Muestra.campana()], defaults: d, reloj: reloj).enElPanel == nil)
        #expect(primera.enElPanel == nil)
        reloj.hora = Muestra.fecha("2027-01-02", hora: 1)
        #expect(ofertas([Muestra.campana()], defaults: d, reloj: reloj).enElPanel != nil)
        // La banda de la página no tiene tope.
        #expect(ofertas([Muestra.campana()], defaults: d, reloj: reloj).visible(en: .proPage) != nil)
    }

    @Test("Con dos veces permitidas, la tercera espera")
    func topeDeDos() {
        let tope = ProCampaign.FrequencyCap(maxTimes: 2, perDays: 7)
        let ahora = Muestra.fecha("2026-12-30")
        #expect(ProCampaignLogic.puedeAvisar(vistas: [Muestra.fecha("2026-12-28")], tope: tope, ahora: ahora))
        #expect(!ProCampaignLogic.puedeAvisar(
            vistas: [Muestra.fecha("2026-12-28"), Muestra.fecha("2026-12-29")], tope: tope, ahora: ahora))
        #expect(!ProCampaignLogic.puedeAvisar(vistas: [], tope: .init(maxTimes: 0, perDays: 7), ahora: ahora))
    }

    @Test("Cerrar el aviso lo quita del Panel y no de la página")
    func cerrar() throws {
        let ofertas = ofertas([Muestra.campana()], defaults: try defaults())
        let oferta = try #require(ofertas.enElPanel)
        ofertas.avisoEnsenado(oferta)
        ofertas.cerrarAviso(oferta)
        #expect(ofertas.enElPanel == nil)
        #expect(ofertas.visible(en: .proPage) != nil)
    }

    @Test("Una oferta que el servidor rechaza se va de la página y del Panel")
    func retirar() throws {
        var relecturas = 0
        let ofertas = ofertas([Muestra.campana()], defaults: try defaults(), releer: { relecturas += 1 })
        ofertas.retirar(try #require(ofertas.visible(en: .proPage)))
        #expect(ofertas.visible(en: .proPage) == nil)
        #expect(ofertas.enElPanel == nil)
        #expect(relecturas == 1)
    }
}

// MARK: - La configuración remota

@MainActor
@Suite("Ofertas de Pro · configuración remota")
struct OfertasProConfigTests {

    private func wire(_ json: String) throws -> RemoteConfigWireResponse {
        try JSONDecoder().decode(RemoteConfigWireResponse.self, from: Data(json.utf8))
    }

    private static let buena = """
    {"id":"ejemplo","title":{"es":"Oferta","en":"Offer"},"productId":"com.yala.pro.yearly","offerId":"o",
     "audience":["hadPro"],"moments":["proPage"],"startsOn":"2026-12-28","endsOn":"2027-01-06",
     "frequencyCap":{"maxTimes":1,"perDays":3},"campoNuevo":true}
    """

    @Test("La lista del contrato se lee entera")
    func contrato() throws {
        let campanas = try #require(try wire("{\"pro\":{\"campaigns\":[\(Self.buena)]}}").pro?.campaigns)
        #expect(campanas.map(\.id) == ["ejemplo"])
        #expect(campanas.first?.frequencyCap == .init(maxTimes: 1, perDays: 3))
    }

    @Test("Una campaña rara se descarta sola y no se lleva los interruptores ni a sus vecinas", arguments: [
        "{\"campaigns\":[{\"id\":7},\(buena)]}", "{\"campaigns\":\"nada\"}", "{\"campaigns\":null}", "[]", "3", "{}",
    ])
    func rara(_ pro: String) throws {
        let leido = try wire("{\"flags\":{\"groupsBackendRolloutPercent\":100},\"pro\":\(pro)}")
        #expect(leido.flags?.groupsBackendRolloutPercent == 100)
        #expect(leido.pro?.campaigns.map(\.id) == (pro.contains("ejemplo") ? ["ejemplo"] : []))
    }

    @Test("Contra un gateway sin desplegar no hay clave `pro`, y una copia guardada antes sigue valiendo")
    func ausente() throws {
        #expect(try wire("{\"flags\":{}}").pro == nil)
        let vieja = Data("{\"groupsBackendRolloutPercent\":100,\"fetchedAt\":0}".utf8)
        let copia = try JSONDecoder().decode(RemoteFlagsSnapshot.self, from: vieja)
        #expect(copia.pro == nil && copia.groupsBackendRolloutPercent == 100)
    }

    @Test("La copia guardada conserva las campañas")
    func idaYVuelta() throws {
        let copia = RemoteFlagsSnapshot(pro: .init(campaigns: [Muestra.campana()]), fetchedAt: .now)
        let leida = try JSONDecoder().decode(RemoteFlagsSnapshot.self, from: JSONEncoder().encode(copia))
        #expect(leida.pro?.campaigns == [Muestra.campana()])
    }
}

// MARK: - La firma

@MainActor
@Suite("Ofertas de Pro · firma del gateway")
struct FirmaDeOfertaClientTests {

    private final class Red: SyncHTTPSession, @unchecked Sendable {
        var respuestas: [(Int, String)]
        var peticiones: [URLRequest] = []
        init(_ respuestas: [(Int, String)]) { self.respuestas = respuestas }
        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            peticiones.append(request)
            guard !respuestas.isEmpty else { throw URLError(.notConnectedToInternet) }
            let (estado, cuerpo) = respuestas.removeFirst()
            let respuesta = HTTPURLResponse(url: request.url!, statusCode: estado, httpVersion: nil, headerFields: nil)!
            return (Data(cuerpo.utf8), respuesta)
        }
    }

    @MainActor private final class Sesion { var tokens = ["uno", "dos"]; var olvidados: [String] = [] }

    private func cliente(_ red: Red, _ sesion: Sesion) -> FirmaDeOfertaClient {
        FirmaDeOfertaClient(baseURL: URL(string: "https://ejemplo.pe")!, urlSession: red,
                            token: { sesion.tokens.removeFirst() }, olvidarToken: { sesion.olvidados.append($0) })
    }

    private static let firma = "{\"campaignId\":\"c\",\"productId\":\"p\",\"offerId\":\"o\",\"jws\":\"a.b.c\"}"
    private static func error(_ code: String) -> String { "{\"error\":{\"type\":\"x\",\"code\":\"\(code)\",\"message\":\"m\"}}" }

    @Test("Manda la campaña y la transacción como texto, con la sesión de App Attest en Authorization")
    func peticion() async throws {
        let red = Red([(200, Self.firma)])
        let firma = try await cliente(red, Sesion()).firmar(campaignID: "c", transactionID: 2_000_000_123_456_789)
        #expect(firma == FirmaDeOferta(campaignId: "c", productId: "p", offerId: "o", jws: "a.b.c"))
        let peticion = try #require(red.peticiones.first)
        #expect(peticion.url?.path == "/v1/pro/offer-signature" && peticion.httpMethod == "POST")
        #expect(peticion.value(forHTTPHeaderField: "Authorization") == "Bearer uno")
        let cuerpo = try JSONDecoder().decode([String: String].self, from: try #require(peticion.httpBody))
        #expect(cuerpo == ["campaignId": "c", "transactionId": "2000000123456789"])
    }

    @Test("Con un 401 olvida ese token y reintenta una vez; con dos, para")
    func attest() async throws {
        let red = Red([(401, Self.error("yala_attest_invalid")), (200, Self.firma)])
        let sesion = Sesion()
        _ = try await cliente(red, sesion).firmar(campaignID: "c", transactionID: 1)
        #expect(sesion.olvidados == ["uno"])
        #expect(red.peticiones.last?.value(forHTTPHeaderField: "Authorization") == "Bearer dos")
        let otra = Red([(401, "{}"), (401, "{}"), (200, Self.firma)])
        await #expect(throws: FirmaDeOfertaError.pasajero) {
            try await cliente(otra, Sesion()).firmar(campaignID: "c", transactionID: 1)
        }
        #expect(otra.peticiones.count == 2)
    }

    @Test("Qué quita la oferta y qué se puede reintentar", arguments: [
        (403, "pro_campaign_not_active", FirmaDeOfertaError.retirada),
        (503, "pro_offers_not_configured", .retirada),
        (503, "yala_unavailable", .pasajero), (500, "yala_unavailable", .pasajero),
        (429, "yala_quota_burst", .pasajero), (400, "yala_bad_request", .pasajero), (200, "sin firma", .pasajero),
    ])
    func errores(_ estado: Int, _ code: String, _ esperado: FirmaDeOfertaError) async {
        await #expect(throws: esperado) {
            try await cliente(Red([(estado, Self.error(code))]), Sesion()).firmar(campaignID: "c", transactionID: 1)
        }
    }

    @Test("Sin red es pasajero: la oferta sigue")
    func sinRed() async {
        await #expect(throws: FirmaDeOfertaError.pasajero) {
            try await cliente(Red([]), Sesion()).firmar(campaignID: "c", transactionID: 1)
        }
    }
}

// MARK: - Precio, textos y cableado

@MainActor
@Suite("Ofertas de Pro · precio, textos y cableado")
struct OfertasProTextosTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    private func precio(_ modo: OfertaProPrecio.Modo, _ unidad: OfertaProPrecio.Unidad, _ n: Int, periodos: Int = 1) -> OfertaProPrecio {
        OfertaProPrecio(productID: "p", esAnual: true, via: .promocional(offerID: "o"), precio: "$9.99", precioNormal: "$29.99",
                        modo: modo, unidad: unidad, porPeriodo: n, periodos: periodos)
    }

    @Test("«El primer año» es un año pagado, no uno gratis ni seis meses")
    func primerAno() {
        #expect(precio(.pagoUnico, .ano, 1).esPrimerAno)
        #expect(precio(.cadaPeriodo, .ano, 1).esPrimerAno)
        #expect(precio(.pagoUnico, .mes, 12).esPrimerAno)
        #expect(!precio(.gratis, .ano, 1).esPrimerAno)
        #expect(!precio(.pagoUnico, .mes, 6).esPrimerAno)
        #expect(!precio(.cadaPeriodo, .ano, 1, periodos: 2).esPrimerAno)
    }

    @Test("El precio normal vuelve cuando acaba toda la oferta, no su primer periodo")
    func termina() {
        let hoy = Muestra.fecha("2026-12-28")
        #expect(precio(.pagoUnico, .ano, 1).termina(desde: hoy).map { ProCampaignLogic.dia($0) } == "2027-12-28")
        #expect(precio(.cadaPeriodo, .mes, 1, periodos: 3).termina(desde: hoy).map { ProCampaignLogic.dia($0) } == "2027-03-28")
        #expect(precio(.gratis, .semana, 2).termina(desde: hoy).map { ProCampaignLogic.dia($0) } == "2027-01-11")
    }

    @Test("La duración se dice en el idioma de la app")
    func duracion() {
        #expect(OfertasProText.duracion(precio(.pagoUnico, .mes, 6), locale: Locale(identifier: "es")) == "6 meses")
        #expect(OfertasProText.duracion(precio(.gratis, .mes, 1, periodos: 3), locale: Locale(identifier: "en")) == "3 months")
    }

    @Test("Solo se frena la hoja de recuperación: un cobro fallido o una subida de precio se siguen enseñando")
    func mensajesDeApple() {
        #expect(!MensajesDeApple.seEnsena(.winBackOffer))
        #expect(MensajesDeApple.seEnsena(.billingIssue))
        #expect(MensajesDeApple.seEnsena(.priceIncreaseConsent))
        #expect(MensajesDeApple.seEnsena(.generic))
    }

    @Test("Los errores de oferta de Apple no se confunden con un fallo de compra normal")
    func erroresDeApple() {
        #expect(StoreKitManager.esErrorDeOferta(Product.PurchaseError.ineligibleForOffer))
        #expect(StoreKitManager.esErrorDeOferta(Product.PurchaseError.invalidOfferSignature))
        #expect(!StoreKitManager.esErrorDeOferta(Product.PurchaseError.productUnavailable))
        #expect(!StoreKitManager.esErrorDeOferta(StoreKitError.userCancelled))
    }

    private static let locales = [
        "es-419", "es", "es-ES", "es-AR", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt-BR", "pt", "pt-PT", "zh-Hans",
    ]

    @Test("La tabla OfertasPro, con las mismas claves y los mismos huecos en los 16 idiomas", arguments: locales)
    func tabla(_ locale: String) throws {
        func tabla(_ l: String) throws -> [String: String] {
            let url = Self.root.appendingPathComponent("Yala/Resources/\(l).lproj/OfertasPro.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String])
        }
        func huecos(_ texto: String) -> Set<Substring> { Set(texto.matches(of: /%(?:\d\$)?@/).map(\.output)) }
        let referencia = try tabla("es")
        let aqui = try tabla(locale)
        #expect(referencia.count == 26)
        #expect(Set(aqui.keys) == Set(referencia.keys))
        for (clave, texto) in aqui {
            #expect(!texto.isEmpty && huecos(texto) == huecos(referencia[clave] ?? ""), "\(locale): \(clave)")
        }
    }

    @Test("La página lleva la banda y el código; las hojas de oferta, no; y StoreKitManager escucha a Apple")
    func cableado() throws {
        let pagina = try Self.source("Yala/App/Views/Settings/SubscriptionView.swift")
        #expect(pagina.contains("store.beginCodeRedemption()\n                    showCodeRedemption = true"))
        // Se compra lo que se pintó, no lo que toque al tocar.
        #expect(pagina.contains("onPurchase: { Task { await purchaseSelected(oferta) } }"))
        #expect(pagina.contains("private func purchaseSelected(_ oferta: OfertaProVisible?) async {"))
        #expect(pagina.contains("private var oferta: OfertaProVisible? { ofertas.enLaPagina(origen: source) }"))
        #expect(pagina.contains("if let oferta, oferta.precio.productID == offerID {"))
        for hoja in ["ProTrialOfferSheet", "SetupCompleteTrialOfferSheet"] {
            #expect(!(try Self.source("Yala/App/Views/Subscription/\(hoja).swift")).contains("onRedeemCode"))
        }
        #expect(try Self.source("Yala/App/Services/StoreKitManager.swift").contains("messageListener = MensajesDeApple.escuchar()"))
        #expect(try Self.source("Yala/Services/CloudSync/CloudRemoteConfig.swift")
            .contains("if defaults === UserDefaults.standard { OfertasPro.shared.recargar() }"))
        #expect(try Self.source("Yala/App/Views/Panel/PanelView.swift").contains("|| OfertasPro.shared.enElPanel != nil"))
    }
}
