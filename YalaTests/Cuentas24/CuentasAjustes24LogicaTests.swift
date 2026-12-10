//
//  CuentasAjustes24LogicaTests.swift
//  YalaTests
//
//  Cuentas 2.4, puntos 2, 5 y 6: el «% del límite» de una tarjeta, el total de Ajustes › Cuentas, el límite del plan
//  gratis al desarchivar varias, el saldo de la vista previa del formulario, la frase de «Corregir el saldo» y los
//  textos en los 16 idiomas.
//

import Foundation
import Testing
@testable import Yala

@Suite("Cuentas 2.4 · lista, tarjeta y formulario")
struct CuentasAjustes24LogicaTests {

    // MARK: - 2 · Lo que se debe de la tarjeta

    @Test func usoDelLimite_esLoQueSeDebeEntreElLimite() throws {
        let uso = try #require(CuentasAjustes24Logica.usoDelLimite(saldo: -410, limite: 1000))
        #expect(abs(uso.fraccionUsada - 0.41) < 0.0001)
        #expect(CuentasAjustes24Logica.porcentaje(uso.fraccionUsada, locale: Locale(identifier: "en_US")) == "41%")
    }

    @Test func usoDelLimite_saldoAFavor_noUsaNada() throws {
        let uso = try #require(CuentasAjustes24Logica.usoDelLimite(saldo: 120, limite: 1000))
        #expect(uso.fraccionUsada == 0)
        let residuo = try #require(CuentasAjustes24Logica.usoDelLimite(saldo: -1e-14, limite: 1000))
        #expect(residuo.fraccionUsada == 0, "un saldo que se pinta como cero no es deuda")
    }

    @Test func usoDelLimite_sinLimite_noHay() {
        #expect(CuentasAjustes24Logica.usoDelLimite(saldo: -410, limite: nil) == nil)
        #expect(CuentasAjustes24Logica.usoDelLimite(saldo: -410, limite: 0) == nil)
    }

    @Test func usoDelLimite_pasarseSeDiceTalCual() throws {
        let uso = try #require(CuentasAjustes24Logica.usoDelLimite(saldo: -1120, limite: 1000))
        #expect(CuentasAjustes24Logica.porcentaje(uso.fraccionUsada, locale: Locale(identifier: "en_US")) == "112%")
    }

    @Test func muestraLimite_soloTarjetaDeUnaDivisaFueraDeSoloGastos() {
        #expect(CuentasAjustes24Logica.muestraLimite(esTarjetaDeCredito: true, tieneLineas: false, soloGastos: false))
        #expect(!CuentasAjustes24Logica.muestraLimite(esTarjetaDeCredito: false, tieneLineas: false, soloGastos: false))
        #expect(!CuentasAjustes24Logica.muestraLimite(esTarjetaDeCredito: true, tieneLineas: true, soloGastos: false))
        #expect(!CuentasAjustes24Logica.muestraLimite(esTarjetaDeCredito: true, tieneLineas: false, soloGastos: true))
    }

    @Test func importeMostrado_laTarjetaSeLeeComoDeuda() {
        #expect(CuentasAjustes24Logica.importeMostrado(saldo: -410, esTarjetaDeCredito: true) == 410)
        #expect(CuentasAjustes24Logica.importeMostrado(saldo: -410, esTarjetaDeCredito: false) == -410)
        #expect(CuentasAjustes24Logica.importeMostrado(saldo: 50, esTarjetaDeCredito: true) == 50)
    }

    // MARK: - 5 · Total de Ajustes › Cuentas

    @Test func total_sumaEnLaPreferida_sinLasExcluidas() {
        let total = CuentasAjustes24Logica.total(
            [
                .init(saldo: 1000, divisa: "PEN", sumaEnSaldo: true),
                .init(saldo: 100, divisa: "USD", sumaEnSaldo: true),
                .init(saldo: 9999, divisa: "PEN", sumaEnSaldo: false),
            ],
            divisaPreferida: "PEN"
        ) { monto, _ in (monto * 3.75, true) }
        #expect(abs(total.valor - 1375) < 0.001)
        #expect(!total.esAproximado)
    }

    @Test func total_conUnaTasaQueNoEsExacta_marcaAproximado() {
        let total = CuentasAjustes24Logica.total(
            [.init(saldo: 10, divisa: "PEN", sumaEnSaldo: true), .init(saldo: 1000, divisa: "USD", sumaEnSaldo: true)],
            divisaPreferida: "PEN"
        ) { monto, _ in (monto * 3.75, false) }
        #expect(total.esAproximado)
    }

    /// El denominador es el total que se ENSEÑA, no la suma de magnitudes (`currency-fx.md`). Con 10.000 a favor, una
    /// tarjeta que debe 9.800 y 100 dólares a una tasa dudosa (375), el total es 575 y lo dudoso pesa el 65 %: marca.
    /// Con Σ|magnitudes| (20.175) daría 1,9 % y no marcaría.
    @Test func total_elDenominadorEsLoQueSeEnseña() {
        let total = CuentasAjustes24Logica.total(
            [
                .init(saldo: 10_000, divisa: "PEN", sumaEnSaldo: true),
                .init(saldo: -9_800, divisa: "PEN", sumaEnSaldo: true),
                .init(saldo: 100, divisa: "USD", sumaEnSaldo: true),
            ],
            divisaPreferida: "PEN"
        ) { monto, _ in (monto * 3.75, false) }
        #expect(abs(total.valor - 575) < 0.001)
        #expect(total.esAproximado)
    }

    /// Lo dudoso que no pesa en la cifra no la marca: 375 sobre 100.375 es el 0,4 %.
    @Test func total_loDudosoQueNoPesa_noMarca() {
        let total = CuentasAjustes24Logica.total(
            [.init(saldo: 100_000, divisa: "PEN", sumaEnSaldo: true), .init(saldo: 100, divisa: "USD", sumaEnSaldo: true)],
            divisaPreferida: "PEN"
        ) { monto, _ in (monto * 3.75, false) }
        #expect(!total.esAproximado)
    }

    @Test func total_sinTasa_noSumaYMarca() {
        let total = CuentasAjustes24Logica.total(
            [.init(saldo: 10, divisa: "PEN", sumaEnSaldo: true), .init(saldo: 1000, divisa: "USD", sumaEnSaldo: true)],
            divisaPreferida: "PEN"
        ) { _, _ in nil }
        #expect(total.valor == 10)
        #expect(total.esAproximado)
    }

    // MARK: - 5 · Desarchivar varias con el plan gratis

    @Test func desarchivar_conPlanGratis_noPasaDeCuatro() {
        #expect(CuentasAjustes24Logica.desarchivar(seleccionadas: 3, activas: 2, limite: 4, esPro: false)
                == .pasaDelLimite(limite: 4))
        #expect(CuentasAjustes24Logica.desarchivar(seleccionadas: 2, activas: 2, limite: 4, esPro: false) == .cabe)
        #expect(CuentasAjustes24Logica.desarchivar(seleccionadas: 1, activas: 4, limite: 4, esPro: false)
                == .pasaDelLimite(limite: 4))
    }

    @Test func desarchivar_conPro_siempreCabe() {
        #expect(CuentasAjustes24Logica.desarchivar(seleccionadas: 10, activas: 15, limite: 4, esPro: true) == .cabe)
        #expect(CuentasAjustes24Logica.desarchivar(seleccionadas: 10, activas: 15, limite: nil, esPro: false) == .cabe)
    }

    @Test func elLimiteDelPlanGratisSigueSiendoCuatro() {
        #expect(ProFeature.accounts.freeLimit == 4)
    }

    // MARK: - 6 · Formulario

    @Test func vistaPrevia_alCrear_esLoEscrito() {
        #expect(VistaPreviaCuenta24Logica.saldo(esEdicion: false, editaSaldoDeHoy: false, saldoActual: 0, escrito: 250) == 250)
        #expect(VistaPreviaCuenta24Logica.saldo(esEdicion: false, editaSaldoDeHoy: false, saldoActual: 0, escrito: nil) == 0)
    }

    @Test func vistaPrevia_alEditar_esElSaldoConElQueQueda() {
        #expect(VistaPreviaCuenta24Logica.saldo(esEdicion: true, editaSaldoDeHoy: true, saldoActual: 900, escrito: 850) == 850)
        #expect(VistaPreviaCuenta24Logica.saldo(esEdicion: true, editaSaldoDeHoy: true, saldoActual: 900, escrito: nil) == 900)
        #expect(VistaPreviaCuenta24Logica.saldo(esEdicion: true, editaSaldoDeHoy: false, saldoActual: 900, escrito: 50) == 900)
    }

    @Test func vistaPrevia_nombreVacio_usaElRotulo() {
        #expect(VistaPreviaCuenta24Logica.nombre("  ", porDefecto: "Nombre") == "Nombre")
        #expect(VistaPreviaCuenta24Logica.nombre(" BCP ", porDefecto: "Nombre") == "BCP")
    }

    @Test func corregirSaldo_diceElSentidoDeLaDiferencia() {
        #expect(CorregirSaldo24Logica.sentido(diferencia: -120) == .menos)
        #expect(CorregirSaldo24Logica.sentido(diferencia: 35.5) == .mas)
        #expect(CorregirSaldo24Logica.sentido(diferencia: 0.004) == .cuadra)
        #expect(CorregirSaldo24Logica.explicacion(diferencia: -1) == L10n.Cuentas24.tienesMenos)
        #expect(CorregirSaldo24Logica.explicacion(diferencia: 1) == L10n.Cuentas24.tienesMas)
    }

    // MARK: - Textos en los 16 idiomas

    private static let idiomas = [
        "es", "es-419", "es-AR", "es-ES", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt-BR", "pt-PT", "pt", "zh-Hans",
    ]

    private static func catalogo(_ idioma: String) throws -> [String: String] {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let texto = try String(
            contentsOf: raiz.appendingPathComponent("Yala/Resources/\(idioma).lproj/Cuentas24.strings"), encoding: .utf8)
        var entradas: [String: String] = [:]
        let patron = try NSRegularExpression(pattern: #"^"([^"]+)"\s*=\s*"((?:[^"\\]|\\.)*)";"#, options: .anchorsMatchLines)
        for m in patron.matches(in: texto, range: NSRange(texto.startIndex..., in: texto)) {
            guard let k = Range(m.range(at: 1), in: texto), let v = Range(m.range(at: 2), in: texto) else { continue }
            entradas[String(texto[k])] = String(texto[v])
        }
        return entradas
    }

    private static func huecos(_ texto: String) -> [String] {
        let patron = try? NSRegularExpression(pattern: #"%(@|d|ld)"#)
        return patron?.matches(in: texto, range: NSRange(texto.startIndex..., in: texto)).compactMap {
            Range($0.range, in: texto).map { String(texto[$0]) }
        }.sorted() ?? []
    }

    @Test func textos_losDieciseisIdiomasTienenLasMismasClavesYHuecos() throws {
        let base = try Self.catalogo("es-419")
        #expect(base.count >= 30)
        for idioma in Self.idiomas {
            let catalogo = try Self.catalogo(idioma)
            #expect(Set(catalogo.keys) == Set(base.keys), "\(idioma): faltan o sobran claves")
            for (clave, valor) in base {
                #expect(Self.huecos(catalogo[clave] ?? "") == Self.huecos(valor), "\(idioma): \(clave) cambia los huecos")
            }
        }
    }

    @Test func textos_elEspanolNeutroDiceLoDeLaMaqueta() throws {
        let es = try Self.catalogo("es-419")
        #expect(es["cuentas24.formulario.tienesMenos"] == "Tienes menos de lo que Yala cree: quizá falta anotar un gasto.")
        #expect(es["cuentas24.gasto.titulo"] == "Tu gasto del mes")
        #expect(es["cuentas24.gasto.dondeGastas"] == "Dónde gastas")
        #expect(es["cuentas24.gasto.conQueCuenta"] == "Con qué cuenta")
    }
}
