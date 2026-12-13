//
//  LiveActivities24IdentidadTextosTests.swift
//  YalaTests
//
//  Pieza 1 de la identidad de la Live Activity (card YAL-420, decisiones 3 a 6 de las maquetas del 13-dic-2026): el monto
//  corto de la isla (sin símbolo en la moneda principal, sin decimales desde 1 000) y los textos «Aprobar en Yala»,
//  «Poner el monto en Yala», «Falta la cuenta» y «Falta la categoría» en los 16 idiomas.
//

import Foundation
import Testing
@testable import Yala

struct LiveActivities24IdentidadTextosTests {

    private let enUS = Locale(identifier: "en_US")
    private typealias L = LiveActivities24Logica

    // MARK: El monto corto de la isla

    @Test(arguments: [
        (42.90, "42.90"),
        (954.50, "954.50"),
        (1_254.90, "1,255"),
        (12_480.00, "12,480"),
        (999.994, "999.99"),
        (999.996, "1,000"),
        (1_254.50, "1,255"),
    ])
    func enLaMonedaPrincipalVaSinSimboloYSinDecimalesDesdeMil(valor: Double, esperado: String) {
        #expect(L.montoCompacto(valor, moneda: "PEN", principal: "PEN", locale: enUS) == esperado)
    }

    @Test func otraMonedaLlevaSuCodigoParaNoConfundirseConLaPrincipal() {
        #expect(L.montoCompacto(42.90, moneda: "USD", principal: "PEN", locale: enUS) == "USD 42.90")
        #expect(L.montoCompacto(12_480, moneda: "USD", principal: "PEN", locale: enUS) == "USD 12,480")
        // «$» es de seis monedas: con el peso mexicano de principal, un pago en dólares sigue diciendo que es en dólares.
        #expect(L.montoCompacto(42.90, moneda: "usd", principal: "MXN", locale: enUS) == "USD 42.90")
        #expect(L.montoCompacto(42.90, moneda: "usd", principal: "USD", locale: enUS) == "42.90")
    }

    @Test func elMontoCortoSigueElFormatoDelIdioma() {
        #expect(L.montoCompacto(1_254.90, moneda: "EUR", principal: "EUR", locale: Locale(identifier: "es_ES")) == "1255"
                || L.montoCompacto(1_254.90, moneda: "EUR", principal: "EUR", locale: Locale(identifier: "es_ES")) == "1.255")
        #expect(L.montoCompacto(954.5, moneda: "EUR", principal: "EUR", locale: Locale(identifier: "de_DE")) == "954,50")
    }

    // MARK: La tarjeta de Apple Pay

    private func datos(monto: String? = "S/ 12,480.00", importe: Double? = 12_480, moneda: String? = nil,
                       cuenta: String? = "PRUEBA-Cuenta", categoria: String? = "Supermercado") -> ApplePayTarjetaDatos {
        var d = ApplePayTarjetaDatos(
            referencia: "applepay:prueba", monto: monto, comercio: "PRUEBA-Tambo", tarjeta: nil, cuentaID: nil,
            cuentaNombre: cuenta, subcategoriaID: nil, subcategoriaNombre: categoria, clave: nil, creadaEn: 0)
        d.importe = importe
        d.moneda = moneda
        return d
    }

    @MainActor @Test func laIslaDeApplePayLleva12480EnteroYSinSimbolo() {
        let principal = CurrencyDefaults.currentPreferred
        let estado = LiveActivities24ApplePay.estado(datos(moneda: principal), fase: .propuesta)
        #expect(estado.compacto == L.montoCompacto(12_480, moneda: principal, principal: principal))
        #expect(!estado.compacto.contains("S/"))
        #expect(!estado.compacto.contains(".00") && !estado.compacto.contains(",00"))
        // La pantalla bloqueada sigue con el monto entero.
        #expect(estado.cifra == "S/ 12,480.00")
    }

    @MainActor @Test func sinImporteNiMonedaLaIslaEnsenaElMontoEnteroComoAntes() {
        let estado = LiveActivities24ApplePay.estado(datos(importe: nil, moneda: nil), fase: .propuesta)
        #expect(estado.compacto == "S/ 12,480.00")
        let sinMonto = LiveActivities24ApplePay.estado(datos(monto: nil, importe: nil), fase: .propuesta)
        #expect(sinMonto.compacto.isEmpty)
        let guardado = LiveActivities24ApplePay.estado(datos(moneda: "PEN"), fase: .guardado)
        #expect(guardado.compacto == "✓")
    }

    @MainActor @Test func losBotonesYLasEtiquetasDicenQueFaltaYQueHacer() {
        typealias T = LiveActivities24Texto
        let p = CurrencyDefaults.currentPreferred

        let sinMonto = LiveActivities24ApplePay.estado(datos(monto: nil, importe: nil), fase: .propuesta)
        #expect(sinMonto.botones.map(\.titulo) == [T.Boton.completarEnYala])
        #expect(sinMonto.botones.first?.etiquetaAccesible == T.string("a11y.completarEnYala"))

        let sinCuenta = LiveActivities24ApplePay.estado(datos(moneda: p, cuenta: nil), fase: .propuesta)
        #expect(sinCuenta.botones.map(\.titulo) == [T.Boton.completar])
        #expect(sinCuenta.botones.first?.etiquetaAccesible == T.Accesible.completar)
        #expect(sinCuenta.pildoras.map(\.texto) == [T.ApplePay.sinCuentaPildora, "Supermercado"])

        let sinCategoria = LiveActivities24ApplePay.estado(datos(moneda: p, categoria: nil), fase: .propuesta)
        #expect(sinCategoria.botones.map(\.titulo) == [T.Boton.completar])
        #expect(sinCategoria.pildoras.map(\.texto) == ["PRUEBA-Cuenta", T.ApplePay.sinCategoriaPildora])

        let completo = LiveActivities24ApplePay.estado(datos(moneda: p), fase: .propuesta)
        #expect(completo.botones.map(\.titulo) == [T.Boton.editar, T.Boton.guardar])

        let guardado = LiveActivities24ApplePay.estado(datos(moneda: p), fase: .guardado)
        #expect(guardado.botones.map(\.titulo) == [T.Boton.deshacer])
    }

    // MARK: La tarjeta del pago planificado

    @MainActor @Test func laIslaDelPagoPlanificadoLlevaElMontoCorto() {
        let principal = CurrencyDefaults.currentPreferred
        let base = LiveActivities24Pago.Datos(pagoID: UUID(), vencimiento: Date(timeIntervalSince1970: 0),
                                              nombre: "PRUEBA-Alquiler", monto: "S/ 1,254.90", cuenta: nil,
                                              importe: 1_254.90, moneda: principal)
        let vence = LiveActivities24Pago.estado(base, fase: .vence)
        #expect(vence.compacto == L.montoCompacto(1_254.90, moneda: principal, principal: principal))
        #expect(vence.cifra == "S/ 1,254.90")
        #expect(vence.pildoras.map(\.texto) == [LiveActivities24Texto.Pago.sinCuentaPildora])
        // «Elegir cuenta» es un botón y se queda como estaba.
        #expect(vence.botones.map(\.titulo) == [LiveActivities24Texto.Boton.elegirCuenta])

        var sinImporte = base
        sinImporte.importe = nil
        #expect(LiveActivities24Pago.estado(sinImporte, fase: .vence).compacto == "S/ 1,254.90")
        #expect(LiveActivities24Pago.estado(base, fase: .pagado).compacto == "✓")
    }

    // MARK: Los 16 idiomas

    static let idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt",
                          "pt-BR", "pt-PT", "zh-Hans"]

    private func tabla(_ idioma: String) throws -> [String: String] {
        let ruta = try #require(Bundle.main.path(forResource: "LiveActivities24", ofType: "strings", inDirectory: nil,
                                                 forLocalization: idioma), "Falta LiveActivities24.strings en \(idioma)")
        return try #require(NSDictionary(contentsOfFile: ruta) as? [String: String])
    }

    @Test(arguments: idiomas)
    func lasClavesCambiadasEstanEnCadaIdiomaYYaNoDicenLoDeAntes(idioma: String) throws {
        let t = try tabla(idioma)
        let claves = ["boton.completar", "boton.completarEnYala", "a11y.completar", "a11y.completarEnYala",
                      "applePay.sinCuenta.pildora", "applePay.sinCategoria.pildora", "pago.sinCuenta.pildora"]
        for clave in claves {
            let valor = try #require(t["liveActivities24.\(clave)"], "Falta \(clave) en \(idioma)")
            #expect(!valor.isEmpty)
        }
        // Lo de antes, por idioma: «Completar» y «Sin cuenta» no vuelven.
        let viejos: [String: [String]] = [
            "es": ["Completar", "Sin cuenta", "Sin categoría"], "es-419": ["Completar", "Sin cuenta", "Sin categoría"],
            "es-AR": ["Completar", "Sin cuenta", "Sin categoría"], "es-ES": ["Completar", "Sin cuenta", "Sin categoría"],
            "en": ["Complete", "No account", "No category"], "en-GB": ["Complete", "No account", "No category"],
            "de": ["Ergänzen", "ergänzen", "Kein Konto", "Keine Kategorie"],
            "fr": ["Compléter", "Sans compte", "Sans catégorie"], "it": ["Completa", "Nessun conto", "Nessuna categoria"],
            "ja": ["入力する", "Yalaで入力", "口座なし", "カテゴリなし"], "nl": ["Vul aan", "Geen rekening", "Geen categorie"],
            "pl": ["Uzupełnij", "Bez konta", "Bez kategorii"], "pt": ["Completar", "Sem conta", "Sem categoria"],
            "pt-BR": ["Completar", "Sem conta", "Sem categoria"], "pt-PT": ["Completar", "Sem conta", "Sem categoria"],
            "zh-Hans": ["补全", "无账户", "无类别"],
        ]
        for clave in claves {
            let valor = t["liveActivities24.\(clave)"] ?? ""
            for viejo in viejos[idioma] ?? [] {
                let dice = valor == viejo || [",", "，", "。", " "].contains { valor.hasPrefix(viejo + $0) }
                #expect(!dice, "\(idioma) · \(clave) sigue diciendo «\(viejo)»: \(valor)")
            }
        }
    }

    @Test func enEspanolDiceLoQueEligioJurgen() throws {
        for idioma in ["es", "es-419", "es-AR"] {
            let t = try tabla(idioma)
            #expect(t["liveActivities24.boton.completar"] == "Aprobar en Yala")
            #expect(t["liveActivities24.boton.completarEnYala"] == "Poner el monto en Yala")
            #expect(t["liveActivities24.applePay.sinCuenta.pildora"] == "Falta la cuenta")
            #expect(t["liveActivities24.applePay.sinCategoria.pildora"] == "Falta la categoría")
            #expect(t["liveActivities24.pago.sinCuenta.pildora"] == "Falta la cuenta")
        }
        let es = try tabla("es-ES")
        #expect(es["liveActivities24.boton.completarEnYala"] == "Poner el importe en Yala")
        #expect(es["liveActivities24.applePay.sinCuenta.pildora"] == "Falta la cuenta")
    }

    @Test func todosLosIdiomasTienenLasMismasClaves() throws {
        let base = Set(try tabla("es").keys)
        for idioma in Self.idiomas {
            #expect(Set(try tabla(idioma).keys) == base, "\(idioma) no tiene las mismas claves que es")
        }
    }
}
