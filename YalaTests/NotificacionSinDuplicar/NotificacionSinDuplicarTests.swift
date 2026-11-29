//
//  NotificacionSinDuplicarTests.swift
//  YalaTests
//
//  Notificación sin duplicar (2.3): el aviso del correo (o de Apple Pay) dice «ya está unido» solo si calza FUERTE con un
//  pendiente del resumen de la Bandeja. Lo que fija, por gravedad si se rompiera:
//  - calza fuerte → texto de unión; dudoso, sin resumen, resumen ilegible, misma fuente o moneda distinta → el de siempre;
//  - dos avisos seguidos del mismo consumo: el mismo correo repetido dice lo mismo; otro correo igual es otro cargo;
//  - el push se lee como lo lee la app al crear el borrador (signo, moneda, fecha a mediodía);
//  - los textos están en los 16 idiomas, con los mismos argumentos.
//

import Foundation
import Testing
@testable import Yala

@Suite("Notificación sin duplicar · decidir")
struct NotificacionSinDuplicarDecidirTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }()

    private func dia(_ hora: Int, _ minuto: Int = 0, dia: Int = 28) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: dia, hour: hora, minute: minuto))!
    }

    private let cuenta = UUID()

    /// Un gasto de S/ 69 en Benino llegado por Apple Pay a las 13:05, en una cuenta cuya tarjeta acaba en 9523.
    private func resumenApplePay(clave: String = "k-applepay", importe: Double = -69, moneda: String? = "PEN")
        -> ResumenBandeja {
        ResumenBandeja(escritoEn: dia(13, 6), consumos: [
            .init(clave: clave, miembros: [
                .init(fuente: "applePay", importe: importe, moneda: moneda, fecha: dia(13, 5), conHora: true,
                      cuenta: cuenta, ultimos4: "9523", comercio: "Benino"),
            ]),
        ])
    }

    private func correo(importe: Double = -69, moneda: String? = "PEN", ultimos4: String? = "9523",
                        comercio: String? = "BENINO MIRAFLORES", referencia: String? = "mail-1") -> NotificacionSinDuplicar.Llegada {
        .init(fuente: .bankEmail, importe: importe, moneda: moneda, fecha: dia(12), conHora: false, cuenta: nil,
              ultimos4: ultimos4, comercio: comercio, referencia: referencia)
    }

    @Test func calzaFuerte_textoDeUnion() {
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: resumenApplePay(), calendar: calendar)
            == .unido(clave: "k-applepay"))
    }

    @Test func dudoso_sinUltimos4NiCuenta_textoOriginal() {
        // Sin nada con qué comparar la cuenta, la Bandeja preguntaría: el aviso no promete que ya está unido.
        #expect(NotificacionSinDuplicar.decidir(correo(ultimos4: nil), resumen: resumenApplePay(), calendar: calendar)
            == .original)
    }

    @Test func dudoso_importeParecido_textoOriginal() {
        #expect(NotificacionSinDuplicar.decidir(correo(importe: -70.5), resumen: resumenApplePay(), calendar: calendar)
            == .original)
    }

    @Test func otraTarjeta_textoOriginal() {
        #expect(NotificacionSinDuplicar.decidir(correo(ultimos4: "1111"), resumen: resumenApplePay(), calendar: calendar)
            == .original)
    }

    @Test func sinResumen_textoOriginal() {
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: nil, calendar: calendar) == .original)
    }

    @Test func monedaDistinta_textoOriginal() {
        #expect(NotificacionSinDuplicar.decidir(correo(moneda: "USD"), resumen: resumenApplePay(), calendar: calendar)
            == .original)
    }

    @Test func monedaQueLaFuenteNoDijo_textoOriginal() {
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: resumenApplePay(moneda: nil), calendar: calendar)
            == .original)
    }

    @Test func mismaFuente_textoOriginal() {
        // Un correo pendiente y otro correo igual: dos cargos (cada fuente cuenta cada pago una vez).
        let resumen = ResumenBandeja(escritoEn: dia(13), consumos: [
            .init(clave: "k-correo", miembros: [
                .init(fuente: "bankEmail", importe: -69, moneda: "PEN", fecha: dia(12), conHora: false, cuenta: cuenta,
                      ultimos4: "9523", comercio: "BENINO"),
            ]),
        ])
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: resumen, calendar: calendar) == .original)
    }

    @Test func consumoQueYaTieneCorreo_textoOriginal() {
        let resumen = ResumenBandeja(escritoEn: dia(13), consumos: [
            .init(clave: "k", miembros: [
                .init(fuente: "applePay", importe: -69, moneda: "PEN", fecha: dia(13, 5), conHora: true, cuenta: cuenta,
                      ultimos4: "9523", comercio: "Benino"),
                .init(fuente: "bankEmail", importe: -69, moneda: "PEN", fecha: dia(12), conHora: false, cuenta: cuenta,
                      ultimos4: "9523", comercio: "BENINO"),
            ]),
        ])
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: resumen, calendar: calendar) == .original)
    }

    @Test func dosAvisosSeguidos_otroCorreoIgual_esOtroCargo() throws {
        let primero = correo(referencia: "mail-1")
        guard case .unido(let clave) = NotificacionSinDuplicar.decidir(primero, resumen: resumenApplePay(), calendar: calendar)
        else { Issue.record("el primero debía unirse"); return }
        let prediccion = try #require(NotificacionSinDuplicar.prediccion(primero, clave: clave, ahora: dia(13, 10)))
        let segundo = correo(referencia: "mail-2")
        #expect(NotificacionSinDuplicar.decidir(segundo, resumen: resumenApplePay(), predicciones: [prediccion],
                                                calendar: calendar) == .original)
    }

    @Test func dosAvisosSeguidos_elMismoCorreoRepetido_diceLoMismo() throws {
        let primero = correo(referencia: "MAIL-1")
        let prediccion = try #require(NotificacionSinDuplicar.prediccion(primero, clave: "k-applepay", ahora: dia(13, 10)))
        #expect(NotificacionSinDuplicar.decidir(correo(referencia: "mail-1"), resumen: resumenApplePay(),
                                                predicciones: [prediccion], calendar: calendar) == .unido(clave: "k-applepay"))
    }

    @Test func prediccionDeUnConsumoQueYaNoEsta_noUne() throws {
        let prediccion = try #require(NotificacionSinDuplicar.prediccion(correo(), clave: "k-otro", ahora: dia(13, 10)))
        // El consumo de la predicción ya no está pendiente: se decide de nuevo contra lo que hay.
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: resumenApplePay(), predicciones: [prediccion],
                                                calendar: calendar) == .unido(clave: "k-applepay"))
    }

    @Test func sentidoInverso_applePayTrasElCorreo_conLaTarjetaRecordada() {
        let resumen = ResumenBandeja(escritoEn: dia(13), consumos: [
            .init(clave: "k-correo", miembros: [
                .init(fuente: "bankEmail", importe: -69, moneda: "PEN", fecha: dia(12), conHora: false, cuenta: cuenta,
                      ultimos4: "9523", comercio: "BENINO MIRAFLORES"),
            ]),
        ])
        let applePay = NotificacionSinDuplicar.Llegada(
            fuente: .applePay, importe: -69, moneda: "PEN", fecha: dia(13, 5), conHora: true, cuenta: cuenta,
            ultimos4: nil, comercio: "Benino", referencia: nil)
        #expect(NotificacionSinDuplicar.decidir(applePay, resumen: resumen, calendar: calendar) == .unido(clave: "k-correo"))
        let sinTarjeta = NotificacionSinDuplicar.Llegada(
            fuente: .applePay, importe: -69, moneda: "PEN", fecha: dia(13, 5), conHora: true, cuenta: nil,
            ultimos4: nil, comercio: "Benino", referencia: nil)
        #expect(NotificacionSinDuplicar.decidir(sinTarjeta, resumen: resumen, calendar: calendar) == .original)
    }

    @Test func entreVariosPendientes_eligeElQueCalza() {
        var resumen = resumenApplePay(clave: "k-benino")
        resumen.consumos.insert(.init(clave: "k-tambo", miembros: [
            .init(fuente: "applePay", importe: -12.5, moneda: "PEN", fecha: dia(9), conHora: true, cuenta: cuenta,
                  ultimos4: "9523", comercio: "Tambo"),
        ]), at: 0)
        #expect(NotificacionSinDuplicar.decidir(correo(), resumen: resumen, calendar: calendar) == .unido(clave: "k-benino"))
    }
}

@Suite("Notificación sin duplicar · el resumen en disco")
struct NotificacionSinDuplicarAlmacenTests {

    private func carpeta() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nsd-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private let resumen = ResumenBandeja(escritoEn: Date(timeIntervalSince1970: 1_000), consumos: [
        .init(clave: "k", miembros: [
            .init(fuente: "applePay", importe: -69, moneda: "PEN", fecha: Date(timeIntervalSince1970: 900), conHora: true,
                  cuenta: UUID(), ultimos4: "9523", comercio: "Benino"),
        ]),
    ])

    @Test func idaYVuelta() throws {
        let dir = try carpeta()
        defer { ResumenBandejaAlmacen.borrarTodo(en: dir) }
        #expect(ResumenBandejaAlmacen.escribirResumen(resumen, en: dir))
        #expect(ResumenBandejaAlmacen.leerResumen(en: dir) == resumen)
    }

    @Test func lecturaRota_esNil_yElAvisoSaleTalCual() throws {
        let dir = try carpeta()
        defer { ResumenBandejaAlmacen.borrarTodo(en: dir) }
        try Data("{no es json".utf8).write(to: dir.appendingPathComponent(ResumenBandejaAlmacen.archivoResumen))
        let leido = ResumenBandejaAlmacen.leerResumen(en: dir)
        #expect(leido == nil)
        let correo = NotificacionSinDuplicar.Llegada(
            fuente: .bankEmail, importe: -69, moneda: "PEN", fecha: Date(timeIntervalSince1970: 900), conHora: false,
            cuenta: nil, ultimos4: "9523", comercio: "BENINO", referencia: "m")
        #expect(NotificacionSinDuplicar.decidir(correo, resumen: leido) == .original)
    }

    @Test func otraVersion_noSeLee() throws {
        let dir = try carpeta()
        defer { ResumenBandejaAlmacen.borrarTodo(en: dir) }
        var viejo = resumen
        viejo.version = ResumenBandeja.versionActual + 1
        ResumenBandejaAlmacen.escribirResumen(viejo, en: dir)
        #expect(ResumenBandejaAlmacen.leerResumen(en: dir) == nil)
    }

    @Test func predicciones_caducanYSeReemplazanPorReferencia() throws {
        let dir = try carpeta()
        defer { ResumenBandejaAlmacen.borrarTodo(en: dir) }
        let miembro = resumen.consumos[0].miembros[0]
        let ahora = Date(timeIntervalSince1970: 10_000_000)
        ResumenBandejaAlmacen.apuntarPrediccion(.init(referencia: "a", clave: "k", miembro: miembro, creadaEn: ahora),
                                                en: dir, ahora: ahora)
        ResumenBandejaAlmacen.apuntarPrediccion(.init(referencia: "a", clave: "k2", miembro: miembro, creadaEn: ahora),
                                                en: dir, ahora: ahora)
        #expect(ResumenBandejaAlmacen.leerPredicciones(en: dir, ahora: ahora).map(\.clave) == ["k2"])
        let despues = ahora.addingTimeInterval(ResumenBandejaAlmacen.vidaPrediccion + 1)
        #expect(ResumenBandejaAlmacen.leerPredicciones(en: dir, ahora: despues).isEmpty)
    }

    @Test func borrarTodo_dejaSinResumenNiPredicciones() throws {
        let dir = try carpeta()
        ResumenBandejaAlmacen.escribirResumen(resumen, en: dir)
        ResumenBandejaAlmacen.borrarTodo(en: dir)
        #expect(ResumenBandejaAlmacen.leerResumen(en: dir) == nil)
        #expect(ResumenBandejaAlmacen.leerPredicciones(en: dir, ahora: .now).isEmpty)
    }
}

@Suite("Notificación sin duplicar · el push y el texto")
struct NotificacionSinDuplicarPushTests {

    private func push(_ match: [String: Any], kind: String = "bank-mail") -> [AnyHashable: Any] {
        ["aps": ["mutable-content": 1], "yala": ["kind": kind, "mailDraftId": "m-1", "match": match]]
    }

    @Test func leeElPush_comoLaApp() throws {
        let ahora = Date(timeIntervalSince1970: 1_796_000_000)
        let llegada = try #require(NotificacionSinDuplicar.llegada(dePush: push([
            "amount": 69.0, "kind": "expense", "currency": "pen", "merchant": " Benino ", "last4": "9523",
            "date": "2026-11-28",
        ]), ahora: ahora))
        #expect(llegada.fuente == .bankEmail)
        #expect(llegada.importe == -69)
        #expect(llegada.moneda == "PEN")
        #expect(llegada.comercio == "Benino")
        #expect(llegada.ultimos4 == "9523")
        #expect(llegada.referencia == "m-1")
        #expect(!llegada.conHora)
    }

    @Test func ingresoPositivo_sinTipoGasto_monedaRaraSinMoneda() throws {
        let ahora = Date.now
        let ingreso = try #require(NotificacionSinDuplicar.llegada(dePush: push(["amount": 1200, "kind": "income"]), ahora: ahora))
        #expect(ingreso.importe == 1200)
        let sinTipo = try #require(NotificacionSinDuplicar.llegada(dePush: push(["amount": 10, "currency": "$"]), ahora: ahora))
        #expect(sinTipo.importe == -10)
        #expect(sinTipo.moneda == nil)
    }

    @Test func otroPush_oSinImporte_noEsLlegada() {
        #expect(NotificacionSinDuplicar.llegada(dePush: push(["amount": 10], kind: "group"), ahora: .now) == nil)
        #expect(NotificacionSinDuplicar.llegada(dePush: push(["merchant": "x"]), ahora: .now) == nil)
        #expect(NotificacionSinDuplicar.llegada(dePush: push(["amount": 0]), ahora: .now) == nil)
        #expect(NotificacionSinDuplicar.llegada(dePush: ["aps": [:]], ahora: .now) == nil)
    }

    /// La fecha del push y la del borrador del correo salen de la misma regla: si una cambia, este test se pone rojo.
    @Test(arguments: ["2026-11-28", "2026-11-30", "2026-13-40", "28/11/2026", ""])
    func fechaComoLaDelBorrador(_ iso: String) {
        let llegada = Date(timeIntervalSince1970: 1_795_900_000)
        #expect(NotificacionSinDuplicar.fechaDelCorreo(iso, llegada: llegada)
            == BankEmailDraftLogic.date(from: iso, receivedAtMs: llegada.timeIntervalSince1970 * 1000))
    }

    @Test func clavesDelCuerpo() {
        func llegada(_ fuente: InboxMatchLogic.Source, _ importe: Double, _ comercio: String?) -> NotificacionSinDuplicar.Llegada {
            .init(fuente: fuente, importe: importe, moneda: "PEN", fecha: .now, conHora: false, cuenta: nil, ultimos4: nil,
                  comercio: comercio, referencia: nil)
        }
        typealias C = NotificacionSinDuplicar.Clave
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.bankEmail, -69, "Benino"), importeTexto: "S/ 69").clave == C.correoGasto)
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.bankEmail, -69, nil), importeTexto: "S/ 69").clave == C.correoGastoSinComercio)
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.bankEmail, 69, "Acme"), importeTexto: "S/ 69").clave == C.correoIngreso)
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.bankEmail, 69, nil), importeTexto: "S/ 69").clave == C.correoIngresoSinComercio)
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.applePay, -69, "Benino"), importeTexto: "S/ 69").clave == C.applePayGasto)
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.applePay, -69, nil), importeTexto: "S/ 69").clave == C.applePayGastoSinComercio)
        #expect(NotificacionSinDuplicar.cuerpo(llegada(.bankEmail, -69, "Benino"), importeTexto: "S/ 69").argumentos == ["S/ 69", "Benino"])
    }

    @Test func textoDeUnion_enEspanol() throws {
        let path = try #require(Bundle.main.path(forResource: "es-419", ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        let llegada = NotificacionSinDuplicar.Llegada(
            fuente: .bankEmail, importe: -69, moneda: "PEN", fecha: .now, conHora: false, cuenta: nil, ultimos4: nil,
            comercio: "Benino", referencia: nil)
        let texto = NotificacionSinDuplicar.textoDeUnion(llegada, bundle: bundle, locale: Locale(identifier: "es_PE"))
        #expect(texto.titulo == "Ya está en tu Bandeja")
        #expect(texto.cuerpo.hasPrefix("También te llegó por correo el gasto de "))
        #expect(texto.cuerpo.contains("69.00") || texto.cuerpo.contains("69,00"))
        #expect(texto.cuerpo.hasSuffix(" en Benino, ya está unido."))
    }
}

/// Los textos viven en `YalaNotificacionSinDuplicar/NotificacionSinDuplicar.xcstrings`, fuera de la paridad del catálogo de
/// la app (`LocalizationParityTests`): esta es la suya.
@Suite("Notificación sin duplicar · textos en los 16 idiomas")
struct NotificacionSinDuplicarTextosTests {

    static let idiomas: Set<String> = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "pt", "pt-BR", "pt-PT", "fr", "it",
                                       "de", "nl", "pl", "ja", "zh-Hans"]

    private func catalogo() throws -> [String: [String: String]] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("YalaNotificacionSinDuplicar/NotificacionSinDuplicar.xcstrings")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        return strings.mapValues { entrada in
            let localizaciones = entrada["localizations"] as? [String: [String: [String: String]]] ?? [:]
            return localizaciones.compactMapValues { $0["stringUnit"]?["value"] }
        }
    }

    @Test func todasLasClaves_enLos16Idiomas() throws {
        let textos = try catalogo()
        #expect(Set(textos.keys) == Set(NotificacionSinDuplicar.Clave.todas))
        for (clave, porIdioma) in textos {
            #expect(Set(porIdioma.keys) == Self.idiomas, "\(clave)")
            #expect(porIdioma.values.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }, "\(clave)")
        }
    }

    @Test func mismosArgumentos_queEnEspanol() throws {
        let patron = try NSRegularExpression(pattern: "%(\\d\\$)?@")
        func argumentos(_ texto: String) -> Int {
            patron.numberOfMatches(in: texto, range: NSRange(texto.startIndex..., in: texto))
        }
        for (clave, porIdioma) in try catalogo() {
            let referencia = argumentos(porIdioma["es-419"] ?? "")
            for (idioma, texto) in porIdioma {
                #expect(argumentos(texto) == referencia, "\(clave) en \(idioma)")
            }
        }
    }
}
