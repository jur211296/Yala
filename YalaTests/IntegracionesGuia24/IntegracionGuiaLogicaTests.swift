//
//  IntegracionGuiaLogicaTests.swift
//  YalaTests
//
//  Integraciones 2.4, parte 2: la lógica de las guías de un paso por pantalla. Avance y retomar, saltar a un paso visto,
//  los pasos de cada guía (con el que espera al final), el paso final por fuente, la lectura del enlace de guía y paso
//  (el QR de la web) y que la app elegida llega a la acción de Atajos sin cambiar su identificador.
//

import AppIntents
import Foundation
import Testing
@testable import Yala

@MainActor
struct IntegracionGuiaProgresoTests {
    private func defaults() -> UserDefaults { makeIsolatedDefaults() }

    @Test func siguienteYAtrasMuevenDeUnoEnUno() {
        var progreso = IntegracionGuiaProgreso(total: 4)
        #expect(progreso.esPrimero)
        progreso.atras()
        #expect(progreso.actual == 0)
        progreso.siguiente()
        progreso.siguiente()
        #expect(progreso.actual == 2 && progreso.maxVisto == 2 && progreso.esPenultimo)
        progreso.atras()
        #expect(progreso.actual == 1 && progreso.maxVisto == 2)
        progreso.siguiente()
        progreso.siguiente()
        progreso.siguiente()
        #expect(progreso.esUltimo && progreso.actual == 3)
    }

    @Test func lasRayitasSoloLlevanAUnPasoYaVisto() {
        var progreso = IntegracionGuiaProgreso(total: 5)
        progreso.siguiente()
        progreso.siguiente()
        #expect(progreso.puedeSaltar(a: 0) && progreso.puedeSaltar(a: 2))
        #expect(!progreso.puedeSaltar(a: 3))
        progreso.saltar(a: 4)
        #expect(progreso.actual == 2)
        progreso.saltar(a: 0)
        #expect(progreso.actual == 0 && progreso.maxVisto == 2)
    }

    @Test func salirGuardaYSeguirDondeQuedasteRetoma() {
        let almacen = defaults()
        var progreso = IntegracionGuiaProgreso(total: 9)
        IntegracionGuiaProgresoStore.guardar(progreso, progresoID: "prueba", defaults: almacen)
        #expect(!IntegracionGuiaProgresoStore.tieneAvance("prueba", defaults: almacen), "Abrir y salir no es avance")
        for _ in 0..<5 { progreso.siguiente() }
        progreso.saltar(a: 3)
        IntegracionGuiaProgresoStore.guardar(progreso, progresoID: "prueba", defaults: almacen)
        #expect(IntegracionGuiaProgresoStore.tieneAvance("prueba", defaults: almacen))
        let retomado = IntegracionGuiaProgresoStore.cargar("prueba", total: 9, defaults: almacen)
        #expect(retomado.actual == 3 && retomado.maxVisto == 5)
        // El detalle de la parte 1 mira la clave de `StepGuideProgressStore`: guarda el paso más lejano.
        #expect(almacen.integer(forKey: StepGuideProgressStore.key("prueba")) == 5)
        IntegracionGuiaProgresoStore.borrar("prueba", defaults: almacen)
        #expect(IntegracionGuiaProgresoStore.cargar("prueba", total: 9, defaults: almacen) == IntegracionGuiaProgreso(total: 9))
    }

    /// El paso actual nunca estira el más lejano: con la clave del más lejano borrada, uno viejo se recorta a él.
    @Test func unPasoActualViejoNoEstiraLoVisto() {
        let almacen = defaults()
        almacen.set(6, forKey: IntegracionGuiaProgresoStore.actualKey("prueba"))
        #expect(IntegracionGuiaProgresoStore.cargar("prueba", total: 9, defaults: almacen) == IntegracionGuiaProgreso(total: 9))
        #expect(IntegracionGuiaProgreso(total: 9, actual: 6, maxVisto: 2).actual == 2)
    }

    @Test func cambiarElCorreoRecortaLoVistoQueYaNoExiste() {
        let gmail = IntegracionGuiaProgreso(total: 8, actual: 7, maxVisto: 7)
        let outlook = gmail.conTotal(6)
        #expect(outlook.actual == 5 && outlook.maxVisto == 5)
    }

    @Test func loElegidoSeGuardaYSeLee() {
        var eleccion = IntegracionGuiaEleccionHecha()
        eleccion.app = .bcp
        eleccion.correo = .outlook
        eleccion.ia = .grok
        #expect(IntegracionGuiaEleccionHecha(codificada: eleccion.codificada) == eleccion)
        #expect(IntegracionGuiaEleccionHecha(codificada: "app=nada;basura") == IntegracionGuiaEleccionHecha())
    }
}

extension IntegracionGuiaProgresoTests {
    /// «Seguir donde quedaste» del detalle de la parte 1 mira estas claves para Apple Pay y Correos.
    @Test func test_avanceDeApplePayYCorreosConLasClavesDeAntes() {
        #expect(IntegracionGuiaID.applePay.progresoID == StepGuideProgressStore.applePay)
        #expect(IntegracionGuiaID.correos.progresoID == StepGuideProgressStore.bankEmailGmail)
        #expect(Set(IntegracionGuiaID.allCases.map(\.progresoID)).count == IntegracionGuiaID.allCases.count)
        // La limpieza tras `-uitest-reset` cubre las cinco claves.
        #expect(Set(IntegracionGuiaProgresoStore.progresoIDs) == Set(IntegracionGuiaID.allCases.map(\.progresoID)))
    }
}

@MainActor
struct IntegracionGuiaCatalogoTests {
    @Test func cadaGuiaTerminaEsperandoElPrimerGasto() {
        for guia in IntegracionGuiaID.allCases {
            let pasos = IntegracionGuiaCatalogo.pasos(guia)
            #expect(pasos.last?.esEscucha == true, "\(guia) no termina escuchando")
            #expect(pasos.dropLast().allSatisfy { !$0.esEscucha })
            #expect(Set(pasos.map(\.id)).count == pasos.count, "\(guia) repite un id")
        }
    }

    @Test func losPasosDeAvisosSonLosDeLaRonda2() {
        let ids = IntegracionGuiaCatalogo.pasos(.avisos, sistema: .ios27).map(\.id)
        #expect(ids == ["avisos.app", "avisos.previsualizacion", "avisos.mas", "avisos.notificacion", "avisos.appDelAviso",
                        "avisos.accion", "avisos.variable", "avisos.campoApp", "avisos.escucha"])
        let apps = IntegracionGuiaCatalogo.pasos(.avisos, sistema: .ios27).map(\.app)
        #expect(apps.first == .yala && apps[1] == .ajustes && apps[2...7].allSatisfy { $0 == .atajos })
        // En iOS 26 la app se elige dentro de «Notificación».
        #expect(!IntegracionGuiaCatalogo.pasos(.avisos, sistema: .ios26).map(\.id).contains("avisos.appDelAviso"))
    }

    @Test func losPasosDelCorreoDependenDelCorreoElegido() {
        var eleccion = IntegracionGuiaEleccionHecha()
        #expect(IntegracionGuiaCatalogo.pasos(.correos, eleccion: eleccion).count == 8)
        eleccion.correo = .outlook
        #expect(IntegracionGuiaCatalogo.pasos(.correos, eleccion: eleccion).map(\.id).contains("correos.outlook.regla"))
        eleccion.correo = .icloud
        #expect(IntegracionGuiaCatalogo.pasos(.correos, eleccion: eleccion).count == 6)
    }

    @Test func loQueNadieVioEnUnIPhoneQuedaMarcado() {
        let applePay = IntegracionGuiaCatalogo.pasos(.applePay)
        #expect(applePay.first { $0.id == "applePay.cartera" }?.verificacion == .sinVerificar)
        for ia in ConectaTuIALogic.Provider.allCases {
            var eleccion = IntegracionGuiaEleccionHecha()
            eleccion.ia = ia
            let menus = IntegracionGuiaCatalogo.pasos(.ia, eleccion: eleccion).filter { $0.app != .yala }
            #expect(!menus.isEmpty && menus.allSatisfy { $0.verificacion == .sinVerificar }, "\(ia)")
        }
    }

    @Test func avisosOfreceLaAppYOtraAppAlFinal() {
        let peru = IntegracionGuiaCatalogo.appsOfrecidas(regionCode: "PE", mainCurrencyCode: "PEN")
        #expect(peru.first == .yape && peru.last == .other && Set(peru) == Set(BankNoticeBank.allCases))
        #expect(IntegracionGuiaCatalogo.appsOfrecidas(regionCode: "US", mainCurrencyCode: "USD") == [.other])
    }

    @Test func cadaGuiaEsperaSuFuente() {
        #expect(IntegracionGuiaID.avisos.fuente == .automation)
        #expect(IntegracionGuiaID.applePay.fuente == .applePay)
        #expect(IntegracionGuiaID.correos.fuente == .emailAlert)
        #expect(IntegracionGuiaID.ia.fuente == .aiConnector)
        #expect(IntegracionGuiaID.siri.fuente == .siri)
        for kind in IntegracionKind.allCases {
            #expect(IntegracionGuiaID.de(kind).kind(ia: kind.ia ?? .claude) == kind)
        }
    }
}

@MainActor
struct IntegracionGuiaEscuchaTests {
    private let ahora = Date(timeIntervalSince1970: 1_800_000_000)

    private func llegada(_ fuente: DraftSourceType, _ segundos: TimeInterval, _ evidencia: String? = nil) -> IntegracionGuiaLlegada {
        IntegracionGuiaLlegada(fuente: fuente, creadoEn: ahora.addingTimeInterval(segundos), evidencia: evidencia)
    }

    @Test func cuentaSoloLoDeSuFuenteYDeDespuesDeEmpezar() {
        let llegadas = [llegada(.applePay, -3_600), llegada(.siri, 30), llegada(.applePay, 60), llegada(.applePay, 10)]
        let primera = IntegracionGuiaEscucha.primera(llegadas, guia: .applePay, desde: ahora, app: .yape)
        #expect(primera == llegada(.applePay, 10))
        #expect(IntegracionGuiaEscucha.primera(llegadas, guia: .correos, desde: ahora, app: .yape) == nil)
    }

    @Test func enAvisosCuentaLaAppElegidaYConOtraAppCualquiera() {
        let llegadas = [llegada(.automation, 5, "BCP"), llegada(.automation, 9, "Yape")]
        #expect(IntegracionGuiaEscucha.primera(llegadas, guia: .avisos, desde: ahora, app: .yape)?.evidencia == "Yape")
        #expect(IntegracionGuiaEscucha.primera(llegadas, guia: .avisos, desde: ahora, app: .other)?.evidencia == "BCP")
        #expect(IntegracionGuiaEscucha.primera(llegadas, guia: .avisos, desde: ahora, app: .plin) == nil)
    }

    @Test func unMargenParaLoQueLlegoJustoAntesDePintarse() {
        #expect(IntegracionGuiaEscucha.cuenta(llegada(.siri, -60), guia: .siri, desde: ahora, app: .yape))
        #expect(!IntegracionGuiaEscucha.cuenta(llegada(.siri, -600), guia: .siri, desde: ahora, app: .yape))
    }
}

@MainActor
struct IntegracionGuiaEnlaceTests {
    @Test func leeLaGuiaYElPaso() throws {
        let url = try #require(URL(string: "https://yala-app.pe/guias/aviso-del-banco/?paso=3"))
        #expect(IntegracionGuiaEnlace.destino(url) == IntegracionGuiaDestino(guia: .avisos, paso: 2))
        let www = try #require(URL(string: "https://www.yala-app.pe/guias/apple-pay/"))
        #expect(IntegracionGuiaEnlace.destino(www) == IntegracionGuiaDestino(guia: .applePay, paso: 0))
        let ia = try #require(URL(string: "https://yala-app.pe/guias/conecta-tu-ia/?paso=2&ia=chatgpt"))
        #expect(IntegracionGuiaEnlace.destino(ia) == IntegracionGuiaDestino(guia: .ia, paso: 1, ia: .chatgpt))
    }

    @Test func elPasoSeRecortaALosQueHay() throws {
        let alto = try #require(URL(string: "https://yala-app.pe/guias/correo-del-banco/?paso=99"))
        #expect(IntegracionGuiaEnlace.destino(alto)?.paso == IntegracionGuiaCatalogo.pasos(.correos).count - 1)
        let bajo = try #require(URL(string: "https://yala-app.pe/guias/correo-del-banco/?paso=-4"))
        #expect(IntegracionGuiaEnlace.destino(bajo)?.paso == 0)
    }

    @Test func soloEnlacesDeYala() throws {
        for raro in ["http://yala-app.pe/guias/apple-pay/", "https://otro.pe/guias/apple-pay/",
                     "https://yala-app.pe/guias/", "https://yala-app.pe/guias/no-existe/", "https://yala-app.pe/apple-pay/",
                     "https://user@yala-app.pe/guias/apple-pay/", "https://yala-app.pe:8443/guias/apple-pay/"] {
            let url = try #require(URL(string: raro))
            #expect(IntegracionGuiaEnlace.destino(url) == nil, "\(raro)")
        }
    }

    @Test func elEnlaceDeIdaYVuelta() throws {
        let enlace = try #require(IntegracionGuiaEnlace.enlace(.avisos, paso: 4))
        #expect(enlace.absoluteString == "https://yala-app.pe/guias/aviso-del-banco/?paso=5")
        #expect(IntegracionGuiaEnlace.destino(enlace) == IntegracionGuiaDestino(guia: .avisos, paso: 4))
        #expect(IntegracionGuiaEnlace.enlace(.siri, paso: 0) == nil, "Siri no tiene guía en la web")
        let grok = try #require(IntegracionGuiaEnlace.enlace(.ia, paso: 2, ia: .grok))
        #expect(IntegracionGuiaEnlace.destino(grok) == IntegracionGuiaDestino(guia: .ia, paso: 2, ia: .grok))
    }
}

@MainActor
struct BankNoticeIntentAppTests {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// La app elegida en el primer paso llega a la acción: cada app que se ofrece tiene su valor en el campo «App».
    @Test func cadaAppElegidaTieneSuValorEnLaAccion() {
        for app in BankNoticeBank.allCases {
            let valor = BankNoticeBankChoice(rawValue: app.rawValue)
            #expect(valor?.bank == app, "\(app) no llega a la acción")
        }
    }

    /// Una automatización creada antes del cambio guarda el identificador del parámetro (`bank`) y el valor (`yape`):
    /// los dos siguen iguales. Solo cambian los títulos que se ven («App», «Otra app»).
    @Test func elCampoSeVeComoAppSinCambiarSuIdentificador() throws {
        #expect(BankNoticeBankChoice.allCases.map(\.rawValue) == ["bcp", "yape", "interbank", "plin", "bbva", "scotiabank", "other"])
        var intent = BankNoticeIntent()
        intent.bank = .yape
        #expect(intent.bank == .yape)
        let fuente = try String(contentsOf: Self.repo.appendingPathComponent("Yala/App/Intents/BankNoticeIntent.swift"), encoding: .utf8)
        #expect(fuente.contains("var bank: BankNoticeBankChoice?"))
        #expect(fuente.contains(#"@Parameter(title: LocalizedStringResource("integracionesGuia.intent.app", table: "IntegracionesGuias24"))"#))
        #expect(fuente.contains(#"static var title: LocalizedStringResource = "shortcut.bankNotice.title""#), "La acción conserva su nombre")
        let es = L10n.IntegracionesGuias24.string("integracionesGuia.intent.app", resolution: IntegracionGuiaTextosTests.espanol)
        #expect(es == "App")
    }
}
