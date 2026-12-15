//
//  MascotaGruposFraseTests.swift
//  YalaTests
//
//  Mascota Yala IA en Grupos (pieza 3, card YAL-449): la frase del total de Compartido (punto 21) con una deuda,
//  varias, ninguna y montos ocultos; que no señala a una persona sola ni pone importes junto a quien te debe; y
//  «Cuentas claras» una sola vez por saldo (punto 22). Nombres ficticios.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct MascotaGruposFraseTests {

    private func fila(_ nombre: String, _ monto: Double, _ lado: GroupsViewModel.Perspective,
                      divisa: String = "PEN") -> GroupsViewModel.DebtRow {
        GroupsViewModel.DebtRow(id: "\(nombre)-\(divisa)-\(lado)", counterpartyName: nombre, amount: monto,
                                currencyCode: divisa, perspective: lado, wasConverted: false)
    }

    private let formato: (Double, String) -> String = { String(format: "%@ %.2f", $1, $0) }
    private let es = Locale(identifier: "es")

    // MARK: - Ninguna deuda

    @Test func sinDeudas_seCalla() {
        let grupos = [MascotaGruposFrase.Grupo(nombre: "Viaje a Cusco", deudas: [])]
        #expect(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato) == nil)
        #expect(MascotaGruposFrase.frase(grupos: [], montosOcultos: false, locale: es, formato: formato) == nil)
        // Restos de menos de un céntimo no cuentan como deuda.
        let restos = [MascotaGruposFrase.Grupo(nombre: "Piso", deudas: [fila("Ana", 0.004, .iOwe)])]
        #expect(MascotaGruposFrase.frase(grupos: restos, montosOcultos: false, locale: es, formato: formato) == nil)
    }

    // MARK: - Una deuda

    @Test func unaPersonaTeDebe_noSeLaNombra_niLlevaMonto() throws {
        let grupos = [MascotaGruposFrase.Grupo(nombre: "Piso", deudas: [fila("Beto", 30, .theyOweMe)])]
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato))
        #expect(frase == MascotaGruposText.teDebenUna(grupo: "Piso"))
        #expect(!frase.contains("Beto"))
        #expect(!frase.contains("30"))
    }

    @Test func debesAUnaPersona_llevaNombreYMonto() throws {
        let grupos = [MascotaGruposFrase.Grupo(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)])]
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato))
        #expect(frase == MascotaGruposText.debesAUna(monto: "PEN 40.00", persona: "Ana", grupo: "Piso"))
    }

    @Test func debesEnDosDivisas_lasUneConMas() throws {
        let grupos = [MascotaGruposFrase.Grupo(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe), fila("Ana", 5, .iOwe, divisa: "USD")])]
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato))
        #expect(frase == MascotaGruposText.debesAUna(monto: "PEN 40.00 + USD 5.00", persona: "Ana", grupo: "Piso"))
    }

    // MARK: - Varias

    @Test func variasPersonas_comoLaMaqueta() throws {
        let grupos = [
            MascotaGruposFrase.Grupo(nombre: "Viaje a Cusco", deudas: [fila("Beto", 110, .theyOweMe), fila("Ana", 80, .theyOweMe)]),
            MascotaGruposFrase.Grupo(nombre: "Piso compartido", deudas: [fila("Ana", 40, .iOwe)]),
        ]
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato))
        let esperado = MascotaGruposText.teDebenVarias(nombres: "Beto y Ana", grupo: "Viaje a Cusco") + " "
            + MascotaGruposText.debesAUna(monto: "PEN 40.00", persona: "Ana", grupo: "Piso compartido")
        #expect(frase == esperado)
        // Lo que te deben no lleva importes.
        #expect(!frase.contains("110"))
        #expect(!frase.contains("80"))
    }

    @Test func masDeTresTeDeben_noLasEnumera() {
        let deudas = ["Ana", "Beto", "Carla", "Dani"].map { fila($0, 10, .theyOweMe) }
        let frase = MascotaGruposFrase.fraseTeDeben(.init(nombre: "Fiesta", deudas: deudas), locale: es)
        #expect(frase == MascotaGruposText.teDebenMuchas(grupo: "Fiesta"))
    }

    @Test func debesAVarias_daLaSumaSinRepartir() {
        let deudas = [fila("Ana", 40, .iOwe), fila("Beto", 20, .iOwe)]
        let frase = MascotaGruposFrase.fraseDebes(.init(nombre: "Piso", deudas: deudas), montosOcultos: false, formato: formato)
        #expect(frase == MascotaGruposText.debesAVarias(monto: "PEN 60.00", grupo: "Piso"))
    }

    @Test func masDeTresFrases_cierraConMasGrupos() throws {
        let grupos = (1...5).map { MascotaGruposFrase.Grupo(nombre: "G\($0)", deudas: [fila("Ana", 10, .iOwe)]) }
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato))
        #expect(frase.hasSuffix(MascotaGruposText.masGrupos))
        #expect(!frase.contains("G4"))
    }

    /// Con muchos grupos que te deben, lo que debes no se queda fuera, y lo que dice nombres va primero.
    @Test func loQueDebes_siempreEntra() throws {
        var grupos = (1...4).map { MascotaGruposFrase.Grupo(nombre: "G\($0)", deudas: [fila("Beto", 10, .theyOweMe)]) }
        grupos.append(.init(nombre: "Viaje", deudas: [fila("Ana", 80, .theyOweMe), fila("Beto", 110, .theyOweMe)]))
        grupos.append(.init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)]))
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: false, locale: es, formato: formato))
        #expect(frase.hasPrefix(MascotaGruposText.teDebenVarias(nombres: "Beto y Ana", grupo: "Viaje")))
        #expect(frase.contains(MascotaGruposText.debesAUna(monto: "PEN 40.00", persona: "Ana", grupo: "Piso")))
        #expect(frase.hasSuffix(MascotaGruposText.masGrupos))
    }

    // MARK: - Montos ocultos

    @Test func montosOcultos_ningunaCifra() throws {
        let grupos = [
            MascotaGruposFrase.Grupo(nombre: "Viaje", deudas: [fila("Beto", 110, .theyOweMe), fila("Ana", 80, .theyOweMe)]),
            MascotaGruposFrase.Grupo(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)]),
            MascotaGruposFrase.Grupo(nombre: "Casa", deudas: [fila("Ana", 40, .iOwe), fila("Beto", 12.5, .iOwe)]),
        ]
        let frase = try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: true, locale: es, formato: formato))
        #expect(frase.rangeOfCharacter(from: .decimalDigits) == nil)
        #expect(frase.contains(MascotaGruposText.debesAUnaSinMonto(persona: "Ana", grupo: "Piso")))
        #expect(frase.contains(MascotaGruposText.debesAVariasSinMonto(grupo: "Casa")))
    }

    // MARK: - Textos en los 16 idiomas

    @Test func cadaIdioma_tieneTodasLasClaves() throws {
        let claves = ["empezar", "invitar", "tedeben.una", "tedeben.varias", "tedeben.muchas", "debes.una",
                      "debes.una.sinmonto", "debes.varias", "debes.varias.sinmonto", "mas", "cuentasclaras"]
        let idiomas = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "de", "fr", "it", "nl", "pl", "pt", "pt-BR",
                       "pt-PT", "ja", "zh-Hans"]
        for idioma in idiomas {
            let ruta = try #require(Bundle.main.path(forResource: "MascotaGrupos", ofType: "strings", inDirectory: nil,
                                                     forLocalization: idioma), "falta \(idioma)")
            let tabla = try #require(NSDictionary(contentsOfFile: ruta) as? [String: String])
            for clave in claves {
                #expect(tabla["mascotagrupos.\(clave)"]?.isEmpty == false, "\(idioma) sin \(clave)")
            }
        }
    }

    // MARK: - Punto 22 · una vez por saldo

    @Test func cuentasClaras_unaVezPorSaldo() throws {
        let suite = "MascotaGruposFraseTests-\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let pago = UUID()
        let huella = MascotaGruposFrase.huella(pagos: [pago])
        #expect(MascotaGruposFrase.tocaDecir(grupoID: "G1", huella: huella, defaults: defaults))
        MascotaGruposFrase.marcarDicha(grupoID: "G1", huella: huella, defaults: defaults)
        #expect(!MascotaGruposFrase.tocaDecir(grupoID: "G1", huella: huella, defaults: defaults))
        // Otro grupo no se entera.
        #expect(MascotaGruposFrase.tocaDecir(grupoID: "G2", huella: huella, defaults: defaults))
        // Otro saldo (un pago más) vuelve a decirlo.
        let otra = MascotaGruposFrase.huella(pagos: [pago, UUID()])
        #expect(MascotaGruposFrase.tocaDecir(grupoID: "G1", huella: otra, defaults: defaults))
        // El orden de los pagos no cambia la huella.
        let a = UUID(), b = UUID()
        #expect(MascotaGruposFrase.huella(pagos: [a, b]) == MascotaGruposFrase.huella(pagos: [b, a]))
    }
}
