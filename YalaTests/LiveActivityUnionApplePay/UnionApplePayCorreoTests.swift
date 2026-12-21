//
//  UnionApplePayCorreoTests.swift
//  YalaTests
//
//  Apple Pay completa la tarjeta del correo (card YAL-646, caso Granja Azul): con la tarjeta del correo del mismo gasto
//  viva, el pago no abre otra. La del correo se queda con «Aprobar en Yala» y su hora de retiro. Con duda, el pago abre
//  la suya como siempre.
//

import ActivityKit
import Foundation
import Testing
@testable import Yala

@MainActor
struct UnionApplePayCorreoTests {

    typealias U = UnionApplePayCorreo
    typealias G = LiveActivities24TarjetaGemela

    private let pago = "applepay:11111111-1111-1111-1111-111111111111"
    private let otroPago = "applepay:22222222-2222-2222-2222-222222222222"
    private let correo = "mail:aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    private let otroCorreo = "mail:bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"

    private func applePay(_ ref: String, _ importe: Double? = 55, _ moneda: String? = "PEN",
                          _ comercio: String = "Granja Azul S.a. Sc") -> G.ApplePay {
        G.ApplePay(referencia: ref, importe: importe, moneda: moneda, comercio: comercio)
    }

    private func mail(_ ref: String, _ cifra: String = "S/ 55.00", _ comercio: String = "Granja Azul") -> G.Correo {
        G.Correo(referencia: ref, cifra: cifra, comercio: comercio)
    }

    // MARK: Qué tarjeta del correo completa el pago

    @Test func granjaAzul_elPagoCompletaLaDelCorreo() {
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [], correos: [mail(correo)], unidas: []) == correo)
    }

    @Test func sinTarjetaDelCorreo_abreLaSuya() {
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [], correos: [], unidas: []) == nil)
    }

    @Test func otroGasto_abreLaSuya() {
        let distintos = [mail(correo, "S/ 54.00"), mail(correo, "US$ 55.00"), mail(correo, "S/ 55.00", "Tambo")]
        for c in distintos {
            #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [], correos: [c], unidas: []) == nil)
        }
    }

    @Test func sinImporteOSinMoneda_hayDuda() {
        #expect(U.tarjetaDelCorreo(para: applePay(pago, nil), enPantalla: [], correos: [mail(correo)], unidas: []) == nil)
        #expect(U.tarjetaDelCorreo(para: applePay(pago, 55, nil), enPantalla: [], correos: [mail(correo)],
                                   unidas: []) == nil)
        // «$» solo es de varias monedas: el correo no dice cuál.
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [], correos: [mail(correo, "$ 55.00")],
                                   unidas: []) == nil)
    }

    @Test func dosCorreosIguales_hayDuda() {
        let correos = [mail(correo), mail(otroCorreo)]
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [], correos: correos, unidas: []) == nil)
    }

    @Test func otraTarjetaDeApplePayYaCasaConEseCorreo_hayDuda() {
        // Dos pagos iguales: la tarjeta del primero sigue en pantalla y casa con el mismo correo.
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [applePay(otroPago)], correos: [mail(correo)],
                                   unidas: []) == nil)
    }

    @Test func otraTarjetaDeApplePayDeOtroGasto_noEstorba() {
        let otro = applePay(otroPago, 12, "PEN", "Tambo")
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [otro], correos: [mail(correo)], unidas: []) == correo)
    }

    @Test func laPropiaReferenciaEnPantalla_noCuentaDosVeces() {
        #expect(U.tarjetaDelCorreo(para: applePay(pago), enPantalla: [applePay(pago)], correos: [mail(correo)],
                                   unidas: []) == correo)
    }

    @Test func unaTarjetaYaCompletadaPorOtroPago_noSeVuelveAUsar() {
        // Uno a uno: el segundo pago igual abre la suya.
        #expect(U.tarjetaDelCorreo(para: applePay(otroPago), enPantalla: [], correos: [mail(correo)],
                                   unidas: [correo]) == nil)
        let otro = mail(otroCorreo, "S/ 9.90", "Smart Fit")
        #expect(U.tarjetaDelCorreo(para: applePay(otroPago), enPantalla: [], correos: [mail(correo), otro],
                                   unidas: [correo]) == nil)
    }

    // MARK: Lo que enseña la tarjeta completada

    private func estadoCorreo() -> TarjetaVivaEstado {
        TarjetaVivaEstado(
            cabecera: "Yala · BCP", icono: "envelope.fill", tono: .accion, titulo: "Registramos tu gasto",
            cifra: "S/ 55.00", detalle: "Granja Azul",
            pildoras: [TarjetaVivaPildora(texto: "BCP Crédito", tono: nil),
                       TarjetaVivaPildora(texto: "Restaurantes", tono: nil)],
            botones: [
                TarjetaVivaBoton(titulo: "Editar", accion: .abrir, principal: false, enlace: "yala://mail/x",
                                 etiquetaAccesible: "Editar"),
                TarjetaVivaBoton(titulo: "Guardar", accion: .guardarCorreo, principal: true, enlace: correo,
                                 etiquetaAccesible: "Guardar"),
            ],
            compacto: "55", terminado: false, progreso: nil, tramo: nil, relojDesde: nil, relojPausado: nil,
            enlace: "yala://mail/x", resumenAccesible: "")
    }

    @Test func soloAprobarEnYala_queAbreEseGasto() {
        let estado = U.estado(estadoCorreo())
        #expect(estado.botones.count == 1)
        let boton = estado.botones.first
        #expect(boton?.accion == .abrir)
        #expect(boton?.principal == true)
        #expect(boton?.enlace == "yala://mail/x")
        #expect(boton?.titulo == LiveActivities24Texto.Boton.completar)
        #expect(!estado.botones.contains { $0.accion == .guardarCorreo || $0.accion == .guardarApplePay })
    }

    @Test func conservaLoDelCorreoYMarcaApplePay() {
        let antes = estadoCorreo()
        let estado = U.estado(antes)
        #expect(estado.cifra == antes.cifra)
        #expect(estado.detalle == antes.detalle)
        #expect(estado.titulo == antes.titulo)
        #expect(estado.terminado == false)
        #expect(estado.pildoras.map(\.texto) == ["BCP Crédito", "Restaurantes", "Apple Pay"])
        #expect(estado.resumenAccesible.contains("Apple Pay"))
        // Dos veces no repite la marca.
        #expect(U.estado(estado).pildoras.filter { $0.texto == "Apple Pay" }.count == 1)
    }

    @Test func losCincoMinutosCuentanDesdeLaTarjetaDelCorreo() {
        let retiro = Date(timeIntervalSince1970: 1_800_000_000)
        let antes = ActivityContent(state: estadoCorreo(), staleDate: retiro)
        #expect(U.contenido(antes).staleDate == retiro)
        #expect(U.contenido(antes).state.botones.count == 1)
    }

    @Test func soloCuentaUnaTarjetaViva() {
        let ahora = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(U.viva(activa: true, terminado: false, staleDate: ahora.addingTimeInterval(60), ahora: ahora))
        #expect(!U.viva(activa: true, terminado: false, staleDate: ahora.addingTimeInterval(-1), ahora: ahora))
        #expect(!U.viva(activa: true, terminado: true, staleDate: ahora.addingTimeInterval(60), ahora: ahora))
        #expect(!U.viva(activa: false, terminado: false, staleDate: ahora.addingTimeInterval(60), ahora: ahora))
    }

    // MARK: Lo apuntado

    @Test func loApuntadoCaducaALaHora() {
        let defaults = makeIsolatedDefaults()
        let ahora = Date(timeIntervalSince1970: 1_800_000_000)
        U.apuntar(correo: correo.uppercased(), pago: pago, en: defaults, ahora: ahora)
        #expect(U.unidas(en: defaults, ahora: ahora.addingTimeInterval(60)) == [correo: pago])
        #expect(U.unidas(en: defaults, ahora: ahora.addingTimeInterval(U.caducidad + 1)).isEmpty)
        U.borrarTodo(en: defaults)
        #expect(U.unidas(en: defaults, ahora: ahora).isEmpty)
    }

    // MARK: El cableado del atajo

    /// El atajo mira la tarjeta del correo DESPUÉS de arrancar el registro en el servidor y ANTES del aviso de unión y de
    /// abrir la suya: si no, saldría una segunda tarjeta o un aviso propio. Cuando la completa, no manda notificación.
    @Test func elAtajoMiraLaDelCorreoAntesDeAbrirLaSuya() throws {
        let fuente = try Self.codigo("Yala/App/Intents/QuickExpenseIntent.swift")
        let completar = try #require(fuente.range(of:
            "ifawaitLiveActivities24ApplePay.completarTarjetaDelCorreo(pendiente:pendingExpense){"
            + "awaitregistroServidor?.valuereturn.result()}"))
        let union = try #require(fuente.range(of: "letjoined=Self.joinedNotice("))
        let abrir = try #require(fuente.range(of: "awaitLiveActivities24ApplePay.abrirConRespaldo("))
        let registro = try #require(fuente.range(of: "letregistroServidor:Task<Void,Never>?="))
        #expect(registro.upperBound <= completar.lowerBound)
        #expect(completar.upperBound <= union.lowerBound)
        #expect(completar.upperBound <= abrir.lowerBound)
    }

    private static func codigo(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        return fuente.split(separator: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? String(linea) }
            .joined()
            .filter { !$0.isWhitespace }
    }
}
