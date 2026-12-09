//
//  CuentaEnElAsistenteTests.swift
//  YalaTests
//
//  Asistente de «Nuevo pago planificado» (encargo del 7-dic-2026, opción A de Jürgen): «¿De qué cuenta sale?» va justo
//  antes del monto, con y sin grupos; sin cuentas no se pregunta. La moneda del monto sigue a la cuenta elegida (o al
//  reparto, si es compartido), la del reparto llega marcada con la de la cuenta, y al cambiar la del reparto la cuenta
//  pasa a una de esa moneda. Sin almacén: la lógica pura.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Pago planificado · la cuenta antes del monto")
struct CuentaEnElAsistenteTests {
    typealias Logica = AsistentePagoPlanificadoLogica

    // MARK: - El orden

    @Test("sin grupos: la cuenta va justo antes del monto, y ya no se pregunta en «¿Algo más?»")
    func ordenSinGrupos() {
        #expect(Logica.pasos(tieneGrupos: false, conGrupo: false)
                == [.tipo, .nombre, .cuenta, .monto, .frecuencia, .dia, .aviso, .algoMas, .resumen])
        #expect(Logica.pasos == Logica.pasos(tieneGrupos: false, conGrupo: false))
    }

    @Test("con grupos: cuenta → monto → ¿compartido? → ¿cómo lo dividen?, en ese orden")
    func ordenConGrupos() {
        #expect(Logica.pasos(tieneGrupos: true, conGrupo: false)
                == [.tipo, .nombre, .cuenta, .monto, .compartido, .frecuencia, .dia, .aviso, .algoMas, .resumen])
        #expect(Logica.pasos(tieneGrupos: true, conGrupo: true)
                == [.tipo, .nombre, .cuenta, .monto, .compartido, .reparto, .frecuencia, .dia, .aviso, .algoMas,
                    .resumen])
    }

    @Test("sin ninguna cuenta no se pregunta: no habría qué elegir")
    func sinCuentas() {
        #expect(!Logica.pasos(tieneGrupos: false, conGrupo: false, tieneCuentas: false).contains(.cuenta))
        #expect(!Logica.pasos(tieneGrupos: true, conGrupo: true, tieneCuentas: false).contains(.cuenta))
    }

    @Test("con la cuenta propuesta ya marcada, «Siguiente» va encendido; sin cuenta, apagado")
    func siguienteEnLaCuenta() {
        var r = Logica.Respuestas()
        #expect(Logica.puedeSeguir(en: .cuenta, r), "Llega con la cuenta que propone el formulario.")
        r.tieneCuenta = false
        #expect(!Logica.puedeSeguir(en: .cuenta, r))
    }

    // MARK: - La moneda

    @Test("el monto se escribe en la moneda de la cuenta elegida, no en la de siempre")
    func monedaDelMontoSigueALaCuenta() {
        #expect(Logica.monedaDelMonto(cuenta: "USD", reparto: nil, porDefecto: "PEN") == "USD")
        #expect(Logica.monedaDelMonto(cuenta: "PEN", reparto: nil, porDefecto: "USD") == "PEN")
        #expect(Logica.monedaDelMonto(cuenta: nil, reparto: nil, porDefecto: "PEN") == "PEN",
                "Sin cuenta, la moneda de siempre.")
    }

    @Test("compartido: el monto es el total que se divide, en la moneda del reparto")
    func monedaDelMontoCompartido() {
        #expect(Logica.monedaDelMonto(cuenta: "PEN", reparto: "USD", porDefecto: "PEN") == "USD")
    }

    @Test("el reparto llega marcado con la moneda de la cuenta; sin cuenta, con la del grupo")
    func monedaDelReparto() {
        #expect(Logica.monedaDelReparto(cuenta: "USD", grupo: "PEN") == "USD")
        #expect(Logica.monedaDelReparto(cuenta: nil, grupo: "PEN") == "PEN")
    }

    // MARK: - La cuenta que sigue a la moneda del reparto

    private struct C: Equatable { let nombre: String; let moneda: String }
    private let bcp = C(nombre: "BCP", moneda: "PEN")
    private let interbank = C(nombre: "Interbank", moneda: "PEN")
    private let dolares = C(nombre: "Dólares", moneda: "USD")

    @Test("si la elegida ya es de esa moneda, se queda")
    func cuentaElegidaSeQueda() {
        let cuenta = Logica.cuenta(para: "PEN", elegida: interbank, propuesta: bcp,
                                   cuentas: [bcp, interbank, dolares], moneda: \.moneda)
        #expect(cuenta == interbank)
    }

    @Test("si no, la propuesta de esa moneda; si tampoco, la primera de esa moneda; si no hay, ninguna")
    func cuentaQueSigueALaMoneda() {
        #expect(Logica.cuenta(para: "PEN", elegida: dolares, propuesta: interbank,
                              cuentas: [bcp, interbank, dolares], moneda: \.moneda) == interbank)
        #expect(Logica.cuenta(para: "USD", elegida: bcp, propuesta: bcp,
                              cuentas: [bcp, interbank, dolares], moneda: \.moneda) == dolares)
        #expect(Logica.cuenta(para: "EUR", elegida: bcp, propuesta: bcp,
                              cuentas: [bcp, interbank, dolares], moneda: \.moneda) == nil)
    }

    // MARK: - Lo que no cambia

    @Test("el guiado de pagos de Yala IA tiene su propia lista de preguntas, que no cambia")
    func guiadoDeYalaIA() {
        #expect(ChatGuidedEngine.scheduledPaymentSpec.steps
                == [.suggestion, .name, .amount, .frequency, .when, .account, .subcategory, .currency, .advanced,
                    .paymentSubscription, .paymentReminder, .paymentEnd, .paymentNote, .paymentTags, .paymentPanel])
    }
}
