//
//  AvisoBancoIALogicaTests.swift
//  YalaTests
//
//  La decisión de cuenta y categoría de lo que llega por correo del banco y Apple Pay (2.3, aviso-banco-push): la
//  escalera del teléfono manda, la clase del aviso separa entre varias, el historial del comercio gana a la IA, la IA solo
//  entra si falta algo, y sin Pro no hay IA.
//

import Foundation
import Testing
@testable import Yala

private let credito = CuentaSolaAlLeer.Cuenta(
    id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, name: "BCP Crédito", kind: .creditCard,
    currencyCode: "PEN", accountNumber: nil)
private let debito = CuentaSolaAlLeer.Cuenta(
    id: UUID(uuidString: "00000000-0000-4000-8000-000000000002")!, name: "BCP Débito", kind: .bank,
    currencyCode: "PEN", accountNumber: nil)
private let interbankUSD = CuentaSolaAlLeer.Cuenta(
    id: UUID(uuidString: "00000000-0000-4000-8000-000000000003")!, name: "Interbank Dólares", kind: .bank,
    currencyCode: "USD", accountNumber: nil)
private let todas = [credito, debito, interbankUSD]

@Suite("Aviso del banco · la cuenta")
struct AvisoBancoCuentaTests {

    @Test func elCasoBCP_laClaseDelAviso_separaCreditoDeDebito_sinIA() {
        // «BCP» casa con las dos; los 4 dígitos no están guardados; las dos en soles. La tarjeta de crédito decide.
        let lectura = CuentaSolaAlLeer.leer(mention: "BCP 9523", last4: "9523", among: todas)
        #expect(lectura == .varias([credito.id, debito.id]))
        let origen = AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: .creditCard, divisa: "PEN", iaCuenta: nil, iaConfianza: 0, candidatas: todas)
        #expect(origen == .telefono(credito.id))
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: .debitCard, divisa: "PEN", iaCuenta: nil, iaConfianza: 0, candidatas: todas) == .telefono(debito.id))
    }

    @Test func sinClase_niDivisaQueDesempate_niIA_noElige() {
        let lectura = CuentaSolaAlLeer.Lectura.varias([credito.id, debito.id])
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: nil, divisa: "PEN", iaCuenta: nil, iaConfianza: 0, candidatas: todas) == .ninguna)
    }

    @Test func laEscaleraGanaALaIA() {
        let origen = AvisoBancoIALogica.elegirCuenta(
            lectura: .elegida(debito.id, .last4), clase: .creditCard, iaCuenta: "BCP Crédito", iaConfianza: 1,
            candidatas: todas)
        #expect(origen == .telefono(debito.id))
    }

    @Test func laIA_soloEligeEntreLasQueCasaron_yConConfianza() {
        let lectura = CuentaSolaAlLeer.Lectura.varias([credito.id, debito.id])
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: nil, iaCuenta: "bcp credito", iaConfianza: 0.8, candidatas: todas) == .ia(credito.id))
        // Una cuenta que no casó con lo leído no vale, aunque exista.
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: nil, iaCuenta: "Interbank Dólares", iaConfianza: 0.9, candidatas: todas) == .ninguna)
        // Por debajo de la confianza mínima, pregunta.
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: nil, iaCuenta: "BCP Crédito", iaConfianza: 0.3, candidatas: todas) == .ninguna)
        // Un nombre inventado no vale.
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: .ninguna, clase: nil, iaCuenta: "Tarjeta Oro", iaConfianza: 1, candidatas: todas) == .ninguna)
    }

    @Test func laDivisa_desempataAntesQueLaIA() {
        let lectura = CuentaSolaAlLeer.Lectura.varias([credito.id, interbankUSD.id])
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: lectura, clase: nil, divisa: "USD", iaCuenta: "BCP Crédito", iaConfianza: 1, candidatas: todas)
            == .telefono(interbankUSD.id))
    }

    @Test func dosReglasQueChocan_noEligenNiPorDivisa() {
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: .choqueReglas([]), clase: .creditCard, iaCuenta: "BCP Crédito", iaConfianza: 1, candidatas: todas)
            == .choqueReglas)
    }

    @Test func sinNadaLeido_laClaseElige_soloSiEsLaUnicaDeEsaClase() {
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: .ninguna, clase: .creditCard, iaCuenta: nil, iaConfianza: 0, candidatas: todas) == .telefono(credito.id))
        // Dos de banco: la clase «débito» no decide.
        #expect(AvisoBancoIALogica.elegirCuenta(
            lectura: .ninguna, clase: .debitCard, iaCuenta: nil, iaConfianza: 0, candidatas: todas) == .ninguna)
        // Una billetera no se separa por clase.
        #expect(AvisoBancoIALogica.unicaDeLaClase(entre: todas, clase: .wallet) == nil)
    }
}

@Suite("Aviso del banco · la categoría y Apple Pay")
struct AvisoBancoCategoriaTests {

    @Test func elHistorialGana_yLaIASoloEntraSiFalta() {
        #expect(!AvisoBancoIALogica.usaCategoriaDeIA(historialDio: true, iaCategoria: "Restaurantes", iaConfianza: 1))
        #expect(AvisoBancoIALogica.usaCategoriaDeIA(historialDio: false, iaCategoria: "Restaurantes", iaConfianza: 0.7))
        #expect(!AvisoBancoIALogica.usaCategoriaDeIA(historialDio: false, iaCategoria: nil, iaConfianza: 1))
        #expect(!AvisoBancoIALogica.usaCategoriaDeIA(historialDio: false, iaCategoria: "  ", iaConfianza: 1))
        #expect(!AvisoBancoIALogica.usaCategoriaDeIA(historialDio: false, iaCategoria: "Restaurantes", iaConfianza: 0.2))
    }

    @Test func applePay_sinPro_noPideIA_niConTodoPuesto() {
        #expect(!AvisoBancoIALogica.applePayPideIA(esPro: false, permisoIA: true, tieneCuenta: false, tieneCategoria: false, tieneComercio: true))
        #expect(!AvisoBancoIALogica.applePayPideIA(esPro: true, permisoIA: true, tieneCuenta: true, tieneCategoria: true, tieneComercio: true))
        #expect(!AvisoBancoIALogica.applePayPideIA(esPro: true, permisoIA: true, tieneCuenta: false, tieneCategoria: false, tieneComercio: false))
        #expect(AvisoBancoIALogica.applePayPideIA(esPro: true, permisoIA: true, tieneCuenta: true, tieneCategoria: false, tieneComercio: true))
    }

    @Test func applePay_laFrase_noLlevaMasQueImporteComercioYTarjeta() {
        #expect(AvisoBancoIALogica.applePayFrase(importe: "S/ 25.90", comercio: "Tambo", tarjeta: nil) == "Apple Pay: S/ 25.90 en Tambo")
        #expect(AvisoBancoIALogica.applePayFrase(importe: "S/ 25.90", comercio: "Tambo", tarjeta: "BCP Visa")
            == "Apple Pay: S/ 25.90 en Tambo, pagado con BCP Visa")
    }

    @Test func losCuatroDigitos_seOfrecenSoloSiLaCuentaNoTieneNumero() {
        #expect(AvisoBancoIALogica.digitosParaGuardar(evidencia: "BCP · ****9523", numeroDeCuenta: nil) == "9523")
        #expect(AvisoBancoIALogica.digitosParaGuardar(evidencia: "BCP · ****9523", numeroDeCuenta: "12") == "9523")
        #expect(AvisoBancoIALogica.digitosParaGuardar(evidencia: "BCP · ****9523", numeroDeCuenta: "1934-1234-4417") == nil)
        #expect(AvisoBancoIALogica.digitosParaGuardar(evidencia: "BCP", numeroDeCuenta: nil) == nil)
        // Lo guardado vuelve a dar esos 4 en la escalera.
        #expect(CuentaSolaAlLeer.last4(ofAccountNumber: AvisoBancoIALogica.numeroDeCuentaGuardado("9523")) == "9523")
    }
}

@Suite("Aviso del banco · la marca «Sugerido»", .serialized)
struct AvisoBancoSugeridosTests {

    @Test func seEnsenia_mientrasSigaPuestoLoPropuesto() {
        let defaults = makeIsolatedDefaults(prefix: "sugeridos")
        let fecha = Date(timeIntervalSince1970: 1_800_000_000.123)
        AvisoBancoSugeridos.apuntar(.init(cuenta: "A", categoria: nil), createdAt: fecha, defaults: defaults)
        let marca = AvisoBancoSugeridos.marca(createdAt: fecha, defaults: defaults)
        #expect(AvisoBancoSugeridos.enseña(marca, cuentaActual: "A", categoriaActual: nil))
        #expect(!AvisoBancoSugeridos.enseña(marca, cuentaActual: "B", categoriaActual: nil))
        #expect(!AvisoBancoSugeridos.enseña(nil, cuentaActual: "A", categoriaActual: nil))
        // Una marca vacía ni se guarda.
        AvisoBancoSugeridos.apuntar(.init(), createdAt: fecha.addingTimeInterval(1), defaults: defaults)
        #expect(AvisoBancoSugeridos.marca(createdAt: fecha.addingTimeInterval(1), defaults: defaults) == nil)
    }

    @Test func guardaSoloLosUltimos() {
        let defaults = makeIsolatedDefaults(prefix: "sugeridosTope")
        for i in 0...AvisoBancoSugeridos.limite {
            AvisoBancoSugeridos.apuntar(.init(cuenta: "\(i)"), createdAt: Date(timeIntervalSince1970: Double(i)), defaults: defaults)
        }
        #expect(AvisoBancoSugeridos.marca(createdAt: Date(timeIntervalSince1970: 0), defaults: defaults) == nil)
        #expect(AvisoBancoSugeridos.marca(createdAt: Date(timeIntervalSince1970: Double(AvisoBancoSugeridos.limite)), defaults: defaults) != nil)
    }

    // La que viaja a la web y a los otros teléfonos (YAL-877). El formato lo lee `webapp/src/worker/lecturas/bandeja.ts`.

    @Test func laQueViaja_llevaInstanteCuentaYCategoria() {
        let defaults = makeIsolatedDefaults(prefix: "sugeridosViaja")
        AvisoBancoSugeridos.apuntar(.init(cuenta: "A", categoria: "B"), createdAt: Date(timeIntervalSince1970: 1), defaults: defaults)
        AvisoBancoSugeridos.apuntar(.init(cuenta: nil, categoria: "C"), createdAt: Date(timeIntervalSince1970: 2), defaults: defaults)
        // Otra vez el mismo borrador: gana la última y no se repite.
        AvisoBancoSugeridos.apuntar(.init(cuenta: "D", categoria: nil), createdAt: Date(timeIntervalSince1970: 1), defaults: defaults)
        #expect(defaults.string(forKey: AvisoBancoSugeridos.claveSincronizada) == "2000::C,1000:D:")
        #expect(PrefSyncKey.bandejaSugeridosIA.family == .panelPresenceEmptyValid)
    }

    @Test func otroTelefono_enseniaLaMarcaQueLlego() {
        let defaults = makeIsolatedDefaults(prefix: "sugeridosOtro")
        defaults.set("1000:A:,2001::C", forKey: AvisoBancoSugeridos.claveSincronizada)
        #expect(AvisoBancoSugeridos.marca(createdAt: Date(timeIntervalSince1970: 1), defaults: defaults) == .init(cuenta: "A", categoria: nil))
        // Un milisegundo de baile vale; dos segundos, no.
        #expect(AvisoBancoSugeridos.marca(createdAt: Date(timeIntervalSince1970: 2), defaults: defaults) == .init(cuenta: nil, categoria: "C"))
        #expect(AvisoBancoSugeridos.marca(createdAt: Date(timeIntervalSince1970: 4), defaults: defaults) == nil)
    }

    @Test func viajanSoloLasUltimas() {
        var texto = ""
        for i in 0...AvisoBancoSugeridos.limiteSincronizado {
            texto = AvisoBancoSugeridos.agregar(.init(cuenta: "A"), clave: "\(i)", a: texto)
        }
        #expect(texto.split(separator: ",").count == AvisoBancoSugeridos.limiteSincronizado)
        #expect(texto.hasPrefix("1:A:,"))
    }
}

@Suite("Aviso del banco · la lista para la IA")
struct AvisoBancoContextoTests {

    @Test func soloNombresClaseYDivisa() {
        let lista = AvisoBancoContexto.Lista(
            gastos: ["Comida"], ingresos: ["Sueldo"],
            cuentas: [CuentaSolaAlLeerPeticion.Cuenta(name: "BCP Crédito", kind: .creditCard, currencyCode: "PEN")])
        let cuerpo = lista.cuerpo
        #expect(cuerpo["expenseSubcategories"] as? [String] == ["Comida"])
        let cuentas = cuerpo["accounts"] as? [[String: String]]
        #expect(cuentas == [["name": "BCP Crédito", "kind": "credit card", "currency": "PEN"]])
    }

    @Test func seSubeSiCambio_oPasaronSieteDias() {
        let ahora = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(AvisoBancoContexto.tocaSubir(huella: "a", ultimaHuella: nil, ultimaVez: nil, ahora: ahora))
        #expect(!AvisoBancoContexto.tocaSubir(huella: "a", ultimaHuella: "a", ultimaVez: ahora.addingTimeInterval(-3600), ahora: ahora))
        #expect(AvisoBancoContexto.tocaSubir(huella: "b", ultimaHuella: "a", ultimaVez: ahora, ahora: ahora))
        #expect(AvisoBancoContexto.tocaSubir(
            huella: "a", ultimaHuella: "a", ultimaVez: ahora.addingTimeInterval(-AvisoBancoContexto.reenvioCadaSegundos), ahora: ahora))
    }

    @Test func laHuella_noDependeDelOrden() {
        let a = AvisoBancoContexto.Lista(gastos: ["B", "A"], ingresos: [], cuentas: [])
        let b = AvisoBancoContexto.Lista(gastos: ["A", "B"], ingresos: [], cuentas: [])
        #expect(a.huella == b.huella)
    }
}
