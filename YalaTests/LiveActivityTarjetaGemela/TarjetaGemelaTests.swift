//
//  TarjetaGemelaTests.swift
//  YalaTests
//
//  Live Activities gemelas (card YAL-632): Apple Pay y el correo del MISMO pago abren dos tarjetas, y usar una cierra
//  también la otra. Dos pagos distintos, aunque se parezcan, no se tocan.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct TarjetaGemelaTests {

    typealias G = LiveActivities24TarjetaGemela

    private let pago = "applepay:11111111-1111-1111-1111-111111111111"
    private let otroPago = "applepay:22222222-2222-2222-2222-222222222222"
    private let correo = "mail:aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    private let otroCorreo = "mail:bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"

    private func applePay(_ ref: String, _ importe: Double = 25, _ moneda: String = "PEN",
                          _ comercio: String = "Tambo Miraflores") -> G.ApplePay {
        G.ApplePay(referencia: ref, importe: importe, moneda: moneda, comercio: comercio)
    }

    private func mail(_ ref: String, _ cifra: String = "S/ 25.00", _ comercio: String = "Tambo") -> G.Correo {
        G.Correo(referencia: ref, cifra: cifra, comercio: comercio)
    }

    private let sinVinculo: (G.ApplePay, G.Correo) -> G.Vinculo = { _, _ in .noSe }

    // MARK: Gemelas → se cierran las dos

    @Test func mismoGasto_porDatos_cadaUnaEncuentraALaOtra() {
        let aps = [applePay(pago)]
        let correos = [mail(correo)]
        #expect(G.gemela(de: pago, applePays: aps, correos: correos, vinculo: sinVinculo) == correo)
        #expect(G.gemela(de: correo, applePays: aps, correos: correos, vinculo: sinVinculo) == pago)
    }

    @Test func mismoGasto_porBorradorCompartido_aunqueLosDatosNoCasen() {
        // El comercio de Apple Pay y el del banco no se parecen; la Bandeja los unió en un borrador.
        let aps = [applePay(pago, 25, "PEN", "El Pv Miraflores M095 3")]
        let correos = [mail(correo, "S/ 25.00", "Supermercados Peruanos")]
        let unidos: (G.ApplePay, G.Correo) -> G.Vinculo = { _, _ in .mismoGasto }
        #expect(G.gemela(de: pago, applePays: aps, correos: correos, vinculo: sinVinculo) == nil)
        #expect(G.gemela(de: pago, applePays: aps, correos: correos, vinculo: unidos) == correo)
        #expect(G.gemela(de: correo, applePays: aps, correos: correos, vinculo: unidos) == pago)
    }

    @Test func elBorradorCompartidoDesempataDosPagosIguales() {
        let aps = [applePay(pago), applePay(otroPago)]
        let correos = [mail(correo)]
        let vinculo: (G.ApplePay, G.Correo) -> G.Vinculo = { a, _ in a.referencia == otroPago ? .mismoGasto : .otroGasto }
        #expect(G.gemela(de: otroPago, applePays: aps, correos: correos, vinculo: vinculo) == correo)
        #expect(G.gemela(de: pago, applePays: aps, correos: correos, vinculo: vinculo) == nil)
        #expect(G.gemela(de: correo, applePays: aps, correos: correos, vinculo: vinculo) == otroPago)
    }

    // MARK: Gastos distintos → solo la tocada

    @Test func otroImporte_otraMoneda_otroComercio_noSonGemelas() {
        let aps = [applePay(pago)]
        #expect(G.gemela(de: pago, applePays: aps, correos: [mail(correo, "S/ 25.50")], vinculo: sinVinculo) == nil)
        #expect(G.gemela(de: pago, applePays: aps, correos: [mail(correo, "US$ 25.00")], vinculo: sinVinculo) == nil)
        #expect(G.gemela(de: pago, applePays: aps, correos: [mail(correo, "S/ 25.00", "Wong")], vinculo: sinVinculo) == nil)
    }

    @Test func sinComercioOSinMoneda_noSeAdivina() {
        #expect(G.gemela(de: pago, applePays: [applePay(pago)], correos: [mail(correo, "S/ 25.00", "")],
                         vinculo: sinVinculo) == nil)
        #expect(G.gemela(de: pago, applePays: [applePay(pago, 25, "PEN", "")], correos: [mail(correo)],
                         vinculo: sinVinculo) == nil)
        #expect(G.gemela(de: pago, applePays: [G.ApplePay(referencia: pago, importe: nil, moneda: nil, comercio: "Tambo")],
                         correos: [mail(correo)], vinculo: sinVinculo) == nil)
    }

    @Test func dosPagosIgualesElMismoDia_noSeCierraNinguna() {
        // Dos cafés iguales por Apple Pay y un correo: no se sabe de cuál es.
        let aps = [applePay(pago), applePay(otroPago)]
        let correos = [mail(correo)]
        #expect(G.gemela(de: pago, applePays: aps, correos: correos, vinculo: sinVinculo) == nil)
        #expect(G.gemela(de: correo, applePays: aps, correos: correos, vinculo: sinVinculo) == nil)
        // Y un pago con dos correos iguales, tampoco.
        #expect(G.gemela(de: pago, applePays: [applePay(pago)], correos: [mail(correo), mail(otroCorreo)],
                         vinculo: sinVinculo) == nil)
    }

    @Test func elBorradorDiceOtroGasto_ganaALosDatos() {
        let separados: (G.ApplePay, G.Correo) -> G.Vinculo = { _, _ in .otroGasto }
        #expect(G.gemela(de: pago, applePays: [applePay(pago)], correos: [mail(correo)], vinculo: separados) == nil)
    }

    @Test func laGemelaSeguraDeOtroNoSeLlevaPorDatos() {
        // El correo ya es seguro del otro pago: el primero, que solo casa por datos, no se lo lleva.
        let aps = [applePay(pago), applePay(otroPago)]
        let vinculo: (G.ApplePay, G.Correo) -> G.Vinculo = { a, _ in a.referencia == otroPago ? .mismoGasto : .noSe }
        #expect(G.gemela(de: pago, applePays: aps, correos: [mail(correo)], vinculo: vinculo) == nil)
    }

    @Test func otraTarjeta_noEsDeNadie() {
        let presupuesto = "liveActivities24.presupuesto.x.80"
        #expect(G.gemela(de: presupuesto, applePays: [applePay(pago)], correos: [mail(correo)], vinculo: sinVinculo) == nil)
    }

    // MARK: La cifra del servidor

    @Test func cifraDelServidor() {
        #expect(G.importeYMoneda(cifra: "S/ 1,250.50")?.0 == 1250.5)
        #expect(G.importeYMoneda(cifra: "S/ 1,250.50")?.1 == "PEN")
        #expect(G.importeYMoneda(cifra: "US$ 12.00")?.1 == "USD")
        #expect(G.importeYMoneda(cifra: "€ 1.250,50")?.0 == 1250.5)
        #expect(G.importeYMoneda(cifra: "COP 1,000.00")?.1 == "COP")
        #expect(G.importeYMoneda(cifra: "$ 12.00") == nil)
        #expect(G.importeYMoneda(cifra: "12.00") == nil)
    }

    // MARK: El borrador compartido

    @Test func vinculo_mismoBorrador_borradoresDistintos_oFaltaUno() {
        let identidad = UUID()
        let unido = G.Borrador(claves: ["ap1", "mail1"], syncID: nil)
        let soloPago = G.Borrador(claves: ["ap1"], syncID: nil)
        let soloCorreo = G.Borrador(claves: ["mail1"], syncID: identidad)
        #expect(G.vinculo(clavesApplePay: ["ap1"], claveCorreo: "mail1", identidadCorreo: nil, borradores: [unido])
            == .mismoGasto)
        #expect(G.vinculo(clavesApplePay: ["ap1"], claveCorreo: nil, identidadCorreo: identidad,
                          borradores: [soloPago, soloCorreo]) == .otroGasto)
        #expect(G.vinculo(clavesApplePay: ["ap1"], claveCorreo: "mail1", identidadCorreo: nil, borradores: [soloPago])
            == .noSe)
        #expect(G.vinculo(clavesApplePay: [], claveCorreo: "mail1", identidadCorreo: nil, borradores: [unido]) == .noSe)
        // El correo en la nube, con su identidad, unido al pago.
        let unidoPorIdentidad = G.Borrador(claves: ["ap1"], syncID: identidad)
        #expect(G.vinculo(clavesApplePay: ["ap1"], claveCorreo: nil, identidadCorreo: identidad,
                          borradores: [unidoPorIdentidad]) == .mismoGasto)
    }
}
