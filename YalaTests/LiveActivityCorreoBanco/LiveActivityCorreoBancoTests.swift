//
//  LiveActivityCorreoBancoTests.swift
//  YalaTests
//
//  La tarjeta y el aviso de un gasto del correo del banco (2.4, card YAL-561): que lo que manda el servidor se lea, que la
//  plantilla salga en el idioma de Yala, y que «Guardar» y «Aprobar» guarden el gasto con Yala abierta y cerrada.
//

import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Yala

let correoBancoIDDePrueba = "5b1e7a6c-0000-4000-8000-000000000001"

/// El `content-state` de ejemplo del contrato (`docs/propuestas/live-activity-correo-banco/servidor.md`), tal cual.
let estadoCorreoBancoDelServidor = """
{"cabecera":"Yala · Correo del banco","icono":"creditcard.fill","tono":"accion","titulo":"Registramos tu gasto",\
"cifra":"S/ 25.90","detalle":"Tienda de prueba","pildoras":[{"texto":"PRUEBA-Cuenta"},{"texto":"PRUEBA-Comida"}],\
"botones":[{"titulo":"Editar","accion":"abrir","principal":false,"enlace":"yala://inbox/mail/\(correoBancoIDDePrueba)",\
"etiquetaAccesible":"Editar, abre el gasto en la Bandeja"},{"titulo":"Guardar","accion":"guardarCorreo",\
"principal":true,"enlace":"mail:\(correoBancoIDDePrueba)","etiquetaAccesible":"Guardar el gasto"}],"compacto":"25.90",\
"terminado":false,"enlace":"yala://inbox/mail/\(correoBancoIDDePrueba)",\
"resumenAccesible":"Registramos tu gasto de S/ 25.90 en Tienda de prueba"}
"""

func estadoCorreoBancoDePrueba() throws -> TarjetaVivaEstado {
    try JSONDecoder().decode(TarjetaVivaEstado.self, from: Data(estadoCorreoBancoDelServidor.utf8))
}

/// El aviso de un gasto, como lo manda el servidor a los 5 minutos.
func avisoCorreoBancoDePrueba(kind: String = "expense", moneda: String = "PEN", cuenta: String? = "prueba-cuenta",
                   categoria: String? = "PRUEBA-Comida", comercio: String? = "Tienda de prueba") -> [AnyHashable: Any] {
    var argumentos = ["S/ 25.90"]
    if let comercio { argumentos.append(comercio) }
    return [
        "aps": ["category": "yala.avisos24.correoBanco", "mutable-content": 1,
                "alert": ["title-loc-key": "notifications.bankMail.title", "loc-args": argumentos]] as [String: Any],
        "deepLink": "inbox/mail/\(correoBancoIDDePrueba)",
        "yala": ["kind": "bank-mail", "mailDraftId": correoBancoIDDePrueba,
                 "match": ["amount": 25.9, "kind": kind, "currency": moneda, "last4": "0000"] as [String: Any],
                 "sugerencia": ["cuenta": cuenta as Any? ?? NSNull(), "categoria": categoria as Any? ?? NSNull()]]
            as [String: Any],
    ]
}

func idiomaCorreoBanco(_ locale: String) throws -> LocaleResolution {
    let ruta = try #require(Bundle.main.path(forResource: locale, ofType: "lproj"))
    return LocaleResolution(bundle: try #require(Bundle(path: ruta)), parentBundle: nil, locale: Locale(identifier: locale))
}

// MARK: - El contrato

@MainActor
@Suite("Tarjeta del correo del banco · contrato con el servidor")
struct TarjetaCorreoContratoTests {

    @Test func elEstadoDelServidor_seLee() throws {
        let leido = try estadoCorreoBancoDePrueba()
        #expect(leido.cifra == "S/ 25.90")
        #expect(leido.tono == .accion)
        #expect(leido.pildoras.map(\.texto) == ["PRUEBA-Cuenta", "PRUEBA-Comida"])
        #expect(leido.botones.map(\.accion) == [.abrir, .guardarCorreo])
        #expect(LiveActivities24Correo.traeTodo(leido))
    }

    @Test func losAtributosDelServidor_seLeen() throws {
        let json = Data(#"{"referencia":"mail:\#(correoBancoIDDePrueba)","mascota":true}"#.utf8)
        let leidos = try JSONDecoder().decode(TarjetaBancoCorreoAtributos.self, from: json)
        #expect(TarjetaBancoCorreoReferencia.mailDraftID(leidos.referencia) == correoBancoIDDePrueba)
        #expect(leidos.mascota == true)
        #expect(String(describing: TarjetaBancoCorreoAtributos.self) == "TarjetaBancoCorreoAtributos")
    }

    @Test func unaReferenciaRara_noEsDelCorreo() {
        for referencia in ["", "mail:", "mail:../1", "B123", "mail:5b1e7a6c"] {
            #expect(TarjetaBancoCorreoReferencia.mailDraftID(referencia) == nil)
        }
    }

    /// Los enlaces que manda el servidor son de la Yala publicada; la tarjeta abre ESTE build y se cierra al tocarla.
    @Test func losEnlaces_pasanPorElDeLasTarjetas() throws {
        let antes = try estadoCorreoBancoDePrueba()
        let local = TarjetaBancoCorreoReferencia.conEnlacesDeLaApp(antes, referencia: "mail:\(correoBancoIDDePrueba)")
        let enlace = try #require(local.enlace)
        let url = try #require(URL(string: enlace))
        #expect(url.scheme == WidgetURLHelper.urlScheme)
        #expect(url.host == "live")
        #expect(local.botones[0].enlace == local.enlace)
        #expect(local.botones[1].enlace == "mail:\(correoBancoIDDePrueba)")
    }

    @Test(arguments: ["es", "en", "de", "ja", "pt-PT", "zh-Hans"])
    func laPlantilla_llevaLosOnceTextosYSusHuecos(locale: String) throws {
        let p = LiveActivities24CorreoTextos.plantilla(resolution: try idiomaCorreoBanco(locale))
        #expect(Set(p.keys) == ["cabecera", "titulo", "guardar", "guardarAccesible", "editar", "editarAccesible",
                                "aprobarEnYala", "elegirEnYala", "resumenAccesible", "avisoTitulo", "avisoCuerpo"])
        for (clave, texto) in p {
            #expect((1...300).contains(texto.count), "\(clave) en \(locale)")
            #expect(!texto.contains("liveActivities24.") && !texto.contains("notifications.") && !texto.contains("%"))
        }
        for clave in ["resumenAccesible", "avisoCuerpo"] {
            #expect(p[clave]?.contains("{monto}") == true && p[clave]?.contains("{comercio}") == true)
        }
    }

    @Test func laPlantilla_saleEnElIdiomaPedido() throws {
        #expect(LiveActivities24CorreoTextos.plantilla(resolution: try idiomaCorreoBanco("es"))["elegirEnYala"] == "Elige en Yala")
        #expect(LiveActivities24CorreoTextos.plantilla(resolution: try idiomaCorreoBanco("en"))["elegirEnYala"] == "Choose in Yala")
    }

    /// Cambiar el idioma, la mascota, la moneda o el token vuelve a registrar; lo mismo, no, hasta pasada una semana.
    @Test func elRegistro_seRepiteSoloSiCambiaAlgo() throws {
        func firma(_ token: String = "aa11", mascota: Bool = true, moneda: String = "PEN", _ locale: String = "es") throws -> String {
            try #require(LiveActivities24Correo.firma(LiveActivities24Correo.cuerpoDeInicio(
                token: token, sandbox: true, mascota: mascota, moneda: moneda, resolution: try idiomaCorreoBanco(locale))))
        }
        let base = try firma()
        #expect(base == (try firma()))
        #expect(Set([base, try firma("bb22"), try firma(mascota: false), try firma(moneda: "USD"), try firma("aa11", "en")]).count == 5)
        let ahora = Date(timeIntervalSinceReferenceDate: 820_000_000)
        func toca(_ anterior: String?, hace: TimeInterval) -> Bool {
            LiveActivities24Correo.tocaRegistrar(firma: base, anterior: anterior, anteriorEn: ahora - hace, ahora: ahora)
        }
        #expect(toca(nil, hace: 0))
        #expect(toca("otra", hace: 0))
        #expect(!toca(base, hace: 6 * 24 * 3600))
        #expect(toca(base, hace: 7 * 24 * 3600))
    }
}

// MARK: - Guardar y aprobar

@MainActor
@Suite("Tarjeta del correo del banco · guardar y aprobar", .serialized)
struct TarjetaCorreoGuardarTests {

    private struct Fixture {
        let context: ModelContext
        let defaults: UserDefaults
        let cuenta: Account
        let otra: Account
        let comida: Subcategory
    }

    private func fixture() throws -> Fixture {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "PRUEBA-Cuenta", currencyCode: "PEN")
        let otra = makeTestAccount(context: context, name: "PRUEBA-Otra", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "PRUEBA-Gastos")
        let comida = makeTestSubcategory(context: context, name: "PRUEBA-Comida", category: categoria)
        try context.save()
        DraftService.shared.setContext(context)
        return Fixture(context: context, defaults: makeIsolatedDefaults(prefix: "correobanco"), cuenta: cuenta,
                       otra: otra, comida: comida)
    }

    @discardableResult
    private func borrador(_ f: Fixture, conCategoria: Bool = true) throws -> InboxDraft {
        let draft = InboxDraft(note: "PRUEBA-Tienda", amount: -25.90, date: Date(timeIntervalSinceReferenceDate: 818_000_000),
                               account: f.cuenta, subcategory: conCategoria ? f.comida : nil, sourceType: .emailAlert,
                               needsUserInput: conCategoria ? [] : [DraftInputRequirement.subcategory])
        draft.syncID = UUID(uuidString: correoBancoIDDePrueba)
        f.context.insert(draft)
        try f.context.save()
        return draft
    }

    private func registros(_ f: Fixture) throws -> [TransactionItem] {
        try f.context.fetch(FetchDescriptor<TransactionItem>())
    }

    private func guardar(_ f: Fixture, abierta: Bool = true, completo: Bool = true,
                         trae: @escaping @MainActor (ModelContext) async -> Void = { _ in })
        async -> LiveActivities24Correo.Desenlace
    {
        await LiveActivities24Correo.guardar(mailDraftID: correoBancoIDDePrueba, completo: completo,
                                             context: abierta ? f.context : nil, defaults: f.defaults, traer: trae)
    }

    @Test func conElBorradorEnLaBandeja_loGuardaUnaSolaVez() async throws {
        defer { DraftService.shared.setContext(nil) }
        let f = try fixture()
        try borrador(f)
        #expect(await guardar(f) == .guardado)
        #expect(await guardar(f) != .faltaAlgo)
        let creados = try registros(f)
        #expect(creados.count == 1)
        #expect(creados.first?.amount == -25.90)
        #expect(creados.first?.account?.name == "PRUEBA-Cuenta")
        #expect(creados.first?.subcategory?.name == "PRUEBA-Comida")
    }

    @Test func siElBorradorNoHaLlegado_loTraeYLoGuarda() async throws {
        defer { DraftService.shared.setContext(nil) }
        let f = try fixture()
        let desenlace = await guardar(f) { _ in
            do { try self.borrador(f) } catch { Issue.record("No se creó el borrador: \(error)") }
        }
        #expect(desenlace == .guardado)
        #expect(try registros(f).count == 1)
        #expect(PedidosTarjetaCorreo.pendientes(en: f.defaults).isEmpty)
    }

    /// Le falta la categoría (o pide su formulario): no se guarda solo, se abre Yala.
    @Test func siLeFaltaAlgo_noSeGuardaSolo() async throws {
        defer { DraftService.shared.setContext(nil) }
        let f = try fixture()
        try borrador(f, conCategoria: false)
        #expect(await guardar(f) == .faltaAlgo)
        #expect(try registros(f).isEmpty)
    }

    @Test func conYalaCerrada_esperaYSeGuardaAlAbrirla() async throws {
        defer { DraftService.shared.setContext(nil) }
        let f = try fixture()
        #expect(await guardar(f, abierta: false) == .guardado)
        #expect(PedidosTarjetaCorreo.pendientes(en: f.defaults) == [correoBancoIDDePrueba])
        #expect(!LiveActivities24Correo.cumplirPendientes(context: f.context, defaults: f.defaults), "Aún no llegó.")
        #expect(PedidosTarjetaCorreo.pendientes(en: f.defaults) == [correoBancoIDDePrueba])
        try borrador(f)
        #expect(LiveActivities24Correo.cumplirPendientes(context: f.context, defaults: f.defaults))
        #expect(try registros(f).count == 1)
        #expect(PedidosTarjetaCorreo.pendientes(en: f.defaults).isEmpty)
    }

    @Test func conYalaCerrada_yLaTarjetaIncompleta_noDiceGuardado() async throws {
        defer { DraftService.shared.setContext(nil) }
        let f = try fixture()
        #expect(await guardar(f, abierta: false, completo: false) == .faltaAlgo)
        #expect(PedidosTarjetaCorreo.pendientes(en: f.defaults).isEmpty)
    }

    @Test func unPedidoDeHaceUnaSemana_caduca() {
        let defaults = makeIsolatedDefaults(prefix: "correobanco")
        let ahora = Date(timeIntervalSinceReferenceDate: 820_000_000)
        PedidosTarjetaCorreo.pedir(correoBancoIDDePrueba.uppercased(), en: defaults, ahora: ahora)
        #expect(PedidosTarjetaCorreo.pendientes(en: defaults, ahora: ahora + 6 * 24 * 3600) == [correoBancoIDDePrueba])
        #expect(PedidosTarjetaCorreo.pendientes(en: defaults, ahora: ahora + 7 * 24 * 3600).isEmpty)
    }

    @Test func laTarjetaGuardada_diceQueSeGuardo_ySeTermina() throws {
        let antes = try estadoCorreoBancoDePrueba()
        let despues = LiveActivities24Correo.estado(antes, tras: .guardado, referencia: "mail:\(correoBancoIDDePrueba)")
        #expect(despues.terminado && despues.botones.isEmpty)
        #expect(despues.tono == .hecho)
        #expect(despues.detalle == "S/ 25.90 · Tienda de prueba · PRUEBA-Cuenta · PRUEBA-Comida")
        let incompleta = LiveActivities24Correo.estado(antes, tras: .faltaAlgo, referencia: "mail:\(correoBancoIDDePrueba)")
        #expect(!incompleta.terminado)
        #expect(incompleta.botones.map(\.accion) == [.abrir])
        #expect(incompleta.pildoras == antes.pildoras)
    }
}
