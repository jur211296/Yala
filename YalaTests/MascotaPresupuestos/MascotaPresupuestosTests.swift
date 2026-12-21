//
//  MascotaPresupuestosTests.swift
//  YalaTests
//
//  Pieza 7 de la mascota Yala IA (card YAL-453): la tarjeta de presupuesto cerca o pasado (punto 16) sale una vez por
//  presupuesto, período y nivel, nunca en un «Único» ni en un período que no está en curso, y sin cifras con «Ocultar
//  montos»; la frase del banner (punto 11); el aviso de la oferta Pro solo si se puede agendar (punto 17); los textos en
//  los 16 idiomas y el cableado en cada sitio. Nombres ficticios y fechas fijas.
//

import Foundation
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct MascotaPresupuestosTests {

    private typealias L = MascotaPresupuestoAvisoLogic

    /// 15-dic-2026 a mediodía, en UTC: el «ahora» de todas las pruebas.
    private let ahora = Date(timeIntervalSince1970: 1_797_336_000)
    private var mesEnCurso: DateInterval {
        DateInterval(start: ahora.addingTimeInterval(-14 * 86_400), end: ahora.addingTimeInterval(16 * 86_400))
    }

    private func entrada(_ nombre: String = "Movilidad", pct: Double, periodo: BudgetPeriodType = .monthly,
                         activo: Bool = true, intervalo: DateInterval? = nil, id: UUID = UUID()) -> L.Entrada {
        L.Entrada(id: id, nombre: nombre, periodo: periodo, activo: activo, porcentaje: pct,
                  gastado: 600 * pct / 100, limite: 600, currencyCode: "PEN", intervalo: intervalo ?? mesEnCurso)
    }

    // MARK: - Punto 16 · cuándo sale

    @Test func losUmbrales_cercaDesde90_pasadoPorEncimaDe100() {
        #expect(L.nivel(entrada(pct: 89.9), now: ahora) == nil)
        #expect(L.nivel(entrada(pct: 90), now: ahora) == .cerca)
        #expect(L.nivel(entrada(pct: 100), now: ahora) == .cerca)
        #expect(L.nivel(entrada(pct: 100.5), now: ahora) == .pasado)
    }

    @Test func noSale_enUnUnico_niInactivo_niConElPeriodoCerrado() {
        #expect(L.nivel(entrada(pct: 150, periodo: .unique), now: ahora) == nil)
        #expect(L.nivel(entrada(pct: 150, activo: false), now: ahora) == nil)
        let mesPasado = DateInterval(start: ahora.addingTimeInterval(-60 * 86_400), end: ahora.addingTimeInterval(-30 * 86_400))
        #expect(L.nivel(entrada(pct: 150, intervalo: mesPasado), now: ahora) == nil)
    }

    @Test func saleUnaVezPorPresupuestoPeriodoYNivel() {
        let id = UUID()
        let cerca = entrada(pct: 92, id: id)
        guard let primero = L.siguiente([cerca], vistos: [], now: ahora) else {
            Issue.record("Al 92 % tiene que salir la tarjeta")
            return
        }
        #expect(primero.nivel == .cerca)
        // Vista la de «cerca», ya no vuelve en ese período…
        #expect(L.siguiente([cerca], vistos: [primero.clave], now: ahora) == nil)
        // …pero al pasarse sale la de «pasado», una vez.
        let pasado = entrada(pct: 110, id: id)
        let segundo = L.siguiente([pasado], vistos: [primero.clave], now: ahora)
        #expect(segundo?.nivel == .pasado)
        #expect(L.siguiente([pasado], vistos: [primero.clave, segundo?.clave ?? ""], now: ahora) == nil)
        // En el período siguiente, otra vez.
        let siguienteMes = DateInterval(start: mesEnCurso.end, end: mesEnCurso.end.addingTimeInterval(30 * 86_400))
        let otroMes = entrada(pct: 110, intervalo: siguienteMes, id: id)
        #expect(L.siguiente([otroMes], vistos: [segundo?.clave ?? ""], now: siguienteMes.start.addingTimeInterval(3600)) != nil)
    }

    @Test func unaALaVez_primeroElQueMasSePaso() {
        let a = entrada("Comidas", pct: 95)
        let b = entrada("Movilidad", pct: 130)
        let c = entrada("Ocio", pct: 160)
        #expect(L.siguiente([a, b, c], vistos: [], now: ahora)?.entrada.nombre == "Ocio")
        #expect(L.siguiente([a], vistos: [], now: ahora)?.entrada.nombre == "Comidas")
    }

    @Test func loVisto_seGuardaEnEsteDispositivo() {
        let defaults = makeIsolatedDefaults()
        #expect(L.vistos(defaults).isEmpty)
        L.marcarVisto("a|1|cerca", defaults)
        L.marcarVisto("a|1|cerca", defaults)
        #expect(L.vistos(defaults) == ["a|1|cerca"])
    }

    // MARK: - Punto 16 · qué dice

    private static func tieneCifra(_ texto: String) -> Bool { texto.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) } }

    private let formato: (Double, String) -> String = { String(format: "%@ %.2f", $1, $0) }

    @Test func laFrase_diceElExceso_yConMontosOcultos_ningunaCifra() throws {
        let aviso = try #require(L.siguiente([entrada(pct: 605)], vistos: [], now: ahora))
        let conMontos = L.frase(aviso, montosOcultos: false, locale: Locale(identifier: "es"), formato: formato)
        #expect(conMontos.contains("Movilidad"))
        #expect(conMontos.contains("PEN 3030.00"), "El exceso es lo gastado menos el límite: \(conMontos)")
        let sinMontos = L.frase(aviso, montosOcultos: true, locale: Locale(identifier: "es"), formato: formato)
        #expect(sinMontos.contains("Movilidad"))
        #expect(!Self.tieneCifra(sinMontos), "Con «Ocultar montos» no va ninguna cifra: \(sinMontos)")

        let cerca = try #require(L.siguiente([entrada(pct: 92)], vistos: [], now: ahora))
        let cercaSinMontos = L.frase(cerca, montosOcultos: true, locale: Locale(identifier: "es"), formato: formato)
        #expect(!Self.tieneCifra(cercaSinMontos), "Ni el porcentaje: \(cercaSinMontos)")
    }

    // MARK: - Punto 11 · el banner

    @Test func laPropuesta_prefiereUnPresupuestoNuevo_ySinMontosNoLlevaCifra() throws {
        let ajuste = CandidataPresupuesto(id: "a-1", clase: .ajuste, nombre: "Movilidad", monto: 700, limiteActual: 600,
                                          currencyCode: "PEN", totalesPorMes: [], budgetID: nil, subcategoryID: nil)
        let nuevo = CandidataPresupuesto(id: "n-1", clase: .nuevo, nombre: "Comidas", monto: 900, limiteActual: nil,
                                         currencyCode: "PEN", totalesPorMes: [], budgetID: nil, subcategoryID: nil)
        let primera = try #require(MascotaParaTiPropuesta.primera(.success([ajuste, nuevo])))
        #expect(primera.nombre == "Comidas")
        #expect(MascotaParaTiPropuesta.primera(.failure(.pocaHistoria)) == nil)
        #expect(MascotaParaTiPropuesta.primera(.success([])) == nil)
        let sinMonto = MascotaParaTiPropuesta.frase(primera, montosOcultos: true)
        #expect(sinMonto.contains("Comidas"))
        #expect(!Self.tieneCifra(sinMonto))
    }

    // MARK: - Punto 17 · el aviso de la prueba

    @Test func elAvisoDeLaPrueba_soloSiSePuedeAgendar() {
        let cobro = ahora.addingTimeInterval(30 * 86_400)
        #expect(MascotaProAvisoLogic.dice(mascota: true, puedeAvisar: true, cobro: cobro, now: ahora))
        #expect(!MascotaProAvisoLogic.dice(mascota: true, puedeAvisar: false, cobro: cobro, now: ahora), "Sin permiso no se promete")
        #expect(!MascotaProAvisoLogic.dice(mascota: true, puedeAvisar: true, cobro: nil, now: ahora), "Sin prueba no hay aviso")
        #expect(!MascotaProAvisoLogic.dice(mascota: false, puedeAvisar: true, cobro: cobro, now: ahora), "Con la mascota apagada, nada")
        // Un cobro mañana: el aviso (2 días antes) ya pasó.
        #expect(!MascotaProAvisoLogic.dice(mascota: true, puedeAvisar: true, cobro: ahora.addingTimeInterval(86_400), now: ahora))
    }

    // MARK: - Textos

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let recursos = raiz.appendingPathComponent("Yala/Resources")

    @Test func losTextos_estanEnLosDieciseisIdiomas_conTodasLasClaves() throws {
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: Self.recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = Self.recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaPresupuestos.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin MascotaPresupuestos.strings")
            for clave in MascotaPresupuestosText.claves {
                #expect(!(datos["mascotapresupuestos.\(clave)"] ?? "").isEmpty, "\(idioma) sin \(clave)")
            }
            #expect(datos.count == MascotaPresupuestosText.claves.count, "\(idioma): claves de más o de menos")
        }
    }

    @Test func enEspanol_dicenLoDecidido_ySinIncreibles() throws {
        let tabla = Self.recursos.appendingPathComponent("es-419.lproj/MascotaPresupuestos.strings")
        let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
        #expect(datos["mascotapresupuestos.pro.aviso"] == "Te aviso 2 días antes de que termine la prueba.")
        #expect(datos["mascotapresupuestos.aviso.pregunta.mes"] == "¿Lo ajustamos o lo dejas así este mes?")
        #expect(datos["mascotapresupuestos.paraTi.propuesta"] == "Te propongo %1$@ al mes para %2$@.")
        for clave in ["hito.mensaje50", "hito.mensaje100"] {
            let texto = try #require(datos["mascotapresupuestos.\(clave)"])
            #expect(!texto.contains("¡"), "Sin exclamaciones de celebración: \(texto)")
            #expect(!texto.lowercased().contains("experto"), "Sin comparaciones: \(texto)")
        }
    }

    // MARK: - Cableado

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    @Test func cadaSitio_preguntaSuInterruptor() throws {
        let presupuestos = try Self.fuente("Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift")
        #expect(presupuestos.contains("muestraMascota(en: .presupuestosHitos)"))
        let banner = try Self.fuente("Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift")
        #expect(banner.contains("muestraMascota(en: .presupuestosHitos)"))
        let resumen = try Self.fuente("Yala/App/Views/Statistics/Components/InsightCard.swift")
        #expect(resumen.contains("firmaYalaIA && appPreferences.muestraMascota(en: .presupuestosHitos)"))
        let hito = try Self.fuente("Yala/App/Views/Shared/MilestoneUpgradeSheet.swift")
        #expect(hito.contains("muestraMascota(en: .presupuestosHitos)"))
        let pro = try Self.fuente("Yala/App/Views/Subscription/MascotaPro/MascotaProOferta.swift")
        #expect(pro.contains("muestraMascota(en: .pro)"))
    }

    @Test func laTarjeta_vaArribaDeLaLista_noUsaRojo_yNoDecideConLaPaginaOculta() throws {
        let lista = try Self.fuente("Yala/App/Views/Planning/BudgetsListView.swift")
        let tarjeta = try #require(lista.range(of: "MascotaPresupuestoAvisoHueco("))
        let filas = try #require(lista.range(of: "PresupuestosParaTiEntrada("))
        #expect(tarjeta.lowerBound < filas.lowerBound)
        #expect(lista.contains("paginaVisible: isRootPageShown"))
        let vista = try Self.fuente("Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift")
        for rojo in [".red", "hotPink", "groupOweAmount", "warningForeground", "errorForeground"] {
            #expect(!vista.contains(rojo), "La tarjeta no se pinta en rojo (\(rojo))")
        }
        #expect(!vista.contains("glassEffect"), "Va dentro del scroll: sin vidrio")
    }

    @Test func elResumenDeLaIA_vaFirmado_yLaOfertaYLaFuncionLlevanLaMascota() throws {
        let estadisticas = try Self.fuente("Yala/App/Views/Statistics/InsightsTabView.swift")
        #expect(estadisticas.contains("), firmaYalaIA: true)"))
        let componentes = try Self.fuente("Yala/App/Views/Subscription/ProPurchaseComponents.swift")
        #expect(componentes.contains("MascotaProEstrella()"))
        // Desde el rediseño visual del paywall (YAL-637) la línea del aviso vive en «Hoy pagas», junto al botón.
        let hoyPagas = try Self.fuente("Yala/App/Views/Subscription/PaywallRedisenoVisual/PaywallRedisenoVisualViews.swift")
        #expect(hoyPagas.contains("MascotaProAvisoLinea(cobro: cobroDeLaPrueba, puedeAvisar: puedeAvisar)"))
        #expect(hoyPagas.contains(".midePermisoDeAvisos($puedeAvisar)"), "Sin medir el permiso la línea no sale nunca")
        let primerosPasos = try Self.fuente("Yala/App/Views/Subscription/SetupCompleteTrialOfferSheet.swift")
        #expect(primerosPasos.contains("MascotaProEstrella()"))
        let funcion = try Self.fuente("Yala/App/Views/Shared/UpgradePromptSheet.swift")
        #expect(funcion.contains("if context == .proFeature { MascotaProFuncion() }"))
    }
}
