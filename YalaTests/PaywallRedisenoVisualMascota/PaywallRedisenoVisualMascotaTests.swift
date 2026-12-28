//
//  PaywallRedisenoVisualMascotaTests.swift
//  YalaTests
//
//  Rediseño visual del paywall (card YAL-637): el botón con un solo nombre, «Hoy pagas» con el cero en la moneda de la
//  tienda, la línea de tiempo en orden de calendario, la línea del anual con su equivalente y su ahorro, la vitrina de
//  funciones y los textos en los 16 idiomas.
//

import Foundation
import Testing
@testable import Yala

struct PaywallRedisenoVisualMascotaTests {

    /// Un «ahora» fijo: 20-dic-2026 a las 12:00 en Lima.
    private static let lima: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return c
    }()
    private static func fecha(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        lima.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    // MARK: - Botón único

    @Test func elBoton_tieneUnSoloNombrePorEstado() {
        #expect(PaywallBotonLogic.estado(procesando: false, diasDePrueba: 30, pruebaEsUnMes: true) == .mesGratis)
        #expect(PaywallBotonLogic.estado(procesando: false, diasDePrueba: 7, pruebaEsUnMes: false) == .diasGratis(7))
        #expect(PaywallBotonLogic.estado(procesando: false, diasDePrueba: nil, pruebaEsUnMes: false) == .sinPrueba)
        #expect(PaywallBotonLogic.estado(procesando: false, diasDePrueba: nil, pruebaEsUnMes: true) == .sinPrueba,
                "Sin derecho a la prueba no se promete el mes gratis")
        #expect(PaywallBotonLogic.estado(procesando: true, diasDePrueba: 30, pruebaEsUnMes: true) == .procesando)
    }

    // MARK: - Línea de tiempo

    @Test func laLineaDeTiempo_vaEnOrdenDeCalendario_conElAviso() {
        let cobro = Self.fecha(2027, 1, 20)
        let aviso = Self.fecha(2027, 1, 18, 10)
        let pasos = PaywallLineaDeTiempoLogic.pasos(cobro: cobro, aviso: aviso, calendar: Self.lima)
        #expect(pasos == [.hoy, .aviso(aviso), .cancelaHasta(Self.fecha(2027, 1, 19)), .cobro(cobro)])
    }

    @Test func laLineaDeTiempo_sinAviso_noLoPromete_yElUltimoDiaVaAntesDelCobro() {
        let cobro = Self.fecha(2027, 1, 20)
        let pasos = PaywallLineaDeTiempoLogic.pasos(cobro: cobro, aviso: nil, calendar: Self.lima)
        #expect(pasos == [.hoy, .cancelaHasta(Self.fecha(2027, 1, 19)), .cobro(cobro)])
        // Antes, «Hasta un día antes» iba DESPUÉS del cobro: el último día para cancelar nunca puede ir detrás.
        let indiceCancela = pasos.firstIndex { if case .cancelaHasta = $0 { return true } else { return false } }
        let indiceCobro = pasos.firstIndex { if case .cobro = $0 { return true } else { return false } }
        #expect((indiceCancela ?? 99) < (indiceCobro ?? -1))
    }

    @Test func unAvisoQueNoCaeAntesDelCobro_noEntra() {
        let cobro = Self.fecha(2027, 1, 20)
        let pasos = PaywallLineaDeTiempoLogic.pasos(cobro: cobro, aviso: Self.fecha(2027, 1, 21), calendar: Self.lima)
        #expect(!pasos.contains { if case .aviso = $0 { return true } else { return false } })
    }

    @Test func laLineaDeTiempo_usaLaMismaFechaDeAvisoQueSeAgenda() throws {
        // La misma regla que agenda el aviso de verdad: dos días antes del cobro.
        let cobro = Self.fecha(2027, 1, 20)
        let aviso = try #require(SetupCompleteTrialOfferLogic.reminderDate(chargeDate: cobro, calendar: Self.lima))
        let pasos = PaywallLineaDeTiempoLogic.pasos(cobro: cobro, aviso: aviso, calendar: Self.lima)
        #expect(pasos.count == 4)
        #expect(Self.lima.component(.day, from: aviso) == 18)
    }

    // MARK: - La línea del anual

    @Test func elAnual_diceSuEquivalenteYSuAhorro_debajoDelImporte() {
        #expect(PaywallPlanLineaLogic.linea(esAnual: true, equivalenteMensual: "S/ 8.32", ahorroPorcentaje: 35)
                == .equivalenteYAhorro("S/ 8.32", 35))
        #expect(PaywallPlanLineaLogic.linea(esAnual: true, equivalenteMensual: "S/ 8.32", ahorroPorcentaje: nil)
                == .soloEquivalente("S/ 8.32"))
        #expect(PaywallPlanLineaLogic.linea(esAnual: true, equivalenteMensual: "S/ 8.32", ahorroPorcentaje: 0)
                == .soloEquivalente("S/ 8.32"), "Un ahorro de 0 % no se anuncia")
        #expect(PaywallPlanLineaLogic.linea(esAnual: false, equivalenteMensual: "S/ 12.90", ahorroPorcentaje: 35) == nil)
        #expect(PaywallPlanLineaLogic.linea(esAnual: true, equivalenteMensual: nil, ahorroPorcentaje: 35) == nil)
    }

    @Test func elAhorro_salDeLosPreciosRealesDeLaTienda() {
        // Perú: S/ 12.90 al mes y S/ 99.90 al año (medido en la tienda el 18-dic-2026).
        #expect(PaywallPricingLogic.yearlySavingsPercent(monthly: Decimal(string: "12.90") ?? 0,
                                                         yearly: Decimal(string: "99.90") ?? 0) == 35)
    }

    // MARK: - Importes en la moneda de la tienda

    @Test func elCero_seEscribeComoElPrecio() {
        #expect(PaywallMontoLogic.monto(0, comoEn: "S/ 99.90") == "S/ 0.00")
        #expect(PaywallMontoLogic.monto(0, comoEn: "$29.99") == "$0.00")
        #expect(PaywallMontoLogic.monto(0, comoEn: "29,99 €") == "0,00 €")
        #expect(PaywallMontoLogic.monto(0, comoEn: "¥1,200") == "¥0", "Sin decimales en la tienda, sin decimales aquí")
        #expect(PaywallMontoLogic.monto(Decimal(string: "18.5") ?? 0, comoEn: "S/ 99.90") == "S/ 18.50")
        #expect(PaywallMontoLogic.monto(0, comoEn: "Gratis") == nil)
    }

    // MARK: - Vitrina

    @Test func laVitrina_rotaEnBucle_yEmpiezaPorApuntarHablando() {
        let todas = PaywallVitrinaLogic.Funcion.allCases
        #expect(todas.first == .voz)
        var f = PaywallVitrinaLogic.Funcion.voz
        for _ in todas { f = PaywallVitrinaLogic.siguiente(f) }
        #expect(f == .voz)
    }

    @Test func conReducirMovimiento_laDemostracionSeVeQuietaEnSuResultado() {
        #expect(PaywallVitrinaLogic.avance(segundos: 0, reducirMovimiento: true) == 1)
        #expect(PaywallVitrinaLogic.avance(segundos: 0, reducirMovimiento: false) == 0)
        #expect(PaywallVitrinaLogic.avance(segundos: 99, reducirMovimiento: false) == 1)
    }

    // MARK: - Textos

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let recursos = raiz.appendingPathComponent("Yala/Resources")

    private static func tabla(_ idioma: String) throws -> [String: String] {
        let url = recursos.appendingPathComponent("\(idioma).lproj/PaywallRedisenoVisual.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String], "\(idioma) sin PaywallRedisenoVisual.strings")
    }

    /// Los especificadores de formato de un texto, en orden: `%@`, `%lld`, `%1$@`, `%%`…
    private static func especificadores(_ texto: String) throws -> [String] {
        let patron = try NSRegularExpression(pattern: #"%(\d\$)?(lld|@|%)"#)
        let rango = NSRange(texto.startIndex..., in: texto)
        return patron.matches(in: texto, range: rango).compactMap { Range($0.range, in: texto).map { String(texto[$0]) } }
            .sorted()
    }

    @Test func losTextos_estanEnLosDieciseisIdiomas_conLosMismosHuecos() throws {
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: Self.recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let base = try Self.tabla("es-419")
        for idioma in idiomas {
            let datos = try Self.tabla(idioma.replacingOccurrences(of: ".lproj", with: ""))
            #expect(datos.count == PaywallRedisenoVisualText.claves.count, "\(idioma): claves de más o de menos")
            for clave in PaywallRedisenoVisualText.claves {
                let valor = datos["paywallRV.\(clave)"] ?? ""
                #expect(!valor.isEmpty, "\(idioma) sin \(clave)")
                #expect(try Self.especificadores(valor) == Self.especificadores(base["paywallRV.\(clave)"] ?? ""),
                        "\(idioma) · \(clave): los huecos no casan con es-419")
            }
        }
    }

    @Test func enEspanol_dicenLoAprobado() throws {
        let datos = try Self.tabla("es-419")
        #expect(datos["paywallRV.cta.mesGratis"] == "Empezar mi mes gratis")
        #expect(datos["paywallRV.hoy.titulo"] == "Hoy pagas")
        #expect(datos["paywallRV.plan.anualEquivalenteAhorro"] == "Sale a %1$@ al mes · ahorras %2$lld %%")
        #expect(datos["paywallRV.hoy.aviso"] == "Te avisamos 2 días antes.")
        let anual = String(format: datos["paywallRV.plan.anualEquivalenteAhorro"] ?? "", "S/ 8.32", 35)
        #expect(anual == "Sale a S/ 8.32 al mes · ahorras 35 %")
        // es y pt son copia de sus referencias completas.
        #expect(try Self.tabla("es") == datos)
        #expect(try Self.tabla("pt") == Self.tabla("pt-BR"))
        // Voseo solo en es-AR.
        #expect(try Self.tabla("es-AR")["paywallRV.hoy.titulo"] == "Hoy pagás")
    }

    // MARK: - Cableado

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    @Test func elCuerpoDelPaywall_llevaLaVitrina_hoyPagas_yLaLineaDespuesDelBoton() throws {
        let componentes = try Self.fuente("Yala/App/Views/Subscription/ProPurchaseComponents.swift")
        let inicio = try #require(componentes.range(of: "struct ProPaywallBody: View {"))
        let fin = try #require(componentes.range(of: "struct ProPaywallHeader: View {"))
        let cuerpo = String(componentes[inicio.upperBound..<fin.lowerBound])
        #expect(cuerpo.contains("PaywallVitrinaPro(referencia:"))
        #expect(cuerpo.contains("PaywallPlanesPicker(offers: offers, selectedID: $selectedID, rebaja: oferta?.precio)"))
        #expect(cuerpo.contains("PaywallHoyPagasCard(offer: offer, rebaja:"))
        #expect(!cuerpo.contains("ProIncludedGrid()"), "La vitrina sustituye a la rejilla en el paywall")
        #expect(!cuerpo.contains("L10n.UXL15.startTrialOneMonth"), "Volvió el botón con otro nombre")
        let hoy = try #require(cuerpo.range(of: "PaywallHoyPagasCard(offer: offer, rebaja:"))
        let boton = try #require(cuerpo.range(of: "YalaPrimaryButton(ctaTitle"))
        let linea = try #require(cuerpo.range(of: "ProTrialTimeline(offer: offer)"))
        #expect(hoy.lowerBound < boton.lowerBound, "«Hoy pagas» va justo sobre el botón")
        #expect(boton.lowerBound < linea.lowerBound, "La línea de tiempo va después del botón")
    }

    @Test func unaSolaGota_porPantalla() throws {
        let componentes = try Self.fuente("Yala/App/Views/Subscription/ProPurchaseComponents.swift")
        // La cabecera pinta la estrella solo con la mascota apagada: con ella encendida, la Gota vive en la vitrina.
        #expect(componentes.contains("if !appPreferences.muestraMascota(en: .pro) {\n                MascotaProEstrella()"))
        let vistas = try Self.fuente("Yala/App/Views/Subscription/PaywallRedisenoVisual/PaywallRedisenoVisualViews.swift")
        #expect(vistas.contains("animada: activa)"), "Solo la Gota de la función a la vista se mueve")
    }

    @Test func laHojaDelFinalDePrimerosPasos_noUsaElCuerpoNuevo() throws {
        // Es de la sesión YAL-639: este rediseño no la toca.
        let hoja = try Self.fuente("Yala/App/Views/Subscription/SetupCompleteTrialOfferSheet.swift")
        #expect(!hoja.contains("PaywallHoyPagasCard"))
        #expect(!hoja.contains("PaywallVitrinaPro"))
    }
}
