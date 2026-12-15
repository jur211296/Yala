//
//  MascotaLiveActivityTests.swift
//  YalaTests
//
//  Yala IA junto al logo en las Live Activities (pieza 8 de la mascota, card YAL-454): qué cara sale en cada fase de
//  la tarjeta de voz, la de Apple Pay (la Bandeja) y la del pago planificado (registros), con los estados que arma la
//  app de verdad; que con la mascota apagada no sale; y que «mostrar o no» viaja en los atributos.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct MascotaLiveActivityTests {

    // MARK: - Voz

    @Test func voz_escuchando_escucha() {
        let estado = LiveActivities24Voz.estado(.escuchando, duracion: 4, texto: "almuerzo")
        #expect(TarjetaVivaMascota.cara(.voz, estado: estado) == .escucha)
    }

    @Test func voz_enPausa_reposa() {
        let estado = LiveActivities24Voz.estado(.pausa, duracion: 30, texto: "almuerzo")
        #expect(TarjetaVivaMascota.cara(.voz, estado: estado) == .reposo)
    }

    @Test func voz_dejoBorradores_loHizo() {
        let estado = LiveActivities24Voz.estado(.bandeja, duracion: 30, texto: "2 borradores")
        #expect(TarjetaVivaMascota.cara(.voz, estado: estado) == .loHizo)
    }

    @Test func voz_noEntendio_iaNoPudo() {
        let estado = LiveActivities24Voz.estado(.error, duracion: 30, texto: "")
        #expect(TarjetaVivaMascota.cara(.voz, estado: estado) == .iaNoPudo)
    }

    // MARK: - Apple Pay (la Bandeja)

    private func datosApplePay(completos: Bool) -> ApplePayTarjetaDatos {
        ApplePayTarjetaDatos(
            referencia: "applepay:prueba", monto: "S/ 12.00", comercio: "Taxi", tarjeta: "Visa",
            cuentaID: completos ? UUID().uuidString : nil, cuentaNombre: completos ? "Cuenta Principal" : nil,
            subcategoriaID: completos ? UUID().uuidString : nil, subcategoriaNombre: completos ? "Taxi" : nil,
            clave: nil, creadaEn: 0)
    }

    @Test(arguments: [true, false])
    func bandeja_propuesta_loHizo(completos: Bool) {
        let estado = LiveActivities24ApplePay.estado(datosApplePay(completos: completos), fase: .propuesta)
        #expect(TarjetaVivaMascota.cara(.bandeja, estado: estado) == .loHizo)
    }

    @Test func bandeja_guardado_papelito() {
        let estado = LiveActivities24ApplePay.estado(datosApplePay(completos: true), fase: .guardado)
        #expect(TarjetaVivaMascota.cara(.bandeja, estado: estado) == .primerRegistro)
    }

    @Test func bandeja_devuelto_reposa() {
        let estado = LiveActivities24ApplePay.estado(datosApplePay(completos: true), fase: .devuelto)
        #expect(TarjetaVivaMascota.cara(.bandeja, estado: estado) == .reposo)
    }

    /// Los dos estados que pinta el servidor (pieza 2b) siguen proponiendo: el borrador sigue en la Bandeja.
    @Test func bandeja_estadosDelServidor_loHizo() {
        let datos = datosApplePay(completos: true)
        #expect(TarjetaVivaMascota.cara(.bandeja, estado: LiveActivities24ApplePay.estadoConfirmado(datos)) == .loHizo)
        #expect(TarjetaVivaMascota.cara(.bandeja, estado: LiveActivities24ApplePay.estadoVencido(datos)) == .loHizo)
    }

    // MARK: - Pago planificado (registros)

    private func datosPago(cuenta: String?) -> LiveActivities24Pago.Datos {
        LiveActivities24Pago.Datos(pagoID: UUID(), vencimiento: .now, nombre: "Netflix", monto: "S/ 44.90",
                                   cuenta: cuenta)
    }

    @Test(arguments: ["Interbank", nil] as [String?])
    func registros_vence_reposa(cuenta: String?) {
        let estado = LiveActivities24Pago.estado(datosPago(cuenta: cuenta), fase: .vence)
        #expect(TarjetaVivaMascota.cara(.registros, estado: estado) == .reposo)
    }

    @Test func registros_pagado_papelito() {
        let estado = LiveActivities24Pago.estado(datosPago(cuenta: "Interbank"), fase: .pagado)
        #expect(TarjetaVivaMascota.cara(.registros, estado: estado) == .primerRegistro)
    }

    @Test func registros_deshecho_reposa() {
        let estado = LiveActivities24Pago.estado(datosPago(cuenta: "Interbank"), fase: .deshecho)
        #expect(TarjetaVivaMascota.cara(.registros, estado: estado) == .reposo)
    }

    // MARK: - Mostrar o no

    /// Apagada, o una tarjeta abierta antes de esta versión (sin el campo): la tarjeta de siempre.
    @Test(arguments: [false, nil] as [Bool?])
    func sinMascota_noSaleCara(visible: Bool?) {
        let estado = LiveActivities24Voz.estado(.escuchando, duracion: 4, texto: "")
        #expect(TarjetaVivaMascota.cara(.voz, estado: estado, visible: visible) == nil)
    }

    @Test func encendida_saleCara() {
        let estado = LiveActivities24Voz.estado(.escuchando, duracion: 4, texto: "")
        #expect(TarjetaVivaMascota.cara(.voz, estado: estado, visible: true) == .escucha)
    }

    /// La extensión no ve las preferencias: la app lee la maestra con la misma clave que `AppPreferences`.
    @Test func laClaveEsLaDeLaPreferenciaMaestra() {
        #expect(TarjetaVivaMascota.claveVisible == AppPreferences.Keys.mascotaVisible)
    }

    @Test func visibleEnLaApp_leeLaMaestra_encendidaDeFabrica() {
        let defaults = makeIsolatedDefaults(prefix: "MascotaLiveActivity")
        #expect(TarjetaVivaMascota.visibleEnLaApp(defaults))
        defaults.set(false, forKey: AppPreferences.Keys.mascotaVisible)
        #expect(!TarjetaVivaMascota.visibleEnLaApp(defaults))
        defaults.set(true, forKey: AppPreferences.Keys.mascotaVisible)
        #expect(TarjetaVivaMascota.visibleEnLaApp(defaults))
    }

    /// Un argumento de lanzamiento (`-mascotaVisible NO`) llega como texto. La app lo lee como apagado
    /// (`AppPreferences`, `bool(forKey:)`), y la tarjeta tiene que decir lo mismo: con `as? Bool` salía encendida.
    @Test func visibleEnLaApp_leeComoLaApp_tambienConTexto() {
        let defaults = makeIsolatedDefaults(prefix: "MascotaLiveActivityTexto")
        for (valor, esperado) in [("NO", false), ("0", false), ("YES", true), ("1", true)] {
            defaults.set(valor, forKey: AppPreferences.Keys.mascotaVisible)
            let app = AppPreferences(defaults: defaults).mascotaVisible
            #expect(TarjetaVivaMascota.visibleEnLaApp(defaults) == esperado)
            #expect(TarjetaVivaMascota.visibleEnLaApp(defaults) == app)
        }
    }

    /// Los atributos llevan el valor al abrir; los de antes de esta versión (sin la clave) se leen sin mascota.
    @Test func atributos_viajanYLosViejosSeLeenSinMascota() throws {
        let voz = TarjetaVozAtributos(sesion: "s", mascota: false)
        let copia = try JSONDecoder().decode(TarjetaVozAtributos.self, from: JSONEncoder().encode(voz))
        #expect(copia.mascota == false)

        let vieja = try JSONDecoder().decode(TarjetaApplePayAtributos.self,
                                             from: Data(#"{"referencia":"applepay:x"}"#.utf8))
        #expect(vieja.mascota == nil)
        let viejoPago = try JSONDecoder().decode(TarjetaPagoAtributos.self,
                                                 from: Data(#"{"pagoID":"x","vencimiento":0}"#.utf8))
        #expect(viejoPago.mascota == nil)
    }
}
