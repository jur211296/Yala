//
//  MascotaGruposFraseTests.swift
//  YalaTests
//
//  Mascota Yala IA en Grupos (pieza 3, card YAL-449): la frase del total de Compartido (punto 21, reescrita en la build
//  7, card YAL-678): una línea por grupo que lo nombra una sola vez, con quién y cuánto en los dos sentidos, dos grupos
//  como mucho y su cierre, y ninguna cifra con «Ocultar montos»; y «Cuentas claras» una sola vez por saldo (punto 22).
//  Nombres ficticios.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite(.serialized, .appLanguageStateIsolated)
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

    /// La frase en español, sea cual sea el idioma del simulador: lo que se fija es cómo se lee.
    /// El `locale` de `frase` solo une los nombres («Beto y Ana»); el texto sale del idioma de la app, y el simulador del
    /// CI está en inglés: por eso se fija aquí y la suite lo restaura.
    private func frase(_ grupos: [MascotaGruposFrase.Grupo], ocultos: Bool = false) throws -> String {
        LanguageManager.overrideLanguage = "es"
        return try #require(MascotaGruposFrase.frase(grupos: grupos, montosOcultos: ocultos, locale: es, formato: formato))
            .replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test func elImporte_noSeParteEntreDosLineas() throws {
        let texto = try #require(MascotaGruposFrase.frase(
            grupos: [.init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)])], montosOcultos: false, locale: es, formato: formato))
        #expect(texto.contains("PEN\u{00A0}40.00"))
    }

    // MARK: - Un lado

    @Test func unaPersonaTeDebe_diceQuienYCuanto() throws {
        #expect(try frase([.init(nombre: "Piso", deudas: [fila("Beto", 30, .theyOweMe)])])
            == "En Piso, Beto te debe PEN 30.00.")
    }

    @Test func debesAUnaPersona_diceAQuienYCuanto() throws {
        #expect(try frase([.init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)])])
            == "En Piso, le debes PEN 40.00 a Ana.")
    }

    @Test func debesEnDosDivisas_lasUneConMas() throws {
        #expect(try frase([.init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe), fila("Ana", 5, .iOwe, divisa: "USD")])])
            == "En Piso, le debes PEN 40.00 + USD 5.00 a Ana.")
    }

    @Test func variasPersonas_daLaSuma_ySeNombran() throws {
        #expect(try frase([.init(nombre: "Viaje a Cusco", deudas: [fila("Beto", 110, .theyOweMe), fila("Ana", 80, .theyOweMe)])])
            == "En Viaje a Cusco, Beto y Ana te deben PEN 190.00 en total.")
        #expect(try frase([.init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe), fila("Beto", 20, .iOwe)])])
            == "En Piso, les debes PEN 60.00 en total a Ana y Beto.")
    }

    @Test func masDeTres_noLasEnumera() throws {
        let nombres = ["Ana", "Beto", "Carla", "Dani"]
        #expect(try frase([.init(nombre: "Fiesta", deudas: nombres.map { fila($0, 10, .theyOweMe) })])
            == "En Fiesta, varias personas te deben PEN 40.00 en total.")
        #expect(try frase([.init(nombre: "Fiesta", deudas: nombres.map { fila($0, 10, .iOwe) })])
            == "En Fiesta, debes PEN 40.00 en total a varias personas.")
    }

    // MARK: - Los dos lados en el mismo grupo

    /// El caso que reportó Jürgen: «Te deben en Jurpi ❤️. Tú le debes S/ 3,249.35 a Pía en Jurpi ❤️.»
    @Test func laMismaPersonaEnLosDosSentidos_unSoloGrupoYUnaSolaLinea() throws {
        let texto = try frase([.init(nombre: "Jurpi ❤️", deudas: [fila("Pía", 40, .theyOweMe, divisa: "USD"),
                                                                   fila("Pía", 3249.35, .iOwe)])])
        #expect(texto == "En Jurpi ❤️, Pía te debe USD 40.00 y tú le debes PEN 3249.35.")
        #expect(texto.components(separatedBy: "Jurpi").count == 2, "El grupo sale una sola vez.")
    }

    @Test func personasDistintasEnElMismoGrupo_unaSolaLinea() throws {
        #expect(try frase([.init(nombre: "Piso", deudas: [fila("Beto", 20, .theyOweMe), fila("Ana", 40, .iOwe)])])
            == "En Piso, Beto te debe PEN 20.00, y tú le debes PEN 40.00 a Ana.")
    }

    // MARK: - Varios grupos

    @Test func dosGrupos_unaLineaCadaUno_primeroDondeDebes() throws {
        #expect(try frase([
            .init(nombre: "Viaje a Cusco", deudas: [fila("Beto", 110, .theyOweMe)]),
            .init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)]),
        ]) == "En Piso, le debes PEN 40.00 a Ana.\nEn Viaje a Cusco, Beto te debe PEN 110.00.")
    }

    @Test func masDeDosGrupos_cierraConLosQueFaltan() throws {
        let grupos = (1...5).map { MascotaGruposFrase.Grupo(nombre: "G\($0)", deudas: [fila("Ana", 10, .iOwe)]) }
        let cinco = try frase(grupos)
        #expect(cinco.hasSuffix("También tienes cuentas pendientes en otros grupos."))
        #expect(!cinco.contains("G3"))
        #expect(try frase(Array(grupos.prefix(3))).hasSuffix("También tienes cuentas pendientes en otro grupo."))
        // Un grupo en cero no cuenta como «otro grupo».
        #expect(try !frase(Array(grupos.prefix(2)) + [.init(nombre: "Cero", deudas: [])]).contains("También"))
    }

    /// Con muchos grupos que te deben, lo que debes no se queda fuera.
    @Test func loQueDebes_siempreEntra() throws {
        var grupos = (1...4).map { MascotaGruposFrase.Grupo(nombre: "G\($0)", deudas: [fila("Beto", 10, .theyOweMe)]) }
        grupos.append(.init(nombre: "Piso", deudas: [fila("Ana", 40, .iOwe)]))
        #expect(try frase(grupos).hasPrefix("En Piso, le debes PEN 40.00 a Ana.\nEn G1,"))
    }

    // MARK: - Montos ocultos

    @Test func montosOcultos_ningunaCifra_enNingunCaso() throws {
        let muchas = ["Ana", "Beto", "Carla", "Dani"]
        let casos: [([GroupsViewModel.DebtRow], String)] = [
            ([fila("Beto", 11, .theyOweMe)], "En Piso, Beto te debe dinero."),
            ([fila("Beto", 11, .theyOweMe), fila("Ana", 8, .theyOweMe)], "En Piso, Beto y Ana te deben dinero."),
            (muchas.map { fila($0, 10, .theyOweMe) }, "En Piso, varias personas te deben dinero."),
            ([fila("Ana", 40, .iOwe)], "En Piso, le debes dinero a Ana."),
            ([fila("Ana", 40, .iOwe), fila("Beto", 2, .iOwe)], "En Piso, les debes dinero a Ana y Beto."),
            (muchas.map { fila($0, 10, .iOwe) }, "En Piso, debes dinero a varias personas."),
            ([fila("Pía", 4, .theyOweMe, divisa: "USD"), fila("Pía", 9, .iOwe)], "En Piso, tú y Pía se deben dinero."),
            ([fila("Beto", 4, .theyOweMe), fila("Ana", 9, .iOwe)], "En Piso, Beto te debe dinero, y tú le debes dinero a Ana."),
        ]
        for (deudas, esperado) in casos {
            let texto = try frase([.init(nombre: "Piso", deudas: deudas)], ocultos: true)
            #expect(texto == esperado)
            #expect(texto.rangeOfCharacter(from: .decimalDigits) == nil)
        }
    }

    // MARK: - Textos en los 16 idiomas

    @Test func cadaIdioma_tieneTodasLasClaves() throws {
        let claves: [String: Int] = [
            "empezar": 0, "invitar": 0, "linea": 2, "dos": 2, "mutuo": 3, "mutuo.sinmonto": 1,
            "tedebe.una": 2, "tedeben.varias": 2, "tedeben.muchas": 1,
            "tedebe.una.sinmonto": 1, "tedeben.varias.sinmonto": 1, "tedeben.muchas.sinmonto": 0,
            "debes.una": 2, "debes.varias": 2, "debes.muchas": 1,
            "debes.una.sinmonto": 1, "debes.varias.sinmonto": 1, "debes.muchas.sinmonto": 0,
            "mas.uno": 0, "mas.varios": 0, "cuentasclaras": 1,
        ]
        let idiomas = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "de", "fr", "it", "nl", "pl", "pt", "pt-BR",
                       "pt-PT", "ja", "zh-Hans"]
        for idioma in idiomas {
            let ruta = try #require(Bundle.main.path(forResource: "MascotaGrupos", ofType: "strings", inDirectory: nil,
                                                     forLocalization: idioma), "falta \(idioma)")
            let tabla = try #require(NSDictionary(contentsOfFile: ruta) as? [String: String])
            for (clave, datos) in claves {
                let texto = try #require(tabla["mascotagrupos.\(clave)"], "\(idioma) sin \(clave)")
                #expect(!texto.isEmpty)
                // Cada dato que recibe la frase tiene su hueco: sin él, se perdería el nombre o el importe.
                let huecos = datos == 1 ? ["%@"] : (0..<datos).map { "%\($0 + 1)$@" }
                for hueco in huecos { #expect(texto.contains(hueco), "\(idioma) \(clave) sin \(hueco): \(texto)") }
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
